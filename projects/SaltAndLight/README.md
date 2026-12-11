# Of Salt and Earth

A free offline Bible study addon for World of Warcraft: Forever (target interface 16001). Visible title is Of Salt and Earth beginning with v0.3.0-alpha. The internal SaltAndLight folder, TOC filename, and SaltAndLightDB / SaltAndLightRecoveryDB variables remain unchanged to preserve existing data.

## Read, Listen, Reflect
- Read: larger reading pane, paged testament/book/chapter selection, reference and keyword search, bookmarks, daily reading, separate reader settings.
- Listen: native TTS with a movable verse-caption overlay, variable width, hide/stop controls, voice/rate/volume, optional continuous reading and explicit resume. Captions are aligned to submitted utterance segments, not individual words. No auto-start. Native stop may interrupt other local TTS.
- Reflect: independent journal window with multiple titled entries, optional Scripture reference, creation and modification timestamps, standalone entries, search, editing, local autosave when switching/closing, and explicit save.

Use /bible or /ofsaltandearth; /bible journal, /bible listen, /bible stop, /bible resume, /bible audio captions on|off, /bible audio for help. Enter a verse before Listen to begin at that verse or matching combined verse record. Resume repeats the last submitted verse and never starts automatically.

Schema 2 migrates legacy notes without removing originals. Previously copied WEBP records and alpha originals may appear as separate imported reflections, deliberately preserving both rather than guessing which to discard. Original dates are unknown. Do not downgrade without a backup. Back up WTF before testing.

Development only: KJV excerpts in the source tree, official WEBP full candidate built and compared by CI, independent checksum and human spot-checks and live validation required. No public release or telemetry. MIT covers software only. Spoken is a design reference, not a code or audio dependency.

## v0.3.1 review polish
Journal: Archive and Confirm move the selected entry to the Archived view without deleting its text; select an archived entry and Restore/Confirm to return it to Active. Clearing both title and text cannot overwrite a saved entry; Revert restores its last saved version. Journal font size is independent of the reader. Legacy notes are preserved as historical records, not synchronized with the new journal; downgrading to a previous schema is unsupported. Use a backup of WTF with a compatible version, or the explicit /bible recover and /bible recover confirm archival reset if the database is rejected. Existing recovery archives are never overwritten.

Narration: /bible audio font 14..28 changes caption text size; /bible audio contrast on|off sets a high-contrast backdrop. Captions prefer matching VOICE_CHAT_TTS_PLAYBACK_STARTED events (fallback to request submission only if registration is unavailable). The open reader highlights the matching verse without forcing navigation. Live tests must confirm event behavior, overlay position, journal wrapping and archive/restore. Resume repeats the last started verse. Native voices are installed client/system voices; addon-supplied prerecorded sound files would be a distinct playback backend, not additional native voice IDs. No focus-mode dimming, recorded audio, or reading plans implemented in this revision.
