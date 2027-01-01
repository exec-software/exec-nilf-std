# NIL-0298 · Probe a pinned byte across all three languages

- **Status** Implemented December 31, 2026.
- **Scope** Shared `nil.std.hive` reader for opaque HVD1 pages

## Context

The existing pixel reader addresses rows of a BGR24 image. A debugger
also needs to follow an offset in arbitrary data, including the 4095 to
4096 boundary, without expanding shared pages or loading a whole video
into the guest VM.

## Decision

Expose [`hive_data_byte`](../../src/hive/data.ny) in the same module.
Require an opaque HVD1 graph, zero dimensions, a trusted digest and an
in-range offset. Share the pin and span checks with the pixel reader.
Only a final short page may have fewer than 4096 bytes. That page must
introduce a fresh payload. Validate the entire table and exact encoded
length before sampling. Return −1 on failure.

An HVA1 host verifies the root, selects the one affected segment and
passes its checked digest, graph bytes and local offset. The guest has
no archive path or codec responsibility. The host keeps all supplied
bytes stable for the duration of the call.

## Tradeoffs

Each probe hashes one complete HVD1 graph and checks its table. This
works for breakpoints and spot checks. Use host range reads for bulk
data. The guest can verify a segment against the supplied pin. It relies
on the host to bind that pin to the intended file and offset.

## Verification

Run the framework's `hive.data-graph` and `hive.data-archive` tests.
Compare Ny, Matrix and Hivemind in text and binary NIL and with native
compilation enabled. Check a shared page, a short tail, a bad reference
after the requested offset, a stale pin, zero and 255. Replay a byte
edit and restore it within a single code generation.
