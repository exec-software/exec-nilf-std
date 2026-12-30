module tests.consumer
inline hive "inline.hvb"
inline hive "distance.hvb"
inline hive "extended.hvb"

fn main() -> i32
    if distance(-7) != 7 or distance(0) != 0 or distance(9) != 9 then return 1 end if
    if scaled(19) != 42 then return 2 end if
    return centerline(44)
end fn
