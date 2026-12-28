# Pure library behavior that should also work when optional providers are absent.
import nil.std.core
import nil.std.collections
import nil.std.datetime
import nil.std.text
import nil.std.version
import nil.std.system
import nil.std.image.raster
import nil.std.audio.wav
import nil.std.model.gguf
import nil.std.security

fn main() -> i32
    if format_utc_iso8601(-1).unwrap() != "1969-12-31T23:59:59.999Z" then return 1 end if
    if parse_iso8601_timestamp("1970-01-01T01:00:00.123456+01:00").unwrap() != 123 then return 2 end if
    if parse_iso8601_timestamp("1900-02-29T00:00:00Z").is_ok() then return 3 end if
    let leap = "2000-02-29T00:00:00.000Z"
    if format_utc_iso8601(parse_iso8601_timestamp(leap).unwrap()).unwrap() != leap then return 4 end if
    if compare_semver("v1.5.0-rc.9", "1.5.0-rc.10").unwrap() != -1 then return 5 end if
    if compare_semver("1.5.0+linux", "1.5.0").unwrap() != 0 then return 6 end if
    if compare_semver("1.05.0", "1.5.0").is_ok() then return 7 end if
    if parse_cgroup_controllers("cpu memory\n").unwrap().len() != 2 then return 8 end if
    if parse_cgroup_controllers("cpu cpu").is_ok() then return 9 end if

    let phrase = "a🎨b"
    if prefix_utf16(phrase, 2) != "a" or prefix_utf16(phrase, 3) != "a🎨" then return 10 end if
    if not is_valid_utf8(to_bytes(phrase), false) then return 11 end if
    let overlong = [192 as u8, 128 as u8]
    if is_valid_utf8(overlong, true) then return 12 end if
    let zero = [0 as u8]
    if is_valid_utf8(zero, false) or not is_valid_utf8(zero, true) then return 13 end if
    if encode_base64_bytes([0 as u8, 255 as u8]).unwrap() != "AP8=" then return 14 end if

    let short = to_bytes("GGUF")
    if nil.std.model.gguf::inspect_metadata(short).unwrap().required_bytes != 8 then return 15 end if
    if nil.std.model.gguf::inspect_weight_metadata(to_bytes("none")).is_ok() then return 16 end if
    if nil.std.audio::inspect_pcm_wav(short, 100).is_ok() then return 17 end if
    if nil.std.image::inspect_png_jpeg(short, 16, 256).is_ok() then return 18 end if
    return 0
end fn
