package dev.fallstar.standalone;

import android.content.Context;
import android.content.res.AssetManager;
import android.database.SQLException;
import android.util.Log;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;

public final class NativeBridge {
    private static final String RESPONSE = "StarfallStandalone/bridge-response.json";
    private static final String PENDING = "StarfallStandalone/bridge-response.pending";
    private static final String SEED = "offline/local-seed.json";

    private static Context context;
    private static ProfileStore store;

    private NativeBridge() {}

    static synchronized void initialize(Context application) {
        context = application.getApplicationContext();
    }

    public static synchronized void dispatch(String requestJson) {
        if (context == null) throw new IllegalStateException("BRIDGE_UNINITIALIZED");
        String id = "";
        String error;
        try {
            if (requestJson == null) throw new JSONException("missing request");
            JSONObject request = HostJson.object(requestJson);
            id = HostJson.string(request, "id");
            if (id.isEmpty()) throw new JSONException("empty request id");
            String operation = HostJson.string(request, "op");
            JSONObject profile = null;
            long expected = 0;
            switch (operation) {
                case "load":
                case "beginSession":
                    break;
                case "save":
                    profile = request.getJSONObject("profile");
                    expected = HostJson.integer(request, "expectedRevision");
                    if (expected < 1) throw new JSONException("invalid expected revision");
                    break;
                default:
                    throw new ProfileStore.Failure("UNKNOWN_OPERATION");
            }
            if (store == null) store = new ProfileStore(context, NativeBridge::readSeed);
            String responseId = id;
            store.exchange(operation, profile, expected, snapshot -> publishSuccess(responseId, snapshot));
            return;
        } catch (ProfileStore.Failure failure) {
            error = failure.getMessage();
        } catch (JSONException failure) {
            error = "INVALID_REQUEST";
        } catch (SQLException | IOException | SecurityException failure) {
            error = "STORAGE_ERROR";
            Log.e(StandaloneApplication.TAG, "Profile exchange failed: " + failure.getClass().getSimpleName());
        }
        try {
            JSONObject response = new JSONObject();
            response.put("id", id);
            response.put("ok", false);
            response.put("error", error);
            publish(response);
        } catch (IOException | JSONException | SecurityException failure) {
            Log.e(StandaloneApplication.TAG, "Bridge response unavailable");
            throw new IllegalStateException("BRIDGE_RESPONSE_UNAVAILABLE");
        }
    }

    private static JSONObject readSeed() throws ProfileStore.Failure {
        AssetManager assets = context.getAssets();
        try (InputStream input = assets.open(SEED, AssetManager.ACCESS_STREAMING)) {
            return HostJson.object(AtomicFiles.readUtf8(input));
        } catch (IOException error) {
            throw new ProfileStore.Failure("SEED_UNAVAILABLE");
        } catch (JSONException error) {
            throw new ProfileStore.Failure("SEED_INVALID");
        }
    }

    private static void publishSuccess(String id, ProfileStore.Snapshot snapshot) throws IOException {
        try {
            JSONObject response = new JSONObject();
            response.put("id", id);
            response.put("ok", true);
            response.put("revision", snapshot.revision);
            response.put("profile", snapshot.profile);
            response.put("session", snapshot.session);
            publish(response);
        } catch (JSONException error) {
            throw new IOException("cannot encode bridge response", error);
        }
    }

    private static void publish(JSONObject response) throws IOException {
        String encoded = response.toString();
        if (encoded == null) throw new IOException("cannot encode bridge response");
        File root = AndroidFiles.persistentRoot(context);
        File target = AtomicFiles.containedFile(root, RESPONSE);
        File pending = AtomicFiles.containedFile(root, PENDING);
        AtomicFiles.requireDirectory(pending.getParentFile());
        AtomicFiles.removeFile(pending);
        try {
            AtomicFiles.writeAndSync(pending, encoded.getBytes(StandardCharsets.UTF_8));
            AndroidFiles.replace(pending, target);
        } catch (IOException error) {
            try {
                AtomicFiles.removeFile(pending);
            } catch (IOException cleanupError) {
                error.addSuppressed(cleanupError);
            }
            throw error;
        }
    }
}
