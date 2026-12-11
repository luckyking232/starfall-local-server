# Starfall Standalone Collaboration Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Publish the currently verified standalone project and reproducible fixed inputs as two public GitHub repositories, preserving history and enabling local collaborator builds.

**Architecture:** The main repository contains source, tests and build tooling; `resources/game` is a submodule pinned to the resource repository. Raw AB inputs and lossless base APK chunks are normal Git objects. Preparation restores and verifies the original APK, then reuses the existing packed builder.

**Tech Stack:** Python 3, pytest, UnityPy/lz4, Lua 5.4, Android build-tools, Git submodules, GitHub CLI/API, controlled WSL Git for network operations.

## Global Constraints

- Main GitHub repository: `luckyking232/starfall-standalone`, renamed from `starfall-local-server`; public.
- Resource GitHub repository: `luckyking232/starfall-standalone-assets`; public, normal Git, no LFS/Release.
- Official APK: 1,703,386,193 bytes; SHA256 `ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad`.
- Base chunks are at most 50 MiB; raw incremental inputs are 7,528 files / 2,491,789,177 bytes.
- Resource version `134405862109014364`, display `A162.D415.O170.V6`.
- Preserve existing game runtime behavior: original six DEX, 38 libraries, local account/profile/navigation and runtime asset offset 128.
- No gameplay development. Reference video originals, credentials, personal saves, signing keys, device logs and generated APKs stay local.
- Preserve all six existing remote branch histories; overwrite the current file tree via a migration commit, update test before main, then delete the four named extra branches in the approved design. Keep historical tags.
- Future workflow: temporary feature branches → PR to test → validated promotion to main; only test/main are long-lived.
- Both branches require a PR and `Source checks` from GitHub Actions with admin enforcement. Protect `test` with strict status checks and linear history for feature Squash merges. Protect `main` with `strict: false` and allow Merge commits for repeatable promotion from linear `test`. Maintainers verify the latest promotion PR merge revision passed the check.
- Working directory is `E:/FallStar/starfall-standalone`, branch `work/collaboration-migration`. Old workspaces are read-only inputs.
- Subagents use `gpt-6.2-sol` with high reasoning per user preference. One implementation agent at a time, then independent task review.

---

### Task 1: Lossless base APK chunk codec

**Files:** Create `tools/resource_chunks.py`, `tests/test_resource_chunks.py`.

**Interfaces:**
- `split_file(source: Path, output_dir: Path, chunk_size: int = 50 * 1024 * 1024) -> dict` writes `manifest.json` and numbered binary parts; returns the manifest.
- `restore_file(manifest_path: Path, output: Path) -> Path` validates chunks, reconstructs to a same-directory temporary file, validates total size/SHA, atomically replaces output, and returns output.
- CLI: `python -m tools.resource_chunks split --source PATH --output-dir DIR [--chunk-size BYTES]`; `restore --manifest PATH --output PATH`.
- Manifest schema: integer `schema=1`, `name`, `size`, `sha256`, `chunkSize`, `parts` array of `{path,size,sha256}` in byte order. Parts use `part-00000.bin` onward. SHA values are lower-case hex; integer fields reject booleans and invalid ranges; part paths are unique simple relative filenames.

- [x] Write a failing real-file roundtrip test; use a source spanning several small chunk boundaries and assert restored bytes equal the source.

```python
def test_roundtrip(tmp_path):
    module = load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(bytes(range(251)) * 7)
    module.split_file(source, tmp_path / "parts", chunk_size=127)
    restored = module.restore_file(tmp_path / "parts/manifest.json", tmp_path / "restored.apk")
    assert restored.read_bytes() == source.read_bytes()
```

`load_chunks_module` first asserts the module exists, then imports it, so absence is an explicit assertion failure rather than an import collection error.

- [x] Run `python -X utf8 -B -m pytest -q tests/test_resource_chunks.py`; record RED.
- [x] Implement streaming split/restore using hashlib, JSON, pathlib, tempfile and os.replace. Bound input sizes, reject traversal/absolute/duplicate chunk paths and output aliases. A failed restore must preserve an existing output and remove the temporary file. Do not add network, compression or cryptographic transformations.
- [x] Add meaningful failure tests: missing/corrupt/truncated chunks, wrong full digest, path escapes, duplicate parts, invalid numeric fields and output aliases. Confirm existing valid output remains unchanged after failure.
- [x] Run the focused suite, inspect output, self-review, and commit only these files.
- [x] Write RED/GREEN commands and results to the task report. Root dispatches a separate spec/quality reviewer with the complete diff.

### Task 2: Portable input preparation and production build closure

**Files:** Modify `tools/build.py`, `tools/build_packed.py`, `tools/patch_packed_login.py`, tool discovery in `tools/build_host.py` and tests currently containing sibling paths. Create `tools/prepare_resources.py`, local resource-reader dependencies, test helper copies and focused preparation tests. Add a fixed dependency file.

**Consumes:** Task 1 codec; resource layout `base/official-build23/manifest.json`, `frozen/Bundles/*`, `frozen/staging-manifest.json`, and `inventory.json`.

**Produces:**
- `python -m tools.prepare_resources [--resource-root PATH] [--cache-root PATH]` verifies the fixed resource inventory, restores the official APK to `.local/inputs/mumu-official-2.0.0-build23.apk`, and generates only the original Lua/config reference data required by tests.
- Production source defaults to that restored APK. Production stage defaults to `resources/game/frozen`. If a test or legacy helper needs additional staged base files, prepare them locally from the exact restored APK rather than committing a duplicate copy.
- Reference data is prepared under `.local/reference`, keeping original consumers as the test oracle. The old `music_host_pb.lua` helper is copied as owned test code rather than read from a sibling checkout.
- Existing production commands remain `python -m tools.compose_packed_runtime` and `python -m tools.build_packed --build --runtime-source-file .local/packed-build/standalone.lua`.

- [x] Write failing tests proving preparation accepts a small valid fixture and rejects damaged inventory/foreign APK identity, and proving production configuration does not require `../starfall-offline`.
- [x] Run the focused tests to record RED before changes.
- [x] Migrate the offline reader/encoder dependency closure from the old tools, preserving applicable headers and behavior; replace `old_tool` sibling subprocess and `_reference_tools` path extension with local imports.
- [x] Configure standard SDK/Java/Lua discovery through explicit environment settings and documented installations; no user-specific hardcoded fallback directory is required for a clean clone.
- [x] Derive the required original test consumers/configs from fixed resource inputs; do not fake or weaken original navigation/profile assertions. Keep old workspace unmodified.
- [x] Run focused tests then the existing full suite with the prepared real inputs. Record unavailable optional toolchain tests distinctly from passed tests; root integration will supply installed standard tools.
- [x] Commit only owned files; report interfaces, changed paths, RED/GREEN output, any exact remaining tool prerequisites and dependency versions.
- [x] Independent task review before continuing.

### Task 3: Collaborator documentation and CI

**Files:** `README.md`, `CONTRIBUTING.md`, `LICENSE`, `NOTICE`, `docs/build.md`, `docs/collaboration.md`, `docs/research-videos.md`, `.github/workflows/checks.yml`, `.gitignore`, `.gitattributes` and focused source-check configuration if needed.

**Consumes:** Actual tested CLI and dependency commands from Tasks 1–2; approved migration design.

- [x] Describe the exact clone, submodule update, prepare, test, local build and local signing steps with current commands.
- [x] Document source vs complete resource checks, APK scope vs future systems, production packed route vs historical host code, unsigned content reproducibility vs developer signing differences.
- [x] Document feature branch/PR/test/main workflow, resource submodule updates and safe collaboration boundaries.
- [x] Preserve applicable MIT/third-party licenses. Provide video titles/source links from existing metadata, with no video originals or credential-bearing URLs.
- [x] Configure source CI using only the implemented meaningful tests that do not need a full APK build; name checks clearly and report resource-dependent checks separately. Do not add online APK build/release workflows.
- [x] Check tracked files and attributes; binary game inputs are declared binary in the resource repository, generated caches/keys/APKs stay ignored.
- [x] Validate workflow syntax and run the same source commands locally, then commit only owned files and supply evidence for independent review.

### Task 4: Materialize immutable resource repository (root)

**Files:** New `E:/FallStar/starfall-standalone-assets` Git repository; metadata and binary resource files only.

- [x] Initialize branch main. Copy 7,528 frozen incremental files from the verified staging directory, retaining logical names and bytes; sanitize staging metadata to relative paths, sizes and digests.
- [x] Invoke the reviewed chunk codec on the fixed APK. Write a complete SHA256 inventory for the committed files and resource identity; include no generated expanded volume, duplicate PlayerAssets or video originals.
- [x] Restore chunks independently and compare complete bytes/size/SHA with the fixed input. Validate all raw files against existing trusted MD5/size and newly recorded SHA256.
- [x] Create initial metadata and bounded binary batches, each comfortably below the single-push ceiling, with a commit per batch. Validate final object/file inventory and binary attributes.
- [x] Root may prepare immutable raw files while agents work, but runs reviewed production helpers only after the corresponding task passes review.

### Task 5: Submodule integration and isolated full validation (root)

**Files:** `.gitmodules`, `resources/game` gitlink, root STATE/ledger and migration evidence under ignored `.local`.

- [x] Register resource submodule at a fixed local resource commit with final GitHub HTTPS URL. Keep main repo small and prevent local absolute URLs in committed config.
- [x] Prepare from resource checkout, run the complete existing regression with explicit installed standard tool paths, and build an unsigned standalone APK.
- [x] Verify original DEX/library compressed payloads, frozen resource/catalog identity, volume prefix/offsets and runtime offset 128. Compare to the previously accepted artifact's relevant content; do not claim new device acceptance from host tests.
- [x] Clone into a separate parent without old sibling project directories. Repeat documented preparation and targeted/full validation as appropriate, using a local Git reference cache to avoid a redundant multi-GB network download.
- [x] Complete secret/publication scan and final independent branch review. Fix substantive findings and rerun covering checks before external publication.

### Task 6: Rename, resource upload and protected test/main migration (root)

**Files:** [`config/branch-protection-main.json`](../../../config/branch-protection-main.json), [`config/branch-protection-test.json`](../../../config/branch-protection-test.json), ignored remote snapshot/rollback data and remote repository settings.

- [x] Re-read live refs/protection settings and compare against the captured backup; preserve other people's new commits if present.
- [x] Rename the existing repository and create the public asset repository using authenticated GitHub APIs/CLI. Notify user before approximately 4.20 GB of initial resource upload through their proxy.
- [x] Use controlled WSL Git through `http://127.0.0.1:7688`; use a credential helper that reads existing GitHub CLI credentials without printing/storing tokens in repository files.
- [x] Push resource commits batch by batch and validate final remote ref. Update the main gitlink to the published commit.
- [x] Fetch the backed-up remote histories into the migration checkout. Construct a migration commit with the new complete tree and ancestor coverage of all existing remote heads plus current standalone development history; do not publish the unrelated unpushed old local test tip.
- [x] For each directly updated protected branch, snapshot original rule, temporarily permit the authorized migration update only as required, update test before main with a checked old head, and promptly restore the intended PR/check protections even on failure. Never use an unchecked force push.
- [x] Wait for the actual hosted `Source checks` on the migrated `test` commit and confirm the app ID. Update `main` after test validation. Apply the branch protection payloads and read back both branches to verify the `Source checks` app binding, PR and admin protections, and the per-branch strict and linear settings. Verify final main/test tree and submodule equality.
- [x] Delete exactly the four approved extra branch refs after successful main verification; keep historical tags. Re-read branch list, settings and repo visibility/name.

### Task 7: Final evidence and handoff (root)

- [x] Reconcile approved design acceptance criteria, task reports, code review and actual host/remote evidence.
- [x] Record final repository URLs, source/resource commit IDs, backup path/hash, reproducible commands, CI checks and remaining gameplay scope in STATE and final docs.
- [x] Deliver concise Chinese handoff separating completed repository migration from unchanged prior MuMu APK acceptance. Do not declare complete if upload, checks, protections or branch cleanup remain unfinished.
