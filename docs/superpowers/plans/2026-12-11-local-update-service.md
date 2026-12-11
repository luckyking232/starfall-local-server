# Local Update Service Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox syntax for tracking.

**Goal:** Implement the reusable local update/version service and test the unchanged original client's actual connection to it, with official networking unavailable.

**Architecture:** A loopback Python HTTP listener serves a validated local resource snapshot alongside the existing TCP core. The Android foreground service controls both through the existing JSON bridge. System proxy tests identify the real request/CONNECT stage without an upstream relay or TLS/authentication bypass.

**Tech Stack:** Python3.11/3.13 standard library, existing Java Android host, Chaquopy17.2.0, existing API35 CI and MuMu15.

## Global Constraints

- Original APK/resources/process logic remain unchanged; game tests never use official services.
- No upstream network client, opaque relay, trust modification, process intervention or official credential forgery.
- Exact installed D419 metadata stays ignored/private. Public tests use explicitly synthetic catalogs.
- Work on feature/local-update-bootstrap from test; PR to test and promotion to main only with required checks. Preserve existing uncommitted documentation.
- Module ownership and commits stay explicit. Root owns staging, GitHub and the real device; implementers do not operate the device or change unrelated files.

## Task 1: Local HTTP core and platform integration

**Files:**
- Create: `core/starfall_server/bootstrap.py`, `tests/test_bootstrap.py`.
- Modify: `core/starfall_server/android_bridge.py`, `tests/test_android_bridge.py`, `core/starfall_server/cli.py`.
- Modify: `core/starfall_server/gateway.py`, `tests/test_gateway.py`; create `tests/test_cli.py` for confirmed review regressions in startup rollback and independent diagnostics.
- Modify: `android/app/src/main/java/dev/starfall/localserver/MainActivity.java`, `android/app/src/main/res/values/strings.xml`, `android/app/src/androidTest/java/dev/starfall/localserver/EmbeddedServerTest.java`.

**Interfaces:**
- `UpdateServer(resources: Path, *, status_path: Path | None = None)` has `start()`, `stop()`, `running`, `port`, and `status()` returning a JSON-compatible dict. It binds only127.0.0.1 on a dynamic port. A stopped object can restart; its snapshot reloads at start.
- `android_bridge.start(data_dir)` starts both listeners, reading `Path(data_dir)/'resources'`; existing top-level TCP fields remain. `status()['update']` reports the actual HTTP listener and resource readiness. `stop()` releases both listeners.
- Persist only sanitized update status to `Path(data_dir)/'bootstrap-status.json'`, retaining counts and last-event stage after stop. Do not log request headers, query values, credentials or TLS payloads.
- Exact routes: `/Android/UpdateInfo/updateinfo.json`, `/Android/Bundles/<generated-version-filename>` and the four validated catalog filenames. Known-host absolute HTTP requests may use the same routes. Other hosts/paths reject; CONNECT always rejects locally with a distinct TLS-required event.
- Catalog names are lowercase `arts_<md5>.json`, `data_<md5>.json`, `other_<md5>.json`, `video_<md5>.json`, while manifest category names remain capitalized. Catalog contents are opaque bytes, not necessarily UTF8/JSON.

- [x] Write failing service tests before production changes. Create synthetic catalog bytes, compute each MD5, then create a compact versions manifest with timestamp9007199254740997 and versions1/2/3/4. A real socket oracle includes:

```python
connection = http.client.HTTPConnection('127.0.0.1', server.port, timeout=2)
connection.request('GET', '/Android/UpdateInfo/updateinfo.json')
response = connection.getresponse()
assert response.status == 200
info = json.loads(response.read())
assert info['timestamp'] == 9007199254740997
assert info['size'] == len(original_manifest_bytes)
assert info['hash'] == hashlib.md5(original_manifest_bytes, usedforsecurity=False).hexdigest()
assert info['file'] == 'versions_vA1.D2.O3.V4_9007199254740997.json'
assert info['downloadURL'] == f'http://127.0.0.1:{server.port}/Android/Bundles'
connection.close()
```

- [x] Exercise HEAD and GET for the generated version file, asserting raw bytes match, HEAD body is empty and its Content-Length equals GET. Exercise all four catalogs byte-for-byte. Assert missing/corrupt snapshots return503 and ready=false. Assert unknown host/path, POST and CONNECT are locally rejected, counters sanitized, no outside destination is dialed, and stop/restart releases/restores listener.
- [x] Add failing bridge integration test before bridge changes: start with no resources, assert update.running=true, update.ready=false and GET503. Stop, install the synthetic snapshot, restart, GET200 and original manifest; perform existing TCP demo and verify persistent state after both listeners restart. On stop both prior ports must refuse connections.
- [x] Run `python -W error tools/check.py` and preserve the intended RED result in `.local/review/local-update-red.txt`.
- [x] Implement the smallest listener and immutable validated snapshot. Bound file sizes, int64 timestamp/version values and request handling time. Build metadata from raw bytes without an external source:

```python
info = {
    'timestamp': snapshot.timestamp,
    'file': snapshot.filename,
    'hash': hashlib.md5(snapshot.manifest_bytes, usedforsecurity=False).hexdigest(),
    'size': len(snapshot.manifest_bytes),
    'downloadURL': f'http://127.0.0.1:{port}/Android/Bundles',
    'playerURL': '',
    'latestVersion': '2.0.0', 'latestVersion_HP': '2.0.0', 'latestVersion_BL': '2.0.0',
    'minVersion': '2.0.0', 'minVersion_HP': '2.0.0', 'minVersion_BL': '2.0.0',
    'iosReviewFile': '', 'iosReviewFileHash': '', 'iosReviewVersion': '',
}
```

- [x] Integrate bridge lifecycle with rollback on partial start. Existing Android worker/order is retained. Add update state text to Android UI and real loopback HTTP request/stop assertions to EmbeddedServerTest; the test uses a synthetic private snapshot and does not launch any original game or external URL.
- [x] Run all Python checks with warnings as errors. Root reviews changed files, then dispatches independent specification/quality review. Fix Important/Critical findings and rerun the affected checks. Initial67 tests exposed9 intended failures; review regressions brought the suite to76. Root full76 and both independent targeted re-reviews passed; local Android resource/main/instrumentation compilation passed. Device checks remain below.
- [ ] Root commits only task-owned code/tests/specification/plan and selected matching documentation, pushes feature branch, and runs existing required CI. Obtain the actual APK from that exact commit; record its checksum and source provenance.

## Task 2: Actual MuMu local-server update experiment

**Files:** Local evidence under `.local/access/bootstrap-20261211`; public-safe findings in `docs/access.md`, progress and STATE.

- [x] Read current external `Bundles/versions.json` through ordinaryADB; retain367 raw bytes and timestamp134412767450170251. Read and check four exact catalog files: each length and MD5 matches the manifest. Do not change original files.
- [ ] Preserve our own synthetic database and resource input before any development-APK signing migration. Never uninstall/reset the original game. If own-App replacement is necessary, restore only our own data and compare hashes/rows.
- [ ] Install the exact new development APK, import only the five metadata files to its private `server/resources`, start normally and read actual update status/port. Perform a local GET preflight and confirm generated A162.D419.O170.V6, hash and length against the device snapshot.
- [ ] Record baseline settings and arrange detached device cleanup plus independent MuMu RPC recovery. Set system HTTP proxy to our loopback listener, disable external interfaces before cold-launching the original; record interface/route conditions.
- [ ] Capture original screen and read only our sanitized status after the bounded run. Report independently whether a proxy connection arrived, whether it was HTTP or CONNECT, whether a JSON response was sent, and whether original update progressed. A locally rejected CONNECT is a TLS-stage blocker, not version acceptance.
- [ ] Stop the original before restoring previous network/proxy settings; clear only temporary test mappings. Rehash installed original APK and compare our saved data. Update STATE, issue and progress with actual evidence; preserve any failed stage rather than substituting host success.

## Completion rule

Task1 code and Android acceptance may finish even if Task2 reveals a transport gate. The user goal only passes when the unchanged original actually adopts the local version response and advances; this must never be inferred from the local endpoint's own GET200.

## Adaptive diagnostic step after first actual device probe

The first device run received20 CONNECT requests but retained only the last `target=other`. Before attributing these to the original update URL, add a bounded `connect_targets` map to update status. Keys are strictly validated DNS/IP authority plus numeric port; reject/redact userinfo, path, query, fragment, invalid hostname/port and overlong strings. Retain at most16 distinct valid authorities plus an overflow bucket. Do not log headers, request bodies or TLS bytes, and do not change local CONNECT403 rejection. Synthetic tests must show update-host plus other-host counts survive a later request, malformed/credential-bearing targets are redacted, persistence/status copies agree, and the map is bounded. Then review, build the new exact-source APK and run a second isolated probe in a fresh result directory; no first-run file is overwritten.
