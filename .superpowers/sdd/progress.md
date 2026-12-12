# Standalone APK task ledger

## Directory inputs and progress page 2026-12-12

- User explicitly approved recommended page design and production directory migration; no pending execution approval. Plans: docs/superpowers/plans/2026-12-12-apk-directory-integration.md and 2026-12-12-progress-site-restoration.md.
- Start branch feature/directory-assets-progress from d637f35. Existing onboarding+research PR12/13 delivered mainf31540c/test6ae0ebb same tree. Do not redo research or migration tasks below.
- Directory Task1 production codec+prepare: pending implementation/review. Task2 resource materialization/publication: pending. Task3 isolated full/build/device/docs/promote: pending.
- Site Task1 static data/UI/builder/checks/workflow: pending after directory interface task review. Site Task2 browser/deployment/final evidence: pending. Root owns settings, uploads, pin updates and device work; independent sol-high agents own scoped implementation and review.

## Collaboration migration 2026-12-11

- Approved design: docs/superpowers/specs/2026-12-11-collaboration-migration-design.md; implementation plan: docs/superpowers/plans/2026-12-11-collaboration-migration.md.
- Tasks 1/2 complete and independently reviewed: lossless chunks bec5038+2eeb3d3; portable inputs 3248c516+d80cbeb. Real 33-part base roundtrip is byte-identical. 43 Lua/config references match 566,018 oracle lines.
- Task 3 complete and independently reviewed: docs/CI 5135095+086890b, selectors86cffd6, merge methods675e5a6, exact protection payloads c576760. Hosted source checks actually passed126 tests/11subtests on both migrated branches.
- Task 4 complete: public resource main5e1ef9f, 11 bounded ordinary Git upload batches, all7,563 committed inputs audited. Anonymous remote ref verified; resources/game pins that commit.
- Task 5 complete: isolated final213 tests/55subtests, one Windows symlink privilege skip covered on Linux; fresh unsigned APK3adafd68... identical across workspaces;1264 non-signature payloads byte-identical to accepted old APK; runtime offset128 verified. No new device acceptance.
- Important final finding fixed752c1cf with16 new CLI cases. Independent final review Approved c576760:0Critical/0Important; one documented conservative cache ancestor Minor. Publication source/history scan completed.
- Task 6 complete: existing repo1491545717 renamed starfall-standalone, public. Migration00270b1 retains six old remote heads plus standalone history, test first and hosted CI success, main next and hosted CI success. main/test protections restored/read back with Source checks/app15368, PR/admin/conversation rules; test strict/linear true, main strict/linear false. Four approved old branches deleted after verifying tips/ancestry; v0.1.0-foundation tag retained. Old Pages disabled by explicit user choice.
- Task 7 evidence consolidated in STATE.md and docs/repository-migration-acceptance.md. These records use the documented temporary branch PR → test → main workflow. Local snapshots/backup and raw reports remain ignored; do not upload private keys, account data, logs or generated APKs.
- Next work is a new feature task from test; no new gameplay work is included in the migration. Do not redispatch historical APK tasks.

## Historical accepted APK work

- Current deliverable: original home/member/navigation APK, label 星落单机版, package dev.fallstar.standalone. Full gameplay remains separate scope.
- Packaging: original six DEX and 38 libraries retained; production uses original Ano/Pn lifecycle and expanded PlayerAssets volume. NativeActivity/SQLite host experiments remain historical after real SIGKILL evidence.
- Runtime: packed Lua profile, exact integers, atomic backup/CAS, local account and original consumers. Code and independent reviews approved.
- UI correction eb6c4c1: original navigation requires account level three. New seed aligned and existing lower-level profiles migrated without changing other profile fields. Original return/home/shortcut actions actually clicked on MuMu.
- Final code regression: 133 tests and 55 subtests passed. Signing/alignment/runtime offset verified; delivered copy SHA-256 equals tested candidate.
- Acceptance: original Home/member/detail; physical offline first preparation on prior resource-identical candidate; physical offline cold start on final candidate; profile preservation; recent-task cold restoration; app coexistence/name and official APK hash preservation.
- Artifact: dist/starfall-standalone-home.apk, SHA-256 0e499ae3670150723c5f2e9d94fa276d02b716acbddaa19b7a9967c65e64b043. See docs/standalone-home-acceptance.md and STATE.md for exact conditions and limitations.
