package dev.fallstar.standalone;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;

public final class BridgeReadinessTest {
    private static final int PID = 7523;
    private static final String PROCESS_START = "9007199254740993";

    private final Path root;
    private final Path ready;
    private final Path pending;
    private final Path stat;
    private final BridgeReadiness readiness;

    private BridgeReadinessTest(Path root) throws IOException {
        this.root = root;
        Path directory = Files.createDirectories(root.resolve("StarfallStandalone"));
        ready = directory.resolve("bridge-ready.json");
        pending = directory.resolve("bridge-ready.pending");
        stat = root.resolve("self-stat");
        readiness = new BridgeReadiness(root.toFile(), (temporary, target) -> Files.move(
                temporary.toPath(), target.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING));
    }

    public static void main(String[] args) throws Exception {
        BridgeReadinessTest test = new BridgeReadinessTest(new File(args[1]).toPath());
        switch (args[0]) {
            case "process-stat": test.processStat(); break;
            case "order": test.order(); break;
            case "failure": test.failure(); break;
            case "reentry": test.reentry(); break;
            default: throw new IllegalArgumentException(args[0]);
        }
        System.out.println("READY_OK " + args[0]);
    }

    private void processStat() throws Exception {
        ProcessIdentity identity = identity();
        require(identity.pid == PID && identity.processStart.equals(PROCESS_START), "wrong proc identity");
        fails(() -> ProcessIdentity.read(stat.toFile(), PID + 1), "process identity");
        put(stat, fixture("oopsy"));
        fails(() -> ProcessIdentity.read(stat.toFile(), PID), "process identity");
        put(stat, PID + " (malformed) S 1");
        fails(() -> ProcessIdentity.read(stat.toFile(), PID), "process identity");
    }

    private void order() throws Exception {
        put(ready, "{\"pid\":99,\"processStart\":\"100\"}");
        put(pending, "previously interrupted");
        readiness.begin();
        require(!Files.exists(ready) && !Files.exists(pending), "stale readiness survived launch start");
        readiness.publish(identity(), () -> {
            require(!Files.exists(ready), "ready published before observer start finished");
            require(!Files.exists(pending), "ready staging began before observer start finished");
        });
        require(read(ready).equals(marker()), "incorrect process marker");
        require(!Files.exists(pending), "ready staging file survived publication");
    }

    private void failure() throws Exception {
        put(ready, "stale");
        Path profile = root.resolve("standalone-profile.sqlite3");
        put(profile, "keep private profile");
        Path player = root.resolve("StarfallStandalone/player-settings");
        put(player, "keep settings");
        readiness.begin();
        fails(() -> readiness.publish(identity(), () -> { throw new IOException("observer unavailable"); }),
                "observer unavailable");
        require(!Files.exists(ready) && !Files.exists(pending), "failed launch published readiness");
        require(read(profile).equals("keep private profile") && read(player).equals("keep settings"),
                "startup wrote unrelated state");
    }

    private void reentry() throws Exception {
        readiness.begin();
        readiness.publish(identity(), () -> {});
        Path request = ready.resolveSibling("bridge-request.json");
        put(request, "current request");
        readiness.begin();
        require(read(ready).equals(marker()), "same-process launch invalidated current readiness");
        require(read(request).equals("current request"), "same-process launch cleared active transport");
        readiness.publish(identity(), () -> require(read(ready).equals(marker()), "republish removed current marker"));
        require(read(ready).equals(marker()), "same-process launch changed process identity");
    }

    private ProcessIdentity identity() throws IOException {
        put(stat, fixture(PROCESS_START));
        return ProcessIdentity.read(stat.toFile(), PID);
    }

    private static String fixture(String processStart) {
        StringBuilder value = new StringBuilder(PID + " (Activity (with space) and ) in\nits name) S");
        for (int field = 4; field < 22; field++) value.append(' ').append(field);
        return value.append(' ').append(processStart).append(" 23 24\n").toString();
    }

    private static String marker() {
        return "{\"pid\":" + PID + ",\"processStart\":\"" + PROCESS_START + "\"}";
    }

    private static void put(Path path, String data) throws IOException {
        Files.write(path, data.getBytes(StandardCharsets.UTF_8));
    }

    private static String read(Path path) throws IOException {
        return new String(Files.readAllBytes(path), StandardCharsets.UTF_8);
    }

    private static void fails(Checked action, String expected) throws Exception {
        try {
            action.run();
            throw new AssertionError("expected failure: " + expected);
        } catch (IOException error) {
            require(error.getMessage().contains(expected), "wrong cause: " + error.getMessage());
        }
    }

    private static void require(boolean condition, String description) {
        if (!condition) throw new AssertionError(description);
    }

    private interface Checked { void run() throws Exception; }
}
