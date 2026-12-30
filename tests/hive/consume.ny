module tests.consumer
inline hive "inline.hvb"
inline hive "distance.hvb"

fn main() -> i32
    if distance(-7) != 7 or distance(0) != 0 or distance(9) != 9 then return 1 end if
    return centerline(44)
end fn
