# Runtime contract v1

The core is under `core/starfall_server`. Python 3.11+ on a development host and the same source tree embedded in Android. No runtime pip dependencies are required for the first slice.

## Application (owned by core implementer)

`starfall_server.application.Application(data_dir: str | pathlib.Path)` owns SQLite at its private data directory. Methods:

- `dispatch(command: int, message: dict, context: RequestContext) -> Outcome`
- `close() -> None`

`starfall_server.models.RequestContext(slot_id: str, session_id: str, sequence: int)` is an immutable dataclass.

`starfall_server.models.Notification(name: str, body: dict)` and `Outcome(body: dict, notifications: tuple[Notification, ...] = (), ret_code: int = 0)` are immutable dataclasses. Errors return a nonzero ret_code with a safe body; no partial state changes. The tuple records the ordered notifications of the committed operation. Replays restore the original outcome; clients apply sync keys to handle repeat delivery.

Initial commands: 1401 GetAllCardsReq, 1301 GetItemsReq, 1402 LevelupCardReq. Wire fields follow the fixed schema subset. Upgrade input is `cardId` and `itemUid2Count` (int64 keys), not invented level targets. Internal development rules are explicitly synthetic. Unknown commands return unsupported rather than successful empty bodies.

SQLite persists slot/cards/items/sync/receipt and progress changes atomically. Receipt identity contains slot, session, sequence and command; a reused identity with changed payload is rejected. The developer fixture is created once per new slot, never re-applied over progress. Keep 64-bit identifiers as integers. Application operations are serialized or use independent SQLite connections with real transactions. No module imports Android.

## Protocol (owned by protocol implementer)

Public exports from `starfall_server.protocol`:

- `Frame(command: int, payload: bytes)`
- `encode_frame(command: int, payload: bytes) -> bytes`
- `FrameDecoder(max_body_size: int = 1048576).feed(chunk: bytes) -> list[Frame]`
- `DecodedEnvelope(command: int, sequence: int, ret_code: int, body: dict)`
- `encode_envelope(command: int, sequence: int, body: dict, ret_code: int = 0) -> bytes`
- `decode_envelope(command: int, payload: bytes) -> DecodedEnvelope`
- `command_for_name(name: str) -> int`

Frames use two big-endian u32 values: body byte length, command. Payload is original protobuf Msg/Head with a typed body. Verify actual Head and selected message fields from the old frozen Proto.lua; do not infer field numbers from names. Unknown fields must be tolerated and raw wire inspection must retain field order and fixed32/fixed64 bytes. Bound frame and protobuf sizes; truncated, duplicate critical headers, mismatched commands and invalid values are errors.

Minimum typed messages are the three initial requests/responses, their dependent CardInfo/CardUpdate/ItemInfo and required notifications. Original-source subsets include public protocol field facts without game scripts or captures. Document provenance and synthetic fixtures.

## Gateway and Android bridge (owned by root integration)

`starfall_server.gateway.LocalServer(data_dir, slot_id="demo", port=0)` has `start()`, `stop()` and a `port` property. Bind loopback only. One session identity per connection. Use the protocol decoder, Application.dispatch and encoder for every operation. A socket disconnect does not roll back committed state. The service re-opens the same database on restart.

`starfall_server.android_bridge` exports JSON-string functions (for Java/Kotlin):

- `start(data_dir: str) -> str`: running, host, port, slot_id, client_access.
- `status() -> str`: same keys, running reflects actual listener.
- `stop() -> str`: releases the service owned by this process.
- `run_demo() -> str`: ok, before, after, details; exercises read→upgrade→read through an actual loopback connection to the running gateway. It does not reset the slot.

client_access remains `not_verified`; it cannot become verified by the synthetic demo. Restart recovery is tested separately by retaining the private data directory, stopping and starting the service, then reading the state.

## Android host (owned by Android implementer)

Package `dev.starfall.localserver`. Source embedding points to the same repository `core` directory. Native UI and an explicit start/stop foreground service; no writes into the game package. The Java/Kotlin bridge uses only the JSON-string API above. Network/SDK compatibility is visibly pending. Normal game launching uses the installed package's public launch intent.

App instrumentation must start the embedded core, run the same protocol slice, stop/restart and confirm persistent state, without requiring the game to be installed. No original-game UI pass can be claimed from this instrumentation.
