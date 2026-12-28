@schema
@pragma once

module nil.std.security

import nil.std.core

# Verify pure Ed25519 over the supplied message bytes. The public key is raw
# 32-byte RFC 8032 material, and the signature is 64 bytes. A well-sized but
# invalid signature gives Ok(false). Malformed inputs, messages over 16 MiB,
# and an interpreter without OpenSSL return errors.
@intrinsic("security.verify_ed25519")
pub fn verify_ed25519(public_key: array<u8>, message: array<u8>, signature: array<u8>) -> Result<bool, text>
