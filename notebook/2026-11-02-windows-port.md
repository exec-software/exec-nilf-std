# Windows paths, byte I/O and database coverage · November 2026

File operations take nonempty, NUL-free UTF-8 paths. Preserve the byte
payload through ordinary and atomic writes. Stream operations check their
owning context. Native text still excludes embedded NUL.

At `e9d34ef`, lexical joining folded separators in the first component
as well as subsequent components. This rule does not apply to ordinary
POSIX opens or imply support for foreign drive semantics.

The database campaign used a disposable PostgreSQL 16.15 installation and
libpq with SCRAM authentication. Six routes passed in that environment.

---

Source record · NIL Framework `22516aa` · `notebook/2026-11-02-windows-port.md`
