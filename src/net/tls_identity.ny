@schema
@pragma once

module nil.std.net

import nil.std.core

pub struct TlsServerIdentity
    certificate_pem: text
    private_key_pem: text
    certificate_pin: text
end struct

# Create a self-signed P-256/SHA-256 server leaf for certificate-pin trust
# with a validity of 1–3660 days. Keep its returned private PEM in protected
# storage. These operations never create sockets or write any identity files.
@intrinsic("net.make_self_signed_server_identity")
pub fn make_self_signed_server_identity(common_name: text, valid_days: i64) -> Result<TlsServerIdentity, text>

# Return sha256/<standard padded base64> of the first PEM certificate's DER.
@intrinsic("net.tls_certificate_pin")
pub fn tls_certificate_pin(certificate_chain_pem: text) -> Result<text, text>

# Validate a certificate chain and matching private PEM against the same
# rules as listen_tls, then return the leaf pin.
@intrinsic("net.validated_tls_server_pin")
pub fn validated_tls_server_pin(certificate_chain_pem: text, private_key_pem: text) -> Result<text, text>
