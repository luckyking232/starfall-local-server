package dev.fallstar.offline.bridge.tests;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.ServerSocket;
import java.net.Socket;
import java.util.LinkedList;

import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.TcpEngine;
import dev.fallstar.offline.bridge.core.TcpSegment;

final class TcpEngineTest {
    private static final int CLIENT_IP = IPv4Packet.address(10, 77, 0, 2);
    private static final int SERVER_IP = IPv4Packet.address(203, 0, 113, 10);
    private static final String HELLO_SNI =
            "16030100510100004d0303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f0000041301130201000020000000170015000012656c7069732e313739393563646e2e636f6d0010000200";
    private static final String HELLO_OTHER =
            "160301004a010000460303000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f000004130113020100001900000010000e00000b6578616d706c652e636f6d0010000200";

    static void run() throws Exception {
        testHandshakeForwardAndClose();
        testSniMismatchRst();
        testNonTlsRst();
        testOutOfOrderAndDuplicate();
        testRetransmit();
        testIdleTimeout();
        testRstFromClient();
    }

    private static void testHandshakeForwardAndClose() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            byte[] hello = Assert.hex(HELLO_SNI);
            h.sendData(hello);
            h.awaitReceived(hello.length, 3000);
            Assert.arrayEquals(hello, h.received(), "ClientHello 经引擎转发并回显");
            Assert.equals(1, echo.acceptCount(), "上游仅建立一条连接");

            byte[] get = "GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n\r\n"
                    .getBytes(java.nio.charset.StandardCharsets.US_ASCII);
            h.sendData(get);
            h.awaitReceived(hello.length + get.length, 3000);
            Assert.equals(hello.length + get.length, h.received().length, "第二段数据回显");

            echo.closeClient();
            h.awaitFin(3000);
            h.sendFin();
            h.awaitFlowCount(0, 3000);
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testSniMismatchRst() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            h.sendData(Assert.hex(HELLO_OTHER));
            h.awaitRst(3000);
            h.awaitFlowCount(0, 3000);
            Assert.equals(0, echo.acceptCount(), "SNI 不匹配时不得连接上游");
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testNonTlsRst() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            h.sendData("hello".getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            h.awaitRst(3000);
            h.awaitFlowCount(0, 3000);
            Assert.equals(0, echo.acceptCount(), "非 TLS 流量不得连接上游");
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testOutOfOrderAndDuplicate() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            byte[] hello = Assert.hex(HELLO_SNI);
            h.sendData(hello);
            h.awaitReceived(hello.length, 3000);
            long base = h.clientSeq;

            // 乱序：跳过 10 字节
            h.sendRaw(base + 10, "JUNKJUNKJU".getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            h.drainAll();
            Assert.equals(base, h.lastAckFromEngine(), "乱序段只得到重复 ACK");
            Assert.equals(hello.length, h.received().length, "乱序段未投递上游");

            // 完全重复：重发已确认数据
            h.sendRaw(base - hello.length, hello);
            h.drainAll();
            Thread.sleep(200);
            Assert.equals(hello.length, h.received().length, "重复段未重复投递");

            // 正常在序数据仍可投递
            h.sendData("OK".getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            h.awaitReceived(hello.length + 2, 3000);
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testRetransmit() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            byte[] hello = Assert.hex(HELLO_SNI);
            h.transport.dropNextData = true; // 丢掉引擎回传的第一个数据包
            h.sendData(hello);
            Thread.sleep(300);
            h.drainAll();
            Assert.equals(0, h.received().length, "首个数据包已丢弃");
            h.time.advance(400);
            h.engine.tick();
            h.awaitReceived(hello.length, 3000);
            Assert.arrayEquals(hello, h.received(), "RTO 后重传成功");
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testIdleTimeout() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            Assert.equals(1, h.engine.flowCount(), "握手后流存在");
            h.time.advance(61_000);
            h.engine.tick();
            h.awaitFlowCount(0, 3000);
            Assert.isTrue(h.rstSeen, "空闲超时后收到 RST");
        } finally {
            h.close();
            echo.close();
        }
    }

    private static void testRstFromClient() throws Exception {
        EchoServer echo = new EchoServer();
        Harness h = new Harness(echo.connector());
        try {
            h.handshake();
            byte[] hello = Assert.hex(HELLO_SNI);
            h.sendData(hello);
            h.awaitReceived(hello.length, 3000);
            h.sendRst();
            h.awaitFlowCount(0, 3000);
        } finally {
            h.close();
            echo.close();
        }
    }

    /** 可控时钟（同时实现 TCP 引擎与 DNS 代理的 TimeSource）。 */
    static final class FakeTime implements TcpEngine.TimeSource {
        private long now;

        @Override
        public long now() {
            return now;
        }

        void advance(long ms) {
            now += ms;
        }
    }

    static final class QueueTransport implements TcpEngine.Transport {
        final LinkedList<byte[]> outbox = new LinkedList<>();
        boolean dropNextData;

        @Override
        public synchronized void writePacket(byte[] ipPacket) {
            if (dropNextData) {
                IPv4Packet ip = IPv4Packet.parse(ipPacket, ipPacket.length);
                if (ip != null && ip.protocol == IPv4Packet.PROTO_TCP) {
                    TcpSegment seg = TcpSegment.parse(ipPacket, ip.payloadOffset, ip.payloadLength);
                    if (seg != null && seg.payloadLength > 0) {
                        dropNextData = false;
                        return;
                    }
                }
            }
            outbox.add(ipPacket);
        }

        synchronized byte[] poll() {
            return outbox.poll();
        }
    }

    /** 回显上游：接受一条连接，读到什么回什么。 */
    static final class EchoServer {
        private final ServerSocket server;
        private volatile Socket client;
        private volatile int acceptCount;
        private final Thread thread;

        EchoServer() throws IOException {
            server = new ServerSocket(0, 1, java.net.InetAddress.getByName("127.0.0.1"));
            thread = new Thread(new Runnable() {
                @Override
                public void run() {
                    try {
                        client = server.accept();
                        acceptCount++;
                        InputStream in = client.getInputStream();
                        OutputStream out = client.getOutputStream();
                        byte[] buf = new byte[8192];
                        int n;
                        while ((n = in.read(buf)) >= 0) {
                            out.write(buf, 0, n);
                            out.flush();
                        }
                    } catch (IOException ignored) {
                        // 关闭即退出
                    }
                }
            }, "echo-server");
            thread.setDaemon(true);
            thread.start();
        }

        TcpEngine.UpstreamConnector connector() {
            return new TcpEngine.UpstreamConnector() {
                @Override
                public Socket connect() throws IOException {
                    return new Socket("127.0.0.1", server.getLocalPort());
                }
            };
        }

        int acceptCount() {
            return acceptCount;
        }

        void closeClient() throws IOException {
            if (client != null) {
                client.close();
            }
        }

        void close() throws IOException {
            server.close();
            closeClient();
        }
    }

    /** 脚本化 TCP 客户端：驱动引擎完成握手、数据、FIN/RST。 */
    static final class Harness {
        final TcpEngine engine;
        final QueueTransport transport = new QueueTransport();
        final FakeTime time = new FakeTime();
        final int clientPort = 45678;
        long clientSeq = 1000;
        long clientAck;
        private final ByteArrayOutputStream received = new ByteArrayOutputStream();
        boolean rstSeen;
        boolean finSeen;
        private long lastAck = -1;
        private boolean synAcked;

        Harness(TcpEngine.UpstreamConnector connector) {
            engine = new TcpEngine("elpis.17995cdn.com", 443, transport, connector,
                    new TcpEngine.LogSink() {
                        @Override
                        public void log(String message) {
                            if (System.getenv("BRIDGE_TEST_DEBUG") != null) {
                                System.out.println("[engine] " + message);
                            }
                        }
                    }, time, 60_000);
        }

        void handshake() {
            sendRaw(clientSeq, TcpSegment.SYN, null);
            clientSeq += 1; // SYN 占用一个序号；handleEnginePacket 已自动回 ACK
            drainAll();
            Assert.isTrue(synAcked, "收到 SYN-ACK");
        }

        void sendData(byte[] data) {
            sendRaw(clientSeq, TcpSegment.PSH | TcpSegment.ACK, data);
            clientSeq += data.length;
        }

        void sendRaw(long seq, int flags, byte[] payload) {
            sendRawSeq(seq, flags, payload);
        }

        void sendRaw(long seq, byte[] payload) {
            sendRawSeq(seq, TcpSegment.PSH | TcpSegment.ACK, payload);
        }

        private void sendRawSeq(long seq, int flags, byte[] payload) {
            int len = payload == null ? 0 : payload.length;
            byte[] tcp = TcpSegment.build(clientPort, 443, seq, clientAck, flags, 65535,
                    payload, 0, len, CLIENT_IP, SERVER_IP,
                    (flags & TcpSegment.SYN) != 0 ? 1460 : -1);
            byte[] ip = IPv4Packet.build(CLIENT_IP, SERVER_IP, IPv4Packet.PROTO_TCP, tcp, 0,
                    tcp.length, 0, 64);
            engine.onPacket(ip, ip.length);
            drainAll();
        }

        void sendFin() {
            sendRaw(clientSeq, TcpSegment.FIN | TcpSegment.ACK, null);
            clientSeq += 1;
        }

        void sendRst() {
            sendRaw(clientSeq, TcpSegment.RST | TcpSegment.ACK, null);
        }

        void drainAll() {
            byte[] packet;
            while ((packet = transport.poll()) != null) {
                handleEnginePacket(packet);
            }
        }

        private void handleEnginePacket(byte[] packet) {
            IPv4Packet ip = IPv4Packet.parse(packet, packet.length);
            if (ip == null) {
                return;
            }
            TcpSegment seg = TcpSegment.parse(packet, ip.payloadOffset, ip.payloadLength);
            if (seg == null) {
                return;
            }
            if (seg.hasFlag(TcpSegment.RST)) {
                rstSeen = true;
                return;
            }
            if (seg.hasFlag(TcpSegment.SYN)) {
                Assert.equals(1001, seg.ack, "SYN-ACK 确认客户端 ISN");
                clientAck = seg.seq + 1;
                synAcked = true;
            } else {
                if (seg.payloadLength > 0) {
                    Assert.equals(clientAck, seg.seq, "引擎数据按序到达");
                    received.write(packet, seg.payloadOffset, seg.payloadLength);
                    clientAck += seg.payloadLength;
                }
                if (seg.hasFlag(TcpSegment.FIN)) {
                    clientAck += 1;
                    finSeen = true;
                }
                if (seg.hasFlag(TcpSegment.ACK)) {
                    lastAck = seg.ack;
                }
            }
            // 对数据/FIN 回 ACK
            byte[] ack = TcpSegment.build(clientPort, 443, clientSeq, clientAck,
                    TcpSegment.ACK, 65535, null, 0, 0, CLIENT_IP, SERVER_IP, -1);
            byte[] ipAck = IPv4Packet.build(CLIENT_IP, SERVER_IP, IPv4Packet.PROTO_TCP,
                    ack, 0, ack.length, 0, 64);
            engine.onPacket(ipAck, ipAck.length);
        }

        long lastAckFromEngine() {
            drainAll();
            return lastAck;
        }

        byte[] received() {
            drainAll();
            return received.toByteArray();
        }

        void awaitReceived(int length, long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                drainAll();
                if (received.size() >= length) {
                    return;
                }
                Thread.sleep(10);
            }
            throw new AssertionError("等待引擎数据超时：期望 " + length + " 字节，实际 "
                    + received.size() + " 字节");
        }

        void awaitFin(long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                drainAll();
                if (finSeen) {
                    return;
                }
                Thread.sleep(10);
            }
            throw new AssertionError("等待引擎 FIN 超时");
        }

        void awaitRst(long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                drainAll();
                if (rstSeen) {
                    return;
                }
                Thread.sleep(10);
            }
            throw new AssertionError("等待引擎 RST 超时");
        }

        void awaitFlowCount(int count, long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                drainAll();
                if (engine.flowCount() == count) {
                    return;
                }
                Thread.sleep(10);
            }
            throw new AssertionError("等待流数量=" + count + " 超时，实际 " + engine.flowCount());
        }

        void close() {
            engine.closeAll();
        }
    }
}
