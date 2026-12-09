# Live test record

Commit SHA:
Artifact SHA-256:
Addon version:
Client build (GetBuildInfo / interface):
Tester:
Date:
Fresh install or upgrade:
Prior schema / fixture (synthetic, never private notes):

| Check | Pass / fail / not run | Evidence / reproduction |
|---|---|---|
| Login, no Lua errors | Not run | |
| Reader, navigation, search | Not run | |
| Bookmarks and notes preserved | Not run | |
| Daily reading, tabs, selectors | Not run | |
| Minimap and resize | Not run | |
| Font and opacity | Not run | |
| Reload and migration twice | Not run | |
| Full Bible fidelity and performance | Not run | |

Owner approval:
Independent reviewer:

## Additional checks
- `/bible debug` or `/bible test`: record client version/interface, memory and sample search timing (no private note text). Run before and after opening the reader. These commands are diagnostic only, not automatic live test passes.
- On a separate synthetic test profile with a backed-up WTF directory, reject unsupported schema and malformed notes; verify `/bible recover` alone changes nothing, then `/bible recover confirm` archives old data and creates a new journal. Reload, verify recovery archive persists. Never test destructive changes on your real journal.
- Check font scaling for notes, small window and high UI scale; inspect empty official verse records and ranges. Record exact screenshots without private notes.
