package dev.fallstar.offline.bridge;

import android.util.Log;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 进程内日志总线：写 logcat，同时回调给前台 Activity 显示。 */
final class BridgeLog {
    interface Listener {
        void onLog(String line);
    }

    private static final String TAG = "Bridge";
    private static final int MAX_LINES = 400;
    private static final StringBuilder BUFFER = new StringBuilder();
    private static Listener listener;

    private BridgeLog() {
    }

    static synchronized void log(String message) {
        Log.i(TAG, message);
        String line = new SimpleDateFormat("HH:mm:ss.SSS", Locale.US).format(new Date())
                + " " + message;
        BUFFER.append(line).append('\n');
        if (BUFFER.length() > 64 * 1024) {
            BUFFER.delete(0, BUFFER.length() - 32 * 1024);
        }
        if (listener != null) {
            listener.onLog(line);
        }
    }

    static synchronized String dump() {
        return BUFFER.toString();
    }

    static synchronized void setListener(Listener l) {
        listener = l;
    }
}
