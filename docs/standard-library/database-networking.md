# Database and networking capability boundary

NIL separates deterministic protocol helpers from optional executable providers. Active source is an executable support claim;
design-only declarations live under `nilstd/experimental`.

## `nil.std.db`

The active package contains a transport-independent parameterized SQL builder.
It builds `SELECT`, `INSERT`, `UPDATE`, and `DELETE` statements, preserves value
order, and emits PostgreSQL-style positional placeholders. Schema identifiers,
sort columns, and join expressions are trusted SQL fragments; runtime values
belong in the parameter APIs and are never interpolated into statement text.

`ny.routes.db-query-builder-runtime` checks exact SQL and parameter results in
both textual and binary NIL interpreter routes. The builder contains no
`@intrinsic` or `@interop` declarations.

Active database execution now uses a shared SQLite/PostgreSQL provider on VM and
native routes. See the [database contract](database.md) for capability detection,
bindings, resource ownership, limits, and isolated-server validation. The old
experimental `db_connection` API is not re-exported; `db_open` and the checked
result functions are the supported initial API. `ny.lang.db` remains an alias.

## `nil.std.net`

The HTTP value helpers support method and status values, case-insensitive ASCII
header lookup, and request and response construction. These operations do no
network I/O. The status enum covers a common subset of HTTP codes.

The interpreter provides [stream sockets](sockets.md) and a Matrix-authored
[HTTP/1.1 client](http-client.md). The client exposes `request` and streaming
response operations. Both Ny and Matrix can use these interfaces. Check the
socket guide for optional TLS support and platform requirements. Native
compilation of the HTTP value helpers does not establish native socket support.

The legacy `http.send` design and the old C++ `ml_nyhttp` and `ml_nyweb`
implementations stay outside the SDK. The experimental HTTP server, WebSocket,
IMAP and SMTP sources are also excluded. Adding a provider requires explicit
build or installation support, bounded failures and integration fixtures for
each supported execution route.

## Compiler contracts exercised by these APIs

The cleanup initially exposed two lowering defects: an immediate method chain
after a static factory lost its receiver type, and enum-associated functions
were mistaken for variants. Both were repaired during this pass. The registered
fixtures deliberately retain fluent factory chains and calls to
`http_method.parse` and `http_status.from_code` as regression coverage.
