import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from tests.host_tools import SUPPORT, lua_path

import pytest


ROOT = Path(__file__).resolve().parents[1]
LUA = lua_path("LUA54")
JAR = SUPPORT / "unluac.jar"
OPMAP = SUPPORT / "opmap"
SNAPSHOT = ROOT / "resources/134405862109014364"
SCRIPT = ROOT / "tests/lua/offline_arena_solver_test.lua"


def run_lua(case, modules=None):
    command = [str(LUA), str(SCRIPT), str(ROOT), case]
    if modules is not None:
        command.append(str(modules))
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def test_arena_input_and_cancellation_boundary():
    assert "ARENA_SOLVER_BOUNDARY_OK" in run_lua("boundary")


def run_unluac(*args):
    command = ["java", "-jar", str(JAR), *map(str, args)]
    result = subprocess.run(command, capture_output=True)
    assert result.returncode == 0, result.stderr.decode(errors="replace")
    return result.stdout


def instructions(assembly):
    return [line for line in assembly.splitlines() if line.strip() and not line.startswith((b".op\t", b".op "))]


@pytest.fixture(scope="session")
def original_host_bytecode(tmp_path_factory):
    from tools.arena_runtime_assets import export_native_assets

    root = tmp_path_factory.mktemp("original-arena")
    native, _ = export_native_assets(SNAPSHOT, root / "native")
    work = root / "host"
    work.mkdir()

    def roundtrip(source):
        # The host disassembler understands the extra stock version byte. The
        # delivery tree above always retains the unmodified device TextAssets.
        normalized = work / (source.stem + ".normalized")
        assembly = work / (source.stem + ".asm")
        target = work / source.name
        payload = source.read_bytes()
        assert payload.startswith(b"\x1bLua\x00")
        normalized.write_bytes(payload[:4] + b"\x54" + payload[4:])
        before = instructions(run_unluac("--disassemble", "--opmap", OPMAP, normalized))
        assembly.write_bytes(b"\n".join(before) + b"\n")
        run_unluac("--assemble", "--output", target, assembly)
        assert instructions(run_unluac("--disassemble", target)) == before, source.name

    # The 4v4 plus modifier fixtures need these exact original split rows. The
    # native packaging tests check the complete set of official split assets.
    sources = [path for path in native.glob("*.lua") if not path.stem.startswith("BaseMonsterPart")
               or path.stem in {"BaseMonsterPart499", "BaseMonsterPart500", "BaseMonsterPart2999",
                                "BaseMonsterPart3000"}]
    with ThreadPoolExecutor(max_workers=4) as pool:
        tuple(pool.map(roundtrip, sorted(sources)))
    return work


def test_original_win_loss_batch_parity_and_int64(original_host_bytecode):
    assert "ARENA_SOLVER_REAL_OK win=1271 loss=1270 int64=exact" in run_lua("real", original_host_bytecode)


def test_original_failure_cancellation_and_frame_budget(original_host_bytecode):
    assert "ARENA_SOLVER_RECOVERY_OK" in run_lua("failure", original_host_bytecode)


def test_original_support_modifiers_and_sparse_building_config(original_host_bytecode):
    assert "ARENA_SOLVER_MODIFIERS_OK" in run_lua("modifiers", original_host_bytecode)


def test_original_summon_uid_collision_fails_without_changing_legal_fights(original_host_bytecode):
    assert "ARENA_SOLVER_UID_COLLISION_OK" in run_lua("uid-collision", original_host_bytecode)


def test_original_big_seal_config_is_checked_before_battle(original_host_bytecode):
    assert "ARENA_SOLVER_SEAL_VALIDATION_OK" in run_lua("seal-validation", original_host_bytecode)
