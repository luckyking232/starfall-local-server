package dev.fallstar.offline.bridge.tests;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.security.cert.X509Certificate;

import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509TrustManager;

import dev.fallstar.offline.bridge.core.BridgeTlsServer;

final class BridgeTlsServerTest {
    /** 用 keytool 生成的测试 PKCS12（与 App 同流程产出）。 */
    static void run(File pkcs12, String password, File updateInfoFile) throws Exception {
        byte[] updateInfo = readAll(new FileInputStream(updateInfoFile));
        BridgeTlsServer server = new BridgeTlsServer(0, new FileInputStream(pkcs12),
                password.toCharArray(), updateInfo, new BridgeTlsServer.LogSink() {
            @Override
            public void log(String message) {
                // 测试静默
            }
        });
        server.start();
        int port = server.boundPort();
        try {
            SSLSocket socket = trustAllSocket();
            socket.connect(new java.net.InetSocketAddress("127.0.0.1", port), 5000);
            socket.startHandshake();
            OutputStream out = socket.getOutputStream();
            out.write(("GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n"
                    + "Host: elpis.17995cdn.com\r\nConnection: close\r\n\r\n")
                    .getBytes(StandardCharsets.US_ASCII));
            out.flush();
            byte[] response = readAll(socket.getInputStream());
            socket.close();

            String text = new String(response, StandardCharsets.ISO_8859_1);
            Assert.isTrue(text.startsWith("HTTP/1.1 200 OK\r\n"), "TLS 服务返回 200");
            int bodyStart = text.indexOf("\r\n\r\n") + 4;
            byte[] body = new byte[response.length - bodyStart];
            System.arraycopy(response, bodyStart, body, 0, body.length);
            Assert.arrayEquals(updateInfo, body, "TLS 服务返回 updateinfo 原始字节");

            // 404 路径
            SSLSocket socket2 = trustAllSocket();
            socket2.connect(new java.net.InetSocketAddress("127.0.0.1", port), 5000);
            socket2.startHandshake();
            OutputStream out2 = socket2.getOutputStream();
            out2.write("GET /other HTTP/1.1\r\nHost: elpis.17995cdn.com\r\n\r\n"
                    .getBytes(StandardCharsets.US_ASCII));
            out2.flush();
            byte[] response2 = readAll(socket2.getInputStream());
            socket2.close();
            Assert.isTrue(new String(response2, StandardCharsets.ISO_8859_1)
                    .startsWith("HTTP/1.1 404"), "其他路径 404");
        } finally {
            server.stop();
        }
    }

    private static SSLSocket trustAllSocket() throws Exception {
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
        return (SSLSocket) context.getSocketFactory().createSocket();
    }

    static byte[] readAll(InputStream in) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[8192];
        int n;
        while ((n = in.read(buf)) >= 0) {
            out.write(buf, 0, n);
        }
        return out.toByteArray();
    }
}
