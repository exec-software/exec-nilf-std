# NIL-0265 · Author Hivemind integer graphs in the standard library

- **Status** Proposed for the modular SDK
- **Scope** Shared `nil.std.hive` API, graph v1 integer source, interpreter and native tests

## Context

A NIL program that wanted to generate a Hivemind kernel or tune one literal
had to involve a separate authoring tool or know the binary grammar.
Variable-width integers also make byte offsets unsuitable as edit handles.
The SDK already contains an independent graph writer in Python and a checked
ZigZag encoder in Ny.

## Decision

Implement a [bounded graph writer](../standard-library/hive.md) in Ny.
Expose functions and typed handles to any frontend that can import the
standard library. The named binary operations carry operator annotations
so an expression and an explicit call use one implementation.

Copy parameter names at creation. Assign IDs in parameter and append order.
Keep arithmetic records and literal values in shared array storage. Validate
the graph and scalar range before mutation. Reject cross-graph operands even
when the builders have identical signatures and records. NIL arrays have
shared storage without an identity comparison, so a private one-cell marker
tests ownership. Restore the marker immediately before any further operations.
Require serialized access to a graph and avoid a process-wide ID allocator.

Emit a fresh module with public functions in caller order, using graph v1
records and the existing `nil.std.io` signed varint writer. Each function has
a single return with the initial effect predecessor. Snapshotting never
appends a permanent return to the editable graph. For Ny and Matrix inline
includes, `hive_inline` omits the module header and public flag so the
surrounding source owns the private declaration. Compilation, loading and
publication remain separate host decisions.

## Tradeoffs

The writer supports homogeneous `i32` and `i64` functions, literals,
parameters and five arithmetic operations. Division and remainder use the
same graph opcodes and integer semantics as ordinary NIL expressions.
The bounds keep names in the short field format and IDs in at most two
ULEB128 bytes. The graph retains
all records for stable IDs, including unused nodes. Each snapshot rewrites
the selected functions, so editing a constant is cheaper than serializing
the result. Concurrent writers must synchronize outside this API.

Wire tags are shared by convention with the SDK opcode table. Comparing
complete output with the independent SDK writer and compiling it catches
drift without adding a code generator or a runtime service.

## Verification

From this source unit, use a matching SDK containing `hive.zip`.

```sh
python3 -B tests/hive/run.py /path/to/sdk --native
```

For a framework build without the archive, add `--hive-path ..`. Omit
`--native` when LLVM is unavailable. Both textual and binary NIL run by
default. The fixtures exercise typed faults, graph ownership, argument
copying, limits, wide IDs, signed boundaries, variable-width edits and
multiple exports. The runner compares seven snapshots per route byte for
byte with the Python SDK, compiles each as Hivemind source and verifies
that the generated entry point returns 42 using the signed quotient and
remainder of `-23` divided by `5`. The private declaration uses
Stillwater's `centerline` expression as an independent decorated-function check.
Both Ny and Matrix then include that declaration and return 168 at depth 44.
