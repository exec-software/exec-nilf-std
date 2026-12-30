# NIL-0273 · Recover the owner of a generated integer graph

- **Status** Proposed for the modular SDK
- **Scope** Shared `nil.std.hive` writer and kernel fixtures

## Context

A kernel builder returns a `HiveValue`. An editor can already serialize it
or [find a unique literal](NIL-0270-integer-kernel-predicates.md). To
append a new constant or retrieve an input, the editor also needs the
owning `HiveGraph`. Calling the builder again creates a separate graph.
The same function signature and node numbers do not establish ownership.

## Decision

Expose `hive_graph_of(value: HiveValue) -> HiveGraph` across NIL frontends.
Validate the ID and recorded integer result kind with `hive_check_value`
before returning the graph stored in the handle. A zero ID, an ID beyond
the last record or an ID naming a predicate raises `HiveError`. A parameter
is a valid integer handle.

The returned graph shares the current records and ownership marker. Lookup
appends no instructions. The caller can use `hive_param` and `hive_int`
with this graph, combine the new handles with the original result and
serialize another snapshot. The [existing graph format](NIL-0265-hivemind-graph-writer.md)
and cross-graph operand checks remain unchanged.

## Tradeoffs

Recovery takes constant time and needs no global registry. A recovered
handle gives the caller access to the same mutable graph, so callers
must coordinate edits and snapshots. The writer emits every appended
instruction, even if an older result is selected again. Save the original
bytes before extension to retain the earlier declaration. The synthetic
return can move when records are added. Existing node IDs stay stable.

## Verification

From the standard library checkout with a matching SDK, run

```sh
python3 -IB tests/hive/run.py "$NIL_SDK" --native
```

Omit `--native` on a VM-only build. The [kernel fixture](../../tests/hive/kernels.ny)
takes a snapshot of `x * 2`, recovers its owner, appends `+ 4` and writes
both snapshots after the extension. The [runner](../../tests/hive/run.py)
compares all twelve outputs per route with the independent Hivemind writer.
Ny and Matrix include the extended graph and check that 19 gives 42.
The fixture rejects mixed owners and invalid integer handles, then checks
that the next two appended IDs are 4 and 5.
