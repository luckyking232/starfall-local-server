package dev.starfall.localserver;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Binder;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.util.Log;

import org.json.JSONObject;

import java.util.LinkedHashSet;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Consumer;

public final class LocalServerService extends Service {
    private static final String TAG = "StarfallLocalServer";
    private static final String ACTION_START = "dev.starfall.localserver.START";
    private static final String ACTION_STOP = "dev.starfall.localserver.STOP";
    private static final String CHANNEL_ID = "local-server";
    private static final int NOTIFICATION_ID = 1;
    private static final long STATUS_INTERVAL_MS = 4_000;
    // CPython belongs to the process. Keep old-service cleanup ordered with new-service startup.
    private static final ExecutorService WORKER = Executors.newSingleThreadExecutor();

    enum Phase {
        STOPPED(R.string.status_stopped),
        STARTING(R.string.status_starting),
        RUNNING(R.string.status_running),
        CHECKING(R.string.status_checking),
        STOPPING(R.string.status_stopping),
        ERROR(R.string.status_error);

        final int label;

        Phase(int label) {
            this.label = label;
        }
    }

    static final class State {
        final Phase phase;
        final JSONObject status;
        final JSONObject demo;
        final String error;
        final boolean foreground;

        State(Phase phase, JSONObject status, JSONObject demo, String error, boolean foreground) {
            this.phase = phase;
            this.status = status;
            this.demo = demo;
            this.error = error;
            this.foreground = foreground;
        }

        boolean running() {
            return status != null && status.optBoolean("running");
        }
    }

    final class Controls extends Binder {
        State snapshot() {
            return state;
        }

        void observe(Consumer<State> observer) {
            observers.add(observer);
            observer.accept(state);
        }

        void removeObserver(Consumer<State> observer) {
            observers.remove(observer);
        }

        void runDemo() {
            if (state.phase != Phase.RUNNING || !state.running()) {
                return;
            }
            publish(Phase.CHECKING, state.status, null, null);
            submit(Phase.CHECKING, () -> EmbeddedCore.runDemo(LocalServerService.this),
                    result -> publish(Phase.RUNNING, state.status, result, null),
                    failure -> publish(Phase.RUNNING, state.status, null, failure.toString()));
        }

        void stop() {
            stopServer();
        }
    }

    private final Handler main = new Handler(Looper.getMainLooper());
    private final Controls controls = new Controls();
    private final Set<Consumer<State>> observers = new LinkedHashSet<>();
    private final Runnable checkListener = this::refreshStatus;
    private volatile State state = new State(Phase.STOPPED, null, null, null, false);
    private boolean foreground;
    private boolean ownsCore;
    private boolean destroyed;

    static Intent startIntent(Context context) {
        return new Intent(context, LocalServerService.class).setAction(ACTION_START);
    }

    static Intent stopIntent(Context context) {
        return new Intent(context, LocalServerService.class).setAction(ACTION_STOP);
    }

    @Override
    public IBinder onBind(Intent intent) {
        return controls;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent == null ? null : intent.getAction();
        if (ACTION_START.equals(action)) {
            startServer();
        } else if (ACTION_STOP.equals(action)) {
            stopServer();
        } else if (!foreground) {
            stopSelf();
        }
        return START_NOT_STICKY;
    }

    private void startServer() {
        if (foreground) {
            return;
        }
        createNotificationChannel();
        try {
            Notification starting = notification(Phase.STARTING);
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(NOTIFICATION_ID, starting,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
            } else {
                startForeground(NOTIFICATION_ID, starting);
            }
        } catch (RuntimeException failure) {
            Log.e(TAG, "Could not start foreground service", failure);
            stopSelf();
            publish(Phase.ERROR, null, null, failure.toString());
            return;
        }

        foreground = true;
        ownsCore = true;
        publish(Phase.STARTING, null, null, null);
        submit(Phase.STARTING, () -> EmbeddedCore.start(this), status -> {
            if (status.optBoolean("running")) {
                publish(Phase.RUNNING, status, null, null);
            } else {
                failListener(status, status.optString("error", getString(R.string.error_listener)));
            }
        }, failure -> failListener(null, failure.toString()));
    }

    private void failListener(JSONObject status, String error) {
        releaseCore();
        leaveForeground();
        publish(Phase.ERROR, status, null, error);
    }

    private void stopServer() {
        if (!foreground) {
            stopSelf();
            return;
        }
        if (state.phase == Phase.STOPPING) {
            return;
        }
        publish(Phase.STOPPING, state.status, state.demo, null);
        submit(Phase.STOPPING, () -> EmbeddedCore.stop(this), status -> {
            if (status.optBoolean("running")) {
                publish(Phase.ERROR, status, state.demo, getString(R.string.error_stop));
                return;
            }
            ownsCore = false;
            leaveForeground();
            publish(Phase.STOPPED, status, state.demo, null);
        }, failure -> publish(Phase.ERROR, null, state.demo, failure.toString()));
    }

    private void refreshStatus() {
        submit(Phase.RUNNING, () -> EmbeddedCore.status(this), status -> {
            if (status.optBoolean("running")) {
                publish(Phase.RUNNING, status, state.demo, state.error);
            } else {
                failListener(status, getString(R.string.error_listener));
            }
        }, failure -> publish(Phase.ERROR, null, state.demo, failure.toString()));
    }

    private void publish(Phase phase, JSONObject status, JSONObject demo, String error) {
        Phase previous = state.phase;
        state = new State(phase, status, demo, error, foreground);
        if (foreground && previous != phase && phase != Phase.STARTING) {
            getSystemService(NotificationManager.class).notify(NOTIFICATION_ID, notification(phase));
        }
        main.removeCallbacks(checkListener);
        if (phase == Phase.RUNNING) {
            main.postDelayed(checkListener, STATUS_INTERVAL_MS);
        }
        for (Consumer<State> observer : observers) {
            observer.accept(state);
        }
    }

    private interface CoreCall {
        JSONObject run() throws Exception;
    }

    private void submit(Phase pending, CoreCall call, Consumer<JSONObject> completed,
            Consumer<Throwable> failed) {
        WORKER.execute(() -> {
            try {
                JSONObject result = call.run();
                main.post(() -> {
                    if (!destroyed && state.phase == pending) {
                        completed.accept(result);
                    }
                });
            } catch (Exception | LinkageError failure) {
                Log.e(TAG, "Embedded core operation failed during " + pending, failure);
                main.post(() -> {
                    if (!destroyed && state.phase == pending) {
                        failed.accept(failure);
                    }
                });
            }
        });
    }

    private void createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = new NotificationChannel(
                    CHANNEL_ID, getString(R.string.notification_channel), NotificationManager.IMPORTANCE_LOW);
            getSystemService(NotificationManager.class).createNotificationChannel(channel);
        }
    }

    private Notification notification(Phase phase) {
        PendingIntent open = PendingIntent.getActivity(this, 0,
                new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop = PendingIntent.getService(this, 0, stopIntent(this),
                PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder builder = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(this, CHANNEL_ID) : new Notification.Builder(this);
        builder.setSmallIcon(R.drawable.ic_local_server)
                .setContentTitle(getString(R.string.app_name))
                .setContentText(getString(phase.label))
                .setContentIntent(open)
                .setOnlyAlertOnce(true)
                .setOngoing(true);
        if (Build.VERSION.SDK_INT >= 31) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE);
        }
        if (phase != Phase.STOPPING) {
            builder.addAction(new Notification.Action.Builder(
                    null, getString(R.string.stop_server), stop).build());
        }
        return builder.build();
    }

    private void leaveForeground() {
        stopForeground(STOP_FOREGROUND_REMOVE);
        foreground = false;
        stopSelf();
    }

    private void releaseCore() {
        if (!ownsCore) {
            return;
        }
        ownsCore = false;
        Context app = getApplicationContext();
        WORKER.execute(() -> {
            try {
                EmbeddedCore.stopIfStarted(app);
            } catch (Exception | LinkageError failure) {
                Log.e(TAG, "Embedded core cleanup failed", failure);
            }
        });
    }

    @Override
    public void onDestroy() {
        destroyed = true;
        main.removeCallbacksAndMessages(null);
        releaseCore();
        observers.clear();
        super.onDestroy();
    }
}
