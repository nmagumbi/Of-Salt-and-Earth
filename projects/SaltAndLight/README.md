# Of Salt and Earth

A free offline Bible study addon for World of Warcraft: Forever (target interface 16001). Visible title is Of Salt and Earth beginning with v0.3.0-alpha. The internal SaltAndLight folder, TOC filename, and SaltAndLightDB / SaltAndLightRecoveryDB variables remain unchanged to preserve existing data.

## Read, Listen, Reflect
- Read: larger reading pane, paged testament/book/chapter selection, reference and keyword search, bookmarks, daily reading, separate reader settings.
- Listen: native TTS with a movable verse-caption overlay, variable width, hide/stop controls, voice/rate/volume, optional continuous reading and explicit resume. Captions are aligned to submitted utterance segments, not individual words. No auto-start. Native stop may interrupt other local TTS.
- Reflect: independent journal window with multiple titled entries, optional Scripture reference, creation and modification timestamps, standalone entries, search, editing, local autosave when switching/closing, and explicit save.

Use /bible or /ofsaltandearth; /bible journal, /bible listen, /bible stop, /bible resume, /bible audio captions on|off, /bible audio for help. Enter a verse before Listen to begin at that verse or matching combined verse record. Resume repeats the last submitted verse and never starts automatically.

Schema 2 migrates legacy notes without removing originals. Previously copied WEBP records and alpha originals may appear as separate imported reflections, deliberately preserving both rather than guessing which to discard. Original dates are unknown. Do not downgrade without a backup. Back up WTF before testing.

Development only: KJV excerpts in the source tree, official WEBP full candidate built and compared by CI, independent checksum and human spot-checks and live validation required. No public release or telemetry. MIT covers software only. Spoken is a design reference, not a code or audio dependency.
