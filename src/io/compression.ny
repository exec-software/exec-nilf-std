@pragma once

module nil.std.io

import nil.std.core

# Whether this interpreter has the zlib codec enabled.
@intrinsic("zlib.available")
pub fn zlib_available() -> bool

# Encode one zlib-wrapped DEFLATE stream, including headers and checksum.
# Both input and the caller's output limit must be at most 64 MiB.
@intrinsic("zlib.compress")
pub fn zlib_compress(data: array<u8>, maximum_output_bytes: i64) -> Result<array<u8>, text>

# Decode one complete zlib stream, rejecting corrupt or trailing data. The
# output cap is enforced while decoding. Input and output are at most 64 MiB.
@intrinsic("zlib.decompress")
pub fn zlib_decompress(data: array<u8>, maximum_output_bytes: i64) -> Result<array<u8>, text>
