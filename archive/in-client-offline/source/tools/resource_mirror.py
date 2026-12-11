from __future__ import annotations

import argparse
import hashlib
import json
import os
import ssl
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Callable
from zipfile import ZipFile

import UnityPy

UPDATE_INFO_URL = "https://elpis.17995cdn.com/Android/UpdateInfo/updateinfo.json"
DEFAULT_DOWNLOAD_URL = "https://elpis.17995cdn.com/Android/Bundles"
DECRYPT_KEY = b"yunguihaowan1234"
HEADERS = {
    "User-Agent": "UnityPlayer/2021.3.45f2c1 (UnityWebRequest/1.0, libcurl/8.5.0-DEV)",
    "X-Unity-Version": "2021.3.45f2c1",
}
Fetch = Callable[[str], bytes]


@dataclass(frozen=True)
class BundleInfo:
    category: str
    name: str
    hash: str
    size: int
    deps: tuple[int, ...] = ()


@dataclass(frozen=True)
class CatalogInfo:
    bundles: tuple[BundleInfo, ...]
    asset_count: int


@dataclass(frozen=True)
class Snapshot:
    timestamp: int
    download_url: str
    version_file: str
    update_info: dict
    version_data: dict
    catalog_payloads: dict[str, bytes]
    bundles: tuple[BundleInfo, ...]


class MirrorVerificationError(RuntimeError):
    def __init__(self, report: dict):
        super().__init__(
            f"资源镜像不完整：verified={report.get('verified', 0)}, "
            f"missing={report.get('missing', 0)}, invalid={report.get('invalid', 0)}"
        )
        self.report = report


def direct_get(url: str, timeout: int = 30) -> bytes:
    request = urllib.request.Request(url, headers=HEADERS)
    opener = urllib.request.build_opener(
        urllib.request.ProxyHandler({}),
        urllib.request.HTTPSHandler(context=ssl.create_default_context()),
    )
    with opener.open(request, timeout=timeout) as response:
        return response.read()


def read_catalog_bytes(data: bytes, category: str) -> CatalogInfo:
    UnityPy.set_assetbundle_decrypt_key(DECRYPT_KEY)
    environment = UnityPy.load(data)
    catalog = None
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") != "AssetBundle":
            continue
        bundle = asset_object.read()
        for _container_name, asset_info in getattr(bundle, "m_Container", ()):
            pointer = getattr(asset_info, "asset", None)
            candidate = pointer.read() if pointer is not None else None
            if hasattr(candidate, "bundles") and hasattr(candidate, "assets"):
                catalog = candidate
                break
        if catalog is not None:
            break
    if catalog is None:
        raise ValueError(f"{category} 清单中未找到资源目录对象")
    bundles = tuple(
        BundleInfo(
            category=category,
            name=str(getattr(item, "name", "")),
            hash=str(getattr(item, "hash", "")),
            size=int(getattr(item, "size", 0) or 0),
            deps=tuple(int(dep) for dep in getattr(item, "deps", ()) if int(dep) >= 0),
        )
        for item in getattr(catalog, "bundles", ())
    )
    return CatalogInfo(bundles=bundles, asset_count=len(getattr(catalog, "assets", ())))


def fetch_snapshot(fetch: Fetch = direct_get) -> Snapshot:
    update_info = json.loads(fetch(UPDATE_INFO_URL))
    download_url = str(update_info.get("downloadURL") or DEFAULT_DOWNLOAD_URL).rstrip("/")
    version_file = str(update_info["file"])
    version_data = json.loads(fetch(f"{download_url}/{version_file}"))
    timestamp = int(version_data.get("timestamp", update_info["timestamp"]))
    if timestamp != int(update_info["timestamp"]):
        raise ValueError(f"版本时间戳不一致：updateinfo={update_info['timestamp']}, versions={timestamp}")
    catalog_payloads = {}
    bundles = []
    for category in version_data.get("data", ()):
        name = str(category["name"])
        if name not in {"Arts", "Data", "Other", "Video"}:
            continue
        remote_name = f"{name.lower()}_{category['hash']}.json"
        payload = fetch(f"{download_url}/{remote_name}")
        catalog_payloads[name] = payload
        bundles.extend(read_catalog_bytes(payload, name).bundles)
    if not bundles:
        raise ValueError("锁定快照没有任何 bundle")
    return Snapshot(
        timestamp=timestamp,
        download_url=download_url,
        version_file=version_file,
        update_info=update_info,
        version_data=version_data,
        catalog_payloads=catalog_payloads,
        bundles=tuple(bundles),
    )


def _write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(temporary, path)


def _snapshot_json(snapshot: Snapshot) -> dict:
    return {
        "timestamp": snapshot.timestamp,
        "download_url": snapshot.download_url,
        "version_file": snapshot.version_file,
        "update_info": snapshot.update_info,
        "version_data": snapshot.version_data,
        "catalog_remote_names": {
            item["name"]: f"{item['name'].lower()}_{item['hash']}.json"
            for item in snapshot.version_data.get("data", ())
            if item.get("name") in {"Arts", "Data", "Other", "Video"}
        },
        "bundle_count": len(snapshot.bundles),
        "total_bytes": sum(item.size for item in snapshot.bundles),
        "bundles": [
            {
                "category": item.category,
                "name": item.name,
                "hash": item.hash,
                "size": item.size,
                "deps": list(item.deps),
            }
            for item in snapshot.bundles
        ],
    }


def _load_snapshot(root: Path) -> Snapshot:
    data = json.loads((root / "snapshot.json").read_text(encoding="utf-8"))
    return Snapshot(
        timestamp=int(data["timestamp"]),
        download_url=str(data["download_url"]),
        version_file=str(data["version_file"]),
        update_info=data["update_info"],
        version_data=data["version_data"],
        catalog_payloads={},
        bundles=tuple(
            BundleInfo(
                category=str(item["category"]),
                name=str(item["name"]),
                hash=str(item["hash"]),
                size=int(item["size"]),
                deps=tuple(int(dep) for dep in item.get("deps", ())),
            )
            for item in data["bundles"]
        ),
    )


def _file_matches(path: Path, expected_hash: str, expected_size: int) -> bool:
    if not path.is_file() or path.stat().st_size != expected_size:
        return False
    digest = hashlib.md5()
    with path.open("rb") as source:
        while chunk := source.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest().lower() == expected_hash.lower()


def _download_one(root: Path, item: BundleInfo, snapshot: Snapshot, fetch: Fetch, retries: int) -> str:
    target = root / "bundles" / f"{item.hash}.bundle"
    if _file_matches(target, item.hash, item.size):
        return "skipped"
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + ".part")
    url = f"{snapshot.download_url}/{item.hash}.bundle"
    for attempt in range(1, retries + 1):
        try:
            payload = fetch(url)
            if len(payload) != item.size:
                raise ValueError(f"大小不符 {item.name}: expected={item.size}, actual={len(payload)}")
            actual_hash = hashlib.md5(payload).hexdigest()
            if actual_hash.lower() != item.hash.lower():
                raise ValueError(f"MD5 不符 {item.name}: expected={item.hash}, actual={actual_hash}")
            temporary.write_bytes(payload)
            if not _file_matches(temporary, item.hash, item.size):
                raise ValueError(f"落盘校验失败 {item.name}")
            os.replace(temporary, target)
            return "downloaded"
        except Exception:
            temporary.unlink(missing_ok=True)
            if attempt == retries:
                raise
            time.sleep(min(0.25 * attempt, 2.0))
    raise AssertionError("unreachable")


def _extract_embedded(root: Path, base_zip: Path) -> None:
    prefix = "base/assets/PlayerAssets/"
    base_hash = hashlib.sha256(base_zip.read_bytes()).hexdigest()
    entries = []
    with ZipFile(base_zip) as archive:
        for info in archive.infolist():
            if info.is_dir() or not info.filename.startswith(prefix):
                continue
            name = PurePosixPath(info.filename).name
            if not name:
                continue
            payload = archive.read(info)
            target = root / "embedded" / "PlayerAssets" / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(payload)
            entries.append({
                "name": name,
                "bytes": len(payload),
                "sha256": hashlib.sha256(payload).hexdigest(),
            })
    _write_json(root / "embedded" / "manifest.json", {
        "source_zip_name": base_zip.name,
        "source_zip_sha256": base_hash,
        "files": entries,
    })


def sync_snapshot(
    snapshot: Snapshot,
    root: Path,
    *,
    fetch: Fetch = direct_get,
    base_zip: Path | None = None,
    workers: int = 4,
    retries: int = 3,
) -> dict:
    root.mkdir(parents=True, exist_ok=True)
    _write_json(root / "snapshot.json", _snapshot_json(snapshot))
    (root / "updateinfo.json").write_text(
        json.dumps(snapshot.update_info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (root / "versions.json").write_text(
        json.dumps(snapshot.version_data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    for category, payload in snapshot.catalog_payloads.items():
        target = root / "catalogs" / f"{category}.json"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
    if base_zip is not None:
        _extract_embedded(root, base_zip)
    outcomes = []
    errors = []
    total = len(snapshot.bundles)
    with ThreadPoolExecutor(max_workers=workers) as executor:
        futures = {
            executor.submit(_download_one, root, item, snapshot, fetch, retries): item
            for item in snapshot.bundles
        }
        for completed, future in enumerate(as_completed(futures), 1):
            item = futures[future]
            try:
                outcomes.append(future.result())
            except Exception as error:
                errors.append({"name": item.name, "hash": item.hash, "error": str(error)})
            if completed % 50 == 0 or completed == total:
                print(
                    f"镜像进度 {completed}/{total}：下载 {outcomes.count('downloaded')}，"
                    f"跳过 {outcomes.count('skipped')}，失败 {len(errors)}",
                    flush=True,
                )
    report = verify_snapshot(root)
    report["downloaded"] = outcomes.count("downloaded")
    report["skipped"] = outcomes.count("skipped")
    report["download_errors"] = errors
    _write_json(root / "verification.json", report)
    if not report["complete"]:
        raise MirrorVerificationError(report)
    return report


def verify_snapshot(root: Path) -> dict:
    snapshot = _load_snapshot(root)
    verified = 0
    missing = 0
    invalid = 0
    errors = []
    for item in snapshot.bundles:
        target = root / "bundles" / f"{item.hash}.bundle"
        if not target.is_file():
            missing += 1
            errors.append({"name": item.name, "hash": item.hash, "status": "missing"})
        elif not _file_matches(target, item.hash, item.size):
            invalid += 1
            errors.append({"name": item.name, "hash": item.hash, "status": "invalid"})
        else:
            verified += 1
    metadata_required = [root / "updateinfo.json", root / "versions.json"]
    metadata_required.extend(
        root / "catalogs" / f"{item['name']}.json"
        for item in snapshot.version_data.get("data", ())
        if item.get("name") in {"Arts", "Data", "Other", "Video"}
    )
    metadata_missing = [path.name for path in metadata_required if not path.is_file()]
    complete = not missing and not invalid and not metadata_missing
    return {
        "timestamp": snapshot.timestamp,
        "total": len(snapshot.bundles),
        "expected_bytes": sum(item.size for item in snapshot.bundles),
        "verified": verified,
        "missing": missing,
        "invalid": invalid,
        "metadata_missing": metadata_missing,
        "complete": complete,
        "errors": errors,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="《星落》CDN 全量离线镜像与校验")
    subparsers = parser.add_subparsers(dest="command", required=True)
    sync_parser = subparsers.add_parser("sync")
    sync_parser.add_argument("--output", type=Path, default=Path("resources"))
    sync_parser.add_argument("--base-zip", type=Path)
    sync_parser.add_argument("--workers", type=int, default=4)
    sync_parser.add_argument("--retries", type=int, default=3)
    verify_parser = subparsers.add_parser("verify")
    verify_parser.add_argument("root", type=Path)
    args = parser.parse_args()
    if args.command == "verify":
        report = verify_snapshot(args.root)
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 0 if report["complete"] else 1
    snapshot = fetch_snapshot()
    root = args.output / str(snapshot.timestamp)
    print(
        f"锁定版本 {snapshot.timestamp}：{len(snapshot.bundles)} 个 bundle，"
        f"{sum(item.size for item in snapshot.bundles)} 字节；输出 {root}",
        flush=True,
    )
    try:
        report = sync_snapshot(
            snapshot,
            root,
            base_zip=args.base_zip,
            workers=args.workers,
            retries=args.retries,
        )
    except MirrorVerificationError as error:
        print(json.dumps(error.report, ensure_ascii=False, indent=2), flush=True)
        return 1
    print(json.dumps(report, ensure_ascii=False, indent=2), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
