# NIL-0224 · Bounded desktop operations in the standard library

- **Status** Proposed for the modular SDK
- **Scope** Shared Ny and Matrix declarations, library routines and Linux interpreter checks

## Context

Application and Web builds need checked file updates, supervised children,
local IPC, calendar conversion and bounded structured data. A compiler that
accepts the source can still emit calls an older interpreter cannot resolve.
The SDK also has existing callers that expect a one-argument directory
listing and a synchronous process runner.

## Decision

Keep the common contracts in the [standard library](../standard-library/desktop.md).
Use ordinary Ny functions for formats and pure data transformations. Let the
matching runtime own resources that need OS services, descriptor lifetimes
or native codecs. Keep the wire operation names stable across the two
frontends.

Preserve `directory_names(path)` and add `directory_names_bounded(path, limit)`
for a checked array snapshot. The two contracts differ in their result type
and limit behavior. Distinct names keep source lookup unambiguous. Retain
`nil.std.system.process` for direct captured commands and add
`nil.std.process` for jobs launched under a verified root. Import core
directly in the process declaration so a poll's nested optional result
retains its fully qualified type in both frontends. Matrix must associate
the comma in `Result of Option of number, text` with the outer result.

## Tradeoffs

Consumers needing bounded directory enumeration must call the new name.
A full interpreter build needs the corresponding runtime revision.
Platform-specific facilities and optional providers can have narrower
availability than pure library functions. Callers must handle errors and
check provider availability where supported. Compiling the library alone
cannot establish OS or native backend behavior.

## Verification

From this source unit, with the matching framework built on Linux, run

```sh
python3 -B tests/desktop/run.py ../build/bin
```

The runner compiles Ny and Matrix in both textual and binary NIL, executes
them in temporary directories, and checks that the listener removes its
socket. The fixtures cover the two directory contracts, stale root handling,
file limits, a direct command and a supervised child, bounded JSON, UTF-8,
Base64, calendar boundaries, semantic version ordering and media metadata.
The textual route also checks that the declared and imported nested
result types carry the correct nominal identities in the emitted code.
Use `--compile-only` to check declarations on hosts without those providers.
Regenerate the SDK's grouped standard library to check every module.
