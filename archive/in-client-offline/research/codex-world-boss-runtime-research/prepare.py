"""Stage official Lua bytes and independently verify the host opcode roundtrip."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import md5, sha256
import json
from pathlib import Path
import re
from subprocess import run
import sys
from tempfile import TemporaryDirectory

WORK = Path(__file__).resolve().parent
ROOT = WORK.parents[1]
SNAPSHOT_ID = "134405862109014364"
SNAPSHOT = ROOT / "resources" / SNAPSHOT_ID
NATIVE_CACHE = ROOT / "build/pytest-arena-solver-native" / SNAPSHOT_ID
HOST_CACHE = ROOT / "build/codex-arena-isolation-research/bytecode"
JAR = ROOT.parent / "server-exports/monster-defense-research-20261125/tools/unluac-java8.jar"
OPMAP = ROOT.parent / "XL/xl_updata_tool/tools/lua/opmap"
CHUNKS = WORK / "host"
RAW = WORK / "raw"
sys.path.insert(0, str(ROOT))
from tools.arena_runtime_assets import BUNDLES
from tools.lua_bundle import _text_assets, load_environment, script_from_value


def java(*args):
    completed = run(["java", "-jar", str(JAR), *map(str, args)], check=True, capture_output=True)
    return completed.stdout


def instructions(output):
    return [line for line in output.splitlines()
            if line.strip() and not line.startswith((b".op\t", b".op "))]


def extract(names):
    descriptor = json.loads((SNAPSHOT / "snapshot.json").read_bytes())
    assert descriptor["timestamp"] == int(SNAPSHOT_ID)
    entries = {}
    for bundle_name, (digest, size) in BUNDLES.items():
        rows = [row for row in descriptor["bundles"] if row["name"] == bundle_name]
        assert len(rows) == 1 and (rows[0]["hash"], rows[0]["size"]) == (digest, size)
        data = (SNAPSHOT / "bundles" / f"{digest}.bundle").read_bytes()
        assert len(data) == size and md5(data).hexdigest() == digest
        for entry in _text_assets(load_environment(data)):
            asset = entry.read()
            if asset.m_Name in names:
                assert asset.m_Name not in entries
                data = script_from_value(asset.m_Script)
                assert data.startswith(b"\x1bLua\x00")
                (RAW / asset.m_Name).write_bytes(data)
                entries[asset.m_Name] = digest
    assert names == entries.keys(), names - entries.keys()
    return entries


def convert(name, bundle=None):
    staged = RAW / name
    official = NATIVE_CACHE / name
    origin = staged if staged.is_file() else official
    binary = origin.read_bytes()
    assert binary.startswith(b"\x1bLua\x00"), name
    normalized = binary[:4] + b"\x54" + binary[4:]
    extracted = ROOT / "outputs/game-code-134405" / name
    assert not extracted.is_file() or extracted.read_bytes() == normalized, name
    target = CHUNKS / name
    with TemporaryDirectory(dir=WORK) as tmp:
        work = Path(tmp)
        norm_file = work / "normalized"
        norm_file.write_bytes(normalized)
        before = instructions(java("--disassemble", "--opmap", OPMAP, norm_file))
        candidate = HOST_CACHE / name
        if target.is_file():
            pass
        elif candidate.is_file():
            target.write_bytes(candidate.read_bytes())
        else:
            asm = work / "stock.asm"
            asm.write_bytes(b"\n".join(before) + b"\n")
            java("--assemble", "--output", target, asm)
        assert instructions(java("--disassemble", target)) == before, name
    return {
        "source": str(origin.relative_to(ROOT)),
        "bundleMd5": bundle,
        "rawBytes": len(binary),
        "rawSha256": sha256(binary).hexdigest(),
        "hostBytes": target.stat().st_size,
        "hostSha256": sha256(target.read_bytes()).hexdigest(),
    }


def main():
    args = sys.argv[1:]
    if args == ["--observed"]:
        args = (WORK / "required.txt").read_text().split()
    assert args and all(re.fullmatch(r"[A-Za-z_]\w*", arg) for arg in args)
    names = {f"{arg}.lua" for arg in args}
    CHUNKS.mkdir(exist_ok=True)
    RAW.mkdir(exist_ok=True)
    manifest = WORK / "modules.json"
    rows = json.loads(manifest.read_bytes()) if manifest.is_file() else {}
    missing = {name for name in names if not (NATIVE_CACHE / name).is_file() and not (RAW / name).is_file()}
    sources = extract(missing) if missing else {}
    with ThreadPoolExecutor(max_workers=5) as pool:
        names = sorted(names)
        evidence = pool.map(lambda name: convert(name, sources.get(name) or rows.get(name, {}).get("bundleMd5")), names)
        for name, evidence_row in zip(names, evidence):
            rows[name] = evidence_row
    manifest.write_text(json.dumps(rows, indent=2, sort_keys=True) + "\n")
    print(f"verified {len(names)} opcode roundtrips, {len(sources)} newly extracted official assets")


if __name__ == "__main__":
    main()
