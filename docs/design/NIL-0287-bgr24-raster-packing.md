# NIL-0287 · Pack scaled BGR24 rasters into caller-owned storage

- **Status** Implemented December 30, 2026.
- **Scope** Shared image operations in Ny, Matrix and Hivemind

## Context

Stillwater saves a landscape by extracting three color channels and
writing three bytes for every output pixel. The graph repeats that work
when enlarging the image. Each frame already has a reusable output
buffer with room for a file header.

## Decision

Declare `try_pack_bgr24` in [the Ny raster module](../../src/image/raster.ny)
and bind it to `image.try_pack_bgr24` from NIL-0286. Expose the same
declaration to Matrix and Hivemind in the SDK described by NIL-0288.

Read packed RGB values from the start of an integer array, ignoring
the high byte. Write BGR triples in top-to-bottom row order at the
requested byte offset. Apply one positive integer scale to both axes.
Check dimensions, offset and both array lengths before writing. Return
false on rejection. On success, leave the prefix and suffix intact.

## Tradeoffs

The caller can reserve a header, reuse storage and choose when to
publish the file. One runtime call still has to write every output byte.
The format assumes tightly packed rows. Callers needing alpha, padding,
other channel orders or filtering need a different conversion. Programs
using this operation require the matching VM or native runtime.

## Verification

From the matching framework checkout run

```sh
ctest --test-dir .execute/djinn-void/cmake --output-on-failure -R 'pack-bgr24'
```

Compare the [two-pixel example](../standard-library/index.md#bgr24-raster-packing)
in all three languages. Check a two-row image at scale two, including
each repeated row and column. Include a signed pixel, prefix and suffix
sentinels, nonpositive dimensions, extreme sizes and short buffers.
A destination short by one byte must remain unchanged.
