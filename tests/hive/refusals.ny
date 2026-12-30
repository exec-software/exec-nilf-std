module tests.hive.refusals

import nil.std.hive

fn refused(index: i32, g: HiveGraph, x: HiveValue, k: HiveValue) -> bool
    attempt
        if index == 0 then hive_graph("", "f", []) end if
        if index == 1 then hive_graph("relay", "bad name", []) end if
        if index == 2 then hive_graph("relay", "f", ["x", "x"]) end if
        if index == 3 then hive_graph("relay", "f", ["__hvb_2"]) end if
        if index == 4 then hive_graph("relay", "f", ["1x"]) end if
        if index == 5 then hive_graph("relay", "f", ["é"]) end if
        if index == 6 then hive_param(g, -1) end if
        if index == 7 then hive_param(g, 1) end if
        if index == 8 then hive_edit(x, 4) end if
        if index == 9 then hive_int(g, 2147483648) end if
        if index == 10 then hive_edit(k, -2147483649) end if
        if index == 11 then
            let other = hive_graph("relay", "f", ["x"])
            hive_mul(x, hive_param(other, 0))
        end if
        if index == 12 then
            let mut names: array<text> = []
            while names.len() < 129 do names.push("p") end while
            hive_graph("relay", "f", names)
        end if
        if index == 13 then
            let mut name = "a"
            while name.len() < 256 do name = name + name end while
            hive_graph("relay", name, [])
        end if
        if index == 14 then hive_module([]) end if
        if index == 15 then hive_module([x, k]) end if
        if index == 16 then
            let other = hive_graph("elsewhere", "g", ["x"])
            hive_module([x, hive_param(other, 0)])
        end if
        if index == 17 then
            let mut group: array<HiveValue> = []
            while group.len() < 17 do group.push(x) end while
            hive_module(group)
        end if
    fault HiveError as problem
        return problem.message != ""
    end attempt
    return false
end fn

fn main() -> i32
    let g = hive_graph("relay", "f", ["x"])
    let x = hive_param(g, 0)
    let k = hive_int(g, 1)
    let before = hive_bytes(k)
    let mut i: i32 = 0
    while i < 18 do
        if not refused(i, g, x, k) then return i + 1 end if
        i = i + 1
    end while
    let after = hive_bytes(k)
    if before.len() != after.len() then return 19 end if
    i = 0
    while i < before.len() do
        if before[i] != after[i] then return 20 end if
        i = i + 1
    end while
    let sum = hive_add(x, k)
    if sum.id != 3 then return 21 end if
    attempt
        hive_edit(sum, 0)
        return 22
    fault HiveError as problem
        if problem.message == "" then return 23 end if
    end attempt
    let empty = hive_graph("relay", "f", [])
    i = 0
    while i < 4096 do
        hive_int(empty, i)
        i = i + 1
    end while
    attempt
        hive_int(empty, 1)
        return 24
    fault HiveError as problem
        if problem.message == "" then return 25 end if
    end attempt
    return 0
end fn
