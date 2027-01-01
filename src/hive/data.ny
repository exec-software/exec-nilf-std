@pragma once

module nil.std.hive

import nil.std.core
import nil.std.io.binary
import nil.std.io.checksum

const HVD_HEADER: i64 = 20
const HVD_PAGE: i64 = 4096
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
fn hive_payload_start(blob: array<u8>, size: i64, logical: i64, stride: i64) -> i64
    let count = (logical + stride - 1) / stride
    let payload = HVD_HEADER + count * 4
    if payload > size then return -1 end if
    let mut physical: i64 = 0
    let mut span: i64 = 0
    while span < count do
        let slot = hive_data_word(blob, HVD_HEADER + span * 4, payload)
        if slot < 0 or slot > physical then return -1 end if
        if slot < physical and (span + 1) * stride > logical then return -1 end if
        if slot == physical then physical = physical + 1 end if
        span = span + 1
    end while
    if size != payload + physical * stride - (count * stride - logical) then return -1 end if
    return payload
end fn

# The caller has checked the entire table and the logical coordinates.
fn hive_span_offset(blob: array<u8>, payload: i64, stride: i64, span: i64) -> i64
    return payload + hive_data_word(blob, HVD_HEADER + span * 4, payload) * stride
end fn

fn hive_byte_payload(blob: array<u8>, pin: text, offset: i32, length: i32) -> i64
    if offset < 0 or length < 1 or (length as i64) > HVD_PAGE then return -1 end if
    let size = hive_data_size(blob, pin, 1)
    if size < 0 then return -1 end if
    if hive_data_word(blob, 8, size) != 0 or hive_data_word(blob, 12, size) != 0 then return -1 end if
    let logical = hive_data_word(blob, 16, size)
    if logical > HVD_MAX_LOGICAL or (offset as i64) + (length as i64) > logical then return -1 end if
    return hive_payload_start(blob, size, logical, HVD_PAGE)
end fn

# Read an unsigned byte in an opaque HVD1 graph. An HVA1 host supplies
# the selected HVD1 segment, its approved leaf digest and a local offset.
pub fn hive_data_byte(blob: array<u8>, pin: text, offset: i32) -> i32
    let payload = hive_byte_payload(blob, pin, offset, 1)
    if payload < 0 then return -1 end if
    let position = offset as i64
    let start = hive_span_offset(blob, payload, HVD_PAGE, position / HVD_PAGE)
    return blob[(start + position % HVD_PAGE) as i32] as i32
end fn

# A successful probe always returns 1..4096 copied bytes. An empty
# array signals rejection, including a range extending past the last page.
pub fn hive_data_bytes(blob: array<u8>, pin: text, offset: i32, length: i32) -> array<u8>
    let mut result: array<u8> = []
    let payload = hive_byte_payload(blob, pin, offset, length)
    if payload < 0 then return result end if
    let mut position = offset as i64
    let stop = position + (length as i64)
    # Adjacent logical pages can refer to unrelated or identical payloads.
    while position < stop do
        let start = hive_span_offset(blob, payload, HVD_PAGE, position / HVD_PAGE)
        let within = position % HVD_PAGE
        let mut count = HVD_PAGE - within
        if count > stop - position then count = stop - position end if
        let mut i: i64 = 0
        while i < count do
            result.push(blob[(start + within + i) as i32])
            i = i + 1
        end while
        position = position + count
    end while
    return result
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
    let payload = hive_payload_start(blob, size, logical, stride)
    if payload < 0 then return -1 end if
    let start = hive_span_offset(blob, payload, stride, y as i64)
    let offset = (start + (x as i64) * 3) as i32
    return (blob[offset] as i32) | ((blob[offset + 1] as i32) << 8) | ((blob[offset + 2] as i32) << 16)
end fn
