package dev.fallstar.standalone;

import android.app.Application;
import android.content.ComponentCallbacks;
import android.content.res.Configuration;
import android.os.FileObserver;
import android.os.Process;
import android.util.Log;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

final class BridgeObserver extends FileObserver implements ComponentCallbacks {
    private static BridgeObserver instance;
    private static BridgeReadiness readiness;

    private final BridgeFileWorker worker;
    private final CountDownLatch watching = new CountDownLatch(1);
    private final ExecutorService serial = Executors.newSingleThreadExecutor();

    @SuppressWarnings("deprecation")
    private BridgeObserver(File directory, BridgeFileWorker worker) {
        super(directory.getPath(), MOVED_TO);
        this.worker = worker;
    }

    static synchronized void beginLaunch(File root) throws IOException {
        if (readiness != null) return;
        BridgeReadiness current = new BridgeReadiness(root, AndroidFiles::replace);
        current.begin();
        readiness = current;
    }

    static synchronized void start(Application application) throws IOException {
        File root = AndroidFiles.persistentRoot(application);
        beginLaunch(root);
        ProcessIdentity identity = ProcessIdentity.read(new File("/proc/self/stat"), Process.myPid());
        readiness.publish(identity, () -> ensureObservation(application, root));
        Log.i(NativeBootstrap.TAG, "Local profile bridge ready, pid=" + identity.pid);
    }

    private static void ensureObservation(Application application, File root) throws IOException {
        if (instance != null) return;
        BridgeFileWorker worker = new BridgeFileWorker(root, AndroidFiles::replace,
                new JsonCodec(), NativeBridge::dispatch);
        worker.start();
        NativeBridge.initialize(application);
        File directory = AtomicFiles.containedFile(root, BridgeFileWorker.DIRECTORY);
        BridgeObserver observer = new BridgeObserver(directory, worker);
        observer.startWatching();
        try {
            observer.verifyObservation(root);
            application.registerComponentCallbacks(observer);
        } catch (IOException | RuntimeException failure) {
            observer.stopWatching();
            throw failure;
        }
        instance = observer;
    }

    private void verifyObservation(File root) throws IOException {
        File probe = AtomicFiles.containedFile(root, BridgeReadiness.WATCH);
        File pending = AtomicFiles.containedFile(root, BridgeReadiness.WATCH_PENDING);
        try {
            AtomicFiles.removeFile(pending);
            AtomicFiles.writeAndSync(pending, new byte[0]);
            AndroidFiles.replace(pending, probe);
            if (!watching.await(5, TimeUnit.SECONDS)) {
                throw new IOException("local profile directory observer did not receive its test event");
            }
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw new IOException("local profile observation interrupted", error);
        } finally {
            AtomicFiles.removeFile(pending);
            AtomicFiles.removeFile(probe);
        }
    }

    @Override public void onEvent(int event, String path) {
        if ((event & MOVED_TO) == 0) return;
        if (BridgeReadiness.WATCH_NAME.equals(path)) {
            watching.countDown();
            return;
        }
        if (!BridgeFileWorker.REQUEST_NAME.equals(path)) return;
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
