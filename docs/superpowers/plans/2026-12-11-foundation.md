# Starfall collaboration foundation implementation plan

> For agentic workers: REQUIRED SUB-SKILL: Use subagent-driven-development to implement task-by-task. Root owns shared contracts, staging and promotion; each task gets an independent specification and quality review.

**Goal:** Deliver one extensible Python/SQLite server core on PC and Android, with PR→test→main, automatic APK builds and a truthful Pages progress site.

**Architecture:** Native Android host embeds the same Python source used by the PC gateway. Frame/protobuf compatibility, application/domain transactions and host lifecycle are separate modules. The unchanged game's cold-start chain is ACCESS-01 and is not silently substituted by a synthetic test.

**Tech Stack:** Python 3.11+, stdlib SQLite/unittest, native Android and Chaquopy, Gradle Wrapper, GitHub Actions and static Pages.

## Global constraints

- Original APK, AB, Lua, native files and game process remain unchanged.
- New independent luckyking232/starfall-local-server; no captures, credentials, personal archives or game resources.
- Only documentation/metadata enters the initial main commit; runtime changes follow feature→test→main PRs and successful checks.
- Exact public interfaces and file owners are frozen in docs/contracts/runtime.md. Contract changes are coordinated through root before edits.
- Use real failing tests before implementation. Record the failure, command and eventual success; never alter a test expectation only to hide a product failure.
- Agents use Sol high and do not stage or commit shared-tree files; root commits explicit task paths after verification.

## Task 0: approved spec and documents-only repository initialization

Files: README.md, LICENSE, NOTICE, AGENTS.md, STATE.md, pyproject.toml, .gitignore, .gitattributes, docs/design.md, docs/upstream-license.txt, this plan and runtime.md.

- [x] User approved the extensible foundation and independent original-client gate.
- [x] Retain the approved spec and upstream attribution; check local links and the explicit publish file list.
- [x] Commit documentation/metadata only, create the new public collaboration repo, establish test from the initial baseline and feature/foundation from test.

## Task 1: protocol contract and typed compatibility

Owner: fresh protocol implementer. Files: core/starfall_server/protocol/*, tests/test_protocol*.py, docs/protocol.md.

Consumes: fixed upstream framing observations and original Proto.Schema field facts. Produces: the Frame, FrameDecoder, DecodedEnvelope, envelope helpers and name registry specified by runtime.md.

- [x] Write unittest cases asserting `encode_frame(1401, b"x") == bytes.fromhex("0000000100000579") + b"x"`; feed the frame one byte at a time and two frames together, retaining exact command/body values.
- [x] Observe the failing missing decoder/encoder assertion, then implement bounded two-u32 framing and stream consumption.
- [x] Write synthetic raw-wire cases for fixed32, fixed64, varint, lengths and unknown fields with original order retained; reject truncated/overlong data and invalid wire types. Observe RED, implement, run GREEN.
- [x] Verify selected request/response fields against Head/Msg/CardInfo/CardUpdate/ItemInfo/LevelupCard, including a UID above 2^53, int64 map keys and negative retCode; use synthetic goldens, not captures.
- [x] Provide exact notification names/IDs supported to root/core owner. Run `python -m unittest discover -s tests -p test_protocol*.py -v` with `PYTHONPATH=core` or the shared check runner and record results.

## Task 2: application, versioned fixture and SQLite transaction

Owner: fresh state-core implementer. Files: core/starfall_server/models.py, application.py, persistence.py, domains/*, rules/*, tests/test_application.py, tests/test_persistence.py.

Consumes: immutable DTOs described in runtime.md and original message field facts. Produces: Application.dispatch/close and persistent dynamic state, without a dependency on protocol transport.

- [x] Add failing behavioral cases: two characters remain distinct, exact int64 IDs survive, new slot fixture occurs once, a 1402 request deducts materials/coins and changes only its character, subsequent 1401/1301 return new state.
- [x] Run RED; implement typed request validation, an explicitly synthetic versioned rule provider, and atomic mutation plus first-result receipt in SQLite.
- [x] Add RED cases for insufficient resources, invalid quantities, foreign/missing item UID, changed-body receipt collision, repeated sequence, new session with same sequence and isolated slots; implement all-or-nothing outcomes.
- [x] Add forced failure inside a transaction and reopen the real SQLite file to prove no partial writes. Add close/reopen cases proving level, inventory, sync keys and progress survive.
- [x] Ensure notifications correspond to one committed snapshot; old retries do not create new progress. Run focused tests and self-review; report exact remaining compatibility limits.

## Task 3: gateway, Android bridge and PC CLI

Owner: root. Files: core/starfall_server/gateway.py, android_bridge.py, cli.py, __init__.py, tools/check.py, tools/run_server.py, tools/demo.py, tests/test_gateway.py, test_android_bridge.py.

Consumes: completed protocol/Application contracts. Produces: loopback TCP runtime and JSON bridge used by both the Android App and CLI.

- [x] Write real-socket RED tests for typed read→upgrade→read, fragmented and combined requests, response/notification order, unsupported and malformed requests, stop/start and persistent read.
- [ ] Follow-up in ACCESS-01: explicitly drop the reply after commit, define original-game reconnect identity and prove the appropriate receipt/delivery behavior across reconnect. Current tests cover same-connection replay and persisted/new-connection state, not that original-game transport contract.
- [x] Implement the smallest threaded loopback server and shared dispatcher composition, one connection session identity, no official upstream fallback.
- [x] RED then implement JSON bridge start/status/stop/demo and CLI. Demo sends actual framed protocol requests through the same listener and never resets existing progress.
- [x] Check Python 3.11 and 3.13 in CI, no external assets/runtime pip requirements. Record commands and focused results.

## Task 4: Android host and real embedded-core test

Owner: fresh Android implementer. Files: android/*, tests/test_android_project.py if needed for relevant invariant checks, docs/android.md.

Consumes: JSON bridge API from Task 3 and the same repository core source directory. Produces: dev.starfall.localserver APK, foreground start/stop UI, service status and normal game launch.

- [x] Write an Android instrumentation test that starts the embedded core in App-private data, performs the protocol demo, stops/restarts and reads persisted data; observe a real RED when the runtime bridge is absent.
- [x] Implement native host, distinct foreground service and honest pending-access status. It may launch the installed original package through its public intent; no original files or process are written.
- [x] Use pinned compatible Gradle/AGP/Chaquopy versions and Wrapper; ABI arm64-v8a and x86_64, minSdk24. Verify compile/target SDK and foreground permissions in actual build rather than inferred static checks alone.
- [x] Build debug APK and run instrumentation on a clean CI emulator. Capture logs and reports. The original game is not required for the foundation test.

## Task 5: collaboration, CI and Pages

Owner: root; independent reviewer checks final diff. Files: .github/workflows/*, ISSUE_TEMPLATE/*, pull_request_template.md, CONTRIBUTING.md, docs/development.md, progress/features.json, site/*, tools/build_site.py, tests/test_progress.py.

- [x] Add behavior tests rejecting duplicate feature IDs, missing evidence/status fields, a fake percent-complete claim and a verified-original-client state without evidence. Observe RED before generator/validator implementation.
- [x] Build a static Chinese progress page from structured feature data; include module ownership, PR/evidence/blockers, exact commit/branch, downloads and separate ACCESS-01.
- [x] Configure PR checks for Python, Android build/instrumentation and site validation. A main PR must come from test; Pages deploy depends on successful checks and main push only.
- [x] Establish branch protection with required checks/PRs and no force push. Do not invent external reviewers. Add task templates and a module-claiming procedure; own-repo task issues may be created without sending messages to other projects.
- [x] Push the feature branch, create PR to test, inspect exact-head CI and resolve failures. Merge only after GREEN and review; then promote test via PR to main and verify its build and Pages deployment.
- [x] Download the produced APK once, compare artifact/checksum/identity, inspect the public page and record install/run instructions and remaining access gate.

## Completion record

Every task updates STATE and progress with actual scope, test output, commit and evidence. Final delivery distinguishes host tests, Android emulator tests, original-client access and signed stable-release readiness. No unverified claim is promoted to a completed game feature.

## Expanded current-stage gate

The user subsequently required the unchanged MuMu original to enter its home screen using a local offline account. Foundation tasks above remain the accepted implementation baseline, not completion of this expanded stage. See docs/access.md and Issue #3.

- [x] Verify current MuMu installation against the fixed official APK without modifying it.
- [x] Research original update, SDK identity, login, gateway and initialization consumers.
- [x] Observe original startup and the official-account home through direct Android ADB. No local routing was configured, so this is not offline-account acceptance.
- [ ] Prove supported pure-external local identity/network access; record an exact blocker if not possible under the unchanged-client boundary.
- [ ] Implement only the proven access and home initialization contracts through the shared core, with failing tests and original-game evidence.
- [ ] Demonstrate the original home screen, basic local state and cold-start persistence using the independent server App.
