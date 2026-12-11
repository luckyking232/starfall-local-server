package dev.fallstar.offline.bridge.tests;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

import dev.fallstar.offline.bridge.core.DnsResponder;
import dev.fallstar.offline.bridge.core.IPv4Packet;

final class DnsResponderTest {
    private static final String HOST = "elpis.17995cdn.com";
    static final byte[] A_QUERY = Assert.hex(
            "12340100000100000000000005656c70697308313739393563646e03636f6d0000010001");
    static final byte[] A_REPLY = Assert.hex(
            "12348100000100010000000005656c70697308313739393563646e03636f6d0000010001"
                    + "c00c00010001000000000004c6120001");

    static void run() {
        testAddressAndQuestion();
        testNoDataAndRefused();
        testMalformedAndCompression();
        testEdns();
    }

    static DnsResponder responder() {
        return new DnsResponder(HOST, IPv4Packet.address(198, 18, 0, 1));
    }

    private static void testAddressAndQuestion() {
        DnsResponder dns = responder();
        DnsResponder.Result result = respond(dns, A_QUERY);
        Assert.equals(DnsResponder.Status.ANSWER, result.status, "目标 A 状态");
        Assert.equals(1, result.queryType, "目标 A 的 QTYPE");
        Assert.arrayEquals(A_REPLY, result.payload, "A 的逐字节金样");

        byte[] mixed = query("ELpIs.17995CDN.CoM.", 1, 1, 0xface);
        mixed[3] = 0x30; // AD/CD 已出现在查询中
        byte[] framed = new byte[mixed.length + 37];
        System.arraycopy(mixed, 0, framed, 28, mixed.length);
        byte[] response = dns.respond(framed, 28, mixed.length).payload;
        assertHeaderAndQuestion(mixed, response, 0, 1, 0);
        Assert.equals(0x8110, u16(response, 2), "回显 RD/CD，不声称 AD 或可递归");
        Assert.arrayEquals(Arrays.copyOfRange(A_REPLY, A_QUERY.length, A_REPLY.length),
                Arrays.copyOfRange(response, mixed.length, response.length),
                "混合大小写与非零载荷偏移仍命中同一 A 地址");
    }

    private static void testNoDataAndRefused() {
        DnsResponder dns = responder();
        for (int qtype : new int[]{28, 65, 64, 15, 255}) {
            byte[] query = query(HOST, qtype, 1, 0x4321);
            DnsResponder.Result result = respond(dns, query);
            Assert.equals(DnsResponder.Status.NO_DATA, result.status, "目标其他 QTYPE 为无数据");
            Assert.equals(qtype, result.queryType, "保留原类型");
            assertEmptyAnswer(query, result.payload, 0);
        }
        Assert.arrayEquals(A_REPLY, respond(dns, A_QUERY).payload, "其他类型查询后 A 仍命中");

        for (String name : new String[]{"example.com", "x" + HOST, "sub." + HOST,
                HOST + ".other", "elpis.17995cdn.company", "."}) {
            assertRefused(dns, query(name, 1, 1, 0x1234));
        }
        byte[] embeddedDot = query("elpisx17995cdn.com", 1, 1, 0x1234);
        embeddedDot[18] = '.';
        assertRefused(dns, embeddedDot);
        assertRefused(dns, query(HOST, 1, 3, 0x1234));
    }

    private static void assertRefused(DnsResponder dns, byte[] query) {
        DnsResponder.Result result = respond(dns, query);
        Assert.equals(DnsResponder.Status.REFUSED, result.status, "拒绝非白名单问题");
        assertEmptyAnswer(query, result.payload, 5);
    }

    private static void testMalformedAndCompression() {
        DnsResponder dns = responder();
        for (int length = 0; length < A_QUERY.length; length++) {
            assertMalformed(dns, Arrays.copyOf(A_QUERY, length));
        }
        for (int flags : new int[]{0x8000, 0x0800, 0x0200, 0x0080, 0x0040, 0x0003}) {
            byte[] invalid = A_QUERY.clone();
            invalid[2] = (byte) (flags >>> 8);
            invalid[3] = (byte) flags;
            assertMalformed(dns, invalid);
        }
        for (int offset : new int[]{5, 7, 9, 11}) {
            byte[] invalid = A_QUERY.clone();
            invalid[offset] = 2;
            assertMalformed(dns, invalid);
        }
        assertMalformed(dns, Assert.hex("123401000001000000000000c00c00010001"));
        assertMalformed(dns, Assert.hex("123401000001000000000000ffff00010001"));
        assertMalformed(dns, Assert.hex("123401000001000000000000c00ec00c00010001"));
        assertMalformed(dns, query(HOST, 0, 1, 0x1234));
        assertMalformed(dns, query(HOST, 1, 0, 0x1234));
        assertMalformed(dns, query("a".repeat(64) + ".com", 1, 1, 0x1234));
        String longPrefix = ("a".repeat(63) + ".").repeat(3);
        assertRefused(dns, query(longPrefix + "z".repeat(61), 1, 1, 0x1234));
        assertMalformed(dns, query(longPrefix + "z".repeat(62), 1, 1, 0x1234));
        assertMalformed(dns, Arrays.copyOf(A_QUERY, A_QUERY.length + 1));
        assertMalformed(dns, Arrays.copyOf(A_QUERY, 4097));
        Assert.equals(DnsResponder.Status.MALFORMED,
                dns.respond(A_QUERY, 2, A_QUERY.length).status, "夹具切片不能越界");
        Assert.arrayEquals(A_REPLY, respond(dns, A_QUERY).payload, "坏报文后可继续处理");
    }

    private static void testEdns() {
        DnsResponder dns = responder();
        byte[] ednsQuery = additional("00002910000000ffff0008000c000400000000");
        byte[] questionWithAd = A_QUERY.clone();
        questionWithAd[3] = 0x20;
        ednsQuery[3] = questionWithAd[3];
        byte[] response = respond(dns, ednsQuery).payload;
        byte[] aRecord = Arrays.copyOfRange(A_REPLY, A_QUERY.length, A_REPLY.length);
        assertHeaderAndQuestion(questionWithAd, response, 0, 1, 1);
        Assert.equals(0x8000, u16(response, A_REPLY.length + 7), "EDNS0 应答回显 DO=1，清除其余标志");
        Assert.arrayEquals(concat(aRecord, Assert.hex("00002904d0000080000000")),
                Arrays.copyOfRange(response, A_QUERY.length, response.length),
                "EDNS0 返回一个空 OPT，回显 DO，去掉填充，通告 1232 字节");

        byte[] noDo = respond(dns, additional("00002904d000007fff0000")).payload;
        assertHeaderAndQuestion(A_QUERY, noDo, 0, 1, 1);
        Assert.arrayEquals(concat(aRecord, Assert.hex("00002904d0000000000000")),
                Arrays.copyOfRange(noDo, A_QUERY.length, noDo.length),
                "EDNS0 请求 DO=0 时，应答的 OPT 标志为零");

        assertEdnsEmptyReply(dns, query(HOST, 28, 1, 0x4321), DnsResponder.Status.NO_DATA, 0);
        assertEdnsEmptyReply(dns, query("example.com", 1, 1, 0x1234), DnsResponder.Status.REFUSED, 5);

        byte[] unsupportedVersion = additional("00002904d00001ffff0000");
        DnsResponder.Result rejected = respond(dns, unsupportedVersion);
        Assert.equals(DnsResponder.Status.BAD_VERSION, rejected.status, "EDNS 版本不支持");
        assertHeaderAndQuestion(A_QUERY, rejected.payload, 0, 0, 1);
        Assert.arrayEquals(Assert.hex("00002904d0010080000000"),
                Arrays.copyOfRange(rejected.payload, A_QUERY.length, rejected.payload.length),
                "BADVERS 在 OPT 的扩展 RCODE 中，协商回版本 0 并回显 DO");

        for (int length = A_QUERY.length; length < ednsQuery.length; length++) {
            assertMalformed(dns, Arrays.copyOf(ednsQuery, length));
        }
        assertMalformed(dns, additional("00002904d0000000000005000c000400"));
        assertMalformed(dns, additional("c00c002904d0000000000000"));
        assertMalformed(dns, additional("0000010001000000000000"));
        assertMalformed(dns, additional("00002904d000000000000000"));
    }

    private static void assertEdnsEmptyReply(DnsResponder dns, byte[] question,
                                             DnsResponder.Status status, int rcode) {
        byte[] query = concat(question, Assert.hex("00002904d00000ffff0000"));
        query[11] = 1;
        DnsResponder.Result result = respond(dns, query);
        Assert.equals(status, result.status, "EDNS0 保留空应答状态");
        assertHeaderAndQuestion(question, result.payload, rcode, 0, 1);
        Assert.arrayEquals(Assert.hex("00002904d0000080000000"),
                Arrays.copyOfRange(result.payload, question.length, result.payload.length),
                "EDNS0 空应答的 OPT 仅回显 DO");
    }

    static void assertEmptyAnswer(byte[] query, byte[] response, int rcode) {
        assertHeaderAndQuestion(query, response, rcode, 0, 0);
        Assert.equals(query.length, response.length, "空应答没有多余数据");
    }

    private static void assertHeaderAndQuestion(byte[] query, byte[] response, int rcode,
                                                int answers, int additional) {
        Assert.isTrue(response != null && response.length >= query.length, "响应保留完整问题");
        Assert.equals(u16(query, 0), u16(response, 0), "回显 ID");
        int flags = u16(response, 2);
        Assert.equals(0x8000 | (u16(query, 2) & 0x0110) | rcode, flags, "响应位与低 RCODE");
        Assert.equals(1, u16(response, 4), "QDCOUNT");
        Assert.equals(answers, u16(response, 6), "ANCOUNT");
        Assert.equals(0, u16(response, 8), "NSCOUNT");
        Assert.equals(additional, u16(response, 10), "ARCOUNT");
        Assert.arrayEquals(Arrays.copyOfRange(query, 12, query.length),
                Arrays.copyOfRange(response, 12, query.length), "逐字节保留问题");
    }

    private static void assertMalformed(DnsResponder dns, byte[] query) {
        DnsResponder.Result result = respond(dns, query);
        Assert.equals(DnsResponder.Status.MALFORMED, result.status, "明确拒绝损坏或不支持的报文");
        Assert.equals(null, result.payload, "损坏的请求不产生应答");
    }

    private static DnsResponder.Result respond(DnsResponder dns, byte[] query) {
        return dns.respond(query, 0, query.length);
    }

    static int u16(byte[] bytes, int offset) {
        return ((bytes[offset] & 0xff) << 8) | (bytes[offset + 1] & 0xff);
    }

    static byte[] query(String name, int type, int klass, int id) {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write(id >>> 8);
        out.write(id & 0xff);
        out.writeBytes(Assert.hex("01000001000000000000"));
        for (String label : name.split("\\.")) {
            byte[] wireLabel = label.getBytes(StandardCharsets.US_ASCII);
            out.write(wireLabel.length);
            out.writeBytes(wireLabel);
        }
        out.write(0);
        out.write(type >>> 8);
        out.write(type & 0xff);
        out.write(klass >>> 8);
        out.write(klass & 0xff);
        return out.toByteArray();
    }

    private static byte[] additional(String hex) {
        byte[] query = concat(A_QUERY, Assert.hex(hex));
        query[11] = 1;
        return query;
    }

    private static byte[] concat(byte[] first, byte[] second) {
        byte[] out = Arrays.copyOf(first, first.length + second.length);
        System.arraycopy(second, 0, out, first.length, second.length);
        return out;
    }
}
