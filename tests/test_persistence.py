import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path

from starfall_server.application import Application
from starfall_server.models import RequestContext


class PersistenceTests(unittest.TestCase):
    def setUp(self):
        self.data_dir = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.app = Application(self.data_dir)
        self.addCleanup(self.app.close)

    def dispatch(self, command, sequence, *, app=None, slot="demo", session="test"):
        message = {"cardId": 900001, "itemUid2Count": {9007199254740993: 1}} if command == 1402 else {}
        return (app or self.app).dispatch(command, message, RequestContext(slot, session, sequence))

    def inspect_slot(self):
        with closing(sqlite3.connect(self.data_dir / "state.sqlite3")) as database:
            return database.execute(
                "SELECT rules_version, card_sync_key, item_sync_key, upgrade_count FROM slots WHERE slot_id = 'demo'"
            ).fetchone()

    def reopen(self):
        self.app.close()
        self.app = Application(self.data_dir)
        self.addCleanup(self.app.close)

    def test_reopen_retains_progress_sync_keys_responses_and_exact_ids(self):
        original = self.dispatch(1402, 1)
        self.assertEqual(original.ret_code, 0)
        cards = self.dispatch(1401, 2)
        items = self.dispatch(1301, 3)
        self.reopen()
        self.assertEqual(self.dispatch(1402, 1), original)
        self.assertEqual(self.dispatch(1401, 1, session="restart"), cards)
        self.assertEqual(self.dispatch(1301, 2, session="restart"), items)
        self.assertEqual(items.body["items"][0]["itemUid"], 9007199254740993)
        self.assertEqual(self.inspect_slot(), ("synthetic-v1", 2, 2, 1))

    def test_real_sql_failure_during_receipt_insert_rolls_back_every_change(self):
        before_cards = self.dispatch(1401, 1)
        before_items = self.dispatch(1301, 1)
        self.assertEqual((before_cards.ret_code, before_items.ret_code), (0, 0))
        with closing(sqlite3.connect(self.data_dir / "state.sqlite3")) as database:
            database.execute("""
                CREATE TRIGGER fail_upgrade_receipt BEFORE INSERT ON receipts
                WHEN NEW.command = 1402
                BEGIN SELECT RAISE(ABORT, 'test failure after attempted writes'); END
            """)
            database.commit()
        outcome = self.dispatch(1402, 2)
        self.assertNotEqual(outcome.ret_code, 0)
        self.assertEqual((outcome.body, outcome.notifications), ({}, ()))
        self.reopen()
        self.assertEqual(self.dispatch(1401, 3), before_cards)
        self.assertEqual(self.dispatch(1301, 3), before_items)
        self.assertEqual(self.inspect_slot(), ("synthetic-v1", 1, 1, 0))
        with closing(sqlite3.connect(self.data_dir / "state.sqlite3")) as database:
            self.assertEqual(database.execute("SELECT COUNT(*) FROM receipts WHERE command = 1402").fetchone(), (0,))
            database.execute("DROP TRIGGER fail_upgrade_receipt")
            database.commit()
        self.assertEqual(self.dispatch(1402, 2).ret_code, 0)
        self.assertEqual(self.inspect_slot(), ("synthetic-v1", 2, 2, 1))

    def test_invalid_upgrade_does_not_seed_the_requested_slot_or_write_a_receipt(self):
        # Seed another slot first so the first material UID is foreign to the newly requested slot.
        self.assertEqual(self.dispatch(1301, 1, slot="seeded").ret_code, 0)
        rejected = self.dispatch(1402, 1, slot="never-created", session="failed-once")
        self.assertNotEqual(rejected.ret_code, 0)
        with closing(sqlite3.connect(self.data_dir / "state.sqlite3")) as database:
            self.assertEqual(database.execute("SELECT slot_id FROM slots").fetchall(), [("seeded",)])
            self.assertEqual(database.execute("SELECT COUNT(*) FROM receipts").fetchone(), (1,))

    def test_duplicate_upgrades_from_different_threads_and_connections_commit_once(self):
        second = Application(self.data_dir)
        self.addCleanup(second.close)
        with ThreadPoolExecutor(max_workers=8) as pool:
            requests = [pool.submit(self.dispatch, 1402, 1, app=app) for app in (self.app, second) * 4]
            outcomes = [request.result() for request in requests]
        self.assertEqual(outcomes[0].ret_code, 0)
        self.assertEqual(outcomes, [outcomes[0]] * len(outcomes))
        self.assertEqual(self.inspect_slot(), ("synthetic-v1", 2, 2, 1))


if __name__ == "__main__":
    unittest.main()
