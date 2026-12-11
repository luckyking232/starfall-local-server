import dev.fallstar.offline.bridge.core.DnsResponder;
import dev.fallstar.offline.bridge.core.IPv4Packet;
import java.util.HexFormat;

class EdnsDoProbe {
    public static void main(String[] args) {
        byte[] query = HexFormat.of().parseHex(
                "12340100000100000000000105656c70697308313739393563646e03636f6d0000010001"
                + "00002904d0000080000000");
        DnsResponder dns = new DnsResponder("elpis.17995cdn.com",
                IPv4Packet.address(198, 18, 0, 1));
        DnsResponder.Result result = dns.respond(query, 0, query.length);
        byte[] reply = result.payload;
        int queryDo = (query[query.length - 4] >>> 7) & 1;
        int replyDo = (reply[reply.length - 4] >>> 7) & 1;
        System.out.printf("status=%s queryDO=%d responseDO=%d OPT=%s%n",
                result.status, queryDo, replyDo,
                HexFormat.of().formatHex(reply, reply.length - 11, reply.length));
        if (queryDo != replyDo) {
            throw new AssertionError("RFC 6840 section 5.6 requires echoing DO");
        }
    }
}
