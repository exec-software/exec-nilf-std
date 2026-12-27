# Standard library source notes

The original inventory counted 68 Ny and 12 Matrix sources in 18 logical
modules, including the prelude. Later SDKs have different inventories.
Use the installed manifest when checking a particular generation.

## Core

`src/core/package.ny` gathers the core declarations. Ny uses `trait` and
`impl` here. `option.ny` and `result.ny` provide the nominal choices used
by checked operations. Conversion, ordering, sorting, integer algorithms,
fault records and assertions each have a source unit. The Matrix files
`sorting_indices.matrix` and `dynamic.matrix` compile with those Ny sources.

## Collections and I/O

- Arrays have fixed length unless an operation explicitly grows them.
  `array_checked.matrix` checks all indices before mutating a range and
  accounts for aliasing and copy direction.
- `query.matrix` implements checked count, any, first, last and single
  operations. Test empty input and multiple matches separately.
- `hash_map.ny` keeps dense key and value vectors. A shared one-element
  `length_cell` lets aliases see mutations. Equal hashes still require key
  equality. See the [collection evidence](notebook/2026-11-26-language-library-hardening.md).
- The I/O group includes console, file, stream, path, binary, varint and
  checksum modules. Match the API to the tested provider and route in the
  [capability ledger](notebook/design/standard-library-capability-ledger.md).

Matrix books compile to NIL modules. The storage path uses `::` and emitted
symbols replace hyphens with underscores. Spell imported Ny names exactly.

---

Source record · NIL Framework `22516aa` · `NOTES.md`
