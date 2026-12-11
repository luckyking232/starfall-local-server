package dev.fallstar.offline.bridge.core;

/** 最小 TCP 段解析/构造，支持 MSS/窗口缩放选项解析与 MSS 选项构造。 */
public final class TcpSegment {
    public static final int FIN = 0x01;
    public static final int SYN = 0x02;
    public static final int RST = 0x04;
    public static final int PSH = 0x08;
    public static final int ACK = 0x10;

    public final int srcPort;
    public final int dstPort;
    public final long seq;
    public final long ack;
    public final int flags;
    public final int window;
    public final int payloadOffset;
    public final int payloadLength;
    public final int mssOption;
    public final int windowScaleOption;

    private TcpSegment(int srcPort, int dstPort, long seq, long ack, int flags, int window,
                       int payloadOffset, int payloadLength, int mssOption, int windowScaleOption) {
        this.srcPort = srcPort;
        this.dstPort = dstPort;
        this.seq = seq;
        this.ack = ack;
        this.flags = flags;
        this.window = window;
        this.payloadOffset = payloadOffset;
        this.payloadLength = payloadLength;
        this.mssOption = mssOption;
        this.windowScaleOption = windowScaleOption;
    }

    public static TcpSegment parse(byte[] buf, int off, int len) {
        if (len < 20) {
            return null;
        }
        int srcPort = ((buf[off] & 0xff) << 8) | (buf[off + 1] & 0xff);
        int dstPort = ((buf[off + 2] & 0xff) << 8) | (buf[off + 3] & 0xff);
        long seq = IPv4Packet.intAt(buf, off + 4) & 0xffffffffL;
        long ack = IPv4Packet.intAt(buf, off + 8) & 0xffffffffL;
        int dataOffset = ((buf[off + 12] & 0xff) >>> 4) * 4;
        if (dataOffset < 20 || dataOffset > len) {
            return null;
        }
        int flags = buf[off + 13] & 0xff;
        int window = ((buf[off + 14] & 0xff) << 8) | (buf[off + 15] & 0xff);
        int mss = -1;
        int wscale = -1;
        int opt = off + 20;
        int optEnd = off + dataOffset;
        while (opt < optEnd) {
            int kind = buf[opt] & 0xff;
            if (kind == 0) {
                break;
            }
            if (kind == 1) {
                opt++;
                continue;
            }
            if (opt + 1 >= optEnd) {
                break;
            }
            int optLen = buf[opt + 1] & 0xff;
            if (optLen < 2 || opt + optLen > optEnd) {
                break;
            }
            if (kind == 2 && optLen == 4) {
                mss = ((buf[opt + 2] & 0xff) << 8) | (buf[opt + 3] & 0xff);
            } else if (kind == 3 && optLen == 3) {
                wscale = buf[opt + 2] & 0xff;
            }
            opt += optLen;
        }
        return new TcpSegment(srcPort, dstPort, seq, ack, flags, window,
                off + dataOffset, len - dataOffset, mss, wscale);
    }

    /**
     * 构造 TCP 段并计算校验和。seq/ack 以低 32 位写入。
     * options 仅支持在 SYN 中追加 MSS 选项（4 字节，自动 NOP 填充到 4 的倍数）。
     */
    public static byte[] build(int srcPort, int dstPort, long seq, long ack, int flags, int window,
                               byte[] payload, int payloadOff, int payloadLen,
                               int ipSrc, int ipDst, int mssOption) {
        int optLen = mssOption > 0 ? 4 : 0;
        int headerLen = 20 + optLen;
        int total = headerLen + payloadLen;
        byte[] out = new byte[total];
        IPv4Packet.put16(out, 0, srcPort);
        IPv4Packet.put16(out, 2, dstPort);
        IPv4Packet.put32(out, 4, (int) (seq & 0xffffffffL));
        IPv4Packet.put32(out, 8, (int) (ack & 0xffffffffL));
        out[12] = (byte) ((headerLen / 4) << 4);
        out[13] = (byte) flags;
        IPv4Packet.put16(out, 14, window);
        if (optLen > 0) {
            out[20] = 2;
            out[21] = 4;
            IPv4Packet.put16(out, 22, mssOption);
        }
        if (payloadLen > 0) {
            System.arraycopy(payload, payloadOff, out, headerLen, payloadLen);
        }
        IPv4Packet.put16(out, 16, IPv4Packet.transportChecksum(ipSrc, ipDst, IPv4Packet.PROTO_TCP, out, 0, total));
        return out;
    }

    public boolean hasFlag(int flag) {
        return (flags & flag) != 0;
    }
}
