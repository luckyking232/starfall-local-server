import unittest


class WireInspectionTests(unittest.TestCase):
    def setUp(self):
        try:
            from starfall_server.protocol.wire import inspect_fields
        except ImportError as exc:
            self.fail(f"Missing raw wire inspection: {exc}")
        self.inspect = inspect_fields

    def test_unknown_and_duplicate_fields_retain_order_and_fixed_bytes(self):
        payload = bytes.fromhex("25000180ff 090807060504030201 20ac02 7a0200ff 2504050607")
        fields = self.inspect(payload)
        self.assertEqual(
            [(field.number, field.wire_type, field.value) for field in fields],
            [
                (4, 5, bytes.fromhex("000180ff")),
                (1, 1, bytes.fromhex("0807060504030201")),
                (4, 0, 300),
                (15, 2, b"\x00\xff"),
                (4, 5, bytes.fromhex("04050607")),
            ],
        )

    def test_uint64_max_varint_is_exact(self):
        field, = self.inspect(bytes.fromhex("08 ffffffffffffffffff01"))
        self.assertEqual(field.value, (1 << 64) - 1)

    def test_invalid_or_truncated_wire_is_rejected(self):
        invalid = {
            "missing tag": b"\x80",
            "field zero": b"\x00",
            "field above protobuf limit": bytes.fromhex("8080808010"),
            "illegal wire type 6": b"\x0e",
            "illegal wire type 7": b"\x0f",
            "partial varint": b"\x08\x80",
            "varint exceeds 64 bits": b"\x08" + b"\xff" * 9 + b"\x02",
            "eleven-byte varint": b"\x08" + b"\x80" * 10 + b"\x00",
            "short fixed64": b"\x09\x00\x00",
            "short fixed32": b"\x0d\x00\x00",
            "short length field": b"\x0a\x02\x01",
            "unbounded declared length": bytes.fromhex("0a80808080808080808001"),
            "open group": b"\x0b",
            "mismatched group end": b"\x0b\x14",
            "unmatched group end": b"\x0c",
            "too many nested groups": b"\x0b" * 100 + b"\x0c" * 100,
        }
        for case, payload in invalid.items():
            with self.subTest(case=case), self.assertRaises(ValueError):
                self.inspect(payload)

    def test_legacy_unknown_group_retains_its_wire_content(self):
        first, second = self.inspect(bytes.fromhex("0b15000000001b20011c0c 1002"))
        self.assertEqual((first.number, first.wire_type, first.value), (1, 3, bytes.fromhex("15000000001b20011c")))
        self.assertEqual((second.number, second.wire_type, second.value), (2, 0, 2))

    def test_oversized_input_is_rejected_before_inspection(self):
        with self.assertRaisesRegex(ValueError, "size"):
            self.inspect(b"\x08\x00" * ((1 << 19) + 1))
