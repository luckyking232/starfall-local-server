import importlib.util
import socket
import struct
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch

from starfall_server.protocol import FrameDecoder, decode_envelope, encode_envelope, encode_frame


class ProtocolPeer:
    def __init__(self, port):
        self.socket = socket.create_connection(("127.0.0.1", port), timeout=3)
        self.socket.settimeout(3)
        self.decoder = FrameDecoder()
        self.pending = []

    def close(self):
        self.socket.close()

    def receive(self):
        while not self.pending:
            chunk = self.socket.recv(65536)
            if not chunk:
                raise EOFError("gateway closed")
            self.pending.extend(self.decoder.feed(chunk))
        frame = self.pending.pop(0)
        return decode_envelope(frame.command, frame.payload)

    def call(self, command, sequence, body, fragmented=False):
        packet = encode_frame(command, encode_envelope(command, sequence, body))
        if fragmented:
            for byte in packet:
                self.socket.sendall(bytes([byte]))
        else:
            self.socket.sendall(packet)
        notifications = []
        while True:
            result = self.receive()
            if result.command == command + 100000:
                return result, notifications
            notifications.append(result)


class GatewayTests(unittest.TestCase):
    def setUp(self):
        path = Path(__file__).resolve().parents[1] / "core/starfall_server/gateway.py"
        self.assertTrue(path.is_file(), "shared TCP gateway has not been implemented")
        from starfall_server.gateway import LocalServer
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.server = LocalServer(self.temporary.name)
        self.server.start()
        self.addCleanup(self.server.stop)

    def peer(self):
        peer = ProtocolPeer(self.server.port)
        self.addCleanup(peer.close)
        return peer

    def test_fragmented_read_upgrade_and_inventory_notice_use_the_same_state(self):
        peer = self.peer()
        cards, _ = peer.call(1401, 1, {}, fragmented=True)
        items, _ = peer.call(1301, 2, {})
        material = next(item for item in items.body["items"] if item["itemId"] == 910001)
        self.assertGreater(material["itemUid"], 2**53)
        target = cards.body["cardList"][0]
        upgraded, notices = peer.call(1402, 3, {"cardId": target["cardId"], "itemUid2Count": {material["itemUid"]: 1}})
        self.assertEqual(upgraded.ret_code, 0)
        self.assertEqual([notice.command for notice in notices], [101302])
        current, _ = peer.call(1401, 4, {})
        inventory, _ = peer.call(1301, 5, {})
        self.assertGreater(current.body["cardList"][0]["level"], target["level"])
        count = next(row["count"] for row in inventory.body["items"] if row["itemUid"] == material["itemUid"])
        self.assertEqual(count, material["count"] - 1)

    def test_coalesced_requests_receive_ordered_independent_responses(self):
        peer = self.peer()
        peer.socket.sendall(encode_frame(1301, encode_envelope(1301, 10, {})) + encode_frame(1401, encode_envelope(1401, 11, {})))
        results = [peer.receive(), peer.receive()]
        self.assertEqual([(result.command, result.sequence) for result in results], [(101301, 10), (101401, 11)])

    def test_retry_and_conflicting_payload_do_not_double_mutate(self):
        peer = self.peer()
        items, _ = peer.call(1301, 1, {})
        material = next(item for item in items.body["items"] if item["itemId"] == 910001)
        body = {"cardId": 900001, "itemUid2Count": {material["itemUid"]: 1}}
        first = peer.call(1402, 2, body)
        self.assertEqual(peer.call(1402, 2, body), first)
        conflict, _ = peer.call(1402, 2, {"cardId": 900002, "itemUid2Count": {material["itemUid"]: 1}})
        self.assertNotEqual(conflict.ret_code, 0)
        inventory, _ = peer.call(1301, 3, {})
        self.assertEqual(next(row["count"] for row in inventory.body["items"] if row["itemUid"] == material["itemUid"]), material["count"] - 1)

    def test_new_connection_sequence_and_restart_retain_committed_progress(self):
        first = self.peer()
        items, _ = first.call(1301, 1, {})
        material = next(item for item in items.body["items"] if item["itemId"] == 910001)
        body = {"cardId": 900001, "itemUid2Count": {material["itemUid"]: 1}}
        self.assertEqual(first.call(1402, 2, body)[0].ret_code, 0)
        second = self.peer()
        self.assertEqual(second.call(1402, 2, body)[0].ret_code, 0)
        state, _ = second.call(1401, 3, {})
        self.server.stop()
        self.server.start()
        reopened, _ = self.peer().call(1401, 3, {})
        self.assertEqual(reopened.body, state.body)

    def test_restart_rejects_a_connection_accepted_before_stop(self):
        self.server.stop()
        accepted = threading.Event()
        release_accept = threading.Event()
        real_accept = socket.socket.accept

        def pause_first_accept(listener):
            connection = real_accept(listener)
            if not accepted.is_set():
                accepted.set()
                release_accept.wait()
            return connection

        with patch.object(socket.socket, "accept", pause_first_accept), ThreadPoolExecutor(2) as calls:
            self.server.start()
            try:
                old_peer = self.peer()
                self.assertTrue(accepted.wait(3), "old listener did not accept the socket")
                stopped = calls.submit(self.server.stop)
                self.assertTrue(self.server._stopping.wait(3), "stop did not begin")
                restarted = calls.submit(self.server.start)
                # Hold accept beyond stop's bounded join. It must not admit the peer after restart.
                stopped.result(timeout=5)
                restarted.result(timeout=5)
            finally:
                release_accept.set()

        try:
            response, _ = old_peer.call(1401, 1, {})
        except (EOFError, ConnectionError):
            pass
        else:
            self.fail(f"old peer returned ret_code={response.ret_code} after restart")
        self.assertEqual(self.peer().call(1401, 1, {})[0].ret_code, 0)

    def test_unknown_request_has_a_nonzero_response_and_session_stays_usable(self):
        peer = self.peer()
        peer.socket.sendall(encode_frame(9999, bytes.fromhex("0a05088f4e1807")))
        error = peer.receive()
        self.assertEqual((error.command, error.sequence), (109999, 7))
        self.assertNotEqual(error.ret_code, 0)
        self.assertEqual(peer.call(1401, 8, {})[0].ret_code, 0)

    def test_malformed_connection_does_not_stop_the_listener(self):
        malformed = self.peer()
        malformed.socket.sendall(encode_frame(1401, b"\x0a\xff"))
        self.assertEqual(malformed.socket.recv(1), b"")
        self.assertEqual(self.peer().call(1401, 1, {})[0].ret_code, 0)
        port = self.server.port
        self.server.stop()
        with self.assertRaises(ConnectionRefusedError):
            with socket.create_connection(("127.0.0.1", port), timeout=4):
                pass

    def test_session_thread_start_failure_drops_only_that_connection(self):
        real_start = threading.Thread.start
        failed_start = threading.Event()

        def start_thread(thread):
            if thread.name == "starfall-session" and not failed_start.is_set():
                failed_start.set()
                raise RuntimeError("synthetic session thread start failure")
            real_start(thread)

        with patch.object(threading.Thread, "start", start_thread):
            with patch.object(threading, "excepthook"):
                with socket.create_connection(("127.0.0.1", self.server.port), timeout=4) as client:
                    self.assertTrue(failed_start.wait(4))
                    self.assertEqual(client.recv(1), b"")
                self.assertEqual(self.peer().call(1401, 1, {})[0].ret_code, 0)
        self.server.stop()
        self.server.start()
        self.assertEqual(self.peer().call(1401, 2, {})[0].ret_code, 0)

    def test_valid_upgrade_before_fatal_suffix_is_delivered_once(self):
        peer = self.peer()
        items, _ = peer.call(1301, 1, {})
        material = next(item for item in items.body["items"] if item["itemId"] == 910001)
        payload = encode_envelope(1402, 2, {"cardId": 900001, "itemUid2Count": {material["itemUid"]: 1}})
        peer.socket.sendall(encode_frame(1402, payload) + struct.pack(">II", 1048577, 1301))
        delivered = [peer.receive(), peer.receive()]
        self.assertEqual([message.command for message in delivered], [101302, 101402])
        self.assertEqual(delivered[-1].ret_code, 0)
        self.assertEqual(peer.socket.recv(1), b"")
        current, _ = self.peer().call(1301, 1, {})
        self.assertEqual(next(row["count"] for row in current.body["items"] if row["itemUid"] == material["itemUid"]), material["count"] - 1)


if __name__ == "__main__":
    unittest.main()
