package dev.fallstar.offline.bridge.tests;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Queue;
import java.util.Set;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.PacketDispatcher;
import dev.fallstar.offline.bridge.core.TcpEngine;
import dev.fallstar.offline.bridge.core.TcpSegment;
import dev.fallstar.offline.bridge.core.UdpDatagram;
import dev.fallstar.offline.bridge.core.UdpDnsProxy;

final class UdpDnsProxyTest {
    private static final int CLIENT_IP = IPv4Packet.address(10, 77, 0, 2);
    private static final int VPN_DNS_IP = IPv4Packet.address(10, 77, 0, 1);
    private static final int OTHER_DNS_IP = IPv4Packet.address(192, 0, 2, 53);
    private static final int CLIENT_PORT = 40000;

    static void run() throws Exception {
        testColdStartWithNoUpstream();
        testConcurrentQueriesAndRetry();
        testDropCountersAndClose();
        testDispatcherRouting();
    }

    private static void testColdStartWithNoUpstream() {
        Harness h = new Harness();
        h.send(VPN_DNS_IP, 53, DnsResponderTest.A_QUERY);
        Assert.arrayEquals(DnsResponderTest.A_REPLY, readReply(h.udpReplies.poll(), VPN_DNS_IP),
                "无可用上游时，真实分发器应回送本地目标 A 应答");

        // 原查询可能仍发往缓存的 resolver 地址，回包依然走原目的地址。
        h.send(OTHER_DNS_IP, 53, DnsResponderTest.A_QUERY);
        Assert.arrayEquals(DnsResponderTest.A_REPLY, readReply(h.udpReplies.poll(), OTHER_DNS_IP),
                "查询至另一地址仍以其原目的地址为回包源");
        Assert.equals(2, h.logs.size(), "两次 A 本地命中有日志");
        Assert.isTrue(h.logs.peek().contains("qtype=1"), "日志有数字类型");
    }

    private static void testConcurrentQueriesAndRetry() throws Exception {
        Harness h = new Harness();
        byte[] aaaaQuery = DnsResponderTest.query("elpis.17995cdn.com", 28, 1, 0xabcd);
        ExecutorService workers = Executors.newFixedThreadPool(2);
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> a = workers.submit(() -> {
                awaitStart(ready, start);
                h.send(VPN_DNS_IP, 53, DnsResponderTest.A_QUERY);
            });
            Future<?> aaaa = workers.submit(() -> {
                awaitStart(ready, start);
                h.send(VPN_DNS_IP, 53, aaaaQuery);
            });
            Assert.isTrue(ready.await(2, TimeUnit.SECONDS), "A/AAAA 两个发送线程就绪");
            start.countDown();
            a.get(2, TimeUnit.SECONDS);
            aaaa.get(2, TimeUnit.SECONDS);
        } finally {
            workers.shutdownNow();
        }

        Set<Integer> replyIds = new HashSet<>();
        for (int i = 0; i < 2; i++) {
            byte[] response = readReply(h.udpReplies.poll(), VPN_DNS_IP);
            int id = DnsResponderTest.u16(response, 0);
            if (id == 0x1234) {
                Assert.arrayEquals(DnsResponderTest.A_REPLY, response, "独立的 A 应答");
            } else {
                Assert.equals(0xabcd, id, "同一五元组并发仍保留各自请求 ID");
                DnsResponderTest.assertEmptyAnswer(aaaaQuery, response, 0);
            }
            Assert.isTrue(replyIds.add(id), "并发请求各收到一份应答");
        }
        Assert.equals(null, h.udpReplies.poll(), "两个请求只收到两个应答");
        h.send(VPN_DNS_IP, 53, DnsResponderTest.A_QUERY);
        Assert.arrayEquals(DnsResponderTest.A_REPLY, readReply(h.udpReplies.poll(), VPN_DNS_IP),
                "同包重试独立应答");
        Assert.isTrue(h.proxy.stats().contains("dnsA=2 dnsNoData=1"), "分别统计 A 和无数据");
    }

    private static void awaitStart(CountDownLatch ready, CountDownLatch start) {
        ready.countDown();
        try {
            Assert.isTrue(start.await(2, TimeUnit.SECONDS), "并发起点已释放");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AssertionError(e);
        }
    }

    private static void testDropCountersAndClose() {
        Harness h = new Harness();
        h.send(VPN_DNS_IP, 12345, DnsResponderTest.A_QUERY);
        h.send(VPN_DNS_IP, 53, new byte[10]);
        byte[] invalidUdp = IPv4Packet.build(CLIENT_IP, VPN_DNS_IP, IPv4Packet.PROTO_UDP,
                new byte[7], 0, 7, 0, 64);
        h.dispatcher.onPacket(invalidUdp, invalidUdp.length);
        Assert.equals(null, h.udpReplies.poll(), "非 53 UDP、坏 DNS、坏 UDP 都不给 DNS 应答");

        byte[] refused = DnsResponderTest.query("example.com", 1, 1, 0x1234);
        h.send(VPN_DNS_IP, 53, refused);
        DnsResponderTest.assertEmptyAnswer(refused, readReply(h.udpReplies.poll(), VPN_DNS_IP), 5);
        String stats = h.proxy.stats();
        for (String expected : new String[]{"dnsRefused=1", "dnsMalformed=1",
                "udpMalformed=1", "nonDnsUdpDrop=1"}) {
            Assert.isTrue(stats.contains(expected), "分开计数 " + expected);
        }

        h.proxy.closeAll();
        h.send(VPN_DNS_IP, 53, DnsResponderTest.A_QUERY);
        Assert.equals(null, h.udpReplies.poll(), "关闭后不再写回 TUN");
    }

    private static void testDispatcherRouting() {
        Harness h = new Harness();
        sendSyn(h.dispatcher, 853);
        Assert.equals(0, h.engine.flowCount(), "TCP 853 不建立转发流");
        byte[] reset = h.tcpReplies.poll();
        Assert.isTrue(reset != null, "TCP 853 快速返回 RST");
        IPv4Packet ip = IPv4Packet.parse(reset, reset.length);
        Assert.isTrue(TcpSegment.parse(reset, ip.payloadOffset, ip.payloadLength)
                .hasFlag(TcpSegment.RST), "TCP 853 回包带 RST");

        sendSyn(h.dispatcher, 443);
        Assert.equals(1, h.engine.flowCount(), "TCP 443 仍交原引擎等待 SNI");

        byte[] icmp = IPv4Packet.build(CLIENT_IP, VPN_DNS_IP, 1, new byte[8], 0, 8, 0, 64);
        h.dispatcher.onPacket(icmp, icmp.length);
        Assert.isTrue(h.dispatcher.stats().contains("otherDrop=1"), "其他协议丢弃计数");
        h.engine.closeAll();
    }

    private static void sendSyn(PacketDispatcher dispatcher, int port) {
        int target = IPv4Packet.address(198, 18, 0, 1);
        byte[] tcp = TcpSegment.build(CLIENT_PORT, port, 1000, 0, TcpSegment.SYN, 65535,
                null, 0, 0, CLIENT_IP, target, 1460);
        byte[] syn = IPv4Packet.build(CLIENT_IP, target, IPv4Packet.PROTO_TCP,
                tcp, 0, tcp.length, 0, 64);
        dispatcher.onPacket(syn, syn.length);
    }

    private static byte[] readReply(byte[] reply, int expectedSource) {
        Assert.isTrue(reply != null, "收到本地 TUN 回包");
        IPv4Packet ip = IPv4Packet.parse(reply, reply.length);
        Assert.isTrue(ip != null, "回包是合法 IPv4");
        Assert.equals(IPv4Packet.PROTO_UDP, ip.protocol, "回复协议是 UDP");
        Assert.equals(expectedSource, ip.src, "回包源 IP 为查询目的地址");
        Assert.equals(CLIENT_IP, ip.dst, "回包目的 IP 为查询源地址");
        UdpDatagram udp = UdpDatagram.parse(reply, ip.payloadOffset, ip.payloadLength);
        Assert.isTrue(udp != null, "回包是合法 UDP");
        Assert.equals(53, udp.srcPort, "回包源端口 53");
        Assert.equals(CLIENT_PORT, udp.dstPort, "回包目的端口为客户端端口");
        Assert.equals(0, IPv4Packet.transportChecksum(ip.src, ip.dst, IPv4Packet.PROTO_UDP,
                reply, ip.payloadOffset, udp.payloadLength + 8), "UDP 校验和有效");
        Assert.equals(0, IPv4Packet.checksum(reply, 0, ip.headerLength), "IPv4 首部校验和有效");
        return Arrays.copyOfRange(reply, udp.payloadOffset, udp.payloadOffset + udp.payloadLength);
    }

    private static final class Harness {
        final Queue<byte[]> udpReplies = new ConcurrentLinkedQueue<>();
        final Queue<byte[]> tcpReplies = new ConcurrentLinkedQueue<>();
        final Queue<String> logs = new ConcurrentLinkedQueue<>();
        final UdpDnsProxy proxy = new UdpDnsProxy(DnsResponderTest.responder(),
                udpReplies::add, logs::add);
        final TcpEngine engine = new TcpEngine("elpis.17995cdn.com", 443,
                tcpReplies::add, () -> {
                    throw new AssertionError("未通过 SNI 检查时不建立 TCP 回环连接");
                }, logs::add, new TcpEngineTest.FakeTime(), 60000);
        final PacketDispatcher dispatcher = new PacketDispatcher(engine, proxy, logs::add);

        void send(int server, int port, byte[] payload) {
            byte[] udp = UdpDatagram.build(CLIENT_PORT, port, payload, 0, payload.length,
                    CLIENT_IP, server);
            byte[] packet = IPv4Packet.build(CLIENT_IP, server, IPv4Packet.PROTO_UDP,
                    udp, 0, udp.length, 0, 64);
            dispatcher.onPacket(packet, packet.length);
        }
    }
}
