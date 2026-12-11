package dev.fallstar.standalone;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

final class ResourcePreparer {
    private static final String PREPARATION = "StarfallStandalone/preparation";
    private static final String READY = PREPARATION + "/ready.json";
    private static final String PENDING = PREPARATION + "/install.pending";
    private static final String[] RESERVED = {
        PREPARATION, "StarfallStandalone/diagnostics",
        BridgeFileWorker.REQUEST, BridgeFileWorker.REQUEST_PENDING, BridgeFileWorker.ACK, BridgeFileWorker.ACK_PENDING,
        BridgeFileWorker.RESPONSE, BridgeFileWorker.RESPONSE_PENDING,
        BridgeReadiness.READY, BridgeReadiness.READY_PENDING, BridgeReadiness.WATCH, BridgeReadiness.WATCH_PENDING
    };

    interface Assets { InputStream open(String name) throws IOException; }
    interface Manifest { Release read() throws IOException; }
    interface Space { long usableBytes(File directory); }
    interface Progress { void update(int completed, int total); }

    static final class Entry {
        final String asset;
        final String path;
        final long size;
        final String sha256;

        Entry(String asset, String path, long size, String sha256) {
            this.asset = asset;
            this.path = path;
            this.size = size;
            this.sha256 = sha256;
        }
    }

    static final class Release {
        final String version;
        final String id;
        final List<Entry> entries;

        Release(String version, String id, List<Entry> entries) {
            this.version = version;
            this.id = id;
            this.entries = new ArrayList<>(entries);
        }

        byte[] readyMarker() {
            String json = "{\"schema\":1,\"resourceVersion\":\"" + version + "\",\"releaseId\":\"" + id + "\"}\n";
            return json.getBytes(StandardCharsets.UTF_8);
        }
    }

    private final File root;
    private final Assets assets;
    private final Space space;
    private final AtomicFiles.Replace replace;

    ResourcePreparer(File root, Assets assets, Space space, AtomicFiles.Replace replace) throws IOException {
        this.root = root.getCanonicalFile();
        this.assets = assets;
        this.space = space;
        this.replace = replace;
    }

    Release prepare(Manifest manifest, Progress progress) throws IOException {
        File ready = AtomicFiles.containedFile(root, READY);
        // A previous successful launch cannot certify the current preparation attempt.
        AtomicFiles.removeFile(ready);
        Release release = manifest.read();
        validate(release);
        File pending = AtomicFiles.containedFile(root, PENDING);
        AtomicFiles.requireDirectory(pending.getParentFile());
        AtomicFiles.removeFile(pending);

        byte[] buffer = new byte[256 * 1024];
        int completed = 0;
        int total = release.entries.size();
        progress.update(completed, total);
        try {
            for (Entry entry : release.entries) {
                File target = AtomicFiles.containedFile(root, entry.path);
                if (!matches(entry, target, buffer)) {
                    install(entry, target, pending, buffer);
                }
                progress.update(++completed, total);
            }
            byte[] marker = release.readyMarker();
            requireSpace(pending.getParentFile(), marker.length, READY);
            AtomicFiles.writeAndSync(pending, marker);
            replace.move(pending, ready);
        } catch (IOException error) {
            try {
                AtomicFiles.removeFile(pending);
            } catch (IOException cleanupError) {
                error.addSuppressed(cleanupError);
            }
            throw error;
        }
        return release;
    }

    private void validate(Release release) throws IOException {
        String identifier = "[A-Za-z0-9][A-Za-z0-9._-]{0,127}";
        if (!release.version.matches(identifier) || !release.id.matches(identifier) || release.entries.isEmpty()) {
            throw new IOException("invalid resource release metadata");
        }
        Set<String> paths = new HashSet<>();
        for (Entry entry : release.entries) {
            validateRelative(entry.asset);
            validateRelative(entry.path);
            if (!entry.asset.startsWith("offline/") || entry.asset.equals("offline/manifest.json")
                    || entry.asset.equals("offline/local-seed.json") || entry.size < 0
                    || !entry.sha256.matches("[0-9a-f]{64}")) {
                throw new IOException("invalid resource manifest entry: " + entry.path);
            }
            String folded = fold(entry.path);
            if (!paths.add(folded)) {
                throw new IOException("duplicate resource path: " + entry.path);
            }
            for (String reserved : RESERVED) {
                if (within(folded, fold(reserved)) || within(fold(reserved), folded)) {
                    throw new IOException("reserved resource path: " + entry.path);
                }
            }
            File file = AtomicFiles.containedFile(root, entry.path);
            if (file.exists() && !file.isFile()) {
                throw new IOException("resource path is not a file: " + entry.path);
            }
        }
        for (String file : paths) {
            for (int end = file.indexOf('/'); end >= 0; end = file.indexOf('/', end + 1)) {
                if (paths.contains(file.substring(0, end))) {
                    throw new IOException("conflicting resource path: " + file);
                }
            }
        }
    }

    private static void validateRelative(String path) throws IOException {
        for (String part : path.split("/", -1)) {
            if (part.isEmpty() || part.equals(".") || part.equals("..")) {
                throw new IOException("invalid resource path: " + path);
            }
            for (int index = 0; index < part.length(); index++) {
                char ch = part.charAt(index);
                if (ch < 32 || ch == '\\' || ch == ':') {
                    throw new IOException("invalid resource path: " + path);
                }
            }
        }
    }

    private static String fold(String path) {
        return path.toLowerCase(Locale.ROOT);
    }

    private static boolean within(String path, String parent) {
        return path.equals(parent) || path.startsWith(parent + "/");
    }

    private static boolean matches(Entry entry, File target, byte[] buffer) throws IOException {
        if (!target.isFile() || entry.size != target.length()) return false;
        MessageDigest digest = sha256();
        long size = 0;
        try (InputStream input = new FileInputStream(target)) {
            int count;
            while ((count = input.read(buffer)) != -1) {
                size += count;
                digest.update(buffer, 0, count);
            }
        }
        return size == entry.size && entry.sha256.equals(hex(digest.digest()));
    }

    private void install(Entry entry, File target, File pending, byte[] buffer) throws IOException {
        requireSpace(pending.getParentFile(), entry.size, entry.path);
        AtomicFiles.requireDirectory(target.getParentFile());
        MessageDigest digest = sha256();
        long remaining = entry.size;
        try (InputStream input = assets.open(entry.asset); FileOutputStream output = new FileOutputStream(pending)) {
            int count;
            while ((count = input.read(buffer)) != -1) {
                if (count > remaining) throw new IOException("asset exceeds declared size: " + entry.path);
                output.write(buffer, 0, count);
                digest.update(buffer, 0, count);
                remaining -= count;
            }
            if (remaining != 0) throw new IOException("asset smaller than declared size: " + entry.path);
            if (!entry.sha256.equals(hex(digest.digest()))) {
                throw new IOException("asset SHA-256 mismatch: " + entry.path);
            }
            output.getFD().sync();
        }
        replace.move(pending, AtomicFiles.containedFile(root, entry.path));
    }

    private void requireSpace(File directory, long needed, String path) throws IOException {
        long available = space.usableBytes(directory);
        if (needed > available) {
            throw new IOException("存储空间不足 (need " + needed + " bytes; available " + available + " bytes): " + path);
        }
    }

    private static MessageDigest sha256() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException error) {
            throw new AssertionError(error);
        }
    }

    private static String hex(byte[] bytes) {
        char[] symbols = "0123456789abcdef".toCharArray();
        char[] result = new char[bytes.length * 2];
        for (int index = 0; index < bytes.length; index++) {
            result[index * 2] = symbols[(bytes[index] & 0xff) >>> 4];
            result[index * 2 + 1] = symbols[bytes[index] & 0xf];
        }
        return new String(result);
    }
}
