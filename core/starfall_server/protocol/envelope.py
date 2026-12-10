from dataclasses import dataclass

from .codec import _decode_message, _encode_message, _validate_integer
from .schema import COMMANDS, MSG


_COMMAND_BY_NAME = {name: command for command, (name, _) in COMMANDS.items()}
_CRITICAL = frozenset({"head", "body", "cmd", "sequence", "retCode"})
_FIRST_RESPONSE_ID = 100000


@dataclass(frozen=True, slots=True)
class DecodedEnvelope:
    command: int
    sequence: int
    ret_code: int
    body: dict


class UnsupportedCommand(ValueError):
    """A valid envelope identifies a command outside the typed registry."""

    def __init__(self, command: int, sequence: int):
        super().__init__(f"unsupported command {command}")
        self.command = command
        self.sequence = sequence


def command_for_name(name: str) -> int:
    return _COMMAND_BY_NAME[name]


def _validate_command(command: int) -> None:
    _validate_integer("uint32", command)
    if command == 0:
        raise ValueError("command must be positive")


def encode_envelope(command: int, sequence: int, body: dict, ret_code: int = 0) -> bytes:
    _validate_command(command)
    _validate_integer("uint32", sequence)
    _validate_integer("int32", ret_code)
    if not isinstance(body, dict):
        raise ValueError("protobuf message must be a dict")

    spec = COMMANDS.get(command)
    if spec is not None:
        data = _encode_message(spec[1], body)
    elif command >= _FIRST_RESPONSE_ID and ret_code != 0 and not body:
        data = b""
    else:
        raise UnsupportedCommand(command, sequence)

    head = {"cmd": command}
    if sequence:
        head["sequence"] = sequence
    if ret_code:
        head["retCode"] = ret_code
    return _encode_message(MSG, {"head": head, "body": data})


def decode_envelope(command: int, payload: bytes) -> DecodedEnvelope:
    _validate_command(command)
    message = _decode_message(MSG, payload, critical=_CRITICAL)
    head = message.get("head", {})
    if "cmd" not in head:
        raise ValueError("protobuf head must include cmd")
    if head["cmd"] != command:
        raise ValueError("frame command does not match protobuf head cmd")

    sequence = head.get("sequence", 0)
    ret_code = head.get("retCode", 0)
    data = message.get("body", b"")
    spec = COMMANDS.get(command)
    if spec is not None:
        body = _decode_message(spec[1], data)
    elif command >= _FIRST_RESPONSE_ID and ret_code != 0 and not data:
        body = {}
    else:
        raise UnsupportedCommand(command, sequence)
    return DecodedEnvelope(command, sequence, ret_code, body)
