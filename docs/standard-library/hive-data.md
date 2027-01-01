# Read a pinned Hivemind image

Use `hive_data_pixel(blob: array<u8>, pin: text, x: i32, y: i32) -> i32`
to sample one pixel of an HVD1 BGR24 data graph. Coordinates start at
the top left. The result is an integer in `0x000000..0xFFFFFF`. A
malformed graph, digest mismatch or invalid coordinate returns `-1`.

Here a 2 by 3 image stores two physical rows. The last logical row uses
the same bytes as the first. This Ny program prints `1122867` (`0x112233`)
and then `-1` after an edit to a different pixel.

```ny
module sample.pixel
import nil.std.core
import nil.std.hive.data

fn main() -> i32
    let blob = Convert.hex_to_bytes("4856443103000000020000000300000012000000000000000100000000000000332211c0b0a0ffffff000000")
    let pin = "ae95aa53f918a57d58a96ed091faba5826e905e03fac63c92ec487582e38fbc2"
    println(nil::std::hive::hive_data_pixel(blob, pin, 0, 2))
    blob[36] = 0 as u8
    println(nil::std::hive::hive_data_pixel(blob, pin, 0, 2))
    return 0
end fn
```

Matrix uses `read nil.std.hive.data` and
`nil.std.hive::hive-data-pixel with blob, pin, 0, 2`.
A Hivemind author includes `link("nil.std.hive.data")` and calls
`call("nil::std::hive::hive_data_pixel", blob, pin, 0, 2)`.

Supply the 64 lowercase hexadecimal digits of SHA-256 over the complete
encoded graph from a trusted source, such as a verified executable.
Computing a new pin from an untrusted file accepts whatever the file
contains. Keep the array stable during each call. Every sample checks
the digest and all row references, with no decoded image allocation.
Use this for spot checks and probes. Repeated sampling of every pixel
would hash the full graph once per pixel.

See [NIL-0289](../design/NIL-0289-pinned-data-graphs.md) for the layout,
bounds and trust assumptions.
