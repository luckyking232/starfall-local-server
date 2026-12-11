package dev.fallstar.offline.bridge.core;

/** 最小 UDP 数据报解析/构造（含伪首部校验和）。 */
public final class UdpDatagram {
    public final int srcPort;
    public final int dstPort;
    public final int payloadOffset;
    public final int payloadLength;

    private UdpDatagram(int srcPort, int dstPort, int payloadOffset, int payloadLength) {
        this.srcPort = srcPort;
        this.dstPort = dstPort;
        this.payloadOffset = payloadOffset;
        this.payloadLength = payloadLength;
    }

    public static UdpDatagram parse(byte[] buf, int off, int len) {
        if (len < 8) {
            return null;
        }
        int srcPort = ((buf[off] & 0xff) << 8) | (buf[off + 1] & 0xff);
        int dstPort = ((buf[off + 2] & 0xff) << 8) | (buf[off + 3] & 0xff);
        int udpLen = ((buf[off + 4] & 0xff) << 8) | (buf[off + 5] & 0xff);
        if (udpLen < 8 || udpLen > len) {
            return null;
        }
        return new UdpDatagram(srcPort, dstPort, off + 8, udpLen - 8);
    }

    /** 构造 UDP 数据报并计算校验和；计算结果为 0 时按 RFC 768 写 0xffff。 */
    public static byte[] build(int srcPort, int dstPort, byte[] payload, int payloadOff, int payloadLen,
                               int ipSrc, int ipDst) {
        int total = 8 + payloadLen;
        byte[] out = new byte[total];
        IPv4Packet.put16(out, 0, srcPort);
        IPv4Packet.put16(out, 2, dstPort);
        IPv4Packet.put16(out, 4, total);
        if (payloadLen > 0) {
            System.arraycopy(payload, payloadOff, out, 8, payloadLen);
        }
        int checksum = IPv4Packet.transportChecksum(ipSrc, ipDst, IPv4Packet.PROTO_UDP, out, 0, total);
        IPv4Packet.put16(out, 6, checksum == 0 ? 0xffff : checksum);
        return out;
    }
}
