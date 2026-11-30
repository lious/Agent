# s3 I-005 selection and drag availability display DEV API v1 (Increment 3.94)

Status: official PLAN plus a DEV/interface implementation slice.
Base 2023bcd4d0557641cd8f94462a1283b07ebe50f8 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written s3 / I-005 selection and drag rules, then lands display-only
DEV bindings. Sources: s3 (点选/Shift多选；移动端长按进入多选，
双指缩放不编辑。SetSelection(ids,anchorId)只改Viewport；BeginDrag
固定 baseRevision；pointer move仅ghost，松手1个Command；Escape不写),
s5a (setSelection/复制/seek/报价/生成Job不是文档Operation，不伪造
revision), I-005 remainingAcceptance (移动端长按/双指、OS剪贴板、
auto-close 仍为未打开标签；不发明移动端手势 / OS 剪贴板 /
auto-close), ADR 0046 (mobile long-press/pinch remain unfinished),
and Increment 1.24 pointer-drag evidence (full mobile long-press/
pinch remain incomplete).

It is not a mobile gesture runtime, not an OS clipboard, not
auto-close, not a Flutter widget-tree rewrite, not a re-qualification
of Increment 3.02 CommandClampAdmission or the frozen s3 1/30-second
suites, and not a FoundationApp four-zone rewrite. I-005, I-006,
I-007, I-008, and I-026 are not marked complete. Remaining I-005
remainingAcceptance labels are not silently cleared.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a mobile
gesture runtime, OS clipboard, or auto-close, writing a
ProjectDocument from SetSelection, or claiming real-device,
paid-API, or store-release acceptance.

`SelectionDragDisplay.present()`:

- presents click and Shift as the specified desktop multi-select
  entry
- presents long-press as the specified mobile multi-select entry,
  and as not opened: this slice does not invent or start a mobile
  gesture runtime
- presents pinch-zoom as not an edit. A pinch must not be shown as
  a document-writing gesture
- presents `SetSelection(ids, anchorId)` as Viewport-only. It is
  not a document Operation, does not write ProjectDocument, and
  does not forge a revision
- presents `BeginDrag` as fixing `baseRevision` for the gesture.
  Pointer move is ghost-only and does not write. A commit happens
  only on pointer release as one Command. Escape does not write
- does not invent OS clipboard or auto-close
- does not write ProjectDocument. `user_version` stays 9.
  InversePatch kind stays `restoreSnapshot`
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- Increment 3.02 CommandClampAdmission, the frozen s3 1/30-second
  suites, and Increments 3.87–3.92 are not reopened or
  re-qualified. I-049 / I-050 runtimes stay closed

## P2 — errors

- `MOBILE_GESTURE_RUNTIME_NOT_OPENED` — a long-press or pinch
  runtime is presented as opened, or this slice is asked to start
  one
- `PINCH_ZOOM_IS_NOT_EDIT` — pinch-zoom is presented as a document
  edit
- `SELECTION_VIEWPORT_ONLY` — SetSelection is presented as a
  document Operation, writes a ProjectDocument, or forges a
  revision
- `POINTER_MOVE_IS_GHOST_ONLY` — a pointer move is presented as
  writing the document
- `ESCAPE_DOES_NOT_WRITE` — Escape is presented as committing or
  writing
- `OS_CLIPBOARD_NOT_INVENTED` — an OS clipboard runtime is
  invented or presented as opened
- `AUTO_CLOSE_NOT_INVENTED` — auto-close is invented or presented
  as a MoveClips mode

## P3 — tests

1. Long-press is presented as the specified mobile multi-select
   entry and is not opened as a gesture runtime; pinch-zoom is not
   an edit.
2. SetSelection is Viewport-only; writing a ProjectDocument or
   forging a revision is refused.
3. Pointer move is ghost-only and does not write; Escape does not
   write; BeginDrag is shown as fixing baseRevision.
4. OS clipboard and auto-close are not invented; InversePatch kind
   stays `restoreSnapshot`.
5. No widget tree or FoundationApp rewrite; I-004 stays unopened;
   `user_version` stays 9. Frozen Increment 2.82 / s3 1/30-second
   suites are re-run and not rewritten.

## P4 — landing

I-005 remains partial and is not marked complete. Remaining I-005
remainingAcceptance labels are not silently cleared. I-006 and
I-007 remainingAcceptance stay empty. I-008 remainingAcceptance is
unchanged. I-025, I-026, and I-038 remain partial. The I-037
remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept.
Counts stay 0/62/12/13.
