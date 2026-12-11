package dev.fallstar.standalone;

import java.io.File;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

public final class ResourcePreparerTest {
    private static final String FIRST = "Bundles/a";
    private static final String SECOND = "StarfallStandalone/lua/b";
    private static final String READY = "StarfallStandalone/preparation/ready.json";
    private static final String PENDING = "StarfallStandalone/preparation/install.pending";

    private final Path root;
    private final ZipFile zip;
    private final List<String> opened = new ArrayList<>();
    private final List<String> progress = new ArrayList<>();
    private final ResourcePreparer.Entry first = entry("first", FIRST, "first");
    private final ResourcePreparer.Entry second = entry("second", SECOND, "second");
    private boolean interrupt;
    private long usable = Long.MAX_VALUE;

    private ResourcePreparerTest(Path root, ZipFile zip) throws IOException {
        this.root = root;
        this.zip = zip;
        Files.createDirectories(root);
    }

    public static void main(String[] args) throws Exception {
        try (ZipFile zip = new ZipFile(args[1])) {
            ResourcePreparerTest test = new ResourcePreparerTest(new File(args[2]).toPath(), zip);
            switch (args[0]) {
                case "resume": test.resume(); break;
                case "repair": test.repair(); break;
                case "version": test.version(); break;
                case "paths": test.paths(); break;
                case "space": test.space(); break;
                case "length": test.length(); break;
                case "invalid-target": test.invalidTarget(); break;
                case "invalid-release": test.invalidRelease(); break;
                case "broken-manifest": test.brokenManifest(); break;
                default: throw new IllegalArgumentException(args[0]);
            }
            System.out.println("RESOURCE_OK " + args[0]);
        }
    }

    private void resume() throws Exception {
        interrupt = true;
        fails(() -> prepare("release-1", first, second), "simulated interruption");
        require(read(FIRST).equals("first"), "first file survives failed second copy");
        require(!Files.exists(root.resolve(SECOND)), "interrupted second file was published");
        require(!Files.exists(root.resolve(READY)), "failed release advertised as ready");

        put(PENDING, "left by force-stop");
        opened.clear();
        progress.clear();
        interrupt = false;
        prepare("release-1", first, second);
        require(opened.equals(Arrays.asList("offline/second")), "verified file copied again: " + opened);
        require(read(SECOND).equals("second"), "second not restored");
        require(!Files.exists(root.resolve(PENDING)), "stale staging file retained");
        require(progress.equals(Arrays.asList("0/2", "1/2", "2/2")), "incorrect progress: " + progress);
        require(read(READY).contains("\"releaseId\":\"release-1\""), "missing ready release id");
    }

    private void repair() throws Exception {
        prepare("release-1", first, second);
        put("StarfallStandalone/player-data", "player settings");
        put("Bundles/player-file", "player settings");
        put(SECOND, "broken");
        opened.clear();
        prepare("release-1", first, second);
        require(opened.equals(Arrays.asList("offline/second")), "same-length corruption did not trigger repair");
        require(read(SECOND).equals("second"), "repair did not install original bytes");
        require(read("StarfallStandalone/player-data").equals("player settings"), "player settings were lost");
        require(read("Bundles/player-file").equals("player settings"), "an unlisted bundle was changed");
    }

    private void version() throws Exception {
        prepare("release-1", first, second);
        opened.clear();
        fails(() -> prepare("release-2", first, entry("wrong", SECOND, "second-v2")), "SHA-256");
        require(read(SECOND).equals("second"), "failed replacement destroyed the previous bundle");
        require(!Files.exists(root.resolve(READY)), "stale marker remained after failed preparation");
        // Rebuild from an APK with the same path but new content.
        prepare("release-2", first, entry("new", SECOND, "second-v2"));
        require(read(READY).contains("\"releaseId\":\"release-2\""), "new release id not activated");
        require(read(SECOND).equals("second-v2"), "new release did not replace old payload");
    }

    private void paths() throws Exception {
        fails(() -> prepare("release-1", first, entry("second", "../escaped", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", "/escaped", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", "Bundles\\escape", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", "C:/escaped", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", FIRST + "/child", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", "bundles/A", "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", READY, "second")), "path");
        fails(() -> prepare("release-1", first, entry("second", "StarfallStandalone/bridge-response.json", "second")),
                "path");
        for (String path : Arrays.asList("bridge-ready.json", "bridge-ready.pending", "bridge-watch.probe",
                "bridge-watch.pending", "bridge-request.json", "bridge-request.pending", "bridge-ack.json",
                "bridge-ack.pending", "bridge-response.pending")) {
            fails(() -> prepare("release-1", first, entry("second", "StarfallStandalone/" + path, "second")), "path");
        }
        require(opened.isEmpty(), "read assets before validating full manifest");
        try (java.util.stream.Stream<Path> contents = Files.list(root)) {
            require(!contents.findAny().isPresent(), "invalid manifest modified output");
        }
        require(!Files.exists(root.getParent().resolve("escaped")), "escaped output created");
    }

    private void space() throws Exception {
        put(FIRST, "wrong");
        usable = 2;
        fails(() -> prepare("release-1", first, second), "need 5 bytes; available 2 bytes");
        require(read(FIRST).equals("wrong"), "space failure changed the existing file");
        require(opened.isEmpty(), "read APK before checking space needed for replacement");
        require(!Files.exists(root.resolve(READY)), "space failure advertised release");
    }

    private void length() throws Exception {
        fails(() -> prepare("release-1", entry("second", FIRST, "first")), "size");
        require(!Files.exists(root.resolve(FIRST)), "wrong-sized asset was published");
        require(!Files.exists(root.resolve(READY)), "wrong-sized release advertised");
        fails(() -> prepare("release-1", entry("first", FIRST, "longer")), "size");
        require(!Files.exists(root.resolve(PENDING)), "failed copy left a staging file");
    }

    private void invalidTarget() throws Exception {
        prepare("release-1", first, second);
        require(Files.isRegularFile(root.resolve(READY)), "initial ready marker missing");
        Files.delete(root.resolve(SECOND));
        put(SECOND + "/player-data", "keep");
        opened.clear();

        fails(() -> prepare("release-1", first, second), "resource path is not a file");

        require(!Files.exists(root.resolve(READY)), "old ready marker survived target validation failure");
        require(opened.isEmpty(), "validation failure opened a resource asset");
        require(read(SECOND + "/player-data").equals("keep"), "validation modified an unlisted file");
        require(read(FIRST).equals("first"), "validation modified an already valid resource");
    }

    private void invalidRelease() throws Exception {
        prepare("release-1", first, second);
        require(Files.isRegularFile(root.resolve(READY)), "initial ready marker missing");
        put("StarfallStandalone/player-data", "keep");
        opened.clear();

        fails(() -> prepare("invalid release id", first, second), "invalid resource release metadata");

        require(!Files.exists(root.resolve(READY)), "old ready marker survived release validation failure");
        require(opened.isEmpty(), "invalid release opened a resource asset");
        require(read("StarfallStandalone/player-data").equals("keep"), "validation modified an unlisted file");
        require(read(FIRST).equals("first"), "invalid release modified an already valid resource");
    }

    private void brokenManifest() throws Exception {
        prepare("release-1", first, second);
        require(Files.isRegularFile(root.resolve(READY)), "initial ready marker missing");
        put("StarfallStandalone/player-data", "keep");
        opened.clear();
        progress.clear();

        fails(() -> preparer().prepare(() -> {
            require(!Files.exists(root.resolve(READY)), "old ready marker still published during manifest read");
            try (InputStream input = open("offline/manifest.json")) {
                AtomicFiles.readUtf8(input);
            } catch (IOException error) {
                throw new IOException("corrupt manifest asset", error);
            }
            throw new AssertionError("manifest fixture was readable");
        }, (done, total) -> progress.add(done + "/" + total)), "corrupt manifest asset");

        require(!Files.exists(root.resolve(READY)), "old ready marker survived manifest read failure");
        require(opened.equals(Arrays.asList("offline/manifest.json")), "manifest failure opened a resource asset");
        require(progress.isEmpty(), "manifest failure started resource preparation");
        require(read("StarfallStandalone/player-data").equals("keep"), "manifest failure modified an unlisted file");
        require(read(FIRST).equals("first"), "manifest failure modified an already valid resource");
    }

    private void prepare(String release, ResourcePreparer.Entry... entries) throws IOException {
        preparer().prepare(() -> new ResourcePreparer.Release("134405862109014364", release, Arrays.asList(entries)),
                (done, total) -> progress.add(done + "/" + total));
    }

    private ResourcePreparer preparer() throws IOException {
        return new ResourcePreparer(root.toFile(), this::open, dir -> usable,
                (source, target) -> Files.move(source.toPath(), target.toPath(),
                        StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING));
    }

    private InputStream open(String name) throws IOException {
        opened.add(name);
        ZipEntry entry = zip.getEntry("assets/" + name);
        if (entry == null) throw new IOException("missing fixture asset: " + name);
        InputStream raw = zip.getInputStream(entry);
        if (!interrupt || !name.equals("offline/second")) return raw;
        return new FilterInputStream(raw) {
            private boolean failed;
            @Override public int read(byte[] data, int start, int length) throws IOException {
                if (failed) throw new IOException("simulated interruption");
                failed = true;
                return super.read(data, start, 1);
            }
        };
    }

    private static ResourcePreparer.Entry entry(String asset, String path, String content) {
        try {
            byte[] bytes = content.getBytes(StandardCharsets.UTF_8);
            byte[] sha = MessageDigest.getInstance("SHA-256").digest(bytes);
            StringBuilder hex = new StringBuilder();
            for (byte value : sha) hex.append(String.format(Locale.ROOT, "%02x", value & 0xff));
            return new ResourcePreparer.Entry("offline/" + asset, path, bytes.length, hex.toString());
        } catch (Exception error) {
            throw new AssertionError(error);
        }
    }

    private void put(String path, String value) throws IOException {
        Path file = root.resolve(path);
        Files.createDirectories(file.getParent());
        Files.write(file, value.getBytes(StandardCharsets.UTF_8));
    }

    private String read(String path) throws IOException {
        return new String(Files.readAllBytes(root.resolve(path)), StandardCharsets.UTF_8);
    }

    private static void fails(Checked operation, String detail) throws Exception {
        try {
            operation.run();
            throw new AssertionError("expected failure: " + detail);
        } catch (IOException error) {
            require(error.getMessage().contains(detail), "incorrect error: " + error.getMessage());
        }
    }

    private static void require(boolean condition, String error) {
        if (!condition) throw new AssertionError(error);
    }

    private interface Checked { void run() throws Exception; }
}
