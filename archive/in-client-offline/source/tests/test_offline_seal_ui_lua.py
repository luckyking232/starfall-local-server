import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest

LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "outputs" / "game-source-134405"


@pytest.mark.parametrize("case", ["single", "race", "late", "selection", "subpage", "wear-view", "lifecycle",
                                  "breakthrough", "pending", "materials", "old-error", "closed-error", "cancelled",
                                  "old-success-reordered", "installation"])
def test_original_seal_window(case):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_seal_ui_test.lua"), str(ROOT), str(GAME), case],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_SEAL_UI_OK {case}" in result.stdout
