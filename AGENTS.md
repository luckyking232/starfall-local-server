# Contributor and agent rules

- Read STATE.md and docs/design.md first. The current product is a pure external server App. Do not modify, re-sign, inject into or write the game APK, AB, Lua, native files, or game process.
- Feature and fix branches target test through a PR. Promote test to main through another PR after required checks pass. Never force-push either long-lived branch.
- The initial repository commit establishes documentation/metadata only. All runtime implementation goes through the regular PR/check route.
- Keep Python core independent of Android, Unity and UI. Android runs the same core. Keep protocol, application/domain and storage dependencies explicit.
- Use synthetic fixtures. Never commit captures, credentials, personal archives, installed-game resources, database files or private signing keys.
- A handler, passing unit test, APK build, emulator result and original-game acceptance prove different things. Report the exact state and evidence. ACCESS-01 remains separate until demonstrated with an unchanged game client.
- Follow the failing-test-first workflow for implementation. Run python tools/check.py and relevant build checks before claiming completion. Preserve failing evidence.
- Update progress data and STATE.md with actual results and links. Do not invent a game completion percentage from RPC counts.
- Coordinate shared contracts before parallel edits. One owner per shared implementation file. Root coordinates commits/staging when agents share one working directory.
- If using sub-agents, use Sol high unless the user approves a different mode. Do not contact or invite other people without user authorization.
