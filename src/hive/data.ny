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

# Validate the pin over the same bytes the caller will query.
fn hive_data_size(blob: array<u8>, pin: text, kind: i64) -> i64
    let size = blob.len() as i64
    if size < HVD_HEADER or size > HVD_HEADER + HVD_MAX_EDGE * 4 + HVD_MAX_LOGICAL then return -1 end if
    if pin.len() != 64 then return -1 end if
    match nil::std::io::sha256_hex(blob)
        Result.Error(_) -> return -1
        Result.Ok(digest) -> if digest != pin then return -1 end if
    end match
    if hive_data_word(blob, 0, size) != 0x31445648 or hive_data_word(blob, 4, size) != kind then return -1 end if
    return size
end fn

# Validate all references, including those after the requested span.
# A short final page must introduce a new payload.
fn hive_span_offset(blob: array<u8>, size: i64, logical: i64, stride: i64, wanted: i64) -> i64
    let count = (logical + stride - 1) / stride
    let payload = HVD_HEADER + count * 4
    if payload > size or wanted < 0 or wanted >= count then return -1 end if
    let mut physical: i64 = 0
    let mut selected: i64 = 0
    let mut span: i64 = 0
    while span < count do
        let slot = hive_data_word(blob, HVD_HEADER + span * 4, payload)
        if slot < 0 or slot > physical then return -1 end if
        if slot < physical and (span + 1) * stride > logical then return -1 end if
        if slot == physical then physical = physical + 1 end if
        if span == wanted then selected = slot end if
        span = span + 1
    end while
    if size != payload + physical * stride - (count * stride - logical) then return -1 end if
    return payload + selected * stride
end fn

# Read an unsigned byte in an opaque HVD1 graph. An HVA1 host supplies
# the selected HVD1 segment, its approved leaf digest and a local offset.
pub fn hive_data_byte(blob: array<u8>, pin: text, offset: i32) -> i32
    if offset < 0 then return -1 end if
    let size = hive_data_size(blob, pin, 1)
    if size < 0 then return -1 end if
    if hive_data_word(blob, 8, size) != 0 or hive_data_word(blob, 12, size) != 0 then return -1 end if
    let logical = hive_data_word(blob, 16, size)
    let position = offset as i64
    if logical > HVD_MAX_LOGICAL or position >= logical then return -1 end if
    let start = hive_span_offset(blob, size, logical, 4096, position / 4096)
    if start < 0 then return -1 end if
    return blob[(start + position % 4096) as i32] as i32
end fn

# Return one pinned BGR24 pixel as 0xRRGGBB or -1 on rejection.
pub fn hive_data_pixel(blob: array<u8>, pin: text, x: i32, y: i32) -> i32
    if x < 0 or y < 0 then return -1 end if
    let size = hive_data_size(blob, pin, 3)
    if size < 0 then return -1 end if
    let width = hive_data_word(blob, 8, size)
    let height = hive_data_word(blob, 12, size)
    if width < 1 or width > HVD_MAX_EDGE or height < 1 or height > HVD_MAX_EDGE then return -1 end if
    if (x as i64) >= width or (y as i64) >= height then return -1 end if
    let stride = width * 3
    let logical = stride * height
    if logical > HVD_MAX_LOGICAL or hive_data_word(blob, 16, size) != logical then return -1 end if
    let start = hive_span_offset(blob, size, logical, stride, y as i64)
    if start < 0 then return -1 end if
    let offset = (start + (x as i64) * 3) as i32
    return (blob[offset] as i32) | ((blob[offset + 1] as i32) << 8) | ((blob[offset + 2] as i32) << 16)
end fn
