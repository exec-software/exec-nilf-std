@pragma once

module nil.std.model.gguf

import nil.std.core
import nil.std.collections
import nil.std.io
import nil.std.text

pub struct GgufMetadata
    # Zero means the projection is finished. Otherwise retry with at least
    # this many bytes from the start of the same file.
    required_bytes: i64
    version: i32
    big_endian: bool
    tensor_count: i64
    architecture: Option<text>
    name: Option<text>
    context_length: Option<i64>
    file_type: Option<i64>
    split_index: Option<i64>
    split_count: Option<i64>
end struct

class PrefixReader
    bytes: array<u8>
    length: i64
    offset: i64
    big_endian: bool
    required_bytes: i64
    error: text
    remaining_items: i32
end class

struct ContextLength
    key: text
    value: i64
end struct

pub fn metadata_prefix_limit() -> i64
    return 33554432
end fn

fn waiting(reader: PrefixReader) -> bool
    return reader.required_bytes != 0 or reader.error != ""
end fn

fn reserve(reader: PrefixReader, count: i64) -> bool
    if waiting(reader) then return false end if
    if count < 0 or count > metadata_prefix_limit() - reader.offset then
        reader.error = "GGUF metadata exceeds the 32 MiB prefix limit"
        return false
    end if
    if count > reader.length - reader.offset then
        reader.required_bytes = reader.offset + count
        return false
    end if
    reader.offset = reader.offset + count
    return true
end fn

fn read_bits(reader: PrefixReader, width: i32) -> i64
    let start = reader.offset
    if not reserve(reader, width as i64) then return 0 end if
    if width == 1 then return reader.bytes[start as i32] as i64 end if
    if width == 2 then
        if reader.big_endian then return read_u16_be(reader.bytes, start, reader.length).unwrap() as i64 end if
        return read_u16_le(reader.bytes, start, reader.length).unwrap() as i64
    end if
    if width == 4 then
        if reader.big_endian then return read_u32_be(reader.bytes, start, reader.length).unwrap() end if
        return read_u32_le(reader.bytes, start, reader.length).unwrap()
    end if
    if reader.big_endian then return read_i64_be(reader.bytes, start, reader.length).unwrap() end if
    return read_i64_le(reader.bytes, start, reader.length).unwrap()
end fn

fn read_length(reader: PrefixReader) -> i64
    let length = read_bits(reader, 8)
    if length < 0 then
        reader.error = "GGUF metadata count or length is outside the supported integer range"
    end if
    return length
end fn

# Width of scalar types in the published GGUF type table. Strings and
# arrays have additional length prefixes and a variable payload.
fn scalar_width(kind: i64) -> i32
    if kind == 0 or kind == 1 or kind == 7 then return 1 end if
    if kind == 2 or kind == 3 then return 2 end if
    if kind == 4 or kind == 5 or kind == 6 then return 4 end if
    if kind >= 10 and kind <= 12 then return 8 end if
    return 0
end fn

fn read_integer(reader: PrefixReader, kind: i64) -> Option<i64>
    let width = scalar_width(kind)
    let bits = read_bits(reader, width)
    # Both negative signed values and unsigned values above i64::MAX
    # are unsuitable for these projected counts.
    if bits < 0 then
        reader.error = "GGUF projected metadata integer is outside the supported range"
        return Option.None
    end if
    if (kind == 1 or kind == 3 or kind == 5) and bits >= ((1 as i64) << (width * 8 - 1)) then
        reader.error = "GGUF projected metadata integer is negative"
        return Option.None
    end if
    if waiting(reader) then return Option.None end if
    return Option.Some(bits)
end fn

fn integer_type(kind: i64) -> bool
    return kind <= 5 or kind == 10 or kind == 11
end fn

fn copy_text(reader: PrefixReader, start: i64, count: i64) -> Result<text, text>
    let mut bytes = new_u8(count as i32, 0 as u8)
    let mut index: i32 = 0
    while index < bytes.len() do
        bytes[index] = reader.bytes[(start as i32) + index]
        index = index + 1
    end while
    return decode_utf8(bytes, false)
end fn

fn read_projected_text(reader: PrefixReader, limit: i64) -> Option<text>
    let length = read_length(reader)
    if waiting(reader) then return Option.None end if
    if length > limit then
        reader.error = "GGUF projected metadata text exceeds its size limit"
        return Option.None
    end if
    let start = reader.offset
    if not reserve(reader, length) then return Option.None end if
    let decoded = copy_text(reader, start, length)
    if decoded.is_error() then
        reader.error = "GGUF projected metadata text contains invalid UTF-8 or NUL"
        return Option.None
    end if
    return Option.Some(decoded.unwrap())
end fn

fn read_key(reader: PrefixReader) -> text
    let length = read_length(reader)
    if waiting(reader) then return "" end if
    if length == 0 or length > 65535 then
        reader.error = "GGUF metadata key has an invalid length"
        return ""
    end if
    let start = reader.offset
    if not reserve(reader, length) then return "" end if
    # A longer key cannot name any projected field.
    if length > 512 then return "" end if
    let decoded = copy_text(reader, start, length)
    if decoded.is_error() then
        reader.error = "GGUF metadata key contains invalid UTF-8 or NUL"
        return ""
    end if
    return decoded.unwrap()
end fn

# Tokenizer tables often contain hundreds of thousands of strings. Walk their
# length words directly, without building values or recursing for each token.
fn skip_strings(reader: PrefixReader, count: i64) -> void
    let bytes = reader.bytes
    let available = reader.length
    let mut least: i32 = 0
    let mut step: i32 = 1
    if reader.big_endian then
        least = 7
        step = -1
    end if
    let mut cursor = reader.offset
    let mut index: i64 = 0
    while index < count do
        if cursor + 8 > available then
            reader.offset = cursor
            let _ = reserve(reader, 8)
            return
        end if
        let at = (cursor as i32) + least
        # A legal length fits into four bytes at the configured prefix limit.
        if bytes[at + step * 4] != (0 as u8) or bytes[at + step * 5] != (0 as u8) or
            bytes[at + step * 6] != (0 as u8) or bytes[at + step * 7] != (0 as u8) then
            reader.error = "GGUF metadata string exceeds the 32 MiB prefix limit"
            return
        end if
        let length = (bytes[at] as i64) | ((bytes[at + step] as i64) << 8) |
            ((bytes[at + step * 2] as i64) << 16) | ((bytes[at + step * 3] as i64) << 24)
        cursor = cursor + 8
        if length > available - cursor then
            reader.offset = cursor
            let _ = reserve(reader, length)
            return
        end if
        cursor = cursor + length
        index = index + 1
    end while
    reader.offset = cursor
end fn

fn skip_value(reader: PrefixReader, kind: i64, depth: i32) -> void
    let width = scalar_width(kind)
    if width > 0 then
        let _ = reserve(reader, width as i64)
        return
    end if
    if kind == 8 then
        let length = read_length(reader)
        let _ = reserve(reader, length)
        return
    end if
    if kind != 9 then
        reader.error = "GGUF metadata has an unknown value type"
        return
    end if
    if depth >= 16 then
        reader.error = "GGUF metadata arrays exceed the nesting limit"
        return
    end if

    let element = read_bits(reader, 4)
    let count = read_length(reader)
    if waiting(reader) then return end if
    let stride = scalar_width(element) as i64
    if stride > 0 then
        if count > (metadata_prefix_limit() - reader.offset) / stride then
            reader.error = "GGUF metadata array exceeds the 32 MiB prefix limit"
            return
        end if
        let _ = reserve(reader, count * stride)
        return
    end if
    if element != 8 and element != 9 then
        reader.error = "GGUF metadata array has an unknown element type"
        return
    end if
    if count > (reader.remaining_items as i64) then
        reader.error = "GGUF metadata exceeds the variable-length item limit"
        return
    end if
    reader.remaining_items = reader.remaining_items - (count as i32)
    if element == 8 then
        skip_strings(reader, count)
        return
    end if
    let mut index: i64 = 0
    while index < count and not waiting(reader) do
        skip_value(reader, element, depth + 1)
        index = index + 1
    end while
end fn

fn matches_context(key: text, architecture: Option<text>) -> bool
    if architecture.is_none() then return false end if
    return key == architecture.unwrap() + ".context_length"
end fn

fn find_context(candidates: vec<ContextLength>, architecture: Option<text>) -> Result<Option<i64>, text>
    let mut selected: Option<i64> = Option.None
    let mut index: i32 = 0
    while index < candidates.length() do
        let entry = candidates.get(index).unwrap()
        if matches_context(entry.key, architecture) then
            if selected.is_some() then return Result.Error("GGUF repeats its context length") end if
            selected = Option.Some(entry.value)
        end if
        index = index + 1
    end while
    return Result.Ok(selected)
end fn

# Inspect the bounded prefix of a GGUF v2 LE or v3 LE/BE file. Version and
# tensor count use 0 and -1 respectively while the fixed header is incomplete.
# Unknown selected fields are None, even when the inspection is finished.
# Finishing means all selected values were found or the declared metadata
# pairs were exhausted. Tensor descriptors and later unused entries are
# outside this projection. A caller holding EOF before required_bytes has
# truncated metadata and should handle it as such.
fn inspect_fields(bytes: array<u8>, inspect_split: bool) -> Result<GgufMetadata, text>
    let length = bytes.len() as i64
    if length > metadata_prefix_limit() then
        return Result.Error("GGUF prefix exceeds 32 MiB")
    end if
    let mut report = GgufMetadata {
        required_bytes: 4, version: 0, big_endian: false, tensor_count: -1,
        architecture: Option.None, name: Option.None, context_length: Option.None, file_type: Option.None,
        split_index: Option.None, split_count: Option.None
    }
    let reader = PrefixReader {
        bytes: bytes, length: length, offset: 0, big_endian: false,
        required_bytes: 0, error: "", remaining_items: 524288
    }
    let magic = read_bits(reader, 4)
    if waiting(reader) then return Result.Ok(report) end if
    if magic != 0x46554747 then return Result.Error("Expected GGUF magic bytes") end if

    let encoded_version = read_bits(reader, 4)
    if waiting(reader) then
        report.required_bytes = reader.required_bytes
        return Result.Ok(report)
    end if
    if encoded_version != 2 and encoded_version != 3 and encoded_version != 0x03000000 then
        return Result.Error("Unsupported GGUF version or byte order")
    end if
    reader.big_endian = encoded_version == 0x03000000
    report.big_endian = reader.big_endian
    report.version = encoded_version as i32
    if reader.big_endian then report.version = 3 end if

    let tensors = read_length(reader)
    if waiting(reader) then
        if reader.error != "" then return Result.Error(reader.error) end if
        report.required_bytes = reader.required_bytes
        return Result.Ok(report)
    end if
    report.tensor_count = tensors
    let pairs = read_length(reader)
    if pairs > 65536 then return Result.Error("GGUF metadata has too many entries") end if

    let mut early_contexts: vec<ContextLength> = vec<ContextLength>.new()
    let mut index: i64 = 0
    while index < pairs and not waiting(reader) do
        let key = read_key(reader)
        let kind = read_bits(reader, 4)
        if waiting(reader) then break end if

        if key == "general.architecture" and kind == 8 then
            if report.architecture.is_some() then return Result.Error("GGUF repeats its architecture") end if
            report.architecture = read_projected_text(reader, 256)
            let context = find_context(early_contexts, report.architecture)
            if context.is_error() then return Result.Error(context.unwrap_error()) end if
            report.context_length = context.unwrap()
        else if key == "general.name" and kind == 8 then
            if report.name.is_some() then return Result.Error("GGUF repeats its name") end if
            report.name = read_projected_text(reader, 16384)
        else if key == "general.file_type" and integer_type(kind) then
            if report.file_type.is_some() then return Result.Error("GGUF repeats its file type") end if
            let file_type = read_integer(reader, kind)
            if file_type.is_some() and file_type.unwrap() > (4294967295 as i64) then
                return Result.Error("GGUF file type exceeds the supported integer range")
            end if
            report.file_type = file_type
        else if inspect_split and (key == "split.no" or key == "split.count") then
            if not integer_type(kind) then return Result.Error("GGUF shard metadata must be integral") end if
            let value = read_integer(reader, kind)
            if not waiting(reader) then
                if value.is_none() or value.unwrap() > 65535 then
                    return Result.Error("GGUF shard metadata exceeds the supported integer range")
                end if
                if key == "split.no" then
                    if report.split_index.is_some() then return Result.Error("GGUF repeats its shard index") end if
                    report.split_index = value
                else
                    if report.split_count.is_some() then return Result.Error("GGUF repeats its shard count") end if
                    report.split_count = value
                end if
            end if
        else if integer_type(kind) and nil.std.text::ends_with(key, ".context_length") and
            (report.architecture.is_none() or matches_context(key, report.architecture)) then
            let value = read_integer(reader, kind)
            if value.is_some() and report.architecture.is_none() then
                if early_contexts.length() >= 256 then return Result.Error("GGUF has too many context lengths") end if
                early_contexts.push(ContextLength { key: key, value: value.unwrap() })
            else if value.is_some() and matches_context(key, report.architecture) then
                if report.context_length.is_some() then return Result.Error("GGUF repeats its context length") end if
                report.context_length = value
            end if
        else
            skip_value(reader, kind, 0)
        end if

        if not inspect_split and report.architecture.is_some() and report.name.is_some() and
            report.context_length.is_some() and report.file_type.is_some() then
            break
        end if
        index = index + 1
    end while

    if reader.error != "" then return Result.Error(reader.error) end if
    report.required_bytes = reader.required_bytes
    if inspect_split and report.required_bytes == 0 then
        if report.split_index.is_some() != report.split_count.is_some() then
            return Result.Error("GGUF shard metadata is incomplete")
        end if
        if report.split_index.is_some() and report.split_index.unwrap() >= report.split_count.unwrap() then
            return Result.Error("GGUF shard index is outside its declared shard count")
        end if
    end if
    return Result.Ok(report)
end fn

pub fn inspect_metadata(bytes: array<u8>) -> Result<GgufMetadata, text>
    return inspect_fields(bytes, false)
end fn

# Inspect all bounded GGUF metadata pairs, including the split count and
# zero-based index. An omitted split pair means an unsplit file only when
# required_bytes is zero. Tensor descriptors and payload are not read.
pub fn inspect_weight_metadata(bytes: array<u8>) -> Result<GgufMetadata, text>
    return inspect_fields(bytes, true)
end fn
