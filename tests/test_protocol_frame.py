import unittest


class FrameTests(unittest.TestCase):
    def setUp(self):
        try:
            from starfall_server import protocol
        except ImportError as exc:
            self.fail(f"Missing protocol package: {exc}")
        self.protocol = protocol

    def test_frame_has_two_big_endian_unsigned_words(self):
        p = self.protocol
        self.assertEqual(p.encode_frame(1401, b"x"), bytes.fromhex("0000000100000579") + b"x")
        self.assertEqual(p.encode_frame(0xFFFFFFFF, b""), bytes.fromhex("00000000ffffffff"))

    def test_stream_reassembles_one_byte_at_a_time(self):
        p = self.protocol
        decoder = p.FrameDecoder()
        wire = bytes.fromhex("0000000300000579") + b"xyz"
        for byte in wire[:-1]:
            self.assertEqual(decoder.feed(bytes([byte])), [])
        self.assertEqual(decoder.feed(wire[-1:]), [p.Frame(1401, b"xyz")])
        decoder.finish()

    def test_coalesced_and_empty_frames_preserve_order(self):
        p = self.protocol
        first = p.encode_frame(401, b"")
        second = p.encode_frame(101402, b"bc")
        third = p.encode_frame(1301, b"d")
        decoder = p.FrameDecoder(max_body_size=2)
        self.assertEqual(
            decoder.feed(first + second + third[:8]),
            [p.Frame(401, b""), p.Frame(101402, b"bc")],
        )
        self.assertEqual(decoder.feed(third[8:]), [p.Frame(1301, b"d")])
        decoder.finish()

    def test_oversized_header_is_rejected_without_waiting_for_body(self):
        p = self.protocol
        decoder = p.FrameDecoder(max_body_size=2)
        with self.assertRaisesRegex(ValueError, "size"):
            decoder.feed(bytes.fromhex("0000000300000579"))
        with self.assertRaises(ValueError):
            decoder.feed(p.encode_frame(1, b""))

    def test_end_of_stream_rejects_truncated_header_and_body(self):
        p = self.protocol
        packet = bytes.fromhex("0000000300000579") + b"xyz"
        for truncated in (packet[:4], packet[:-1]):
            with self.subTest(truncated=truncated):
                decoder = p.FrameDecoder()
                self.assertEqual(decoder.feed(truncated), [])
                with self.assertRaisesRegex(ValueError, "truncated"):
                    decoder.finish()

    def test_encoder_rejects_unrepresentable_command_and_large_payload(self):
        p = self.protocol
        for invalid in (-1, True, 1 << 32):
            with self.subTest(command=invalid), self.assertRaises(ValueError):
                p.encode_frame(invalid, b"")
        with self.assertRaisesRegex(ValueError, "size"):
            p.encode_frame(1, b"\x00" * ((1 << 20) + 1))
