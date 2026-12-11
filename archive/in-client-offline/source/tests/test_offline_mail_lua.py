import json
import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "outputs" / "game-source-134405"


def test_offline_mail_flow():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_mail_test.lua"), str(ROOT), str(GAME)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_MAIL_LUA_OK" in result.stdout


def test_local_mail_config_and_loader():
    config = json.loads((ROOT / "profiles" / "local-mail.json").read_text(encoding="utf-8"))
    assert config["version"] == 1
    assert "本地" in config["title"]
    assert "非充值" in config["content"]
    assert config["items"] == [
        {"itemId": 21000002, "count": 120},
        {"itemId": 21100001, "count": 10},
    ]
    loader = (ROOT / "patches" / "offline.lua").read_text(encoding="utf-8")
    assert "  OfflineMail = true,\n" in loader
