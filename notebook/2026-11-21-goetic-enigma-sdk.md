# Private directory and durable I/O checks · 21 November 2026

On POSIX, `create_private_directory` verifies effective ownership and exact
`0700` permissions. Test masks `0000`, `0077`, `0700` and `0777`. A
restrictive mask can leave a newly created directory and return an error.
Do not change the process mask, adopt a preexisting entry or repair
permissions by reopening its path.

Use side-effect checks for durable writes and locks and stdin-aware checks
for console EOF. Run each library form against an independent filesystem
oracle. The first SDK had POSIX implementations and checked refusals on
Windows. See the [Windows follow-up](2026-11-21-windows-durable-parity.md).

---

Source record · NIL Framework `22516aa` · `notebook/2026-11-21-goetic-enigma-sdk.md`
