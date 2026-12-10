import json
import re
import sqlite3
from pathlib import Path
from threading import Lock

from .domains.characters import Card
from .domains.inventory import InsufficientInventory, InvalidMaterial, Item, spend_growth_items
from .models import Notification, Outcome, RequestContext
from .persistence import Slot, StateStore
from .rules import synthetic_v1


_GET_ITEMS = 1301
_GET_ALL_CARDS = 1401
_LEVEL_UP_CARD = 1402

_UNSUPPORTED = -1000
_INVALID_REQUEST = -1001
_NOT_OWNED = -1002
_INSUFFICIENT_RESOURCES = -1003
_STORAGE_FAILURE = -1004
_RECEIPT_CONFLICT = -1005

_LEVEL = 1
_POWER = 6
_EXP = 7
_MAX_INT32 = 2**31 - 1
_MAX_INT64 = 2**63 - 1
_SLOT_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}")


class _CardNotOwned(ValueError):
    pass


def _in_range(value: object, minimum: int, maximum: int) -> bool:
    return type(value) is int and minimum <= value <= maximum


def _valid_context(context: RequestContext) -> bool:
    if not isinstance(context, RequestContext):
        return False
    if not isinstance(context.slot_id, str) or _SLOT_ID.fullmatch(context.slot_id) is None:
        return False
    if not isinstance(context.session_id, str) or not context.session_id:
        return False
    try:
        context.session_id.encode("utf-8")
    except UnicodeEncodeError:
        return False
    return _in_range(context.sequence, 1, _MAX_INT64)


def _valid_message(command: int, message: dict) -> bool:
    if not isinstance(message, dict):
        return False
    if command == _GET_ITEMS:
        return not message
    if command == _GET_ALL_CARDS:
        return message.keys() <= {"syncKey"} and _in_range(message.get("syncKey", 0), 0, _MAX_INT64)

    if message.keys() != {"cardId", "itemUid2Count"} or not _in_range(message["cardId"], 1, _MAX_INT32):
        return False
    spends = message["itemUid2Count"]
    return isinstance(spends, dict) and bool(spends) and all(
        _in_range(uid, 1, _MAX_INT64) and _in_range(count, 1, _MAX_INT32)
        for uid, count in spends.items()
    )


def _card_info(card: Card, uin: int) -> dict:
    return {
        "cardUid": card.uid,
        "uin": uin,
        "cardId": card.card_id,
        "level": card.level,
        "quality": card.quality,
        "grade": card.grade,
        "power": card.power,
        "exp": card.exp,
        "attributes": card.attributes,
    }


def _item_info(item: Item, uin: int) -> dict:
    return {"itemUid": item.uid, "uin": uin, "count": item.count, "itemId": item.item_id, "expireStamp": 0}


class Application:
    def __init__(self, data_dir: str | Path):
        self._lock = Lock()
        self._store = StateStore(Path(data_dir))

    def close(self) -> None:
        with self._lock:
            self._store.close()

    def dispatch(self, command: int, message: dict, context: RequestContext) -> Outcome:
        if type(command) is not int or command not in (_GET_ITEMS, _GET_ALL_CARDS, _LEVEL_UP_CARD):
            return Outcome({}, ret_code=_UNSUPPORTED)
        if not _valid_context(context) or not _valid_message(command, message):
            return Outcome({}, ret_code=_INVALID_REQUEST)

        payload = json.dumps(message, sort_keys=True, separators=(",", ":"))
        try:
            with self._lock, self._store.transaction():
                return self._dispatch(command, message, context, payload)
        except (_CardNotOwned, InvalidMaterial):
            return Outcome({}, ret_code=_NOT_OWNED)
        except InsufficientInventory:
            return Outcome({}, ret_code=_INSUFFICIENT_RESOURCES)
        except sqlite3.DatabaseError:
            return Outcome({}, ret_code=_STORAGE_FAILURE)

    def _dispatch(self, command: int, message: dict, context: RequestContext, payload: str) -> Outcome:
        receipt = self._store.find_receipt(context, command)
        if receipt is not None:
            stored_payload, snapshot = receipt
            if stored_payload != payload:
                return Outcome({}, ret_code=_RECEIPT_CONFLICT)
            return self._store.restore_outcome(snapshot)

        slot = self._store.get_slot(context.slot_id)
        if slot is None:
            slot = self._store.create_slot(context.slot_id, synthetic_v1.VERSION)
            cards, items = synthetic_v1.fixture(slot.slot_number)
            self._store.seed_slot(slot.slot_id, cards, items)
        if slot.rules_version != synthetic_v1.VERSION:
            raise sqlite3.DatabaseError("Unsupported slot rules version")

        if command == _GET_ITEMS:
            items = self._store.items(slot.slot_id)
            outcome = Outcome({
                "items": [_item_info(item, slot.slot_number) for item in items if item.count],
                "syncKey": slot.item_sync_key,
            })
        elif command == _GET_ALL_CARDS:
            # This slice returns a full card snapshot for each new read identity.
            cards = self._store.cards(slot.slot_id)
            outcome = Outcome({
                "cardList": [_card_info(card, slot.slot_number) for card in cards],
                "syncKey": slot.card_sync_key,
            })
        else:
            outcome = self._level_up(slot, message["cardId"], message["itemUid2Count"])

        self._store.save_receipt(context, command, payload, outcome)
        return outcome

    def _level_up(self, slot: Slot, card_id: int, spends: dict[int, int]) -> Outcome:
        card = self._store.card(slot.slot_id, card_id)
        if card is None:
            raise _CardNotOwned
        changes, earned_exp = spend_growth_items(
            self._store.items(slot.slot_id), spends, synthetic_v1.EXP_PER_ITEM,
            synthetic_v1.COIN_ID, synthetic_v1.COINS_PER_ITEM,
        )
        updated = synthetic_v1.advance(card, earned_exp)
        self._store.record_upgrade(slot.slot_id, updated, changes)

        inventory_update = Notification("SyncItemsRsp", {
            "items": [_item_info(item, slot.slot_number) for item in changes if item.count],
            "delItemUidLst": [item.uid for item in changes if not item.count],
            "syncKey": slot.item_sync_key + 1,
            "cliReq": False,
            "lastSyncKey": slot.item_sync_key,
        })
        return Outcome({"updateInfo": {
            "cardId": updated.card_id,
            "basic": {_LEVEL: updated.level, _POWER: updated.power, _EXP: updated.exp},
            "attributes": updated.attributes,
            "syncKey": slot.card_sync_key + 1,
        }}, (inventory_update,))
