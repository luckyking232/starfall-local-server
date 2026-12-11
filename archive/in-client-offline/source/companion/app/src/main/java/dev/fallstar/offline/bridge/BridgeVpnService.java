package dev.fallstar.offline.bridge;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.net.VpnService;
import android.os.Build;
import android.os.IBinder;
import android.os.ParcelFileDescriptor;

import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

import dev.fallstar.offline.bridge.core.BridgeTlsServer;
import dev.fallstar.offline.bridge.core.DnsResponder;
import dev.fallstar.offline.bridge.core.IPv4Packet;
import dev.fallstar.offline.bridge.core.PacketDispatcher;
import dev.fallstar.offline.bridge.core.TcpEngine;
import dev.fallstar.offline.bridge.core.UdpDnsProxy;

/**
 * 星落离线桥 VPN：只接管显式授权名单内应用（默认原游戏包名）的出站流量，
 * 其中仅 SNI 为 elpis.17995cdn.com 的 TCP 443 连接被回环转发到本机 TLS 服务，
 * 其余连接一律快速 RST；不代理整机，不修改系统 hosts/CA。
 */
public final class BridgeVpnService extends VpnService {
    public static final String ACTION_START = "dev.fallstar.offline.bridge.action.START";
    public static final String ACTION_STOP = "dev.fallstar.offline.bridge.action.STOP";
    public static final String EXTRA_MODE = "dev.fallstar.offline.bridge.extra.MODE";
    public static final String MODE_GAME = "game";
    public static final String MODE_SELFTEST = "selftest";

    static final String TARGET_HOST = "elpis.17995cdn.com";
    static final int TARGET_PORT = 443;
    static final int TLS_PORT = 18443;
    static final String TUN_ADDRESS = "10.77.0.2";
    static final int VIRTUAL_TARGET_IP = IPv4Packet.address(198, 18, 0, 1);
    private static final String LOCAL_DNS_ADDRESS = "10.77.0.1";
    static final String[] GAME_PACKAGES = {
            "cn.haoplay.game.and.elpis",
            "cn.haoplay.game.and.elpis.offline",
    };

    private static final String CHANNEL_ID = "bridge-vpn";
    private static final int NOTIFICATION_ID = 1;

    private ParcelFileDescriptor tunFd;
    private FileOutputStream tunOut;
    private TcpEngine engine;
    private UdpDnsProxy dnsProxy;
    private PacketDispatcher dispatcher;
    private BridgeTlsServer tlsServer;
    private Thread tunThread;
    private ScheduledExecutorService scheduler;
    private volatile boolean running;
    private String mode = MODE_GAME;

    @Override
    public IBinder onBind(Intent intent) {
        return super.onBind(intent);
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent == null ? null : intent.getAction();
        if (ACTION_STOP.equals(action)) {
            stopBridge("用户停止");
            return START_NOT_STICKY;
        }
        if (running) {
            BridgeLog.log("桥接已在运行");
            return START_STICKY;
        }
        mode = intent == null ? MODE_GAME : intent.getStringExtra(EXTRA_MODE);
        if (mode == null) {
            mode = MODE_GAME;
        }
        try {
            startBridge();
        } catch (Exception e) {
            BridgeLog.log("启动失败：" + e);
            stopBridge("启动失败");
        }
        return START_STICKY;
    }

    private void startBridge() throws Exception {
        startForegroundWithNotification();
        startTlsServer();

        Builder builder = new Builder();
        builder.setSession("星落离线桥");
        builder.addAddress(TUN_ADDRESS, 30);
        builder.addRoute("0.0.0.0", 0); // 只影响名单内应用；名单外应用不经过本 VPN
        builder.setMtu(1500);
        builder.setBlocking(true);
        builder.addDnsServer(LOCAL_DNS_ADDRESS);
        if (MODE_SELFTEST.equals(mode)) {
            builder.addAllowedApplication(getPackageName());
            BridgeLog.log("自检模式：仅接管本应用流量");
        } else {
            int added = 0;
            for (String pkg : GAME_PACKAGES) {
                try {
                    builder.addAllowedApplication(pkg);
                    added++;
                    BridgeLog.log("接管应用：" + pkg);
                } catch (PackageManager.NameNotFoundException e) {
                    BridgeLog.log("应用未安装，跳过：" + pkg);
                }
            }
            if (added == 0) {
                throw new IOException("未找到可接管的游戏包名");
            }
        }
        tunFd = builder.establish();
        if (tunFd == null) {
            throw new IOException("establish() 返回空：VPN 授权未通过");
        }
        tunOut = new FileOutputStream(tunFd.getFileDescriptor());

        engine = new TcpEngine(TARGET_HOST, TARGET_PORT,
                new TcpEngine.Transport() {
                    @Override
                    public void writePacket(byte[] ipPacket) {
                        try {
                            tunOut.write(ipPacket);
                        } catch (IOException e) {
                            BridgeLog.log("TUN 写入失败：" + e);
                        }
                    }
                },
                new TcpEngine.UpstreamConnector() {
                    @Override
                    public Socket connect() throws IOException {
                        Socket socket = new Socket();
                        boolean protectedBefore = protect(socket);
                        socket.connect(new InetSocketAddress("127.0.0.1", TLS_PORT), 5000);
                        if (!protectedBefore) {
                            // fd 在 connect 后才存在时补保护；回环目标本就不进 TUN，双保险防循环
                            protect(socket);
                        }
                        return socket;
                    }
                },
                new TcpEngine.LogSink() {
                    @Override
                    public void log(String message) {
                        BridgeLog.log(message);
                    }
                },
                TcpEngine.TimeSource.system(), 120_000);

        dnsProxy = new UdpDnsProxy(new DnsResponder(TARGET_HOST, VIRTUAL_TARGET_IP),
                new UdpDnsProxy.Transport() {
                    @Override
                    public void writePacket(byte[] ipPacket) {
                        try {
                            tunOut.write(ipPacket);
                        } catch (IOException e) {
                            BridgeLog.log("TUN 写入失败：" + e);
                        }
                    }
                },
                new UdpDnsProxy.LogSink() {
                    @Override
                    public void log(String message) {
                        BridgeLog.log(message);
                    }
                });

        dispatcher = new PacketDispatcher(engine, dnsProxy, new PacketDispatcher.LogSink() {
            @Override
            public void log(String message) {
                BridgeLog.log(message);
            }
        });

        running = true;
        tunThread = new Thread(new TunLoop(), "bridge-tun");
        tunThread.setDaemon(true);
        tunThread.start();
        scheduler = Executors.newSingleThreadScheduledExecutor();
        scheduler.scheduleWithFixedDelay(new Runnable() {
            @Override
            public void run() {
                try {
                    engine.tick();
                } catch (Throwable t) {
                    BridgeLog.log("tick 异常：" + t);
                }
            }
        }, 100, 100, TimeUnit.MILLISECONDS);
        BridgeLog.log("桥接已启动（" + mode + "），仅转发 " + TARGET_HOST + ":" + TARGET_PORT
                + " → 127.0.0.1:" + TLS_PORT + "，本地 DNS " + LOCAL_DNS_ADDRESS + ":53"
                + "，目标 A=" + IPv4Packet.dotted(VIRTUAL_TARGET_IP) + "，dnsUpstream=0");

        if (MODE_SELFTEST.equals(mode)) {
            Thread testThread = new Thread(new Runnable() {
                @Override
                public void run() {
                    boolean pass = SelfTest.run(BridgeVpnService.this, TARGET_HOST, TLS_PORT,
                            new InetSocketAddress(LOCAL_DNS_ADDRESS, 53));
                    BridgeLog.log(pass ? "SELFTEST:PASS" : "SELFTEST:FAIL");
                    stopBridge("自检结束");
                }
            }, "bridge-selftest");
            testThread.setDaemon(true);
            testThread.start();
        }
    }

    private void startTlsServer() throws IOException {
        byte[] updateInfo = readAsset("updateinfo.json");
        InputStream cert = getAssets().open("bridge_tls.p12");
        tlsServer = new BridgeTlsServer(TLS_PORT, cert, "bridge-local".toCharArray(), updateInfo,
                new BridgeTlsServer.LogSink() {
                    @Override
                    public void log(String message) {
                        BridgeLog.log(message);
                    }
                });
        tlsServer.start();
    }

    /** 自检专用：把构造好的 IPv4 报文注入分发器，等价于该报文从 TUN 到达。 */
    void injectForTest(byte[] ipPacket) {
        PacketDispatcher current = dispatcher;
        if (current != null) {
            current.onPacket(ipPacket, ipPacket.length);
        }
    }

    byte[] readAsset(String name) throws IOException {        InputStream in = getAssets().open(name);
        try {
            java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) >= 0) {
                out.write(buf, 0, n);
            }
            return out.toByteArray();
        } finally {
            in.close();
        }
    }

    private void startForegroundWithNotification() {
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = new NotificationChannel(CHANNEL_ID, "星落离线桥",
                    NotificationManager.IMPORTANCE_LOW);
            manager.createNotificationChannel(channel);
        }
        Intent open = new Intent(this, MainActivity.class);
        PendingIntent pending = PendingIntent.getActivity(this, 0, open,
                Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
        Notification.Builder nb = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(this, CHANNEL_ID) : new Notification.Builder(this);
        Notification notification = nb.setContentTitle("星落离线桥运行中")
                .setContentText("仅转发 " + TARGET_HOST + " 到本机，点按查看")
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentIntent(pending)
                .build();
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
        } else {
            startForeground(NOTIFICATION_ID, notification);
        }
    }

    private final class TunLoop implements Runnable {
        @Override
        public void run() {
            byte[] buf = new byte[32767];
            FileInputStream in = new FileInputStream(tunFd.getFileDescriptor());
            try {
                while (running) {
                    int n = in.read(buf);
                    if (n < 0) {
                        break;
                    }
                    if (n > 0) {
                        dispatcher.onPacket(buf, n);
                    }
                }
            } catch (IOException e) {
                if (running) {
                    BridgeLog.log("TUN 读取结束：" + e);
                }
            }
        }
    }

    private synchronized void stopBridge(String reason) {
        if (!running && tunFd == null) {
            return;
        }
        BridgeLog.log("停止桥接：" + reason + (dispatcher == null ? "" : "，" + dispatcher.stats()));
        running = false;
        if (scheduler != null) {
            scheduler.shutdownNow();
            scheduler = null;
        }
        if (engine != null) {
            engine.closeAll();
            engine = null;
        }
        if (dnsProxy != null) {
            dnsProxy.closeAll();
            dnsProxy = null;
        }
        dispatcher = null;
        if (tlsServer != null) {
            tlsServer.stop();
            tlsServer = null;
        }
        if (tunFd != null) {
            try {
                tunFd.close();
            } catch (IOException ignored) {
                // 忽略
            }
            tunFd = null;
        }
        stopForeground(Service.STOP_FOREGROUND_REMOVE);
        stopSelf();
    }

    @Override
    public void onDestroy() {
        stopBridge("服务销毁");
        super.onDestroy();
    }
}
