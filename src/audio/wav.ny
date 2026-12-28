@pragma once

module nil.std.audio

import nil.std.core
import nil.std.collections

pub struct PcmWave
    sample_rate: i64
    channels: i64
    bits_per_sample: i64
    frames: i64
    encoding: text
    data_offset: i64
    data_bytes: i64
end struct

fn octet(data: array<u8>, offset: i64) -> i64
    return data[offset as i32] as i64
end fn

fn le16(data: array<u8>, offset: i64) -> i64
    return octet(data, offset) | (octet(data, offset + 1) << 8)
end fn

fn le32(data: array<u8>, offset: i64) -> i64
    return le16(data, offset) | (le16(data, offset + 2) << 16)
end fn

fn valid_extensible_layout(data: array<u8>, offset: i64, length: i64, channels: i64, bits: i64) -> bool
    if length < 40 then return false end if
    let extra = le16(data, offset + 16)
    if extra < 22 or extra + 18 > length or le16(data, offset + 18) != bits then return false end if
    let mask = le32(data, offset + 20)
    if mask != 0 and not (channels == 1 and mask == 4) and not (channels == 2 and mask == 3) then return false end if
    # PCM/IEEE-float KSDATAFORMAT subtype, with the first DWORD carrying the format.
    return le32(data, offset + 28) == 0x00100000 and
        le32(data, offset + 32) == 0xaa000080 and le32(data, offset + 36) == 0x719b3800
end fn

fn inspect(data: array<u8>, max_frames: i64, permit_stream_sizes: bool) -> Result<PcmWave, text>
    let length = data.len() as i64
    if length < 44 or le32(data, 0) != 0x46464952 or le32(data, 8) != 0x45564157 then
        return Result.Error("Expected a complete RIFF WAV file")
    end if
    let declared = le32(data, 4)
    let has_stream_sizes = declared == 0xffffffff and permit_stream_sizes
    if not has_stream_sizes and declared != length - 8 then return Result.Error("The WAV RIFF size is invalid") end if
    let mut cursor: i64 = 12
    let mut chunks: i64 = 0
    let mut format_offset: i64 = 0
    let mut format_bytes: i64 = 0
    let mut data_offset: i64 = 0
    let mut data_bytes: i64 = 0
    let mut stream_data = false
    while cursor < length do
        chunks = chunks + 1
        if cursor > length - 8 or chunks > 16384 then return Result.Error("The WAV contains an invalid chunk list") end if
        let tag = le32(data, cursor)
        let start = cursor + 8
        let declared_chunk = le32(data, cursor + 4)
        let streaming = tag == 0x61746164 and declared_chunk == 0xffffffff and has_stream_sizes
        let mut chunk_bytes = declared_chunk
        if streaming then chunk_bytes = length - start end if
        if chunk_bytes > length - start or chunk_bytes % 2 > length - start - chunk_bytes then
            return Result.Error("The WAV contains a truncated chunk")
        end if
        if tag == 0x20746d66 then
            if format_offset > 0 or chunk_bytes < 16 then return Result.Error("The WAV requires one format chunk") end if
            format_offset = start
            format_bytes = chunk_bytes
        else if tag == 0x61746164 then
            if data_offset > 0 or chunk_bytes == 0 then return Result.Error("The WAV requires one nonempty data chunk") end if
            data_offset = start
            data_bytes = chunk_bytes
            stream_data = streaming
        end if
        cursor = start + chunk_bytes + chunk_bytes % 2
    end while
    if format_offset == 0 or data_offset == 0 or has_stream_sizes != stream_data then
        return Result.Error("The WAV is missing a format or data chunk")
    end if

    let channels = le16(data, format_offset + 2)
    let rate = le32(data, format_offset + 4)
    let byte_rate = le32(data, format_offset + 8)
    let alignment = le16(data, format_offset + 12)
    let bits = le16(data, format_offset + 14)
    let mut encoding = le16(data, format_offset)
    if encoding == 0xfffe then
        if not valid_extensible_layout(data, format_offset, format_bytes, channels, bits) then
            return Result.Error("The extensible WAV layout is unsupported")
        end if
        encoding = le32(data, format_offset + 24)
    end if
    if not ((encoding == 1 and (bits == 16 or bits == 24 or bits == 32)) or (encoding == 3 and bits == 32)) then
        return Result.Error("Use 16/24/32-bit PCM or 32-bit floating-point WAV")
    end if
    if (channels != 1 and channels != 2) or rate < 8000 or rate > 96000 then
        return Result.Error("Use mono or stereo WAV at 8 to 96 kHz")
    end if
    if alignment != channels * bits / 8 or byte_rate != rate * alignment or data_bytes % alignment != 0 then
        return Result.Error("The WAV frame or byte alignment is invalid")
    end if
    let frames = data_bytes / alignment
    if frames < 1 or frames > max_frames then return Result.Error("The WAV exceeds the configured frame limit") end if
    if encoding == 3 then
        let mut sample = data_offset
        while sample < data_offset + data_bytes do
            # Absolute finite IEEE-754 values preserve ordering when inspected as unsigned bits.
            # 0x41800000 is 16.0. Higher bit patterns also include infinities and NaNs.
            if (le32(data, sample) & 0x7fffffff) > 0x41800000 then
                return Result.Error("Floating-point WAV contains nonfinite or excessive samples")
            end if
            sample = sample + 4
        end while
        return Result.Ok(PcmWave { sample_rate: rate, channels: channels, bits_per_sample: bits,
            frames: frames, encoding: "float", data_offset: data_offset, data_bytes: data_bytes })
    end if
    return Result.Ok(PcmWave { sample_rate: rate, channels: channels, bits_per_sample: bits,
        frames: frames, encoding: "pcm", data_offset: data_offset, data_bytes: data_bytes })
end fn

# Check the complete RIFF container, supported sample layout and actual frame count.
pub fn inspect_pcm_wav(data: array<u8>, max_frames: i64) -> Result<PcmWave, text>
    return inspect(data, max_frames, false)
end fn

# Streaming speech services may put 0xffffffff in both size fields. After the
# complete bounded response arrives, return sealed sizes without changing the
# caller's bytes. An already complete, valid file is returned as supplied.
pub fn seal_streaming_pcm_wav(data: array<u8>, max_frames: i64) -> Result<array<u8>, text>
    let decoded = inspect(data, max_frames, true)
    if decoded.is_error() then return Result.Error(decoded.unwrap_error()) end if
    if le32(data, 4) != 0xffffffff then return Result.Ok(data) end if
    let metadata = decoded.unwrap()
    let data_size_at = (metadata.data_offset - 4) as i32
    let riff_size = (data.len() - 8) as i64
    let mut sealed = new_u8(data.len(), 0 as u8)
    let mut index = 0
    while index < data.len() do
        sealed[index] = data[index]
        index = index + 1
    end while
    let mut octet_index = 0
    while octet_index < 4 do
        let shift = (octet_index * 8) as i64
        sealed[4 + octet_index] = ((riff_size >> shift) & 255) as u8
        sealed[data_size_at + octet_index] = ((metadata.data_bytes >> shift) & 255) as u8
        octet_index = octet_index + 1
    end while
    return Result.Ok(sealed)
end fn

# A stream is fed in fragments up to 64 KiB. It retains only a partial
# header or frame and returns complete mono signed 16-bit little-endian frames.
pub struct PcmStream
    phase: text
    maximum_bytes: i64
    maximum_frames: i64
    received: i64
    header_bytes: i64
    declared_bytes: i64
    remaining: i64
    padding: i64
    sample_rate: i64
    channels: i64
    sample_bytes: i64
    floating: bool
    big_endian: bool
    data_seen: bool
    frames: i64
    pending: array<u8>
end struct

pub struct PcmStreamBatch
    stream: PcmStream
    pcm: array<u8>
end struct

fn pcm_stream(phase: text, maximum_bytes: i64, maximum_frames: i64) -> Result<PcmStream, text>
    if maximum_bytes < 1 or maximum_bytes > 1073741824 or maximum_frames < 1 or maximum_frames > maximum_bytes then
        return Result.Error("Invalid PCM stream limits")
    end if
    return Result.Ok(PcmStream { phase: phase, maximum_bytes: maximum_bytes, maximum_frames: maximum_frames,
        received: 0, header_bytes: 0, declared_bytes: 0, remaining: 0, padding: 0,
        sample_rate: 0, channels: 0, sample_bytes: 0, floating: false, big_endian: false, data_seen: false,
        frames: 0, pending: [] })
end fn

pub fn open_pcm_wav_stream(maximum_bytes: i64, maximum_frames: i64) -> Result<PcmStream, text>
    return pcm_stream("riff", maximum_bytes, maximum_frames)
end fn

pub fn open_raw_pcm16_stream(rate: i64, channels: i64, big_endian: bool, maximum_bytes: i64,
    maximum_frames: i64) -> Result<PcmStream, text>
    if rate < 8000 or rate > 48000 or (channels != 1 and channels != 2) then
        return Result.Error("Use mono or stereo PCM16 at 8 to 48 kHz")
    end if
    let opened = pcm_stream("raw", maximum_bytes, maximum_frames)
    if opened.is_error() then return opened end if
    let mut stream = opened.unwrap()
    stream.sample_rate = rate
    stream.channels = channels
    stream.sample_bytes = 2
    stream.big_endian = big_endian
    stream.data_seen = true
    stream.remaining = -1
    return Result.Ok(stream)
end fn

fn smaller(first: i64, second: i64) -> i64
    if first < second then return first end if
    return second
end fn

# The IEEE-754 bits are sufficient for finite checks, clipping and nearest
# PCM16 conversion. No native float byte casts or host byte order are needed.
fn float_sample(raw: i64) -> i64
    let exponent = (raw >> 23) & 255
    let negative = (raw & 0x80000000) != 0
    if exponent == 255 then return 65536 end if
    if exponent >= 127 then
        if negative then return -32768 end if
        return 32767
    end if
    if exponent <= 110 then return 0 end if
    let significand = (raw & 0x7fffff) | 0x800000
    let shift = 150 - exponent
    let half: i64 = (1 as i64) << (shift - 1)
    if negative then return -((significand * 32768 + half - 1) >> shift) end if
    return (significand * 32767 + half) >> shift
end fn

fn stream_sample(data: array<u8>, offset: i64, width: i64, floating: bool, big_endian: bool) -> i64
    if floating then return float_sample(le32(data, offset)) end if
    if width == 1 then return (octet(data, offset) - 128) * 256 end if
    let mut high = le16(data, offset + width - 2)
    if big_endian then high = octet(data, offset) * 256 + octet(data, offset + 1) end if
    if high >= 32768 then return high - 65536 end if
    return high
end fn

fn stream_frame(data: array<u8>, offset: i64, stream: PcmStream) -> i64
    let first = stream_sample(data, offset, stream.sample_bytes, stream.floating, stream.big_endian)
    if first == 65536 or stream.channels == 1 then return first end if
    let second = stream_sample(data, offset + stream.sample_bytes, stream.sample_bytes, stream.floating, stream.big_endian)
    if second == 65536 then return second end if
    let sum = first + second
    if sum > 0 then return (sum + 1) / 2 end if
    return sum / 2
end fn

fn read_stream_format(mut stream: PcmStream) -> Result<PcmStream, text>
    let format = stream.pending
    let encoding = le16(format, 0)
    let channels = le16(format, 2)
    let rate = le32(format, 4)
    let bits = le16(format, 14)
    if (channels != 1 and channels != 2) or rate < 8000 or rate > 48000 or
        not ((encoding == 1 and (bits == 8 or bits == 16 or bits == 24 or bits == 32)) or (encoding == 3 and bits == 32)) then
        return Result.Error("Unsupported WAV stream sample format")
    end if
    let block = channels * bits / 8
    if le16(format, 12) != block or le32(format, 8) != block * rate then
        return Result.Error("Invalid WAV stream frame or byte alignment")
    end if
    stream.sample_rate = rate
    stream.channels = channels
    stream.sample_bytes = bits / 8
    stream.floating = encoding == 3
    return Result.Ok(stream)
end fn

# The caller retires the stream on errors. The input is never reread or
# retained, and the returned expansion is at most twice the fragment plus one frame.
pub fn feed_pcm_stream(mut stream: PcmStream, fragment: array<u8>) -> Result<PcmStreamBatch, text>
    if stream.phase == "finished" then return Result.Error("The PCM stream has ended") end if
    let length = fragment.len() as i64
    let before = stream.received
    if length > 65536 or length > stream.maximum_bytes - before then
        return Result.Error("The PCM stream exceeds its byte or fragment limit")
    end if
    stream.received = before + length
    let mut cursor: i64 = 0
    let mut pcm: array<u8> = []
    while cursor < length do
        if stream.phase == "raw" or stream.phase == "data" then
            let mut width = length - cursor
            if stream.remaining >= 0 then width = smaller(width, stream.remaining) end if
            let end_offset = cursor + width
            let frame_bytes = stream.channels * stream.sample_bytes
            if stream.remaining >= 0 then stream.remaining = stream.remaining - width end if
            while cursor < end_offset do
                let mut sample: i64 = 0
                if stream.pending.len() == 0 and end_offset - cursor >= frame_bytes then
                    sample = stream_frame(fragment, cursor, stream)
                    cursor = cursor + frame_bytes
                else
                    while cursor < end_offset and (stream.pending.len() as i64) < frame_bytes do
                        stream.pending.push(fragment[cursor as i32])
                        cursor = cursor + 1
                    end while
                    if (stream.pending.len() as i64) < frame_bytes then break end if
                    sample = stream_frame(stream.pending, 0, stream)
                    stream.pending = []
                end if
                if sample == 65536 then return Result.Error("The WAV stream contains nonfinite samples") end if
                if stream.frames == stream.maximum_frames then return Result.Error("The PCM stream exceeds its frame limit") end if
                stream.frames = stream.frames + 1
                pcm.push((sample & 255) as u8)
                pcm.push(((sample >> 8) & 255) as u8)
            end while
            if stream.remaining == 0 then
                if stream.pending.len() != 0 then return Result.Error("The WAV stream ends with a partial PCM frame") end if
                stream.phase = "pad"
            end if
        else if stream.phase == "skip" then
            let consumed = smaller(stream.remaining, length - cursor)
            cursor = cursor + consumed
            stream.remaining = stream.remaining - consumed
            if not stream.data_seen then stream.header_bytes = stream.header_bytes + consumed end if
            if stream.remaining == 0 then stream.phase = "pad" end if
        else if stream.phase == "pad" then
            if stream.padding == 1 then
                cursor = cursor + 1
                if not stream.data_seen then stream.header_bytes = stream.header_bytes + 1 end if
            end if
            stream.padding = 0
            stream.phase = "chunk"
        else
            let mut required: i64 = 8
            if stream.phase == "riff" then required = 12 end if
            if stream.phase == "format" then required = stream.remaining end if
            while cursor < length and (stream.pending.len() as i64) < required do
                stream.pending.push(fragment[cursor as i32])
                cursor = cursor + 1
                if not stream.data_seen then stream.header_bytes = stream.header_bytes + 1 end if
            end while
            if (stream.pending.len() as i64) == required then
                if stream.phase == "riff" then
                    if le32(stream.pending, 0) != 0x46464952 or le32(stream.pending, 8) != 0x45564157 then
                        return Result.Error("Expected a RIFF WAV stream")
                    end if
                    let declared = le32(stream.pending, 4)
                    if declared != 0xffffffff then
                        if declared < 36 or declared + 8 > stream.maximum_bytes then
                            return Result.Error("The WAV stream RIFF size is invalid")
                        end if
                        stream.declared_bytes = declared + 8
                    end if
                    stream.phase = "chunk"
                else if stream.phase == "format" then
                    let format = read_stream_format(stream)
                    if format.is_error() then return Result.Error(format.unwrap_error()) end if
                    stream = format.unwrap()
                    stream.phase = "pad"
                else
                    let tag = le32(stream.pending, 0)
                    let count = le32(stream.pending, 4)
                    stream.remaining = count
                    stream.padding = count % 2
                    if tag == 0x61746164 and count == 0xffffffff then
                        stream.remaining = -1
                        stream.padding = 0
                    else
                        let used = before + cursor
                        let mut extent = stream.maximum_bytes
                        if stream.declared_bytes > 0 then extent = stream.declared_bytes end if
                        if count + stream.padding > extent - used then return Result.Error("The WAV stream chunk size is invalid") end if
                    end if
                    if tag == 0x20746d66 then
                        if stream.sample_rate != 0 or count < 16 or count > 1024 then
                            return Result.Error("The WAV stream requires one valid format chunk")
                        end if
                        stream.phase = "format"
                    else if tag == 0x61746164 then
                        if stream.sample_rate == 0 or stream.data_seen or count == 0 or
                            (stream.remaining >= 0 and count % (stream.channels * stream.sample_bytes) != 0) then
                            return Result.Error("The WAV stream requires one aligned nonempty data chunk")
                        end if
                        stream.data_seen = true
                        stream.phase = "data"
                    else
                        if not stream.data_seen and count + stream.padding > 65536 - stream.header_bytes then
                            return Result.Error("The WAV stream header exceeds 64 KiB")
                        end if
                        stream.phase = "skip"
                    end if
                end if
                stream.pending = []
            end if
        end if
        if stream.header_bytes > 65536 then return Result.Error("The WAV stream header exceeds 64 KiB") end if
        if stream.declared_bytes > 0 and stream.received > stream.declared_bytes then
            return Result.Error("Bytes follow the WAV stream's RIFF extent")
        end if
    end while
    if (stream.phase == "pad" and stream.padding == 0) or (stream.phase == "skip" and stream.remaining == 0 and stream.padding == 0) then
        stream.phase = "chunk"
    end if
    return Result.Ok(PcmStreamBatch { stream: stream, pcm: pcm })
end fn

pub fn finish_pcm_stream(mut stream: PcmStream) -> Result<i64, text>
    let complete = stream.phase == "raw" or stream.phase == "chunk" or (stream.phase == "data" and stream.remaining == -1)
    if not complete or stream.pending.len() != 0 or not stream.data_seen or stream.frames == 0 or
        (stream.declared_bytes > 0 and stream.declared_bytes != stream.received) then
        return Result.Error("The PCM stream is truncated or empty")
    end if
    stream.phase = "finished"
    return Result.Ok(stream.frames)
end fn
