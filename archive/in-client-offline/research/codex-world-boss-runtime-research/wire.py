"""Verify host forensic results on the frozen original protobuf schema."""
from hashlib import sha256
import json
from pathlib import Path
import re

from google.protobuf import descriptor_pb2, descriptor_pool, message_factory
from google.protobuf.descriptor import FieldDescriptor


WORK = Path(__file__).resolve().parent
ROOT = WORK.parents[1]
ROOT_TYPES = [
    "GetStagePrepareInfoReq", "GetStagePrepareInfoRsp", "PrepareBattleReq",
    "PrepareBattleRsp", "ChallengeStageReq", "ChallengeStageRsp",
    "BattleCompleteData", "GetBattleRecordRsp",
]
SCALARS = {kind.removeprefix("TYPE_").lower(): num
           for kind, num in descriptor_pb2.FieldDescriptorProto.Type.items()}


def declarations(text):
    text = re.sub(r"//[^\n]*|/\*.*?\*/", "", text, flags=re.S)
    result = {}
    for start in re.finditer(r"^\s*(message|enum)\s+(\w+)\s*\{", text, flags=re.M):
        kind, name = start.groups()
        depth = 1
        for end in re.finditer(r"[{}]", text[start.end():]):
            depth += 1 if end[0] == "{" else -1
            if depth == 0:
                assert name not in result, name
                result[name] = (kind, text[start.end():start.end()+end.start()])
                break
    return result


def build_pool(schema):
    entries = declarations(schema)
    descriptor = descriptor_pb2.FileDescriptorProto(name="world_boss_frozen_subset.proto", syntax="proto3")
    included = set()

    def field(owner, name, number, type_name, repeated=False):
        entry = owner.field.add(name=name, number=int(number), label=3 if repeated else 1)
        if type_name in SCALARS:
            entry.type = SCALARS[type_name]
        else:
            entry.type = 14 if entries[type_name][0] == "enum" else 11
            entry.type_name = "." + type_name
            add(type_name)
        return entry

    def add(name):
        if name in included:
            return
        included.add(name)
        kind, body = entries[name]
        if kind == "enum":
            out = descriptor.enum_type.add(name=name)
            for key, code in re.findall(r"(\w+)\s*=\s*(-?\d+)\s*;", body):
                out.value.add(name=key, number=int(code))
            return
        out = descriptor.message_type.add(name=name)
        for row in filter(None, (line.strip() for line in body.split(";"))):
            m = re.fullmatch(r"(repeated\s+)?(map\s*<\s*\w+\s*,\s*\w+\s*>|\w+)\s+(\w+)\s*=\s*(\d+)", row)
            assert m, (name, row)
            collection, type_name, field_name, number = m.groups()
            if type_name.startswith("map"):
                key_type, val_type = re.findall(r"\w+", type_name)[1:]
                nested = out.nested_type.add(name=field_name[0].upper()+field_name[1:]+"Entry")
                nested.options.map_entry = True
                field(nested, "key", 1, key_type)
                field(nested, "value", 2, val_type)
                map_field = out.field.add(name=field_name, number=int(number), label=3, type=11)
                map_field.type_name = f".{name}.{nested.name}"
            else:
                field(out, field_name, number, type_name, bool(collection))

    for name in ROOT_TYPES:
        add(name)
    pool = descriptor_pool.DescriptorPool()
    pool.Add(descriptor)
    return pool, len(included), descriptor.SerializeToString(deterministic=True)


def normalize_scalar(field, value):
    if field.type == FieldDescriptor.TYPE_MESSAGE:
        return normalize(field.message_type, value)
    if field.type == FieldDescriptor.TYPE_BOOL:
        assert type(value) is bool, (field.full_name, value)
    elif field.type in (FieldDescriptor.TYPE_INT32, FieldDescriptor.TYPE_INT64,
                        FieldDescriptor.TYPE_UINT32, FieldDescriptor.TYPE_UINT64,
                        FieldDescriptor.TYPE_ENUM):
        assert type(value) in (int, float) and int(value) == value, (field.full_name, value)
        return int(value)
    return value


def normalize(descriptor, value):
    assert isinstance(value, dict), (descriptor.full_name, value)
    assert set(value) <= set(descriptor.fields_by_name), (descriptor.full_name, set(value) - set(descriptor.fields_by_name))
    out = {}
    for key, item in value.items():
        field = descriptor.fields_by_name[key]
        if field.is_repeated:
            if field.type == FieldDescriptor.TYPE_MESSAGE and field.message_type.GetOptions().map_entry:
                key_desc, val_desc = field.message_type.fields
                out[key] = {normalize_scalar(key_desc, int(k) if key_desc.type != FieldDescriptor.TYPE_STRING else k):
                            normalize_scalar(val_desc, v) for k, v in item.items()}
            else:
                assert item == {} or isinstance(item, list), (field.full_name, item)
                out[key] = [normalize_scalar(field, x) for x in item]
        else:
            out[key] = normalize_scalar(field, item)
    return out


def packet(pool, name, label, source):
    desc = pool.FindMessageTypeByName(name)
    cls = message_factory.GetMessageClass(desc)
    msg = cls(**normalize(desc, source))
    blob = msg.SerializeToString(deterministic=True)
    decoded = cls.FromString(blob)
    assert decoded == msg and decoded.SerializeToString(deterministic=True) == blob
    (WORK / f"{label}-{name}.pb").write_bytes(blob)
    return decoded, blob


def verify_game_result(pool, path):
    label = path.stem.removesuffix("-result")
    result = json.loads(path.read_bytes())
    init = json.loads((WORK / f"{label}-input.json").read_bytes())
    stage = init["stageId"]
    left = init["actorLeft"]
    assert init == result["battleData"]["initData"]
    assert result["win"] is False and result["abort"] is False
    positions = {str(row["uid"]): row["pos"] for row in left["unitList"]}
    formation = {"cardUid2Pos": positions, "buildUid2Pos": {}, "leaderCardId": left["leaderCardId"],
                 "burstOrderSetting": left["burstOrderSetting"]}
    prep_query = {"sceneType": 34, "stageId": stage, "prepareStoreSceneType": 34, "quickBattle": False}
    prep_view = {"info": {"sceneType": 34, "stageId": stage, "uin": left["uin"], "uid": 34, **formation},
                 "teamState1": {}, "teamState2": {}}
    prepare = {"sceneType": 34, "stageId": stage, "prepareStoreSceneType": 34, **formation}
    shape = {"stageId": stage, "sceneType": 34, "win": result["win"], "battleData": result["battleData"]}
    data, payload = packet(pool, "BattleCompleteData", label, result["battleData"])
    reply, challenge = packet(pool, "ChallengeStageReq", label, result)
    staged, _ = packet(pool, "GetStagePrepareInfoRsp", label, prep_view)
    packet(pool, "GetStagePrepareInfoReq", label, prep_query)
    packet(pool, "PrepareBattleReq", label, prepare)
    packet(pool, "PrepareBattleRsp", label, {"initData": init})
    packet(pool, "ChallengeStageRsp", label, shape)
    record, _ = packet(pool, "GetBattleRecordRsp", label,
                       {"record": {"battleUid": 9000000000000 + result["seqId"], "uin": left["uin"],
                                   "targetId": stage, "sceneType": 34, "win": result["win"],
                                   "battleSeqId": result["seqId"], "data": payload}})
    assert reply.battleData == data and record.record.data == payload
    assert dict(staged.info.cardUid2Pos) == {int(k): v for k, v in positions.items()}
    assert [unit.uid for unit in data.initData.actorLeft.unitList] == [row["uid"] for row in left["unitList"]]
    assert data.initData.extData == init["extData"] and data.initData.sceneType == 34
    assert max(unit.maxHp for unit in data.teamState2.cardStates) >= 90_000_000_000
    assert data.totalDamage > 0 and data.unitDamage and data.unitRecords
    return {"case": label, "frame": data.totalFrame, "totalDamage": data.totalDamage,
            "wireBytes": len(payload), "reqBytes": len(challenge), "wireSha256": sha256(payload).hexdigest()}


def main():
    schema = (WORK / "original-schema.proto").read_text(encoding="utf-8")
    companion_schema = (ROOT / "build/protocol-current.proto").read_text(encoding="utf-8-sig")
    first, count, descriptor = build_pool(schema)
    _, companion_count, second = build_pool(companion_schema)
    assert descriptor == second and count == companion_count
    results = [verify_game_result(first, path) for path in sorted(WORK.glob("*-phase*-result.json"))]
    assert len(results) == 6
    output = {"equalTransitiveProtoDeclarations": count, "descriptorSha256": sha256(descriptor).hexdigest(),
              "cases": results}
    (WORK / "wire-summary.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(output, indent=2))


if __name__ == "__main__":
    main()
