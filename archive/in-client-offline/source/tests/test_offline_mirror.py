import hashlib
import http.client
import json
import threading
from contextlib import contextmanager
from pathlib import Path
from types import SimpleNamespace

from tools.offline_mirror import build_offline_overlay, make_server, patch_data_catalog


ORIGINAL_BUNDLE = b"original-lualogic-bundle"
PATCHED_BUNDLE = b"patched-lualogic-bundle"
ORIGINAL_DATA = b"original-data-catalog"
PATCHED_DATA = b"patched-data-catalog"


def _md5(payload):
    return hashlib.md5(payload).hexdigest()


def _json_bytes(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def _tree_hashes(root):
    return {
        path.relative_to(root).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in root.rglob("*")
        if path.is_file()
    }


class FakeCatalog:
    def __init__(self):
        self.bundles = [
            SimpleNamespace(name="other.bundle", hash="unchanged", size=12),
            SimpleNamespace(
                name="assets_lualogic.bundle",
                hash="a3823a6ad7a5012068c80df2e86ebe11",
                size=7897630,
            ),
        ]
        self.assets = [SimpleNamespace(name="asset")]
        self.saved = False

    def save(self):
        self.saved = True


class FakeEnvironment:
    def __init__(self, catalog):
        self.objects = [
            SimpleNamespace(
                type=SimpleNamespace(name="MonoBehaviour"),
                read=lambda: SimpleNamespace(name="not-a-catalog"),
            ),
            SimpleNamespace(type=SimpleNamespace(name="MonoBehaviour"), read=lambda: catalog),
        ]

    def save(self, *, pack, out_path):
        assert pack == "lz4"
        output = Path(out_path)
        output.mkdir(parents=True, exist_ok=True)
        (output / "Data.json").write_bytes(b"UnityFSpacked")


def _mirror(tmp_path):
    root = tmp_path / "mirror"
    (root / "catalogs").mkdir(parents=True)
    (root / "bundles").mkdir()
    catalogs = {
        "Arts": b"arts-catalog",
        "Data": ORIGINAL_DATA,
        "Other": b"other-catalog",
        "Video": b"video-catalog",
    }
    for category, payload in catalogs.items():
        (root / "catalogs" / f"{category}.json").write_bytes(payload)
    original_hash = _md5(ORIGINAL_BUNDLE)
    other_hash = _md5(b"other-bundle")
    (root / "bundles" / f"{original_hash}.bundle").write_bytes(ORIGINAL_BUNDLE)
    (root / "bundles" / f"{other_hash}.bundle").write_bytes(b"other-bundle")
    version_data = {
        "timestamp": 12345,
        "data": [
            {
                "name": category,
                "hash": _md5(payload),
                "size": len(payload),
                "ver": version,
            }
            for (category, payload), version in zip(catalogs.items(), (1, 2, 3, 4))
        ],
    }
    version_file = "versions_test.json"
    original_versions = _json_bytes(version_data)
    snapshot = {
        "timestamp": 12345,
        "download_url": "https://example.test/Android/Bundles",
        "version_file": version_file,
        "update_info": {
            "timestamp": 12345,
            "file": version_file,
            "hash": _md5(original_versions),
            "size": len(original_versions),
            "downloadURL": "https://example.test/Android/Bundles",
            "latestVersion": "1.2",
        },
        "version_data": version_data,
        "catalog_remote_names": {
            category: f"{category.lower()}_{_md5(payload)}.json"
            for category, payload in catalogs.items()
        },
        "bundles": [
            {
                "category": "Data",
                "name": "assets_lualogic.bundle",
                "hash": original_hash,
                "size": len(ORIGINAL_BUNDLE),
                "deps": [],
            },
            {
                "category": "Arts",
                "name": "other.bundle",
                "hash": other_hash,
                "size": len(b"other-bundle"),
                "deps": [],
            },
        ],
    }
    (root / "snapshot.json").write_text(json.dumps(snapshot), encoding="utf-8")
    (root / "versions.json").write_bytes(original_versions)
    (root / "updateinfo.json").write_bytes(_json_bytes(snapshot["update_info"]))
    patched_bundle = tmp_path / "patched.bundle"
    patched_bundle.write_bytes(PATCHED_BUNDLE)
    return root, patched_bundle, snapshot


def _overlay(tmp_path, monkeypatch):
    root, patched_bundle, snapshot = _mirror(tmp_path)
    calls = []

    def patch(original, *, patched_bundle, work_dir):
        calls.append((original, patched_bundle, work_dir))
        return PATCHED_DATA

    monkeypatch.setattr("tools.offline_mirror.patch_data_catalog", patch)
    output = tmp_path / "overlay"
    before = _tree_hashes(root)
    manifest = build_offline_overlay(root, patched_bundle, output)
    assert calls == [(ORIGINAL_DATA, PATCHED_BUNDLE, calls[0][2])]
    assert _tree_hashes(root) == before
    return root, patched_bundle, output, snapshot, manifest


@contextmanager
def _running_server(root, overlay):
    server = make_server(root, overlay, port=0)
    thread = threading.Thread(target=server.serve_forever)
    thread.start()
    try:
        yield server
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


def _request(server, method, path, headers=None):
    connection = http.client.HTTPConnection(*server.server_address, timeout=5)
    try:
        connection.request(method, path, headers=headers or {})
        response = connection.getresponse()
        body = response.read()
        return response.status, {key.lower(): value for key, value in response.getheaders()}, body
    finally:
        connection.close()


def test_patch_data_catalog_saves_and_verifies_with_original_prefix(tmp_path, monkeypatch):
    original = b"encrypted-prefixUnityFSoriginal"
    catalog = FakeCatalog()
    environment = FakeEnvironment(catalog)
    loads = []
    monkeypatch.setattr(
        "tools.offline_mirror.load_environment",
        lambda raw: loads.append(raw) or environment,
    )

    patched = patch_data_catalog(
        original,
        patched_bundle=PATCHED_BUNDLE,
        work_dir=tmp_path / "work",
    )

    assert patched == b"encrypted-prefixUnityFSpacked"
    assert loads == [original, patched]
    assert catalog.saved is True
    assert catalog.bundles[1].hash == _md5(PATCHED_BUNDLE)
    assert catalog.bundles[1].size == len(PATCHED_BUNDLE)
    assert catalog.bundles[0].hash == "unchanged"
    assert catalog.bundles[0].size == 12


def test_build_offline_overlay_writes_only_overrides_and_preserves_mirror(tmp_path, monkeypatch):
    root, _patched_bundle, output, snapshot, manifest = _overlay(tmp_path, monkeypatch)
    before = _tree_hashes(root)
    data_hash = _md5(PATCHED_DATA)
    bundle_hash = _md5(PATCHED_BUNDLE)

    assert (output / "bundles" / f"{bundle_hash}.bundle").read_bytes() == PATCHED_BUNDLE
    assert (output / "catalogs" / f"data_{data_hash}.json").read_bytes() == PATCHED_DATA
    versions_path = output / "versions.json"
    versions_raw = versions_path.read_bytes()
    versions = json.loads(versions_raw)
    original_categories = {item["name"]: item for item in snapshot["version_data"]["data"]}
    for item in versions["data"]:
        if item["name"] == "Data":
            assert item == {**original_categories["Data"], "hash": data_hash, "size": len(PATCHED_DATA)}
        else:
            assert item == original_categories[item["name"]]
    assert versions["timestamp"] == snapshot["version_data"]["timestamp"]

    update_info = json.loads((output / "updateinfo.json").read_bytes())
    assert update_info["hash"] == _md5(versions_raw)
    assert update_info["size"] == len(versions_raw)
    assert update_info == {
        **snapshot["update_info"],
        "hash": _md5(versions_raw),
        "size": len(versions_raw),
    }
    assert manifest["routes"] == {
        "/Android/UpdateInfo/updateinfo.json": "updateinfo.json",
        f"/Android/Bundles/{snapshot['version_file']}": "versions.json",
        f"/Android/Bundles/data_{data_hash}.json": f"catalogs/data_{data_hash}.json",
        f"/Android/Bundles/{bundle_hash}.bundle": f"bundles/{bundle_hash}.bundle",
    }
    assert json.loads((output / "offline-manifest.json").read_bytes()) == manifest
    assert {path.relative_to(output).as_posix() for path in output.rglob("*") if path.is_file()} == {
        "offline-manifest.json",
        "updateinfo.json",
        "versions.json",
        f"catalogs/data_{data_hash}.json",
        f"bundles/{bundle_hash}.bundle",
    }
    assert _tree_hashes(root) == before


def test_server_serves_override_routes_with_mime_and_head(tmp_path, monkeypatch):
    root, _patched_bundle, output, snapshot, _manifest = _overlay(tmp_path, monkeypatch)
    data_name = f"data_{_md5(PATCHED_DATA)}.json"
    bundle_name = f"{_md5(PATCHED_BUNDLE)}.bundle"

    with _running_server(root, output) as server:
        status, headers, body = _request(server, "GET", "/Android/UpdateInfo/updateinfo.json")
        assert status == 200
        assert headers["content-type"] == "application/json"
        assert body == (output / "updateinfo.json").read_bytes()

        status, headers, body = _request(server, "GET", f"/Android/Bundles/{snapshot['version_file']}")
        assert status == 200
        assert headers["content-type"] == "application/json"
        assert body == (output / "versions.json").read_bytes()

        status, headers, body = _request(server, "GET", f"/Android/Bundles/{data_name}")
        assert status == 200
        assert headers["content-type"] == "application/json"
        assert headers["content-length"] == str(len(PATCHED_DATA))
        assert body == PATCHED_DATA

        status, headers, body = _request(server, "HEAD", f"/Android/Bundles/{bundle_name}")
        assert status == 200
        assert headers["content-type"] == "application/octet-stream"
        assert headers["content-length"] == str(len(PATCHED_BUNDLE))
        assert body == b""


def test_server_supports_single_byte_ranges_for_get_and_head(tmp_path, monkeypatch):
    root, _patched_bundle, output, _snapshot, _manifest = _overlay(tmp_path, monkeypatch)
    path = f"/Android/Bundles/{_md5(PATCHED_BUNDLE)}.bundle"

    with _running_server(root, output) as server:
        status, headers, body = _request(server, "GET", path, {"Range": "bytes=2-6"})
        assert status == 206
        assert headers["content-range"] == f"bytes 2-6/{len(PATCHED_BUNDLE)}"
        assert headers["content-length"] == "5"
        assert body == PATCHED_BUNDLE[2:7]

        status, headers, body = _request(server, "HEAD", path, {"Range": "bytes=-4"})
        assert status == 206
        assert headers["content-range"] == f"bytes {len(PATCHED_BUNDLE) - 4}-{len(PATCHED_BUNDLE) - 1}/{len(PATCHED_BUNDLE)}"
        assert headers["content-length"] == "4"
        assert body == b""

        status, headers, _body = _request(server, "GET", path, {"Range": "bytes=0-1,3-4"})
        assert status == 416
        assert headers["content-range"] == f"bytes */{len(PATCHED_BUNDLE)}"

        status, headers, _body = _request(
            server, "GET", path, {"Range": f"bytes={len(PATCHED_BUNDLE)}-"}
        )
        assert status == 416
        assert headers["content-range"] == f"bytes */{len(PATCHED_BUNDLE)}"


def test_server_falls_back_to_mirror_and_rejects_unknown_paths(tmp_path, monkeypatch):
    root, _patched_bundle, output, snapshot, _manifest = _overlay(tmp_path, monkeypatch)

    with _running_server(root, output) as server:
        arts_name = snapshot["catalog_remote_names"]["Arts"]
        status, headers, body = _request(server, "GET", f"/Android/Bundles/{arts_name}")
        assert status == 200
        assert headers["content-type"] == "application/json"
        assert body == (root / "catalogs" / "Arts.json").read_bytes()

        data_name = snapshot["catalog_remote_names"]["Data"]
        status, _headers, body = _request(server, "GET", f"/Android/Bundles/{data_name}")
        assert status == 200
        assert body == ORIGINAL_DATA

        other = snapshot["bundles"][1]
        status, headers, body = _request(server, "GET", f"/Android/Bundles/{other['hash']}.bundle")
        assert status == 200
        assert headers["content-type"] == "application/octet-stream"
        assert body == b"other-bundle"

        for path in (
            "/Android/Bundles/../snapshot.json",
            "/Android/Bundles/%2e%2e%2fsnapshot.json",
            "/Android/Bundles/unknown.json",
            "/snapshot.json",
        ):
            status, _headers, _body = _request(server, "GET", path)
            assert status == 404


def test_server_logs_paths_status_and_range_without_headers(tmp_path, monkeypatch):
    root, _patched_bundle, output, _snapshot, _manifest = _overlay(tmp_path, monkeypatch)
    log = tmp_path / "requests.jsonl"
    server = make_server(root, output, port=0, request_log=log)
    thread = threading.Thread(target=server.serve_forever)
    thread.start()
    try:
        assert _request(server, "GET", "/Android/UpdateInfo/updateinfo.json")[0] == 200
        path = f"/Android/Bundles/{_md5(PATCHED_BUNDLE)}.bundle"
        assert _request(server, "HEAD", path, {"Range": "bytes=2-6"})[0] == 206
        assert _request(server, "GET", "/snapshot.json", {"Authorization": "do-not-log"})[0] == 404
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)

    records = [json.loads(line) for line in log.read_text(encoding="utf-8").splitlines()]
    assert [(record["method"], record["path"], record["status"]) for record in records] == [
        ("GET", "/Android/UpdateInfo/updateinfo.json", 200),
        ("HEAD", path, 206),
        ("GET", "/snapshot.json", 404),
    ]
    assert records[1]["range"] == "bytes=2-6"
    assert all("authorization" not in line.lower() and "do-not-log" not in line for line in log.read_text().splitlines())
