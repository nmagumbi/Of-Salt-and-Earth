# Data architecture and migration

The existing alpha loads a small Lua table; the prototype builder creates one monolithic table for the whole Bible. This does not yet implement on-demand loading. Before full release, benchmark login time, memory, and search latency. Evaluate book-level load-on-demand addon modules (requires compatible TOC/module packaging) or lazy chapter parsing with a compact search index; keep complete offline search and avoid synchronous full-corpus scans on each click. Validate on Forever, not just generic Lua.

Keep permanent IDs and a numeric SavedVariables schemaVersion. Legacy unversioned data is schema 0. Migration must be idempotent, preserve original notes/bookmarks, avoid overwriting user data, and refuse destructive downgrades. Test empty, legacy, malformed and future-version data, plus reload and migration twice. Treat explicit schema changes as a separate reviewed implementation before release.
