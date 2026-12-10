"""Bounded protobuf wire inspection without a message schema."""

from collections.abc import Iterator
from dataclasses import dataclass

from .frame import MAX_BODY_SIZE


VARINT = 0
FIXED64 = 1
LENGTH_DELIMITED = 2
START_GROUP = 3
END_GROUP = 4
FIXED32 = 5
_MAX_FIELD_NUMBER = (1 << 29) - 1
_MAX_GROUP_DEPTH = 32


@dataclass(frozen=True, slots=True)
class WireField:
    number: int
    wire_type: int
    value: int | bytes


def inspect_fields(payload: bytes) -> tuple[WireField, ...]:
    """Return wire values in arrival order, including repeated and unknown fields."""
    return tuple(_iter_fields(payload))


def _read_varint(data: bytes, offset: int) -> tuple[int, int]:
    value = 0
    for index in range(10):
        if offset == len(data):
            raise ValueError("truncated protobuf varint")
        byte = data[offset]
        offset += 1
        if index == 9 and byte > 1:
            raise ValueError("protobuf varint exceeds 64 bits")
        value |= (byte & 0x7F) << (index * 7)
        if byte < 0x80:
            return value, offset
    raise ValueError("unterminated protobuf varint")


def _read_tag(data: bytes, offset: int) -> tuple[int, int, int]:
    tag, offset = _read_varint(data, offset)
    number, wire_type = tag >> 3, tag & 7
    if not 1 <= number <= _MAX_FIELD_NUMBER:
        raise ValueError("invalid protobuf field number")
    if wire_type > FIXED32:
        raise ValueError("invalid protobuf wire type")
    return number, wire_type, offset


def _field_extent(
    data: bytes, offset: int, number: int, wire_type: int, depth: int,
) -> tuple[int, int, int]:
    if wire_type == VARINT:
        value, end = _read_varint(data, offset)
        return value, end, end
    if wire_type == START_GROUP:
        if depth >= _MAX_GROUP_DEPTH:
            raise ValueError("protobuf group nesting exceeds limit")
        cursor = offset
        while cursor < len(data):
            child_number, child_type, child_start = _read_tag(data, cursor)
            if child_type == END_GROUP:
                if child_number != number:
                    raise ValueError("mismatched protobuf group end")
                return offset, cursor, child_start
            _, _, cursor = _field_extent(data, child_start, child_number, child_type, depth + 1)
        raise ValueError("truncated protobuf group")
    if wire_type == END_GROUP:
        raise ValueError("unexpected protobuf group end")

    if wire_type == LENGTH_DELIMITED:
        size, offset = _read_varint(data, offset)
    else:
        size = 8 if wire_type == FIXED64 else 4
    end = offset + size
    if end > len(data):
        raise ValueError("truncated protobuf field")
    return offset, end, end


def _iter_fields(data: bytes) -> Iterator[WireField]:
    if not isinstance(data, bytes):
        raise TypeError("protobuf payload must be bytes")
    if len(data) > MAX_BODY_SIZE:
        raise ValueError("protobuf payload exceeds size limit")
    offset = 0
    while offset < len(data):
        number, wire_type, start = _read_tag(data, offset)
        start_or_value, end, offset = _field_extent(data, start, number, wire_type, 0)
        value = start_or_value if wire_type == VARINT else data[start_or_value:end]
        yield WireField(number, wire_type, value)
