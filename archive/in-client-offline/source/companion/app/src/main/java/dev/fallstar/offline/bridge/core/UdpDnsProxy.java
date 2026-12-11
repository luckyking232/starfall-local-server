package dev.fallstar.offline.bridge.core;

/** 拦截 TUN 内 IPv4 UDP 53 并在同一报文路径上应答。 */
public final class UdpDnsProxy {
    private static final int DNS_PORT = 53;
    private static final int UDP_HEADER_LENGTH = 8;
    private static final int LOG_LIMIT = 3;

    public interface Transport {
        void writePacket(byte[] ipPacket);
    }

    public interface LogSink {
        void log(String message);
    }

    private final DnsResponder responder;
    private final Transport transport;
    private final LogSink log;
    private boolean closed;
    private long answers;
    private long noData;
    private long refused;
    private long badVersion;
    private long malformedDns;
    private long malformedUdp;
    private long nonDnsUdp;

    public UdpDnsProxy(DnsResponder responder, Transport transport, LogSink log) {
        this.responder = responder;
        this.transport = transport;
        this.log = log;
    }

    public synchronized void onPacket(byte[] buf, int len) {
        if (closed) {
            return;
        }
        IPv4Packet ip = IPv4Packet.parse(buf, len);
        if (ip == null || ip.protocol != IPv4Packet.PROTO_UDP) {
            return;
        }
        if (ip.fragmented) {
            malformedUdp++;
            return;
        }
        UdpDatagram udp = UdpDatagram.parse(buf, ip.payloadOffset, ip.payloadLength);
        if (udp == null || udp.payloadLength + UDP_HEADER_LENGTH != ip.payloadLength) {
            malformedUdp++;
            return;
        }
        if (udp.dstPort != DNS_PORT) {
            nonDnsUdp++;
            return;
        }
        if (udp.srcPort == 0) {
            malformedUdp++;
            return;
        }

        DnsResponder.Result result = responder.respond(buf, udp.payloadOffset, udp.payloadLength);
        long count;
        switch (result.status) {
            case ANSWER:
                count = ++answers;
                break;
            case NO_DATA:
                count = ++noData;
                break;
            case REFUSED:
                count = ++refused;
                break;
            case BAD_VERSION:
                count = ++badVersion;
                break;
            case MALFORMED:
            default:
                if (++malformedDns <= LOG_LIMIT) {
                    log.log("DNS 本地 MALFORMED upstream=0");
                }
                return;
        }

        byte[] reply = UdpDatagram.build(udp.dstPort, udp.srcPort, result.payload, 0,
                result.payload.length, ip.dst, ip.src);
        transport.writePacket(IPv4Packet.build(ip.dst, ip.src, IPv4Packet.PROTO_UDP,
                reply, 0, reply.length, 0, 64));
        if (count <= LOG_LIMIT) {
            log.log("DNS 本地 " + result.status + " qtype=" + result.queryType + " upstream=0");
        }
    }

    public synchronized String stats() {
        return "dns=local dnsA=" + answers + " dnsNoData=" + noData + " dnsRefused=" + refused
                + " dnsBadVersion=" + badVersion + " dnsMalformed=" + malformedDns
                + " udpMalformed=" + malformedUdp + " nonDnsUdpDrop=" + nonDnsUdp
                + " dnsUpstream=0";
    }

    public synchronized void closeAll() {
        closed = true;
    }
}
