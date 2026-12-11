import hashlib
import json

from tools.account_archive import (
    ALLOWED_PLAN,
    CHAPTER_REQUESTS,
    EXTENDED_READ_PLAN,
    HOME_SCENE_REQUEST,
    ArchiveWriter,
    RequestSpec,
    WireMessage,
    frame,
    integer,
    main,
)


def _message(spec, ret_code):
    raw = frame(spec.response_command, b"", 2, ret_code=ret_code)
    return WireMessage(spec.response_command, 2, ret_code, b"", raw[8:])


def test_extended_plan_is_reviewed_and_bounded():
    assert len(EXTENDED_READ_PLAN) == 32
    assert set(EXTENDED_READ_PLAN) == set(ALLOWED_PLAN)
    assert all(item.name.startswith("Get") or item.name in {"HeartBeatReq", "ArenaGetAllReq"} for item in EXTENDED_READ_PLAN)
    commands = {
        "GetAllCardFashionReq": 1411,
        "GetAllShowFashionReq": 1410,
        "GetSelfDetailInfoReq": 1124,
        "GetGachaInfoReq": 10501,
        "GetShopInfoReq": 10201,
        "GetActorSignInReq": 1107,
        "GetFeatureScheduleReq": 1510,
        "GetManorInfoSimpleReq": 2106,
        "GetWorldBossAllInfoReq": 3002,
        "ArenaGetAllReq": 10101,
        "GetExpeditionInfoReq": 10701,
    }
    for name, command in commands.items():
        spec = next(item for item in EXTENDED_READ_PLAN if item.name == name)
        assert spec.command == command
        if name == "GetShopInfoReq":
            assert spec.body == b"\x0a\x03\x01\x02\x07"
        else:
            assert spec.body == b""
    assert [item.body for item in CHAPTER_REQUESTS] == [
        integer(1, 50000102),
        integer(1, 50000103),
        integer(1, 50000202),
    ]


def test_archive_distinguishes_same_rpc_name_by_request_body(tmp_path):
    main_scene = next(item for item in EXTENDED_READ_PLAN if item.name == "GetSceneInfoReq" and item.body == b"\x0a\x01\x01")
    writer = ArchiveWriter(tmp_path)
    writer.record(main_scene, _message(main_scene, 0))
    writer.record(HOME_SCENE_REQUEST, _message(HOME_SCENE_REQUEST, 6201))

    coverage = writer.finish((main_scene, HOME_SCENE_REQUEST))

    assert coverage["completed"] == ["GetSceneInfoReq"]
    assert coverage["failed"] == [{"request": "GetSceneInfoReq", "ret_code": 6201}]
    manifest = json.loads((tmp_path / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["responses"][0]["request_body_sha256"] == hashlib.sha256(main_scene.body).hexdigest()
    assert manifest["responses"][1]["request_body_sha256"] == hashlib.sha256(HOME_SCENE_REQUEST.body).hexdigest()


def test_extended_plan_cli_is_offline_and_explicit(capsys):
    assert main(["plan", "--extended"]) == 0
    report = json.loads(capsys.readouterr().out)
    assert report["online"] is False
    assert len(report["requests"]) == 32
    assert all("body_hex" in item for item in report["requests"])


def test_archive_reads_credentials_file_without_echoing_secrets(tmp_path, monkeypatch, capsys):
    credential_file = tmp_path / "credentials.json"
    credential_file.write_text(json.dumps({
        "token": "private-token",
        "openId": "private-open-id",
        "channel": "taptap",
        "deviceId": "private-device",
    }), encoding="utf-8")
    captured = {}

    def fake_run_online(**kwargs):
        captured.update(kwargs)
        return {"complete": True}

    monkeypatch.setattr("tools.account_archive.run_online", fake_run_online)
    assert main([
        "archive", "--credentials-file", str(credential_file),
        "--authorize-read-only", "--extended", "--output", str(tmp_path / "archive"),
    ]) == 0
    credentials = captured["credentials"]
    assert credentials.token == "private-token"
    assert credentials.open_id == "private-open-id"
    assert credentials.channel == "taptap"
    assert credentials.device_id == "private-device"
    assert captured["authorized"] is True
    assert "private" not in capsys.readouterr().out
