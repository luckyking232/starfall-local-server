# Standalone APK task ledger

## Directory inputs and progress page 2026-12-12

- User explicitly approved recommended page design and production directory migration; no pending execution approval. Plans: docs/superpowers/plans/2026-12-12-apk-directory-integration.md and 2026-12-12-progress-site-restoration.md.
- Start branch feature/directory-assets-progress from d637f35. Existing onboarding+research PR12/13 delivered mainf31540c/test6ae0ebb same tree. Do not redo research or migration tasks below.
- Directory Task1: final5f62ba8 Approved by directory_codec_review,0Critical/Important; output atomic/no-replace, mapping certification, Windows/DrvFS alias boundaries resolved. Remaining Minor interrupted export may leave no-manifest directory, rejected by readers. Production fullbase Windows+WSL restore matches exact originalSHA. Task2 local migration completef96e28b, independent committedGit audit active; bounded public upload and sourcepin next. Task3 cleanclone/fulltests/defaultbuild/device/docs/promote pending.
- Production tree moved to E:/FallStar/starfall-standalone-assets/base/official-build23,14136files/1858773668B, manifest34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93. Newroot inventory65bd54bf… covers21665inputs/4351672830B; oldbase safely moved ignoredbackup with retained5e history. WSL final5f fullrestore task1-wsl-reviewed.apk passed; persistent Linux test env .local/directory-integration/linux-venv. MuMu owned1/ADB16416 clean, original0 stopped. Explicit-directory build unsigned3ada… passed, sign inprogress, no newdeviceacceptanceyet.
- Site Task1 complete1e7c3bf+d3d267e, independentprogress_site_review Approved0Critical/Important/Minor. BrokenURL/clientfallback anddeploy-onlynonreplacingqueue fixed. Gitindex backtoroot. SiteTask2 localbrowserQAagent active; publicdeployment/evidence pending.
- ResourceTask2 independentactualGit audit0findings21665/4351672830B, all10boundedpushes+anonymousfinalf96verified. Rootconstant65bd/shallow changed, localGitobjectfetch updatingparentsubmodule. DirectoryTask3 currentactualunsigned3ada/signed0e identical, finalWSLoriginalroundtrip good; freshclonedefaultprep/fulltests/build pending. OwnedMuMu1firstphysicaloffline/home/member/detail/nav passedPID3559; coldnewPID/profile check ongoing. WiFi-down dropsADBnetwork, useMuMuManager shRPC(base64rawbytes), original0 untouched. RestoretestnetworkandstopownedADB5049atfinish.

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

- Integration checkpoint: resource pin/constant/shallow now match publicf96; targeted116pass/1Winlinkskip. Localbrowser43/43pass(1440/390/320), faviconfixawaitingfinalbroadreview. NewMuMu1first/cold/navigation verified3559→9178; businessprofilefullyequal, session1→2/revision3→4. Freshdefaultclone/fullsuite/build next; noGitHubPagesdeploymentclaimyet.
