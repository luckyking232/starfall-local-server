package dev.fallstar.standalone;

import android.app.Activity;
import android.os.Bundle;
import android.os.Process;
import android.os.SystemClock;
import android.util.Log;
import android.widget.TextView;

import org.json.JSONObject;

import java.io.File;
import java.nio.charset.StandardCharsets;

public final class BridgeTestActivity extends Activity {
    private static final String TAG = "StarfallHostTest";
    private int requestCount;
    private File request;
    private File pending;
    private File ack;
    private File response;

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        TextView status = new TextView(this);
        status.setText("Running isolated file transport and SQLite tests");
        setContentView(status);
        String phase = getIntent().getStringExtra("phase");
        new Thread(() -> {
            try {
                File root = AndroidFiles.persistentRoot(this);
                request = new File(root, BridgeFileWorker.REQUEST);
                pending = new File(root, BridgeFileWorker.REQUEST_PENDING);
                ack = new File(root, BridgeFileWorker.ACK);
                response = new File(root, BridgeFileWorker.RESPONSE);
                File ready = new File(root, BridgeReadiness.READY);
                BridgeObserver.beginLaunch(root);
                require(!ready.exists(), "previous readiness survived new process launch");
                BridgeObserver.start(getApplication());
                require(!request.exists() && !ack.exists() && !response.exists(), "startup retained stale files");
                ProcessIdentity process = ProcessIdentity.read(new File("/proc/self/stat"), Process.myPid());
                JSONObject marker = new JSONObject(AtomicFiles.readUtf8(ready));
                require(marker.getInt("pid") == process.pid
                                && marker.get("processStart").equals(process.processStart),
                        "ready marker does not identify this process");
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
        String id = "android-test-duplicate";
        JSONObject begin = new JSONObject().put("id", id).put("op", "beginSession");
        JSONObject first = exchange(begin.toString(), id);
        verifyState(first, 2, 1, "Seed");
        verifyState(exchange(begin.toString(), id), 2, 1, "Seed");
        JSONObject conflict = submit(begin.put("op", "load").toString(), id);
        require(!conflict.getBoolean("ok") && conflict.getString("error").equals("BRIDGE_REQUEST_ID_CONFLICT"),
                "duplicate ID conflict was accepted");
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
            String failureId = "android-test-publish-failure";
            JSONObject failedSave = new JSONObject().put("id", failureId).put("op", "save")
                    .put("profile", profile).put("expectedRevision", 3L);
            JSONObject failure = submit(failedSave.toString(), failureId);
            require(!failure.getBoolean("ok") && failure.getString("error").equals("BRIDGE_DISPATCH_FAILED"),
                    "incorrect publish failure acknowledgment");
        } finally {
            require(response.delete(), "cannot restore response location");
        }
        verifyState(success("load", null, null), 3, 1, "Saved");
        verifyState(success("beginSession", null, null), 4, 2, "Saved");
        File root = AndroidFiles.persistentRoot(this);
        File ready = new File(root, BridgeReadiness.READY);
        String marker = AtomicFiles.readUtf8(ready);
        BridgeObserver.beginLaunch(root);
        require(AtomicFiles.readUtf8(ready).equals(marker), "same-process launcher withdrew readiness");
        BridgeObserver.start(getApplication());
        require(request.isFile() && ack.isFile() && response.isFile(), "same-process start cleared live transport");
        require(AtomicFiles.readUtf8(ready).equals(marker), "same-process start changed readiness");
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
        return exchange(command, id);
    }

    private JSONObject exchange(String command, String id) throws Exception {
        JSONObject acknowledgment = submit(command, id);
        require(acknowledgment.getBoolean("ok"), "transport rejected request");
        JSONObject result = new JSONObject(AtomicFiles.readUtf8(response));
        require(result.getString("id").equals(id), "wrong response correlation");
        return result;
    }

    private JSONObject submit(String command, String id) throws Exception {
        // Allow a replay test to observe a newly published ACK for the same ID.
        if (ack.isFile()) require(ack.delete(), "cannot remove test acknowledgment");
        AtomicFiles.writeAndSync(pending, command.getBytes(StandardCharsets.UTF_8));
        AndroidFiles.replace(pending, request);
        long deadline = SystemClock.elapsedRealtime() + 8_000;
        while (SystemClock.elapsedRealtime() < deadline) {
            if (ack.isFile()) {
                JSONObject message = new JSONObject(AtomicFiles.readUtf8(ack));
                if (id.equals(message.optString("id"))) return message;
            }
            SystemClock.sleep(20);
        }
        throw new AssertionError("FileObserver acknowledgment timeout");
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
