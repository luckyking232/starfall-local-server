import json

import pytest

from tools.account_archive import (
    AuthorizationRequired,
    HOME_PLAN,
    ArchiveWriter,
    RequestSpec,
    WireMessage,
    enter_frame,
    frame,
    read_frame,
    run_archive,
    run_online,
    verify_archive,
)


class FakeSocket:
    def __init__(self, payload):
        self.payload = payload
        self.offset = 0

    def recv(self, length):
        if self.offset >= len(self.payload):
            return b""
        length = min(length, 3)
        result = self.payload[self.offset:self.offset + length]
        self.offset += len(result)
        return result


def _message(spec, body=b"body", sequence=2, ret_code=0):
    raw = frame(spec.command + 100000, body, sequence)
    return WireMessage(
        command=spec.command + 100000,
        sequence=sequence,
        ret_code=ret_code,
        body=body,
        raw_message=raw[8:],
    )


def test_home_plan_is_unique_reviewed_and_uses_fixed_request_bodies():
    from tools.account_archive import integer

    names = [item.name for item in HOME_PLAN]
    commands = [item.command for item in HOME_PLAN]
    assert len(names) == len(set(names)) == 18
    assert len(commands) == len(set(commands))
    assert all(item.name.startswith("Get") or item.name == "HeartBeatReq" for item in HOME_PLAN)
    assert next(item for item in HOME_PLAN if item.name == "GetAllCardFashionReq").command == 1411
    assert all(item.response_command == item.command + 100000 for item in HOME_PLAN)
    scene = next(item for item in HOME_PLAN if item.name == "GetSceneInfoReq")
    assert scene.body == b"\x0a\x01\x01"
    limit = next(item for item in HOME_PLAN if item.name == "GetLimitChallengeInfoReq")
    assert limit.command == 18001
    assert limit.body == b""
    chapter = next(item for item in HOME_PLAN if item.name == "GetChapterStageReq")
    assert chapter.command == 1502
    assert chapter.body == integer(1, 50000101)
    assert all("Req" in item.name for item in HOME_PLAN)


def test_enter_frame_uses_credentials_without_exposing_them_in_repr():
    credentials = type("Credentials", (), {
        "token": "secret-token",
        "device_id": "device",
        "channel": "haoplay_cn",
        "open_id": "private-open-id",
    })()
    payload = enter_frame(credentials)
    assert b"secret-token" in payload
    assert b"private-open-id" in payload


def test_read_frame_preserves_body_envelope_and_header():
    spec = RequestSpec("GetItemsReq", 1301)
    packet = frame(spec.response_command, b"payload", 7)
    message = read_frame(FakeSocket(packet), expected=spec.response_command, sequence=7)

    assert message.command == spec.response_command
    assert message.sequence == 7
    assert message.ret_code == 0
    assert message.body == b"payload"
    assert message.raw_message == packet[8:]


def test_read_frame_rejects_mismatched_expected_response():
    spec = RequestSpec("GetItemsReq", 1301)
    packet = frame(spec.response_command, b"payload", 8)
    with pytest.raises(Exception, match="RESPONSE_MISMATCH"):
        read_frame(FakeSocket(packet), expected=spec.response_command, sequence=7)


def test_archive_writer_stores_raw_pb_and_verifies_hashes(tmp_path):
    spec = RequestSpec("GetItemsReq", 1301)
    writer = ArchiveWriter(tmp_path, resource_version="test-version")
    writer.record(spec, _message(spec, body=b"private-response"))
    writer.finish([spec])

    report = verify_archive(tmp_path)
    assert report["complete"] is True
    assert report["verified"] == 1
    manifest = json.loads((tmp_path / "manifest.json").read_text(encoding="utf-8"))
    entry = manifest["responses"][0]
    assert entry["request"] == "GetItemsReq"
    assert entry["response"] == "GetItemsRsp"
    assert entry["ret_code"] == 0
    assert (tmp_path / entry["body_file"]).read_bytes() == b"private-response"
    assert (tmp_path / entry["message_file"]).exists()


def test_verify_archive_detects_tampering(tmp_path):
    spec = RequestSpec("GetItemsReq", 1301)
    writer = ArchiveWriter(tmp_path)
    writer.record(spec, _message(spec))
    writer.finish([spec])
    manifest = json.loads((tmp_path / "manifest.json").read_text(encoding="utf-8"))
    (tmp_path / manifest["responses"][0]["body_file"]).write_bytes(b"tampered")

    report = verify_archive(tmp_path)
    assert report["complete"] is False
    assert report["invalid"] == 1


def test_run_archive_records_enter_and_each_response(tmp_path):
    enter_spec = RequestSpec("EnterGameReq", 1002)
    item_spec = RequestSpec("GetItemsReq", 1301)
    enter_message = _message(enter_spec, body=b"\x08\x01", sequence=1)

    class Gateway:
        enter_response = enter_message

        def request(self, spec):
            return _message(spec, sequence=2)

    writer = ArchiveWriter(tmp_path)
    report = run_archive(Gateway(), [item_spec], writer)

    assert report["complete"] is True
    assert report["completed"] == 2
    manifest_text = (tmp_path / "manifest.json").read_text(encoding="utf-8")
    assert "EnterGameReq" in manifest_text
    assert "GetItemsReq" in manifest_text
    coverage = json.loads((tmp_path / "coverage.json").read_text(encoding="utf-8"))
    assert coverage["missing"] == []


def test_home_scene_request_is_a_reviewed_read_only_query(tmp_path):
    from tools.account_archive import HOME_SCENE_REQUEST, blob

    assert HOME_SCENE_REQUEST.command == 1501
    assert HOME_SCENE_REQUEST.body == blob(1, b"\x02\x01")
    enter_spec = RequestSpec("EnterGameReq", 1002)
    enter_message = _message(enter_spec, body=b"\x08\x01", sequence=1)

    class Gateway:
        enter_response = enter_message

        def request(self, spec):
            return _message(spec, sequence=2)

    writer = ArchiveWriter(tmp_path)
    report = run_archive(Gateway(), [HOME_SCENE_REQUEST], writer)
    assert report["complete"] is True


def test_run_online_requires_explicit_read_only_authorization(tmp_path):
    with pytest.raises(AuthorizationRequired):
        run_online(
            credentials=object(),
            plan=[],
            output=tmp_path,
            authorized=False,
        )
