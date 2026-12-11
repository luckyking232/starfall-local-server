import json
import socket
import sqlite3
import tempfile
import threading
import unittest
from pathlib import Path
from unittest.mock import patch

from test_bootstrap import BUNDLES_PATH, HOST, VERSION_FILE, install_snapshot, request


class AndroidBridgeTests(unittest.TestCase):
    def setUp(self):
        path = Path(__file__).resolve().parents[1] / "core/starfall_server/android_bridge.py"
        self.assertTrue(path.is_file(), "embedded core JSON bridge has not been implemented")
        from starfall_server import android_bridge
        self.bridge = android_bridge
        self.bridge.stop()
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.addCleanup(self.bridge.stop)

    def test_actual_loopback_demo_survives_stop_and_restart(self):
        started = json.loads(self.bridge.start(self.temporary.name))
        self.assertTrue(started["running"])
        self.assertEqual(started["client_access"], "not_verified")
        self.assertIn("update", started, "the bridge must start the HTTP update listener")
        update = started["update"]
        self.assertTrue(update["running"])
        self.assertFalse(update["ready"])
        self.assertEqual(request(update["port"])[0], 503)
        demo = json.loads(self.bridge.run_demo())
        self.assertTrue(demo["ok"], demo)
        self.assertNotEqual(demo["before"], demo["after"])
        self.assertEqual(demo["details"]["notifications"], [101302])
        stopped = json.loads(self.bridge.stop())
        self.assertFalse(stopped["running"])
        self.assertFalse(stopped["update"]["running"])
        self.assertEqual(stopped["update"]["last_event"]["status"], 503)
        for port in (started["port"], update["port"]):
            with self.assertRaises(ConnectionRefusedError):
                with socket.create_connection((HOST, port), timeout=4):
                    pass
        manifest, _ = install_snapshot(Path(self.temporary.name) / "resources")
        restarted = json.loads(self.bridge.start(self.temporary.name))
        self.assertTrue(restarted["update"]["ready"])
        port = restarted["update"]["port"]
        self.assertEqual(request(port)[0], 200)
        self.assertEqual(request(port, f"{BUNDLES_PATH}/{VERSION_FILE}")[2], manifest)
        next_demo = json.loads(self.bridge.run_demo())
        self.assertEqual(demo["after"], next_demo["before"])
        self.bridge.stop()
        self.assertEqual((Path(self.temporary.name) / "resources/versions.json").read_bytes(),
                         manifest)

    def test_start_is_idempotent_and_does_not_silently_switch_data_directory(self):
        first = json.loads(self.bridge.start(self.temporary.name))
        self.assertEqual(first, json.loads(self.bridge.start(self.temporary.name)))
        with tempfile.TemporaryDirectory() as other:
            denied = json.loads(self.bridge.start(other))
            self.assertIn("error", denied)
            self.assertTrue(json.loads(self.bridge.status())["running"])

    def test_rolls_back_real_tcp_listener_when_update_socket_cannot_start(self):
        opened = []
        start_tcp = self.bridge.LocalServer.start

        def capture_tcp(server):
            start_tcp(server)
            opened.append(server.port)

        def fail_http(*args, **kwargs):
            raise OSError("synthetic HTTP bind failure")

        with patch.object(self.bridge.LocalServer, "start", capture_tcp):
            with patch.object(self.bridge, "UpdateServer", fail_http, create=True):
                failed = json.loads(self.bridge.start(self.temporary.name))
        self.assertEqual(len(opened), 1)
        self.assertFalse(failed["running"], "TCP listener was left running")
        self.assertIn("error", failed)
        with self.assertRaises(ConnectionRefusedError):
            with socket.create_connection((HOST, opened[0]), timeout=4):
                pass
        self.assertTrue(json.loads(self.bridge.start(self.temporary.name))["running"])

    def test_tcp_thread_create_or_start_failure_releases_listener_and_database(self):
        from starfall_server import gateway

        real_application = gateway.Application
        real_listen = socket.socket.listen
        real_thread = threading.Thread
        real_start = threading.Thread.start

        for stage in ("create", "start"):
            with self.subTest(stage=stage):
                ports = []
                applications = []
                message = f"synthetic TCP thread {stage} failure"

                def open_application(data_dir):
                    application = real_application(data_dir)
                    applications.append(application)
                    return application

                def capture_port(listener, *args):
                    real_listen(listener, *args)
                    ports.append(listener.getsockname()[1])

                def create_thread(*args, **kwargs):
                    if stage == "create" and kwargs.get("name") == "starfall-listener":
                        raise RuntimeError(message)
                    return real_thread(*args, **kwargs)

                def start_thread(thread):
                    if stage == "start" and thread.name == "starfall-listener":
                        raise RuntimeError(message)
                    real_start(thread)

                with (patch.object(gateway, "Application", open_application),
                      patch.object(socket.socket, "listen", capture_port),
                      patch.object(real_thread, "start", start_thread),
                      patch.object(threading, "Thread", create_thread)):
                    failure = json.loads(self.bridge.start(self.temporary.name))
                self.assertEqual(failure["error"], message)
                self.assertFalse(failure["running"])
                self.assertFalse(failure["update"]["running"])
                self.assertEqual(len(ports), 1)
                with self.assertRaises(ConnectionRefusedError):
                    with socket.create_connection((HOST, ports[0]), timeout=4):
                        pass
                self.assertEqual(len(applications), 1)
                with self.assertRaisesRegex(sqlite3.ProgrammingError, "closed database"):
                    applications[0]._store._connection.execute("SELECT 1")
                self.assertTrue(json.loads(self.bridge.start(self.temporary.name))["running"])
                self.assertTrue(json.loads(self.bridge.run_demo())["ok"])
                self.bridge.stop()


if __name__ == "__main__":
    unittest.main()
