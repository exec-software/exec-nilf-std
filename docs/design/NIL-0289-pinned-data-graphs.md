# NIL-0289 · Read a pinned pixel from a Hivemind data graph

- **Status** Implemented December 31, 2026.
- **Scope** Shared `nil.std.hive` reader for HVD1 BGR24 images

## Context

A live image can share identical rows. A probe in a Ny, Matrix or
Hivemind program needs to follow a row reference and sample its bytes
without expanding the whole image. The program may also require an
exact asset revision, including bytes outside the requested pixel.

## Decision

Implement [`hive_data_pixel`](../../src/hive/data.ny) in Ny using the
existing checked binary reads and SHA-256 operation. The caller owns
the byte array and supplies the expected lowercase SHA-256 digest of
the entire encoding. Check the size limit and digest before parsing.
Read no files and execute no declarations from the input.

All integer fields are unsigned 32-bit little-endian. The first 20
bytes contain the four ASCII bytes `HVD1`, kind 3, width, height and
logical byte count. Each edge is 1 through 16,384. Compute
`width * height * 3` in `i64` after checking both edges. Require that
exact logical count and a maximum of 8 MiB. Bound wire bytes by the
same budget plus the header and at most 65,536 bytes of references.

One index per logical row follows, starting from the top. The first
index must be zero. Each later index can reuse a physical row or
introduce the next consecutive row. Check every reference and require
exactly one tightly packed BGR row per introduced index, with no
trailer. Different physical rows can have identical content. Translate
the selected triple to `0xRRGGBB`. Use `-1` for every refusal.

## Tradeoffs

One sample takes linear time in the wire size and constant additional
index storage. Rechecking each call avoids caching a verdict across
edits. The caller must prevent concurrent mutation during a call.
The digest identifies bytes, so two encodings of the same picture can
have different pins. Trust depends on how the caller obtained the pin.
Anyone able to replace both the graph and its expected digest can
substitute another well-formed image. This reader has no authority to
approve an executable or establish its publisher.

## Verification

From a matching framework checkout run

```sh
ctest --test-dir .execute/djinn-void/cmake --output-on-failure -R '^hive[.]data-graph$'
```

Run the [sample](../standard-library/hive-data.md) with the interpreter
and a native build. Compare a shared row with the original and edit an
unrelated byte with the old pin. For structural checks use fresh digests
over each malformed fixture. Include skipped and out-of-range references
after the queried row, truncated payloads, extra bytes, zero dimensions
and expanded images above the limit. Verify distinct equal physical
rows, black and white pixels and both coordinate boundaries.
