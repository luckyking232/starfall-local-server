package dev.fallstar.standalone;

import android.app.Application;
import android.content.ComponentCallbacks;
import android.content.res.Configuration;
import android.os.FileObserver;
import android.util.Log;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class BridgeObserver extends FileObserver implements ComponentCallbacks {
    private static BridgeObserver instance;

    private final BridgeFileWorker worker;
    private final ExecutorService serial = Executors.newSingleThreadExecutor();

    @SuppressWarnings("deprecation")
    private BridgeObserver(File directory, BridgeFileWorker worker) {
        super(directory.getPath(), MOVED_TO);
        this.worker = worker;
    }

    static synchronized void start(Application application) throws IOException {
        if (instance != null) return;

        File root = AndroidFiles.persistentRoot(application);
        BridgeFileWorker worker = new BridgeFileWorker(root, AndroidFiles::replace,
                new JsonCodec(), NativeBridge::dispatch);
        worker.start();
        NativeBridge.initialize(application);
        File directory = AtomicFiles.containedFile(root, BridgeFileWorker.DIRECTORY);
        BridgeObserver observer = new BridgeObserver(directory, worker);
        observer.startWatching();
        try {
            application.registerComponentCallbacks(observer);
        } catch (RuntimeException failure) {
            observer.stopWatching();
            throw failure;
        }
        instance = observer;
        Log.i(NativeBootstrap.TAG, "Local profile bridge ready");
    }

    @Override public void onEvent(int event, String path) {
        if ((event & MOVED_TO) == 0 || !BridgeFileWorker.REQUEST_NAME.equals(path)) return;
        serial.execute(() -> {
            try {
                worker.processRequest();
            } catch (IOException | SecurityException failure) {
                Log.e(NativeBootstrap.TAG, "Local profile transport failed");
            }
        });
    }

    @Override public void onConfigurationChanged(Configuration configuration) {}
    @SuppressWarnings("deprecation")
    @Override public void onLowMemory() {}

    private static final class JsonCodec implements BridgeFileWorker.Codec {
        @Override public String requestId(String request) throws IOException {
            try {
                String id = HostJson.string(HostJson.object(request), "id");
                if (!id.isEmpty()) return id;
            } catch (JSONException ignored) {
                // There is no correlation ID for an invalid publication.
            }
            throw new IOException("BRIDGE_INVALID_REQUEST");
        }

        @Override public byte[] acknowledgment(String id, String error) throws IOException {
            try {
                JSONObject ack = new JSONObject();
                ack.put("id", id);
                ack.put("ok", error == null);
                if (error != null) ack.put("error", error);
                String encoded = ack.toString();
                if (encoded != null) return encoded.getBytes(StandardCharsets.UTF_8);
            } catch (JSONException ignored) {
                // Only local transport metadata is written here.
            }
            throw new IOException("BRIDGE_ACK_ENCODING_FAILED");
        }
    }
}
