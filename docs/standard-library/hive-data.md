# Read pinned Hivemind data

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

## Read an arbitrary byte

For a kind 1 HVD1 graph use `hive_data_byte(blob, pin, offset)`. The
zero-based offset counts logical bytes. Success returns 0 through 255
as an `i32`. Failure returns −1, leaving both zero and 255 available.
Use the same import as the pixel reader.

| Language | Expression |
| --- | --- |
| Ny | `nil::std::hive::hive_data_byte(blob, pin, offset)` |
| Matrix | `nil.std.hive::hive-data-byte with blob, pin, offset` |
| Hivemind | `g.call("nil::std::hive::hive_data_byte", blob, pin, offset)` |

For example, file offset 1,048,577 in a segmented HVA1 archive refers
to segment 1, byte 1. The SDK host opens the archive with the approved
root digest. It supplies this function with that segment's encoded HVD1
bytes, the segment digest from the checked index and the local offset 1.
The host handles large file offsets. The guest checks every page
reference in the segment before reading the byte.

For a detailed example see [NIL-0298](../design/NIL-0298-pinned-bytes.md).

## Read a logical range

Use `hive_data_bytes(blob, pin, offset, length)` for 1 through 4096
consecutive bytes in a kind 1 HVD1 graph. Both arguments after the pin
are `i32`. At offset 4095, a length of four reads the final byte of
the first page and the first three bytes of the next logical page.
The two pages can share storage.

| Language | Expression |
| --- | --- |
| Ny | `nil::std::hive::hive_data_bytes(blob, pin, 4095, 4)` |
| Matrix | `nil.std.hive::hive-data-bytes with blob, pin, 4095, 4` |
| Hivemind | `g.call("nil::std::hive::hive_data_bytes", blob, pin, 4095, 4)` |

Check the returned `array<u8>` length before interpreting its contents.
An empty array signals a bad pin, invalid graph or out-of-bounds request.
Success returns exactly the requested number of bytes in a fresh array.
Editing the result leaves the input graph untouched.

For values crossing a 1 MiB HVA1 segment boundary, the host must pass
each segment to a separate probe with its own approved leaf digest.
Combine the pieces only after both probes succeed. See
[NIL-0300](../design/NIL-0300-pinned-ranges.md) for the validation steps.
