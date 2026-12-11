package dev.fallstar.standalone;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

final class BridgeReadiness {
    static final String READY = "StarfallStandalone/bridge-ready.json";
    static final String READY_PENDING = "StarfallStandalone/bridge-ready.pending";
    static final String WATCH_NAME = "bridge-watch.probe";
    static final String WATCH = "StarfallStandalone/" + WATCH_NAME;
    static final String WATCH_PENDING = "StarfallStandalone/bridge-watch.pending";

    interface Observation { void ensureStarted() throws IOException; }

    private final File root;
    private final AtomicFiles.Replace replace;
    private boolean begun;

    BridgeReadiness(File root, AtomicFiles.Replace replace) throws IOException {
        this.root = root.getCanonicalFile();
        this.replace = replace;
    }

    void begin() throws IOException {
        if (begun) return;
        AtomicFiles.removeFile(AtomicFiles.containedFile(root, READY));
        AtomicFiles.removeFile(AtomicFiles.containedFile(root, READY_PENDING));
        begun = true;
    }

    void publish(ProcessIdentity identity, Observation observation) throws IOException {
        if (!begun) throw new IOException("local profile preparation has not begun");
        observation.ensureStarted();
        File ready = AtomicFiles.containedFile(root, READY);
        File pending = AtomicFiles.containedFile(root, READY_PENDING);
        AtomicFiles.removeFile(pending);
        String json = "{\"pid\":" + identity.pid + ",\"processStart\":\"" + identity.processStart + "\"}";
        AtomicFiles.writeAndSync(pending, json.getBytes(StandardCharsets.UTF_8));
        replace.move(pending, ready);
    }
}
