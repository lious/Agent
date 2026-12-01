# ADR 0358 — AI outcome project writeback and single-transaction undo

## Status

Accepted for Increment 4.75 (t205u item 1). Owner grant t170u / t189u /
t190u / t199u / t204u and the explicit t205u request to execute items
1, 2, and 3 in order authorize this increment. This increment does not
invent official V-017 file digests, does not claim commercial license
clearance, does not mark any validation task passed, and does not
start typography, XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.74 wired every official local runtime into
`LinuxEditorAiActionRunner` and the workbench run/cancel UI. Succeeded
outcomes stayed on the action controller; they were not written into
the official `ProjectDocument` or the existing undo/redo command
stack. `studio_editor_ui.dart` imports `dart:io`, so the writeback
library and `apps/studio_web` must stay web-safe.
https://huggingface.co/stabilityai/stable-audio-open-small stays the
official V-017 card and remains unpinned.

## Decision

1. Add a web-safe `EditorAiWritebackController` and
   `ProjectCommandPort` in
   `packages/studio_editor_ui/lib/ai_project_writeback.dart`. The
   library does not import `dart:io` or invent a second document
   model.
2. A succeeded `EditorAiActionOutcome` is applied as exactly one
   official `EditOperation` through the port:
   - ASR subtitles use `SetCaptions(..., automatic: true)`, keeping
     existing cues and refusing overlap with
     `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED`.
   - Demucs stems, image mask/inpaint layers, super-res, video mask,
     TTS/clone, local agent notes, music tracks, and V-025 attachment
     indexes use one atomic `SetMarkers` merge, tagged with the
     `[studio-ai]` prefix.
3. Failed, canceled, refused, or unpinned V-017 outcomes never apply.
   `applyEdit` either commits fully or throws; the port then bumps
   revision once. `undo()` / `redo()` restore prior content cleanly.
   Manual editing stays available.
4. Desktop `FoundationApp` binds `WorkspaceProjectCommandPort` over
   the official `StudioWorkspace` command stack. `WebStudioApp` binds
   `BrowserProjectCommandPort` over `BrowserProjectStore` (now with
   persisted undo/redo heads) and stays `dart:io`-free.
5. `AiWorkbenchActionPanel` shows Apply to Project, Undo, Redo,
   revision, and applied-entry badges when a writeback controller is
   provided.
6. 87-task counts stay 0 / 62 / 12 / 13. Official remainingAcceptance
   stays exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

   Frozen tests and `LICENSE.core` are not rewritten. `user_version`
   stays 9.

## Consequences

Workbench AI results can enter the official project document as a
single undoable transaction. Item 2 (pack install progress UI) and
item 3 (Web / Linux build walkthrough) remain later increments. V-017
stays blocked and unpinned.
