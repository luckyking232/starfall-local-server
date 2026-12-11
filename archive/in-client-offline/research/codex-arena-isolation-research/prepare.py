"""Prepare only the named frozen modules and enum values for the local Lua probe."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
FROZEN = ROOT / "outputs/game-code-134405"
JAR = ROOT.parent / "server-exports/monster-defense-research-20261125/tools/unluac-java8.jar"
OPMAP = ROOT.parent / "XL/xl_updata_tool/tools/lua/opmap"
INITIAL = ("BattleUnit", "BattleAction", "BattleScene", "BattleControl", "BattleData",
           "BattleOperation", "BattleBurst", "BattleMgr")


def java(*args):
    return subprocess.run(["java", "-jar", JAR, *args], capture_output=True, check=True).stdout


def without_opmap(program):
    return b"\n".join(line for line in program.split(b"\n") if not line.startswith((b".op\t", b".op ")))


def normalized_lines(program):
    return [line for line in program.splitlines() if line.strip()]


def convert(name):
    if not re.fullmatch(r"[A-Za-z_][A-Za-z_0-9]*", name):
        raise ValueError(name)
    source = FROZEN / f"{name}.lua"
    asm = WORK / "bytecode" / f"{name}.asm"
    target = WORK / "bytecode" / f"{name}.lua"
    program = without_opmap(java("--disassemble", "--opmap", OPMAP, source))
    asm.write_bytes(program)
    java("--assemble", "--output", target, asm)
    result = without_opmap(java("--disassemble", target))
    assert normalized_lines(program) == normalized_lines(result), name
    asm.unlink()
    return name


def write_enum():
    data = (ROOT / "build/protocol-current.proto").read_text(encoding="utf-8-sig")
    text = re.sub(r"//[^\n]*|/\*.*?\*/", "", data, flags=re.S)
    rows = ["return {"]
    count = 0
    seen = set()
    for enum in re.finditer(r"\benum\s+(\w+)\s*\{([^{}]*)\}", text):
        name, body = enum.groups()
        if name in seen:
            continue
        seen.add(name)
        rows.append(f"  [\"{name}\"]={{")
        for key, value in re.findall(r"\b(\w+)\s*=\s*(-?\d+)\s*;", body):
            rows.append(f"    [\"{key}\"]={value},")
        rows.append("  },")
        count += 1
    rows.append("}")
    (WORK / "enum.lua").write_text("\n".join(rows) + "\n", newline="\n", encoding="utf-8")
    print(f"protocol enums={count}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("modules", nargs="*", default=INITIAL)
    args = parser.parse_args()
    (WORK / "bytecode").mkdir(exist_ok=True)
    write_enum()
    with ThreadPoolExecutor(max_workers=3) as pool:
        for name in pool.map(convert, args.modules):
            print("roundtrip", name)


if __name__ == "__main__":
    main()
