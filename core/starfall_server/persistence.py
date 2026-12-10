import json
import sqlite3
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

from .domains.characters import Card
from .domains.inventory import Item
from .models import Notification, Outcome, RequestContext


_SCHEMA_VERSION = 1
_SCHEMA = (
    """
    CREATE TABLE slots (
        slot_number INTEGER PRIMARY KEY,
        slot_id TEXT NOT NULL UNIQUE,
        rules_version TEXT NOT NULL,
        card_sync_key INTEGER NOT NULL DEFAULT 1,
        item_sync_key INTEGER NOT NULL DEFAULT 1,
        upgrade_count INTEGER NOT NULL DEFAULT 0
    )
    """,
    """
    CREATE TABLE cards (
        slot_id TEXT NOT NULL REFERENCES slots(slot_id),
        card_id INTEGER NOT NULL,
        uid INTEGER NOT NULL UNIQUE,
        level INTEGER NOT NULL CHECK (level > 0),
        quality INTEGER NOT NULL,
        grade INTEGER NOT NULL,
        power INTEGER NOT NULL,
        exp INTEGER NOT NULL CHECK (exp >= 0),
        attributes TEXT NOT NULL,
        PRIMARY KEY (slot_id, card_id)
    )
    """,
    """
    CREATE TABLE items (
        slot_id TEXT NOT NULL REFERENCES slots(slot_id),
        uid INTEGER NOT NULL PRIMARY KEY,
        item_id INTEGER NOT NULL,
        count INTEGER NOT NULL CHECK (count >= 0)
    )
    """,
    "CREATE INDEX items_by_slot ON items (slot_id, uid)",
    """
    CREATE TABLE receipts (
        slot_id TEXT NOT NULL REFERENCES slots(slot_id),
        session_id TEXT NOT NULL,
        sequence INTEGER NOT NULL CHECK (sequence > 0),
        command INTEGER NOT NULL,
        payload TEXT NOT NULL,
        outcome TEXT NOT NULL,
        PRIMARY KEY (slot_id, session_id, sequence, command)
    )
    """,
)


@dataclass(frozen=True, slots=True)
class Slot:
    slot_number: int
    slot_id: str
    rules_version: str
    card_sync_key: int
    item_sync_key: int


def _encode_maps(value):
    # JSON object keys are strings. Map entries preserve integer keys in receipt bodies.
    if isinstance(value, dict):
        return {"entries": [[key, _encode_maps(entry)] for key, entry in value.items()]}
    if isinstance(value, list):
        return [_encode_maps(entry) for entry in value]
    return value


def _card_from_row(row: sqlite3.Row) -> Card:
    attributes = {int(key): value for key, value in json.loads(row["attributes"]).items()}
    return Card(
        row["card_id"], row["uid"], row["level"], row["quality"], row["grade"],
        row["power"], row["exp"], attributes,
    )


class StateStore:
    """SQLite storage with transactions owned by the application dispatcher."""

    def __init__(self, data_dir: Path):
        data_dir.mkdir(parents=True, exist_ok=True)
        self._connection = sqlite3.connect(
            data_dir / "state.sqlite3", isolation_level=None, check_same_thread=False,
        )
        self._connection.row_factory = sqlite3.Row
        try:
            self._connection.execute("PRAGMA foreign_keys = ON")
            with self.transaction():
                version = self._connection.execute("PRAGMA user_version").fetchone()[0]
                if version == 0:
                    for statement in _SCHEMA:
                        self._connection.execute(statement)
                    self._connection.execute(f"PRAGMA user_version = {_SCHEMA_VERSION}")
                elif version != _SCHEMA_VERSION:
                    raise sqlite3.DatabaseError(f"Unsupported database schema version {version}")
        except BaseException:
            self._connection.close()
            raise

    @contextmanager
    def transaction(self):
        with self._connection:
            # Acquire the writer lock before reading the receipt or state snapshot.
            self._connection.execute("BEGIN IMMEDIATE")
            yield

    def close(self) -> None:
        self._connection.close()

    def get_slot(self, slot_id: str) -> Slot | None:
        row = self._connection.execute(
            "SELECT slot_number, slot_id, rules_version, card_sync_key, item_sync_key FROM slots WHERE slot_id = ?",
            (slot_id,),
        ).fetchone()
        return Slot(*row) if row is not None else None

    def create_slot(self, slot_id: str, rules_version: str) -> Slot:
        self._connection.execute(
            "INSERT INTO slots (slot_id, rules_version) VALUES (?, ?)", (slot_id, rules_version),
        )
        slot = self.get_slot(slot_id)
        if slot is None:
            raise sqlite3.DatabaseError("Failed to create slot")
        return slot

    def seed_slot(self, slot_id: str, cards: tuple[Card, ...], items: tuple[Item, ...]) -> None:
        self._connection.executemany(
            "INSERT INTO cards (slot_id, card_id, uid, level, quality, grade, power, exp, attributes) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (
                (slot_id, card.card_id, card.uid, card.level, card.quality, card.grade,
                 card.power, card.exp, json.dumps(card.attributes))
                for card in cards
            ),
        )
        self._connection.executemany(
            "INSERT INTO items (slot_id, uid, item_id, count) VALUES (?, ?, ?, ?)",
            ((slot_id, item.uid, item.item_id, item.count) for item in items),
        )

    def cards(self, slot_id: str) -> list[Card]:
        rows = self._connection.execute("SELECT * FROM cards WHERE slot_id = ? ORDER BY card_id", (slot_id,))
        return [_card_from_row(row) for row in rows]

    def card(self, slot_id: str, card_id: int) -> Card | None:
        row = self._connection.execute(
            "SELECT * FROM cards WHERE slot_id = ? AND card_id = ?", (slot_id, card_id),
        ).fetchone()
        return _card_from_row(row) if row is not None else None

    def items(self, slot_id: str) -> list[Item]:
        rows = self._connection.execute(
            "SELECT uid, item_id, count FROM items WHERE slot_id = ? ORDER BY uid", (slot_id,),
        )
        return [Item(*row) for row in rows]

    def record_upgrade(self, slot_id: str, card: Card, items: list[Item]) -> None:
        self._connection.execute(
            "UPDATE cards SET level = ?, power = ?, exp = ?, attributes = ? WHERE slot_id = ? AND card_id = ?",
            (card.level, card.power, card.exp, json.dumps(card.attributes), slot_id, card.card_id),
        )
        self._connection.executemany(
            "UPDATE items SET count = ? WHERE slot_id = ? AND uid = ?",
            ((item.count, slot_id, item.uid) for item in items),
        )
        self._connection.execute(
            "UPDATE slots SET card_sync_key = card_sync_key + 1, item_sync_key = item_sync_key + 1, "
            "upgrade_count = upgrade_count + 1 WHERE slot_id = ?",
            (slot_id,),
        )

    def find_receipt(self, context: RequestContext, command: int) -> tuple[str, str] | None:
        row = self._connection.execute(
            "SELECT payload, outcome FROM receipts WHERE slot_id = ? AND session_id = ? AND sequence = ? AND command = ?",
            (context.slot_id, context.session_id, context.sequence, command),
        ).fetchone()
        return (row["payload"], row["outcome"]) if row is not None else None

    def save_receipt(self, context: RequestContext, command: int, payload: str, outcome: Outcome) -> None:
        snapshot = {
            "body": outcome.body,
            "notifications": [{"name": notice.name, "body": notice.body} for notice in outcome.notifications],
            "ret_code": outcome.ret_code,
        }
        self._connection.execute(
            "INSERT INTO receipts (slot_id, session_id, sequence, command, payload, outcome) VALUES (?, ?, ?, ?, ?, ?)",
            (context.slot_id, context.session_id, context.sequence, command, payload, json.dumps(_encode_maps(snapshot))),
        )

    @staticmethod
    def restore_outcome(snapshot: str) -> Outcome:
        data = json.loads(snapshot, object_hook=lambda obj: dict(obj["entries"]))
        notices = tuple(Notification(notice["name"], notice["body"]) for notice in data["notifications"])
        return Outcome(data["body"], notices, data["ret_code"])
