package dev.fallstar.offline.bridge;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.net.VpnService;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

/**
 * 伴侣应用主界面：显式发起/停止桥接，显示运行日志。
 * 首次启动会通过 VpnService.prepare() 弹出系统授权框，由用户显式同意。
 */
public final class MainActivity extends Activity {
    private static final int REQ_VPN = 1;
    private static final int REQ_VPN_SELFTEST = 2;

    private TextView logView;
    private ScrollView scroll;
    private String pendingMode = BridgeVpnService.MODE_GAME;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private boolean pendingLaunch;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = dp(12);
        root.setPadding(pad, pad, pad, pad);

        TextView title = new TextView(this);
        title.setText("星落离线桥（dev.fallstar.offline.bridge）\n仅转发 elpis.17995cdn.com:443 → 127.0.0.1:18443");
        title.setTextSize(14);
        root.addView(title);

        LinearLayout buttons = new LinearLayout(this);
        buttons.setOrientation(LinearLayout.HORIZONTAL);
        Button start = new Button(this);
        start.setText("启动桥接");
        start.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pendingLaunch = false;
                requestStart(BridgeVpnService.MODE_GAME, REQ_VPN);
            }
        });
        Button launch = new Button(this);
        launch.setText("启动游戏");
        launch.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pendingLaunch = true;
                requestStart(BridgeVpnService.MODE_GAME, REQ_VPN);
            }
        });
        Button stop = new Button(this);
        stop.setText("停止");
        stop.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pendingLaunch = false;
                handler.removeCallbacksAndMessages(null);
                Intent intent = new Intent(MainActivity.this, BridgeVpnService.class);
                intent.setAction(BridgeVpnService.ACTION_STOP);
                startService(intent);
            }
        });
        Button selftest = new Button(this);
        selftest.setText("设备自检");
        selftest.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pendingLaunch = false;
                requestStart(BridgeVpnService.MODE_SELFTEST, REQ_VPN_SELFTEST);
            }
        });
        buttons.addView(start, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        buttons.addView(launch, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        buttons.addView(stop, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        buttons.addView(selftest, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(buttons);

        logView = new TextView(this);
        logView.setTextSize(11);
        logView.setTextColor(Color.DKGRAY);
        scroll = new ScrollView(this);
        scroll.addView(logView);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        BridgeLog.setListener(new BridgeLog.Listener() {
            @Override
            public void onLog(String line) {
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        appendLog(line);
                    }
                });
            }
        });
        appendLog(BridgeLog.dump());
        handleAutomation(getIntent());
    }

    private void handleAutomation(Intent intent) {
        LaunchPlan.Action action = LaunchPlan.forIntent(
                intent.getBooleanExtra("autotest", false), intent.getStringExtra("automode"));
        intent.removeExtra("autotest");
        intent.removeExtra("automode");
        if (action == LaunchPlan.Action.SELFTEST) {
            pendingLaunch = false;
            appendLog("收到 autotest 指令，自动开始设备自检");
            requestStart(BridgeVpnService.MODE_SELFTEST, REQ_VPN_SELFTEST);
        } else if (action == LaunchPlan.Action.GAME) {
            pendingLaunch = true;
            appendLog("收到 automode=game 指令，自动启动桥接并进入游戏");
            requestStart(BridgeVpnService.MODE_GAME, REQ_VPN);
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        handleAutomation(intent);
    }

    private void appendLog(String line) {
        logView.append(line.endsWith("\n") ? line : line + "\n");
        scroll.post(new Runnable() {
            @Override
            public void run() {
                scroll.fullScroll(View.FOCUS_DOWN);
            }
        });
    }

    /** 显式用户授权：prepare() 非空时弹系统对话框，用户同意后才启动。 */
    private void requestStart(String mode, int requestCode) {
        pendingMode = mode;
        Intent prepare = VpnService.prepare(this);
        if (prepare != null) {
            appendLog("请求 VPN 用户授权…");
            startActivityForResult(prepare, requestCode);
        } else {
            startBridge(mode);
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_VPN || requestCode == REQ_VPN_SELFTEST) {
            if (resultCode == RESULT_OK) {
                startBridge(pendingMode);
            } else {
                pendingLaunch = false;
                appendLog("用户拒绝了 VPN 授权");
                Toast.makeText(this, "未授权，桥接未启动", Toast.LENGTH_SHORT).show();
            }
        }
    }

    private void startBridge(String mode) {
        Intent intent = new Intent(this, BridgeVpnService.class);
        intent.setAction(BridgeVpnService.ACTION_START);
        intent.putExtra(BridgeVpnService.EXTRA_MODE, mode);
        startForegroundService(intent);
        appendLog("已请求启动桥接（" + mode + "）");
        if (pendingLaunch && BridgeVpnService.MODE_GAME.equals(mode)) {
            pendingLaunch = false;
            handler.postDelayed(new Runnable() {
                @Override
                public void run() {
                    launchOriginalGame();
                }
            }, 1000);
        }
    }

    private void launchOriginalGame() {
        Intent intent = getPackageManager().getLaunchIntentForPackage(LaunchPlan.GAME_PACKAGE);
        if (intent == null) {
            intent = new Intent(Intent.ACTION_MAIN);
            intent.addCategory(Intent.CATEGORY_LAUNCHER);
            intent.setClassName(LaunchPlan.GAME_PACKAGE, LaunchPlan.GAME_LAUNCHER_ACTIVITY);
            BridgeLog.log("系统启动 Intent 为空，使用原客户端 Launcher Activity");
        }
        try {
            BridgeLog.log("发送原游戏启动请求：" + intent.getComponent());
            startActivity(intent);
        } catch (RuntimeException error) {
            BridgeLog.log("原游戏启动失败：" + error);
            Toast.makeText(this, "启动游戏失败：" + error, Toast.LENGTH_LONG).show();
        }
    }

    private int dp(int value) {
        return (int) (value * getResources().getDisplayMetrics().density + 0.5f);
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        BridgeLog.setListener(null);
        super.onDestroy();
    }
}
