package dev.fallstar.standalone;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.widget.TextView;

import org.json.JSONObject;

import java.io.File;

public final class BridgeTestActivity extends Activity {
    private static final String TAG = "StarfallHostTest";
    private int requestCount;
    private File response;

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        TextView status = new TextView(this);
        status.setText("Running isolated SQLite bridge tests");
        setContentView(status);
        String phase = getIntent().getStringExtra("phase");
        new Thread(() -> {
            try {
                response = new File(getExternalFilesDir(null), "StarfallStandalone/bridge-response.json");
                if ("reopen".equals(phase)) {
                    verifyReopen();
                } else {
                    verifyInitialRun();
                }
                String result = "HOST_TEST_PASS " + ("reopen".equals(phase) ? "reopen" : "initial");
                Log.i(TAG, result);
                runOnUiThread(() -> status.setText(result));
            } catch (Exception | AssertionError error) {
                Log.e(TAG, "HOST_TEST_FAIL", error);
                runOnUiThread(() -> status.setText("HOST_TEST_FAIL " + error));
            }
        }, "starfall-host-test").start();
    }

    private void verifyInitialRun() throws Exception {
        verifyState(success("load", null, null), 1, 0, "Seed");
        verifyState(success("load", null, null), 1, 0, "Seed");
        JSONObject first = success("beginSession", null, null);
        verifyState(first, 2, 1, "Seed");
        JSONObject profile = first.getJSONObject("profile");
        profile.put("name", "Saved");
        verifyState(success("save", profile, 2L), 3, 1, "Saved");
        profile.put("name", "Stale");
        require(error("save", profile, 2L).equals("REVISION_CONFLICT"), "incorrect stale-write error");
        require(error("save", profile, 3.0).equals("INVALID_REQUEST"), "floating revision was accepted");
        require(error("unknown", null, null).equals("UNKNOWN_OPERATION"), "incorrect unimplemented-operation error");
        verifyState(success("load", null, null), 3, 1, "Saved");

        // Make publication impossible using only the isolated application's own files.
        require(response.delete() && response.mkdir(), "cannot set up response failure");
        try {
            try {
                request("save", profile, 3L);
                throw new AssertionError("response failure did not escape dispatch");
            } catch (IllegalStateException expected) {
                require(expected.getMessage().equals("BRIDGE_RESPONSE_UNAVAILABLE"), "incorrect publish failure");
            }
        } finally {
            require(response.delete(), "cannot restore response location");
        }
        verifyState(success("load", null, null), 3, 1, "Saved");
        verifyState(success("beginSession", null, null), 4, 2, "Saved");
    }

    private void verifyReopen() throws Exception {
        verifyState(success("load", null, null), 4, 2, "Saved");
        verifyState(success("beginSession", null, null), 5, 3, "Saved");
    }

    private JSONObject success(String op, JSONObject profile, Number revision) throws Exception {
        JSONObject message = request(op, profile, revision);
        require(message.getBoolean("ok"), "request failed: " + message.optString("error"));
        return message;
    }

    private String error(String op, JSONObject profile, Number revision) throws Exception {
        JSONObject message = request(op, profile, revision);
        require(!message.getBoolean("ok"), "invalid request was accepted");
        return message.getString("error");
    }

    private JSONObject request(String op, JSONObject profile, Number revision) throws Exception {
        String id = "android-test-" + ++requestCount;
        JSONObject message = new JSONObject();
        message.put("id", id);
        message.put("op", op);
        if (profile != null) message.put("profile", profile);
        if (revision != null) message.put("expectedRevision", revision);
        String command = message.toString();
        if (revision instanceof Double) {
            // Android JSONObject writes an integral double as "3". Send a literal floating value.
            command = command.replace("\"expectedRevision\":3", "\"expectedRevision\":3.0");
        }
        NativeBridge.dispatch(command);
        JSONObject result = new JSONObject(AtomicFiles.readUtf8(response));
        require(result.getString("id").equals(id), "wrong response correlation");
        return result;
    }

    private static void verifyState(JSONObject message, long revision, long session, String name) throws Exception {
        require(message.getLong("revision") == revision, "unexpected revision");
        require(message.getLong("session") == session, "unexpected session");
        JSONObject profile = message.getJSONObject("profile");
        require(profile.getString("name").equals(name), "unexpected player name");
        JSONObject actor = profile.getJSONObject("actor");
        require(actor.get("uin").equals(Long.MAX_VALUE), "signed 64-bit max changed");
        require(actor.get("negative").equals(Long.MIN_VALUE), "signed 64-bit min changed");
        require(actor.get("uid").equals(9007199254740993L), "integer greater than 2^53 changed");
    }

    private static void require(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }
}
