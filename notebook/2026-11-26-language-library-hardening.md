# Reservation, ring queues and ordered hash maps · November 2026

`reserve` takes an absolute minimum number of element slots. It can allocate
more without changing length, constructing elements or replacing the shared
handle. Reject negative or excessive requests and preserve contents on
allocation failure.

The queue shares head and count across aliases. The first enqueue fills
reserved slots with an initialized value, so it can cost O(reserved capacity)
even for an element with no default. Unused slots can retain old values
until overwritten or collected.

Hash map lookup and insertion use buckets while keys and values retain
dense public order. Removal still costs O(n). Keys need stable hash and
equality behavior. Fixtures include a record key and a queue of values
without a default. The later copy checks distinguish shared elements from
replacement of the slot that contained them.

---

Source record · NIL Framework `22516aa` · `notebook/2026-11-26-language-library-hardening.md`
