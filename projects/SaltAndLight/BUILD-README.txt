Developer-only WEBP candidate build (not a release).
Download official archive: https://ebible.org/Scriptures/engwebp_vpl.zip
Obtain archive SHA-256 independently and record retrieval date.
Requirements: Python 3 and Lua 5.1 for verification.
From projects/SaltAndLight:
  python3 build.py engwebp_vpl.zip --out candidate.zip --sha256 <trusted archive SHA-256>
  python3 verify_webp.py engwebp_vpl.zip candidate.zip --sha256 <trusted archive SHA-256>
  python3 -m unittest discover -s Tests -p 'test_*.py'
  lua5.1 Tests/schema.lua

The verifier compares actual Lua chapter/verse text against independently parsed VPL rows, sharing only the canonical book map. It verifies package structure, source digests and rights notices. GitHub retrieved the official archive on 2026-12-09 (SHA-256 ffb3e9cfce107c8f4bda16cb9bdd8e384251ba6b9f705eedfe90a9ae80e1c6ff). This observed digest requires independent confirmation; the first real import failed at empty LUK 17:36. Both parsers now preserve empty verse records. Official fidelity still requires a successful check and human spot-check; synthetic fixtures do not establish Scripture fidelity. Keep candidate ZIPs private until all release gates and owner approval pass. Do not publish or tag a beta until verified. GitHub Actions supports these basic checks and an optional manual official archive verification once the workflow is available on the default branch. No automatic publishing.

The v0.2.2 playtest workflow retains an installable candidate ZIP and commit/checksum metadata as a temporary Actions artifact, not a public release. Open the exact successful run, download SaltAndLight-WEBP-playtest, extract the inner addon ZIP, verify its hash, and install the SaltAndLight folder. Artifact expiration applies. Narration uses local client voices and is experimental.
