# NIL-0283 · Fill strided rows through one checked array operation

- **Status** Proposed for the modular SDK
- **Scope** Shared collection operations in Ny, Matrix and Hivemind

## Context

Stillwater draws many narrow rectangles. Calling the [range fill](NIL-0280-checked-array-fill.md)
for each scanline keeps a loop in the graph. A short destination can also
let several rows succeed before a later row fails. Other callers working
with padded arrays need the same bounds and spacing rules.

## Decision

Declare `try_fill_rows<T>(items, offset, width, rows, stride, item_value)`
in Matrix and bind it to `array.try_fill_rows`. Measure positions in elements
using signed 32-bit arguments. Require an offset from zero through the array
length, nonnegative width and row count, and a stride at least as large as
the width. These rules apply even when width or row count is zero, in which
case a valid request succeeds without touching storage.

For a nonempty selection, check that the last row fits before writing the
first. Row `i` starts at `offset + i * stride`. Fill exactly `width`
elements per row, leaving gaps and surrounding elements unchanged. Invalid
selections return `false` with no writes. Successful fills return `true`
and preserve the same shared element identities as indexed assignments.

## Tradeoffs

A single operation removes per-row VM dispatch and keeps bounds checks
consistent across callers. It still writes every selected element. The
contract excludes overlapping and reversed rows. It leaves clipping and
the choice of image coordinates to callers. Programs using this API
require the matching compiler, library and runtime.

## Verification

From the matching framework checkout, run

```sh
ctest --test-dir .execute/djinn-void/cmake --output-on-failure -R 'ny.native-array-contract|ny.routes.checked-array'
```

Check the [six-element example](../standard-library/index.md#checked-arrays)
in all three frontends. The second row ends exactly at the array boundary.
Retry with three rows and a fresh array to verify rejection leaves all six
elements unchanged. Also cover zero-sized selections, invalid strides,
extreme signed arguments, compact bytes and shared mutable elements.
