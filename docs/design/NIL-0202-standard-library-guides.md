# NIL-0202: Preserve the standard-library guides

- **Status:** Implemented
- **Scope:** `exec-nilf-std` at `nilstd`

## Context

The source split preserved the library sources but packaged older copies of
several guides. The SDK installer reads `nilstd/docs/standard-library/ui.md`,
so a consumer could miss the free-placement API, focus behavior and live
WebView limit even with a current compiler. The module list omitted active
packages, and the networking guide described the HTTP client as experimental.

## Decision

Restore the module, UI, database, file snapshot and text references from
[the framework snapshot](https://github.com/exec-software/exec-nilf/tree/76668871ca2a4da85434397f6640cb777ea52cdb/docs/standard-library).
Keep paths local for library files. Link to the owning repository for tools,
language references and integration fixtures. Describe the explicit prelude,
the process API and which network operations require the interpreter.
The package continues to ship its own guides alongside the sources.

## Tradeoffs

This keeps a standalone source archive useful offline. Integration examples
in other repositories still require a matching framework checkout. Two copies
of a guide can diverge, so changes to installer-facing content must be checked
in the unit archive as well as the framework.

## Verification

Run these commands in this unit with the Execute Djinn launcher configured.

```sh
"$DJINN" inspect --project .
"$DJINN" package --project .
tar -tzf .execute/djinn-void/packages/nilf-std-v1-rc.1.tar.gz | grep 'standard-library/ui.md'
```

Check the packaged UI guide for `create_free_area`, `raise_widget` and the
32-view limit. Compare the active source inventory to the SDK manifest.
The Linux x86-64 SDK built at `7666887` reports 97 files and 22 logical modules.
Compile the Ny and Matrix [prelude examples](https://github.com/exec-software/exec-nilf/blob/master/tests/tools/public_exports_contract.py)
and [bounded split fixtures](https://github.com/exec-software/exec-nilf/tree/master/tests/language)
once with `--no-stdlib -I src` and once with `--no-stdlib -I "$NIL_SDK/nillib"`.
Use `--no-bundle` and run each output with `nilinterpreter --strict-bounds`.
The prelude examples each print 42 twice. The split cases must match their
checked-in standard output.
