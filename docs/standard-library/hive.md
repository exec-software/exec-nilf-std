# Authoring Hivemind integer graphs in NIL

`nil.std.hive` writes Hivemind graph v1 binary source. A program can build a
kernel once, change a literal and send independent snapshots to a host that
compiles or reloads them. The writer needs neither a Python runtime nor
access to the filesystem. The host decides what to do with the bytes.

```ny
import nil.std.hive

let g = hive_graph("relay", "twice", ["x"])
let x = hive_param(g, 0)
let k = hive_int(g, 2)
let y = hive_add(hive_mul(x, k), k)
let before = hive_bytes(y)
hive_edit(k, -8193)
let after = hive_bytes(y)
```

The function `relay.twice(x: i32) -> i32` first computes `x * 2 + 2`.
The two uses of node 2 now read `-8193` in `after`. The earlier bytes in
`before` still describe the original computation. SDKs with operator
overloads can also write `let y = x * k + k`. Use the named functions from
any frontend that imports the package.

## Graph operations

| Call | Result and behavior |
| --- | --- |
| `hive_graph(unit_name, function_name, parameters)` | A `HiveGraph` with `i32` parameters and result. Takes two text names and a copied `array<text>` of parameter names. |
| `hive_graph_i64(unit_name, function_name, parameters)` | The same contract with `i64` parameters and result. |
| `hive_param(g, index)` | The `HiveValue` for a zero-based `i32` parameter index. |
| `hive_int(g, number)` | A fresh literal handle. The `i64` argument must fit the function's scalar type. |
| `hive_add(a, b)`, `hive_sub(a, b)`, `hive_mul(a, b)` | Append `+`, `-` or `*` and return the new handle. Both operands must belong to the same graph. |
| `hive_div(a, b)`, `hive_mod(a, b)` | Append integer division `/` or remainder `%` in the same graph. NIL truncates the quotient toward zero. For `-23` and `5`, the results are `-4` and `-3`. |
| `hive_edit(k, number)` | Replace one literal in place. Every use observes the replacement in subsequent snapshots. |
| `hive_bytes(value)` | An independent `array<u8>` containing a module and one public function returning the selected value. |
| `hive_inline(value)` | A private function declaration without a module header. Include it directly in Ny or Matrix source to use the caller's module identity. |
| `hive_module(results)` | One module exporting the functions of the selected `array<HiveValue>` in order. All share the same module name and have distinct function names. |

A `HiveValue` refers to a node in one function. Its public `id` starts at
one, in parameter order followed by instruction order. Each snapshot emits
every appended instruction, including unused ones, then a synthetic return
at the next ID. Adding instructions can move this return. Changing the
encoded length of a constant leaves all IDs intact.

Handles keep the graph's storage alive. Copies share that storage. Use one
writer at a time for each graph, including when taking a snapshot. Independent
graphs need no shared registry. A snapshot contains only bytes and may outlive
all its handles.

## Checked limits

Each module has 1 to 16 functions. Each function has up to 128 distinct
parameters and 4,096 literal or arithmetic instructions. Each name is one
ASCII identifier matching `[A-Za-z_][A-Za-z_0-9]*`, at most 255 bytes and
outside the compiler's reserved `__hvb_` prefix. Dotted module paths, mixed
scalar signatures, branches and calls are outside this writer's subset.

Invalid names, handles, operands, edits, sizes and scalar ranges raise
`HiveError` with a message. A rejected request leaves existing nodes and
IDs unchanged. The writer records operations without evaluating them.
At execution, division and remainder reject zero divisors and the signed
minimum divided by `-1` under the usual NIL arithmetic rules.

```ny
attempt
    hive_edit(x, 3)
fault HiveError as problem
    println(problem.message)
end attempt
```

The [author fixture](../../tests/hive/author.ny) shows both widths,
multi-function export, a private inline declaration and explicit publication
with `write_bytes_atomic`.
See [NIL-0265](../design/NIL-0265-hivemind-graph-writer.md) for the wire
contract and compatibility tests.
