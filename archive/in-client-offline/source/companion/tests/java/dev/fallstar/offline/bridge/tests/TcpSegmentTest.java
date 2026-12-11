package dev.fallstar.offline.bridge.tests;

import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.TcpSegment;

final class TcpSegmentTest {
    private static final String SYN_VECTOR =
            "4500002c123440004006e23e0a4d0002cb00710ab26e01bb000003e8000000006002ffff99bb0000020405b4";
    private static final String DATA_VECTOR =
            "4500002d000140004006f470cb00710a0a4d000201bbb26e00001389000003e95018ffff5a00000068656c6c6f";

    static void run() {
        byte[] packet = Assert.hex(SYN_VECTOR);
        IPv4Packet ip = IPv4Packet.parse(packet, packet.length);
        TcpSegment seg = TcpSegment.parse(packet, ip.payloadOffset, ip.payloadLength);
        Assert.isTrue(seg != null, "TCP 解析成功");
        Assert.equals(45678, seg.srcPort, "源端口");
        Assert.equals(443, seg.dstPort, "目的端口");
        Assert.equals(1000, seg.seq, "seq");
        Assert.equals(0, seg.ack, "ack");
        Assert.isTrue(seg.hasFlag(TcpSegment.SYN), "SYN 标志");
        Assert.equals(65535, seg.window, "窗口");
        Assert.equals(1460, seg.mssOption, "MSS 选项");
        Assert.equals(-1, seg.windowScaleOption, "无窗口缩放选项");

        // 构造与向量逐字节一致（含 MSS 选项与校验和）
        byte[] built = TcpSegment.build(45678, 443, 1000, 0, TcpSegment.SYN, 65535,
                null, 0, 0, ip.src, ip.dst, 1460);
        Assert.arrayEquals(java.util.Arrays.copyOfRange(packet, 20, packet.length), built,
                "TCP SYN 构造与向量一致");

        // 数据段解析
        byte[] dataPacket = Assert.hex(DATA_VECTOR);
        IPv4Packet ip2 = IPv4Packet.parse(dataPacket, dataPacket.length);
        TcpSegment dataSeg = TcpSegment.parse(dataPacket, ip2.payloadOffset, ip2.payloadLength);
        Assert.equals(5001, dataSeg.seq, "数据段 seq");
        Assert.equals(1001, dataSeg.ack, "数据段 ack");
        Assert.isTrue(dataSeg.hasFlag(TcpSegment.PSH) && dataSeg.hasFlag(TcpSegment.ACK), "PSH+ACK");
        Assert.equals(5, dataSeg.payloadLength, "负载长度");
        Assert.equals("hello", new String(dataPacket, dataSeg.payloadOffset, 5,
                java.nio.charset.StandardCharsets.US_ASCII), "负载内容");

        Assert.isTrue(TcpSegment.parse(new byte[10], 0, 10) == null, "过短段拒绝");
    }
}
