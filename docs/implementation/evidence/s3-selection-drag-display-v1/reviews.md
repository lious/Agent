# Increment 3.94 reviews

## Review 1 — plan binding
s3 already writes click/Shift multi-select, that mobile long-press
enters multi-select, that pinch-zoom does not edit, that
SetSelection(ids,anchorId) only changes Viewport, that BeginDrag
fixes baseRevision, that pointer move is ghost-only, and that
Escape does not write. s5a already states that setSelection is not
a document Operation and must not forge a revision. ADR 0046 and
Increment 1.24 left full mobile long-press/pinch unfinished. I-005
remainingAcceptance still lists 移动端长按/双指, OS 剪贴板, and
auto-close as unopened labels and forbids inventing those
runtimes. No prior increment officialized a display
component-interface for these rules the way Increment 3.02
officialized CommandClampAdmission. This increment officializes
the missing display interface and does not invent those runtimes
or re-qualify 3.02.

## Review 2 — acceptance gates
Long-press is presented as the specified mobile multi-select entry
and is not opened as a gesture runtime. Pinch-zoom is not an
edit. SetSelection is Viewport-only; writing a ProjectDocument or
forging a revision is refused. Pointer move is ghost-only and does
not write. Escape does not write. BeginDrag is shown as fixing
baseRevision. A commit happens only on pointer release as one
Command. OS clipboard and auto-close are not invented.
InversePatch kind stays restoreSnapshot. documentWrites stays 0.
user_version stays 9.

## Review 3 — non-claims
I-005 stays partial and is not marked complete. Remaining I-005
remainingAcceptance labels are not silently cleared. I-006 and
I-007 remainingAcceptance stay empty. I-008 remainingAcceptance is
unchanged. I-025, I-026, and I-038 stay partial. Counts stay
0/62/12/13. No mobile gesture runtime, no OS clipboard, no
auto-close, no widget-tree rewrite, no semantic-tree widget API,
and no FoundationApp four-zone rewrite. Increment 3.02
CommandClampAdmission and the frozen s3 1/30-second suites are
not re-qualified. Increments 3.74–3.92 are not requalified. I-035,
I-055, I-059, I-060, and I-061 stay planned. V-006, V-014, V-020,
and V-026 stay unmet. I-037 remainingAcceptance stays empty and
the FTS remainingScope sentence is unchanged. I-010 and I-023 are
not this slice. Track-edit availability display is not reopened.
