"""Extract the device ABI closure from official TextAssets without header conversion."""

from hashlib import md5, sha256
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
SNAPSHOT = ROOT / "resources/134405862109014364"
HOST_MODULES = ROOT / "outputs/game-code-134405"
BUNDLES = {"assets_lualogic.bundle", "assets_luaconfig.bundle"}
OUTPUT = WORK / "native-raw-closure"

sys.path.insert(0, str(ROOT))
from tools.lua_bundle import load_environment, script_from_value


def read_expected():
    expected = {}
    manifest = WORK / "observed-raw-modules.sha256.txt"
    for line in manifest.read_text(encoding="utf-8").splitlines():
        digest, size, name = line.split()
        if not re.fullmatch(r"[A-Za-z_][A-Za-z_0-9]*\.lua", name) or name in expected:
            raise ValueError(f"Invalid or repeated module in host manifest: {name}")
        expected[name] = (digest, int(size))
    if len(expected) != 66:
        raise ValueError(f"Observed closure should contain 66 modules: {len(expected)}")
    return expected


def read_text_assets(expected):
    snapshot = json.loads((SNAPSHOT / "snapshot.json").read_text(encoding="utf-8"))
    tables = [row for row in snapshot["bundles"] if row["name"] in BUNDLES]
    if len(tables) != len(BUNDLES) or {row["name"] for row in tables} != BUNDLES:
        raise ValueError("Official snapshot does not list each expected bundle once")

    found = {}
    for row in tables:
        path = SNAPSHOT / "bundles" / f'{row["hash"]}.bundle'
        data = path.read_bytes()
        if len(data) != row["size"] or md5(data).hexdigest() != row["hash"]:
            raise ValueError(f"Frozen bundle bytes disagree with its manifest: {path.name}")
        environment = load_environment(data)
        for obj in environment.objects:
            if obj.type.name != "TextAsset":
                continue
            asset = obj.read()
            name = asset.m_Name
            if name not in expected:
                continue
            raw = script_from_value(asset.m_Script)
            if name in found:
                raise ValueError(f"TextAsset is present more than once: {name}")
            found[name] = raw, row
    missing = expected.keys() - found.keys()
    if missing:
        raise ValueError(f"Missing official TextAssets: {', '.join(sorted(missing))}")
    return found


def save(expected, assets):
    rows = []
    for name, (raw, bundle) in sorted(assets.items()):
        host_hash, host_size = expected[name]
        host = (HOST_MODULES / name).read_bytes()
        if len(host) != host_size or sha256(host).hexdigest() != host_hash:
            raise ValueError(f"Host-normalized module moved or changed: {name}")
        if not raw.startswith(b"\x1bLua\x00") or host != raw[:4] + b"\x54" + raw[4:]:
            raise ValueError(f"Unexpected relationship of native to host data: {name}")
        rows.append({
            "name": name,
            "bundle": bundle["name"],
            "bundleMd5": bundle["hash"],
            "bundleBytes": bundle["size"],
            "nativeBytes": len(raw),
            "nativeSha256": sha256(raw).hexdigest(),
            "nativeHeader": raw[:16].hex(),
            "normalizedHostBytes": host_size,
            "normalizedHostSha256": host_hash,
        })

    OUTPUT.mkdir(exist_ok=True)
    for row in rows:
        name = row["name"]
        raw, _ = assets[name]
        path = OUTPUT / name
        path.write_bytes(raw)
        if sha256(path.read_bytes()).hexdigest() != row["nativeSha256"]:
            raise ValueError(f"Copied bytes changed: {name}")

    report = {
        "snapshot": SNAPSHOT.name,
        "source": "Official AssetBundle TextAsset.m_Script bytes; no header normalization",
        "moduleCount": len(rows),
        "nativeBytesTotal": sum(row["nativeBytes"] for row in rows),
        "normalizedHostBytesTotal": sum(row["normalizedHostBytes"] for row in rows),
        "modules": rows,
    }
    (OUTPUT / "provenance.json").write_text(json.dumps(report, indent=2) + "\n",
                                             encoding="utf-8", newline="\n")
    print(f'{report["moduleCount"]} native TextAssets / {report["nativeBytesTotal"]} bytes')


if __name__ == "__main__":
    expected = read_expected()
    save(expected, read_text_assets(expected))
