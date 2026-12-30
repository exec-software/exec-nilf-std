@pragma once
module nil.std.hive

import nil.std.core
import nil.std.io
import nil.std.text

# Graph v1 integer kernels. Parameters precede the records in ID order.
# A handle names a record, never a byte offset in a serialized snapshot.
pub struct HiveError
    pub message: text
end struct

struct HiveRecord
    operation: i32
    literal: i64
    left: i32
    right: i32
end struct

pub struct HiveGraph
    unit_name: text
    function_name: text
    scalar: text
    parameters: array<text>
    records: array<HiveRecord>
    marker: array<bool>
end struct

pub struct HiveValue
    graph: HiveGraph
    pub id: i32
end struct

fn hive_check_name(name: text) -> void
    if name.len() == 0 or name.len() > 255 or starts_with(name, "__hvb_") then
        raise HiveError { message: "hive: empty, reserved or oversized name" }
    end if
    let mut i: i64 = 0
    while i < (name.len() as i64) do
        let c = byte_at(name, i)
        let alpha = (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
        let digit = i > 0 and c >= 48 and c <= 57
        if not alpha and not digit and c != 95 then
            raise HiveError { message: "hive: expected an ASCII identifier" }
        end if
        i = i + 1
    end while
end fn

fn hive_create(unit_name: text, function_name: text, parameters: array<text>, scalar: text) -> HiveGraph
    hive_check_name(unit_name)
    hive_check_name(function_name)
    if parameters.len() > 128 then
        raise HiveError { message: "hive: at most 128 parameters" }
    end if
    let mut names: array<text> = []
    let mut i: i32 = 0
    while i < parameters.len() do
        let name = parameters[i]
        hive_check_name(name)
        let mut j: i32 = 0
        while j < i do
            if names[j] == name then
                raise HiveError { message: "hive: duplicate parameter" }
            end if
            j = j + 1
        end while
        names.push(name)
        i = i + 1
    end while
    return HiveGraph {
        unit_name: unit_name, function_name: function_name, scalar: scalar,
        parameters: names, records: [], marker: [false]
    }
end fn

pub fn hive_graph(unit_name: text, function_name: text, parameters: array<text>) -> HiveGraph
    return hive_create(unit_name, function_name, parameters, "i32")
end fn

pub fn hive_graph_i64(unit_name: text, function_name: text, parameters: array<text>) -> HiveGraph
    return hive_create(unit_name, function_name, parameters, "i64")
end fn

pub fn hive_param(graph: HiveGraph, index: i32) -> HiveValue
    if index < 0 or index >= graph.parameters.len() then
        raise HiveError { message: "hive: parameter index out of range" }
    end if
    return HiveValue { graph: graph, id: index + 1 }
end fn

fn hive_check_value(value: HiveValue) -> void
    let graph = value.graph
    if value.id < 1 or value.id > graph.parameters.len() + graph.records.len() then
        raise HiveError { message: "hive: value outside graph" }
    end if
end fn

fn hive_append(graph: HiveGraph, record: HiveRecord) -> HiveValue
    let mut records = graph.records
    if records.len() >= 4096 then
        raise HiveError { message: "hive: at most 4096 instructions" }
    end if
    records.push(record)
    return HiveValue { graph: graph, id: graph.parameters.len() + records.len() }
end fn

fn hive_literal(graph: HiveGraph, number: i64) -> HiveRecord
    if graph.scalar == "i32" and (number < -2147483648 or number > 2147483647) then
        raise HiveError { message: "hive: integer outside i32" }
    end if
    return HiveRecord { operation: 0, literal: number, left: 0, right: 0 }
end fn

pub fn hive_int(graph: HiveGraph, number: i64) -> HiveValue
    return hive_append(graph, hive_literal(graph, number))
end fn

pub fn hive_edit(value: HiveValue, number: i64) -> void
    hive_check_value(value)
    let graph = value.graph
    let index = value.id - graph.parameters.len() - 1
    let mut records = graph.records
    if index < 0 or records[index].operation != 0 then
        raise HiveError { message: "hive: edit requires a literal" }
    end if
    records[index] = hive_literal(graph, number)
end fn

fn hive_binary(left: HiveValue, right: HiveValue, operation: i32) -> HiveValue
    hive_check_value(left)
    hive_check_value(right)
    # Arrays have shared storage, but no equality operation. Probe this
    # private cell and restore it before a fault or a call to user code.
    let mut marker = left.graph.marker
    marker[0] = true
    let shared = right.graph.marker[0]
    marker[0] = false
    if not shared then
        raise HiveError { message: "hive: values belong to different graphs" }
    end if
    return hive_append(left.graph, HiveRecord {
        operation: operation, literal: 0, left: left.id, right: right.id
    })
end fn

@operator("+")
pub fn hive_add(left: HiveValue, right: HiveValue) -> HiveValue
    return hive_binary(left, right, 13)
end fn

@operator("-")
pub fn hive_sub(left: HiveValue, right: HiveValue) -> HiveValue
    return hive_binary(left, right, 14)
end fn

@operator("*")
pub fn hive_mul(left: HiveValue, right: HiveValue) -> HiveValue
    return hive_binary(left, right, 15)
end fn

@operator("/")
pub fn hive_div(left: HiveValue, right: HiveValue) -> HiveValue
    return hive_binary(left, right, 16)
end fn

@operator("%")
pub fn hive_mod(left: HiveValue, right: HiveValue) -> HiveValue
    return hive_binary(left, right, 17)
end fn

# Every ID fits in two ULEB128 bytes, including the synthetic return.
fn hive_write_id(data: array<u8>, id: i32) -> void
    let mut out = data
    if id < 128 then
        out.push(id as u8)
    else
        out.push(((id & 127) | 128) as u8)
        out.push((id >> 7) as u8)
    end if
end fn

fn hive_write_integer(data: array<u8>, number: i64) -> void
    let mut out = data
    let offset = out.len() as i64
    let size = var_i64_size(number)
    let mut i: i32 = 0
    while i < size do
        out.push(0 as u8)
        i = i + 1
    end while
    match write_var_i64(out, offset, out.len() as i64, number)
        Result.Error(message) -> raise HiveError { message: message }
        Result.Ok(_) -> return
    end match
end fn

# Checked identifiers and scalar names always fit the short field form.
fn hive_write_field(data: array<u8>, name: text) -> void
    let mut out = data
    out.push(1 as u8)
    out.push(name.len() as u8)
    let mut i: i64 = 0
    while i < (name.len() as i64) do
        out.push(byte_at(name, i) as u8)
        i = i + 1
    end while
end fn

fn hive_write_function(data: array<u8>, value: HiveValue, exported: bool) -> void
    let graph = value.graph
    let mut out = data
    out.push(0x12 as u8)  # function declaration
    if exported then out.push(0xf4 as u8) end if
    hive_write_field(out, graph.function_name)
    let mut i: i32 = 0
    while i < graph.parameters.len() do
        out.push(0x13 as u8)
        hive_write_field(out, graph.parameters[i])
        hive_write_field(out, graph.scalar)
        out.push(0 as u8)
        i = i + 1
    end while
    hive_write_field(out, graph.scalar)
    out.push(0x43 as u8)  # graph v1
    out.push(1 as u8)
    i = 0
    while i < graph.records.len() do
        let record = graph.records[i]
        let id = graph.parameters.len() + i + 1
        if record.operation == 0 then
            out.push(0x44 as u8)
            hive_write_id(out, id)
            hive_write_integer(out, record.literal)
        else
            out.push(0x47 as u8)
            hive_write_id(out, id)
            out.push(record.operation as u8)
            hive_write_id(out, record.left)
            hive_write_id(out, record.right)
        end if
        i = i + 1
    end while
    out.push(0x4e as u8)  # return, first and only effect
    hive_write_id(out, graph.parameters.len() + graph.records.len() + 1)
    out.push(0 as u8)
    hive_write_id(out, value.id)
    out.push(0 as u8)
    out.push(0 as u8)
end fn

# Validate the export list before allocating a snapshot. A graph has exactly
# one return value per snapshot, and each function starts a fresh ID space.
pub fn hive_module(results: array<HiveValue>) -> array<u8>
    if results.len() == 0 or results.len() > 16 then
        raise HiveError { message: "hive: expected 1 to 16 functions" }
    end if
    let unit_name = results[0].graph.unit_name
    let mut i: i32 = 0
    while i < results.len() do
        hive_check_value(results[i])
        let graph = results[i].graph
        if graph.unit_name != unit_name then
            raise HiveError { message: "hive: functions belong to different modules" }
        end if
        let mut j: i32 = 0
        while j < i do
            if graph.function_name == results[j].graph.function_name then
                raise HiveError { message: "hive: duplicate function" }
            end if
            j = j + 1
        end while
        i = i + 1
    end while
    let mut out: array<u8> = []
    out.push(0x11 as u8)
    hive_write_field(out, unit_name)
    out.push(0 as u8)
    i = 0
    while i < results.len() do
        hive_write_function(out, results[i], true)
        i = i + 1
    end while
    return out
end fn

pub fn hive_bytes(value: HiveValue) -> array<u8>
    return hive_module([value])
end fn

# An inline declaration takes its module identity from the including source.
pub fn hive_inline(value: HiveValue) -> array<u8>
    hive_check_value(value)
    let mut out: array<u8> = []
    hive_write_function(out, value, false)
    return out
end fn
