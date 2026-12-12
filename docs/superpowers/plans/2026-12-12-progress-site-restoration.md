# Progress site restoration implementation plan

> **For agentic workers:** Use subagent-driven-development. Root handles Pages settings, public deployment, browser verification and source promotion; the implementer owns only site/data/builder/tests and workflow files named below.

**Goal:** Restore the approved public progress site for the actual standalone APK and updated directory resources.

**Architecture:** Buildless HTML/CSS/JS with a single structured progress JSON, a small validating static artifact builder, and main-only Pages deployment after Source checks success. Static artifacts never contain the game resource submodule, APKs, private logs or keys.

**Tech Stack:** Static web, standard Python validation/copy, Node syntax checks, GitHub Pages Actions, real browser QA.

## Global Constraints

- Approved docs/superpowers/specs/2026-12-12-progress-site-design.md; user explicitly selected recommended direction and authorized public restoration.
- Preserve applicable MIT/NOTICE; old deep-blue visual/search/filter structure can be read at1dd6927, replace obsolete server/download/progress claims.
- Current original home/member/navigation verified; full combat/gacha/growth pending. Distinguish implementation/host/device evidence and old candidate6e27 vs accepted0e499 vs unsigned3ada.
- No invented overall game percentage. Page summary counts describe ledger entries only. Data/evidence reflect actually completed validation; root updates resource integration evidence after it passes.

### Task 1: Static page, progress data and publication checks

**Files:** Create site/index.html, site/style.css, site/app.js, site/progress.json, tools/build_site.py, tests/test_progress_site.py, .github/workflows/pages.yml; modify .github/workflows/checks.yml to add bounded codec/site tests without changing Source checks job name. Do not edit shared docs, STATE, gitlink or project_inputs.

**Interfaces:** `python -m tools.build_site --output-dir .local/site` validates data, copies only site files and LICENSE, may emit trusted deployment metadata from explicit source SHA; fail before publishing on invalid data. site JS uses relative URLs and safe text rendering, works at /starfall-standalone/. JSON schema versioned, stable feature IDs, actual categories, implementation state, host/device evidence, scope limits, update date and links. Invalid verified claims without evidence fail validation.

- [ ] Write red tests for duplicate IDs, invalid/unsafe links, verified-without-evidence, malformed statuses/types and output-input overlap. Add real-data validator and artifact file allowlist checks; no brittle CSS/unit tests that mirror implementation. Then implement minimal builder/data.
- [ ] Reuse old visual direction; implement responsive hero/current scope, architecture chain, evidence section, searchable/filterable ledger, expandable boundaries and developer/build/repo links. Show loading/error/empty states and accessible keyboard/focus. At 320–390px controls fit and no long-SHA horizontal overflow. Do not show APK Release links.
- [ ] Seed evidence-grounded features from .local/progress-site-study/report.md; root will supply final directory integration acceptance and new resource commit. Use actual current facts, do not predeclare pending device/publication passed. Preserve historical candidate distinction.
- [ ] Add Node syntax/data/builder checks to Source checks with no resources fetch. Pages workflow uses pinned official actions, contents read for artifact; only deploy job pages:write/id-token:write, github-pages environment. Trigger from completed successful Standalone checks main push (or a guarded main dispatch), reject PR/fork/non-main and stale main source. Package narrow allowlist only.
- [ ] Run covering pytest, node --check and actionlint, inspect artifact paths. Self-review and commit owned files. Independent reviewer gets task brief/report/diff before root integration.

### Task 2: Final data, browser QA and public deployment (root)

- [ ] Update data from final actual directory/resource/build/device acceptance and documentation. Validate again. Review full diff and inspect workflow source/pins/permissions without claiming precheck immutable.
- [ ] Preview via HTTP at project subpath, actual browser desktop and320–390px: inspect page, click filters, search matching/nonmatching/intersection, expand a feature, clear empty results, check navigation/docs links and console/network. Fix observed issues with scoped tests.
- [ ] Snapshot Pages/environment settings. Restore workflow/public HTTPS site with no CNAME, environment main-only where applicable. Publish source through normal PR→test→main, never bypass checks/admin protection.
- [ ] Wait Pages deployment success for exact promoted SHA. Anonymous fetch index/style/script/data and deployed metadata; actually verify hosted interactions. Verify main/test final tree and resource pin, public repos and branch protection, final docs/STATE. Return literal public URL with build/device evidence and remaining gameplay scope.
