import unittest

from starfall_server import protocol


UID = (1 << 53) + 1
ITEM = {"itemUid": UID, "uin": UID + 2, "count": UID + 3, "itemId": 10, "expireStamp": 0xFFFFFFFF}


def _envelope(head: bytes, body: bytes) -> bytes:
    """Build short synthetic malformed-packet cases independently of the codec."""
    return bytes((0x0A, len(head))) + head + bytes((0x12, len(body))) + body


class EnvelopeTests(unittest.TestCase):
    def setUp(self):
        for name in ("DecodedEnvelope", "encode_envelope", "decode_envelope", "command_for_name", "UnsupportedCommand"):
            self.assertTrue(hasattr(protocol, name), f"Missing protocol export: {name}")

    def test_registered_commands_use_original_wire_ids(self):
        expected = {
            "GetItemsReq": 1301,
            "GetItemsRsp": 101301,
            "GetAllCardsReq": 1401,
            "GetAllCardsRsp": 101401,
            "LevelupCardReq": 1402,
            "LevelupCardRsp": 101402,
            "CardUpdateNotify": 401,
            "SyncItemsRsp": 101302,
        }
        self.assertEqual({name: protocol.command_for_name(name) for name in expected}, expected)
        with self.assertRaises(KeyError):
            protocol.command_for_name("CardUpdate")

    def test_levelup_request_golden_preserves_int64_map_key(self):
        body = {"cardId": 42, "itemUid2Count": {UID: 2}}
        payload = bytes.fromhex("0a0508fa0a1807 120f082a120b0881808080808080101002")
        self.assertEqual(protocol.encode_envelope(1402, 7, body), payload)
        self.assertEqual(protocol.decode_envelope(1402, payload), protocol.DecodedEnvelope(1402, 7, 0, body))

    def test_negative_retcode_preserves_original_signed_int32(self):
        payload = bytes.fromhex("0a11089a9806180720f9ffffffffffffffff01 1200")
        self.assertEqual(protocol.encode_envelope(101402, 7, {}, -7), payload)
        self.assertEqual(protocol.decode_envelope(101402, payload), protocol.DecodedEnvelope(101402, 7, -7, {}))

    def test_empty_request_and_omitted_proto3_defaults(self):
        payload = bytes.fromhex("0a0308950a")
        self.assertEqual(protocol.decode_envelope(1301, payload), protocol.DecodedEnvelope(1301, 0, 0, {}))
        self.assertEqual(protocol.encode_envelope(1301, 0, {}), payload + b"\x12\x00")

    def test_cards_request_sync_key_golden(self):
        payload = bytes.fromhex("0a0508f90a180b 1209088180808080808010")
        self.assertEqual(protocol.encode_envelope(1401, 11, {"syncKey": UID}), payload)
        self.assertEqual(protocol.decode_envelope(1401, payload).body, {"syncKey": UID})

    def test_full_card_response_and_notification_keep_original_nested_fields(self):
        card = {
            "cardUid": UID, "uin": UID + 1, "cardId": 42, "level": 7,
            "quality": 2, "grade": 1, "power": 150, "exp": 9,
            "skill2Level": {1: 2}, "gradeUpSkills": {2: 3}, "attributes": {7: -30},
            "fashionId": 3, "ownFashionIds": {3: UID + 2},
            "wearBadgeUids": [UID + 3, UID + 4], "badgeSuitIds": [4, 5],
            "badgeAttributes": ["7:3:1", "数値"], "badgeId2Levels": {7: 1},
            "focus": False, "handBookReward": True,
        }
        messages = {
            101401: {"cardList": [card], "syncKey": UID},
            401: {"addCardList": [card], "delCardUidList": [UID + 5], "syncKey": UID + 1},
        }
        for command, body in messages.items():
            with self.subTest(command=command):
                self.assertEqual(protocol.decode_envelope(command, protocol.encode_envelope(command, 0, body)).body, body)

    def test_item_response_and_notification_keep_int64_counts_and_sync_keys(self):
        messages = {
            101301: {"items": [ITEM], "syncKey": UID},
            101302: {"items": [ITEM], "delItemUidLst": [UID + 4], "syncKey": UID + 1,
                     "cliReq": False, "lastSyncKey": UID},
        }
        for command, body in messages.items():
            with self.subTest(command=command):
                self.assertEqual(protocol.decode_envelope(command, protocol.encode_envelope(command, 7, body)).body, body)

    def test_card_update_response_tracks_nested_map_field_numbers(self):
        body = {"updateInfo": {"cardId": 42, "basic": {1: 4}, "syncKey": UID}}
        payload = bytes.fromhex("0a06089a98061807 12130a11082a120408011004308180808080808010")
        self.assertEqual(protocol.encode_envelope(101402, 7, body), payload)
        self.assertEqual(protocol.decode_envelope(101402, payload).body, body)

    def test_repeated_numeric_fields_accept_packed_and_unpacked_wire_types(self):
        payload = _envelope(bytes.fromhex("089103"), bytes.fromhex("1007 1202090b 100d 180c"))
        self.assertEqual(protocol.decode_envelope(401, payload).body, {"delCardUidList": [7, 9, 11, 13], "syncKey": 12})

    def test_unknown_fields_in_msg_head_and_typed_body_are_tolerated(self):
        head = bytes.fromhex("08f90a 188080808000 9501000180ff")
        body = bytes.fromhex("0802 110807060504030201")
        payload = bytes.fromhex("3803") + _envelope(head, body) + bytes.fromhex("1d01000000")
        self.assertEqual(protocol.decode_envelope(1401, payload), protocol.DecodedEnvelope(1401, 0, 0, {"syncKey": 2}))

    def test_duplicate_body_map_entries_keep_latest_and_use_proto3_defaults(self):
        head = bytes.fromhex("08fa0a")
        body = bytes.fromhex("082a 120408011002 12020801 12021009")
        self.assertEqual(protocol.decode_envelope(1402, _envelope(head, body)).body,
                         {"cardId": 42, "itemUid2Count": {1: 0, 0: 9}})

    def test_envelope_rejects_missing_duplicate_or_mismatched_critical_fields(self):
        head = bytes.fromhex("08fa0a1801")
        invalid = {
            "missing head": b"\x12\x00",
            "missing cmd": _envelope(b"\x18\x01", b""),
            "duplicate head": _envelope(head, b"") + b"\x0a\x00",
            "duplicate body": _envelope(head, b"") + b"\x12\x00",
            "duplicate cmd": _envelope(head + b"\x08\xfa\x0a", b""),
            "duplicate sequence": _envelope(head + b"\x18\x02", b""),
            "duplicate retCode": _envelope(head + b"\x20\x00\x20\x00", b""),
            "mismatched cmd": _envelope(b"\x08\xf9\x0a", b""),
            "oversized sequence": _envelope(b"\x08\xfa\x0a\x18\x80\x80\x80\x80\x10", b""),
            "wrong Head type": b"\x08\x01",
            "wrong Body type": b"\x0a\x03\x08\xfa\x0a\x10\x00",
            "wrong sequence type": _envelope(b"\x08\xfa\x0a\x1a\x00", b""),
            "truncated envelope": _envelope(head, b"\x08\x01")[:-1],
            "truncated typed message": _envelope(head, b"\x12\x02\x00"),
            "oversized payload": b"\x00" * ((1 << 20) + 1),
        }
        for case, payload in invalid.items():
            with self.subTest(case=case), self.assertRaises(ValueError):
                protocol.decode_envelope(1402, payload)

    def test_invalid_known_typed_fields_are_errors(self):
        malformed = [
            (1402, _envelope(bytes.fromhex("08fa0a"), b"\x0a\x00")),
            (1402, _envelope(bytes.fromhex("08fa0a"), bytes.fromhex("088080808008"))),
            (101302, _envelope(bytes.fromhex("08b69706"), b"\x20\x02")),
            (101401, _envelope(bytes.fromhex("08999806"), bytes.fromhex("0a04820101ff"))),
        ]
        for command, payload in malformed:
            with self.subTest(command=command), self.assertRaises(ValueError):
                protocol.decode_envelope(command, payload)

    def test_encoder_rejects_invalid_typed_values(self):
        cases = [
            (1402, True, {}, 0),
            (1402, 1 << 32, {}, 0),
            (1402, 1, {}, -(1 << 31) - 1),
            (1402, 1, {"cardId": True}, 0),
            (1402, 1, {"cardId": 1 << 31}, 0),
            (1402, 1, {"unknown": 1}, 0),
            (1402, 1, {"itemUid2Count": {str(UID): 1}}, 0),
            (1402, 1, {"itemUid2Count": {1 << 63: 1}}, 0),
            (1402, 1, {"itemUid2Count": []}, 0),
            (101302, 1, {"cliReq": 1}, 0),
            (101301, 1, {"items": {}}, 0),
            (101401, 1, {"cardList": [{"badgeAttributes": ["x" * (1 << 20)]}]}, 0),
        ]
        for command, sequence, body, code in cases:
            with self.subTest(command=command, sequence=sequence, field=tuple(body)), self.assertRaises(ValueError):
                protocol.encode_envelope(command, sequence, body, code)

    def test_signed_boundaries_preserve_distinct_int64_keys(self):
        body = {"cardId": -(1 << 31), "itemUid2Count": {-(1 << 63): -1, (1 << 63) - 1: (1 << 31) - 1}}
        payload = protocol.encode_envelope(1402, 0xFFFFFFFF, body, -(1 << 31))
        self.assertEqual(protocol.decode_envelope(1402, payload), protocol.DecodedEnvelope(1402, 0xFFFFFFFF, -(1 << 31), body))

    def test_unknown_request_reports_sequence_after_envelope_validation(self):
        head = bytes.fromhex("08e7071815")
        with self.assertRaises(protocol.UnsupportedCommand) as raised:
            protocol.decode_envelope(999, _envelope(head, b""))
        self.assertEqual((raised.exception.command, raised.exception.sequence), (999, 21))
        with self.assertRaises(ValueError) as malformed:
            protocol.decode_envelope(999, _envelope(head + b"\x18\x05", b""))
        self.assertNotIsInstance(malformed.exception, protocol.UnsupportedCommand)

    def test_unknown_error_response_only_allows_empty_nonzero_errors(self):
        payload = protocol.encode_envelope(100999, 21, {}, -1)
        self.assertEqual(protocol.decode_envelope(100999, payload), protocol.DecodedEnvelope(100999, 21, -1, {}))
        with self.assertRaises(protocol.UnsupportedCommand):
            protocol.encode_envelope(100999, 21, {})
        with self.assertRaises(protocol.UnsupportedCommand):
            protocol.encode_envelope(100999, 21, {"anything": True}, -1)
        with self.assertRaises(protocol.UnsupportedCommand):
            protocol.encode_envelope(999, 21, {}, -1)
        head = bytes.fromhex("088795061815")
        with self.assertRaises(protocol.UnsupportedCommand):
            protocol.decode_envelope(100999, _envelope(head, b""))
