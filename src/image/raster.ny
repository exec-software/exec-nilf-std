@pragma once

module nil.std.image

import nil.std.core

pub struct EncodedImage
    media_type: text
    width: i64
    height: i64
end struct

fn octet(data: array<u8>, offset: i64) -> i64
    return data[offset as i32] as i64
end fn

fn uint16(data: array<u8>, offset: i64) -> i64
    return octet(data, offset) * 256 + octet(data, offset + 1)
end fn

fn uint32(data: array<u8>, offset: i64) -> i64
    return uint16(data, offset) * 65536 + uint16(data, offset + 2)
end fn

fn bounded_dimensions(width: i64, height: i64, max_edge: i64, max_pixels: i64) -> bool
    return width > 0 and height > 0 and width <= max_edge and height <= max_edge and width <= max_pixels / height
end fn

fn png_matches(data: array<u8>) -> bool
    return data.len() >= 8 and uint32(data, 0) == 0x89504e47 and uint32(data, 4) == 0x0d0a1a0a
end fn

fn png_info(data: array<u8>, max_edge: i64, max_pixels: i64) -> Result<EncodedImage, text>
    let malformed = "The PNG image header is incomplete or malformed."
    let size = data.len() as i64
    if size < 33 or uint32(data, 8) != 13 or uint32(data, 12) != 0x49484452 then
        return Result.Error(malformed)
    end if

    let width = uint32(data, 16)
    let height = uint32(data, 20)
    if not bounded_dimensions(width, height, max_edge, max_pixels) then
        return Result.Error("The image exceeds the configured dimensions or pixel limit.")
    end if

    let mut offset: i64 = 8
    let mut chunks = 0
    while offset <= size - 12 and chunks < 16384 do
        chunks = chunks + 1
        let length = uint32(data, offset)
        let content = offset + 8
        if length > size - content - 4 then return Result.Error(malformed) end if
        let tag = uint32(data, offset + 4)
        if tag == 0x6663544c then  # fcTL
            if length != 26 then return Result.Error(malformed) end if
            let frame_width = uint32(data, content + 4)
            let frame_height = uint32(data, content + 8)
            let x = uint32(data, content + 12)
            let y = uint32(data, content + 16)
            if not bounded_dimensions(frame_width, frame_height, max_edge, max_pixels) or
               x > width - frame_width or y > height - frame_height then
                return Result.Error("A PNG animation frame exceeds its canvas or the configured limits.")
            end if
        else if tag == 0x49454e44 then  # IEND
            if length != 0 then return Result.Error(malformed) end if
            return Result.Ok(EncodedImage { media_type: "image/png", width: width, height: height })
        end if
        offset = content + length + 4
    end while
    return Result.Error(malformed)
end fn

fn jpeg_info(data: array<u8>, max_edge: i64, max_pixels: i64) -> Result<EncodedImage, text>
    let malformed = "The JPEG image header is incomplete or malformed."
    let size = data.len() as i64
    let mut offset: i64 = 2
    let mut markers = 0
    while offset < size and markers < 16384 do
        if octet(data, offset) != 255 then return Result.Error(malformed) end if
        let padding_start = offset
        while offset < size and offset - padding_start < 4096 and octet(data, offset) == 255 do
            offset = offset + 1
        end while
        if offset == size or octet(data, offset) == 255 then return Result.Error(malformed) end if
        markers = markers + 1
        let marker = octet(data, offset)
        offset = offset + 1
        if marker == 217 or marker == 218 then break end if
        if marker == 1 or (marker >= 208 and marker <= 216) then continue end if
        if offset + 2 > size then return Result.Error(malformed) end if
        let length = uint16(data, offset)
        if length < 2 or length > size - offset then return Result.Error(malformed) end if
        if marker >= 192 and marker <= 207 and marker != 196 and marker != 200 and marker != 204 then
            if length < 8 then return Result.Error(malformed) end if
            let width = uint16(data, offset + 5)
            let height = uint16(data, offset + 3)
            if not bounded_dimensions(width, height, max_edge, max_pixels) then
                return Result.Error("The image exceeds the configured dimensions or pixel limit.")
            end if
            return Result.Ok(EncodedImage { media_type: "image/jpeg", width: width, height: height })
        end if
        offset = offset + length
    end while
    return Result.Error(malformed)
end fn

# Report PNG or JPEG dimensions without decoding pixels. Checks both the PNG
# canvas and APNG frame bounds. This checks container metadata, not image data
# integrity, and limits the number of chunks or markers scanned.
pub fn inspect_png_jpeg(data: array<u8>, max_edge: i64, max_pixels: i64) -> Result<EncodedImage, text>
    if max_edge <= 0 or max_pixels <= 0 then return Result.Error("Image limits must be positive.") end if
    if png_matches(data) then return png_info(data, max_edge, max_pixels) end if
    if data.len() >= 4 and uint16(data, 0) == 65496 then return jpeg_info(data, max_edge, max_pixels) end if
    return Result.Error("Image preview supports PNG and JPEG.")
end fn

# Pack the low 24 bits of each row-major pixel into B, G, R bytes at
# offset. Repeat pixels and rows by scale. Width, height and scale must
# be positive. Check both arrays before writing any destination byte.
@intrinsic("image.try_pack_bgr24")
pub fn try_pack_bgr24(pixels: array<i32>, width: i32, height: i32, scale: i32, destination: array<u8>, offset: i32) -> bool
