import tempfile
import unittest

from starfall_server.application import Application
from starfall_server.models import RequestContext


FIRST_CARD = 900001
SECOND_CARD = 900002
MATERIAL = 910001
OTHER_MATERIAL = 910002
COIN = 910003
FIRST_UID = 9007199254740993


class ApplicationTests(unittest.TestCase):
    def setUp(self):
        data_dir = self.enterContext(tempfile.TemporaryDirectory())
        self.app = Application(data_dir)
        self.addCleanup(self.app.close)

    def dispatch(self, command, message, sequence, *, session="test", slot="demo"):
        return self.app.dispatch(command, message, RequestContext(slot, session, sequence))

    def upgrade(self, sequence, *, card=FIRST_CARD, spends=None, **context):
        return self.dispatch(
            1402,
            {"cardId": card, "itemUid2Count": {FIRST_UID: 1} if spends is None else spends},
            sequence,
            **context,
        )

    def test_reads_distinct_synthetic_cards_and_exact_int64_item_ids(self):
        cards = self.dispatch(1401, {"syncKey": 0}, 1)
        items = self.dispatch(1301, {}, 1)
        self.assertEqual((cards.ret_code, items.ret_code), (0, 0))
        self.assertEqual(cards.body["syncKey"], 1)
        self.assertEqual(items.body["syncKey"], 1)
        rows = cards.body["cardList"]
        self.assertEqual([(c["cardId"], c["level"]) for c in rows], [(FIRST_CARD, 1), (SECOND_CARD, 3)])
        self.assertNotEqual(rows[0]["cardUid"], rows[1]["cardUid"])
        self.assertNotEqual(rows[0]["attributes"], rows[1]["attributes"])
        self.assertEqual(items.body["items"][0]["itemUid"], FIRST_UID)
        self.assertEqual([i["uin"] for i in items.body["items"]], [rows[0]["uin"]] * 3)

    def test_upgrade_updates_the_selected_card_and_reports_the_committed_inventory(self):
        before = self.dispatch(1401, {}, 1).body
        result = self.upgrade(2)
        self.assertEqual(result.ret_code, 0)
        update = result.body["updateInfo"]
        cards = self.dispatch(1401, {}, 3).body
        items = self.dispatch(1301, {}, 4).body
        first, second = cards["cardList"]
        self.assertEqual(update["cardId"], FIRST_CARD)
        self.assertEqual(first["level"], 2)
        self.assertEqual(update["basic"], {1: first["level"], 6: first["power"], 7: 20})
        self.assertEqual(first["exp"], 20)
        self.assertEqual(update["attributes"], first["attributes"])
        self.assertEqual(second, before["cardList"][1])
        self.assertEqual(update["syncKey"], cards["syncKey"])
        self.assertEqual([n.name for n in result.notifications], ["SyncItemsRsp"])
        notice = result.notifications[0].body
        self.assertEqual((notice["lastSyncKey"], notice["syncKey"], notice["cliReq"]), (1, 2, False))
        self.assertEqual(notice["delItemUidLst"], [])
        balances = {i["itemId"]: i for i in items["items"]}
        self.assertEqual({item_id: balances[item_id]["count"] for item_id in balances}, {
            MATERIAL: 39, OTHER_MATERIAL: 20, COIN: 195,
        })
        self.assertEqual(notice["items"], [balances[MATERIAL], balances[COIN]])

    def test_different_material_counts_and_repeated_upgrades_use_current_state(self):
        self.assertEqual(self.upgrade(1).ret_code, 0)
        second = self.upgrade(2, card=SECOND_CARD, spends={FIRST_UID: 2, FIRST_UID + 1: 1})
        self.assertEqual(second.ret_code, 0)
        self.assertEqual(second.body["updateInfo"]["basic"][1], 7)
        self.assertEqual(second.body["updateInfo"]["basic"][7], 0)
        first = self.upgrade(3)
        self.assertEqual(first.body["updateInfo"]["basic"][1], 3)
        self.assertEqual(first.body["updateInfo"]["basic"][7], 40)
        items = self.dispatch(1301, {}, 4).body["items"]
        self.assertEqual({i["itemId"]: i["count"] for i in items}, {MATERIAL: 36, OTHER_MATERIAL: 19, COIN: 175})

    def test_successful_replay_preserves_the_first_snapshot_and_rejects_changed_payload(self):
        original_read = self.dispatch(1401, {}, 1)
        original_upgrade = self.upgrade(1)
        self.assertEqual(original_upgrade.ret_code, 0)
        next_upgrade = self.upgrade(1, session="later")
        self.assertEqual(next_upgrade.ret_code, 0)
        self.assertEqual(next_upgrade.body["updateInfo"]["basic"][1], 3)
        self.assertEqual(self.upgrade(1), original_upgrade)
        self.assertEqual(self.dispatch(1401, {}, 1), original_read)
        self.assertNotEqual(self.dispatch(1401, {"syncKey": 1}, 1).ret_code, 0)
        self.assertNotEqual(self.upgrade(1, spends={FIRST_UID: 2}).ret_code, 0)
        items = self.dispatch(1301, {}, 2).body
        self.assertEqual(items["syncKey"], 3)
        self.assertEqual(items["items"][0]["count"], 38)

    def test_slot_isolation_rejects_a_material_uid_owned_by_another_slot(self):
        demo = self.dispatch(1301, {}, 1)
        other = self.dispatch(1301, {}, 1, slot="decoy")
        self.assertEqual((demo.ret_code, other.ret_code), (0, 0))
        other_uid = other.body["items"][0]["itemUid"]
        self.assertNotEqual(other_uid, demo.body["items"][0]["itemUid"])
        self.assertNotEqual(self.upgrade(2, slot="decoy").ret_code, 0)
        self.assertEqual(self.upgrade(2, spends={other_uid: 2}, slot="decoy").ret_code, 0)
        self.assertEqual(self.dispatch(1301, {}, 3).body, demo.body)
        self.assertEqual(self.dispatch(1301, {}, 3, slot="decoy").body["items"][0]["count"], 38)

    def test_invalid_and_insufficient_inputs_leave_items_and_cards_unchanged(self):
        before_cards = self.dispatch(1401, {}, 1).body
        before_items = self.dispatch(1301, {}, 1).body
        for card, spends in (
            (1, {FIRST_UID: 1}), (True, {FIRST_UID: 1}), (FIRST_CARD, {}),
            (FIRST_CARD, {FIRST_UID: 0}), (FIRST_CARD, {FIRST_UID: -1}),
            (FIRST_CARD, {FIRST_UID: 1.0}), (FIRST_CARD, {FIRST_UID: True}),
            (FIRST_CARD, {str(FIRST_UID): 1}), (FIRST_CARD, {0: 1}),
            (FIRST_CARD, {2**63: 1}), (FIRST_CARD, {FIRST_UID: 2**31}),
            (FIRST_CARD, {FIRST_UID: 41}), (FIRST_CARD, {FIRST_UID + 99: 1}),
            (FIRST_CARD, {FIRST_UID + 2: 1}),
            (FIRST_CARD, {FIRST_UID: 1, FIRST_UID + 1: 21}),
            (FIRST_CARD, {FIRST_UID: 40, FIRST_UID + 1: 1}),
        ):
            with self.subTest(card=card, spends=spends):
                rejected = self.upgrade(2, card=card, spends=spends)
                self.assertNotEqual(rejected.ret_code, 0)
                self.assertEqual((rejected.body, rejected.notifications), ({}, ()))
        self.assertEqual(self.dispatch(1401, {}, 3).body, before_cards)
        self.assertEqual(self.dispatch(1301, {}, 3).body, before_items)
        self.assertEqual(self.upgrade(2).ret_code, 0)

    def test_rejects_invalid_request_context_and_explicitly_rejects_unknown_command(self):
        for seq in (0, -1, True, 1.0, "1", 2**63):
            self.assertNotEqual(self.dispatch(1401, {}, seq).ret_code, 0)
        for slot in ("", "..", "../escape", "space slot", "a/b", "x" * 65):
            self.assertNotEqual(self.dispatch(1401, {}, 1, slot=slot).ret_code, 0)
        self.assertNotEqual(self.dispatch(1401, {}, 1, session="").ret_code, 0)
        unsupported = self.dispatch(9999, {}, 1)
        self.assertEqual((unsupported.ret_code, unsupported.body, unsupported.notifications), (-1000, {}, ()))
        self.assertEqual(self.dispatch(1401, {}, 1).ret_code, 0)

    def test_depleted_item_is_deleted_from_the_inventory_snapshot(self):
        result = self.upgrade(1, spends={FIRST_UID: 40})
        self.assertEqual(result.ret_code, 0)
        notice = result.notifications[0].body
        self.assertEqual(notice["items"], [])
        self.assertEqual(notice["delItemUidLst"], [FIRST_UID, FIRST_UID + 2])
        self.assertEqual([i["itemId"] for i in self.dispatch(1301, {}, 2).body["items"]], [OTHER_MATERIAL])

    def test_receipt_canonicalizes_map_order_without_losing_integer_keys(self):
        outcome = self.upgrade(1, spends={FIRST_UID: 1, FIRST_UID + 1: 1})
        reordered = self.upgrade(1, spends={FIRST_UID + 1: 1, FIRST_UID: 1})
        self.assertEqual(outcome.ret_code, 0)
        self.assertEqual(reordered, outcome)
        self.assertTrue(all(type(key) is int for key in reordered.body["updateInfo"]["basic"]))


if __name__ == "__main__":
    unittest.main()
