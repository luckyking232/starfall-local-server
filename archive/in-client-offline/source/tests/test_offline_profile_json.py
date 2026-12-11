import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


def test_original_json_sparse_maps_round_trip_without_array_expansion():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_profile_json_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=10,
    )
    assert "OFFLINE_PROFILE_JSON_OK" in result.stdout
