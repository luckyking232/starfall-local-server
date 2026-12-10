"""Protobuf encoding and decoding for the declared field shapes."""

from .frame import MAX_BODY_SIZE
from .schema import Field, Schema
from .wire import LENGTH_DELIMITED, VARINT, WireField, _iter_fields, _read_varint


_BOUNDS = {
    "bool": (0, 1),
    "int32": (-(1 << 31), (1 << 31) - 1),
    "int64": (-(1 << 63), (1 << 63) - 1),
    "uint32": (0, (1 << 32) - 1),
}
_U64_MODULUS = 1 << 64


def _wire_type(kind: str | Schema) -> int:
    return VARINT if isinstance(kind, str) and kind in _BOUNDS else LENGTH_DELIMITED


def _validate_integer(kind: str, value: int) -> None:
    minimum, maximum = _BOUNDS[kind]
    if type(value) is not int or not minimum <= value <= maximum:
        raise ValueError(f"value must be a {kind}")


def _encode_varint(value: int) -> bytes:
    data = bytearray()
    while value > 0x7F:
        data.append((value & 0x7F) | 0x80)
        value >>= 7
    data.append(value)
    return bytes(data)


def _encode_numeric(kind: str, value: int | bool) -> bytes:
    if kind == "bool":
        if type(value) is not bool:
            raise ValueError("value must be a bool")
        return bytes((int(value),))
    _validate_integer(kind, value)
    return _encode_varint(value % _U64_MODULUS)


def _decode_numeric(kind: str, raw: int) -> int | bool:
    minimum, _ = _BOUNDS[kind]
    if minimum < 0 and raw >= _U64_MODULUS + minimum:
        raw -= _U64_MODULUS
    _validate_integer(kind, raw)
    return bool(raw) if kind == "bool" else raw


def _append(data: bytearray, value: bytes) -> None:
    if len(data) + len(value) > MAX_BODY_SIZE:
        raise ValueError("protobuf payload exceeds size limit")
    data.extend(value)


def _length_field(number: int, data: bytes | bytearray) -> bytes:
    if len(data) > MAX_BODY_SIZE:
        raise ValueError("protobuf field exceeds size limit")
    return _encode_varint(number << 3 | LENGTH_DELIMITED) + _encode_varint(len(data)) + data


def _encode_field(number: int, kind: str | Schema, value: object) -> bytes:
    if _wire_type(kind) == VARINT:
        return _encode_varint(number << 3) + _encode_numeric(kind, value)
    if kind == "string":
        if not isinstance(value, str):
            raise ValueError("value must be a string")
        if len(value) > MAX_BODY_SIZE:
            raise ValueError("protobuf string exceeds size limit")
        data = value.encode("utf-8")
    elif kind == "bytes":
        if not isinstance(value, bytes):
            raise ValueError("value must be bytes")
        data = value
    else:
        data = _encode_message(kind, value)
    return _length_field(number, data)


def _encode_repeated(data: bytearray, number: int, field: Field, value: object) -> None:
    if not isinstance(value, (list, tuple)):
        raise ValueError(f"{field.name} must be a list or tuple")
    if _wire_type(field.kind) == VARINT:
        packed = bytearray()
        for entry in value:
            _append(packed, _encode_numeric(field.kind, entry))
        if packed:
            _append(data, _length_field(number, packed))
    else:
        for entry in value:
            _append(data, _encode_field(number, field.kind, entry))


def _encode_message(schema: Schema, message: dict) -> bytes:
    if not isinstance(message, dict):
        raise ValueError("protobuf message must be a dict")
    unknown = message.keys() - {field.name for field in schema.values()}
    if unknown:
        raise ValueError(f"unknown protobuf field {next(iter(unknown))!r}")

    data = bytearray()
    for number, field in schema.items():
        if field.name not in message:
            continue
        value = message[field.name]
        if field.map_key is not None:
            if not isinstance(value, dict):
                raise ValueError(f"{field.name} must be a dict")
            for key, entry in value.items():
                encoded = _encode_field(1, field.map_key, key) + _encode_field(2, field.kind, entry)
                _append(data, _length_field(number, encoded))
        elif field.repeated:
            _encode_repeated(data, number, field, value)
        else:
            _append(data, _encode_field(number, field.kind, value))
    return bytes(data)


def _decode_length(field: WireField) -> bytes:
    if field.wire_type != LENGTH_DELIMITED:
        raise ValueError(f"protobuf field {field.number} must be length-delimited")
    return field.value


def _decode_scalar(kind: str, field: WireField) -> int | bool | bytes | str:
    if kind in _BOUNDS:
        if field.wire_type != VARINT:
            raise ValueError(f"protobuf field {field.number} must be a varint")
        return _decode_numeric(kind, field.value)
    value = _decode_length(field)
    return value.decode("utf-8") if kind == "string" else value


def _decode_map(spec: Field, field: WireField) -> tuple[int, int]:
    key = value = 0
    for entry in _iter_fields(_decode_length(field)):
        if entry.number == 1:
            key = _decode_scalar(spec.map_key, entry)
        elif entry.number == 2:
            value = _decode_scalar(spec.kind, entry)
    return key, value


def _decode_repeated(result: list, spec: Field, field: WireField) -> None:
    if isinstance(spec.kind, dict):
        result.append(_decode_message(spec.kind, _decode_length(field)))
    elif spec.kind in _BOUNDS and field.wire_type == LENGTH_DELIMITED:
        packed = _decode_length(field)
        offset = 0
        while offset < len(packed):
            value, offset = _read_varint(packed, offset)
            result.append(_decode_numeric(spec.kind, value))
    else:
        result.append(_decode_scalar(spec.kind, field))


def _decode_message(
    schema: Schema, data: bytes, *, result: dict | None = None,
    critical: frozenset[str] = frozenset(),
) -> dict:
    if result is None:
        result = {}
    for field in _iter_fields(data):
        spec = schema.get(field.number)
        if spec is None:
            continue
        if spec.name in critical and spec.name in result:
            raise ValueError(f"duplicate protobuf field {spec.name}")

        if spec.map_key is not None:
            key, value = _decode_map(spec, field)
            result.setdefault(spec.name, {})[key] = value
        elif spec.repeated:
            _decode_repeated(result.setdefault(spec.name, []), spec, field)
        elif isinstance(spec.kind, dict):
            nested = result.setdefault(spec.name, {})
            _decode_message(spec.kind, _decode_length(field), result=nested, critical=critical)
        else:
            result[spec.name] = _decode_scalar(spec.kind, field)
    return result
