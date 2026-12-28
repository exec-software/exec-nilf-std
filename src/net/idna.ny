@schema
@pragma once

module nil.std.net

import nil.std.core

# Convert a bounded domain name using nontransitional UTS #46. This performs
# syntax and Unicode checks without resolving a name or opening a connection.
# The interpreter requires NIL_ENABLE_ICU_IDNA for these operations.
@intrinsic("net.idna_to_ascii")
pub fn idna_to_ascii(domain: text) -> Result<text, text>

@intrinsic("net.idna_to_unicode")
pub fn idna_to_unicode(domain: text) -> Result<text, text>
