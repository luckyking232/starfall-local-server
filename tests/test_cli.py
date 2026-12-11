import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

from test_bootstrap import install_snapshot, request


CORE = Path(__file__).resolve().parents[1] / "core"


def wait_for_json(path, predicate):
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        try:
            status = json.loads(path.read_text(encoding="utf-8"))
        except (FileNotFoundError, json.JSONDecodeError):
            pass
        else:
            if predicate(status):
                return status
        time.sleep(0.02)
    raise AssertionError(f"No matching JSON appeared in {path.name}")


def terminate(process):
    if process.poll() is None:
        process.terminate()
    process.wait(timeout=10)


class CliTests(unittest.TestCase):
    def start_cli(self, command, output_path):
        with output_path.open("wb") as output:
            process = subprocess.Popen(
                [*command, "--port", "0", "--slot", "review"], cwd=CORE,
                stdout=output, stderr=subprocess.STDOUT,
            )
        self.addCleanup(terminate, process)
        return wait_for_json(output_path, lambda status: status["update"]["ready"])

    def test_same_directory_demo_and_second_listener_do_not_overwrite_diagnostics(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        data = Path(temporary.name)
        install_snapshot(data / "resources")
        command = [sys.executable, "-W", "error", "-m", "starfall_server.cli", "--data-dir", str(data)]
        first = self.start_cli(command, data / "first.out")
        first_port = first["update"]["port"]
        # The fallback lets the regression exercise the original shared filename before it fails.
        first_path = Path(first.get("update_status_path", data / "bootstrap-status.json"))
        self.assertEqual(request(first_port)[0], 200)
        first_saved = wait_for_json(first_path, lambda s: s["counts"]["update_info"] == 1)
        diagnostics = set(data.glob("bootstrap-status*.json"))
        demo = subprocess.run([*command, "--demo"], cwd=CORE, capture_output=True, text=True,
                              encoding="utf-8", timeout=10)
        self.assertEqual(demo.returncode, 0, demo.stderr)
        self.assertTrue(json.loads(demo.stdout)["ok"])
        self.assertEqual(json.loads(first_path.read_text()), first_saved)
        self.assertEqual(set(data.glob("bootstrap-status*.json")), diagnostics)

        second = self.start_cli(command, data / "second.out")
        second_port = second["update"]["port"]
        second_path = Path(second["update_status_path"])
        self.assertEqual(first_path, Path(first["update_status_path"]))
        self.assertEqual(first_path.parent, data)
        self.assertEqual(second_path.parent, data)
        self.assertNotEqual(first_path, second_path)
        self.assertNotEqual(first_port, second_port)
        self.assertEqual(request(second_port)[0], 200)
        second_saved = wait_for_json(second_path, lambda s: s["counts"]["update_info"] == 1)
        self.assertEqual(second_saved["port"], second_port)
        self.assertEqual(json.loads(first_path.read_text()), first_saved)
        self.assertEqual(request(first_port)[0], 200)


if __name__ == "__main__":
    unittest.main()
