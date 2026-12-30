# NIL-0280 · Back the existing checked array fill with a typed intrinsic

- **Status** Proposed for the modular SDK
- **Scope** Shared collection operations in Ny, Matrix and Hivemind

## Context

A renderer frequently writes the same value to a row. The generic checked
fill already expressed the right contract, but each element required
another VM loop iteration. Callers started generating special cases
for common widths.

## Decision

Keep the Matrix declaration, generic parameter, argument names, order
and boolean result. Bind it to `array.try_fill_range` in the matched
compiler. The operation checks the whole window before writing and
preserves aliases. Zero elements at the end succeeds. An invalid range
returns false even when strict scalar bounds checks are enabled.

## Tradeoffs

Callers keep the same syntax and checked behavior. The new library
requires NIL-0279 on the compiler and runtime sides. Distribute the
library with its matching SDK. Older target kits may keep the earlier
Matrix loop. The cost of filling a row still grows with its length.

## Verification

Use the framework's checked-array Ny and Matrix routes plus
`ny.native-array-contract`. Verify scalar, compact byte, record and
nested-array writes through aliases. Inspect generated NIL for the
typed operation and compare the full Stillwater frame before and after.
