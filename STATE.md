# Project state

Updated: 2026-12-11 (Asia/Shanghai).

## Stage

Approved design; building the collaboration foundation.

## User decisions

- Create a new independent repository under the user's luckyking232 account.
- Keep the original game APK, resources and execution logic unchanged. Add only our independent server App.
- Deliver the extensible shared-core foundation first. Original-game cold-start connectivity is a separate acceptance gate; it is not required to pretend that the foundation is already a playable offline game.
- Use test to main, PR/check gates, automatic APK builds, and a GitHub Pages progress site.
- The approved design uses an Android native host, shared Python core and SQLite.

## Frozen starting evidence

- Upstream research revision: 2e6c246ff7594fbe9f9139d766d8cd62b5df6b08, MIT.
- It has a replay transport, not dynamic player state; no Android application or CI. Import only audited research/attribution, not public captures or experimental scripts.
- Old E:/FallStar/starfall-offline is retained as research evidence. Its code and player saves are outside this implementation scope.

## Current work

- Establish the documents-only initialization, then feature/foundation.
- Freeze runtime contracts, implement protocol and transactional core with focused tests, build Android host using the same core.
- Integrate CI, Pages, independent review and test→main promotion. Validate downloads and public URLs before reporting them live.

## Acceptance still separate

ACCESS-01: unchanged original-game update/SDK/login/gateway/cold-start/main-city chain. The foundation does not alter these to claim success.
