package dev.fallstar.offline.bridge.core;

/**
 * TUN 报文分发：TCP 交 TcpEngine（SNI 白名单不变），UDP 交 UdpDnsProxy
 * （仅 53 端口本地应答），其余协议丢弃并计数。
 */
public final class PacketDispatcher {
    public interface LogSink {
        void log(String message);
    }

    private final TcpEngine tcp;
    private final UdpDnsProxy dns;
    private final LogSink log;
    private int statOtherProtocols;

    public PacketDispatcher(TcpEngine tcp, UdpDnsProxy dns, LogSink log) {
        this.tcp = tcp;
        this.dns = dns;
        this.log = log;
    }

    public void onPacket(byte[] buf, int len) {
        IPv4Packet ip = IPv4Packet.parse(buf, len);
        if (ip == null) {
            return;
        }
        if (ip.protocol == IPv4Packet.PROTO_TCP) {
            tcp.onPacket(buf, len);
        } else if (ip.protocol == IPv4Packet.PROTO_UDP) {
            dns.onPacket(buf, len);
        } else {
            statOtherProtocols++;
            if (statOtherProtocols <= 3) {
                log.log("丢弃非 TCP/UDP 报文：协议 " + ip.protocol + "，"
                        + IPv4Packet.dotted(ip.src) + " → " + IPv4Packet.dotted(ip.dst));
            }
        }
    }

    public String stats() {
        return tcp.stats() + " | " + dns.stats() + " | otherDrop=" + statOtherProtocols;
    }
}
