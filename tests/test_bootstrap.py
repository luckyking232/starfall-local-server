import hashlib
import http.client
import importlib.util
import json
import socket
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest.mock import patch


HOST = "127.0.0.1"
UPDATE_HOST = "elpis.17995cdn.com"
INFO_PATH = "/Android/UpdateInfo/updateinfo.json"
BUNDLES_PATH = "/Android/Bundles"
TIMESTAMP = 9007199254740997
VERSION_FILE = f"versions_vA1.D2.O3.V4_{TIMESTAMP}.json"


def install_snapshot(resources, timestamp=TIMESTAMP):
    resources.mkdir(exist_ok=True)
    catalogs = {}
    entries = []
    for number, name in enumerate(("Arts", "Data", "Other", "Video"), start=1):
        # A catalog filename ends in .json, but its contents are opaque bytes.
        data = f"synthetic {name}\n".encode() + b"\x00\xfe\xff"
        digest = hashlib.md5(data, usedforsecurity=False).hexdigest()
        filename = f"{name.lower()}_{digest}.json"
        catalogs[filename] = data
        (resources / filename).write_bytes(data)
        entries.append(dict(name=name, hash=digest, size=len(data), ver=number))
    manifest = json.dumps(dict(timestamp=timestamp, data=entries), separators=(",", ":")).encode()
    (resources / "versions.json").write_bytes(manifest)
    return manifest, catalogs


def request(port, target=INFO_PATH, method="GET", headers=None):
    connection = http.client.HTTPConnection(HOST, port, timeout=4)
    try:
        connection.request(method, target, headers=headers or {})
        response = connection.getresponse()
        return response.status, dict(response.getheaders()), response.read()
    finally:
        connection.close()


def await_requests(server, total):
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline:
        status = server.status()
        if status["counts"]["requests"] == total:
            return status
        time.sleep(0.01)
    raise AssertionError(f"Expected {total} completed HTTP request events, got {status!r}")


class UpdateServerTests(unittest.TestCase):
    def setUp(self):
        self.assertIsNotNone(importlib.util.find_spec("starfall_server.bootstrap"),
                             "missing loopback update server")
        from starfall_server.bootstrap import UpdateServer
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.resources = Path(temporary.name) / "resources"
        self.status_path = Path(temporary.name) / "bootstrap-status.json"
        self.server = UpdateServer(self.resources, status_path=self.status_path)
        self.addCleanup(self.server.stop)

    def test_update_info_binds_filename_size_and_hash_to_raw_manifest(self):
        manifest, _ = install_snapshot(self.resources)
        self.server.start()
        status = self.server.status()
        self.assertTrue(status["running"])
        self.assertTrue(status["ready"])
        self.assertEqual(status["host"], HOST)
        self.assertEqual(status["version"], "A1.D2.O3.V4")
        self.assertEqual(status["timestamp"], TIMESTAMP)
        code, headers, content = request(self.server.port)
        self.assertEqual(code, 200)
        self.assertEqual(int(headers["Content-Length"]), len(content))
        expected = {
            "timestamp": TIMESTAMP,
            "file": VERSION_FILE,
            "size": len(manifest),
            "hash": hashlib.md5(manifest, usedforsecurity=False).hexdigest(),
            "downloadURL": f"http://{HOST}:{self.server.port}{BUNDLES_PATH}",
            "playerURL": "",
            "latestVersion": "2.0.0", "latestVersion_HP": "2.0.0", "latestVersion_BL": "2.0.0",
            "minVersion": "2.0.0", "minVersion_HP": "2.0.0", "minVersion_BL": "2.0.0",
            "iosReviewFile": "", "iosReviewFileHash": "", "iosReviewVersion": "",
        }
        self.assertEqual(json.loads(content), expected)
        status = await_requests(self.server, 1)
        self.assertEqual(status["counts"]["update_info"], 1)
        self.assertEqual(status["last_event"], {"kind": "update_info", "status": 200,
                                                "response_complete": True, "body_sent": True})

    def test_get_and_head_serve_manifest_and_opaque_catalogs(self):
        manifest, catalogs = install_snapshot(self.resources)
        self.server.start()
        for filename, original in {VERSION_FILE: manifest, **catalogs}.items():
            with self.subTest(filename=filename):
                path = f"{BUNDLES_PATH}/{filename}"
                code, headers, content = request(self.server.port, path)
                self.assertEqual((code, content), (200, original))
                self.assertEqual(int(headers["Content-Length"]), len(original))
                method_code, method_headers, method_body = request(self.server.port, path, "HEAD")
                self.assertEqual((method_code, method_body), (200, b""))
                self.assertEqual(method_headers["Content-Length"], headers["Content-Length"])
        counts = await_requests(self.server, 2 * (len(catalogs) + 1))["counts"]
        self.assertEqual(counts["manifest"], 1)
        self.assertEqual(counts["catalog"], len(catalogs))

    def test_head_reports_headers_sent_without_counting_a_resource_body(self):
        _, catalogs = install_snapshot(self.resources)
        self.server.start()
        port = self.server.port
        routes = (INFO_PATH, f"{BUNDLES_PATH}/{VERSION_FILE}",
                  f"{BUNDLES_PATH}/{next(iter(catalogs))}")
        for index, (route, kind) in enumerate(zip(routes, ("update_info", "manifest", "catalog")), 1):
            with self.subTest(route=route):
                code, headers, body = request(port, route, "HEAD")
                self.assertEqual((code, body), (200, b""))
                self.assertGreater(int(headers["Content-Length"]), 0)
                status = await_requests(self.server, index)
                self.assertEqual(status["counts"][kind], 0)
                self.assertEqual(status["last_event"], {"kind": kind, "status": 200,
                                                        "response_complete": True, "body_sent": False})
        self.assertEqual(json.loads(self.status_path.read_text()), status)

    def test_first_byte_write_failure_records_the_decision_without_counting_a_body(self):
        from starfall_server.bootstrap import _UpdateHandler

        install_snapshot(self.resources)
        self.server.start()
        port = self.server.port
        cases = (("GET", INFO_PATH, "update_info", 200, {}),
                 ("CONNECT", f"{UPDATE_HOST}:443", "tls_required", 403, {"target": "update_host"}))
        with patch.object(_UpdateHandler, "send_response", side_effect=BrokenPipeError):
            for index, (method, route, kind, code, fields) in enumerate(cases, 1):
                with self.subTest(method=method):
                    with self.assertRaises(http.client.RemoteDisconnected):
                        request(port, route, method)
                    status = await_requests(self.server, index)
                    self.assertEqual(status["counts"]["update_info"], 0)
                    self.assertEqual(status["counts"]["tls_required"], index - 1)
                    self.assertEqual(status["last_event"], {"kind": kind, "status": code,
                                                            "response_complete": False,
                                                            "body_sent": False, **fields})
                    self.assertEqual(json.loads(self.status_path.read_text()), status)

    def test_snapshot_filenames_require_exact_case(self):
        _, catalogs = install_snapshot(self.resources)
        for filename, problem in (("versions.json", "missing_manifest"),
                                  (next(iter(catalogs)), "missing_catalog")):
            with self.subTest(filename=filename):
                lower = self.resources / filename
                upper = self.resources / filename.upper()
                staging = self.resources / "synthetic-rename"
                lower.rename(staging)
                staging.rename(upper)
                self.assertNotIn(filename, {entry.name for entry in self.resources.iterdir()})
                try:
                    self.server.start()
                    status = self.server.status()
                    self.assertFalse(status["ready"])
                    self.assertEqual(status["problem"], problem)
                    self.assertEqual(request(self.server.port)[0], 503)
                finally:
                    self.server.stop()
                    upper.rename(staging)
                    staging.rename(lower)

    def test_missing_or_mismatched_catalogs_do_not_serve_a_partial_snapshot(self):
        self.server.start()
        self.assertFalse(self.server.status()["ready"])
        self.assertEqual(self.server.status()["problem"], "missing_manifest")
        self.assertEqual(request(self.server.port)[0], 503)
        self.server.stop()
        _, catalogs = install_snapshot(self.resources)
        filename, content = next(iter(catalogs.items()))
        catalog_path = self.resources / filename
        for bad_catalog in (None, b"short", b"x" * len(content)):
            with self.subTest(bad_catalog=bad_catalog):
                if bad_catalog is None:
                    catalog_path.unlink()
                else:
                    catalog_path.write_bytes(bad_catalog)
                self.server.start()
                self.assertFalse(self.server.status()["ready"])
                self.assertEqual(self.server.status()["problem"],
                                 "missing_catalog" if bad_catalog is None else "invalid_catalog")
                for path in (INFO_PATH, f"{BUNDLES_PATH}/{VERSION_FILE}",
                             f"{BUNDLES_PATH}/{filename}"):
                    self.assertEqual(request(self.server.port, path)[0], 503)
                self.server.stop()

    def test_manifest_rejects_duplicate_unknown_and_out_of_range_metadata(self):
        original, _ = install_snapshot(self.resources)
        for case in ("category", "duplicate category", "version bool", "version overflow",
                     "invalid hash", "negative size", "oversized catalog", "timestamp overflow",
                     "duplicate key", "malformed JSON", "oversized manifest"):
            with self.subTest(case=case):
                manifest = json.loads(original)
                entry = manifest["data"][0]
                if case == "category":
                    entry["name"] = "../Arts"
                elif case == "duplicate category":
                    entry["name"] = "Data"
                elif case == "version bool":
                    entry["ver"] = True
                elif case == "version overflow":
                    entry["ver"] = 2**63
                elif case == "invalid hash":
                    entry["hash"] = "/" * 32
                elif case == "negative size":
                    entry["size"] = -1
                elif case == "oversized catalog":
                    entry["size"] = 2**40
                elif case == "timestamp overflow":
                    manifest["timestamp"] = 2**63
                content = {
                    "duplicate key": b'{"timestamp":1,' + original[1:],
                    "malformed JSON": b"{}\xfe",
                    "oversized manifest": original + b" " * (1024 * 1024),
                }.get(case, json.dumps(manifest).encode())
                (self.resources / "versions.json").write_bytes(content)
                self.server.start()
                self.assertFalse(self.server.status()["ready"])
                self.assertEqual(request(self.server.port)[0], 503)
                self.server.stop()

    def test_rejects_unsupported_proxy_and_http_requests_without_upstream_dial(self):
        install_snapshot(self.resources)
        self.server.start()
        port = self.server.port
        connect = socket.socket.connect

        def loopback_only(client, address):
            self.assertEqual(address, (HOST, port))
            return connect(client, address)

        secrets = {"Authorization": "private-test-token", "Cookie": "private-test-cookie"}
        with patch.object(socket.socket, "connect", loopback_only):
            self.assertEqual(request(port, f"http://{UPDATE_HOST}{INFO_PATH}")[0], 200)
            wrong_targets = (
                f"http://private-test-name.invalid{INFO_PATH}",
                f"http://{UPDATE_HOST}:8099{INFO_PATH}",
                f"https://{UPDATE_HOST}{INFO_PATH}",
                f"http://private-test-user@{UPDATE_HOST}{INFO_PATH}",
                f"{INFO_PATH}?private-test-query",
                f"/{INFO_PATH}",
                "/Android/Bundles/../versions.json",
            )
            for target in wrong_targets:
                with self.subTest(target=target):
                    self.assertIn(request(port, target, headers=secrets)[0], (400, 403, 404))
            self.assertEqual(request(port, "/no-such-path")[0], 404)
            self.assertIn(request(port, headers={"Host": "private-test-header.invalid"})[0],
                          (400, 403, 404))
            self.assertEqual(request(port, method="POST")[0], 405)
            self.assertEqual(request(port, method="PATCH")[0], 405)
            self.assertEqual(request(port, f"{UPDATE_HOST}:443", "CONNECT")[0], 403)
        status = await_requests(self.server, 13)
        self.assertEqual(status["counts"]["update_info"], 1)
        self.assertEqual(status["counts"]["rejected"], 12)
        self.assertEqual(status["counts"]["tls_required"], 1)
        self.assertEqual(status["last_event"], {"kind": "tls_required", "status": 403,
                                                "target": "update_host",
                                                "response_complete": True, "body_sent": True})
        self.assertEqual(json.loads(self.status_path.read_text()), status)
        self.assertNotIn("private-test-", self.status_path.read_text())
        self.server.stop()
        stopped = json.loads(self.status_path.read_text())
        self.assertFalse(stopped["running"])
        self.assertEqual(stopped["counts"], status["counts"])
        self.assertEqual(stopped["last_event"], status["last_event"])

    def test_connect_targets_normalize_and_keep_earlier_destinations(self):
        self.assertEqual(self.server.status()["connect_targets"], {})
        install_snapshot(self.resources)
        self.server.start()
        port = self.server.port
        cases = ((f"{UPDATE_HOST.upper()}.:00443", "update_host"),
                 (f"{UPDATE_HOST}:443", "update_host"),
                 (f"{UPDATE_HOST}:80", "other"),
                 ("Later.Example.:8443", "other"), ("later.example:8443", "other"),
                 ("192.0.2.42:1", "other"), ("[2001:0DB8:0:0::42]:65535", "other"))
        for index, (authority, category) in enumerate(cases, 1):
            with self.subTest(authority=authority):
                code, _, body = request(port, authority, "CONNECT")
                self.assertEqual((code, json.loads(body)), (403, {"error": "tls_required"}))
                self.assertEqual(await_requests(self.server, index)["last_event"]["target"], category)

        self.assertEqual(request(port, method="HEAD")[::2], (200, b""))
        code, _, body = request(port)
        self.assertEqual((code, json.loads(body)["file"]), (200, VERSION_FILE))
        status = await_requests(self.server, len(cases) + 2)
        expected = {f"{UPDATE_HOST}:443": 2, f"{UPDATE_HOST}:80": 1, "later.example:8443": 2,
                    "192.0.2.42:1": 1, "[2001:db8::42]:65535": 1}
        self.assertEqual(status["connect_targets"], expected)
        self.assertEqual(status["counts"]["tls_required"], len(cases))
        self.assertEqual(status["counts"]["update_info"], 1)
        self.assertEqual(json.loads(self.status_path.read_text()), status)
        status["connect_targets"].clear()
        self.assertEqual(self.server.status()["connect_targets"], expected)

        self.server.stop()
        stopped = self.server.status()
        self.assertFalse(stopped["running"])
        self.assertEqual(stopped["connect_targets"], expected)
        self.assertEqual(json.loads(self.status_path.read_text()), stopped)
        stopped["connect_targets"].clear()
        self.assertEqual(self.server.status()["connect_targets"], expected)
        self.server.start()
        restarted = self.server.status()
        self.assertEqual(restarted["connect_targets"], {})
        self.assertEqual(restarted["counts"]["tls_required"], 0)
        self.assertEqual(json.loads(self.status_path.read_text()), restarted)

    def test_connect_targets_redact_invalid_authorities(self):
        self.server.start()
        port = self.server.port
        authorities = (
            "private-test-user:private-test-password@host.example:443",
            "host.example:443?private-test-query", "host.example:443#private-test-fragment",
            "host.example:443/private-test-path", "https://host.example:443",
            "host.example:443\\private-test-path", "private-test%40host.example:443",
            "host.example", "host.example:", ":443", "host.example:0", "host.example:65536",
            "host.example:+443", "host.example:443a", "host.example:0000443",
            "private_test.example:443", "host..example:443", "-host.example:443",
            "host-.example:443", "192.0.2.300:443", "2001:db8::42:443",
            "[192.0.2.42]:443", "[2001:db8::42%private-test-zone]:443", "[2001:db8:::42]:443",
            f"{'a' * 64}.example:443", f"{'.'.join(['a' * 63] * 4)}:443",
        )
        for authority in authorities:
            with self.subTest(authority=authority):
                self.assertEqual(request(port, authority, "CONNECT")[0], 403)
        with socket.create_connection((HOST, port), timeout=4) as client:
            client.sendall(b"CONNECT priv\xe9.example:443 HTTP/1.1\r\nHost: localhost\r\n\r\n")
            with http.client.HTTPResponse(client) as response:
                response.begin()
                self.assertEqual(response.status, 403)
                response.read()

        total = len(authorities) + 1
        status = await_requests(self.server, total)
        self.assertEqual(status["connect_targets"], {"redacted": total})
        self.assertEqual(status["counts"]["tls_required"], total)
        self.assertEqual(status["last_event"]["target"], "other")
        persisted = self.status_path.read_text()
        self.assertEqual(json.loads(persisted), status)
        self.assertNotIn("private-test-", persisted)

    def test_connect_targets_bound_distinct_authorities_and_count_overflow(self):
        self.server.start()
        port = self.server.port
        authorities = [f"host{index}.example:443" for index in range(24)]
        for authority in [*authorities, authorities[0], authorities[-1], "bad.example:0"]:
            self.assertEqual(request(port, authority, "CONNECT")[0], 403)
        status = await_requests(self.server, 27)
        expected = dict.fromkeys(authorities[:16], 1)
        expected.update({authorities[0]: 2, "overflow": 9, "redacted": 1})
        self.assertEqual(status["connect_targets"], expected)
        self.assertLessEqual(len(status["connect_targets"]), 18)
        self.assertEqual(sum(status["connect_targets"].values()), status["counts"]["tls_required"])
        self.assertEqual(json.loads(self.status_path.read_text()), status)

    def test_restart_releases_old_socket_and_reloads_snapshot(self):
        original, _ = install_snapshot(self.resources)
        self.server.start()
        old_port = self.server.port
        updated, _ = install_snapshot(self.resources, TIMESTAMP + 1)
        self.server.start()
        self.assertEqual(self.server.port, old_port)
        self.assertEqual(request(old_port, f"{BUNDLES_PATH}/{VERSION_FILE}")[2], original)
        self.server.stop()
        self.server.stop()
        self.assertFalse(self.server.running)
        self.assertEqual(self.server.port, 0)
        with self.assertRaises(ConnectionRefusedError):
            with socket.create_connection((HOST, old_port), timeout=4):
                pass
        self.server.start()
        metadata = json.loads(request(self.server.port)[2])
        self.assertEqual(metadata["timestamp"], TIMESTAMP + 1)
        self.assertEqual(request(self.server.port, f"{BUNDLES_PATH}/{metadata['file']}")[2], updated)

    def test_incomplete_http_request_times_out(self):
        install_snapshot(self.resources)
        self.server.start()
        with socket.create_connection((HOST, self.server.port), timeout=4) as client:
            client.sendall(b"GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n")
            self.assertEqual(client.recv(1), b"")
        self.assertEqual(request(self.server.port)[0], 200)

    def test_request_deadline_includes_synchronous_connection_status_io(self):
        from starfall_server import bootstrap

        real_write = bootstrap._write_status
        writing = threading.Event()
        release = threading.Event()

        def delay_first_connection_status(path, status):
            if status["counts"]["connections"] == 1 and not writing.is_set():
                writing.set()
                release.wait(6)
            real_write(path, status)

        self.server.start()
        port = self.server.port
        with patch.object(bootstrap, "_write_status", delay_first_connection_status):
            try:
                with socket.create_connection((HOST, port), timeout=4) as client:
                    client.sendall(b"GET /Android/UpdateInfo/updateinfo.json HTTP/1.1\r\n")
                    self.assertTrue(writing.wait(4))
                    client.settimeout(3)
                    try:
                        received = client.recv(1)
                    except ConnectionResetError:
                        # Windows can reset a connection with unread request bytes on shutdown.
                        pass
                    else:
                        self.assertEqual(received, b"")
            finally:
                release.set()

    def test_unexpected_loop_exit_persists_stopped_status_and_releases_socket(self):
        from starfall_server.bootstrap import _UpdateHTTP

        install_snapshot(self.resources)
        self.server.start()
        port = self.server.port
        self.assertEqual(request(port)[0], 200)
        await_requests(self.server, 1)
        with patch.object(_UpdateHTTP, "get_request", side_effect=RuntimeError("synthetic loop failure")):
            with patch.object(threading, "excepthook"):
                with socket.create_connection((HOST, port), timeout=4):
                    deadline = time.monotonic() + 4
                    while self.server.running and time.monotonic() < deadline:
                        time.sleep(0.01)
                    self.assertFalse(self.server.running)
        status = self.server.status()
        self.assertEqual(json.loads(self.status_path.read_text()), status)
        self.assertEqual(status["problem"], "listener_failed")
        self.assertEqual(status["counts"]["update_info"], 1)
        with self.assertRaises(ConnectionRefusedError):
            with socket.create_connection((HOST, port), timeout=4):
                pass
        self.server.start()
        self.assertEqual(request(self.server.port)[0], 200)

    def test_counts_connection_closed_without_an_http_request(self):
        self.server.start()
        with socket.create_connection((HOST, self.server.port), timeout=4) as client:
            client.shutdown(socket.SHUT_WR)
            self.assertEqual(client.recv(1), b"")
        status = self.server.status()
        self.assertEqual(status["counts"].get("connections"), 1)
        self.assertEqual(status["counts"]["requests"], 0)
        self.assertEqual(status["counts"]["tls_required"], 0)
        self.assertIsNone(status["last_event"])
        self.assertEqual(json.loads(self.status_path.read_text()), status)


if __name__ == "__main__":
    unittest.main()
