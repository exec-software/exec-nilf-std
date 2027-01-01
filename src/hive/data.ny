@pragma once

module nil.std.hive

import nil.std.core
import nil.std.io.binary
import nil.std.io.checksum

const HVD_HEADER: i64 = 20
const HVD_MAX_EDGE: i64 = 16384
const HVD_MAX_LOGICAL: i64 = 8388608

fn hive_data_word(blob: array<u8>, offset: i64, limit: i64) -> i64
    return nil::std::io::read_u32_le(blob, offset, limit).unwrap_or(-1)
end fn

# Read one pixel from a pinned HVD1 BGR24 data graph. The caller supplies
# stable bytes and a trusted lowercase SHA-256 of the entire encoded graph.
# Return 0xRRGGBB or -1 on any rejection. No file access or graph execution.
pub fn hive_data_pixel(blob: array<u8>, pin: text, x: i32, y: i32) -> i32
    let size = blob.len() as i64
    if size < HVD_HEADER or size > HVD_HEADER + HVD_MAX_EDGE * 4 + HVD_MAX_LOGICAL then return -1 end if
    if pin.len() != 64 or x < 0 or y < 0 then return -1 end if
    match nil::std::io::sha256_hex(blob)
        Result.Error(_) -> return -1
        Result.Ok(digest) -> if digest != pin then return -1 end if
    end match

    # Unsigned fields use i64. Bound both dimensions before multiplying.
    if hive_data_word(blob, 0, size) != 0x31445648 or hive_data_word(blob, 4, size) != 3 then return -1 end if
    let width = hive_data_word(blob, 8, size)
    let height = hive_data_word(blob, 12, size)
    if width < 1 or width > HVD_MAX_EDGE or height < 1 or height > HVD_MAX_EDGE then return -1 end if
    if (x as i64) >= width or (y as i64) >= height then return -1 end if
    let stride = width * 3
    let logical = stride * height
    if logical > HVD_MAX_LOGICAL or hive_data_word(blob, 16, size) != logical then return -1 end if

    # References introduce physical rows in order. Check the whole table
    # before sampling, including rows after the one the caller asked for.
    let payload = HVD_HEADER + height * 4
    if payload > size then return -1 end if
    let mut physical: i64 = 0
    let mut selected: i64 = 0
    let mut row: i64 = 0
    while row < height do
        let slot = hive_data_word(blob, HVD_HEADER + row * 4, payload)
        if slot < 0 or slot > physical then return -1 end if
        if slot == physical then physical = physical + 1 end if
        if row == (y as i64) then selected = slot end if
        row = row + 1
    end while
    if size != payload + physical * stride then return -1 end if

    let offset = (payload + selected * stride + (x as i64) * 3) as i32
    return (blob[offset] as i32) | ((blob[offset + 1] as i32) << 8) | ((blob[offset + 2] as i32) << 16)
end fn
