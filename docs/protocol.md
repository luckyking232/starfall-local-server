# Local protocol slice

The gateway frames each protobuf `Msg` with two big-endian unsigned 32-bit words. The first word counts the protobuf payload bytes and the second carries the command. `Msg` holds `Head` at field 1 and body bytes at field 2. `Head.cmd` must be present and match the frame command. `Head.sequence` and `Head.retCode` default to zero when absent.

## Supported commands

| Wire command | Original protobuf message | Body fields |
| --- | --- | --- |
| 1301 | `GetItemsReq` | Empty |
| 101301 | `GetItemsRsp` | `items`, `syncKey` |
| 1401 | `GetAllCardsReq` | `syncKey` |
| 101401 | `GetAllCardsRsp` | `cardList`, `syncKey` |
| 1402 | `LevelupCardReq` | `cardId`, `itemUid2Count` |
| 101402 | `LevelupCardRsp` | `updateInfo` |
| 101302 | `SyncItemsRsp` | `items`, `delItemUidLst`, `syncKey`, `cliReq`, `lastSyncKey` |
| 401 | `CardUpdateNotify` | `addCardList`, `delCardUidList`, `syncKey` |

`CardService.LevelupCardRsp` applies `updateInfo` to the existing card. Its `basic` map uses key 1 for `LEVEL` and key 7 for `EXP`. `ActorService.DealSyncItemsRsp` applies the inventory update. `ActorService.DealCardUpdateNotify` handles card additions and removals.

`schema.py` contains the field numbers and scalar, collection, and child-message types for this slice. Typed bodies use the original field names and Python integers, including the `int64` keys of `LevelupCardReq.itemUid2Count`. The decoder returns the fields present on the wire. An omitted scalar, list, or map is represented by an absent key. Multiple values for a map key follow protobuf's last-value rule.

## Limits and errors

The default frame payload limit and the protobuf payload limit are each 1 MiB. Frame decoding supports split TCP reads and multiple frames in a read. An oversized frame header raises `FrameDecodeError`, a subclass of `ValueError`. Its `completed_frames` tuple holds the frames completed by the failing `feed()` call, in wire order. Dispatch those frames before closing the connection. `FrameDecoder.finish()` raises the same error with an empty tuple when the stream ends mid-frame. After a fatal framing error, further calls to `feed()` or `finish()` raise `FrameDecodeError` with an empty tuple.

The protobuf reader checks field boundaries, varint width and nested group depth before reading values. The typed decoder rejects duplicate `head`, `body`, `cmd`, `sequence`, and `retCode` fields, a mismatched command, and invalid known field values.

Unknown protobuf fields are skipped by typed decoding. `starfall_server.protocol.wire.inspect_fields` returns all top-level fields in wire order. Varints are integers and length-delimited, fixed32, fixed64, and group values retain their original bytes. The typed API raises `UnsupportedCommand` with `command` and `sequence` for an unregistered command after validating `Msg` and `Head`. An unregistered response ID of 100000 or greater can carry a generic empty body with a nonzero `retCode`.

## Provenance and tests

The frame layout follows the upstream research revision recorded in [NOTICE](../NOTICE). The typed registry was checked against `Proto.Schema` and `Proto.MsgNameByID` in the local `outputs/game-source-134405/Proto.lua` snapshot (SHA-256 `5129771e7176659ae7ccb82625674cda3a9cac06d1135562dd44a099f8da75a4`). This comparison matched 64 field declarations across 13 messages and all eight command assignments. `Net.lua` in that snapshot constructs `Msg` and looks up the response as request ID plus 100000.

The tests under `tests/test_protocol*.py` use synthetic payloads and byte fixtures. They cover exact framing, a card upgrade with an item UID above 2^53, a negative error code, raw unknown fields, and malformed data. Original-client cold startup and in-game validation are tracked separately under ACCESS-01.
