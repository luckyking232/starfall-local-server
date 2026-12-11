import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize(
    "case",
    [
        "window", "migration", "alias-read", "clean-local", "missing-clean", "empty-clean",
        "missing-story-dirty", "missing-data-dirty", "damaged-read", "damaged-delivery", "interleave",
        "ordered-removal", "boundaries", "ambiguous", "noop-replay", "receipt", "rollback",
    ],
)
def test_offline_music_preferences(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT), f"music-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_MUSIC_PREFERENCES_OK {case}" in result.stdout
