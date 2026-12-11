import shutil
import subprocess
from pathlib import Path

from tests.host_tools import SUPPORT, lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize(
    "case", ["rounds", "rewards", "boundaries", "rollback", "isolation", "ordinary-route", "install-retry"]
)
def test_original_mini2_historical_mode(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"historical-mini2-{case}", str(tmp_path)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"HISTORICAL_MINI2_OK {case}" in result.stdout


def convert_original_bytecode(names, output):
    frozen = ROOT / "outputs/game-code-134405"
    jar = SUPPORT / "unluac.jar"
    opmap = SUPPORT / "opmap"
    java = shutil.which("java")
    if not java or not jar.is_file() or not opmap.is_file() or any(
        not (frozen / f"{name}.lua").is_file() for name in names
    ):
        pytest.fail("缺少 134405 冻结字节码、Java、unluac 或星落 opcode 映射，先运行 prepare")

    def unluac(*args):
        result = subprocess.run([java, "-jar", str(jar), *map(str, args)], capture_output=True)
        assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
        return result.stdout

    for name in names:
        source = frozen / f"{name}.lua"
        asm = output / f"{name}.asm"
        program = unluac("--disassemble", "--opmap", opmap, source)
        # Keep all instructions and constants, selecting the standard Lua 5.4 opcode table.
        asm.write_bytes(b"\n".join(
            line for line in program.split(b"\n") if not line.startswith((b".op\t", b".op "))
        ))
        unluac("--assemble", "--output", output / source.name, asm)
    return output


@pytest.fixture(scope="module")
def original_mini2_bytecode(tmp_path_factory):
    names = (
        "Activity2MiniGameWindow", "Activity2_MiniGameController", "PhysicsScriptList", "PhysicsConst", "Create",
        "Body", "World", "Arbiter", "CollideManager", "Shape", "Circle", "Polygon",
        "Segment", "Rectangle",
    )
    return convert_original_bytecode(names, tmp_path_factory.mktemp("mini2-original-lua"))


@pytest.mark.parametrize("case", ["physics-replay", "physics-microsteps"])
def test_original_mini2_physics(case, original_mini2_bytecode, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"historical-mini2-{case}", str(tmp_path), str(original_mini2_bytecode)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"HISTORICAL_MINI2_OK {case}" in result.stdout
