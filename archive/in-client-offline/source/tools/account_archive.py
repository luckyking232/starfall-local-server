from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import socket
import ssl
import struct
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

AUTH_LOGIN_URL = "https://elpis-accverify.haoplay.com.cn/v1/account/login"


class GameWireError(Exception):
    def __init__(self, code: str):
        self.code = code
        super().__init__(code)


class AuthorizationRequired(GameWireError):
    def __init__(self):
        super().__init__("READ_ONLY_AUTHORIZATION_REQUIRED")


@dataclass(frozen=True, repr=False)
class Credentials:
    token: str
    open_id: str
    channel: str
    device_id: str
    game_channel: str = "haoplay_cn"


@dataclass(frozen=True)
class RequestSpec:
    name: str
    command: int
    body: bytes = b""

    @property
    def response_command(self) -> int:
        return self.command + 100000

    @property
    def response_name(self) -> str:
        return self.name[:-3] + "Rsp" if self.name.endswith("Req") else self.name + "Rsp"


@dataclass(frozen=True)
class WireMessage:
    command: int
    sequence: int
    ret_code: int
    body: bytes
    raw_message: bytes


ENTER_GAME = RequestSpec("EnterGameReq", 1002)
HOME_PLAN = (
    RequestSpec("GetItemsReq", 1301),
    RequestSpec("GetAllCardsReq", 1401),
    RequestSpec("GetAllCardFashionReq", 1411),
    RequestSpec("GetAllBadgesReq", 1701),
    RequestSpec("GetCardAllTeamReq", 1406),
    RequestSpec("GetStoryListReq", 1114),
    RequestSpec("GetSceneInfoReq", 1501, b"\x0a\x01\x01"),
    RequestSpec("GetChapterStageReq", 1502, b"\x08\xe5\xe1\xeb\x17"),
    RequestSpec("GetLimitChallengeInfoReq", 18001),
    RequestSpec("GetGuideProgressReq", 1119),
    RequestSpec("HeartBeatReq", 1105),
    RequestSpec("GetCardClickedStoryEventsReq", 1413),
    RequestSpec("GetAllFinishedPlotsReq", 1123),
    RequestSpec("GetCommonTaskInfoReq", 11001),
    RequestSpec("GetSupplyInfoReq", 13001),
    RequestSpec("GetActivityAllReq", 10801),
    RequestSpec("GetStoryMonsterListReq", 1310),
    RequestSpec("GetSealWearInfoReq", 2401),
)
HOME_SCENE_REQUEST = RequestSpec("GetSceneInfoReq", 1501, b"\x0a\x02\x02\x01")
CHAPTER_REQUESTS = (
    RequestSpec("GetChapterStageReq", 1502, b"\x08\xe6\xe1\xeb\x17"),
    RequestSpec("GetChapterStageReq", 1502, b"\x08\xe7\xe1\xeb\x17"),
    RequestSpec("GetChapterStageReq", 1502, b"\x08\xca\xe2\xeb\x17"),
)
EXTRA_READ_REQUESTS = (
    RequestSpec("GetAllShowFashionReq", 1410),
    RequestSpec("GetSelfDetailInfoReq", 1124),
    RequestSpec("GetGachaInfoReq", 10501),
    RequestSpec("GetShopInfoReq", 10201, b"\x0a\x03\x01\x02\x07"),
    RequestSpec("GetActorSignInReq", 1107),
    RequestSpec("GetFeatureScheduleReq", 1510),
    RequestSpec("GetManorInfoSimpleReq", 2106),
    RequestSpec("GetWorldBossAllInfoReq", 3002),
    RequestSpec("ArenaGetAllReq", 10101),
    RequestSpec("GetExpeditionInfoReq", 10701),
)
EXTENDED_READ_PLAN = HOME_PLAN + (HOME_SCENE_REQUEST, *CHAPTER_REQUESTS, *EXTRA_READ_REQUESTS)
ALLOWED_PLAN = EXTENDED_READ_PLAN


def varint(value: int) -> bytes:
    value &= (1 << 64) - 1
    result = bytearray()
    while value > 127:
        result.append((value & 127) | 128)
        value >>= 7
    result.append(value)
    return bytes(result)


def integer(number: int, value: int) -> bytes:
    return varint(number << 3) + varint(value)


def blob(number: int, value: bytes) -> bytes:
    return varint((number << 3) | 2) + varint(len(value)) + value


def fields(data: bytes) -> list[tuple[int, int, int | bytes]]:
    offset = 0
    result = []

    def read_varint():
        nonlocal offset
        value = 0
        for shift in range(0, 70, 7):
            if offset >= len(data):
                raise GameWireError("TRUNCATED_PROTOBUF")
            byte = data[offset]
            offset += 1
            value |= (byte & 127) << shift
            if not byte & 128:
                return value
        raise GameWireError("INVALID_PROTOBUF")

    while offset < len(data):
        tag = read_varint()
        number, wire = tag >> 3, tag & 7
        if not number:
            raise GameWireError("INVALID_PROTOBUF")
        if wire == 0:
            value = read_varint()
        elif wire in (1, 2, 5):
            length = read_varint() if wire == 2 else {1: 8, 5: 4}[wire]
            if length > len(data) - offset:
                raise GameWireError("TRUNCATED_PROTOBUF")
            value = data[offset:offset + length]
            offset += length
        else:
            raise GameWireError("UNSUPPORTED_PROTOBUF_WIRE")
        result.append((number, wire, value))
    return result


def numeric(data: bytes) -> dict[int, int]:
    return {number: value for number, wire, value in fields(data) if wire == 0}


def signed(value: int) -> int:
    value &= 0xFFFFFFFF
    return value - 0x100000000 if value & 0x80000000 else value


def frame(command: int, body: bytes, sequence: int, ret_code: int = 0) -> bytes:
    head = integer(1, command) + integer(3, sequence)
    if ret_code:
        head += integer(4, ret_code)
    message = blob(1, head) + blob(2, body)
    if len(message) > 65535:
        raise GameWireError("REQUEST_TOO_LARGE")
    return struct.pack("!HHHH", 0, len(message), 0, command & 65535) + message


def enter_frame(credentials: Credentials) -> bytes:
    body = b"".join((
        blob(1, credentials.token.encode()),
        blob(3, credentials.device_id.encode()),
        blob(4, getattr(credentials, "game_channel", "haoplay_cn").encode()),
        integer(5, 1),
        integer(6, 1),
        blob(7, credentials.open_id.encode()),
    ))
    return frame(ENTER_GAME.command, body, 1)


def _exact(sock, length: int) -> bytes:
    result = bytearray()
    while len(result) < length:
        part = sock.recv(length - len(result))
        if not part:
            raise GameWireError("CONNECTION_CLOSED")
        result.extend(part)
    return bytes(result)


def read_frame(sock, *, expected: int, sequence: int) -> WireMessage:
    for _ in range(128):
        magic, length, _, wire_command = struct.unpack("!HHHH", _exact(sock, 8))
        if magic != 0 or not length:
            raise GameWireError("INVALID_FRAME")
        raw_message = _exact(sock, length)
        message_fields = fields(raw_message)
        heads = [value for number, wire, value in message_fields if number == 1 and wire == 2]
        bodies = [value for number, wire, value in message_fields if number == 2 and wire == 2]
        if len(heads) != 1 or len(bodies) > 1:
            raise GameWireError("INVALID_FRAME")
        head = numeric(heads[0])
        command = head.get(1)
        if command is None or wire_command != (command & 65535):
            raise GameWireError("INVALID_FRAME")
        actual_sequence = head.get(3)
        if command == expected or actual_sequence == sequence:
            if command != expected or actual_sequence != sequence:
                raise GameWireError("RESPONSE_MISMATCH")
            return WireMessage(
                command=command,
                sequence=actual_sequence,
                ret_code=signed(head.get(4, 0)),
                body=bodies[0] if bodies else b"",
                raw_message=raw_message,
            )
    raise GameWireError("RESPONSE_LIMIT")


def _authenticate(credentials: Credentials) -> tuple[str, int]:
    payload = {
        "openId": credentials.open_id,
        "token": credentials.token,
        "platform": 1,
        "channel": credentials.channel,
        "buildVersion": "",
        "authRemote": True,
    }
    request = urllib.request.Request(
        AUTH_LOGIN_URL,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    opener = urllib.request.build_opener(
        urllib.request.ProxyHandler({}),
        urllib.request.HTTPSHandler(context=ssl.create_default_context()),
    )
    try:
        with opener.open(request, timeout=15) as response:
            raw = response.read(65537)
    except (OSError, urllib.error.URLError):
        raise GameWireError("AUTH_NETWORK_ERROR") from None
    if len(raw) > 65536:
        raise GameWireError("AUTH_RESPONSE_TOO_LARGE")
    try:
        result = json.loads(raw)
        data = result["data"]
        if result["retCode"] != 0:
            raise GameWireError("AUTH_REJECTED")
        if data.get("maintainState") == 1:
            raise GameWireError("SERVER_MAINTENANCE")
        for address in data.get("addresses", []):
            host, separator, port_text = address.rpartition(":")
            if separator and port_text == "8801" and re.fullmatch(r"[A-Za-z0-9.-]+\.haoplay\.com\.cn", host):
                return host, 8801
    except GameWireError:
        raise
    except (ValueError, TypeError, KeyError, UnicodeError):
        raise GameWireError("INVALID_AUTH_RESPONSE") from None
    raise GameWireError("NO_ALLOWED_GATEWAY")


class ArchiveGateway:
    def __init__(self, credentials: Credentials, *, request_delay: float = 1.0, max_requests: int = 64):
        self._credentials = credentials
        self._request_delay = request_delay
        self._max_requests = max_requests
        self._socket = None
        self._sequence = 1
        self._requests_used = 0
        self._last_sent = 0.0
        self.enter_response = None

    def __enter__(self):
        host, port = _authenticate(self._credentials)
        self._socket = socket.create_connection((host, port), timeout=15)
        self._socket.settimeout(20)
        self._socket.sendall(enter_frame(self._credentials))
        self.enter_response = read_frame(self._socket, expected=ENTER_GAME.response_command, sequence=1)
        if self.enter_response.ret_code != 0:
            raise GameWireError("ENTER_REJECTED")
        if numeric(self.enter_response.body).get(1, 0) != 1:
            raise GameWireError("ACTOR_NOT_FOUND")
        self._credentials = None
        self._last_sent = time.monotonic()
        return self

    def __exit__(self, exc_type, exc_value, traceback):
        self._credentials = None
        if self._socket is not None:
            self._socket.close()
            self._socket = None
        return False

    def request(self, spec: RequestSpec) -> WireMessage:
        if spec not in ALLOWED_PLAN:
            raise GameWireError("RPC_NOT_ALLOWED")
        if self._socket is None:
            raise GameWireError("SESSION_CLOSED")
        if self._requests_used >= self._max_requests:
            raise GameWireError("REQUEST_LIMIT")
        wait = max(0.0, self._last_sent + self._request_delay - time.monotonic())
        if wait:
            time.sleep(wait)
        sequence = self._sequence + 1
        self._socket.sendall(frame(spec.command, spec.body, sequence))
        self._sequence = sequence
        self._requests_used += 1
        self._last_sent = time.monotonic()
        return read_frame(self._socket, expected=spec.response_command, sequence=sequence)


def _sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def _atomic_write(path: Path, payload: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_bytes(payload)
    os.replace(temporary, path)


def _write_json(path: Path, value: object) -> None:
    _atomic_write(path, (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode())


class ArchiveWriter:
    def __init__(self, root: Path, *, resource_version: str | None = None):
        self.root = Path(root)
        self.root.mkdir(parents=True, exist_ok=True)
        self.manifest = {
            "schema_version": 1,
            "created_at": datetime.now(timezone.utc).isoformat(),
            "resource_version": resource_version,
            "responses": [],
        }

    def record(self, spec: RequestSpec, message: WireMessage) -> None:
        if message.command != spec.response_command:
            raise GameWireError("RESPONSE_MISMATCH")
        stem = f"{message.sequence:04d}_{spec.name}"
        body_file = f"responses/{stem}.body.pb"
        message_file = f"responses/{stem}.msg.pb"
        _atomic_write(self.root / body_file, message.body)
        _atomic_write(self.root / message_file, message.raw_message)
        self.manifest["responses"].append({
            "request": spec.name,
            "response": spec.response_name,
            "request_command": spec.command,
            "response_command": message.command,
            "request_body_sha256": _sha256(spec.body),
            "sequence": message.sequence,
            "ret_code": message.ret_code,
            "body_file": body_file,
            "body_bytes": len(message.body),
            "body_sha256": _sha256(message.body),
            "message_file": message_file,
            "message_bytes": len(message.raw_message),
            "message_sha256": _sha256(message.raw_message),
        })
        _write_json(self.root / "manifest.json", self.manifest)

    def finish(self, plan) -> dict:
        plan = tuple(plan)
        recorded = {
            (entry["request"], entry["request_body_sha256"]): entry
            for entry in self.manifest["responses"]
        }
        completed = []
        failed = []
        missing = []
        for spec in plan:
            entry = recorded.get((spec.name, _sha256(spec.body)))
            if entry is None:
                missing.append(spec.name)
            elif entry["ret_code"] == 0:
                completed.append(spec.name)
            else:
                failed.append({"request": spec.name, "ret_code": entry["ret_code"]})
        coverage = {
            "schema_version": 1,
            "planned": [spec.name for spec in plan],
            "completed": completed,
            "failed": failed,
            "missing": missing,
            "complete": not failed and not missing,
        }
        _write_json(self.root / "coverage.json", coverage)
        return coverage


def run_archive(gateway, plan, writer: ArchiveWriter) -> dict:
    plan = tuple(plan)
    if any(spec not in ALLOWED_PLAN for spec in plan):
        raise GameWireError("RPC_NOT_ALLOWED")
    writer.record(ENTER_GAME, gateway.enter_response)
    for spec in plan:
        writer.record(spec, gateway.request(spec))
    coverage = writer.finish((ENTER_GAME, *plan))
    return {
        **coverage,
        "completed_count": len(coverage["completed"]),
        "completed": len(coverage["completed"]),
    }


def verify_archive(root: Path) -> dict:
    root = Path(root)
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    verified = 0
    invalid = 0
    missing = 0
    errors = []
    for entry in manifest.get("responses", []):
        entry_valid = True
        for kind in ("body", "message"):
            relative = entry[f"{kind}_file"]
            path = root / relative
            if not path.is_file():
                missing += 1
                errors.append({"file": relative, "status": "missing"})
                entry_valid = False
                continue
            payload = path.read_bytes()
            if len(payload) != entry[f"{kind}_bytes"] or _sha256(payload) != entry[f"{kind}_sha256"]:
                invalid += 1
                errors.append({"file": relative, "status": "invalid"})
                entry_valid = False
        if entry_valid:
            verified += 1
    coverage_path = root / "coverage.json"
    coverage = json.loads(coverage_path.read_text(encoding="utf-8")) if coverage_path.is_file() else None
    complete = bool(coverage and coverage.get("complete")) and not invalid and not missing
    return {
        "total": len(manifest.get("responses", [])),
        "verified": verified,
        "invalid": invalid,
        "missing": missing,
        "coverage_complete": bool(coverage and coverage.get("complete")),
        "complete": complete,
        "errors": errors,
    }


def run_online(
    *,
    credentials: Credentials,
    plan,
    output: Path,
    authorized: bool,
    resource_version: str | None = None,
) -> dict:
    if not authorized:
        raise AuthorizationRequired()
    writer = ArchiveWriter(output, resource_version=resource_version)
    with ArchiveGateway(credentials) as gateway:
        return run_archive(gateway, plan, writer)


def _credentials_from_file(path: Path) -> Credentials:
    with path.open("rb") as handle:
        raw = handle.read(65537)
    if len(raw) > 65536:
        raise GameWireError("INPUT_TOO_LARGE")
    try:
        raw = raw.decode("utf-8")
    except UnicodeError:
        raise GameWireError("INVALID_CREDENTIAL_INPUT") from None
    return _credentials_from_json(raw)


def _credentials_from_json(raw: str) -> Credentials:
    if len(raw) > 65536:
        raise GameWireError("INPUT_TOO_LARGE")
    try:
        value = json.loads(raw)
        return Credentials(
            token=str(value["token"]),
            open_id=str(value["openId"]),
            channel=str(value["channel"]),
            device_id=str(value["deviceId"]),
            game_channel=str(value.get("gameChannel", "haoplay_cn")),
        )
    except (ValueError, TypeError, KeyError):
        raise GameWireError("INVALID_CREDENTIAL_INPUT") from None


def _credentials_from_stdin() -> Credentials:
    return _credentials_from_json(sys.stdin.read(65537))


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="《星落》本人账号只读归档")
    subparsers = parser.add_subparsers(dest="command", required=True)
    plan_parser = subparsers.add_parser("plan")
    plan_parser.add_argument("--extended", action="store_true")
    verify_parser = subparsers.add_parser("verify")
    verify_parser.add_argument("root", type=Path)
    archive_parser = subparsers.add_parser("archive")
    archive_parser.add_argument("--output", type=Path, required=True)
    archive_parser.add_argument("--resource-version")
    archive_parser.add_argument("--authorize-read-only", action="store_true")
    archive_parser.add_argument("--extended", action="store_true")
    archive_parser.add_argument("--credentials-file", type=Path)
    args = parser.parse_args(argv)
    if args.command == "plan":
        plan = EXTENDED_READ_PLAN if args.extended else HOME_PLAN
        print(json.dumps({
            "online": False,
            "requests": [{
                "name": spec.name,
                "command": spec.command,
                "response_command": spec.response_command,
                "body_hex": spec.body.hex(),
            } for spec in plan],
        }, ensure_ascii=False, indent=2))
        return 0
    if args.command == "verify":
        report = verify_archive(args.root)
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 0 if report["complete"] else 1
    try:
        credentials = _credentials_from_file(args.credentials_file) if args.credentials_file else _credentials_from_stdin()
        report = run_online(
            credentials=credentials,
            plan=EXTENDED_READ_PLAN if args.extended else HOME_PLAN,
            output=args.output,
            authorized=args.authorize_read_only,
            resource_version=args.resource_version,
        )
    except GameWireError as error:
        print(json.dumps({"complete": False, "error": error.code}, ensure_ascii=False))
        return 2
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
