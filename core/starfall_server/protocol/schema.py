"""Field facts from the selected messages in the original Proto.Schema."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class Field:
    name: str
    kind: str | Schema
    repeated: bool = False
    map_key: str | None = None


Schema = dict[int, Field]

HEAD: Schema = {
    1: Field("cmd", "uint32"),
    2: Field("uin", "int64"),
    3: Field("sequence", "uint32"),
    4: Field("retCode", "int32"),
    5: Field("openId", "string"),
    6: Field("gtwId", "string"),
    7: Field("gameId", "string"),
    8: Field("dbId", "string"),
    9: Field("reply", "string"),
    10: Field("serviceId", "string"),
    11: Field("trace", "bytes"),
    12: Field("platform", "int32"),
    13: Field("errMsg", "string"),
    14: Field("resend", "bool"),
}

MSG: Schema = {1: Field("head", HEAD), 2: Field("body", "bytes")}

CARD_INFO: Schema = {
    1: Field("cardUid", "int64"),
    2: Field("uin", "int64"),
    3: Field("cardId", "int32"),
    4: Field("level", "int32"),
    5: Field("quality", "int32"),
    6: Field("grade", "int32"),
    7: Field("power", "int32"),
    8: Field("exp", "int32"),
    9: Field("skill2Level", "int32", map_key="int32"),
    10: Field("gradeUpSkills", "int32", map_key="int32"),
    11: Field("attributes", "int32", map_key="int32"),
    12: Field("fashionId", "int32"),
    13: Field("ownFashionIds", "int64", map_key="int32"),
    14: Field("wearBadgeUids", "int64", repeated=True),
    15: Field("badgeSuitIds", "int32", repeated=True),
    16: Field("badgeAttributes", "string", repeated=True),
    17: Field("badgeId2Levels", "int32", map_key="int32"),
    18: Field("focus", "bool"),
    19: Field("handBookReward", "bool"),
}

CARD_UPDATE: Schema = {
    1: Field("cardId", "int32"),
    2: Field("basic", "int32", map_key="int32"),
    3: Field("skill2Level", "int32", map_key="int32"),
    4: Field("gradeUpSkills", "int32", map_key="int32"),
    5: Field("attributes", "int32", map_key="int32"),
    6: Field("syncKey", "int64"),
    7: Field("ownFashionIds", "int64", map_key="int32"),
    8: Field("skillUpFinishStamp", "int32", map_key="int32"),
}

ITEM_INFO: Schema = {
    1: Field("itemUid", "int64"),
    2: Field("uin", "int64"),
    3: Field("count", "int64"),
    4: Field("itemId", "int32"),
    5: Field("expireStamp", "uint32"),
}

COMMANDS: dict[int, tuple[str, Schema]] = {
    401: ("CardUpdateNotify", {
        1: Field("addCardList", CARD_INFO, repeated=True),
        2: Field("delCardUidList", "int64", repeated=True),
        3: Field("syncKey", "int64"),
    }),
    1301: ("GetItemsReq", {}),
    1401: ("GetAllCardsReq", {1: Field("syncKey", "int64")}),
    1402: ("LevelupCardReq", {
        1: Field("cardId", "int32"),
        2: Field("itemUid2Count", "int32", map_key="int64"),
    }),
    101301: ("GetItemsRsp", {
        1: Field("items", ITEM_INFO, repeated=True),
        2: Field("syncKey", "int64"),
    }),
    101302: ("SyncItemsRsp", {
        1: Field("items", ITEM_INFO, repeated=True),
        2: Field("delItemUidLst", "int64", repeated=True),
        3: Field("syncKey", "int64"),
        4: Field("cliReq", "bool"),
        5: Field("lastSyncKey", "int64"),
    }),
    101401: ("GetAllCardsRsp", {
        1: Field("cardList", CARD_INFO, repeated=True),
        2: Field("syncKey", "int64"),
    }),
    101402: ("LevelupCardRsp", {1: Field("updateInfo", CARD_UPDATE)}),
}
