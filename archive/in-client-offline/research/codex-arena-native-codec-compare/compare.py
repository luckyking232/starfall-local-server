import hashlib
import json
from pathlib import Path

from google.protobuf import descriptor_pb2, descriptor_pool, json_format, message_factory


WORK = Path(__file__).parent
PD = descriptor_pb2.FileDescriptorProto


def read_varint(wire, offset):
    value = 0
    for shift in range(0, 70, 7):
        byte = wire[offset]
        offset += 1
        value |= (byte & 127) << shift
        if byte < 128:
            return value, offset
    raise ValueError("unterminated protobuf varint")


def varint(value):
    output = bytearray()
    while value > 127:
        output.append((value & 127) | 128)
        value >>= 7
    output.append(value)
    return output


def fields(descriptor, wire, prefix="init", removed=(), leaves=None, orders=None, sort_fields=False):
    cursor, output, occurrences = 0, [], {}
    if orders is not None:
        orders[prefix] = []
    while cursor < len(wire):
        field_start = cursor
        tag, tag_end = read_varint(wire, cursor)
        field_number, encoding = tag >> 3, tag & 7
        field = descriptor.fields_by_number[field_number]
        path = prefix + "." + field.name
        if field.is_repeated and field.message_type is not None:
            count = occurrences.get(field_number, 0) + 1
            occurrences[field_number] = count
            path += f"[{count}]"
        if encoding == 0:
            _, cursor = read_varint(wire, tag_end)
            payload = wire[tag_end:cursor]
        elif encoding == 2:
            length, payload_start = read_varint(wire, tag_end)
            cursor = payload_start + length
            payload = wire[payload_start:cursor]
        elif encoding in (1, 5):
            cursor = tag_end + (8 if encoding == 1 else 4)
            payload = wire[tag_end:cursor]
        else:
            raise ValueError(f"unsupported wire type at {path}: {encoding}")
        assert cursor <= len(wire), path
        raw = wire[field_start:cursor]
        if orders is not None and path not in removed:
            orders[prefix].append(path.rsplit(".", 1)[-1])
        if field.message_type is not None:
            assert encoding == 2, path
            if payload:
                updated = fields(field.message_type, payload, path, removed, leaves, orders, sort_fields)
                if path not in removed:
                    output.append((field_number, wire[field_start:tag_end] + varint(len(updated)) + updated))
                continue
        if leaves is not None:
            assert path not in leaves, path
            leaves[path] = {
                "field": field.number, "encoding": encoding, "packed": field.is_packed,
                "hex": raw.hex(), "payload": payload.hex(), "bytes": len(raw),
            }
        if path not in removed:
            output.append((field_number, raw))
    if sort_fields:
        output.sort(key=lambda entry: entry[0])
    return b"".join(raw for _, raw in output)


def decoded_value(message):
    return json_format.MessageToDict(
        message, always_print_fields_with_no_presence=True, preserving_proto_field_name=True,
    )


def compare_values(native, host, path):
    if isinstance(native, dict) and isinstance(host, dict):
        differences = []
        for key in sorted(native.keys() | host.keys()):
            differences.extend(compare_values(native.get(key), host.get(key), f"{path}.{key}"))
        return differences
    if isinstance(native, list) and isinstance(host, list) and len(native) == len(host):
        differences = []
        for index, (entry_native, entry_host) in enumerate(zip(native, host), 1):
            differences.extend(compare_values(entry_native, entry_host, f"{path}[{index}]"))
        return differences
    if native != host:
        return [{"path": path, "native": native, "host": host}]
    return []


def non_protocol_keys(data, descriptor, prefix):
    extras = []
    for name, value in data.items():
        path = f"{prefix}.{name}"
        field = descriptor.fields_by_name.get(name)
        if field is None:
            extras.append(path)
        elif field.message_type is not None and isinstance(value, (dict, list)):
            if field.is_repeated and not field.message_type.GetOptions().map_entry:
                for index, entry in enumerate(value, 1):
                    extras.extend(non_protocol_keys(entry, field.message_type, f"{path}[{index}]"))
            elif not field.is_repeated and isinstance(value, dict):
                extras.extend(non_protocol_keys(value, field.message_type, path))
    return extras


def main():
    descriptor = json_format.ParseDict(json.loads((WORK / "original.FileDescriptorProto.json").read_bytes()), PD())
    pool = descriptor_pool.DescriptorPool()
    pool.Add(descriptor)
    cls = message_factory.GetMessageClass(pool.FindMessageTypeByName("BattleCompleteData"))
    comparisons = []
    for case in (1, 2):
        raw_native = (Path("outputs") / f"arena-native-e608-case{case}.complete.pb").read_bytes()
        raw_host = (WORK / f"host-case{case}.complete.pb").read_bytes()
        native, host = cls.FromString(raw_native), cls.FromString(raw_host)
        full = json.loads((WORK / f"host-case{case}.full-result.json").read_bytes())
        full_as_message = json_format.ParseDict(full["battleData"], cls(), ignore_unknown_fields=True)
        native_fields, host_fields = {}, {}
        for data, leaves in ((raw_native, native_fields), (raw_host, host_fields)):
            assert fields(cls.DESCRIPTOR, data, "BattleCompleteData", leaves=leaves) == data
        only_native = {name: native_fields[name] for name in native_fields.keys() - host_fields.keys()}
        only_host = {name: host_fields[name] for name in host_fields.keys() - native_fields.keys()}
        different_field_bytes = {
            name: {"native": native_fields[name], "host": host_fields[name]}
            for name in native_fields.keys() & host_fields.keys()
            if native_fields[name] != host_fields[name]
        }
        native_decoded, host_decoded = decoded_value(native), decoded_value(host)
        differences = compare_values(native_decoded, host_decoded, "BattleCompleteData")
        native_order, host_order = {}, {}
        normalized_native = fields(cls.DESCRIPTOR, raw_native, "BattleCompleteData", removed=only_native, orders=native_order)
        fields(cls.DESCRIPTOR, raw_host, "BattleCompleteData", orders=host_order)
        sorted_native = fields(cls.DESCRIPTOR, raw_native, "BattleCompleteData", removed=only_native, sort_fields=True)
        sorted_host = fields(cls.DESCRIPTOR, raw_host, "BattleCompleteData", sort_fields=True)
        reordered = {
            path: {"native": native_order[path], "host": host_order[path]}
            for path in native_order.keys() & host_order.keys()
            if native_order[path] != host_order[path]
        }
        id_values = {
            "seqId": native.initData.seqId,
            "leftUin": native.initData.actorLeft.uin,
            "rightUin": native.initData.actorRight.uin,
            "leftFirstUnitUid": native.initData.actorLeft.unitList[0].uid,
            "rightFirstUnitUid": native.initData.actorRight.unitList[0].uid,
        }
        assert all(type(value) is int and value > 2**53 for value in id_values.values())
        result = {
            "case": case,
            "native": {"bytes": len(raw_native), "sha256": hashlib.sha256(raw_native).hexdigest()},
            "host": {"bytes": len(raw_host), "sha256": hashlib.sha256(raw_host).hexdigest()},
            "nativeDeterministicBytes": len(native.SerializeToString(deterministic=True)),
            "hostDeterministicBytes": len(host.SerializeToString(deterministic=True)),
            "nativeHasNeutral": native.initData.HasField("neutral"),
            "hostHasNeutral": host.initData.HasField("neutral"),
            "schemaValuesDifferences": differences,
            "nativeMatchesHostRawSolverResult": native == full_as_message,
            "hostRawSolverNonProtocolKeys": non_protocol_keys(full["battleData"], cls.DESCRIPTOR, "BattleCompleteData"),
            "wireOnlyNative": only_native,
            "wireOnlyHost": only_host,
            "differentFieldBytes": different_field_bytes,
            "wireIdenticalAfterRemovingNativeOnlyFields": normalized_native == raw_host,
            "wireBytesAfterRemovingNativeOnlyFields": len(normalized_native),
            "wireIdenticalAfterRemovingNativeOnlyFieldsAndSortingTags": sorted_native == sorted_host,
            "messageFieldOrderDifferences": reordered,
            "exactInt64": id_values,
            "seedCount": len(native.initData.randomSeeds),
        }
        for label, value in (("native", native_decoded), ("host", host_decoded)):
            (WORK / f"{label}-case{case}.decoded.json").write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
        comparisons.append(result)
    output = json.dumps(comparisons, indent=2, sort_keys=True)
    (WORK / "comparison.json").write_text(output + "\n", encoding="utf-8")
    print(output)


if __name__ == "__main__":
    main()
