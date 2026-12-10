package dev.starfall.localserver;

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

import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.function.Predicate;

@RunWith(AndroidJUnit4.class)
public final class EmbeddedServerTest {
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
            try {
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

                press(activity, R.id.start_server);
                await(server, state -> state.phase == LocalServerService.Phase.RUNNING
                        && state.running());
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
            } finally {
                app.stopService(serviceIntent);
                app.unbindService(connection);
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
