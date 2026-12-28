# Desktop library contracts

Ny and Matrix import the same names. The following host operations target
the Linux interpreter. Pure library routines also compile to NIL through
both frontends. Use the compiler, library and interpreter from the same
framework selection.

## Files and jobs

- `nil.std.io::directory_names(path)` keeps the existing sorted vector.
  `directory_names_bounded(path, maximum_entries)` returns a sorted array of
  names or an error if they would exceed the limit. The bounded call can
  follow a link in the directory path. For a pinned root, use
  `inspect_rooted_directory` and `list_verified_rooted_directory`.
- `read_versioned_rooted_snapshot` returns bytes, a digest and an opaque
  revision. Pass both witnesses to `replace_versioned_rooted_snapshot`.
  Treat a stale revision as a reason to reload. A durability error can
  occur after publication. Check the destination before retrying.
- Use `read_regular_stream` for generated regular files with unreliable
  reported sizes. It checks the ceiling while reading. A changing stream
  does not carry a stable revision.
- `nil.std.system.process::run` captures a direct command. For jobs that
  need a verified working directory, use `nil.std.process::start_verified`
  with its absolute root, identity, executable, argument array, input,
  timeout and output cap. Poll the returned handle for completion.
  Inspect the child exit code, timeout, cancellation and output limit.
  The root identifies the working directory. It does not sandbox a child.

The [file declarations](../../src/io/file.ny) describe private and owned
file profiles, stage limits, and when a handle is consumed. The
[process declarations](../../src/process/process.ny) include duplex,
terminal, detached and background jobs with distinct lifetimes.

## Local transport and providers

`nil.std.net::listen_private_unix` expects an existing, owned mode-0700
directory and its verified identity. The listener owns a private socket
entry. Close the handle to release the socket. Use
`nil.std.net::connect_private_unix` for the corresponding client.
[`nil.std.net.dbus`](../../src/net/dbus.ny) supplies bounded wire helpers for
an already verified stream. [TLS listeners and pinned connections](../../src/net/socket.ny)
use the runtime's TLS provider. Poll the handshake before sending or
receiving application data.

Availability depends on the host and build. Examples include ICU-backed
domain conversion, OpenSSL verification, zlib streams, and QR encoding.
Check `nil.std.io::zlib_available()` and
`nil.std.image::qr_png_available()` before selecting those codecs.

## Structured and binary data

- [NILData](../../src/nildata/nildata.ny) keeps the usual value limits.
  Supply a byte budget explicitly to each bounded JSON operation.
  `array_items` validates the array and returns a prefix with its full
  length. An invalid array or negative limit fails.
- [Text](../../src/text/string_utils.ny) distinguishes raw byte copying,
  strict UTF-8 decoding and UTF-16 prefix limits. Byte offsets from
  `index_of_literal_from` retain embedded zero bytes.
- [Calendar helpers](../../src/datetime/std_time.ny) parse timestamps
  with a UTC offset and format Unix milliseconds as UTC. Local-time
  conversion uses the interpreter host's time zone.
- [Semantic versions](../../src/version/version.ny) compare numeric
  identifiers without rounding and ignore valid build metadata.
- [Raster](../../src/image/raster.ny), [PCM](../../src/audio/wav.ny)
  and [GGUF](../../src/model/gguf.ny) helpers inspect bounded input.
  Image dimensions alone do not establish the integrity of pixel data.
  A GGUF result with a nonzero `required_bytes` needs more input.

See [NIL-0198](../design/NIL-0198-desktop-library.md) for compatibility
and executable checks.
