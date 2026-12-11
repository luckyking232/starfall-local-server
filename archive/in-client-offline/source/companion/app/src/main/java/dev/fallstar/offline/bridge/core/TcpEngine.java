package dev.fallstar.offline.bridge.core;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Socket;
import java.util.ArrayDeque;
import java.util.HashMap;
import java.util.Iterator;
import java.util.LinkedList;
import java.util.Map;
import java.util.Random;

/**
 * 用户态最小 TCP 终止引擎：在 TUN 上接收游戏发出的 TCP 连接，
 * 仅在 TLS ClientHello 的 SNI 与目标域名一致时，把字节流转发到本机
 * 回环地址上的 TLS 服务；其余连接一律 RST 快速失败，不做整机代理。
 *
 * 线程模型：所有状态变更都在引擎监视器内完成；TUN 读线程调用
 * {@link #onPacket}，上游读线程回调 onUpstream*，定时器调用 {@link #tick}。
 */
public final class TcpEngine {
    public interface Transport {
        void writePacket(byte[] ipPacket);
    }

    /** 建立到本机 TLS 服务的连接；实现方负责在 connect 前调用 VpnService.protect()。 */
    public interface UpstreamConnector {
        Socket connect() throws IOException;
    }

    public interface LogSink {
        void log(String message);
    }

    public interface TimeSource {
        long now();

        static TimeSource system() {
            return new TimeSource() {
                @Override
                public long now() {
                    return System.currentTimeMillis();
                }
            };
        }
    }

    private static final int OUR_MSS = 1460;
    private static final int OUR_WINDOW = 65535;
    private static final int MAX_RETRIES = 8;
    private static final int MAX_SYN_RETRIES = 5;
    private static final long SYN_RETRY_MS = 1000;
    private static final long SYN_TIMEOUT_MS = 10_000;
    private static final int MAX_HELLO_BYTES = 65536;

    private final String targetHost;
    private final int targetPort;
    private final Transport transport;
    private final UpstreamConnector connector;
    private final LogSink log;
    private final TimeSource time;
    private final long idleTimeoutMs;
    private final Random random = new Random();

    private final Map<FlowKey, Flow> flows = new HashMap<>();

    private int statPacketsIn;
    private int statForwarded;
    private int statRejected;
    private int statRstSent;

    public TcpEngine(String targetHost, int targetPort, Transport transport,
                     UpstreamConnector connector, LogSink log, TimeSource time, long idleTimeoutMs) {
        this.targetHost = targetHost;
        this.targetPort = targetPort;
        this.transport = transport;
        this.connector = connector;
        this.log = log;
        this.time = time;
        this.idleTimeoutMs = idleTimeoutMs;
    }

    public synchronized int flowCount() {
        return flows.size();
    }

    public synchronized String stats() {
        return "in=" + statPacketsIn + " fwd=" + statForwarded + " rej=" + statRejected
                + " rst=" + statRstSent + " flows=" + flows.size();
    }

    static long add32(long seq, long delta) {
        return (seq + delta) & 0xffffffffL;
    }

    static boolean seqBefore(long a, long b) {
        return ((a - b) & 0xffffffffL) > 0x7fffffffL;
    }

    static boolean seqBeforeEq(long a, long b) {
        return a == b || seqBefore(a, b);
    }

    private static long rto(int retries) {
        return Math.min(300L << Math.min(retries, 4), 3000L);
    }

    public void onPacket(byte[] buf, int len) {
        synchronized (this) {
            statPacketsIn++;
            IPv4Packet ip = IPv4Packet.parse(buf, len);
            if (ip == null || ip.protocol != IPv4Packet.PROTO_TCP || ip.fragmented) {
                return; // 非 TCP 或分片报文：丢弃（本 VPN 只承载目标域名的 TCP 443）
            }
            TcpSegment seg = TcpSegment.parse(buf, ip.payloadOffset, ip.payloadLength);
            if (seg == null) {
                return;
            }
            FlowKey key = new FlowKey(ip.src, seg.srcPort, ip.dst, seg.dstPort);
            Flow flow = flows.get(key);
            if (flow == null) {
                handleNoFlow(key, seg);
            } else {
                handleSegment(flow, seg, buf);
            }
        }
    }

    private void handleNoFlow(FlowKey key, TcpSegment seg) {
        if (seg.hasFlag(TcpSegment.RST)) {
            return;
        }
        if (seg.hasFlag(TcpSegment.SYN) && !seg.hasFlag(TcpSegment.ACK) && seg.dstPort == targetPort) {
            Flow flow = new Flow(key);
            flow.rcvNxt = add32(seg.seq, 1);
            flow.sndUna = flow.isn;
            flow.sndNxt = add32(flow.isn, 1);
            flow.peerWindow = seg.window;
            flow.peerMss = seg.mssOption > 0 ? Math.min(seg.mssOption, OUR_MSS) : 536;
            flow.lastActivity = time.now();
            flows.put(key, flow);
            sendSynAck(flow);
            return;
        }
        sendRst(key, seg); // 非目标连接：快速失败
    }

    private void handleSegment(Flow flow, TcpSegment seg, byte[] buf) {
        flow.lastActivity = time.now();
        if (seg.hasFlag(TcpSegment.RST)) {
            removeFlow(flow, "client RST");
            return;
        }
        if (seg.hasFlag(TcpSegment.SYN)) {
            if (flow.state == State.SYN_RECEIVED && add32(seg.seq, 1) == flow.rcvNxt) {
                sendSynAck(flow); // SYN 重传
            } else {
                sendRst(flow.key, seg);
                removeFlow(flow, "unexpected SYN");
            }
            return;
        }

        processAck(flow, seg);

        if (flow.state == State.SYN_RECEIVED) {
            if (flow.sndUna == flow.sndNxt) {
                flow.state = State.HELLO;
            } else {
                return; // SYN-ACK 尚未被确认
            }
        }

        if (seg.payloadLength > 0) {
            if (seqBefore(seg.seq, flow.rcvNxt)) {
                if (seqBeforeEq(add32(seg.seq, seg.payloadLength), flow.rcvNxt)) {
                    sendAck(flow); // 完全重复
                    return;
                }
                deliverPayload(flow, seg, buf, (int) ((flow.rcvNxt - seg.seq) & 0xffffffffL));
            } else if (seg.seq == flow.rcvNxt) {
                deliverPayload(flow, seg, buf, 0);
            } else {
                sendAck(flow); // 乱序：重复 ACK，等待重传
                return;
            }
        }

        if (seg.hasFlag(TcpSegment.FIN) && add32(seg.seq, seg.payloadLength) == flow.rcvNxt) {
            flow.rcvNxt = add32(flow.rcvNxt, 1);
            sendAck(flow);
            flow.clientFin = true;
            onClientFin(flow);
        }
        maybeRemoveClosed(flow);
    }

    private void deliverPayload(Flow flow, TcpSegment seg, byte[] buf, int trim) {
        int off = seg.payloadOffset + trim;
        int len = seg.payloadLength - trim;
        flow.rcvNxt = add32(flow.rcvNxt, len);
        sendAck(flow);
        if (flow.state == State.HELLO) {
            flow.helloBytes.write(buf, off, len);
            flow.sni.feed(buf, off, len);
            SniExtractor.Result result = flow.sni.poll();
            if (result.status == SniExtractor.Status.FOUND) {
                if (result.host != null && result.host.equalsIgnoreCase(targetHost)) {
                    openUpstream(flow);
                } else {
                    statRejected++;
                    log.log("拒绝：SNI=" + result.host + " 非目标域名 " + targetHost + "，" + flow.key);
                    abortFlow(flow, "sni mismatch");
                }
            } else if (result.status == SniExtractor.Status.NO_SNI
                    || result.status == SniExtractor.Status.NOT_TLS) {
                statRejected++;
                log.log("拒绝：非 TLS 或无 SNI，" + flow.key);
                abortFlow(flow, "no sni");
            } else if (flow.helloBytes.size() > MAX_HELLO_BYTES) {
                statRejected++;
                abortFlow(flow, "hello too large");
            }
        } else if (flow.state == State.STREAM) {
            try {
                flow.upstreamOut.write(buf, off, len);
                flow.upstreamOut.flush();
            } catch (IOException e) {
                log.log("上游写入失败：" + e + "，" + flow.key);
                abortFlow(flow, "upstream write");
            }
        }
    }

    private void openUpstream(Flow flow) {
        try {
            flow.upstream = connector.connect();
            flow.upstreamOut = flow.upstream.getOutputStream();
            flow.upstreamOut.write(flow.helloBytes.toByteArray());
            flow.upstreamOut.flush();
            flow.state = State.STREAM;
            statForwarded++;
            log.log("放行：" + flow.key + " SNI 匹配 " + targetHost + "，转本机 TLS 服务");
            flow.upstreamReader = new Thread(new UpstreamReader(flow), "bridge-upstream-" + flow.key.clientPort);
            flow.upstreamReader.setDaemon(true);
            flow.upstreamReader.start();
        } catch (IOException e) {
            statRejected++;
            log.log("本机 TLS 服务连接失败：" + e + "，" + flow.key);
            abortFlow(flow, "upstream connect");
        }
    }

    private final class UpstreamReader implements Runnable {
        private final Flow flow;

        UpstreamReader(Flow flow) {
            this.flow = flow;
        }

        @Override
        public void run() {
            byte[] buf = new byte[16384];
            try {
                InputStream in = flow.upstream.getInputStream();
                while (true) {
                    int n = in.read(buf);
                    if (n < 0) {
                        break;
                    }
                    onUpstreamData(flow, buf, n);
                }
                onUpstreamEof(flow);
            } catch (IOException e) {
                onUpstreamError(flow, e);
            }
        }
    }

    private void onUpstreamData(Flow flow, byte[] data, int len) {
        synchronized (this) {
            if (flow.dead || flow.ourFinSent) {
                return;
            }
            flow.lastActivity = time.now();
            byte[] copy = new byte[len];
            System.arraycopy(data, 0, copy, 0, len);
            flow.pending.addLast(copy);
            flushPending(flow);
        }
    }

    private void onUpstreamEof(Flow flow) {
        synchronized (this) {
            if (flow.dead) {
                return;
            }
            flow.upstreamEof = true;
            flushPending(flow); // 数据发完后补 FIN
            maybeRemoveClosed(flow);
        }
    }

    private void onUpstreamError(Flow flow, IOException e) {
        synchronized (this) {
            if (!flow.dead) {
                log.log("上游读取异常：" + e + "，" + flow.key);
                abortFlow(flow, "upstream error");
            }
        }
    }

    private void onClientFin(Flow flow) {
        if (flow.state == State.STREAM && flow.upstream != null) {
            try {
                flow.upstream.shutdownOutput();
            } catch (IOException ignored) {
                // 上游可能已关闭
            }
        } else if (flow.state == State.HELLO) {
            abortFlow(flow, "client fin during hello");
        }
    }

    /** 持有引擎锁时调用：把待发送数据按 MSS 与对端窗口切分发出。 */
    private void flushPending(Flow flow) {
        if (flow.dead) {
            return;
        }
        long inFlight = (flow.sndNxt - flow.sndUna) & 0xffffffffL;
        while (!flow.pending.isEmpty()) {
            byte[] head = flow.pending.peekFirst();
            long windowLeft = flow.peerWindow > inFlight ? flow.peerWindow - inFlight : 0;
            int chunk = (int) Math.min(Math.min(head.length, flow.peerMss), Math.min(windowLeft, 65535));
            if (chunk <= 0) {
                return; // 窗口已满，等 ACK
            }
            flow.pending.removeFirst();
            if (chunk < head.length) {
                byte[] rest = new byte[head.length - chunk];
                System.arraycopy(head, chunk, rest, 0, rest.length);
                flow.pending.addFirst(rest);
                head = java.util.Arrays.copyOf(head, chunk);
            }
            OutSeg seg = new OutSeg(flow.sndNxt, head, TcpSegment.PSH | TcpSegment.ACK);
            flow.sndNxt = add32(flow.sndNxt, chunk);
            flow.unacked.addLast(seg);
            transmit(flow, seg);
            inFlight = (flow.sndNxt - flow.sndUna) & 0xffffffffL;
        }
        if (flow.upstreamEof && flow.pending.isEmpty() && !flow.ourFinSent) {
            flow.ourFinSent = true;
            flow.ourFinSeq = flow.sndNxt;
            OutSeg fin = new OutSeg(flow.sndNxt, new byte[0], TcpSegment.FIN | TcpSegment.ACK);
            flow.sndNxt = add32(flow.sndNxt, 1);
            flow.unacked.addLast(fin);
            transmit(flow, fin);
        }
    }

    private void processAck(Flow flow, TcpSegment seg) {
        if (!seg.hasFlag(TcpSegment.ACK)) {
            return;
        }
        flow.peerWindow = seg.window;
        long ack = seg.ack;
        if (seqBefore(flow.sndUna, ack) && seqBeforeEq(ack, flow.sndNxt)) {
            flow.sndUna = ack;
            while (!flow.unacked.isEmpty()) {
                OutSeg head = flow.unacked.peekFirst();
                long segEnd = add32(head.seq, head.data.length + ((head.flags & TcpSegment.FIN) != 0 ? 1 : 0));
                if (seqBeforeEq(segEnd, ack)) {
                    flow.unacked.removeFirst();
                } else {
                    break;
                }
            }
            if (flow.ourFinSent && seqBeforeEq(add32(flow.ourFinSeq, 1), ack)) {
                flow.ourFinAcked = true;
            }
        }
        flushPending(flow);
        maybeRemoveClosed(flow);
    }

    private void maybeRemoveClosed(Flow flow) {
        if (flow.clientFin && flow.ourFinAcked) {
            removeFlow(flow, "closed");
        }
    }

    /** 周期任务：SYN-ACK 重发、数据重传与空闲超时。 */
    public void tick() {
        synchronized (this) {
            long now = time.now();
            Iterator<Map.Entry<FlowKey, Flow>> it = flows.entrySet().iterator();
            while (it.hasNext()) {
                Flow flow = it.next().getValue();
                if (flow.state == State.SYN_RECEIVED) {
                    if (now - flow.lastActivity > SYN_TIMEOUT_MS) {
                        it.remove();
                        continue;
                    }
                    if (now - flow.lastSynAckAt >= SYN_RETRY_MS && flow.synRetries < MAX_SYN_RETRIES) {
                        sendSynAck(flow);
                    }
                    continue;
                }
                if (now - flow.lastActivity > idleTimeoutMs) {
                    sendRstToClient(flow);
                    it.remove();
                    closeUpstream(flow);
                    continue;
                }
                OutSeg head = flow.unacked.peekFirst();
                if (head != null && now - head.lastSent >= rto(head.retries)) {
                    head.retries++;
                    if (head.retries > MAX_RETRIES) {
                        sendRstToClient(flow);
                        it.remove();
                        closeUpstream(flow);
                        continue;
                    }
                    head.lastSent = now;
                    transmit(flow, head);
                }
            }
        }
    }

    public synchronized void closeAll() {
        for (Flow flow : flows.values()) {
            flow.dead = true;
            closeUpstream(flow);
        }
        flows.clear();
    }

    private void abortFlow(Flow flow, String reason) {
        sendRstToClient(flow);
        removeFlow(flow, reason);
    }

    private void removeFlow(Flow flow, String reason) {
        if (flow.dead) {
            return;
        }
        flow.dead = true;
        flows.remove(flow.key);
        closeUpstream(flow);
        log.log("关闭流（" + reason + "）：" + flow.key);
    }

    private static void closeUpstream(Flow flow) {
        if (flow.upstream != null) {
            try {
                flow.upstream.close();
            } catch (IOException ignored) {
                // 忽略关闭异常
            }
        }
    }

    private void sendSynAck(Flow flow) {
        byte[] tcp = TcpSegment.build(flow.key.serverPort, flow.key.clientPort,
                flow.isn, flow.rcvNxt, TcpSegment.SYN | TcpSegment.ACK, OUR_WINDOW,
                null, 0, 0, flow.key.serverIp, flow.key.clientIp, OUR_MSS);
        transport.writePacket(IPv4Packet.build(flow.key.serverIp, flow.key.clientIp,
                IPv4Packet.PROTO_TCP, tcp, 0, tcp.length, 0, 64));
        flow.synRetries++;
        flow.lastSynAckAt = time.now();
    }

    private void sendAck(Flow flow) {
        byte[] tcp = TcpSegment.build(flow.key.serverPort, flow.key.clientPort,
                flow.sndNxt, flow.rcvNxt, TcpSegment.ACK, OUR_WINDOW,
                null, 0, 0, flow.key.serverIp, flow.key.clientIp, -1);
        transport.writePacket(IPv4Packet.build(flow.key.serverIp, flow.key.clientIp,
                IPv4Packet.PROTO_TCP, tcp, 0, tcp.length, 0, 64));
    }

    private void sendRstToClient(Flow flow) {
        byte[] tcp = TcpSegment.build(flow.key.serverPort, flow.key.clientPort,
                flow.sndNxt, flow.rcvNxt, TcpSegment.RST | TcpSegment.ACK, 0,
                null, 0, 0, flow.key.serverIp, flow.key.clientIp, -1);
        transport.writePacket(IPv4Packet.build(flow.key.serverIp, flow.key.clientIp,
                IPv4Packet.PROTO_TCP, tcp, 0, tcp.length, 0, 64));
        statRstSent++;
    }

    private void sendRst(FlowKey key, TcpSegment seg) {
        long seq;
        long ack;
        int flags;
        if (seg.hasFlag(TcpSegment.ACK)) {
            seq = seg.ack;
            ack = 0;
            flags = TcpSegment.RST;
        } else {
            seq = 0;
            ack = add32(seg.seq, seg.payloadLength + (seg.hasFlag(TcpSegment.SYN) ? 1 : 0));
            flags = TcpSegment.RST | TcpSegment.ACK;
        }
        byte[] tcp = TcpSegment.build(key.serverPort, key.clientPort, seq, ack, flags, 0,
                null, 0, 0, key.serverIp, key.clientIp, -1);
        transport.writePacket(IPv4Packet.build(key.serverIp, key.clientIp,
                IPv4Packet.PROTO_TCP, tcp, 0, tcp.length, 0, 64));
        statRstSent++;
    }

    private void transmit(Flow flow, OutSeg seg) {
        byte[] tcp = TcpSegment.build(flow.key.serverPort, flow.key.clientPort,
                seg.seq, flow.rcvNxt, seg.flags, OUR_WINDOW,
                seg.data, 0, seg.data.length, flow.key.serverIp, flow.key.clientIp, -1);
        transport.writePacket(IPv4Packet.build(flow.key.serverIp, flow.key.clientIp,
                IPv4Packet.PROTO_TCP, tcp, 0, tcp.length, 0, 64));
        if (seg.lastSent == 0) {
            seg.lastSent = time.now();
        }
    }

    private enum State { SYN_RECEIVED, HELLO, STREAM }

    private static final class OutSeg {
        final long seq;
        final byte[] data;
        final int flags;
        long lastSent;
        int retries;

        OutSeg(long seq, byte[] data, int flags) {
            this.seq = seq;
            this.data = data;
            this.flags = flags;
        }
    }

    private final class Flow {
        final FlowKey key;
        final long isn = random.nextInt() & 0xffffffffL;
        State state = State.SYN_RECEIVED;
        long rcvNxt;
        long sndUna;
        long sndNxt;
        int peerWindow;
        int peerMss = OUR_MSS;
        long lastActivity;
        long lastSynAckAt;
        int synRetries;
        boolean dead;
        boolean clientFin;
        boolean upstreamEof;
        boolean ourFinSent;
        boolean ourFinAcked;
        long ourFinSeq;
        final SniExtractor sni = new SniExtractor();
        final ByteArrayOutputStream helloBytes = new ByteArrayOutputStream();
        Socket upstream;
        OutputStream upstreamOut;
        Thread upstreamReader;
        final LinkedList<OutSeg> unacked = new LinkedList<>();
        final ArrayDeque<byte[]> pending = new ArrayDeque<>();

        Flow(FlowKey key) {
            this.key = key;
        }
    }
}
