# Standalone APK task ledger

## Collaboration migration 2026-12-11

- Approved design: docs/superpowers/specs/2026-12-11-collaboration-migration-design.md; implementation plan: docs/superpowers/plans/2026-12-11-collaboration-migration.md.
- Isolation: E:/FallStar/starfall-standalone, work/collaboration-migration. Baseline 62b27db.
- Task 1: complete (commits 052ba93..2eeb3d3, review clean). One Important split preflight bound finding was fixed and independently re-reviewed. Report/review: .local/collaboration-migration/tasks/task-1-{report,review}.md. Native focused suite: 46 passed/one symlink setup skip; real WSL symlink passed.
- Task 2: complete (commits b392fbe..d80cbeb, review clean of Critical/Important). Independent migration_portable_review approved; initial three Minor fixed; final one Minor is conservative custom cache ancestor rejection. Task3 will document disjoint cache/reference roots, default flow unaffected; final reviewer gets this note. Full191/55subtests on3248, latest guarded preparation18/18 and real default prepare passed on d80.
- Task 4: complete at resource 5e1ef9f; independent migration_assets_audit approved committed bytes/coverage/batches. Report .local/collaboration-migration/tasks/task-4-review.md. Source resource submodule is staged by root, not yet in a root integration commit.
- Task 3: complete (commits35b817d..086890b, independent migration_docs_review approved). Source guard is a maintainer-reviewed convention/precheck, not an immutable adversarial policy; docs clarified and permissions corrected. Actual hosted execution pending.
- Task 5: local integration passed: clean clone197/55subtests, one Win symlink skip Linux-covered; fresh unsigned3adafd68... identical across workspaces;1264 candidate payloads byte-identical to accepted old APK; offset128 verified. Final broad review pending.
- Final review1523ccd: 0Critical/1Important packed output may overwrite resource root inventory/1documentedMinor cache ancestors. Fresh fixer migration_final_fix committed752c1cf,16new CLI cases and full packed28passed; final re-review and CI selector sync pending. Do not redo full APK for unchanged generator; guard smoke passed193B stub.
- Final integration fixes complete:752c1cf guard,86cffd6 selectors,675e5a6 merge methods,c576760 two actual protection payloads and repeatability policy. Final reviewer migration_final_review Approved c576760,0Critical/0Important/1documentedcacheMinor. Final isolated full213+55subtests passed,1Win symlinkskip Linux-covered. Root now handles only remote cutover/hosted checks and final evidence.
- Explicit user Pages close received; API deletion verified404, original config saved. Main repo not yet renamed at this ledger entry.
- Task 6 resource publication: complete at remote5e1ef9f, all11batches and anonymous ref verified, session58866 ended. Main rename/test→main/protection migration/branchcleanup still pending. Task7 pending.
- Root integration evidence: real base 33 parts; byte-for-byte restore/SHA verified; frozen7,528 files match trusted MD5/size. Resource repo normal Git batches ongoing, no LFS/Release.
- Reviewer findings/decisions will be recorded below; do not redispatch historical APK tasks as migration tasks.

- Open Minor to disclose to final reviewer: Task2 prepare_resources.py:125-137 rejects a cache parent containing resource root although concrete APK filename could be outside it. Conservative disjoint-directory API retained; document allowed layout in Task3. No data corruption or default-flow failure.

## Historical accepted APK work

- Current deliverable: original home/member/navigation APK, label 星落单机版, package dev.fallstar.standalone. Full gameplay remains separate scope.
- Packaging: original six DEX and 38 libraries retained; production uses original Ano/Pn lifecycle and expanded PlayerAssets volume. NativeActivity/SQLite host experiments remain historical after real SIGKILL evidence.
- Runtime: packed Lua profile, exact integers, atomic backup/CAS, local account and original consumers. Code and independent reviews approved.
- UI correction eb6c4c1: original navigation requires account level three. New seed aligned and existing lower-level profiles migrated without changing other profile fields. Original return/home/shortcut actions actually clicked on MuMu.
- Final code regression: 133 tests and 55 subtests passed. Signing/alignment/runtime offset verified; delivered copy SHA-256 equals tested candidate.
- Acceptance: original Home/member/detail; physical offline first preparation on prior resource-identical candidate; physical offline cold start on final candidate; profile preservation; recent-task cold restoration; app coexistence/name and official APK hash preservation.
- Artifact: dist/starfall-standalone-home.apk, SHA-256 0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043. See docs/standalone-home-acceptance.md and STATE.md for exact conditions and limitations.
