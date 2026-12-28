@schema
@pragma once

module nil.std.net

import nil.std.core

pub struct NetworkInterfaceAddress
    name: text
    address: text
    family: text
    up: bool
    loopback: bool
    scope_id: i64
end struct

# Read the IPv4 and IPv6 addresses assigned to the computer running the
# interpreter. Each row includes the system interface name, numeric address
# without a zone suffix, family ("IPv4" or "IPv6"), administrative up and
# loopback flags, and the numeric IPv6 scope ID (zero for unscoped addresses).
# Exact duplicate rows are omitted. Nonloopback rows come first, then rows
# are ordered by name, family, address, scope and up flag.
#
# This is a local snapshot. It neither connects to another host nor opens a
# listener. Available on Linux, macOS and the supported BSD interpreters.
@intrinsic("net.local_interface_addresses")
pub fn local_interface_addresses() -> Result<array<NetworkInterfaceAddress>, text>
