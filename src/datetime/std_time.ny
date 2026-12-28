
# std_time.ny - Standard Time Library

module nil.std.datetime

import nil.std.core
import nil.std.text

@intrinsic("time.now")
pub fn now() -> i64
end fn

@intrinsic("time.sleep")
pub fn sleep(ms: i32)
end fn


# An interpreter monotonic clock for comparing elapsed durations. Its epoch
# is unspecified and has no relationship to wall-clock calendar time.
@interop("std_time")
pub fn monotonic_milliseconds() -> i64
end fn

# Gregorian components of a timestamp. Month is 1–12, day is 1–31,
# weekday is 0 (Sunday) through 6 (Saturday), and the offset is east of UTC.
pub struct CalendarFields
    year: i64
    month: i64
    day: i64
    weekday: i64
    hour: i64
    minute: i64
    second: i64
    millisecond: i64
    utc_offset_seconds: i64
end struct

# Interpret an instant in UTC or the process's local time zone (including DST).
# Linux interpreter. Years 0001–9999, or an error outside the host range.
@interop("std_time")
pub fn calendar_fields(milliseconds: i64, local: bool) -> Result<CalendarFields, text>
end fn

# Resolve Gregorian wall-clock fields encoded as if they were a UTC timestamp.
# Return the earliest matching instant if the local clock repeats those fields.
# A clock gap yields None. Subsecond precision is preserved. Linux interpreter.
@interop("std_time")
pub fn first_utc_for_local_time(wall_milliseconds: i64) -> Result<Option<i64>, text>
end fn

fn leap_year(year: i64) -> bool
    return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
end fn

fn date_field(value: i64, width: i64) -> text
    let mut digits = Convert.i64_to_text(value)
    while digits.len() < width do
        digits = "0" + digits
    end while
    return digits
end fn

# Format a Unix millisecond timestamp in UTC using the proleptic Gregorian
# calendar. The four-digit format covers years 0001 through 9999.
pub fn format_utc_iso8601(milliseconds: i64) -> Result<text, text>
    if milliseconds < -62135596800000 or milliseconds >= 253402300800000 then
        return Result.Error("UTC timestamp is outside years 0001 through 9999")
    end if

    # Use a nonnegative day count from 0001-01-01. Each 400-year cycle has
    # exactly 146097 days, so at most 399 yearly steps remain.
    let since_year_one = milliseconds + 62135596800000
    let day_count = since_year_one / 86400000
    let day_ms = since_year_one % 86400000
    let mut year = (day_count / 146097) * 400 + 1
    let mut day = day_count % 146097
    let mut year_days: i64 = 365
    if leap_year(year) then year_days = 366 end if
    while day >= year_days do
        day = day - year_days
        year = year + 1
        year_days = 365
        if leap_year(year) then year_days = 366 end if
    end while

    let mut month_lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    if leap_year(year) then month_lengths[1] = 29 end if
    let mut month: i64 = 0
    while day >= month_lengths[month] as i64 do
        day = day - (month_lengths[month] as i64)
        month = month + 1
    end while

    let date = date_field(year, 4) + "-" + date_field(month + 1, 2) + "-" + date_field(day + 1, 2)
    let hours = date_field(day_ms / 3600000, 2)
    let minutes = date_field((day_ms / 60000) % 60, 2)
    let seconds = date_field((day_ms / 1000) % 60, 2)
    let millis = date_field(day_ms % 1000, 3)
    return Result.Ok(date + "T" + hours + ":" + minutes + ":" + seconds + "." + millis + "Z")
end fn

fn date_digits(source: text, start: i64, count: i64) -> i64
    let mut value: i64 = 0
    let mut index = start
    while index < start + count do
        let digit = nil::std::text::byte_at(source, index) - 48
        if digit < 0 or digit > 9 then return -1 end if
        value = value * 10 + digit
        index = index + 1
    end while
    return value
end fn

# Parse a four-digit Gregorian timestamp with seconds and a UTC offset.
# Accept Z or a signed hour/minute offset. Fractional seconds beyond
# milliseconds are truncated. Leap-second spellings are rejected.
pub fn parse_iso8601_timestamp(source: text) -> Result<i64, text>
    let invalid = "Expected an ISO 8601 timestamp with seconds and a UTC offset"
    # Qualify text operations so a consumer's record named source cannot shadow them.
    let width = nil::std::text::length(source)
    if width < 20 or width > 35 then return Result.Error(invalid) end if
    if nil::std::text::substring(source, 4, 1) != "-" or nil::std::text::substring(source, 7, 1) != "-" or
        nil::std::text::substring(source, 10, 1) != "T" or nil::std::text::substring(source, 13, 1) != ":" or
        nil::std::text::substring(source, 16, 1) != ":" then
        return Result.Error(invalid)
    end if
    let year = date_digits(source, 0, 4)
    let month = date_digits(source, 5, 2)
    let day = date_digits(source, 8, 2)
    let hour = date_digits(source, 11, 2)
    let minute = date_digits(source, 14, 2)
    let second = date_digits(source, 17, 2)
    if year < 1 or month < 1 or month > 12 or day < 1 or hour < 0 or hour > 23 or
        minute < 0 or minute > 59 or second < 0 or second > 59 then
        return Result.Error(invalid)
    end if
    let mut month_lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    if leap_year(year) then month_lengths[1] = 29 end if
    if day > month_lengths[month - 1] as i64 then return Result.Error(invalid) end if
    let mut cursor: i64 = 19
    let mut fraction: i64 = 0
    if nil::std::text::substring(source, cursor, 1) == "." then
        cursor = cursor + 1
        let start = cursor
        while cursor < width do
            let digit = date_digits(source, cursor, 1)
            if digit < 0 then break end if
            if cursor - start < 3 then fraction = fraction * 10 + digit end if
            cursor = cursor + 1
        end while
        let mut precision = cursor - start
        if precision < 1 or precision > 9 then return Result.Error(invalid) end if
        while precision < 3 do
            fraction = fraction * 10
            precision = precision + 1
        end while
    end if
    if cursor >= width then return Result.Error(invalid) end if
    let zone = nil::std::text::substring(source, cursor, 1)
    let mut offset: i64 = 0
    if zone == "Z" then
        if cursor + 1 != width then return Result.Error(invalid) end if
    else
        if (zone != "+" and zone != "-") or cursor + 6 != width or
            nil::std::text::substring(source, cursor + 3, 1) != ":" then
            return Result.Error(invalid)
        end if
        let zone_hour = date_digits(source, cursor + 1, 2)
        let zone_minute = date_digits(source, cursor + 4, 2)
        if zone_hour < 0 or zone_hour > 23 or zone_minute < 0 or zone_minute > 59 then
            return Result.Error(invalid)
        end if
        offset = zone_hour * 60 + zone_minute
        if zone == "-" then offset = 0 - offset end if
    end if
    let prior_years = year - 1
    let mut days = prior_years * 365 + prior_years / 4 - prior_years / 100 + prior_years / 400 + day - 1
    let mut prior_month: i64 = 0
    while prior_month < month - 1 do
        days = days + month_lengths[prior_month] as i64
        prior_month = prior_month + 1
    end while
    let timestamp = days * 86400000 + hour * 3600000 + (minute - offset) * 60000 +
        second * 1000 + fraction - 62135596800000
    if timestamp < -62135596800000 or timestamp >= 253402300800000 then return Result.Error(invalid) end if
    return Result.Ok(timestamp)
end fn
