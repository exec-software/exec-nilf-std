# NIL-0300 · Read a bounded logical range from one pinned HVD1 graph

- **Status** Implemented January 1, 2027.
- **Scope** `nil.std.hive` range probes in Ny, Matrix and Hivemind

## Context

A sample, pixel or field in a binary file can span several bytes and
cross a 4096-byte page boundary. Calling `hive_data_byte` for each byte
repeats the digest and table checks. Reading the next physical byte
directly can select the wrong payload when logical pages share storage.

## Decision

Add [`hive_data_bytes`](../../src/hive/data.ny). A successful call
returns an independent copy of 1 through 4096 bytes from one kind 1
HVD1 graph. Reject an invalid request with an empty array. The caller
must keep the encoded graph stable for the duration of the probe.

Check the pin and complete span table once. Widen offset and length
before checking their sum. Follow one or two logical page references
from the validated table. Copy only the requested bytes. The range
and scalar byte readers share bounds and layout checks. The pixel
reader uses the same span validator.

For HVA1, the host verifies the archive root and supplies the selected
leaf, its expected digest and a local offset. Split a range across
segments at the host and discard the entire result if any probe fails.

## Tradeoffs

A bounded result avoids expanding a whole binary graph. Each call still
hashes one encoded graph and allocates a result. Use a bulk reader for
large transfers. A zero-length request is reserved for rejection. The
guest relies on the host for archive identity and typed interpretation.

## Verification

Run the framework's `hive.data-ranges` and `hive.data-graph` checks in
text and binary NIL and with native compilation enabled. Compare the
same repeated page, backward reference, short tail and stale pin from
all three frontends. Check invalid bounds, an incorrectly shared short
page with its own valid digest, and an edit to the returned copy.
