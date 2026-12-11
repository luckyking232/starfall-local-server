from __future__ import annotations

import argparse
import hashlib
import json
import struct
import subprocess
from pathlib import Path

ORIGINAL_IL2CPP_SHA256 = "7747d6467aadba592209138c02b9be1206aa61a70cf8972a7b309b6ef6949d4b"
ORIGINAL_INSTRUCTIONS = {
    "player_data_path": (0x163469C, "472f95fe"),
    "updatable": (0x1634124, "7cc06950"),
    "lua_cache_query": (0x89B9C4, "b4d72194"),
}


def encode_bl(site: int, target: int) -> int:
    displacement = target - site
    if displacement % 4:
        raise ValueError("BL 地址必须四字节对齐（aligned）")
    if not -(1 << 27) <= displacement < (1 << 27):
        raise ValueError("BL 目标超出 ±128MB 范围（range）")
    return 0x94000000 | ((displacement >> 2) & 0x03FFFFFF)


def validate_original_library(path: Path) -> dict:
    path = Path(path)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if digest != ORIGINAL_IL2CPP_SHA256:
        raise ValueError(f"libil2cpp.so 版本不匹配：{digest}")
    instructions = {}
    with path.open("rb") as source:
        for name, (offset, expected) in ORIGINAL_INSTRUCTIONS.items():
            source.seek(offset)
            actual = source.read(4).hex()
            if actual != expected:
                raise ValueError(f"原指令不匹配 {name}@{offset:#x}: {actual}")
            instructions[name] = actual
    return {"sha256": digest, "instructions": instructions}


def build_native_library(source: Path, clang: Path, output: Path) -> Path:
    source = Path(source)
    clang = Path(clang)
    output = Path(output)
    if not source.is_file():
        raise ValueError(f"原生入口源码不存在：{source}")
    if not clang.is_file():
        raise ValueError(f"AArch64 编译器不存在：{clang}")
    output.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(clang),
        "--target=aarch64-linux-android",
        "-std=c11",
        "-O2",
        "-ffreestanding",
        "-fno-builtin",
        "-fno-stack-protector",
        "-fPIC",
        "-shared",
        "-nostdlib",
        "-fuse-ld=lld",
        "-Wl,-soname,liboffline.so",
        "-Wl,--no-undefined",
        "-Wl,--build-id=none",
        "-o", str(output),
        str(source),
    ], check=True)
    return output


def main() -> int:
    parser = argparse.ArgumentParser(description="星落离线运行时补丁的构建与原库校验")
    subparsers = parser.add_subparsers(dest="command", required=True)
    validate = subparsers.add_parser("validate")
    validate.add_argument("library", type=Path)
    native = subparsers.add_parser("native")
    native.add_argument("source", type=Path)
    native.add_argument("clang", type=Path)
    native.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.command == "validate":
        report = validate_original_library(args.library)
    else:
        output = build_native_library(args.source, args.clang, args.output)
        report = {"library": str(output), "bytes": output.stat().st_size}
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
