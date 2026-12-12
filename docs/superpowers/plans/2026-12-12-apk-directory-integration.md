# APK directory integration implementation plan

> **For agentic workers:** Use subagent-driven-development task-by-task. Root owns resource publication, Git integration, cross-platform/clean-clone/device verification and final promotion. Do not overlap implementer ownership in the shared checkout.

**Goal:** Replace the current base chunks with true directory inputs while preserving the exact original base and accepted unsigned standalone APK.

**Architecture:** A versioned lossless APK directory codec owns export/validation/restore. Resource preparation dispatches inventory schema2 to the codec and still supplies the same cache APK to the existing packed builder. The public resource history is appended, and shallow pinned submodule checkout bounds new downloads.

**Tech Stack:** CPython3.13, standard-library ZIP/zlib/hash/atomic IO, existing resource reader, ordinary Git, PowerShell/WSL, Android SDK35, MuMu.

## Global Constraints

- Approved spec: docs/superpowers/specs/2026-12-12-apk-directory-design.md.
- Original APK1703386193B/SHAab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad; unsigned4194644518B/SHA3adafd68fd9377baff4e19ca9249b0f59f07e0170678fc3ca4953964ebb6079a.
- No gameplay or frozen bundle changes. Public ordinary Git, no LFS/Release, preserve old resource5e1ef9f history, all new files<100MiB.
- User approved implementation and publication; do not ask another design/execution confirmation. Sol high agents only.

### Task 1: Production directory codec and preparation dispatch

**Files:** Create tools/apk_directory.py, tests/test_apk_directory.py; modify tools/prepare_resources.py, tests/test_prepare_resources.py. Do not change project_inputs.INVENTORY_SHA256 yet; root pins the actual new value in Task2.

**Interfaces:** Provide `export_apk(source: Path, output_dir: Path, *, expected_identity: tuple[int,str] | None = None) -> dict`, `read_manifest(manifest_path: Path) -> dict`, `input_inventory(manifest_path: Path) -> dict[str,tuple[int,str]]`, `verify_directory(manifest_path: Path, *, expected_identity: tuple[int,str] | None = None) -> dict`, and `restore_apk(manifest_path: Path, output: Path, *, expected_identity: tuple[int,str] | None = None) -> dict`. Manifest paths are relative to its parent. input_inventory lists all input files except manifest itself. CLI `python -m tools.apk_directory export --source PATH --output-dir PATH` and `restore --manifest PATH --output PATH` use the fixed official identity by default. Test APIs can pass fixture identity.

- [x] Build independent tiny ZIP fixtures with stored/deflate, nontrivial headers/tail and a nested original bundle pool fixture; run tests red before implementing. Independent oracle is original fixture bytes. A roundtrip test removes the source after export and compares restored bytes with its saved oracle, proving no hidden original-file dependency.
- [x] Cover normalized paths, absolute/drive/traversal/case alias, symlink/junction, missing/unlisted/corrupt input, manifest types/bounds, broken offsets/meta, output overlap, corrupt compressed stream and incompatible compression diagnostic. Failed restore leaves an existing output intact; no giant allocations. Bound file counts/manifest/output using declared source size and ZIP32 limits.
- [x] Implement versioned manifest with `format: apk-directory-v1`, schema, exact original identity, raw input files, original entry layout, bundle sequence and two small container metadata files. No arbitrary chunking or compressed payload sidecars. Preserve actual bundle32B prefixes and original name mapping. Stream output and hash checks; no entire resource-volume read into memory.
- [x] Port the proven algorithm from .local/apk-directory-study/study.py only after red tests. Research evidence and originals are context, not production code to copy unchecked. All922 original Deflate streams match level9/raw(-15)/memLevel8/default strategy in Python3.13.5/zlib1.3.1. Compare compressed and total SHA, report actual zlib version on failure.
- [x] Add schema2 inventory dispatch while keeping existing schema1 fixture behavior. officialApk manifest/size/sha256 shape remains. New inventory.files exactly covers stage, manifest and codec inputs; verify even with a good cache. Validate before mkdir/write, then atomically restore cache. Existing43-reference path remains.
- [x] Run new tests plus tests/test_prepare_resources.py and covering packed tests; inspect CLI help and real input export/restore if feasible. Record red/green commands and output, self-review, commit only owned files. Root reviewer checks spec/quality before Task2.

### Task 2: Materialize, audit and publish new resource input (root)

**Files:** resource repo base/official-build23/**, inventory.json, .gitattributes, README.md; source tools/project_inputs.py, .gitmodules, resources/game.

- [x] Confirm clean local/remote resource5e1ef9f; save ref/protection/settings. Verify exact absolute old base/backup paths stay inside E:/FallStar/starfall-standalone-assets, then move old chunks into its ignored .local backup. Do not recursively delete or rewrite history.
- [x] Use Task1 export into the real resource base directory; regenerate schema2 inventory from actual sorted input files plus frozen/staging-manifest.json. Anchor textual .gitattributes overrides so original APK text files remain binary. Check all sizes/SHA and no files>=100MiB.
- [x] Rebuild real original APK on Windows and WSL/Linux from these inputs without old cache; compare complete SHA and original signature. Exercise failed/corrupt inputs and previous-output retention through meaningful tests. Record actual Python/zlib versions.
- [x] Commit new resources in bounded batches<=200MiB raw additions; preserve old33chunks in history, push prefix commits normally through controlled WSL Git/proxy. Verify final public anonymous ref and all committed input Git blobs against inventory. Update main gitlink only to complete published commit.
- [x] Set exact new inventory SHA in project_inputs, add `.gitmodules shallow=true`, and update local pinned submodule without another multiGB network download by reusing audited local Git objects. Commit actual inputs/pin and run preparation integration checks.

### Task 3: Clean clone, docs and complete acceptance (root)

**Files:** README.md, docs/{developer-guide,build,collaboration,base-apk-directory-research,repository-migration-acceptance,directory-base-acceptance}.md, STATE.md and evidence under ignored .local/directory-integration.

- [x] Isolated clone outside old siblings, reuse audited Git object cache, fresh APK/reference cache; validate shallow metadata/ref and pinned gitlink. Install exact requirements in isolated venv, explicit standard SDK/JDK/Lua/LLVM, run full regression and record skips.
- [x] Build actual unsigned APK from newly restored base, assert4194644518B/SHA3ada..., align/sign/verify128B runtime and1264 preserved payloads. Sign with the maintained certificate or use isolated device instance to protect existing app data.
- [x] MuMu fresh isolated install, physical offline first launch, original home/member/initial detail/public navigation, force-stop/cold launch and profile persistence. Restore network state and preserve old MuMu/App/profile. Capture exact APK/cert/instance/time and separate each validation scope.
- [x] Update main and resource READMEs, current developer baseline and clone/depth1 commands, directory inputs and actual version identities. Preserve historical33chunk claims as dated history. Research becomes integrated only after actual acceptance; record residual limitations without guessing.
- [x] Independent broad review of code/integration/docs, fix Important/Critical with covering tests, then feature PR→test and Source checks, test→main Merge and Source checks. Resource pin/tree equality and only intended long-lived branches verified; root publishes page through separate approved plan.

A fixed source tag directory-baseline-2026-12-12 must retain the verified bab0155 input commit when the feature is Squashed. Publish it normally with the reviewed branch; guide explicitly fetches the tag. Final remote acceptance is recorded by a normal documentation PR after the first deployed integration.
