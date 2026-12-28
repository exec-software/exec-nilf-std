@schema
@pragma once

module nil.std.security

import nil.std.core

# HMAC-SHA-256 as lower-case hexadecimal text. Key and message contain raw
# bytes, including NUL. Bounds are 1024 key bytes and 1 MiB message bytes.
# Requires an interpreter built with OpenSSL support.
@intrinsic("security.hmac_sha256_hex")
pub fn hmac_sha256_hex(key: text, message: text) -> Result<text, text>

# Compare a supplied lower-case tag with the generated tag in constant time
# for equal lengths. A different length does not authenticate.
@intrinsic("security.matches_hmac_sha256_hex")
pub fn matches_hmac_sha256_hex(key: text, message: text, expected: text) -> Result<bool, text>
