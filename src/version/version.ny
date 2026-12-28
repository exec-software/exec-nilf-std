@pragma once
module nil.std.version

import nil.std.core
import nil.std.collections
import nil.std.text

struct SemanticVersion
    release: vec<text>
    prerelease: vec<text>
end struct

fn is_digit(octet: i64) -> bool
    return octet >= 48 and octet <= 57
end fn

fn is_numeric(identifier: text) -> bool
    if identifier == "" then return false end if
    let mut offset: i64 = 0
    while offset < (identifier.len() as i64) do
        if not is_digit(byte_at(identifier, offset)) then return false end if
        offset = offset + 1
    end while
    return true
end fn

fn is_prefixed_zero(identifier: text) -> bool
    return (identifier.len() as i64) > 1 and byte_at(identifier, 0) == 48
end fn

fn valid_suffix(fields: vec<text>, prerelease: bool) -> bool
    if fields.length() == 0 then return false end if
    let mut index: i32 = 0
    while index < fields.length() do
        let identifier = fields.get(index).unwrap()
        if identifier == "" then return false end if
        if prerelease and is_numeric(identifier) and is_prefixed_zero(identifier) then return false end if
        let mut offset: i64 = 0
        while offset < (identifier.len() as i64) do
            let octet = byte_at(identifier, offset)
            if not (is_digit(octet) or octet == 45 or
                    (octet >= 65 and octet <= 90) or (octet >= 97 and octet <= 122)) then
                return false
            end if
            offset = offset + 1
        end while
        index = index + 1
    end while
    return true
end fn

fn parse_semver(input: text) -> Result<SemanticVersion, text>
    let error = "Expected a semantic version."
    let normalized = remove_prefix(trim(input), "v")
    let mut remainder = normalized
    let build_start = index_of(normalized, "+")
    if build_start >= 0 then
        let metadata = substring(normalized, build_start + 1, (normalized.len() as i64) - build_start - 1)
        if not valid_suffix(split(metadata, "."), false) then return Result.Error(error) end if
        remainder = substring(normalized, 0, build_start)
    end if
    let mut release_text = remainder
    let mut prerelease = vec<text>.new()
    let prerelease_start = index_of(remainder, "-")
    if prerelease_start >= 0 then
        let identifiers = substring(remainder, prerelease_start + 1, (remainder.len() as i64) - prerelease_start - 1)
        prerelease = split(identifiers, ".")
        if not valid_suffix(prerelease, true) then return Result.Error(error) end if
        release_text = substring(remainder, 0, prerelease_start)
    end if
    let release = split(release_text, ".")
    if release.length() != 3 then return Result.Error(error) end if
    let mut index: i32 = 0
    while index < release.length() do
        let identifier = release.get(index).unwrap()
        if not is_numeric(identifier) or is_prefixed_zero(identifier) then return Result.Error(error) end if
        index = index + 1
    end while
    return Result.Ok(SemanticVersion { release: release, prerelease: prerelease })
end fn

fn compare_integer(left: i64, right: i64) -> i64
    if left < right then return -1 end if
    if left > right then return 1 end if
    return 0
end fn

fn compare_ascii(left: text, right: text) -> i64
    let mut index: i64 = 0
    while index < (left.len() as i64) and index < (right.len() as i64) do
        let compared = compare_integer(byte_at(left, index), byte_at(right, index))
        if compared != 0 then return compared end if
        index = index + 1
    end while
    return compare_integer((left.len() as i64), (right.len() as i64))
end fn

fn compare_numeric(left: text, right: text) -> i64
    let compared = compare_integer((left.len() as i64), (right.len() as i64))
    if compared != 0 then return compared end if
    return compare_ascii(left, right)
end fn

fn compare_identifier(left: text, right: text) -> i64
    let left_numeric = is_numeric(left)
    let right_numeric = is_numeric(right)
    if left_numeric and right_numeric then return compare_numeric(left, right) end if
    if left_numeric then return -1 end if
    if right_numeric then return 1 end if
    return compare_ascii(left, right)
end fn

# Compare SemVer 2.0.0 precedence, accepting the conventional lowercase v prefix.
# Build metadata is validated but ignored by precedence. Numeric identifiers are
# compared without integer or floating-point conversion.
pub fn compare_semver(left: text, right: text) -> Result<i64, text>
    let a = parse_semver(left)
    let b = parse_semver(right)
    if a.is_error() then return Result.Error(a.unwrap_error()) end if
    if b.is_error() then return Result.Error(b.unwrap_error()) end if
    let left_version = a.unwrap()
    let right_version = b.unwrap()
    let mut index: i32 = 0
    while index < 3 do
        let compared = compare_numeric(left_version.release.get(index).unwrap(), right_version.release.get(index).unwrap())
        if compared != 0 then return Result.Ok(compared) end if
        index = index + 1
    end while
    let a_length = left_version.prerelease.length()
    let b_length = right_version.prerelease.length()
    if a_length == 0 or b_length == 0 then return Result.Ok(compare_integer(b_length as i64, a_length as i64)) end if
    index = 0
    while index < a_length and index < b_length do
        let compared = compare_identifier(left_version.prerelease.get(index).unwrap(), right_version.prerelease.get(index).unwrap())
        if compared != 0 then return Result.Ok(compared) end if
        index = index + 1
    end while
    return Result.Ok(compare_integer(a_length as i64, b_length as i64))
end fn
