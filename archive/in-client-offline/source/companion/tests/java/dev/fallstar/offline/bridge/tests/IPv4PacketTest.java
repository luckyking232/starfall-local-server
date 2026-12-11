package dev.fallstar.offline.bridge.tests;

import dev.fallstar.offline.bridge.core.IPv4Packet;

final class IPv4PacketTest {
    // 由独立 Python 实现生成的已知向量（10.77.0.2 -> 203.0.113.10 的 TCP SYN）
    private static final String VECTOR =
            "4500002c123440004006e23e0a4d0002cb00710ab26e01bb000003e8000000006002ffff99bb0000020405b4";

    static void run() {
        byte[] packet = Assert.hex(VECTOR);
        IPv4Packet ip = IPv4Packet.parse(packet, packet.length);
        Assert.isTrue(ip != null, "IPv4 解析成功");
        Assert.equals(IPv4Packet.address(10, 77, 0, 2), ip.src, "源地址");
        Assert.equals(IPv4Packet.address(203, 0, 113, 10), ip.dst, "目的地址");
        Assert.equals(IPv4Packet.PROTO_TCP, ip.protocol, "协议号");
        Assert.equals(20, ip.headerLength, "首部长度");
        Assert.equals(packet.length - 20, ip.payloadLength, "负载长度");
        Assert.isTrue(!ip.fragmented, "未分片");
        // 校验和字段验证：对整个首部求校验和应为 0
        Assert.equals(0, IPv4Packet.checksum(packet, 0, 20), "首部和校验");

        // 构造与向量逐字节一致
        byte[] tcpPayload = new byte[packet.length - 20];
        System.arraycopy(packet, 20, tcpPayload, 0, tcpPayload.length);
        byte[] built = IPv4Packet.build(ip.src, ip.dst, IPv4Packet.PROTO_TCP, tcpPayload, 0,
                tcpPayload.length, 0x1234, 64);
        Assert.arrayEquals(packet, built, "IPv4 构造与向量一致");

        Assert.isTrue(IPv4Packet.parse(new byte[10], 10) == null, "过短报文拒绝");
        byte[] badVersion = packet.clone();
        badVersion[0] = 0x65;
        Assert.isTrue(IPv4Packet.parse(badVersion, badVersion.length) == null, "非 v4 拒绝");
    }
}
