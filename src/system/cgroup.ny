module nil.std.system

import nil.std.core
import nil.std.text

fn cgroup_controller_name(name: text) -> bool
    let bytes = nil::std::text::to_bytes(name)
    if bytes.len() == 0 then return false end if
    let first = bytes[0] as i64
    if first < 97 or first > 122 then return false end if
    for byte in bytes do
        let character = byte as i64
        if (character < 97 or character > 122) and character != 95 then return false end if
    end for
    return true
end fn

# Parse the space-separated, unordered cgroup v2 controller names.
# This is evidence of availability. Descendants still need controller delegation.
pub fn parse_cgroup_controllers(contents: text) -> Result<array<text>, text>
    if contents.len() > 1024 then
        return Result.Error("The cgroup controller list is too long.")
    end if
    let line = nil::std::text::trim(contents)
    if nil::std::text::index_of(line, "\n") >= 0 or nil::std::text::index_of(line, "\r") >= 0 then
        return Result.Error("The cgroup controller list contains multiple lines.")
    end if
    let mut names: array<text> = []
    for name in nil::std::text::split_whitespace(line) do
        if not cgroup_controller_name(name) then
            return Result.Error("The cgroup controller list contains an invalid name.")
        end if
        for earlier in names do
            if name == earlier then
                return Result.Error("The cgroup controller list repeats a name.")
            end if
        end for
        names = names + [name]
    end for
    return Result.Ok(names)
end fn
