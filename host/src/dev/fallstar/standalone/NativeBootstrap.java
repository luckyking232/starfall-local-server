package dev.fallstar.standalone;

import android.app.Activity;
import android.app.Application;
import android.app.Dialog;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.res.AssetManager;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import java.io.File;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class NativeBootstrap implements Application.ActivityLifecycleCallbacks {
    static final String TAG = "StarfallHost";
    private static final String UNITY = "com.unity3d.player.UnityPlayerActivity";
    private static final ExecutorService RESOURCE_WORKER = Executors.newSingleThreadExecutor();

    private final Activity activity;
    private final Application application;
    private final boolean recovery;
    private Dialog dialog;
    private TextView status;
    private ProgressBar progress;
    private Button retry;
    private boolean resumed;
    private boolean ready;

    private NativeBootstrap(Activity activity) {
        this.activity = activity;
        this.application = activity.getApplication();
        Intent intent = activity.getIntent();
        recovery = intent != null && Intent.ACTION_VIEW.equals(intent.getAction())
                && Uri.parse(activity.getPackageName() + "://bootstrap").equals(intent.getData());
    }

    public static void start(Activity activity) {
        NativeBootstrap controller = new NativeBootstrap(activity);
        controller.application.registerActivityLifecycleCallbacks(controller);
        Log.i(TAG, "NativeActivity host attached");
    }

    @Override public void onActivityResumed(Activity current) {
        if (current != activity) return;
        resumed = true;
        if (dialog == null) {
            createPreparationDialog();
            startPreparation();
        }
        launchUnityIfReady();
    }

    @Override public void onActivityPaused(Activity current) {
        if (current == activity) resumed = false;
    }

    @Override public void onActivityDestroyed(Activity current) {
        if (current != activity) return;
        if (dialog != null) dialog.dismiss();
        application.unregisterActivityLifecycleCallbacks(this);
    }

    @Override public void onActivityCreated(Activity current, Bundle state) {}
    @Override public void onActivityStarted(Activity current) {}
    @Override public void onActivityStopped(Activity current) {}
    @Override public void onActivitySaveInstanceState(Activity current, Bundle state) {}

    private void createPreparationDialog() {
        dialog = new Dialog(activity);
        dialog.setTitle("星落单机版");
        dialog.setCancelable(false);
        LinearLayout content = new LinearLayout(activity);
        content.setOrientation(LinearLayout.VERTICAL);
        int padding = Math.round(24 * activity.getResources().getDisplayMetrics().density);
        content.setPadding(padding, padding, padding, padding);
        status = new TextView(activity);
        status.setTextSize(18);
        content.addView(status);
        progress = new ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal);
        content.addView(progress, new LinearLayout.LayoutParams(-1, -2));
        retry = new Button(activity);
        retry.setText("重试");
        retry.setOnClickListener(view -> startPreparation());
        content.addView(retry);
        dialog.setContentView(content);
        dialog.show();
    }

    private void startPreparation() {
        ready = false;
        status.setText("正在读取游戏资源清单");
        progress.setIndeterminate(true);
        retry.setVisibility(View.GONE);
        RESOURCE_WORKER.execute(this::prepare);
    }

    private void prepare() {
        try {
            AssetManager assets = application.getAssets();
            File root = AndroidFiles.persistentRoot(application);
            BridgeObserver.beginLaunch(root);
            ResourcePreparer preparer = new ResourcePreparer(root,
                    name -> assets.open(name, AssetManager.ACCESS_STREAMING), File::getUsableSpace,
                    AndroidFiles::replace);
            ResourcePreparer.Release release = preparer.prepare(() -> {
                ResourcePreparer.Release manifest = ResourceManifest.read(assets);
                Log.i(TAG, "Preparing release " + manifest.id + " (" + manifest.entries.size() + " files) at " + root);
                return manifest;
            }, this::reportProgress);
            Log.i(TAG, "Resources ready for release " + release.id);
        } catch (IOException | RuntimeException failure) {
            Log.e(TAG, "Resource preparation failed", failure);
            activity.runOnUiThread(() -> showFailure("游戏资源准备失败：" + detail(failure)));
            return;
        }

        try {
            BridgeObserver.start(application);
        } catch (IOException | RuntimeException failure) {
            Log.e(TAG, "Local profile bridge failed to start", failure);
            activity.runOnUiThread(() -> showFailure("无法启动本机存档：" + detail(failure)));
            return;
        }
        activity.runOnUiThread(() -> {
            ready = true;
            launchUnityIfReady();
        });
    }

    private void reportProgress(int done, int total) {
        if (done != 0 && done % 500 == 0) Log.i(TAG, "Prepared " + done + " / " + total + " files");
        if (done != 0 && done != total && done % Math.max(1, total / 100) != 0) return;
        activity.runOnUiThread(() -> {
            if (!isOpen()) return;
            status.setText("正在校验和准备游戏资源 " + done + " / " + total);
            progress.setIndeterminate(false);
            progress.setMax(total);
            progress.setProgress(done);
        });
    }

    private void showFailure(String message) {
        if (!isOpen()) return;
        status.setText(message);
        progress.setIndeterminate(false);
        retry.setVisibility(View.VISIBLE);
    }

    private void launchUnityIfReady() {
        if (!ready || !resumed || !isOpen()) return;
        ready = false;
        if (recovery) {
            Log.i(TAG, "Returning to Unity after local profile recovery");
            dialog.dismiss();
            activity.finish();
            return;
        }
        try {
            status.setText("游戏资源已就绪，正在启动");
            Log.i(TAG, "Starting " + UNITY);
            activity.startActivity(new Intent(Intent.ACTION_MAIN).setClassName(activity, UNITY));
            dialog.dismiss();
            activity.finish();
        } catch (ActivityNotFoundException | SecurityException failure) {
            Log.e(TAG, "Unity activity start failed", failure);
            showFailure("无法启动原游戏界面，请重试。");
        }
    }

    private boolean isOpen() {
        return !activity.isDestroyed() && !activity.isFinishing();
    }

    private static String detail(Exception failure) {
        return failure.getMessage() == null ? failure.getClass().getSimpleName() : failure.getMessage();
    }
}
