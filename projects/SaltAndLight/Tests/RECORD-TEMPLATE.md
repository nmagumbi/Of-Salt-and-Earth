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

## Narration (experimental v0.2.2)
- With installed Windows speech voices, open John 3, click Listen; verify audio, close reader, verify continued narration, use /bible stop. Confirm no private text or voice chat output.
- /bible audio voice lists installed voices; choose one by list number, set rate and volume, and verify changes.
- Enable /bible audio continuous on and listen near a chapter boundary; verify exact ordered reading, then stop. Test long Psalm 119, empty verse Luke 17:36, missing voices and other TTS addons disabled. Verify a reload does not auto-start speech.
- Record real client behavior including any missing playback-event attribution; synthetic tests do not prove this API works in game.
