import hashlib
import json
import os
import re
import shutil
from pathlib import Path, PurePosixPath
from types import SimpleNamespace
from zipfile import ZipFile

import pytest

from tools.android_resources import (
    ResourceImportError,
    build_stage_plan,
    extract_player_assets,
    load_packed_keys,
    main,
    parse_md5sum_output,
    push,
    remote_md5s,
    stage,
    verify_device,
    verify_staging,
)

PACKAGE = "cn.haoplay.game.and.elpis"
ROOT = f"/sdcard/Android/data/{PACKAGE}/files"
TIMESTAMP = 134405862109014364

REAL_MIRROR = Path(__file__).resolve().parents[1] / "resources" / "134405862109014364"
REAL_PLAYER_ASSETS = (
    Path(__file__).resolve().parents[1] / "resources" / "clients" / "mumu-official-2.0.0-build23"
)


def _md5(data: bytes) -> str:
    return hashlib.md5(data).hexdigest()


def _write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def make_apk(path: Path, player_asset_files: dict, extra_entries: dict | None = None) -> None:
    with ZipFile(path, "w") as archive:
        archive.writestr("classes.dex", b"dex")
        for name, payload in player_asset_files.items():
            archive.writestr(f"assets/PlayerAssets/{name}", payload)
        for name, payload in (extra_entries or {}).items():
            archive.writestr(name, payload)


def make_mirror(root: Path, bundles: list) -> dict:
    root.mkdir(parents=True, exist_ok=True)
    (root / "catalogs").mkdir(exist_ok=True)
    (root / "bundles").mkdir(exist_ok=True)
    version_entries = []
    remote_names = {}
    for category in ("Arts", "Data", "Other", "Video"):
        payload = f"catalog-{category}".encode()
        digest = _md5(payload)
        version_entries.append({"name": category, "hash": digest, "size": len(payload), "ver": 1})
        remote_names[category] = f"{category.lower()}_{digest}.json"
        (root / "catalogs" / f"{category}.json").write_bytes(payload)
    version_data = {"timestamp": TIMESTAMP, "data": version_entries}
    _write_json(root / "versions.json", version_data)
    bundle_entries = []
    for item in bundles:
        digest = _md5(item["payload"])
        (root / "bundles" / f"{digest}.bundle").write_bytes(item["payload"])
        bundle_entries.append({
            "category": item["category"],
            "name": item["name"],
            "hash": digest,
            "size": len(item["payload"]),
            "deps": [],
        })
    snapshot = {
        "timestamp": TIMESTAMP,
        "download_url": "https://example.test/Android/Bundles",
        "version_file": f"versions_vA_{TIMESTAMP}.json",
        "update_info": {"timestamp": TIMESTAMP},
        "version_data": version_data,
        "catalog_remote_names": remote_names,
        "bundle_count": len(bundle_entries),
        "total_bytes": sum(entry["size"] for entry in bundle_entries),
        "bundles": bundle_entries,
    }
    _write_json(root / "snapshot.json", snapshot)
    return snapshot


def make_player_assets(root: Path, packed_payloads: list) -> list:
    pa_dir = root / "PlayerAssets"
    pa_dir.mkdir(parents=True, exist_ok=True)
    keys = []
    files = {}
    for index, payload in enumerate(packed_payloads):
        digest = _md5(payload)
        keys.append(digest)
        files[f"{digest}.bundle"] = payload
    files["playerassets.assets"] = b"volume-bytes"
    files["playerassets.json"] = json.dumps(
        {"data": [{"key": key, "offset": index * 100} for index, key in enumerate(keys)]}
    ).encode()
    files["versions.json"] = b'{"timestamp": 1, "data": []}'
    files["arts_00000000000000000000000000000000.json"] = b"old-catalog"
    manifest_files = []
    for name, payload in files.items():
        (pa_dir / name).write_bytes(payload)
        manifest_files.append({"name": name, "size": len(payload), "md5": _md5(payload)})
    _write_json(root / "extraction-manifest.json", {
        "source_apk_name": "base.apk",
        "source_apk_md5": "0" * 32,
        "files": manifest_files,
    })
    return keys


def make_staged(tmp_path: Path) -> SimpleNamespace:
    payloads = {
        "packed_a": b"packed-a-payload",
        "packed_b": b"packed-b-payload",
        "free_a": b"free-a-payload",
        "free_b": b"free-b-payload",
        "free_c": b"free-c-payload",
    }
    mirror = tmp_path / "mirror"
    make_mirror(mirror, [
        {"category": "Data", "name": f"bundle-{key}.bundle", "payload": payload}
        for key, payload in payloads.items()
    ])
    player_assets = tmp_path / "playerassets"
    packed_keys = make_player_assets(player_assets, [
        payloads["packed_a"],
        payloads["packed_b"],
        b"volume-only-packed",
    ])
    staging = tmp_path / "staging"
    stage(mirror, player_assets, staging)
    return SimpleNamespace(
        mirror=mirror,
        player_assets=player_assets,
        staging=staging,
        payloads=payloads,
        packed_keys=packed_keys,
    )


class FakeDevice:
    """模拟 adb 的设备文件系统；tail 为去掉 adb/-s 前缀后的参数列表。"""

    def __init__(self):
        self.files = {}
        self.calls = []

    def __call__(self, tail):
        tail = list(tail)
        self.calls.append(tail)
        command = tail[0]
        if command == "exec-out":
            assert len(tail) == 2 and isinstance(tail[1], str), f"exec-out 必须直接跟 shell 字符串：{tail}"
            assert not tail[1].startswith("shell"), f"exec-out 后不能再写 shell：{tail}"
            return self._exec(tail[1])
        if command == "shell":
            return self._shell(tail[1])
        if command == "push":
            return self._push(tail[1], tail[2])
        raise AssertionError(f"未知 adb 命令：{tail}")

    def _under(self, roots):
        return sorted(
            path for path in self.files
            if any(path.startswith(root.rstrip("/") + "/") for root in roots)
        )

    def _exec(self, shell):
        quoted = [item for item in re.findall(r"'([^']*)'", shell) if item.startswith("/")]
        lines = []
        if shell.startswith("find"):
            for path in self._under(quoted):
                if "stat -c" in shell:
                    lines.append(f"{len(self.files[path])} {path}")
                elif "md5sum" in shell:
                    lines.append(f"{_md5(self.files[path])}  {path}")
        elif shell.startswith("md5sum"):
            for path in quoted:
                if path in self.files:
                    lines.append(f"{_md5(self.files[path])}  {path}")
        return "\n".join(lines) + ("\n" if lines else "")

    def _shell(self, shell):
        if shell.startswith("mkdir"):
            return ""
        if shell.startswith("test"):
            paths = re.findall(r"'([^']*)'", shell)
            if any(path in self.files for path in paths):
                raise ResourceImportError("模拟 adb 非零退出：test ! -e 失败，路径已存在")
            return ""
        if shell.startswith("mv"):
            source, destination = re.findall(r"'([^']*)'", shell)
            data = self.files.pop(source)
            self.files[destination.rstrip("/") + "/" + source.rsplit("/", 1)[-1]] = data
            return ""
        raise AssertionError(f"未知 shell 命令：{shell}")

    def _push(self, local, remote):
        local = Path(local)
        if local.is_dir():
            assert remote.endswith("/"), f"推送目录必须合并到父目录：{remote}"
            base = remote.rstrip("/") + "/" + local.name
            for path in sorted(local.rglob("*")):
                if path.is_file():
                    relative = path.relative_to(local).as_posix()
                    self.files[f"{base}/{relative}"] = path.read_bytes()
        else:
            destination = remote + local.name if remote.endswith("/") else remote
            self.files[destination] = local.read_bytes()
        return ""


def _stage_rel(tmp_path: Path) -> SimpleNamespace:
    return make_staged(tmp_path)


# ---------- extract-player-assets ----------

def test_extract_player_assets_writes_manifest_and_preserves_source(tmp_path):
    apk = tmp_path / "base.apk"
    files = {
        "playerassets.json": b"{}",
        "playerassets.assets": b"volume",
        "versions.json": b"{}",
        "aa" * 16 + ".bundle": b"bundle-bytes",
    }
    make_apk(apk, files)
    before = apk.read_bytes()
    output = tmp_path / "out"

    manifest = extract_player_assets(apk, _md5(before), output)

    assert apk.read_bytes() == before
    for name, payload in files.items():
        assert (output / "PlayerAssets" / name).read_bytes() == payload
    disk = json.loads((output / "extraction-manifest.json").read_text(encoding="utf-8"))
    assert disk["source_apk_md5"] == _md5(before)
    assert {entry["name"] for entry in disk["files"]} == set(files)
    for entry in disk["files"]:
        assert entry["md5"] == _md5(files[entry["name"]])
        assert entry["size"] == len(files[entry["name"]])
        assert entry["status"] == "extracted"
    assert manifest["source_apk_md5"] == _md5(before)


def test_extract_rejects_unexpected_source_md5(tmp_path):
    apk = tmp_path / "base.apk"
    make_apk(apk, {"playerassets.json": b"{}"})
    output = tmp_path / "out"

    with pytest.raises(ResourceImportError, match="MD5"):
        extract_player_assets(apk, "0" * 32, output)

    assert not (output / "PlayerAssets").exists()


@pytest.mark.parametrize("entry_name", ["../evil.txt", "sub/dir.txt", "..\\evil.txt"])
def test_extract_rejects_path_traversal_entries(tmp_path, entry_name):
    apk = tmp_path / "base.apk"
    make_apk(apk, {"playerassets.json": b"{}", entry_name: b"evil"})
    output = tmp_path / "out"

    with pytest.raises(ResourceImportError, match="不安全"):
        extract_player_assets(apk, _md5(apk.read_bytes()), output)


def test_extract_refuses_output_overwriting_apk_or_mirror(tmp_path):
    apk = tmp_path / "base.apk"
    make_apk(apk, {"playerassets.json": b"{}"})
    digest = _md5(apk.read_bytes())
    mirror = tmp_path / "mirror"
    mirror.mkdir()
    (mirror / "snapshot.json").write_text("{}", encoding="utf-8")

    with pytest.raises(ResourceImportError):
        extract_player_assets(apk, digest, apk)
    with pytest.raises(ResourceImportError):
        extract_player_assets(apk, digest, tmp_path)
    with pytest.raises(ResourceImportError, match="镜像"):
        extract_player_assets(apk, digest, mirror / "sub")


def test_extract_skips_existing_and_adopts_with_crc_check(tmp_path):
    apk = tmp_path / "base.apk"
    files = {"playerassets.json": b"{}", "playerassets.assets": b"volume-bytes", "versions.json": b"{}"}
    make_apk(apk, files)
    digest = _md5(apk.read_bytes())
    output = tmp_path / "out"
    extract_player_assets(apk, digest, output)
    mtime = (output / "PlayerAssets" / "playerassets.assets").stat().st_mtime_ns

    second = extract_player_assets(apk, digest, output)

    assert {entry["status"] for entry in second["files"]} == {"skipped"}
    assert (output / "PlayerAssets" / "playerassets.assets").stat().st_mtime_ns == mtime

    adopted_out = tmp_path / "adopted"
    (adopted_out / "PlayerAssets").mkdir(parents=True)
    shutil.copyfile(output / "PlayerAssets" / "playerassets.assets", adopted_out / "PlayerAssets" / "playerassets.assets")
    manifest = extract_player_assets(apk, digest, adopted_out)
    statuses = {entry["name"]: entry["status"] for entry in manifest["files"]}
    assert statuses["playerassets.assets"] == "adopted"

    forged_out = tmp_path / "forged"
    (forged_out / "PlayerAssets").mkdir(parents=True)
    (forged_out / "PlayerAssets" / "playerassets.assets").write_bytes(b"X" * len(b"volume-bytes"))
    with pytest.raises(ResourceImportError, match="不符"):
        extract_player_assets(apk, digest, forged_out)

    wrong_size_out = tmp_path / "wrong-size"
    (wrong_size_out / "PlayerAssets").mkdir(parents=True)
    (wrong_size_out / "PlayerAssets" / "versions.json").write_bytes(b"different-size")
    with pytest.raises(ResourceImportError, match="不符"):
        extract_player_assets(apk, digest, wrong_size_out)


# ---------- stage ----------

def test_stage_builds_layout_and_excludes_packed_bundles(tmp_path):
    ns = _stage_rel(tmp_path)
    staging = ns.staging
    manifest = json.loads((staging / "staging-manifest.json").read_text(encoding="utf-8"))
    paths = {entry["path"] for entry in manifest["files"]}

    expected_bundles = {
        f"Bundles/{_md5(payload)}.bundle"
        for key, payload in ns.payloads.items()
        if key.startswith("free_")
    }
    staged_bundles = {path for path in paths if path.startswith("Bundles/") and path.endswith(".bundle")}
    assert staged_bundles == expected_bundles
    assert not any(PurePosixPath(path).stem in ns.packed_keys for path in paths if path.startswith("Bundles/"))

    pa_names = {path.name for path in (ns.player_assets / "PlayerAssets").iterdir() if path.is_file()}
    assert {path for path in paths if path.startswith("PlayerAssets/")} == {
        f"PlayerAssets/{name}" for name in pa_names
    }

    snapshot = json.loads((ns.mirror / "snapshot.json").read_text(encoding="utf-8"))
    version_files = {path for path in paths if path.startswith("Bundles/") and not path.endswith(".bundle")}
    assert version_files == {"Bundles/versions.json"} | {
        f"Bundles/{name}" for name in snapshot["catalog_remote_names"].values()
    }
    assert (staging / "Bundles" / "versions.json").read_bytes() == (ns.mirror / "versions.json").read_bytes()

    for entry in manifest["files"]:
        assert {"path", "source", "size", "md5", "method"} <= set(entry)
        staged_file = staging / entry["path"]
        assert staged_file.stat().st_size == entry["size"]
        assert _md5(staged_file.read_bytes()) == entry["md5"]
        assert Path(entry["source"]).is_file()
        assert entry["method"] in {"hardlink", "copied", "skipped"}

    for key in ("packed_a", "free_a"):
        digest = _md5(ns.payloads[key])
        source = ns.mirror / "bundles" / f"{digest}.bundle"
        assert source.read_bytes() == ns.payloads[key]
        assert _md5(source.read_bytes()) == source.name[:-len(".bundle")]


def test_stage_falls_back_to_copy_when_hardlink_fails(tmp_path, monkeypatch):
    payloads = {"free_a": b"free-a-payload"}
    mirror = tmp_path / "mirror"
    make_mirror(mirror, [{"category": "Data", "name": "a.bundle", "payload": payloads["free_a"]}])
    player_assets = tmp_path / "playerassets"
    make_player_assets(player_assets, [b"volume-only-packed"])

    def failing_link(*args, **kwargs):
        raise OSError("cross-device link")

    monkeypatch.setattr(os, "link", failing_link)
    staging = tmp_path / "staging"
    manifest = stage(mirror, player_assets, staging)

    assert {entry["method"] for entry in manifest["files"]} == {"copied"}
    digest = _md5(payloads["free_a"])
    staged = staging / "Bundles" / f"{digest}.bundle"
    assert staged.read_bytes() == payloads["free_a"]
    assert not os.path.samefile(staged, mirror / "bundles" / f"{digest}.bundle")


def test_stage_skips_correct_existing_and_fails_on_wrong(tmp_path):
    ns = _stage_rel(tmp_path)

    second = stage(ns.mirror, ns.player_assets, ns.staging)

    assert {entry["method"] for entry in second["files"]} == {"skipped"}

    victim = ns.staging / "Bundles" / f"{_md5(ns.payloads['free_a'])}.bundle"
    victim.unlink()
    victim.write_bytes(b"broken")
    with pytest.raises(ResourceImportError, match="不符"):
        stage(ns.mirror, ns.player_assets, ns.staging)


def test_stage_fails_on_unexpected_extra_file(tmp_path):
    ns = _stage_rel(tmp_path)
    (ns.staging / "Bundles" / "stray.bundle").write_bytes(b"x")

    with pytest.raises(ResourceImportError, match="计划外"):
        stage(ns.mirror, ns.player_assets, ns.staging)


def test_stage_rejects_secret_like_files(tmp_path):
    ns = _stage_rel(tmp_path)
    (ns.player_assets / "PlayerAssets" / "release.keystore").write_bytes(b"secret")

    with pytest.raises(ResourceImportError, match="秘密"):
        stage(ns.mirror, ns.player_assets, tmp_path / "staging2")


def test_stage_refuses_output_inside_inputs(tmp_path):
    ns = _stage_rel(tmp_path)
    with pytest.raises(ResourceImportError):
        stage(ns.mirror, ns.player_assets, ns.mirror / "staging")


@pytest.mark.skipif(
    not (REAL_MIRROR / "snapshot.json").is_file()
    or not (REAL_PLAYER_ASSETS / "PlayerAssets" / "playerassets.json").is_file(),
    reason="真实镜像或 PlayerAssets 不在本机",
)
def test_build_stage_plan_matches_real_snapshot_counts():
    plan = build_stage_plan(REAL_MIRROR, REAL_PLAYER_ASSETS, resolve_md5=False)
    snapshot = json.loads((REAL_MIRROR / "snapshot.json").read_text(encoding="utf-8"))

    bundle_entries = [
        entry for entry in plan.entries
        if entry.relative.startswith("Bundles/") and entry.relative.endswith(".bundle")
    ]
    pa_entries = [entry for entry in plan.entries if entry.relative.startswith("PlayerAssets/")]
    version_entries = {
        entry.relative for entry in plan.entries
        if entry.relative.startswith("Bundles/") and not entry.relative.endswith(".bundle")
    }

    assert len(bundle_entries) == 7523
    assert plan.info["packed_overlap"] == 5535
    assert plan.info["packed_keys"] == 12872
    assert len(pa_entries) == 11
    assert version_entries == {"Bundles/versions.json"} | {
        f"Bundles/{name}" for name in snapshot["catalog_remote_names"].values()
    }
    packed = load_packed_keys(REAL_PLAYER_ASSETS / "PlayerAssets" / "playerassets.json")
    assert all(PurePosixPath(entry.relative).stem not in packed for entry in bundle_entries)
    expected_bytes = sum(
        int(item["size"]) for item in snapshot["bundles"]
        if str(item["hash"]).lower() not in packed
    )
    assert sum(entry.size for entry in bundle_entries) == expected_bytes


@pytest.mark.skipif(not (REAL_MIRROR / "versions-cdn.json").is_file(), reason="缺少原始 CDN 版本文件")
def test_real_snapshot_uses_original_cdn_version_bytes():
    snapshot = json.loads((REAL_MIRROR / "snapshot.json").read_text(encoding="utf-8"))
    plan = build_stage_plan(REAL_MIRROR, REAL_PLAYER_ASSETS)
    entry = next(entry for entry in plan.entries if entry.relative == "Bundles/versions.json")
    assert entry.source.name == "versions-cdn.json"
    assert entry.size == snapshot["update_info"]["size"]
    assert entry.md5 == snapshot["update_info"]["hash"]


def test_stage_rejects_reformatted_version_file(tmp_path):
    ns = _stage_rel(tmp_path)
    snapshot = json.loads((ns.mirror / "snapshot.json").read_text(encoding="utf-8"))
    snapshot["update_info"].update({"hash": "0" * 32, "size": 1})
    (ns.mirror / "snapshot.json").write_text(json.dumps(snapshot), encoding="utf-8")
    with pytest.raises(ResourceImportError, match="版本文件"):
        stage(ns.mirror, ns.player_assets, tmp_path / "new-staging")


# ---------- verify ----------

def test_verify_staging_reports_missing_extra_corrupt_and_packed_conflict(tmp_path):
    ns = _stage_rel(tmp_path)
    bundle_rel = f"Bundles/{_md5(ns.payloads['free_a'])}.bundle"
    bundle_path = ns.staging / bundle_rel
    bundle_payload = ns.payloads["free_a"]

    assert verify_staging(ns.staging)["ok"] is True

    bundle_path.unlink()
    report = verify_staging(ns.staging)
    assert report["ok"] is False
    assert report["missing"] == [bundle_rel]

    bundle_path.write_bytes(b"X" * len(bundle_payload))
    assert verify_staging(ns.staging)["ok"] is True
    full = verify_staging(ns.staging, full=True)
    assert full["ok"] is False
    assert full["corrupt"] == [bundle_rel]

    bundle_path.unlink()
    bundle_path.write_bytes(bundle_payload)
    (ns.staging / "Bundles" / "extra.bin").write_bytes(b"x")
    report = verify_staging(ns.staging)
    assert report["extra"] == ["Bundles/extra.bin"]

    conflict_rel = f"Bundles/{ns.packed_keys[0]}.bundle"
    (ns.staging / conflict_rel).write_bytes(ns.payloads["packed_a"])
    report = verify_staging(ns.staging)
    assert conflict_rel in report["extra"]
    assert conflict_rel in report["packed_conflicts"]
    assert report["ok"] is False


def test_verify_staging_rejects_tampered_manifest(tmp_path):
    ns = _stage_rel(tmp_path)
    manifest_path = ns.staging / "staging-manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest["files"][0]["path"] = "../escape"
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")

    with pytest.raises(ResourceImportError, match="不安全"):
        verify_staging(ns.staging)


# ---------- 设备 MD5 解析与设备校验 ----------

def test_parse_md5sum_output_handles_star_and_whitespace():
    text = (
        "7ad4e2527ab17cbdcaeaac0a54b65b49  /sdcard/x/files/Bundles/aa.bundle\n"
        "0bc4e2527ab17cbdcaeaac0a54b65b4f */sdcard/x/files/Bundles/bb.bundle\n"
        "  1bc4e2527ab17cbdcaeaac0a54b65b40\t/sdcard/x/files/PlayerAssets/playerassets.json  \n"
        "\n"
        "md5sum: /sdcard/x/files/Bundles: Is a directory\n"
    )
    assert parse_md5sum_output(text) == {
        "/sdcard/x/files/Bundles/aa.bundle": "7ad4e2527ab17cbdcaeaac0a54b65b49",
        "/sdcard/x/files/Bundles/bb.bundle": "0bc4e2527ab17cbdcaeaac0a54b65b4f",
        "/sdcard/x/files/PlayerAssets/playerassets.json": "1bc4e2527ab17cbdcaeaac0a54b65b40",
    }


def test_device_verify_uses_exec_out_and_reports(tmp_path):
    ns = _stage_rel(tmp_path)
    manifest = json.loads((ns.staging / "staging-manifest.json").read_text(encoding="utf-8"))
    device = FakeDevice()
    for entry in manifest["files"]:
        device.files[f"{ROOT}/{entry['path']}"] = (ns.staging / entry["path"]).read_bytes()

    report = verify_device(device, ns.staging, ROOT)
    assert report["ok"] is True
    exec_calls = [call for call in device.calls if call[0] == "exec-out"]
    assert exec_calls
    assert all(len(call) == 2 for call in exec_calls)

    victim = manifest["files"][0]["path"]
    device.files[f"{ROOT}/{victim}"] = b"tampered-payload"
    report = verify_device(device, ns.staging, ROOT)
    assert report["corrupt"] == [victim]
    assert report["ok"] is False

    del device.files[f"{ROOT}/{victim}"]
    report = verify_device(device, ns.staging, ROOT)
    assert report["missing"] == [victim]

    device.files[f"{ROOT}/Bundles/{'f' * 32}.bundle"] = b"extra"
    device.files[f"{ROOT}/Bundles/{ns.packed_keys[0]}.bundle"] = ns.payloads["packed_a"]
    report = verify_device(device, ns.staging, ROOT)
    assert f"Bundles/{'f' * 32}.bundle" in report["extra"]
    assert f"Bundles/{ns.packed_keys[0]}.bundle" in report["packed_conflicts"]


# ---------- push ----------

def test_push_validates_package_and_device_root(tmp_path):
    ns = _stage_rel(tmp_path)
    device = FakeDevice()

    with pytest.raises(ResourceImportError):
        push(device, ns.staging, "bad;package")
    with pytest.raises(ResourceImportError):
        push(device, ns.staging, PACKAGE, device_root="/sdcard/Android/data/cn.other.app/files")
    with pytest.raises(ResourceImportError):
        push(device, ns.staging, PACKAGE, device_root=f"{ROOT}/../files")
    with pytest.raises(ResourceImportError):
        push(device, ns.staging, PACKAGE, device_root="/data/local/tmp/staging")
    assert device.calls == []


def test_push_requires_clean_staging(tmp_path):
    ns = _stage_rel(tmp_path)
    device = FakeDevice()
    victim = ns.staging / "Bundles" / f"{_md5(ns.payloads['free_a'])}.bundle"
    victim.unlink()
    victim.write_bytes(b"broken-size")

    with pytest.raises(ResourceImportError, match="校验"):
        push(device, ns.staging, PACKAGE)
    assert device.calls == []

    manifest_path = ns.staging / "staging-manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest["files"][0]["md5"] = "not-a-md5"
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")
    with pytest.raises(ResourceImportError):
        push(device, ns.staging, PACKAGE)
    assert device.calls == []


def test_push_merges_directories_then_resumes_per_file(tmp_path):
    ns = _stage_rel(tmp_path)
    device = FakeDevice()

    first = push(device, ns.staging, PACKAGE)

    manifest = json.loads((ns.staging / "staging-manifest.json").read_text(encoding="utf-8"))
    expected_rels = {entry["path"] for entry in manifest["files"]}
    assert first["ok"] is True
    assert first["pushed"] == len(expected_rels)
    assert first["skipped"] == 0
    push_calls = [call for call in device.calls if call[0] == "push"]
    assert [(Path(call[1]).name, call[2]) for call in push_calls] == [
        ("PlayerAssets", f"{ROOT}/"),
        ("Bundles", f"{ROOT}/"),
    ]
    assert set(device.files) == {f"{ROOT}/{rel}" for rel in expected_rels}

    baseline = len(device.calls)
    bundle_rel = f"Bundles/{_md5(ns.payloads['free_b'])}.bundle"
    del device.files[f"{ROOT}/{bundle_rel}"]
    device.files[f"{ROOT}/PlayerAssets/playerassets.json"] = b"tiny"

    second = push(device, ns.staging, PACKAGE)

    assert second["pushed"] == 2
    assert second["skipped"] == len(expected_rels) - 2
    resume_calls = [call for call in device.calls[baseline:] if call[0] == "push"]
    assert all(not call[2].endswith("/") for call in resume_calls)
    assert {call[2] for call in resume_calls} == {
        f"{ROOT}/{bundle_rel}",
        f"{ROOT}/PlayerAssets/playerassets.json",
    }
    assert device.files[f"{ROOT}/{bundle_rel}"] == ns.payloads["free_b"]


def test_push_packed_conflict_refused_by_default_and_quarantined_only_when_matching(tmp_path):
    ns = _stage_rel(tmp_path)
    conflict_rel = f"Bundles/{ns.packed_keys[0]}.bundle"
    quarantine = f"/sdcard/Android/data/{PACKAGE}/quarantine"

    device = FakeDevice()
    device.files[f"{ROOT}/{conflict_rel}"] = ns.payloads["packed_a"]
    with pytest.raises(ResourceImportError, match="packed"):
        push(device, ns.staging, PACKAGE)
    assert f"{ROOT}/{conflict_rel}" in device.files
    assert not any(call[0] == "shell" and call[1].startswith("mv") for call in device.calls)

    device = FakeDevice()
    device.files[f"{ROOT}/{conflict_rel}"] = ns.payloads["packed_a"]
    report = push(device, ns.staging, PACKAGE, quarantine=quarantine)
    assert report["quarantined"] == [conflict_rel]
    assert f"{ROOT}/{conflict_rel}" not in device.files
    assert device.files[f"{quarantine}/{ns.packed_keys[0]}.bundle"] == ns.payloads["packed_a"]

    device = FakeDevice()
    device.files[f"{ROOT}/{conflict_rel}"] = b"forged-content"
    with pytest.raises(ResourceImportError, match="不符"):
        push(device, ns.staging, PACKAGE, quarantine=quarantine)
    assert device.files[f"{ROOT}/{conflict_rel}"] == b"forged-content"
    assert not any(call[0] == "shell" and call[1].startswith("mv") for call in device.calls)


def test_push_never_deletes_unknown_remote_files(tmp_path):
    ns = _stage_rel(tmp_path)
    device = FakeDevice()
    device.files[f"{ROOT}/Bundles/keepme.txt"] = b"user-data"
    device.files[f"{ROOT}/PlayerAssets/save.dat"] = b"save"

    report = push(device, ns.staging, PACKAGE)

    assert report["ok"] is True
    assert f"{ROOT}/Bundles/keepme.txt" in device.files
    assert f"{ROOT}/PlayerAssets/save.dat" in device.files
    assert sorted(report["unknown_remote_left_alone"]) == [
        "Bundles/keepme.txt",
        "PlayerAssets/save.dat",
    ]
    assert not any("rm" in call[1].split() for call in device.calls if call[0] in {"shell", "exec-out"})


def test_push_rechecks_md5_and_repushes_same_size_corruption(tmp_path):
    ns = _stage_rel(tmp_path)
    device = FakeDevice()
    first = push(device, ns.staging, PACKAGE)
    total = first["pushed"]

    bundle_rel = f"Bundles/{_md5(ns.payloads['free_c'])}.bundle"
    original = device.files[f"{ROOT}/{bundle_rel}"]
    device.files[f"{ROOT}/{bundle_rel}"] = bytes(len(original))

    baseline = len(device.calls)
    second = push(device, ns.staging, PACKAGE)

    assert second["pushed"] == 1
    assert second["skipped"] == total - 1
    assert any(
        call[0] == "exec-out" and "md5sum" in call[1]
        for call in device.calls[baseline:]
    )
    repushed = [call for call in device.calls[baseline:] if call[0] == "push"]
    assert [call[2] for call in repushed] == [f"{ROOT}/{bundle_rel}"]
    assert device.files[f"{ROOT}/{bundle_rel}"] == ns.payloads["free_c"]

    third = push(device, ns.staging, PACKAGE)
    assert third["pushed"] == 0
    assert third["skipped"] == total


def test_remote_md5s_batches_large_path_lists_and_skips_empty():
    device = FakeDevice()

    assert remote_md5s(device, ROOT, paths=[]) == {}
    assert device.calls == []

    device.files[f"{ROOT}/Bundles/a.bundle"] = b"a"
    device.files[f"{ROOT}/Bundles/b.bundle"] = b"b"
    result = remote_md5s(device, ROOT, paths=[f"{ROOT}/Bundles/a.bundle", f"{ROOT}/Bundles/b.bundle"])
    assert result == {"Bundles/a.bundle": _md5(b"a"), "Bundles/b.bundle": _md5(b"b")}
    assert device.calls[-1][0] == "exec-out"
    assert device.calls[-1][1].startswith("md5sum")

    device.calls.clear()
    many = []
    for index in range(70):
        relative = f"Bundles/{index:032x}.bundle"
        device.files[f"{ROOT}/{relative}"] = f"payload-{index}".encode()
        many.append(f"{ROOT}/{relative}")
    device.files[f"{ROOT}/Bundles/other.txt"] = b"not-requested"

    result = remote_md5s(device, ROOT, paths=many)

    assert len(device.calls) == 1
    assert device.calls[0][1].startswith("find")
    assert len(result) == 70
    assert "Bundles/other.txt" not in result
    assert result[f"Bundles/{5:032x}.bundle"] == _md5(b"payload-5")


def test_push_quarantine_refuses_to_overwrite_existing_backup(tmp_path):
    ns = _stage_rel(tmp_path)
    conflict_rel = f"Bundles/{ns.packed_keys[0]}.bundle"
    quarantine = f"/sdcard/Android/data/{PACKAGE}/quarantine"
    device = FakeDevice()
    device.files[f"{ROOT}/{conflict_rel}"] = ns.payloads["packed_a"]
    device.files[f"{quarantine}/{ns.packed_keys[0]}.bundle"] = b"older-backup"

    with pytest.raises(ResourceImportError, match="拒绝覆盖"):
        push(device, ns.staging, PACKAGE, quarantine=quarantine)

    assert device.files[f"{quarantine}/{ns.packed_keys[0]}.bundle"] == b"older-backup"
    assert device.files[f"{ROOT}/{conflict_rel}"] == ns.payloads["packed_a"]
    assert not any(call[0] == "shell" and call[1].startswith("mv") for call in device.calls)


# ---------- CLI ----------

def test_main_extract_stage_verify_cli(tmp_path, capsys):
    apk = tmp_path / "base.apk"
    files = {"playerassets.json": b"{}", "playerassets.assets": b"volume", "versions.json": b"{}"}
    make_apk(apk, files)

    assert main([
        "extract-player-assets",
        "--apk", str(apk),
        "--expected-md5", _md5(apk.read_bytes()),
        "--output", str(tmp_path / "extracted"),
    ]) == 0
    capsys.readouterr()

    ns = make_staged(tmp_path / "case")
    assert main(["verify", "--staging", str(ns.staging)]) == 0
    report = json.loads(capsys.readouterr().out)
    assert report["ok"] is True

    (ns.staging / "Bundles" / "stray.bin").write_bytes(b"x")
    assert main(["verify", "--staging", str(ns.staging)]) == 1
    report = json.loads(capsys.readouterr().out)
    assert report["extra"] == ["Bundles/stray.bin"]
    assert report["ok"] is False
