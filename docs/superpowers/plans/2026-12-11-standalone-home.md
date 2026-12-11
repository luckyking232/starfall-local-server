# Starfall standalone home Implementation Plan

> For agentic workers: Use subagent-driven-development or executing-plans to implement task-by-task. Preserve task-level RED/GREEN, specification and quality review, and original-UI evidence.

**Goal:** Deliver and verify one independently installable APK that prepares its own resources and cold-starts offline to the original Starfall home using a persistent local account.

**Architecture:** Reuse the official client runtime and original interface with a local Lua adapter/core. An Android host prepares versioned resources, owns diagnostics and persistent storage, and starts the original Unity activity. The new APK contains required assets once, has a separate application identity, and needs no other installed helper.

**Tech Stack:** Existing Android build-tools35/JDK17, Python build/test tools, original Unity/xLua runtime, Java host and SQLite/local profile adapter. No network services or official credentials in the shipped app.

## Global scope

- Source directory is E:/FallStar/starfall-single-apk. Old projects and the official installed package are preserved.
- Build inputs and private data are excluded from Git. The current target is home access, not complete gameplay.
- Original UI and actual offline cold start are mandatory. Fake home screens, synthetic-client demos, manual resource pushes, or successful processes are insufficient.
- Root is the only package/device integrator. Each implementation has one owner; reviewers do not change production files.

## Task 1: reproducible minimal package and startup probe

Files: tools/package_apk.py, tests/test_package_apk.py, .local/probes/ (evidence only).

- [ ] Define input identity, stream-copy ZIP entries, explicit replacement/addition rules, source/output separation and no duplicate asset paths.
- [ ] Write failing tests using small real ZIP fixtures: exact untouched payload, replacements, duplicate rejection, non-overwritten source and deterministic inventory.
- [ ] Implement the smallest packager passing those tests; separately compile a minimal independent Android Manifest preserving original required runtime components.
- [ ] Sign and verify a minimal package derived from the complete original APK; install under a distinct identity and capture actual startup logs/screens. Test early update configuration without guessing success.
- [ ] Record which pre-Lua startup path actually works before selecting the production entry.

## Task 2: Android host, resources and persistence

Files: host/src/dev/fallstar/standalone/*.java, host/tests/, tests/test_host.py.

- [ ] Freeze the host/runtime files and synchronous storage bridge contract with root before implementation.
- [ ] Tests first for actual ZIP/file preparation, SHA-256 validation, interrupted writes/resume, version activation, output-root containment, and preservation of player data.
- [ ] Implement launcher progress/errors, early diagnostics, versioned self-contained resource preparation and original Unity launch.
- [ ] Implement and test persistent local identity/profile seed and stable 64-bit handling; use SQLite through a narrow host bridge if supported by the actual Lua/native boundary.
- [ ] Independent specification/quality review; fix findings and re-review before integration.

## Task 3: local Lua home runtime

Files: runtime/*.lua, tests/lua/, tests/test_runtime.py, config/local-seed.json.

- [ ] Freeze the host paths and profile bridge, startup entry and original response/notification consumption contract.
- [ ] Write failing tests with original Proto/Service/MsgWaiter consumers for the home login/initialization request set and persistent local identity.
- [ ] Implement only the necessary real local initialization/data handlers, exact original fields and async reply order; keep unimplemented gameplay explicit.
- [ ] Derive any structural reference through an explicit sanitizer; no private nickname, IDs, credentials or account balances in product input. Use local identity and defined starter state.
- [ ] Test reboot/session behavior, broken seed/storage errors and waiter release. Independent review and corrections.

## Task 4: complete self-contained resource APK

Files: tools/build.py, tests/test_build_inventory.py, config/runtime-contract.json.

- [ ] Generate a versioned manifest from exact shipped files. Keep original PlayerAssets once, add nonpacked content and local runtime with provenance.
- [ ] Verify all declared APK paths/hash/size and architecture/native alignment; check no private inputs are bundled.
- [ ] Build/sign the full-size APK, verify signature and exact inventory, independently review the integration diff.

## Task 5: MuMu acceptance and delivery

Files: tools/acceptance.py, docs/evidence/standalone-home.md, dist/ (ignored binaries).

- [ ] Capture official package identity/data boundary and install the independent candidate without uninstalling the original.
- [ ] Fresh-data first launch: automatic resources only, original home and real member navigation, local identity and current process evidence.
- [ ] Force-stop/relaunch the new app and verify stable identity/profile and no repeated preparation of verified resources.
- [ ] Prove first preparation and cold launch without external connectivity using a recoverable test setup. No old helper or host server may supply data. Restore test changes afterward.
- [ ] Record APK SHA-256, signature, sources, device conditions, screenshots and logs. Final broad review and fresh required tests. Mark complete only when every gate is demonstrated.
