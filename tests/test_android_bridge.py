import json
import tempfile
import unittest
from pathlib import Path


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
        demo = json.loads(self.bridge.run_demo())
        self.assertTrue(demo["ok"], demo)
        self.assertNotEqual(demo["before"], demo["after"])
        self.assertEqual(demo["details"]["notifications"], [101302])
        self.assertFalse(json.loads(self.bridge.stop())["running"])
        self.bridge.start(self.temporary.name)
        next_demo = json.loads(self.bridge.run_demo())
        self.assertEqual(demo["after"], next_demo["before"])

    def test_start_is_idempotent_and_does_not_silently_switch_data_directory(self):
        first = json.loads(self.bridge.start(self.temporary.name))
        self.assertEqual(first, json.loads(self.bridge.start(self.temporary.name)))
        with tempfile.TemporaryDirectory() as other:
            denied = json.loads(self.bridge.start(other))
            self.assertIn("error", denied)
            self.assertTrue(json.loads(self.bridge.status())["running"])


if __name__ == "__main__":
    unittest.main()
