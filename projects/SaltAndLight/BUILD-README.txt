Developer-only WEBP candidate build (not a release).
Download official archive: https://ebible.org/Scriptures/engwebp_vpl.zip
Obtain archive SHA-256 independently and record retrieval date.
Requirements: Python 3 and Lua 5.1 for verification.
From projects/SaltAndLight:
  python3 build.py engwebp_vpl.zip --out candidate.zip
  python3 verify_webp.py engwebp_vpl.zip candidate.zip --sha256 <trusted archive SHA-256>
  python3 -m unittest discover -s Tests -p 'test_*.py'
  lua5.1 Tests/schema.lua

The verifier compares actual Lua chapter/verse text against independently parsed VPL rows, sharing only the canonical book map. It verifies package structure, source digests and rights notices. The official archive has not been validated here; synthetic fixtures do not establish Scripture fidelity. Keep candidate ZIPs private until all release gates and owner approval pass. Do not publish or tag a beta until verified. GitHub Actions supports these basic checks and an optional manual official archive verification once the workflow is available on the default branch. No automatic publishing.
