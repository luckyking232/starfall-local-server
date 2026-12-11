package dev.fallstar.offline.bridge.core;

import java.io.ByteArrayOutputStream;

/**
 * 从 TCP 字节流中提取 TLS ClientHello 的 SNI 主机名。
 * 支持 ClientHello 跨多个 TLS record 分片；持续喂入数据直到能给出结论。
 */
public final class SniExtractor {
    public enum Status { NEED_MORE, FOUND, NO_SNI, NOT_TLS }

    public static final class Result {
        public final Status status;
        public final String host;

        Result(Status status, String host) {
            this.status = status;
            this.host = host;
        }
    }

    private static final int MAX_BUFFER = 65536;
    private final ByteArrayOutputStream recordBuf = new ByteArrayOutputStream();
    private final ByteArrayOutputStream handshakeBuf = new ByteArrayOutputStream();
    private boolean notTls = false;

    public void feed(byte[] data, int off, int len) {
        if (notTls) {
            return;
        }
        recordBuf.write(data, off, len);
        if (recordBuf.size() > MAX_BUFFER || handshakeBuf.size() > MAX_BUFFER) {
            notTls = true;
        }
    }

    public Result poll() {
        if (notTls) {
            return new Result(Status.NOT_TLS, null);
        }
        byte[] records = recordBuf.toByteArray();
        int pos = 0;
        while (true) {
            if (records.length - pos < 5) {
                return new Result(Status.NEED_MORE, null);
            }
            int type = records[pos] & 0xff;
            if (type != 22) {
                notTls = true;
                return new Result(Status.NOT_TLS, null);
            }
            int recLen = ((records[pos + 3] & 0xff) << 8) | (records[pos + 4] & 0xff);
            if (recLen <= 0 || recLen > 18432) {
                notTls = true;
                return new Result(Status.NOT_TLS, null);
            }
            if (records.length - pos - 5 < recLen) {
                return new Result(Status.NEED_MORE, null);
            }
            handshakeBuf.write(records, pos + 5, recLen);
            pos += 5 + recLen;

            byte[] hs = handshakeBuf.toByteArray();
            if (hs.length < 4) {
                continue;
            }
            if ((hs[0] & 0xff) != 1) {
                notTls = true;
                return new Result(Status.NOT_TLS, null);
            }
            int hsLen = ((hs[1] & 0xff) << 16) | ((hs[2] & 0xff) << 8) | (hs[3] & 0xff);
            if (hsLen > MAX_BUFFER) {
                notTls = true;
                return new Result(Status.NOT_TLS, null);
            }
            if (hs.length - 4 < hsLen) {
                // 当前 record 已完整但握手消息未齐，等待后续 record。
                recordBuf.reset();
                recordBuf.write(records, pos, records.length - pos);
                if (recordBuf.size() == 0) {
                    return new Result(Status.NEED_MORE, null);
                }
                records = recordBuf.toByteArray();
                pos = 0;
                continue;
            }
            return parseClientHello(hs, 4, hsLen);
        }
    }

    private static Result parseClientHello(byte[] hs, int off, int len) {
        int end = off + len;
        int p = off;
        if (p + 2 + 32 + 1 > end) {
            return new Result(Status.NOT_TLS, null);
        }
        p += 2 + 32; // client_version + random
        int sessionIdLen = hs[p] & 0xff;
        p += 1 + sessionIdLen;
        if (p + 2 > end) {
            return new Result(Status.NOT_TLS, null);
        }
        int cipherLen = ((hs[p] & 0xff) << 8) | (hs[p + 1] & 0xff);
        p += 2 + cipherLen;
        if (p + 1 > end) {
            return new Result(Status.NOT_TLS, null);
        }
        int compressionLen = hs[p] & 0xff;
        p += 1 + compressionLen;
        if (p + 2 > end) {
            return new Result(Status.NO_SNI, null); // 无扩展区
        }
        int extTotal = ((hs[p] & 0xff) << 8) | (hs[p + 1] & 0xff);
        p += 2;
        int extEnd = Math.min(p + extTotal, end);
        while (p + 4 <= extEnd) {
            int extType = ((hs[p] & 0xff) << 8) | (hs[p + 1] & 0xff);
            int extLen = ((hs[p + 2] & 0xff) << 8) | (hs[p + 3] & 0xff);
            p += 4;
            if (p + extLen > extEnd) {
                return new Result(Status.NOT_TLS, null);
            }
            if (extType == 0) {
                String host = parseServerName(hs, p, extLen);
                return host != null ? new Result(Status.FOUND, host) : new Result(Status.NO_SNI, null);
            }
            p += extLen;
        }
        return new Result(Status.NO_SNI, null);
    }

    private static String parseServerName(byte[] ext, int off, int len) {
        int end = off + len;
        if (off + 2 > end) {
            return null;
        }
        int listLen = ((ext[off] & 0xff) << 8) | (ext[off + 1] & 0xff);
        int p = off + 2;
        int listEnd = Math.min(p + listLen, end);
        while (p + 3 <= listEnd) {
            int nameType = ext[p] & 0xff;
            int nameLen = ((ext[p + 1] & 0xff) << 8) | (ext[p + 2] & 0xff);
            p += 3;
            if (p + nameLen > listEnd) {
                return null;
            }
            if (nameType == 0) {
                return new String(ext, p, nameLen, java.nio.charset.StandardCharsets.US_ASCII);
            }
            p += nameLen;
        }
        return null;
    }
}
