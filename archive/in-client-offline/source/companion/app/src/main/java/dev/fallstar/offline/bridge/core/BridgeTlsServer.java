package dev.fallstar.offline.bridge.core;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.security.KeyStore;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import javax.net.ssl.KeyManagerFactory;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLServerSocketFactory;
import javax.net.ssl.SSLSocket;

/**
 * 设备内回环 TLS 服务：监听 127.0.0.1，使用内置自签证书
 * （CN=elpis.17995cdn.com，原更新器按反汇编结论接受本机证书），
 * 对 /updateinfo.json 请求返回打包进 APK 的原始字节。
 */
public final class BridgeTlsServer {
    public interface LogSink {
        void log(String message);
    }

    private final int port;
    private final KeyStore keyStore;
    private final char[] keyStorePassword;
    private final byte[] updateInfoBytes;
    private final LogSink log;
    private final ExecutorService pool = Executors.newCachedThreadPool();
    private volatile ServerSocket serverSocket;
    private volatile boolean running;

    public BridgeTlsServer(int port, InputStream pkcs12, char[] password,
                           byte[] updateInfoBytes, LogSink log) throws IOException {
        this.port = port;
        this.updateInfoBytes = updateInfoBytes;
        this.log = log;
        try {
            this.keyStore = KeyStore.getInstance("PKCS12");
            this.keyStore.load(pkcs12, password);
            this.keyStorePassword = password;
        } catch (Exception e) {
            throw new IOException("加载 TLS 证书失败", e);
        }
    }

    public synchronized void start() throws IOException {
        if (running) {
            return;
        }
        SSLContext context;
        try {
            KeyManagerFactory kmf = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm());
            kmf.init(keyStore, keyStorePassword);
            context = SSLContext.getInstance("TLS");
            context.init(kmf.getKeyManagers(), null, null);
        } catch (Exception e) {
            throw new IOException("初始化 TLS 上下文失败", e);
        }
        SSLServerSocketFactory factory = context.getServerSocketFactory();
        serverSocket = factory.createServerSocket(port, 50, InetAddress.getByName("127.0.0.1"));
        running = true;
        Thread acceptThread = new Thread(new AcceptLoop(), "bridge-tls-accept");
        acceptThread.setDaemon(true);
        acceptThread.start();
        log.log("TLS 服务已监听 127.0.0.1:" + port);
    }

    public synchronized void stop() {
        running = false;
        if (serverSocket != null) {
            try {
                serverSocket.close();
            } catch (IOException ignored) {
                // 忽略
            }
        }
        pool.shutdownNow();
    }

    public boolean isRunning() {
        return running;
    }

    /** 实际监听端口（构造传 0 时由系统分配）。 */
    public int boundPort() {
        ServerSocket socket = serverSocket;
        return socket == null ? -1 : socket.getLocalPort();
    }

    private final class AcceptLoop implements Runnable {
        @Override
        public void run() {
            while (running) {
                try {
                    final SSLSocket socket = (SSLSocket) serverSocket.accept();
                    pool.execute(new Handler(socket));
                } catch (IOException e) {
                    if (running) {
                        log.log("accept 异常：" + e);
                    }
                }
            }
        }
    }

    private final class Handler implements Runnable {
        private final SSLSocket socket;

        Handler(SSLSocket socket) {
            this.socket = socket;
        }

        @Override
        public void run() {
            try {
                socket.setSoTimeout(15000);
                socket.startHandshake();
                InputStream in = socket.getInputStream();
                byte[] head = readHead(in);
                OutputStream out = socket.getOutputStream();
                if (head == null) {
                    out.write(HttpResponder.buildResponse(400, "Bad Request", "text/plain",
                            "bad request".getBytes(java.nio.charset.StandardCharsets.UTF_8)));
                } else {
                    HttpResponder.Request request = HttpResponder.parseHead(head, head.length);
                    if (request == null) {
                        out.write(HttpResponder.buildResponse(400, "Bad Request", "text/plain",
                                "bad request".getBytes(java.nio.charset.StandardCharsets.UTF_8)));
                    } else {
                        log.log("请求：" + request.method + " " + request.path);
                        out.write(HttpResponder.route(request, updateInfoBytes));
                    }
                }
                out.flush();
            } catch (IOException e) {
                log.log("连接处理异常：" + e.getMessage());
            } finally {
                try {
                    socket.close();
                } catch (IOException ignored) {
                    // 忽略
                }
            }
        }

        /** 读到 \r\n\r\n 为止；上限 32KB。 */
        private byte[] readHead(InputStream in) throws IOException {
            ByteArrayOutputStream buf = new ByteArrayOutputStream();
            int matched = 0;
            int[] tail = {'\r', '\n', '\r', '\n'};
            while (buf.size() < 32768) {
                int b = in.read();
                if (b < 0) {
                    return null;
                }
                buf.write(b);
                matched = (b == tail[matched]) ? matched + 1 : (b == '\r' ? 1 : 0);
                if (matched == 4) {
                    byte[] all = buf.toByteArray();
                    byte[] head = new byte[all.length - 4];
                    System.arraycopy(all, 0, head, 0, head.length);
                    return head;
                }
            }
            return null;
        }
    }
}
