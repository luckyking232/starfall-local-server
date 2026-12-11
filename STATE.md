# Project state

Updated: 2026-12-11 (Asia/Shanghai).

## Stage

This branch's task is complete legacy source publication and reproducible development handoff. The independent-server development context below is retained for provenance and is not resumed by the archival publication task.

Extensible foundation accepted through independent review and test/main PRs. The user has now made unchanged-original-game access a required goal of this stage: on the local MuMu emulator, use an offline account to enter the original home screen through our independent server App. Foundation self-tests alone do not complete this stage.

## User decisions

- Create a new independent repository under the user's luckyking232 account.
- Keep the original game APK, resources and execution logic unchanged. Add only our independent server App.
- Earlier boundary: deliver the extensible shared-core foundation first and verify original-game access separately. Latest user instruction expands this stage to include the actual MuMu original-game offline-account home screen; ACCESS-01 is now required before claiming this stage complete. Keep host/demo and unchanged-game evidence separate.
- Use test to main, PR/check gates, automatic APK builds, and a GitHub Pages progress site.
- The approved design uses an Android native host, shared Python core and SQLite.

## Frozen starting evidence

- Upstream research revision: 2e6c246ff7594fbe9f9139d766d8cd62b5df6b08, MIT.
- It has a replay transport, not dynamic player state; no Android application or CI. Import only audited research/attribution, not public captures or experimental scripts.
- The previous in-client offline project is retained as research evidence. Its code and player saves are outside this implementation scope.

## Current work

- Public repository created: https://github.com/luckyking232/starfall-local-server . The initial documents-only baseline is 25d8b2c. Runtime implementation entered test through PR #1, then main through PR #2; no runtime code was pushed directly to a protected branch.
- Protocol and SQLite core implemented and independently reviewed. Frame-prefix Important fixed and re-approved; 30 protocol tests plus 630 independent stream segmentations.
- Same TCP runtime/JSON bridge powers PC and Android. Current local checks: 59 passed with warnings treated as errors. Synthetic fixture is explicit; no original game claims.
- API35 clean-emulator RED at 4938426 proved missing bridge. GREEN at aa50509/run48594566239 passed Python3.11/3.13, real APK build and Android service/demo/notification-stop/restart persistence.
- Full review requested a public LocalServer stop/start race fix, removing local paths and correcting build links. All fixes received independent specification/quality approval at 4eb0a5a. Its push and PR CI both passed Python3.11/3.13 (59 each), APK build, clean Android35 runtime and progress validation.
- PR #1 squashed to test at 261e56d; its push and promotion PR checks passed. PR #2 merged to main at 8a9b2a1. The implementation tree matches independently reviewed 4eb0a5a exactly.
- main/test protection requires Foundation checks and PRs, blocks force push/deletion (including admin). Main promotion policy requires same-repository test. Pages enabled for workflow deployment only after main checks.
- main baseline8a9b2a1/run48598228312 passed all seven jobs including Pages deploy. Public page and progress.json each returned HTTP200 with that exact commit. APK checksum, identity, v2 debug signature, both ABIs and19 embedded shared-core modules were independently verified locally; details are in docs/evidence/foundation-verification.md.
- v0.1.0-foundation is a public prerelease fixed at8a9b2a1, with the APK and SHA256SUMS. Both anonymous asset links returned200 and GitHub asset digests match local values. It explicitly does not complete the newly expanded original-home goal.
- Installed that APK in the user's MuMu. Actual UI started the core and ran the real-protocol self-test (card/item sync1→2). Stopped, force-stopped only our App, cold-launched and restarted it:40,960-byte development database remained byte-identical. An external PC peer through temporary ADB forwarding then read level2/exp20, material39, coins195 and both sync2 from the embedded core. This is MuMu host evidence, not original-game access.

## Next development work

- ACCESS-01: https://github.com/luckyking232/starfall-local-server/issues/3 . Establish unchanged-game evidence for update, SDK/identity, gateway, login, cold start and city; do not infer this from the host demo.
- GAME-01: https://github.com/luckyking232/starfall-local-server/issues/4 . Versioned import, backup/migration and explicit user-facing slot management.
- GAME-02: https://github.com/luckyking232/starfall-local-server/issues/5 . Original versioned character rules and complete dependent consumers, replacing only explicitly synthetic rules after evidence is agreed.
- Follow CONTRIBUTING.md: claim one bounded task, coordinate shared contracts, test the complete state/notification/consumer/restart chain, then feature/fix PR to test and promotion PR to main. Do not restart old in-client work from historical instructions.

## Acceptance still separate

ACCESS-01: unchanged original-game update/SDK/login/gateway/cold-start/main-city chain. The foundation does not alter these to claim success.

## Historical research archive branch (2026-12-11)

- At the user's request, branch `archive/legacy-offline-20261211` preserves the preceding in-client offline project's engineering work under `archive/in-client-offline/`, based on old commit `6f9bb4d700343a020c208ca7493402beece48c61`.
- The independent server's core, Android host, contracts and progress data are unchanged. This is an archival branch; no promotion to test/main or new original-game acceptance is implied.
- The unreviewed arena lifecycle candidate at `21210be1d9ea13c7b3594994295ed7cebef1dab9` and 12-file unfinished WorldBoss work are published as separate complete source overlays plus their original patches. Their source working trees are preserved; neither overlay is silently applied to the baseline.
- Public identifiers are synthetic/rekeyed. Original game assets, personal captures/saves, credentials, databases, private keys, build outputs and old Git history are excluded. Per-file provenance and SHA-256 are in `archive/in-client-offline/SNAPSHOT.json`.
- Verification and publication results are recorded in `archive/in-client-offline/VERIFICATION.md`.

## Active access investigation

- User reports an original Starfall installation in local MuMu and authorizes real practical testing. Verify its current version, signature, resource state and existing network adaptations before use; do not assume an old modified research installation is pristine.
- Preserve existing game/account data and old in-client research. Use our own local account and record the real stage reached; do not use official credentials or modify the original game files/process to pass acceptance.
- First normal-sandbox ADB inventory found no device and CIM access was denied. Retry the same inventory under controlled execution before diagnosing MuMu as absent or broken.
- Controlled MuMu manager inventory found the existing Android15 instance stopped. Launched instance0 normally, then connected its reported localhost:16384 ADB endpoint. Original installed package is 2.0.0/build23, target31, non-debuggable; APK SHA256 ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad matches the frozen official APK. No external files/o directory or global HTTP proxy was present.
- Started the original public PnAppStartUpActivity with normal MAIN/LAUNCHER intent; Android reports cold launch success into UnityPlayerActivity. Windows UI capture then encountered a locked desktop and paused. User unlocked and corrected that Android ADB is independent: resumed direct Android screencap/state inspection, with no dependency on desktop UI. Do not claim login or home from process existence.
- Independent original-APK evidence: SDK guest mode sends channel api/login; cached identity callbacks still have a cold-process api/init dependency, whose initialized flag is not persistent. No public offline-account mode was found. Do not inspect or transmit real JWTs to test this. Practical UI and the pure external feasibility gate remain open.
- Direct ADB screencap first observed original title/START. After the short START tap and asynchronous loading, returning through our App's normal game-launch button actually showed the official-account home with a system notice. No local routing was configured: this is the original official service path, not an offline account or ACCESS-01 success. No official gameplay/reward/upgrade action was performed. Native display/input viewport is1600x900, rotation90.
- A clarification is pending on whether this stage must be completely offline from cold start, or may temporarily retain channel SDK networking while game account/data use the local service. Do not silently adopt the weaker boundary; the accepted unchanged-client constraints remain in force.
- A bounded Wi-Fi isolation with a preinstalled host-RPC recovery reproduced ADB shell timeouts despite cached get-state=device. Host RPC restored Wi-Fi and controlled ADB verified wifi_on=1. Do not repeat blind Wi-Fi toggles. A temporary PC rejection-proxy preflight was unreachable across execution boundaries; Android proxy was never changed (baseline null) and no reverse mapping was added for that attempt.

## Complete legacy source publication (2026-12-11)

- Latest user requirement is full open source that other developers can reproduce and extend, beyond a text-only archive. Complete legacy source, full arena/WorldBoss overlays, engineering reports, public interface definitions, pinned tool inputs and reproducible preparation are published on this separate branch. Research-source coverage is indexed individually, including final completeness-review supplements.
- A fresh isolated source materialization rebuilt 14,600 normalized bytecode files, 14,560 decompiled files and 341 original physical modules from fixed inputs. The 40 original ByName decompile failures are explicitly listed. The locked virtual environment passed 439 host tests with zero failures/skips before the final seed hardening.
- A signed companion was independently built in a second new directory containing spaces; ZIP asset and signature verification passed. A 7,935-file composite device payload passed full SHA-256 verification. Derived payload immutability now has two additional RED/GREEN regressions; the old payload reverified without changes.
- Seed review found missing configuration-origin checks and a partially publishable archive after interruption. The five-file fix pins the 16 loaded original modules, stages/verifies before atomic publication, and checks exact int64 values. Root independently ran 19 seed tests; same-scope review approved at `6d1e7de`.
- Reproduction entry fixes at `1d8fdab` passed 53 root tests. Follow-up fixes at `2e1df167` skip bootstrap during private imports and copy on Windows unsupported-hardlink errors; root independently passed all 57 entry regressions in 44.19 seconds. Same-scope re-review approved with no open findings; 13 directed tests passed independently.
- A clean local clone of committed `1d8fdab` verified all 452 then-published source-manifest files and rebuilt frozen inputs without borrowed derived outputs. Full baseline host suite passed 447/447 with zero failures/skips; signed bridge build, seven-response synthetic seed, 7,935-file device material generation and complete SHA-256 verification passed. The final controller independently reverified all 7,935 files. Source and overlays are byte-identical between these commits. Public machine evidence and sanitized JUnit are in `archive/in-client-offline/evidence/`; no new device or original-game acceptance is implied.
- Final handoff review found independent historical research sources outside the initial 84-file index. All 551 source-like paths under old `build/codex-*` and directly under `build/` are classified. Research now contains 271 source files and one exact locale patch, with 31 aliases and 248 explicitly excluded original/private/generated paths. Seven legacy Lua files received identity or synthetic-fixture adaptations; original 84 files remain byte-identical. Author checks passed 272 hashes, 22 Python ASTs, 247 Lua syntax checks, two Java compilations and one patch applicability check. Two adapted overlay runners record original source hashes.
- CI verifies a freshly built bridge and publishes only verification metadata. No TLS key-containing APK, user key, game resource, capture or account data is uploaded. The archived source baseline and independent-server main/test working branches remain preserved.
- Final broad handoff review approved committed `08eaca33` with no open blockers: 643 manifest files, 272 research entries, all 551 classified source paths and 188 added origins matched independently. Root also verified 102 Python ASTs, 247 research Lua files, 50 primary links and the absence of five known private identifiers. The separate archival branch is the delivery unit; further game implementation still follows the explicit unfinished scopes above.
- Delivery branch is public at https://github.com/luckyking232/starfall-local-server/tree/archive/legacy-offline-20261211 . First source publication `d051a728c9bc11c34bf7d60ab7ed294159e1e4fc` was confirmed through remote Git and GitHub file APIs; the 643-file manifest blob was `a01fdf7508b86d3846a6a725276511af6e0517f3`. The publication refspec updates only this branch. Main/test were unchanged, no PR or promotion was created. Publication-triggered bridge and foundation CI are separate from original-game acceptance; current remote conclusions are available in this branch's Actions checks.
- An anonymous clone of public `54b255a`, with system/global Git credentials disabled, independently verified all 643 published files. First remote bridge CI exposed an undeclared `unzip` dependency. SDK extraction now uses the already pinned JDK tool; root independently passed all 60 entry regressions in 39.69 seconds. A new no-unzip workspace built and signed the bridge successfully, with 11,331 extracted SDK files byte-identical to the locked ZIPs and unchanged input caches. Narrow review approved `458fbe7`, including three independent regressions and 643 Git hashes. Game Lua/Java, host tests, overlays and research remain untouched; remote checks run on the same independent branch and are associated with their exact commits.
