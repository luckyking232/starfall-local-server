package dev.fallstar.offline.bridge.core;

import java.util.Locale;

/** 单一域名的本地 DNS 应答器。每次查询独立处理，不缓存。 */
public final class DnsResponder {
    private static final int HEADER_LENGTH = 12;
    private static final int QUESTION_TAIL_LENGTH = 4;
    private static final int MAX_NAME_LENGTH = 255;
    private static final int MAX_QUERY_LENGTH = 4096;
    private static final int RESPONSE_UDP_SIZE = 1232;
    private static final int RD = 0x0100;
    private static final int AD = 0x0020;
    private static final int CD = 0x0010;
    private static final int QR = 0x8000;
    private static final int TYPE_A = 1;
    private static final int CLASS_IN = 1;
    private static final int TYPE_OPT = 41;
    private static final int OPT_LENGTH = 11;
    private static final int EDNS_DO = 0x8000;
    private static final int REFUSED_RCODE = 5;
    private static final int BADVERS_EXTENDED_RCODE = 1;

    public enum Status { ANSWER, NO_DATA, REFUSED, BAD_VERSION, MALFORMED }

    public static final class Result {
        public final Status status;
        public final int queryType;
        public final byte[] payload;

        private Result(Status status, int queryType, byte[] payload) {
            this.status = status;
            this.queryType = queryType;
            this.payload = payload;
        }
    }

    private static final Result MALFORMED = new Result(Status.MALFORMED, 0, null);

    private final String[] targetLabels;
    private final int targetAddress;

    /** targetHost 为小写或混合大小写的 ASCII 域名。 */
    public DnsResponder(String targetHost, int targetAddress) {
        this.targetLabels = targetHost.toLowerCase(Locale.ROOT).split("\\.");
        this.targetAddress = targetAddress;
    }

    public Result respond(byte[] query, int offset, int length) {
        if (query == null || offset < 0 || length < HEADER_LENGTH || length > MAX_QUERY_LENGTH
                || offset > query.length - length) {
            return MALFORMED;
        }
        int flags = get16(query, offset + 2);
        int additionalCount = get16(query, offset + 10);
        if ((flags & ~(RD | AD | CD)) != 0
                || get16(query, offset + 4) != 1
                || get16(query, offset + 6) != 0 || get16(query, offset + 8) != 0
                || additionalCount > 1) {
            return MALFORMED;
        }

        int end = offset + length;
        int nameStart = offset + HEADER_LENGTH;
        int nameEnd = findNameEnd(query, nameStart, end);
        if (nameEnd < 0 || end - nameEnd < QUESTION_TAIL_LENGTH) {
            return MALFORMED;
        }
        int type = get16(query, nameEnd);
        int qclass = get16(query, nameEnd + 2);
        if (type == 0 || qclass == 0) {
            return MALFORMED;
        }
        int questionEnd = nameEnd + QUESTION_TAIL_LENGTH;
        boolean edns = additionalCount == 1;
        int ednsVersion = 0;
        int ednsFlags = 0;
        if (edns) {
            ednsVersion = optVersion(query, questionEnd, end);
            if (ednsVersion < 0) {
                return MALFORMED;
            }
            ednsFlags = get16(query, questionEnd + 7) & EDNS_DO;
        } else if (questionEnd != end) {
            return MALFORMED;
        }

        Status status;
        if (ednsVersion != 0) {
            status = Status.BAD_VERSION;
        } else if (qclass != CLASS_IN || !matchesTarget(query, nameStart, nameEnd)) {
            status = Status.REFUSED;
        } else {
            status = type == TYPE_A ? Status.ANSWER : Status.NO_DATA;
        }
        return new Result(status, type,
                buildReply(query, offset, questionEnd, flags, status, edns, ednsFlags));
    }

    private static int findNameEnd(byte[] query, int start, int end) {
        int limit = start + Math.min(end - start, MAX_NAME_LENGTH);
        int cursor = start;
        while (cursor < limit) {
            int labelLength = query[cursor++] & 0xff;
            if (labelLength == 0) {
                return cursor;
            }
            // 单问题的首个名称没有可引用的先前名称，拒绝压缩指针和保留标签类型。
            if (labelLength > 63 || labelLength > limit - cursor) {
                return -1;
            }
            cursor += labelLength;
        }
        return -1;
    }

    private boolean matchesTarget(byte[] query, int start, int end) {
        int cursor = start;
        for (String label : targetLabels) {
            if ((query[cursor++] & 0xff) != label.length()) {
                return false;
            }
            for (int i = 0; i < label.length(); i++) {
                int letter = query[cursor++] & 0xff;
                if (letter >= 'A' && letter <= 'Z') {
                    letter += 'a' - 'A';
                }
                if (letter != label.charAt(i)) {
                    return false;
                }
            }
        }
        return cursor == end - 1;
    }

    /** 验证一个根标签 OPT 及其中的选项长度，返回版本或 -1。 */
    private static int optVersion(byte[] query, int start, int end) {
        if (end - start < OPT_LENGTH || query[start] != 0
                || get16(query, start + 1) != TYPE_OPT || query[start + 5] != 0) {
            return -1;
        }
        int cursor = start + OPT_LENGTH;
        if (get16(query, start + 9) != end - cursor) {
            return -1;
        }
        while (cursor < end) {
            if (end - cursor < 4) {
                return -1;
            }
            int optionLength = get16(query, cursor + 2);
            cursor += 4;
            if (optionLength > end - cursor) {
                return -1;
            }
            cursor += optionLength;
        }
        return query[start + 6] & 0xff;
    }

    private byte[] buildReply(byte[] query, int start, int questionEnd, int flags, Status status,
                              boolean edns, int ednsFlags) {
        boolean hasAnswer = status == Status.ANSWER;
        int questionLength = questionEnd - start;
        int answerLength = hasAnswer ? 16 : 0;
        byte[] reply = new byte[questionLength + answerLength + (edns ? OPT_LENGTH : 0)];
        System.arraycopy(query, start, reply, 0, questionLength);
        int rcode = status == Status.REFUSED ? REFUSED_RCODE : 0;
        IPv4Packet.put16(reply, 2, QR | (flags & (RD | CD)) | rcode);
        IPv4Packet.put16(reply, 6, hasAnswer ? 1 : 0);
        if (hasAnswer) {
            int answer = questionLength;
            IPv4Packet.put16(reply, answer, 0xc000 | HEADER_LENGTH);
            IPv4Packet.put16(reply, answer + 2, TYPE_A);
            IPv4Packet.put16(reply, answer + 4, CLASS_IN);
            // TTL=0：只在此 VPN 会话中提供的技术地址。
            IPv4Packet.put16(reply, answer + 10, 4);
            IPv4Packet.put32(reply, answer + 12, targetAddress);
        }
        if (edns) {
            int opt = questionLength + answerLength;
            IPv4Packet.put16(reply, opt + 1, TYPE_OPT);
            IPv4Packet.put16(reply, opt + 3, RESPONSE_UDP_SIZE);
            IPv4Packet.put16(reply, opt + 7, ednsFlags);
            if (status == Status.BAD_VERSION) {
                reply[opt + 5] = BADVERS_EXTENDED_RCODE;
            }
        }
        return reply;
    }

    private static int get16(byte[] bytes, int offset) {
        return ((bytes[offset] & 0xff) << 8) | (bytes[offset + 1] & 0xff);
    }
}
