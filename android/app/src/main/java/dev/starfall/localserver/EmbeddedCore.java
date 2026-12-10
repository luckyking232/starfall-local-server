package dev.starfall.localserver;

import android.content.Context;

import com.chaquo.python.Python;
import com.chaquo.python.android.AndroidPlatform;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;

final class EmbeddedCore {
    private EmbeddedCore() {}

    static JSONObject start(Context context) throws JSONException {
        File data = new File(context.getFilesDir(), "server");
        return call(context, "start", data.getAbsolutePath());
    }

    static JSONObject status(Context context) throws JSONException {
        return call(context, "status");
    }

    static JSONObject stop(Context context) throws JSONException {
        call(context, "stop");
        return status(context);
    }

    static JSONObject runDemo(Context context) throws JSONException {
        return call(context, "run_demo");
    }

    static void stopIfStarted(Context context) throws JSONException {
        if (Python.isStarted()) {
            call(context, "stop");
        }
    }

    private static JSONObject call(Context context, String operation, Object... arguments)
            throws JSONException {
        if (!Python.isStarted()) {
            Python.start(new AndroidPlatform(context.getApplicationContext()));
        }
        String response = Python.getInstance()
                .getModule("starfall_server.android_bridge")
                .callAttr(operation, arguments)
                .toJava(String.class);
        return new JSONObject(response);
    }
}
