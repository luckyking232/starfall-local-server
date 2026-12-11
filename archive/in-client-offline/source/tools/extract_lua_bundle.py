from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath

from tools.lua_bundle import load_environment, script_from_value


def extract_text_assets(environment, output: Path, *, overwrite: bool = False) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    seen = {}
    written = 0
    skipped = 0
    normalized = 0
    total_bytes = 0
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") != "TextAsset":
            continue
        asset = asset_object.read()
        name = str(asset.m_Name)
        path = PurePosixPath(name)
        if not name or path.name != name or name in {".", ".."} or "\\" in name:
            raise ValueError(f"Lua 资产名称不安全：{name}")
        payload = script_from_value(asset.m_Script)
        if payload.startswith(b"\x1bLua\x00"):
            payload = payload[:4] + b"\x54" + payload[4:]
            normalized += 1
        digest = hashlib.sha256(payload).hexdigest()
        if name in seen:
            if seen[name] == digest:
                skipped += 1
                continue
            raise ValueError(f"Lua 资产重复且内容不同：{name}")
        seen[name] = digest
        target = output / name
        if target.is_file():
            existing = target.read_bytes()
            if existing == payload:
                skipped += 1
                continue
            if not overwrite:
                raise ValueError(f"Lua 资产与现有派生文件不同：{name}")
        temporary = target.with_name(target.name + ".tmp")
        temporary.write_bytes(payload)
        os.replace(temporary, target)
        written += 1
        total_bytes += len(payload)
    return {
        "written": written,
        "skipped": skipped,
        "normalized": normalized,
        "bytes": total_bytes,
        "unique_names": len(seen),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="提取 Lua 字节码并恢复标准版本字节，不做反编译")
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()
    environment = load_environment(args.input.read_bytes())
    report = extract_text_assets(environment, args.output, overwrite=args.overwrite)
    print(json.dumps(report, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
