# Salt & Light

Offline Bible study addon for World of Warcraft: Forever, target interface 16001. The review branch contains recovered v0.2.0 source plus v0.2.1-alpha review fixes. Only seven KJV development excerpts are bundled; this is NOT an approved public installable release. The complete World English Bible Protestant Edition (WEBP) is public domain: https://ebible.org/find/show.php?id=engwebp. KJV rights vary by jurisdiction; MIT applies to software only.

For alpha development, back up WTF, copy SaltAndLight into Interface/AddOns and type /bible. Do not publish the KJV alpha ZIP. See [source baseline](Documentation/SOURCE-BASELINE.md), [release gates](Documentation/RELEASE-GATES.md), [architecture](Documentation/ARCHITECTURE.md), [build instructions](BUILD-README.txt), and [live tests](Tests/LIVE-TESTS.md). No telemetry, automatic public chat, or credentials. Never upload SavedVariables.

## Listening mode (v0.2.2 development)
Select a passage, click Listen, then close the reader and play. /bible stop cancels narration. /bible audio voice lists available voices; /bible audio voice 1 selects the first. /bible audio rate -5..5; /bible audio volume 0..100; /bible audio continuous on|off. Experimental, requires native voice APIs and installed voices. Playback events must be validated in Forever. Stop may interrupt other native TTS, so use one TTS addon at a time. No voice chat, private note narration or auto-start. Candidate remains for playtesting only.
