# NIL-0270 · Typed predicates and literal lookup in integer kernels

- **Status** Proposed for the modular SDK
- **Scope** Shared `nil.std.hive` graph writer and kernel fixtures

## Context

Stillwater's distance function chooses between `-x` and `x` using the sign
of `x`. The first [integer graph writer](NIL-0265-hivemind-graph-writer.md)
could express arithmetic, but lacked comparison results and selection.
Generated builders can also return a finished graph without exposing its
individual literal handles. An editor needs a reliable way to identify a
specific tuning parameter before taking another snapshot.

## Decision

Use the existing graph v1 unary, binary and strict selection records.
Store the opcode independently of the operator token because unary negation
and binary subtraction both use token 14. Preserve the common append order,
function-local ID space and 4,096-instruction bound.

Represent comparison results with `HivePredicate`. Each of the six integer
comparisons produces one. Only `hive_select` consumes a predicate, choosing
between two already computed `HiveValue` operands. Before appending a node,
validate every ID against its recorded result kind and check that all
operands belong to the same graph. This covers a caller copying a public
node ID into a handle of the wrong kind. Parameters are always integers.

Let `hive_find_literal(result, number)` scan the graph's current literal
records. Exactly one matching record yields its existing editable handle.
Missing and ambiguous matches raise `HiveError` without allocating a node
or changing the graph. Reusing a literal several times counts once. This
also works for a final handle returned by a compiler-generated builder.

Load the varint and string utility source units directly. Graph encoding
only needs the signed integer codec and two text operations. Qualify the
calls by their declaring modules, since the source unit names differ from
the module names. Programs that write files import the I/O package
themselves. This keeps unrelated I/O and pattern code out of a standalone
graph builder.

## Tradeoffs

Strict selection keeps the graph linear and both candidate computations
execute. It cannot skip a failing operation. Lazy branching and returning
a predicate from an integer function remain outside this writer's subset.
Searching by value takes linear time in the bounded instruction count.
It needs no index to update during edits. Callers with several identical
constants should retain the intended literal's handle.

The smaller imports depend on the current source layout. If a library
moves either file, update the import and keep the qualified module calls.

## Verification

Use the matching SDK from the standard-library checkout.

```sh
python3 -B tests/hive/run.py /path/to/sdk --native
```

Omit `--native` without LLVM. For framework binaries without an SDK archive,
add `--hive-path ..`. The runner compares ten snapshots on each enabled
route with the independent Python writer. The [kernel fixture](../../tests/hive/kernels.ny)
covers all six comparisons, mixed graph owners, altered IDs, missing and
ambiguous matches, and the size-changing edit of node 2. The compiler must
reject an integer operation on a predicate. The generated comparison entry
point returns 42. Ny and Matrix both include the emitted private distance
function and call it with negative, zero and positive inputs.

To measure import cost, compile the same integer graph author with
`--no-stdlib --emit-binary-nil --no-bundle` against each SDK. Compare
image sizes and run both images. The Stillwater scalar sweep with four
builders shrank from 614,832 bytes to 417,450 on Linux. The measured
author that also imports file I/O shrank from 618,327 to 566,907.
File size depends on the exact source and compiler. The serialized
graphs must still match on all routes.
