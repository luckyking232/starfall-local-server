package dev.fallstar.standalone;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

public final class BridgeFileWorkerTest {
    private final Path root;
    private final Path directory;
    private final Path request;
    private final Path ack;
    private final Path response;
    private final AtomicInteger dispatches = new AtomicInteger();

    private BridgeFileWorkerTest(Path root) throws IOException {
        this.root = root;
        directory = Files.createDirectories(root.resolve("StarfallStandalone"));
        request = directory.resolve("bridge-request.json");
        ack = directory.resolve("bridge-ack.json");
        response = directory.resolve("bridge-response.json");
    }

    public static void main(String[] args) throws Exception {
        BridgeFileWorkerTest test = new BridgeFileWorkerTest(new File(args[1]).toPath());
        switch (args[0]) {
            case "completion": test.completion(); break;
            case "failure": test.failure(); break;
            case "duplicate": test.duplicate(); break;
            case "startup": test.startup(); break;
            default: throw new IllegalArgumentException(args[0]);
        }
        System.out.println("BRIDGE_OK " + args[0]);
    }

    private void completion() throws Exception {
        CountDownLatch responseWritten = new CountDownLatch(1);
        CountDownLatch transactionFinished = new CountDownLatch(1);
        BridgeFileWorker worker = worker(payload -> {
            try {
                publish(response, "uncommitted response");
                responseWritten.countDown();
                require(transactionFinished.await(10, TimeUnit.SECONDS), "transaction latch timed out");
            } catch (IOException | InterruptedException error) {
                throw new AssertionError(error);
            }
        });
        worker.start();
        publish(request, "{\"id\":\"one\",\"op\":\"beginSession\"}");
        ExecutorService executor = Executors.newSingleThreadExecutor();
        try {
            Future<?> completion = executor.submit(() -> { worker.processRequest(); return null; });
            require(responseWritten.await(10, TimeUnit.SECONDS), "dispatch did not publish a response");
            require(read(response).equals("uncommitted response"), "response not staged");
            require(!Files.exists(ack), "ack published before dispatch returned");
            publish(request, "{\"id\":\"two\",\"op\":\"load\"}");
            transactionFinished.countDown();
            completion.get(10, TimeUnit.SECONDS);
            require(read(ack).equals(acknowledgment("one", null)), "completion acknowledgment missing");
            require(read(request).contains("\"two\""), "worker deleted the next request");
        } finally {
            transactionFinished.countDown();
            executor.shutdownNow();
        }
    }

    private void failure() throws Exception {
        BridgeFileWorker worker = worker(value -> { throw new IllegalStateException("PRIVATE profile contents"); });
        worker.start();
        publish(request, "{\"id\":\"one\",\"op\":\"save\"}");
        worker.processRequest();
        require(read(ack).equals(acknowledgment("one", "BRIDGE_DISPATCH_FAILED")), "incorrect failure ack");
        require(!Files.exists(response), "exception fabricated a response");
    }

    private void duplicate() throws Exception {
        BridgeFileWorker worker = worker(value -> dispatches.incrementAndGet());
        worker.start();
        String first = "{\"id\":\"one\",\"op\":\"beginSession\"}";
        publish(request, first);
        worker.processRequest();
        worker.processRequest();
        publish(request, "{\"id\":\"one\",\"op\":\"load\"}");
        worker.processRequest();
        require(read(ack).equals(acknowledgment("one", "BRIDGE_REQUEST_ID_CONFLICT")), "missing ID conflict");
        require(dispatches.get() == 1, "duplicate or conflicting request was executed");
        publish(request, first);
        worker.processRequest();
        require(read(ack).equals(acknowledgment("one", null)), "duplicate did not restore acknowledgment");
        publish(request, "{\"id\":\"two\",\"op\":\"load\"}");
        worker.processRequest();
        publish(request, first);
        worker.processRequest();
        require(read(ack).equals(acknowledgment("one", "BRIDGE_RESPONSE_EXPIRED")), "expired result reported success");
        require(dispatches.get() == 2, "past request was executed again");
    }

    private void startup() throws Exception {
        publish(request, "{\"id\":\"old\",\"op\":\"beginSession\"}");
        publish(ack, acknowledgment("old", null));
        publish(response, "old response");
        Path player = directory.resolve("player-data");
        Path profile = root.resolve("standalone-profile.sqlite3");
        publish(player, "player data");
        publish(profile, "private fixture");
        BridgeFileWorker worker = worker(value -> dispatches.incrementAndGet());
        worker.start();
        worker.processRequest();
        require(!Files.exists(request) && !Files.exists(ack) && !Files.exists(response), "stale files survived start");
        require(dispatches.get() == 0, "stale request was replayed");
        require(read(player).equals("player data") && read(profile).equals("private fixture"), "startup modified data");
        publish(request, "{\"id\":\"new\",\"op\":\"load\"}");
        worker.start();
        worker.processRequest();
        require(dispatches.get() == 1, "repeat start removed a fresh request");
    }

    private BridgeFileWorker worker(BridgeFileWorker.Dispatch dispatch) throws IOException {
        return new BridgeFileWorker(root.toFile(), BridgeFileWorkerTest::move, new BridgeFileWorker.Codec() {
            @Override public String requestId(String requestJson) {
                return requestJson.split("\"")[3];
            }

            @Override public byte[] acknowledgment(String id, String error) {
                return BridgeFileWorkerTest.acknowledgment(id, error).getBytes(StandardCharsets.UTF_8);
            }
        }, dispatch);
    }

    private static String acknowledgment(String id, String error) {
        if (error == null) return "{\"id\":\"" + id + "\",\"ok\":true}";
        return "{\"id\":\"" + id + "\",\"ok\":false,\"error\":\"" + error + "\"}";
    }

    private static void move(File source, File target) throws IOException {
        Files.move(source.toPath(), target.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
    }

    private static void publish(Path destination, String contents) throws IOException {
        Path temporary = Files.createTempFile(destination.getParent(), "request-test-", ".tmp");
        Files.write(temporary, contents.getBytes(StandardCharsets.UTF_8));
        move(temporary.toFile(), destination.toFile());
    }

    private static String read(Path path) throws IOException {
        return new String(Files.readAllBytes(path), StandardCharsets.UTF_8);
    }

    private static void require(boolean condition, String description) {
        if (!condition) throw new AssertionError(description);
    }
}
