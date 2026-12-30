module tests.hive.author

import nil.std.core
import nil.std.io
import nil.std.hive

fn main() -> i32
    let mut names = ["x"]
    let g = hive_graph("relay", "twice", names)
    names[0] = "changed"
    let x = hive_param(g, 0)
    let k = hive_int(g, 2)
    let y = hive_add(hive_mul(x, k), k)
    if x.id != 1 or k.id != 2 or y.id != 4 then return 1 end if
    let first = hive_bytes(y)
    hive_edit(k, -8193)
    let second = hive_bytes(y)
    if k.id != 2 or y.id != 4 or second.len() != first.len() + 2 then return 2 end if
    if write_bytes_atomic("first.hvb", first, false).is_error() then return 3 end if
    if write_bytes_atomic("second.hvb", second, false).is_error() then return 4 end if

    let wide = hive_graph_i64("relay", "large", ["a", "b"])
    let low: i64 = -9223372036854775807 - 1
    let high: i64 = 9223372036854775807
    let minimum = hive_int(wide, low)
    let maximum = hive_int(wide, high)
    let diff = hive_sub(hive_param(wide, 1), hive_param(wide, 0))
    let result = hive_add(hive_add(diff, minimum), maximum)
    if write_bytes_atomic("wide.hvb", hive_bytes(result), false).is_error() then return 5 end if

    let chain = hive_graph("relay", "chain", ["root"])
    let mut sum = hive_param(chain, 0)
    let mut i: i32 = 0
    while i < 70 do
        sum = hive_add(sum, hive_int(chain, i))
        i = i + 1
    end while
    if sum.id != 141 then return 6 end if
    if write_bytes_atomic("chain.hvb", hive_bytes(sum), false).is_error() then return 7 end if

    let entry = hive_graph("generated", "main", [])
    let dividend = hive_int(entry, -23)
    let divisor = hive_int(entry, 5)
    let quotient = hive_div(dividend, divisor)
    let remainder = hive_mod(dividend, divisor)
    # NIL truncates toward zero. The signed quotient and remainder are -4 and -3.
    let tens = hive_mul(quotient, hive_int(entry, 10))
    let answer = hive_add(hive_add(tens, remainder), hive_int(entry, 85))
    if write_bytes_atomic("main.hvb", hive_bytes(answer), false).is_error() then return 8 end if

    let limits = hive_graph("relay", "limits", [])
    let small = hive_int(limits, -2147483648)
    let large = hive_int(limits, 2147483647)
    let both = hive_add(small, large)
    let bundle = hive_module([y, result, both])
    if write_bytes_atomic("bundle.hvb", bundle, false).is_error() then return 9 end if

    let line = hive_graph("scene", "centerline", ["depth"])
    let offset = hive_sub(hive_param(line, 0), hive_int(line, 43))
    let scaled = hive_mul(offset, hive_int(line, 4))
    let center = hive_add(hive_int(line, 164), scaled)
    if write_bytes_atomic("inline.hvb", hive_inline(center), false).is_error() then return 10 end if
    return 0
end fn
