package dev.starfall.localserver;

import android.Manifest;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ComponentName;
import android.content.Intent;
import android.content.ServiceConnection;
import android.content.pm.PackageManager;
import android.graphics.Insets;
import android.os.Build;
import android.os.Bundle;
import android.os.IBinder;
import android.view.View;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.TextView;
import android.widget.Toast;

import org.json.JSONObject;

import java.util.function.Consumer;

public final class MainActivity extends Activity {
    private static final String GAME_PACKAGE = "cn.haoplay.game.and.elpis";
    private static final int NOTIFICATION_PERMISSION_REQUEST = 1;

    private final Consumer<LocalServerService.State> observer = this::render;
    private LocalServerService.Controls controls;
    private boolean bound;
    private TextView serviceStatus;
    private TextView endpoint;
    private TextView demoResult;
    private TextView serviceError;
    private TextView gameAvailability;
    private Button start;
    private Button stop;
    private Button demo;
    private Button game;

    private final ServiceConnection connection = new ServiceConnection() {
        @Override
        public void onServiceConnected(ComponentName name, IBinder binder) {
            controls = (LocalServerService.Controls) binder;
            controls.observe(observer);
        }

        @Override
        public void onServiceDisconnected(ComponentName name) {
            controls = null;
            render(null);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        applySystemInsets(findViewById(R.id.screen));
        serviceStatus = findViewById(R.id.service_status);
        endpoint = findViewById(R.id.endpoint);
        demoResult = findViewById(R.id.demo_result);
        serviceError = findViewById(R.id.service_error);
        gameAvailability = findViewById(R.id.game_availability);
        start = findViewById(R.id.start_server);
        stop = findViewById(R.id.stop_server);
        demo = findViewById(R.id.run_demo);
        game = findViewById(R.id.open_game);
        start.setOnClickListener(view -> startLocalServer());
        stop.setOnClickListener(view -> controls.stop());
        demo.setOnClickListener(view -> controls.runDemo());
        game.setOnClickListener(view -> openOriginalGame());
        render(null);
    }

    private void applySystemInsets(View screen) {
        screen.setOnApplyWindowInsetsListener((view, insets) -> {
            if (Build.VERSION.SDK_INT >= 30) {
                Insets bars = insets.getInsets(WindowInsets.Type.systemBars()
                        | WindowInsets.Type.displayCutout());
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            } else {
                view.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                        insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
            }
            return insets;
        });
        screen.requestApplyInsets();
    }

    @Override
    protected void onStart() {
        super.onStart();
        bound = bindService(new Intent(this, LocalServerService.class), connection, BIND_AUTO_CREATE);
        if (!bound) {
            show(serviceError, getString(R.string.error_control));
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        updateGameAvailability();
    }

    @Override
    protected void onStop() {
        if (controls != null) {
            controls.removeObserver(observer);
            controls = null;
        }
        if (bound) {
            unbindService(connection);
            bound = false;
        }
        render(null);
        super.onStop();
    }

    private void startLocalServer() {
        Intent intent = LocalServerService.startIntent(this);
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                startForegroundService(intent);
            } else {
                startService(intent);
            }
        } catch (IllegalStateException | SecurityException failure) {
            show(serviceError, getString(R.string.error_detail, failure.toString()));
            return;
        }

        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
                && !getPreferences(MODE_PRIVATE).getBoolean("asked_notifications", false)) {
            getPreferences(MODE_PRIVATE).edit().putBoolean("asked_notifications", true).apply();
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},
                    NOTIFICATION_PERMISSION_REQUEST);
        }
    }

    private void render(LocalServerService.State state) {
        if (state == null) {
            serviceStatus.setText(R.string.status_connecting);
            start.setEnabled(false);
            stop.setEnabled(false);
            demo.setEnabled(false);
            show(endpoint, null);
            show(serviceError, null);
            show(demoResult, null);
            return;
        }

        serviceStatus.setText(state.phase.label);
        start.setEnabled(!state.foreground);
        stop.setEnabled(state.foreground && state.phase != LocalServerService.Phase.STOPPING);
        demo.setEnabled(state.phase == LocalServerService.Phase.RUNNING && state.running());
        JSONObject status = state.status;
        show(endpoint, state.running() ? getString(R.string.endpoint,
                status.optString("host"), status.optInt("port"), status.optString("slot_id")) : null);
        show(serviceError, state.error == null ? null : getString(R.string.error_detail, state.error));
        renderDemo(state.demo);
    }

    private void renderDemo(JSONObject result) {
        if (result == null) {
            show(demoResult, null);
            return;
        }
        JSONObject before = result.optJSONObject("before");
        JSONObject after = result.optJSONObject("after");
        if (result.optBoolean("ok") && before != null && after != null) {
            show(demoResult, getString(R.string.demo_success,
                    before.optLong("card_sync"), after.optLong("card_sync"),
                    before.optLong("item_sync"), after.optLong("item_sync")));
        } else {
            JSONObject details = result.optJSONObject("details");
            String reason = result.optString("error", "");
            if (reason.isEmpty()) {
                reason = details == null ? getString(R.string.demo_failure_unknown) : details.toString();
            }
            show(demoResult, getString(R.string.demo_failure, reason));
        }
    }

    private void updateGameAvailability() {
        boolean installed = gameLaunchIntent() != null;
        gameAvailability.setText(installed ? R.string.game_installed : R.string.game_missing);
        game.setEnabled(installed);
    }

    private Intent gameLaunchIntent() {
        return getPackageManager().getLaunchIntentForPackage(GAME_PACKAGE);
    }

    private void openOriginalGame() {
        Intent launch = gameLaunchIntent();
        if (launch != null) {
            try {
                startActivity(launch);
                return;
            } catch (ActivityNotFoundException | SecurityException unavailable) {
                updateGameAvailability();
            }
        }
        Toast.makeText(this, R.string.game_unavailable, Toast.LENGTH_SHORT).show();
    }

    private void show(TextView view, String text) {
        view.setText(text);
        view.setVisibility(text == null ? View.GONE : View.VISIBLE);
    }
}
