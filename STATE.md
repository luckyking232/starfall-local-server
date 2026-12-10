# Project state

Updated: 2026-12-11 (Asia/Shanghai).

## Stage

Approved design; foundation implemented, completing independent review and CI promotion.

## User decisions

- Create a new independent repository under the user's luckyking232 account.
- Keep the original game APK, resources and execution logic unchanged. Add only our independent server App.
- Deliver the extensible shared-core foundation first. Original-game cold-start connectivity is a separate acceptance gate; it is not required to pretend that the foundation is already a playable offline game.
- Use test to main, PR/check gates, automatic APK builds, and a GitHub Pages progress site.
- The approved design uses an Android native host, shared Python core and SQLite.

## Frozen starting evidence

- Upstream research revision: 2e6c246ff7594fbe9f9139d766d8cd62b5df6b08, MIT.
- It has a replay transport, not dynamic player state; no Android application or CI. Import only audited research/attribution, not public captures or experimental scripts.
- The previous in-client offline project is retained as research evidence. Its code and player saves are outside this implementation scope.

## Current work

- Public repository created: https://github.com/luckyking232/starfall-local-server . Initial main/test contain documents and metadata only (25d8b2c); runtime code stays on feature/foundation until PR checks pass.
- Protocol and SQLite core implemented and independently reviewed. Frame-prefix Important fixed and re-approved; 30 protocol tests plus 630 independent stream segmentations.
- Same TCP runtime/JSON bridge powers PC and Android. Current local checks: 59 passed with warnings treated as errors. Synthetic fixture is explicit; no original game claims.
- API35 clean-emulator RED at 4938426 proved missing bridge. GREEN at aa50509/run48594566239 passed Python3.11/3.13, real APK build and Android service/demo/notification-stop/restart persistence.
- Full review requested a public LocalServer stop/start race fix, removing local paths and correcting build links. Fixes are applied, awaiting reviewer confirmation and updated CI.
- main/test protection requires Foundation checks and PRs, blocks force push/deletion (including admin). Main promotion policy requires same-repository test. Pages enabled for workflow deployment only after main checks.
- Next: finish PR to test, exact-head validation, test→main PR, verify main build/Pages and downloadable APK. Do not declare the site published before deployment completes.

## Acceptance still separate

ACCESS-01: unchanged original-game update/SDK/login/gateway/cold-start/main-city chain. The foundation does not alter these to claim success.
