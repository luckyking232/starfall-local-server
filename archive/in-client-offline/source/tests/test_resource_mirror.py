import hashlib
import json
from types import SimpleNamespace
from zipfile import ZipFile

import pytest

from tools.resource_mirror import (
    BundleInfo,
    MirrorVerificationError,
    Snapshot,
    fetch_snapshot,
    read_catalog_bytes,
    sync_snapshot,
    verify_snapshot,
)


def _bundle(category="Data", name="data_test.bundle", payload=b"payload", deps=()):
    return BundleInfo(
        category=category,
        name=name,
        hash=hashlib.md5(payload).hexdigest(),
        size=len(payload),
        deps=tuple(deps),
    )


def _snapshot(bundles, timestamp=134405862109014364):
    categories = []
    for name in ("Arts", "Data", "Other", "Video"):
        categories.append({"name": name, "hash": f"{name.lower()}-hash", "size": 1, "ver": 1})
    return Snapshot(
        timestamp=timestamp,
        download_url="https://example.test/Android/Bundles",
        version_file=f"versions_{timestamp}.json",
        update_info={"timestamp": timestamp, "file": f"versions_{timestamp}.json"},
        version_data={"timestamp": timestamp, "data": categories},
        catalog_payloads={item["name"]: json.dumps({"mock": item["name"]}).encode() for item in categories},
        bundles=tuple(bundles),
    )


def test_read_catalog_bytes_preserves_bundle_metadata(monkeypatch):
    pointer = SimpleNamespace(asset=SimpleNamespace(read=lambda: SimpleNamespace(
        bundles=[SimpleNamespace(name="card.bundle", hash="abc", size=12, deps=[0, -1])],
        assets=[SimpleNamespace(name="card.bytes", bundle=0, dir=0)],
        dirs=["Assets/Lua"],
    )))
    bundle = SimpleNamespace(m_Container=[("catalog", pointer)])
    environment = SimpleNamespace(objects=[
        SimpleNamespace(type=SimpleNamespace(name="AssetBundle"), read=lambda: bundle)
    ])
    monkeypatch.setattr("tools.resource_mirror.UnityPy.load", lambda _data: environment)

    result = read_catalog_bytes(b"unity", "Arts")

    assert result.asset_count == 1
    assert result.bundles == (
        BundleInfo(category="Arts", name="card.bundle", hash="abc", size=12, deps=(0,)),
    )


def test_fetch_snapshot_locks_all_categories(monkeypatch):
    timestamp = 12345
    update = {
        "timestamp": timestamp,
        "file": "versions_test.json",
        "downloadURL": "https://example.test/Android/Bundles",
    }
    version = {
        "timestamp": timestamp,
        "data": [
            {"name": "Arts", "hash": "a", "size": 1, "ver": 2},
            {"name": "Data", "hash": "d", "size": 2, "ver": 3},
            {"name": "Other", "hash": "o", "size": 3, "ver": 4},
            {"name": "Video", "hash": "v", "size": 4, "ver": 5},
        ],
    }
    payloads = {
        "https://elpis.17995cdn.com/Android/UpdateInfo/updateinfo.json": json.dumps(update).encode(),
        "https://example.test/Android/Bundles/versions_test.json": json.dumps(version).encode(),
        "https://example.test/Android/Bundles/arts_a.json": b"arts",
        "https://example.test/Android/Bundles/data_d.json": b"data",
        "https://example.test/Android/Bundles/other_o.json": b"other",
        "https://example.test/Android/Bundles/video_v.json": b"video",
    }
    monkeypatch.setattr(
        "tools.resource_mirror.read_catalog_bytes",
        lambda data, category: SimpleNamespace(
            bundles=(_bundle(category=category),),
            asset_count=1,
        ),
    )

    result = fetch_snapshot(fetch=payloads.__getitem__)

    assert result.timestamp == timestamp
    assert {bundle.category for bundle in result.bundles} == {"Arts", "Data", "Other", "Video"}
    assert set(result.catalog_payloads) == {"Arts", "Data", "Other", "Video"}


def test_sync_skips_valid_files_and_verifies_manifest(tmp_path):
    valid = _bundle(name="valid", payload=b"valid")
    downloaded = _bundle(name="downloaded", payload=b"downloaded")
    snapshot = _snapshot([valid, downloaded])
    root = tmp_path / str(snapshot.timestamp)
    (root / "bundles").mkdir(parents=True)
    (root / "bundles" / f"{valid.hash}.bundle").write_bytes(b"valid")
    calls = []

    def fetch(url):
        calls.append(url)
        return b"downloaded"

    report = sync_snapshot(snapshot, root, fetch=fetch, workers=1)

    assert report["complete"] is True
    assert report["verified"] == 2
    assert calls == [f"{snapshot.download_url}/{downloaded.hash}.bundle"]
    assert (root / "updateinfo.json").exists()
    assert (root / "catalogs" / "Data.json").read_bytes() == snapshot.catalog_payloads["Data"]
    assert verify_snapshot(root)["complete"] is True


def test_corrupt_existing_file_is_replaced(tmp_path):
    item = _bundle(payload=b"good")
    snapshot = _snapshot([item])
    root = tmp_path / str(snapshot.timestamp)
    (root / "bundles").mkdir(parents=True)
    target = root / "bundles" / f"{item.hash}.bundle"
    target.write_bytes(b"bad")

    report = sync_snapshot(snapshot, root, fetch=lambda _url: b"good", workers=1)

    assert report["complete"] is True
    assert target.read_bytes() == b"good"
    assert not target.with_name(target.name + ".part").exists()


def test_bad_download_leaves_no_final_file_and_fails_verification(tmp_path):
    item = _bundle(payload=b"expected")
    snapshot = _snapshot([item])
    root = tmp_path / str(snapshot.timestamp)

    with pytest.raises(MirrorVerificationError):
        sync_snapshot(snapshot, root, fetch=lambda _url: b"wrong", workers=1, retries=1)

    assert not (root / "bundles" / f"{item.hash}.bundle").exists()
    report = verify_snapshot(root)
    assert report["complete"] is False
    assert report["missing"] == 1


def test_sync_extracts_embedded_player_assets_without_changing_zip(tmp_path):
    item = _bundle(payload=b"payload")
    snapshot = _snapshot([item])
    archive = tmp_path / "base.zip"
    with ZipFile(archive, "w") as z:
        z.writestr("base/assets/PlayerAssets/versions.json", b'{"timestamp":1}')
        z.writestr("base/assets/PlayerAssets/playerassets.json", b'{"version":"2.0.0"}')
        z.writestr("base/assets/other.file", b"exclude")
    before = archive.read_bytes()
    root = tmp_path / str(snapshot.timestamp)

    sync_snapshot(snapshot, root, fetch=lambda _url: b"payload", base_zip=archive, workers=1)

    assert (root / "embedded" / "PlayerAssets" / "versions.json").read_bytes() == b'{"timestamp":1}'
    assert (root / "embedded" / "PlayerAssets" / "playerassets.json").exists()
    assert not (root / "embedded" / "other.file").exists()
    assert archive.read_bytes() == before


def test_verify_reports_size_and_hash_errors_separately(tmp_path):
    first = _bundle(name="first", payload=b"first")
    second = _bundle(name="second", payload=b"second")
    snapshot = _snapshot([first, second])
    root = tmp_path / str(snapshot.timestamp)
    sync_snapshot(snapshot, root, fetch=lambda url: first if False else (b"first" if first.hash in url else b"second"), workers=1)
    (root / "bundles" / f"{first.hash}.bundle").write_bytes(b"first-extra")
    (root / "bundles" / f"{second.hash}.bundle").unlink()

    report = verify_snapshot(root)

    assert report["complete"] is False
    assert report["invalid"] == 1
    assert report["missing"] == 1
