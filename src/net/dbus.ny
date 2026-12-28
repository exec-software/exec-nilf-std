@pragma once

module nil.std.net.dbus

import nil.std.core
import nil.std.collections
import nil.std.io
import nil.std.security
import nil.std.text

# Bounded D-Bus wire helpers for an already verified peer socket.
pub const dbus_maximum_frame_bytes: i64 = 65536
pub const dbus_fixed_header_bytes: i64 = 16
pub const dbus_external_reply_bytes: i64 = 37
pub const dbus_unix_fd_request = "NEGOTIATE_UNIX_FD\r\n"
pub const dbus_unix_fd_reply = "AGREE_UNIX_FD\r\n"
const invalid_frame = "Invalid or unsupported D-Bus message."
const invalid_auth = "The D-Bus peer did not accept EXTERNAL authentication."

pub struct DbusFrameHeader
    little_endian: bool
    message_type: i64
    serial: i64
    fields_end: i64
    body_start: i64
    frame_bytes: i64
end struct

pub struct DbusObjectPathReply
    path: text
    error_name: text
end struct

pub struct DbusMethodReply
    signature: text
    body: text
    little_endian: bool
    error_name: text
end struct

pub fn dbus_external_request(uid: i64) -> Result<text, text>
    if uid < 0 or uid >= 4294967295 then return Result.Error(invalid_auth) end if
    let digits = Convert.i64_to_text(uid)
    return Result.Ok(from_byte(0) + "AUTH EXTERNAL " + hex_encode(vec_from(to_bytes(digits))) + "\r\n")
end fn

# None means a partial line. The caller reads at most the remaining bytes of
# the 37-byte success reply, so a binary message cannot enter this parser.
pub fn dbus_external_reply(data: text) -> Result<Option<text>, text>
    let size = nil.std.text::length(data)
    if size > dbus_external_reply_bytes then return Result.Error(invalid_auth) end if
    let newline = index_of(data, "\n")
    if newline < 0 and size < dbus_external_reply_bytes then return Result.Ok(Option.None) end if
    if newline != 36 or size != dbus_external_reply_bytes or not starts_with(data, "OK ") or byte_at(data, 35) != 13 then
        return Result.Error(invalid_auth)
    end if
    let guid = substring(data, 3, 32)
    for index in range(32)
        let digit = byte_at(guid, index as i64)
        if not ((digit >= 48 and digit <= 57) or (digit >= 65 and digit <= 70) or (digit >= 97 and digit <= 102)) then
            return Result.Error(invalid_auth)
        end if
    end for
    return Result.Ok(Option.Some(guid))
end fn

fn align(offset: i64, width: i64) -> i64
    return ((offset + width - 1) / width) * width
end fn

fn padding(data: text, width: i64) -> text
    return data + repeat(from_byte(0), align(nil.std.text::length(data), width) - nil.std.text::length(data))
end fn

fn word(data: array<u8>, at: i64, limit: i64, little: bool) -> i64
    if little then return read_u32_le(data, at, limit).unwrap_or(-1) end if
    return read_u32_be(data, at, limit).unwrap_or(-1)
end fn

pub fn dbus_frame_header(prefix: text) -> Result<DbusFrameHeader, text>
    let size = nil.std.text::length(prefix)
    if size < dbus_fixed_header_bytes or size > dbus_maximum_frame_bytes then return Result.Error(invalid_frame) end if
    let order = byte_at(prefix, 0)
    let kind = byte_at(prefix, 1)
    if (order != 108 and order != 66) or kind < 1 or kind > 4 or byte_at(prefix, 3) != 1 then
        return Result.Error(invalid_frame)
    end if
    let little = order == 108
    let header = to_bytes(substring(prefix, 0, dbus_fixed_header_bytes))
    let body = word(header, 4, dbus_fixed_header_bytes, little)
    let serial = word(header, 8, dbus_fixed_header_bytes, little)
    let fields = word(header, 12, dbus_fixed_header_bytes, little)
    if serial < 1 or body < 0 or fields < 0 then return Result.Error(invalid_frame) end if
    let fields_end = dbus_fixed_header_bytes + fields
    let body_start = align(fields_end, 8)
    let total = body_start + body
    if total > dbus_maximum_frame_bytes then return Result.Error(invalid_frame) end if
    return Result.Ok(DbusFrameHeader { little_endian: little, message_type: kind, serial: serial,
        fields_end: fields_end, body_start: body_start, frame_bytes: total })
end fn

fn little_word(value: i64) -> text
    return from_byte(value & 255) + from_byte((value >> 8) & 255) +
        from_byte((value >> 16) & 255) + from_byte((value >> 24) & 255)
end fn

fn wire_string(value: text) -> text
    return little_word(nil.std.text::length(value)) + value + from_byte(0)
end fn

fn field(code: i64, kind: text, data: text) -> text
    return from_byte(code) + from_byte(1) + kind + from_byte(0) + data
end fn

const dbus_path = compile_pattern("/([a-zA-Z0-9_]+(/[a-zA-Z0-9_]+)*)?").unwrap()
const dbus_interface = compile_pattern("[a-zA-Z_][a-zA-Z0-9_]*([.][a-zA-Z_][a-zA-Z0-9_]*)+").unwrap()
const dbus_member = compile_pattern("[a-zA-Z_][a-zA-Z0-9_]*").unwrap()

const dbus_signature = compile_pattern("[ybnqiuxtdhsogav{}()]{1,255}").unwrap()

# Frame a body marshalled by the caller. File descriptors, if any, must be
# attached by the transport to the first bytes of this frame.
pub fn dbus_method_frame(path: text, interface_name: text, member: text, serial: i64, signature: text,
                         body: text, descriptor_count: i64) -> Result<text, text>
    if serial < 1 or serial > 4294967295 or nil.std.text::length(path) > 4096 or nil.std.text::length(interface_name) > 255 or
       nil.std.text::length(member) > 255 or nil.std.text::length(body) > dbus_maximum_frame_bytes or
       nil.std.text::length(signature) > 255 or descriptor_count < 0 or descriptor_count > 16 then return Result.Error(invalid_frame) end if
    if full_match(dbus_path, path).unwrap_or(Option.None).is_none() or
       full_match(dbus_interface, interface_name).unwrap_or(Option.None).is_none() or
       full_match(dbus_member, member).unwrap_or(Option.None).is_none() or
       full_match(dbus_signature, signature).unwrap_or(Option.None).is_none() then return Result.Error(invalid_frame) end if
    let path_field = padding(field(1, "o", wire_string(path)), 8)
    let iface_field = padding(field(2, "s", wire_string(interface_name)), 8)
    let member_field = padding(field(3, "s", wire_string(member)), 8)
    let mut fields = path_field + iface_field + member_field + field(8, "g", from_byte(nil.std.text::length(signature)) + signature + from_byte(0))
    if descriptor_count > 0 then
        fields = padding(fields, 8) + field(9, "u", little_word(descriptor_count))
    end if
    let header = "l" + from_byte(1) + from_byte(0) + from_byte(1) + little_word(nil.std.text::length(body)) +
        little_word(serial) + little_word(nil.std.text::length(fields)) + fields
    let packet = padding(header, 8) + body
    if nil.std.text::length(packet) > dbus_maximum_frame_bytes then return Result.Error(invalid_frame) end if
    return Result.Ok(packet)
end fn

pub fn dbus_string_method_call(path: text, interface_name: text, member: text, serial: i64, argument: text) -> Result<text, text>
    if nil.std.text::length(argument) > dbus_maximum_frame_bytes or not is_valid_utf8(to_bytes(argument), false) then
        return Result.Error(invalid_frame)
    end if
    return dbus_method_frame(path, interface_name, member, serial, "s", wire_string(argument), 0)
end fn

fn zero_padding(packet: text, start: i64, stop: i64) -> bool
    let mut cursor = start
    while cursor < stop do
        if byte_at(packet, cursor) != 0 then return false end if
        cursor = cursor + 1
    end while
    return true
end fn

fn checked_text(packet: text, start: i64, count: i64, limit: i64) -> Result<text, text>
    if start > limit or count < 0 or count >= limit - start or byte_at(packet, start + count) != 0 then
        return Result.Error(invalid_frame)
    end if
    let content = substring(packet, start, count)
    if not is_valid_utf8(to_bytes(content), false) then return Result.Error(invalid_frame) end if
    return Result.Ok(content)
end fn

fn field_type(code: i64) -> i64
    if code == 1 then return 111 end if
    if code == 5 or code == 9 then return 117 end if
    if code == 8 then return 103 end if
    return 115
end fn

# Validate the complete reply envelope before handing its bounded body to a
# decoder for the expected method. Inbound file descriptors are unsupported.
pub fn dbus_method_reply(packet: text, expected_serial: i64) -> Result<DbusMethodReply, text>
    let inspected = dbus_frame_header(packet)
    if inspected.is_error() then return Result.Error(invalid_frame) end if
    let header = inspected.unwrap()
    if nil.std.text::length(packet) != header.frame_bytes or (header.message_type != 2 and header.message_type != 3) or
       not zero_padding(packet, header.fields_end, header.body_start) then return Result.Error(invalid_frame) end if

    let data = to_bytes(packet)
    let mut cursor = dbus_fixed_header_bytes
    let mut seen: i64 = 0
    let mut reply_serial: i64 = 0
    let mut signature = ""
    let mut error_name = ""
    while cursor < header.fields_end do
        let at = align(cursor, 8)
        if at + 4 > header.fields_end or not zero_padding(packet, cursor, at) then return Result.Error(invalid_frame) end if
        let code = byte_at(packet, at)
        let kind = byte_at(packet, at + 2)
        if code < 1 or code > 9 or byte_at(packet, at + 1) != 1 or byte_at(packet, at + 3) != 0 or kind != field_type(code) then
            return Result.Error(invalid_frame)
        end if
        let bit: i64 = (1 as i64) << (code as i32)
        if (seen & bit) != 0 then return Result.Error(invalid_frame) end if
        seen = seen | bit
        cursor = at + 4
        if kind == 117 then
            let value = word(data, cursor, header.fields_end, header.little_endian)
            if value < 0 or (code == 9 and value != 0) then return Result.Error(invalid_frame) end if
            if code == 5 then reply_serial = value end if
            cursor = cursor + 4
        else
            let count = if kind == 103 then byte_at(packet, cursor) else word(data, cursor, header.fields_end, header.little_endian) end if
            cursor = cursor + (if kind == 103 then 1 else 4 end if)
            let value = checked_text(packet, cursor, count, header.fields_end)
            if value.is_error() then return Result.Error(invalid_frame) end if
            if code == 8 then signature = value.unwrap() end if
            if code == 4 then error_name = value.unwrap() end if
            cursor = cursor + count + 1
        end if
    end while
    if reply_serial < 1 or reply_serial != expected_serial then
        return Result.Error("D-Bus reply serial did not match the request.")
    end if

    let body = substring(packet, header.body_start, header.frame_bytes - header.body_start)
    if header.message_type == 3 then
        if full_match(dbus_interface, error_name).unwrap_or(Option.None).is_none() then return Result.Error(invalid_frame) end if
        if signature != "" or body != "" then
            if signature != "s" or dbus_reply_string(body, header.little_endian).is_error() then return Result.Error(invalid_frame) end if
        end if
    else
        if error_name != "" or (signature == "") != (body == "") or
           (signature != "" and full_match(dbus_signature, signature).unwrap_or(Option.None).is_none()) then
            return Result.Error(invalid_frame)
        end if
    end if
    return Result.Ok(DbusMethodReply { signature: signature, body: body, little_endian: header.little_endian, error_name: error_name })
end fn

fn dbus_reply_string(body: text, little_endian: bool) -> Result<text, text>
    let size = nil.std.text::length(body)
    let count = word(to_bytes(body), 0, size, little_endian)
    if count < 0 or count != size - 5 then return Result.Error(invalid_frame) end if
    return checked_text(body, 4, count, size)
end fn

pub fn dbus_path_from_reply(reply: DbusMethodReply) -> Result<DbusObjectPathReply, text>
    if reply.error_name != "" then
        return Result.Ok(DbusObjectPathReply { path: "", error_name: reply.error_name })
    end if
    if reply.signature != "o" then return Result.Error(invalid_frame) end if
    let value = dbus_reply_string(reply.body, reply.little_endian)
    if value.is_error() or full_match(dbus_path, value.unwrap()).unwrap_or(Option.None).is_none() then
        return Result.Error(invalid_frame)
    end if
    return Result.Ok(DbusObjectPathReply { path: value.unwrap(), error_name: "" })
end fn

pub fn dbus_object_path_reply(packet: text, expected_serial: i64) -> Result<DbusObjectPathReply, text>
    let reply = dbus_method_reply(packet, expected_serial)
    if reply.is_error() then return Result.Error(reply.unwrap_error()) end if
    return dbus_path_from_reply(reply.unwrap())
end fn
