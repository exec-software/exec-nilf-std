module tests.hive.kernels

import nil.std.core
import nil.std.hive
import nil.std.io

@kernel(build_scaled)
fn scaled(x: i32) -> i32
    return x * 2
end fn

fn check_extension() -> i32
    let value = build_scaled("scene")
    let before = hive_inline(value)
    let owner = hive_graph_of(value)
    let x = hive_param(owner, 0)
    if x.id != 1 or value.id != 3 then return 30 end if

    # An identical builder call owns a separate graph, even in the same module.
    let other = build_scaled("scene")
    attempt
        hive_add(value, hive_param(hive_graph_of(other), 0))
        return 31
    fault HiveError as problem
        if problem.message == "" then return 32 end if
    end attempt

    let offset = hive_int(owner, 4)
    let changed = hive_add(value, offset)
    if offset.id != 4 or changed.id != 5 or hive_find_literal(x, 4).id != 4 then return 33 end if
    # Write both snapshots after appending, so the host checks the old bytes too.
    if write_bytes_atomic("scaled.hvb", before, false).is_error() then return 34 end if
    if write_bytes_atomic("extended.hvb", hive_inline(changed), false).is_error() then return 35 end if
    return 0
end fn

fn rejects(index: i32, x: HiveValue, below: HivePredicate, result: HiveValue) -> bool
    let other = hive_graph("scene", "distance", ["x"])
    let y = hive_param(other, 0)
    let other_below = hive_lt(y, hive_int(other, 0))
    let mut wrong_value = x
    wrong_value.id = below.id
    let mut wrong_predicate = below
    wrong_predicate.id = x.id
    attempt
        if index == 0 then hive_lt(x, y) end if
        if index == 1 then hive_select(below, x, y) end if
        if index == 2 then hive_select(below, y, x) end if
        if index == 3 then hive_select(other_below, x, x) end if
        if index == 4 then hive_select(wrong_predicate, x, x) end if
        if index == 5 then hive_neg(wrong_value) end if
        if index == 6 then hive_add(x, wrong_value) end if
        if index == 7 then hive_select(below, wrong_value, x) end if
        if index == 8 then hive_inline(wrong_value) end if
        if index == 9 then hive_bytes(wrong_value) end if
        if index == 10 then hive_find_literal(wrong_value, 0) end if
        if index == 11 then hive_find_literal(result, 99) end if
        if index == 12 then
            let duplicate = hive_int(other, 0)
            hive_find_literal(duplicate, 0)
        end if
        if index == 13 then
            wrong_predicate.id = result.id
            hive_select(wrong_predicate, x, x)
        end if
        if index == 14 then
            wrong_predicate.id = 0
            hive_select(wrong_predicate, x, x)
        end if
        if index == 15 then
            wrong_predicate.id = 1000
            hive_select(wrong_predicate, x, x)
        end if
        if index == 16 then hive_graph_of(wrong_value) end if
        if index == 17 then
            wrong_value.id = 0
            hive_graph_of(wrong_value)
        end if
        if index == 18 then
            wrong_value.id = result.id + 1
            hive_graph_of(wrong_value)
        end if
    fault HiveError as problem
        return problem.message != ""
    end attempt
    return false
end fn

fn main() -> i32
    let graph = hive_graph("scene", "distance", ["x"])
    let x = hive_param(graph, 0)
    let below = hive_lt(x, hive_int(graph, 0))
    let result = hive_select(below, hive_neg(x), x)
    if below.id != 3 or result.id != 5 then return 1 end if
    let mut i: i32 = 0
    while i < 19 do
        if not rejects(i, x, below, result) then return i + 40 end if
        i = i + 1
    end while
    let before = hive_inline(result)
    let threshold = hive_find_literal(result, 0)
    if threshold.id != 2 then return 18 end if
    hive_edit(threshold, -8193)
    if hive_find_literal(result, -8193).id != 2 then return 19 end if
    attempt
        hive_find_literal(result, 0)
        return 20
    fault HiveError as problem
        if problem.message == "" then return 21 end if
    end attempt
    if write_bytes_atomic("distance.hvb", before, false).is_error() then return 22 end if
    if write_bytes_atomic("shifted.hvb", hive_inline(result), false).is_error() then return 23 end if

    let wide = hive_graph_i64("relations", "main", [])
    let a = hive_int(wide, -11)
    let b = hive_int(wide, 5)
    let answer = hive_int(wide, 42)
    let fallback = hive_int(wide, 1)
    let eq = hive_select(hive_eq(a, b), fallback, answer)
    let ne = hive_select(hive_ne(a, b), eq, fallback)
    let lt = hive_select(hive_lt(a, b), ne, fallback)
    let gt = hive_select(hive_gt(a, b), fallback, lt)
    let le = hive_select(hive_le(a, a), gt, fallback)
    let ge = hive_select(hive_ge(b, b), le, fallback)
    if write_bytes_atomic("relations.hvb", hive_bytes(ge), false).is_error() then return 24 end if
    return check_extension()
end fn
