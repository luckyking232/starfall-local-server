package dev.fallstar.offline.bridge.core;

/** 最小 IPv4 报文解析/构造，仅支持无分片的 UDP/TCP 负载。 */
public final class IPv4Packet {
    public static final int PROTO_TCP = 6;
    public static final int PROTO_UDP = 17;

    public final int src;
    public final int dst;
    public final int protocol;
    public final int ttl;
    public final int identification;
    public final int headerLength;
    public final int payloadOffset;
    public final int payloadLength;
    public final boolean fragmented;

    private IPv4Packet(int src, int dst, int protocol, int ttl, int identification,
                       int headerLength, int payloadOffset, int payloadLength, boolean fragmented) {
        this.src = src;
        this.dst = dst;
        this.protocol = protocol;
        this.ttl = ttl;
        this.identification = identification;
        this.headerLength = headerLength;
        this.payloadOffset = payloadOffset;
        this.payloadLength = payloadLength;
        this.fragmented = fragmented;
    }

    public static IPv4Packet parse(byte[] buf, int len) {
        if (len < 20) {
            return null;
        }
        int verIhl = buf[0] & 0xff;
        if ((verIhl >>> 4) != 4) {
            return null;
        }
        int ihl = (verIhl & 0x0f) * 4;
        if (ihl < 20 || len < ihl) {
            return null;
        }
        int total = ((buf[2] & 0xff) << 8) | (buf[3] & 0xff);
        if (total < ihl || total > len) {
            return null;
        }
        int flagsFrag = ((buf[6] & 0xff) << 8) | (buf[7] & 0xff);
        boolean fragmented = (flagsFrag & 0x1fff) != 0 || (flagsFrag & 0x2000) != 0;
        return new IPv4Packet(
                intAt(buf, 12), intAt(buf, 16), buf[9] & 0xff, buf[8] & 0xff,
                ((buf[4] & 0xff) << 8) | (buf[5] & 0xff),
                ihl, ihl, total - ihl, fragmented);
    }

    static int intAt(byte[] buf, int off) {
        return ((buf[off] & 0xff) << 24) | ((buf[off + 1] & 0xff) << 16)
                | ((buf[off + 2] & 0xff) << 8) | (buf[off + 3] & 0xff);
    }

    public static String dotted(int addr) {
        return ((addr >>> 24) & 0xff) + "." + ((addr >>> 16) & 0xff) + "."
                + ((addr >>> 8) & 0xff) + "." + (addr & 0xff);
    }

    public static int address(int a, int b, int c, int d) {
        return (a << 24) | (b << 16) | (c << 8) | d;
    }

    /** 构造一个不分片的 IPv4 报文（DF 置位）。 */
    public static byte[] build(int src, int dst, int protocol, byte[] payload,
                               int payloadOff, int payloadLen, int identification, int ttl) {
        byte[] out = new byte[20 + payloadLen];
        out[0] = 0x45;
        out[1] = 0;
        put16(out, 2, 20 + payloadLen);
        put16(out, 4, identification);
        put16(out, 6, 0x4000);
        out[8] = (byte) ttl;
        out[9] = (byte) protocol;
        put32(out, 12, src);
        put32(out, 16, dst);
        put16(out, 10, checksum(out, 0, 20));
        System.arraycopy(payload, payloadOff, out, 20, payloadLen);
        return out;
    }

    static void put16(byte[] buf, int off, int value) {
        buf[off] = (byte) (value >>> 8);
        buf[off + 1] = (byte) value;
    }

    static void put32(byte[] buf, int off, int value) {
        buf[off] = (byte) (value >>> 24);
        buf[off + 1] = (byte) (value >>> 16);
        buf[off + 2] = (byte) (value >>> 8);
        buf[off + 3] = (byte) value;
    }

    /** RFC 1071  Ones' complement 校验和；返回值为应填入字段的值。 */
    public static int checksum(byte[] buf, int off, int len) {
        long sum = 0;
        int i = off;
        int end = off + len;
        while (i + 1 < end) {
            sum += ((buf[i] & 0xff) << 8) | (buf[i + 1] & 0xff);
            i += 2;
        }
        if (i < end) {
            sum += (buf[i] & 0xff) << 8;
        }
        while ((sum >>> 16) != 0) {
            sum = (sum & 0xffff) + (sum >>> 16);
        }
        return (~(int) sum) & 0xffff;
    }

    /** TCP/UDP 伪首部校验和：对 pseudoHeader + segment 整体求校验。 */
    public static int transportChecksum(int src, int dst, int protocol, byte[] segment, int off, int len) {
        byte[] pseudo = new byte[12];
        put32(pseudo, 0, src);
        put32(pseudo, 4, dst);
        pseudo[8] = 0;
        pseudo[9] = (byte) protocol;
        put16(pseudo, 10, len);
        long sum = 0;
        byte[] all = new byte[12 + len];
        System.arraycopy(pseudo, 0, all, 0, 12);
        System.arraycopy(segment, off, all, 12, len);
        int i = 0;
        while (i + 1 < all.length) {
            sum += ((all[i] & 0xff) << 8) | (all[i + 1] & 0xff);
            i += 2;
        }
        if (i < all.length) {
            sum += (all[i] & 0xff) << 8;
        }
        while ((sum >>> 16) != 0) {
            sum = (sum & 0xffff) + (sum >>> 16);
        }
        return (~(int) sum) & 0xffff;
    }
}
