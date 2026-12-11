package dev.fallstar.standalone;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.res.AssetManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import java.io.File;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class BootActivity extends Activity {
    private static final String UNITY = "com.unity3d.player.UnityPlayerActivity";
    private static final ExecutorService WORKER = Executors.newSingleThreadExecutor();
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private Preparation preparation;
    private TextView status;
    private ProgressBar progress;
    private Button retry;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setGravity(Gravity.CENTER_VERTICAL);
        int padding = Math.round(24 * getResources().getDisplayMetrics().density);
        panel.setPadding(padding, padding, padding, padding);
        status = new TextView(this);
        status.setTextSize(18);
        panel.addView(status);
        progress = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        panel.addView(progress, new LinearLayout.LayoutParams(-1, -2));
        retry = new Button(this);
        retry.setText("重试");
        retry.setOnClickListener(view -> {
            preparation.detach(this);
            startPreparation();
            preparation.observe(this);
        });
        panel.addView(retry);
        setContentView(panel);
        Object retained = getLastNonConfigurationInstance();
        if (retained instanceof Preparation) preparation = (Preparation) retained;
        else startPreparation();
    }

    @Override protected void onStart() {
        super.onStart();
        preparation.observe(this);
    }

    @Override protected void onStop() {
        preparation.detach(this);
        super.onStop();
    }

    @Override public Object onRetainNonConfigurationInstance() {
        return preparation;
    }

    private void startPreparation() {
        preparation = new Preparation();
        Context context = getApplicationContext();
        Preparation current = preparation;
        WORKER.execute(() -> current.run(context));
    }

    private void render(Status state) {
        if (isFinishing()) return;
        status.setText(state.text);
        progress.setIndeterminate(state.total == 0);
        if (state.total != 0) {
            progress.setMax(state.total);
            progress.setProgress(state.done);
        }
        retry.setVisibility(state.failed ? View.VISIBLE : View.GONE);
        retry.setEnabled(state.failed);
        if (state.ready) launchUnity();
    }

    private void launchUnity() {
        try {
            Intent unity = new Intent(Intent.ACTION_MAIN).setClassName(this, UNITY);
            Log.i(StandaloneApplication.TAG, "Starting " + UNITY);
            startActivity(unity);
            finish();
        } catch (ActivityNotFoundException | SecurityException error) {
            Log.e(StandaloneApplication.TAG, "Unity activity start failed", error);
            preparation.publish(new Status("无法启动原游戏界面。请重试。", 0, 0, true, false));
        }
    }

    private static final class Preparation {
        private volatile Status state = new Status("正在读取游戏资源清单", 0, 0, false, false);
        private BootActivity observer;

        void observe(BootActivity activity) {
            observer = activity;
            activity.render(state);
        }

        void detach(BootActivity activity) {
            if (observer == activity) observer = null;
        }

        void run(Context context) {
            try {
                AssetManager assets = context.getAssets();
                File root = AndroidFiles.persistentRoot(context);
                ResourcePreparer preparer = new ResourcePreparer(root,
                        name -> assets.open(name, AssetManager.ACCESS_STREAMING), File::getUsableSpace,
                        AndroidFiles::replace);
                ResourcePreparer.Release release = preparer.prepare(() -> {
                    ResourcePreparer.Release manifest = ResourceManifest.read(assets);
                    Log.i(StandaloneApplication.TAG, "Preparing release " + manifest.id + " ("
                            + manifest.entries.size() + " files) at " + root);
                    return manifest;
                }, this::progress);
                Log.i(StandaloneApplication.TAG, "Resources ready for release " + release.id);
                publish(new Status("游戏资源已就绪，正在启动", release.entries.size(), release.entries.size(), false, true));
            } catch (IOException | RuntimeException error) {
                Log.e(StandaloneApplication.TAG, "Resource preparation failed", error);
                String detail = error.getMessage() == null ? error.getClass().getSimpleName() : error.getMessage();
                publish(new Status("游戏资源准备失败：" + detail, 0, 0, true, false));
            }
        }

        private void progress(int done, int total) {
            if (done == 0 || done == total || done % Math.max(1, total / 100) == 0) {
                publish(new Status("正在校验和准备游戏资源 " + done + " / " + total, done, total, false, false));
            }
            if (done != 0 && done % 500 == 0) {
                Log.i(StandaloneApplication.TAG, "Prepared " + done + " / " + total + " files");
            }
        }

        void publish(Status value) {
            state = value;
            MAIN.post(() -> {
                if (observer != null) observer.render(state);
            });
        }
    }

    private static final class Status {
        final String text;
        final int done;
        final int total;
        final boolean failed;
        final boolean ready;

        Status(String text, int done, int total, boolean failed, boolean ready) {
            this.text = text;
            this.done = done;
            this.total = total;
            this.failed = failed;
            this.ready = ready;
        }
    }
}
