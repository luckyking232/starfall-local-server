package dev.starfall.localserver;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.Build;
import android.os.IBinder;
import android.os.SystemClock;
import android.service.notification.StatusBarNotification;
import android.widget.Button;
import android.widget.TextView;

import androidx.test.core.app.ActivityScenario;
import androidx.test.core.app.ApplicationProvider;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;

import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.function.Predicate;

@RunWith(AndroidJUnit4.class)
public final class EmbeddedServerTest {
    private static final long TIMESTAMP = 9007199254740997L;
    private static final String UPDATE_PATH = "/Android/UpdateInfo/updateinfo.json";
    private static final String BUNDLES_PATH = "/Android/Bundles";

    @Test
    public void foregroundServerRetainsProtocolChangesAcrossRestart() throws Exception {
        Context app = ApplicationProvider.getApplicationContext();
        if (Build.VERSION.SDK_INT >= 33) {
            InstrumentationRegistry.getInstrumentation().getUiAutomation()
                    .grantRuntimePermission(app.getPackageName(), Manifest.permission.POST_NOTIFICATIONS);
        }
        ServerConnection connection = new ServerConnection();
        Intent serviceIntent = new Intent(app, LocalServerService.class);
        try (ActivityScenario<MainActivity> activity = ActivityScenario.launch(MainActivity.class)) {
            assertTrue(app.bindService(serviceIntent, connection, Context.BIND_AUTO_CREATE));
            try (SyntheticSnapshot snapshot = new SyntheticSnapshot(app)) {
                assertTrue("Service did not bind", connection.connected.await(20, TimeUnit.SECONDS));
                LocalServerService.Controls server = connection.controls;
                assertNotNull(server);

                activity.onActivity(view -> {
                    TextView access = view.findViewById(R.id.client_access);
                    assertEquals(view.getString(R.string.client_access), access.getText().toString());
                    Button game = view.findViewById(R.id.open_game);
                    assertFalse("The clean emulator should not have the game installed", game.isEnabled());
                });
                press(activity, R.id.start_server);
                JSONObject status = await(server, state -> state.phase == LocalServerService.Phase.RUNNING
                        && state.running()).status;
                assertEquals("127.0.0.1", status.getString("host"));
                assertEquals("demo", status.getString("slot_id"));
                assertEquals("not_verified", status.getString("client_access"));
                int port = status.getInt("port");
                assertTrue("Gateway must be listening", port > 0 && canConnect(port));
                JSONObject update = status.getJSONObject("update");
                assertTrue(update.getBoolean("running"));
                assertFalse(update.getBoolean("ready"));
                assertEquals("missing_manifest", update.getString("problem"));
                int updatePort = update.getInt("port");
                assertTrue(updatePort > 0);
                get(updatePort, UPDATE_PATH, 503);
                activity.onActivity(view -> {
                    TextView endpoint = view.findViewById(R.id.endpoint);
                    assertTrue(endpoint.getText().toString().contains(
                            view.getString(R.string.update_missing_manifest)));
                });

                press(activity, R.id.run_demo);
                JSONObject first = await(server, state -> state.demo != null).demo;
                assertTrue(first.toString(), first.getBoolean("ok"));
                JSONObject before = first.getJSONObject("before");
                JSONObject after = first.getJSONObject("after");
                assertTrue(after.getLong("card_sync") > before.getLong("card_sync"));
                assertTrue(after.getLong("item_sync") > before.getLong("item_sync"));
                assertNotEquals(before.getJSONArray("cards").toString(),
                        after.getJSONArray("cards").toString());
                assertNotEquals(before.getJSONArray("items").toString(),
                        after.getJSONArray("items").toString());

                notificationStopAction(app).send();
                LocalServerService.State stopped =
                        await(server, state -> state.phase == LocalServerService.Phase.STOPPED);
                assertFalse(stopped.running());
                assertFalse("Stopped gateway still accepts TCP connections", canConnect(port));
                assertFalse("Stopped update listener still accepts connections", canConnect(updatePort));
                activity.onActivity(view -> {
                    TextView endpoint = view.findViewById(R.id.endpoint);
                    assertTrue(endpoint.getText().toString().contains(
                            view.getString(R.string.update_stopped)));
                });

                snapshot.install();
                press(activity, R.id.start_server);
                JSONObject restarted = await(server,
                        state -> state.phase == LocalServerService.Phase.RUNNING
                                && state.running()).status.getJSONObject("update");
                assertTrue(restarted.getBoolean("ready"));
                int restartedPort = restarted.getInt("port");
                JSONObject info = new JSONObject(new String(
                        get(restartedPort, UPDATE_PATH, 200), StandardCharsets.UTF_8));
                assertEquals(TIMESTAMP, info.getLong("timestamp"));
                assertEquals("versions_vA1.D2.O3.V4_" + TIMESTAMP + ".json", info.getString("file"));
                assertEquals("http://127.0.0.1:" + restartedPort + BUNDLES_PATH,
                        info.getString("downloadURL"));
                assertEquals(snapshot.manifest.length, info.getInt("size"));
                assertEquals(md5(snapshot.manifest), info.getString("hash"));
                assertArrayEquals(snapshot.manifest,
                        get(restartedPort, BUNDLES_PATH + "/" + info.getString("file"), 200));
                assertArrayEquals(snapshot.firstCatalog,
                        get(restartedPort, BUNDLES_PATH + "/" + snapshot.firstCatalogName, 200));
                await(server, state -> state.phase == LocalServerService.Phase.RUNNING
                        && state.status.optJSONObject("update").optJSONObject("counts")
                                .optLong("requests") == 3);
                activity.onActivity(view -> {
                    TextView endpoint = view.findViewById(R.id.endpoint);
                    String expectedUpdate = view.getString(R.string.update_endpoint,
                            "127.0.0.1", restartedPort, view.getString(R.string.update_ready))
                            + "\n" + view.getString(R.string.update_counts, 3, 3, 0);
                    assertTrue(endpoint.getText().toString().endsWith(expectedUpdate));
                });
                press(activity, R.id.run_demo);
                JSONObject second = await(server, state -> state.demo != null).demo;
                assertTrue(second.toString(), second.getBoolean("ok"));
                JSONObject reopened = second.getJSONObject("before");
                assertEquals(after.getLong("card_sync"), reopened.getLong("card_sync"));
                assertEquals(after.getLong("item_sync"), reopened.getLong("item_sync"));
                assertEquals(after.getJSONArray("cards").toString(),
                        reopened.getJSONArray("cards").toString());
                assertEquals(after.getJSONArray("items").toString(),
                        reopened.getJSONArray("items").toString());
                press(activity, R.id.stop_server);
                await(server, state -> state.phase == LocalServerService.Phase.STOPPED);
                assertFalse(canConnect(restartedPort));
            } finally {
                app.stopService(serviceIntent);
                app.unbindService(connection);
            }
        }
    }

    private static byte[] get(int port, String path, int status) throws IOException {
        try (Socket connection = new Socket()) {
            connection.connect(new InetSocketAddress("127.0.0.1", port), 2_000);
            connection.setSoTimeout(4_000);
            String request = "GET " + path + " HTTP/1.1\r\nHost: 127.0.0.1:" + port
                    + "\r\nConnection: close\r\n\r\n";
            connection.getOutputStream().write(request.getBytes(StandardCharsets.US_ASCII));
            ByteArrayOutputStream response = new ByteArrayOutputStream();
            InputStream input = connection.getInputStream();
            byte[] chunk = new byte[1024];
            int count;
            while ((count = input.read(chunk)) != -1) {
                response.write(chunk, 0, count);
            }
            byte[] bytes = response.toByteArray();
            String text = new String(bytes, StandardCharsets.ISO_8859_1);
            int end = text.indexOf("\r\n\r\n");
            assertTrue("Missing HTTP headers", end > 0);
            assertEquals(Integer.toString(status), text.split(" ", 3)[1]);
            return Arrays.copyOfRange(bytes, end + 4, bytes.length);
        }
    }

    private static String md5(byte[] content) throws Exception {
        StringBuilder hex = new StringBuilder();
        for (byte value : MessageDigest.getInstance("MD5").digest(content)) {
            hex.append(String.format(Locale.ROOT, "%02x", value & 0xff));
        }
        return hex.toString();
    }

    private static final class SyntheticSnapshot implements AutoCloseable {
        private final File resources;
        private final List<File> created = new ArrayList<>();
        byte[] manifest;
        byte[] firstCatalog;
        String firstCatalogName;

        SyntheticSnapshot(Context app) {
            resources = new File(app.getFilesDir(), "server/resources");
        }

        void install() throws Exception {
            assertTrue(resources.mkdirs() || resources.isDirectory());
            assertFalse("Instrumentation needs a clean snapshot directory",
                    new File(resources, "versions.json").exists());
            JSONArray entries = new JSONArray();
            String[] categories = {"Arts", "Data", "Other", "Video"};
            for (int index = 0; index < categories.length; index++) {
                String name = categories[index];
                byte[] catalog = new byte[]{(byte) index, (byte) 0xfe, (byte) 0xff};
                String hash = md5(catalog);
                String filename = name.toLowerCase(Locale.ROOT) + "_" + hash + ".json";
                write(filename, catalog);
                entries.put(new JSONObject().put("name", name).put("hash", hash)
                        .put("size", catalog.length).put("ver", index + 1));
                if (index == 0) {
                    firstCatalog = catalog;
                    firstCatalogName = filename;
                }
            }
            manifest = new JSONObject().put("timestamp", TIMESTAMP).put("data", entries)
                    .toString().getBytes(StandardCharsets.UTF_8);
            write("versions.json", manifest);
        }

        private void write(String name, byte[] content) throws IOException {
            File file = new File(resources, name);
            assertTrue("Fixture would overwrite an existing file", file.createNewFile());
            created.add(file);
            try (FileOutputStream stream = new FileOutputStream(file)) {
                stream.write(content);
            }
        }

        @Override
        public void close() {
            for (File file : created) {
                assertTrue("Could not remove synthetic fixture", file.delete());
            }
        }
    }

    private static void press(ActivityScenario<MainActivity> activity, int id) {
        activity.onActivity(view -> {
            Button button = view.findViewById(id);
            assertTrue(button.getText().toString(), button.isEnabled());
            assertTrue(button.performClick());
        });
    }

    private static PendingIntent notificationStopAction(Context app) {
        NotificationManager manager = app.getSystemService(NotificationManager.class);
        String stop = app.getString(R.string.stop_server);
        long deadline = SystemClock.elapsedRealtime() + 10_000;
        do {
            for (StatusBarNotification active : manager.getActiveNotifications()) {
                Notification.Action[] actions = active.getNotification().actions;
                if (actions == null) {
                    continue;
                }
                for (Notification.Action action : actions) {
                    if (stop.contentEquals(action.title)) {
                        return action.actionIntent;
                    }
                }
            }
            SystemClock.sleep(50);
        } while (SystemClock.elapsedRealtime() < deadline);
        throw new AssertionError("Foreground notification did not expose a stop action");
    }

    private static LocalServerService.State await(
            LocalServerService.Controls controls, Predicate<LocalServerService.State> condition) {
        long deadline = SystemClock.elapsedRealtime() + 30_000;
        LocalServerService.State state;
        do {
            state = controls.snapshot();
            assertFalse(state.error, state.phase == LocalServerService.Phase.ERROR);
            if (condition.test(state)) {
                return state;
            }
            SystemClock.sleep(50);
        } while (SystemClock.elapsedRealtime() < deadline);
        fail("Timed out while service was " + state.phase);
        return state;
    }

    private static boolean canConnect(int port) {
        try (Socket probe = new Socket()) {
            probe.connect(new InetSocketAddress("127.0.0.1", port), 1_000);
            return true;
        } catch (IOException stopped) {
            return false;
        }
    }

    private static final class ServerConnection implements ServiceConnection {
        final CountDownLatch connected = new CountDownLatch(1);
        LocalServerService.Controls controls;

        @Override
        public void onServiceConnected(ComponentName name, IBinder binder) {
            controls = (LocalServerService.Controls) binder;
            connected.countDown();
        }

        @Override
        public void onServiceDisconnected(ComponentName name) {
            controls = null;
        }
    }
}
