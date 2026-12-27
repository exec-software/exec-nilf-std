# One file observation for HTTP responses · 12 November 2026

`read_rooted_snapshot(root, relative, maximum_bytes)` returns a
`FileSnapshot` containing an `array<u8>`, the same handle’s modification
time and SHA-256 of those bytes. Each descendant opens relative to an
already-open directory. Reject symlinks and Windows reparse points, including
a final root link disguised by a trailing separator or `/.`. The caller
trusts the root’s ancestors. Hard links and privileged mount changes are
outside this boundary.

Boxed records retain compact byte arrays across forced collection and
function return. Raw pointer storage cannot substitute for an array.
The native snapshot remains binary-safe. Use an array when embedded NUL
must survive a native round trip.

---

Source record · NIL Framework `22516aa` · `notebook/2026-11-12-web-server-boundaries.md`
