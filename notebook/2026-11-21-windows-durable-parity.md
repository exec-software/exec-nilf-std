# Windows private files, locks and publication · 21 November 2026

Create owner-only entries with their ACL in place. Inspection requires the
documented effective owner and single owner-allow ACE. Reject device and
UNC paths, alternate streams, reserved aliases and ambiguous components.
Acquire an immediate exclusive one-byte `LockFileEx` range at offset zero
through a noninherited handle. Recheck privacy and namespace identity before
returning a context-owned lock identifier. A held lock denies deletion.

Durable publication and directory synchronization require positively
identified local NTFS. One directory handle anchors staging, relative rename
and the final flush. The native rename uses `NtSetInformationFile` with a
counted, padded name and verified status. Test a one-character filename.
After a final barrier or close failure retain the published output and
report `publication durability uncertain`.

Windows checked 20 private/lock and 15 publication contracts, with 18
and 16 invalid operands respectively. A locked replacement can report
access denied or a sharing violation. Both must preserve the bytes and
namespace.

---

Source record · NIL Framework `22516aa` · `notebook/2026-11-21-windows-durable-parity.md`
