# ADR 0291 — I-005 selection and drag display-only DEV interface

Status: accepted Increment 3.94 plan plus DEV/interface implementation.
Base `2023bcd4d0557641cd8f94462a1283b07ebe50f8` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s3 I-005 selection and drag availability display DEV API v1](../studio/spec/s3-selection-drag-display-v1.md).

s3 already writes that long-press enters multi-select, that
pinch-zoom does not edit, that SetSelection only changes Viewport,
that pointer move is ghost-only, and that Escape does not write.
s5a already states that setSelection is not a document Operation
and must not forge a revision. ADR 0046 and Increment 1.24 left
full mobile long-press/pinch unfinished. I-005 remainingAcceptance
still lists 移动端长按/双指, OS 剪贴板, and auto-close as unopened
labels and forbids inventing those runtimes. No prior increment
officialized a display component-interface for these rules the way
Increment 3.02 officialized CommandClampAdmission. This increment
fills that missing display contract and does not invent a mobile
gesture runtime, OS clipboard, or auto-close, and does not
re-qualify 3.02 or the frozen s3 1/30-second suites.

## Decision

1. Present long-press as the specified mobile multi-select entry,
   and as not opened. Present pinch-zoom as not an edit.
2. Present SetSelection as Viewport-only. It does not write
   ProjectDocument and does not forge a revision.
3. Present pointer move as ghost-only. Escape does not write.
   BeginDrag fixes baseRevision. A commit is one Command on
   release only.
4. Do not invent OS clipboard or auto-close. I-005 remains
   partial. Remaining I-005 remainingAcceptance labels are not
   silently cleared. `user_version` stays 9. InversePatch kind
   stays `restoreSnapshot`. Increments 3.87–3.92 and 3.02 are not
   reopened.

## Consequences

A later official I-005 slice may open a mobile gesture runtime or
OS clipboard after those surfaces are officially opened and the
user consents. This increment does not open them, download
production weights, or mark I-005 complete.
