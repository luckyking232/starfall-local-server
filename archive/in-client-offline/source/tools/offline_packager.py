from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile


def package_full_offline(base_apk: Path, mirror: Path, output: Path) -> dict:
    base_apk = Path(base_apk)
    mirror = Path(mirror)
    output = Path(output)
    if base_apk.resolve() == output.resolve():
        raise ValueError("输出 APK 不能覆盖输入 APK")
    snapshot = json.loads((mirror / "snapshot.json").read_text(encoding="utf-8"))
    versions = (mirror / "versions.json").read_bytes()
    bundle_files = sorted((mirror / "bundles").glob("*.bundle"))
    output.parent.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    skipped_duplicates = 0
    with ZipFile(base_apk) as source, ZipFile(output, "w", allowZip64=True) as target:
        existing_names = set(source.namelist())
        for info in source.infolist():
            if info.filename == "assets/PlayerAssets/playerassets.json":
                playerassets = json.loads(source.read(info))
                playerassets["updatable"] = False
                payload = json.dumps(playerassets, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
                target.writestr(copy.copy(info), payload)
            elif info.filename == "assets/PlayerAssets/versions.json":
                target.writestr(copy.copy(info), versions)
            else:
                target.writestr(copy.copy(info), source.read(info))
        for category, remote_name in snapshot["catalog_remote_names"].items():
            payload = (mirror / "catalogs" / f"{category}.json").read_bytes()
            target.writestr(f"assets/PlayerAssets/{remote_name}", payload, compress_type=ZIP_STORED)
        for bundle in bundle_files:
            target_name = f"assets/PlayerAssets/{bundle.name}"
            if target_name in existing_names:
                skipped_duplicates += 1
                continue
            target.write(bundle, target_name, compress_type=ZIP_STORED)
            total_bytes += bundle.stat().st_size
    return {
        "bundles": len(bundle_files),
        "skipped_duplicates": skipped_duplicates,
        "bundle_bytes": total_bytes,
        "apk_bytes": output.stat().st_size,
        "catalogs": dict(snapshot["catalog_remote_names"]),
    }


def apply_offline_overlay(base_apk: Path, overlay: Path, output: Path) -> dict:
    manifest = json.loads((Path(overlay) / "offline-manifest.json").read_text(encoding="utf-8"))
    original_hash = manifest["original"]["bundle_hash"]
    patched = manifest["patched"]
    bundle_hash = patched["bundle_hash"]
    data_name = patched["data_name"]
    replaced = {
        f"assets/PlayerAssets/{original_hash}.bundle",
        f"assets/PlayerAssets/data_{manifest['original']['data_hash']}.json",
    }
    with ZipFile(base_apk) as source, ZipFile(output, "w", allowZip64=True) as target:
        for info in source.infolist():
            if info.filename in replaced:
                continue
            if info.filename == "assets/PlayerAssets/versions.json":
                versions = json.loads(source.read(info))
                for category in versions.get("data", []):
                    if category.get("name") == "Data":
                        category["hash"] = patched["data_hash"]
                        category["size"] = int(patched["data_size"])
                target.writestr(copy.copy(info), json.dumps(versions, ensure_ascii=False, separators=(",", ":")).encode("utf-8"))
            else:
                target.writestr(copy.copy(info), source.read(info))
        target.write(
            Path(overlay) / "bundles" / f"{bundle_hash}.bundle",
            f"assets/PlayerAssets/{bundle_hash}.bundle",
            compress_type=ZIP_STORED,
        )
        target.write(
            Path(overlay) / "catalogs" / data_name,
            f"assets/PlayerAssets/{data_name}",
            compress_type=ZIP_STORED,
        )
    return {
        "bundle_hash": bundle_hash,
        "data_name": data_name,
        "data_hash": patched["data_hash"],
        "apk_bytes": output.stat().st_size,
    }


def align_resources_arsc_data(apk: Path) -> None:
    import os

    temporary = apk.with_name(apk.name + ".tmp")
    with ZipFile(apk) as source, ZipFile(temporary, "w", allowZip64=True) as target:
        for info in source.infolist():
            copied = copy.copy(info)
            if copied.filename == "resources.arsc":
                padding = (- (target.fp.tell() + 30 + len(copied.filename.encode("utf-8")))) % 4
                copied.extra = b"\x00" * padding
                copied.compress_type = ZIP_STORED
            target.writestr(copied, source.read(info))
    os.replace(temporary, apk)


def main() -> int:
    parser = argparse.ArgumentParser(description="将全部资源预置进 APK，保持原 CDN URL 不变")
    subparsers = parser.add_subparsers(dest="command", required=True)
    full = subparsers.add_parser("full")
    full.add_argument("base_apk", type=Path)
    full.add_argument("mirror", type=Path)
    full.add_argument("output", type=Path)
    overlay = subparsers.add_parser("overlay")
    overlay.add_argument("base_apk", type=Path)
    overlay.add_argument("overlay", type=Path)
    overlay.add_argument("output", type=Path)
    align = subparsers.add_parser("align")
    align.add_argument("apk", type=Path)
    args = parser.parse_args()
    if args.command == "full":
        report = package_full_offline(args.base_apk, args.mirror, args.output)
    elif args.command == "overlay":
        report = apply_offline_overlay(args.base_apk, args.overlay, args.output)
    else:
        align_resources_arsc_data(args.apk)
        report = {"resources_arsc_aligned": True}
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
