# NIL-0325 · Expose folder selection through nil.std.ui

- **Status** Implemented in the development SDK.
- **Scope** Ny and Matrix callers of `nil.std.ui`

## Context

A user choosing a project folder needs a dialog owned by the current
window. Choosing a file and discarding its name excludes empty folders.

## Decision

Add `choose-folder` (Ny `choose_folder`) with a `Window` and title.
Return `Result<Widget, text>` through the same checked dialog helper
as open and save. Pass empty detail and the provider kind `folder`.
Wait for `DialogFinished`, match the returned widget with `event-for`
and use `content` only when `checked` is true.

## Tradeoffs

The API is asynchronous. The caller keeps the handle until completion.
GTK supplies a local absolute path. Unsupported providers return an error
and cancellation returns a declined event. The application still checks
the outcome of any later filesystem operation.

## Verification

Run the framework's `nil.ui-display` test in an LLVM build. It exercises
`tests/ui/desktop_controls.matrix` through both execution routes. Check
that a second chooser is refused, dismissal returns empty content once
and the completed handle cannot dismiss another dialog. On GTK, also
select a real folder and check its absolute path.
