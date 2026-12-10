"""Development protocol peer, also used by the App's shared-core diagnostics."""
import socket

from .protocol import FrameDecoder, decode_envelope, encode_envelope, encode_frame


class ProtocolClient:
    def __init__(self, port):
        self._socket = socket.create_connection(("127.0.0.1", port), timeout=5)
        self._socket.settimeout(5)
        self._decoder = FrameDecoder()
        self._pending = []
        self._sequence = 0

    def close(self):
        self._socket.close()

    def __enter__(self):
        return self

    def __exit__(self, *args):
        self.close()

    def call(self, command, body):
        self._sequence += 1
        sequence = self._sequence
        self._socket.sendall(encode_frame(command, encode_envelope(command, sequence, body)))
        notices = []
        while True:
            while not self._pending:
                chunk = self._socket.recv(65536)
                if not chunk:
                    self._decoder.finish()
                    raise ConnectionError("local server disconnected before its response")
                self._pending.extend(self._decoder.feed(chunk))
            frame = self._pending.pop(0)
            result = decode_envelope(frame.command, frame.payload)
            if result.command == command + 100000:
                if result.sequence != sequence:
                    raise ValueError("local response sequence mismatch")
                return result, notices
            notices.append(result)


def snapshot(client):
    cards, _ = client.call(1401, {})
    items, _ = client.call(1301, {})
    if cards.ret_code or items.ret_code:
        raise RuntimeError("local state could not be read")
    return {"cards": cards.body.get("cardList", []), "items": items.body.get("items", []),
            "card_sync": cards.body.get("syncKey", 0), "item_sync": items.body.get("syncKey", 0)}


def exercise(port):
    with ProtocolClient(port) as client:
        before = snapshot(client)
        material = next((item for item in before["items"] if item["itemId"] == 910001 and item["count"] > 0), None)
        if material is None:
            return {"ok": False, "before": before, "after": before, "error": "开发槽经验材料已用完；已有进度保持。"}
        response, notices = client.call(1402, {"cardId": 900001, "itemUid2Count": {material["itemUid"]: 1}})
        after = snapshot(client)
        return {"ok": response.ret_code == 0, "before": before, "after": after,
                "details": {"request": 1402, "response_code": response.ret_code,
                            "notifications": [notice.command for notice in notices],
                            "rule_set": "synthetic-v1", "transport": "loopback TCP / original typed message subset"}}
