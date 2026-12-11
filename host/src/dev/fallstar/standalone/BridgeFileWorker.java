package dev.fallstar.standalone;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

final class BridgeFileWorker {
    static final String DIRECTORY = "StarfallStandalone";
    static final String REQUEST_NAME = "bridge-request.json";
    static final String REQUEST = DIRECTORY + "/" + REQUEST_NAME;
    static final String REQUEST_PENDING = DIRECTORY + "/bridge-request.pending";
    static final String ACK = DIRECTORY + "/bridge-ack.json";
    static final String ACK_PENDING = DIRECTORY + "/bridge-ack.pending";
    static final String RESPONSE = DIRECTORY + "/bridge-response.json";
    static final String RESPONSE_PENDING = DIRECTORY + "/bridge-response.pending";

    interface Dispatch { void invoke(String request); }

    interface Codec {
        String requestId(String request) throws IOException;
        byte[] acknowledgment(String id, String error) throws IOException;
    }

    private static final class Completed {
        final byte[] digest;
        final String error;

        Completed(byte[] digest, String error) {
            this.digest = digest;
            this.error = error;
        }
    }

    private final File root;
    private final AtomicFiles.Replace replace;
    private final Codec codec;
    private final Dispatch dispatch;
    private final Map<String, Completed> handled = new HashMap<>();
    private String latestId;
    private boolean started;

    BridgeFileWorker(File root, AtomicFiles.Replace replace, Codec codec, Dispatch dispatch) throws IOException {
        this.root = root.getCanonicalFile();
        this.replace = replace;
        this.codec = codec;
        this.dispatch = dispatch;
    }

    synchronized void start() throws IOException {
        if (started) return;
        File request = AtomicFiles.containedFile(root, REQUEST);
        AtomicFiles.requireDirectory(request.getParentFile());
        for (String path : new String[] {REQUEST, REQUEST_PENDING, ACK, ACK_PENDING, RESPONSE, RESPONSE_PENDING}) {
            AtomicFiles.removeFile(AtomicFiles.containedFile(root, path));
        }
        started = true;
    }

    synchronized void processRequest() throws IOException {
        if (!started) throw new IllegalStateException("BRIDGE_UNINITIALIZED");
        File request = AtomicFiles.containedFile(root, REQUEST);
        if (!request.isFile()) return;

        byte[] bytes = AtomicFiles.readBytes(request);
        String payload = StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString();
        String id = codec.requestId(payload);
        byte[] digest = digest(bytes);
        Completed previous = handled.get(id);
        String error;
        if (previous == null) {
            error = execute(payload);
            // Record a completed transaction even if the subsequent acknowledgment write fails.
            handled.put(id, new Completed(digest, error));
            latestId = id;
        } else if (!Arrays.equals(previous.digest, digest)) {
            error = "BRIDGE_REQUEST_ID_CONFLICT";
        } else if (!id.equals(latestId)) {
            // The transport has one response slot. An older response cannot be acknowledged again.
            error = "BRIDGE_RESPONSE_EXPIRED";
        } else {
            error = previous.error;
        }
        publishAck(id, error);
    }

    private String execute(String payload) {
        try {
            dispatch.invoke(payload);
            return null;
        } catch (RuntimeException error) {
            return "BRIDGE_DISPATCH_FAILED";
        }
    }

    private void publishAck(String id, String error) throws IOException {
        File ack = AtomicFiles.containedFile(root, ACK);
        File pending = AtomicFiles.containedFile(root, ACK_PENDING);
        AtomicFiles.removeFile(pending);
        AtomicFiles.writeAndSync(pending, codec.acknowledgment(id, error));
        replace.move(pending, ack);
    }

    private static byte[] digest(byte[] request) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(request);
        } catch (NoSuchAlgorithmException error) {
            throw new AssertionError(error);
        }
    }
}
