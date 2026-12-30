# NIL-0288: Distinguish byte-preserving text from NUL-free fields

- **Status:** Implemented
- **Scope:** `exec-nilf-std` at `nilstd`

## Context

A zero byte is a valid text payload and a valid Unicode scalar. Some file
formats and operating system interfaces exclude it. Consumers need a clear
choice between copying arbitrary bytes and checking a field for that rule.

## Decision

Document that `from_byte(0)` yields one byte and `from_bytes` and `to_bytes`
preserve all bytes on VM and hosted native routes. Keep `try_from_bytes` as
a checked NUL-free field reader. It neither validates UTF-8 nor silently
removes a character. Update the console, file, process and random byte guides
to distinguish data from OS names and arguments. Byte patterns and NILData
continue to enforce their own contracts.

## Tradeoffs

The checked operation remains stricter than the raw copy. That preserves
existing validation for callers sharing stores with older SDKs. Binary
formats can keep framing in byte arrays and choose the appropriate operation
for each field.

## Verification

Run the framework's paired Ny and Matrix `counted-native-text` and
`checked-text-spans` fixtures against both `nilstd` and `nillib`. Confirm
that an embedded zero survives a byte round trip and is rejected by the
checked field reader. Check console, terminal, file and captured process
output with bytes on both sides of a zero.
