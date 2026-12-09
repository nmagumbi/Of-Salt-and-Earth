Developer-only full WEBP builder for the 0.2.0 UI.
Download the official archive: https://ebible.org/Scriptures/engwebp_vpl.zip
Install Python 3, extract this developer kit, and run:
  python build.py engwebp_vpl.zip
The builder checks book/chapter coverage and verse-record counts, writes a source checksum and produces SaltAndLight-v0.2.0-beta.zip. It has not been tested against the official archive because the archive was inaccessible here. Verify text integrity and test in-game before publishing. The alpha notes and bookmarks are copied to matching WEBP chapters on first load; original records remain in SavedVariables. No need for Python on players' computers.
