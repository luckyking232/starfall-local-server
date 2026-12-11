package dev.fallstar.offline.bridge;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.ByteBuffer;
import java.security.SecureRandom;
import java.security.cert.X509Certificate;
import java.util.Arrays;

import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509TrustManager;

import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.UdpDatagram;

/**
 * 设备内自检：在本应用被 VPN 接管的前提下，真实解析目标域名，
 * 经 TUN→引擎→本机 TLS 服务走完整个回环转发链路，并校验返回字节
 * 与打包的 updateinfo.json 完全一致；另验证非目标 SNI 被快速拒绝。
 */
final class SelfTest {
    private SelfTest() {
    }

    static boolean run(BridgeVpnService service, String targetHost, int tlsPort,
                       InetSocketAddress dnsServer) {
        try {
            BridgeLog.log("[自检] 开始，目标 " + targetHost);
            byte[] expected = service.readAsset("updateinfo.json");
            BridgeLog.log("[自检] 内置 updateinfo.json " + expected.length + " 字节");

            InetAddress ipv4 = checkDnsOverTun(dnsServer, targetHost);
            if (ipv4 == null) {
                return false;
            }
            if (!checkDnsProxyPath(service, targetHost, dnsServer)) {
                return false;
            }

            if (!checkPositive(ipv4, targetHost, expected)) {
                return false;
            }
            if (!checkNegative(ipv4)) {
                return false;
            }
            BridgeLog.log("[自检] 全部通过（tlsPort=" + tlsPort + " 仅服务回环）");
            return true;
        } catch (Throwable t) {
            BridgeLog.log("[自检] 异常：" + t);
            return false;
        }
    }

    /**
     * 本应用向 VPN 登记的本地 DNS 发 UDP 查询，验证 TUN 回包后使用其 A 地址。
     */
    private static InetAddress checkDnsOverTun(InetSocketAddress dnsServer, String targetHost) {
        try (DatagramSocket socket = new DatagramSocket()) {
            byte[] query = buildDnsQuery(targetHost);
            socket.connect(dnsServer);
            socket.setSoTimeout(8000);
            socket.send(new DatagramPacket(query, query.length));
            InetAddress ip = receiveDnsA(socket, query);
            BridgeLog.log("[自检] 本地 DNS 通过：" + targetHost + " → " + ip.getHostAddress());
            return ip;
        } catch (Exception e) {
            BridgeLog.log("[自检] DNS 失败：" + e);
            return null;
        }
    }

    /**
     * 直接向分发器注入 UDP 53 查询，并在绑定到 TUN 地址的套接字读取本地应答。
     */
    private static boolean checkDnsProxyPath(BridgeVpnService service, String targetHost,
                                             InetSocketAddress dnsServer) {
        try (DatagramSocket socket = new DatagramSocket(null)) {
            byte[] query = buildDnsQuery(targetHost);
            int clientPort = 40000 + new java.util.Random().nextInt(20000);
            InetAddress tunAddress = InetAddress.getByName(BridgeVpnService.TUN_ADDRESS);
            socket.bind(new InetSocketAddress(tunAddress, clientPort));
            socket.connect(dnsServer);
            socket.setSoTimeout(8000);

            int tunIp = ByteBuffer.wrap(tunAddress.getAddress()).getInt();
            int dnsIp = ByteBuffer.wrap(dnsServer.getAddress().getAddress()).getInt();
            byte[] udp = UdpDatagram.build(clientPort, dnsServer.getPort(),
                    query, 0, query.length, tunIp, dnsIp);
            byte[] ipPacket = IPv4Packet.build(tunIp, dnsIp, IPv4Packet.PROTO_UDP,
                    udp, 0, udp.length, 0, 64);
            service.injectForTest(ipPacket);

            InetAddress ip = receiveDnsA(socket, query);
            BridgeLog.log("[自检] DNS 分发器路径通过，A=" + ip.getHostAddress());
            return true;
        } catch (Exception e) {
            BridgeLog.log("[自检] DNS 代理路径失败：" + e);
            return false;
        }
    }

    private static InetAddress receiveDnsA(DatagramSocket socket, byte[] query) throws Exception {
        byte[] buf = new byte[512];
        DatagramPacket response = new DatagramPacket(buf, buf.length);
        socket.receive(response);
        ByteBuffer wire = ByteBuffer.wrap(buf);
        int answer = query.length;
        if (response.getLength() != answer + 16
                || wire.getShort(0) != ByteBuffer.wrap(query).getShort(0)
                || wire.getShort(2) != (short) 0x8100
                || wire.getShort(4) != 1 || wire.getShort(6) != 1 || wire.getInt(8) != 0
                || !Arrays.equals(Arrays.copyOfRange(buf, 12, answer),
                        Arrays.copyOfRange(query, 12, answer))
                || wire.getShort(answer) != (short) 0xc00c
                || wire.getShort(answer + 2) != 1 || wire.getShort(answer + 4) != 1
                || wire.getShort(answer + 10) != 4
                || wire.getInt(answer + 12) != BridgeVpnService.VIRTUAL_TARGET_IP) {
            throw new java.io.IOException("本地 DNS 响应与目标 A 应答不一致");
        }
        return InetAddress.getByAddress(Arrays.copyOfRange(buf, answer + 12, answer + 16));
    }

    /** 构造标准 DNS A 查询（RD=1，随机 transaction id）。 */
    private static byte[] buildDnsQuery(String host) {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        int txid = new java.util.Random().nextInt(0x10000);
        out.write(txid >>> 8);
        out.write(txid & 0xff);
        out.write(0x01);
        out.write(0x00); // RD
        out.write(0x00);
        out.write(0x01); // QDCOUNT=1
        out.write(0x00);
        out.write(0x00);
        out.write(0x00);
        out.write(0x00);
        out.write(0x00);
        out.write(0x00);
        for (String label : host.split("\\.")) {
            out.write(label.length());
            byte[] bytes = label.getBytes(java.nio.charset.StandardCharsets.US_ASCII);
            out.write(bytes, 0, bytes.length);
        }
        out.write(0x00);
        out.write(0x00);
        out.write(0x01); // A
        out.write(0x00);
        out.write(0x01); // IN
        return out.toByteArray();
    }

    /** 正向：SNI 为目标域名，应拿到 200 与原始字节。 */
    private static boolean checkPositive(InetAddress ip, String targetHost, byte[] expected)
            throws Exception {
        SSLSocket socket = null;
        try {
            socket = trustAllSocket(ip, targetHost);
            OutputStream out = socket.getOutputStream();
            out.write(("GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n"
                    + "Host: " + targetHost + "\r\nConnection: close\r\n\r\n")
                    .getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            out.flush();
            byte[] response = readAll(socket.getInputStream());
            String text = new String(response, java.nio.charset.StandardCharsets.ISO_8859_1);
            if (!text.startsWith("HTTP/1.1 200 OK\r\n")) {
                BridgeLog.log("[自检] 正向失败：状态行异常 " + firstLine(text));
                return false;
            }
            int bodyStart = text.indexOf("\r\n\r\n") + 4;
            byte[] body = new byte[response.length - bodyStart];
            System.arraycopy(response, bodyStart, body, 0, body.length);
            if (!java.util.Arrays.equals(expected, body)) {
                BridgeLog.log("[自检] 正向失败：响应体与内置 updateinfo.json 不一致（"
                        + body.length + " vs " + expected.length + " 字节）");
                return false;
            }
            BridgeLog.log("[自检] 正向通过：经 VPN 回环取得 updateinfo.json 原始字节（"
                    + body.length + " 字节）");
            return true;
        } catch (Exception e) {
            BridgeLog.log("[自检] 正向失败：" + e);
            return false;
        } finally {
            closeQuietly(socket);
        }
    }

    /** 反向：SNI 为其他域名，应被引擎 RST，TLS 握手必须失败。 */
    private static boolean checkNegative(InetAddress ip) {
        SSLSocket socket = null;
        try {
            socket = trustAllSocket(ip, "www.example.com");
            socket.startHandshake();
            BridgeLog.log("[自检] 反向失败：非目标 SNI 竟完成握手");
            return false;
        } catch (Exception e) {
            BridgeLog.log("[自检] 反向通过：非目标 SNI 被拒绝（" + e.getClass().getSimpleName() + "）");
            return true;
        } finally {
            closeQuietly(socket);
        }
    }

    private static SSLSocket trustAllSocket(InetAddress ip, String sniHost) throws Exception {
        TrustManager[] trustAll = {new X509TrustManager() {
            @Override
            public void checkClientTrusted(X509Certificate[] chain, String authType) {
            }

            @Override
            public void checkServerTrusted(X509Certificate[] chain, String authType) {
            }

            @Override
            public X509Certificate[] getAcceptedIssuers() {
                return new X509Certificate[0];
            }
        }};
        SSLContext context = SSLContext.getInstance("TLS");
        context.init(null, trustAll, new SecureRandom());
        Socket plain = new Socket();
        plain.connect(new InetSocketAddress(ip, 443), 8000);
        plain.setSoTimeout(12000);
        SSLSocket ssl = (SSLSocket) context.getSocketFactory()
                .createSocket(plain, sniHost, 443, true);
        ssl.setSoTimeout(12000);
        ssl.startHandshake();
        return ssl;
    }

    private static String firstLine(String text) {
        int end = text.indexOf("\r\n");
        return end < 0 ? text : text.substring(0, end);
    }

    private static byte[] readAll(InputStream in) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[8192];
        int n;
        while ((n = in.read(buf)) >= 0) {
            out.write(buf, 0, n);
        }
        return out.toByteArray();
    }

    private static void closeQuietly(Socket socket) {
        if (socket != null) {
            try {
                socket.close();
            } catch (Exception ignored) {
                // 忽略
            }
        }
    }
}
