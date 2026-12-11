package dev.fallstar.standalone;

import android.content.Context;
import android.util.Log;

import com.ano.gshell.AnoApplication;

public final class StandaloneApplication extends AnoApplication {
    static final String TAG = "StarfallHost";

    @Override protected void attachBaseContext(Context base) {
        Log.i(TAG, "Application attachBaseContext");
        super.attachBaseContext(base);
    }

    @Override public void onCreate() {
        super.onCreate();
        NativeBridge.initialize(this);
        Log.i(TAG, "Application initialized, pid=" + android.os.Process.myPid());
    }
}
