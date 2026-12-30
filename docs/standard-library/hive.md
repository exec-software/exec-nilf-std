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
| `hive_graph_of(value)` | Recover the live `HiveGraph` that owns a checked integer value or parameter. |
| `hive_param(g, index)` | The `HiveValue` for a zero-based `i32` parameter index. |
| `hive_int(g, number)` | A fresh literal handle. The `i64` argument must fit the function's scalar type. |
| `hive_neg(value)` | Append unary negation and return an integer handle. |
| `hive_add(a, b)`, `hive_sub(a, b)`, `hive_mul(a, b)` | Append `+`, `-` or `*` and return the new handle. Both operands must belong to the same graph. |
| `hive_div(a, b)`, `hive_mod(a, b)` | Append integer division `/` or remainder `%` in the same graph. NIL truncates the quotient toward zero. For `-23` and `5`, the results are `-4` and `-3`. |
| `hive_eq(a, b)`, `hive_ne(a, b)`, `hive_lt(a, b)`, `hive_gt(a, b)`, `hive_le(a, b)`, `hive_ge(a, b)` | Compare two integer handles using `==`, `!=`, `<`, `>`, `<=` or `>=`. Each call returns a `HivePredicate`. |
| `hive_select(predicate, when_true, when_false)` | Choose between two integer handles in the predicate's graph. The result is a `HiveValue`. Both operands execute before selection. |
| `hive_find_literal(result, number)` | Return the only literal with this `i64` value in the graph. Raise `HiveError` if none or several match. |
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

## Extending a generated kernel

A builder returns the node that holds the result. Use `hive_graph_of` to
add a constant or look up a parameter in the same graph. For example,
this Ny program extends the calculation after saving its original bytes.

```ny
import nil.std.hive

@kernel(build_scaled)
fn scaled(x: i32) -> i32
    return x * 2
end fn

fn main() -> i32
    let result = build_scaled("scene")
    let before = hive_inline(result)
    let owner = hive_graph_of(result)
    let adjusted = hive_add(result, hive_int(owner, 4))
    let after = hive_inline(adjusted)
    println(before.len())
    println(after.len())
    return 0
end fn
```

At input 19 the first declaration returns 38 and the second returns 42.
The scalar function stays unchanged. Each builder call creates a new
owner, so a second call cannot supply operands for the first. Save the
earlier bytes before extending the graph. Serializing the old result
again includes the new records too. See [NIL-0273](../design/NIL-0273-graph-ownership.md)
for validation and lifetime details.

## Selecting a value and finding its tuning parameter

Stillwater computes a horizontal distance using a comparison and a negation.
The resulting graph has one parameter and four instructions.

```ny
let scene = hive_graph("scene", "distance", ["x"])
let x = hive_param(scene, 0)
let below = hive_lt(x, hive_int(scene, 0))
let distance = hive_select(below, hive_neg(x), x)
let original = hive_inline(distance)
let threshold = hive_find_literal(distance, 0)
hive_edit(threshold, -8193)
let shifted = hive_inline(distance)
```

The comparison has ID 3. Its `HivePredicate` can only be used as the first
operand of `hive_select`. This is a strict selection. Both candidate values
have already been computed, so this operation cannot guard a division by
zero or skip expensive work.

When a builder returns only its result handle, `hive_find_literal` searches
all literal nodes in that graph, including unused ones. The search reads
the current values and leaves the graph unchanged. Sharing one literal
across several operations still gives one match. If two separate literals
have equal values, keep the handle returned by `hive_int` to edit a specific
one. Negated expressions are instructions, so only explicit literals match.

## Checked limits

Each module has 1 to 16 functions. Each function has up to 128 distinct
parameters and 4,096 instructions across all operations. Each name is one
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
contract and [NIL-0270](../design/NIL-0270-integer-kernel-predicates.md)
for predicate validation, selection and literal lookup.
