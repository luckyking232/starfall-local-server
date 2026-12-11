"""Stage unmodified, versioned arena TextAssets from the locked Android snapshot."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory

from tools.lua_bundle import _text_assets, load_environment, script_from_value
from tools.original_lua_bundle import ORIGINAL_BUNDLE_MD5, ORIGINAL_BUNDLE_SIZE


SNAPSHOT = 134405862109014364
LOGIC = "assets_lualogic.bundle"
CONFIG = "assets_luaconfig.bundle"
BUNDLES = {
    LOGIC: (ORIGINAL_BUNDLE_MD5, ORIGINAL_BUNDLE_SIZE),
    CONFIG: ("904ee34c766c4bfeb496b9ebe55a1571", 16902362),
}
MODULE_INDEX = Path(__file__).resolve().parents[1] / "patches/lua/OfflineArenaModules.lua"
MODULE_NAME = re.compile(r"[A-Za-z_][A-Za-z_0-9]*")
MONSTER_PART = re.compile(r"BaseMonsterPart[0-9]+\.lua")


def read_module_index(source: bytes | None = None) -> dict[str, str]:
    source_text = (MODULE_INDEX.read_bytes() if source is None else source).decode("utf-8")
    source_text = source_text.replace("\r\n", "\n").replace("\r", "\n")
    groups = re.fullmatch(
        r"-- [^\n]+\nreturn \{\n  logic = \[\[\n([^\]]+)\]\],\n"
        r"  config = \[\[\n([^\]]+)\]\],\n  monsterParts = \[\[\n([^\]]+)\]\],\n\}\n",
        source_text,
    )
    if not groups:
        raise ValueError("invalid arena module index layout")
    logic, config, split_indexes = (group.split() for group in groups.groups())
    if any(not re.fullmatch(r"0|[1-9][0-9]*", index) for index in split_indexes):
        raise ValueError("invalid arena monster split index")
    config.extend(f"BaseMonsterPart{index}" for index in split_indexes)
    modules = {}
    for bundle, names in ((LOGIC, logic), (CONFIG, config)):
        for name in names:
            asset_name = f"{name}.lua"
            if not MODULE_NAME.fullmatch(name) or asset_name in modules:
                raise ValueError(f"invalid or repeated arena module name {name!r}")
            modules[asset_name] = bundle
    return modules


def read_frozen_assets(snapshot_dir: Path, modules: dict[str, str]) -> dict[str, bytes]:
    descriptor = json.loads((snapshot_dir / "snapshot.json").read_bytes())
    if descriptor["timestamp"] != SNAPSHOT:
        raise ValueError(f"arena assets require frozen snapshot {SNAPSHOT}")
    found = {}
    for bundle_name, (digest, size) in BUNDLES.items():
        rows = [row for row in descriptor["bundles"] if row["name"] == bundle_name]
        if len(rows) != 1 or (rows[0]["hash"], rows[0]["size"]) != (digest, size):
            raise ValueError(f"arena bundle differs from the frozen index: {bundle_name}")
        bundle_path = snapshot_dir / "bundles" / f"{digest}.bundle"
        if not bundle_path.resolve().is_relative_to(snapshot_dir):
            raise ValueError(f"arena bundle escapes the frozen snapshot: {bundle_name}")
        data = bundle_path.read_bytes()
        if len(data) != size or hashlib.md5(data).hexdigest() != digest:
            raise ValueError(f"invalid frozen bundle bytes: {bundle_name}")
        for entry in _text_assets(load_environment(data)):
            asset = entry.read()
            name = asset.m_Name
            if bundle_name == CONFIG and name and MONSTER_PART.fullmatch(name) and name not in modules:
                raise ValueError(f"missing official monster split in arena index: {name}")
            if name not in modules:
                continue
            raw = script_from_value(asset.m_Script)
            if modules[name] != bundle_name or (name in found and found[name] != raw):
                raise ValueError(f"conflicting sources for arena asset {name}")
            if not raw.startswith(b"\x1bLua\x00"):
                raise ValueError(f"arena asset is not original Android bytecode: {name}")
            found[name] = raw
    missing = modules.keys() - found.keys()
    if missing:
        raise ValueError(f"missing arena assets: {', '.join(sorted(missing))}")
    return found


def verify_existing(destination: Path, contents: dict[str, bytes]) -> None:
    if destination.is_symlink() or not destination.is_dir():
        raise ValueError(f"different arena asset destination: {destination}")
    for path in destination.iterdir():
        if (path.name not in contents or path.is_symlink() or not path.is_file()
                or path.read_bytes() != contents[path.name]):
            raise ValueError(f"different arena asset already exists: {path}")
    missing = contents.keys() - {path.name for path in destination.iterdir()}
    if missing:
        raise ValueError(f"incomplete existing arena asset directory: {destination}")


def export_native_assets(
    snapshot_dir: Path, output_root: Path, *, modules: dict[str, str] | None = None
) -> tuple[Path, dict]:
    snapshot_dir = snapshot_dir.resolve()
    output_root = output_root.resolve()
    destination = output_root / str(SNAPSHOT)
    if destination.resolve().is_relative_to(snapshot_dir):
        raise ValueError("arena output cannot be inside the frozen snapshot")

    if modules is None:
        modules = read_module_index()
    assets = read_frozen_assets(snapshot_dir, modules)
    rows = []
    for name, raw in sorted(assets.items()):
        bundle = modules[name]
        digest, size = BUNDLES[bundle]
        rows.append({
            "name": name,
            "bundle": bundle,
            "bundleMd5": digest,
            "bundleBytes": size,
            "nativeBytes": len(raw),
            "nativeSha256": hashlib.sha256(raw).hexdigest(),
        })
    manifest = {
        "snapshot": SNAPSHOT,
        "source": "Official Android AssetBundle TextAsset.m_Script bytes",
        "moduleCount": len(rows),
        "nativeBytesTotal": sum(row["nativeBytes"] for row in rows),
        "modules": rows,
    }
    assets["provenance.json"] = (json.dumps(manifest, indent=2) + "\n").encode("utf-8")

    if destination.exists() or destination.is_symlink():
        verify_existing(destination, assets)
    else:
        output_root.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=output_root, prefix="arena-staging-") as temporary:
            staged = Path(temporary) / str(SNAPSHOT)
            staged.mkdir()
            for name, raw in assets.items():
                (staged / name).write_bytes(raw)
            try:
                staged.rename(destination)
            except OSError:
                if not destination.exists() and not destination.is_symlink():
                    raise
                verify_existing(destination, assets)
    return destination, manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    destination, manifest = export_native_assets(args.snapshot, args.output)
    print(f'{manifest["moduleCount"]} original TextAssets, {manifest["nativeBytesTotal"]} bytes, {destination}')
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
