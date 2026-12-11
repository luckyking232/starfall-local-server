package dev.fallstar.offline.bridge.tests;

import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.UdpDatagram;

final class UdpDatagramTest {
    // 独立 Python 实现生成的向量：10.77.0.2:40000 → 10.0.2.3:53 的 DNS 查询
    private static final String VECTOR =
            "45000040222240004011023a0a4d00020a0002039c400035002c43d812340100000100000000000005656c70697308313739393563646e03636f6d0000010001";
    private static final String QUERY_PAYLOAD =
            "12340100000100000000000005656c70697308313739393563646e03636f6d0000010001";

    static void run() {
        byte[] packet = Assert.hex(VECTOR);
        IPv4Packet ip = IPv4Packet.parse(packet, packet.length);
        Assert.isTrue(ip != null && ip.protocol == IPv4Packet.PROTO_UDP, "IPv4/UDP 解析");
        UdpDatagram udp = UdpDatagram.parse(packet, ip.payloadOffset, ip.payloadLength);
        Assert.isTrue(udp != null, "UDP 解析成功");
        Assert.equals(40000, udp.srcPort, "源端口");
        Assert.equals(53, udp.dstPort, "目的端口");
        Assert.equals(36, udp.payloadLength, "DNS 查询长度");
        Assert.arrayEquals(Assert.hex(QUERY_PAYLOAD),
                java.util.Arrays.copyOfRange(packet, udp.payloadOffset,
                        udp.payloadOffset + udp.payloadLength), "查询载荷");

        // 校验和验证：对 UDP 段（含校验和字段）计算伪首部校验和应为 0
        Assert.equals(0, IPv4Packet.transportChecksum(ip.src, ip.dst, IPv4Packet.PROTO_UDP,
                packet, ip.payloadOffset, ip.payloadLength), "UDP 校验和有效");

        // 构造与向量逐字节一致
        byte[] built = UdpDatagram.build(40000, 53, Assert.hex(QUERY_PAYLOAD), 0, 36,
                ip.src, ip.dst);
        Assert.arrayEquals(java.util.Arrays.copyOfRange(packet, 20, packet.length), built,
                "UDP 构造与向量一致");

        Assert.isTrue(UdpDatagram.parse(new byte[5], 0, 5) == null, "过短数据报拒绝");
        byte[] badLen = packet.clone();
        badLen[ip.payloadOffset + 4] = 0;
        badLen[ip.payloadOffset + 5] = 4; // UDP 长度 4 < 8
        Assert.isTrue(UdpDatagram.parse(badLen, ip.payloadOffset, ip.payloadLength) == null,
                "非法 UDP 长度拒绝");
    }
}
