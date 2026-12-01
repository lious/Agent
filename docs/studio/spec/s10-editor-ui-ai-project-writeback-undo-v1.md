# s10-editor-ui-ai-project-writeback-undo-v1

Increment 4.75 plan supplement (t205u item 1). Timezone: Asia/Shanghai
(UTC+8). This is not a V-017 or V-025 pass and not finished product
chrome.

## Binding

- Writeback: `EditorAiWritebackController` in
  `packages/studio_editor_ui/lib/ai_project_writeback.dart`
- Port: `ProjectCommandPort`, `MemoryProjectCommandPort`
- Desktop adapter: `WorkspaceProjectCommandPort` in
  `packages/studio_editor_ui/lib/studio_editor_ui.dart`
- Web adapter: `BrowserProjectCommandPort` /
  `BrowserProjectStore` undo and redo
- Panel: `AiWorkbenchActionPanel` Apply / Undo / Redo
- ADR: 0358
- Evidence: `docs/implementation/evidence/s10-editor-ui-ai-project-writeback-undo-v1/`

Official remainingAcceptance stays exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

The official V-017 card remains
`https://huggingface.co/stabilityai/stable-audio-open-small`.

## Apply rules

- Only `EditorAiActionStatus.succeeded` without a refusal code can
  apply. Failed, canceled, and V-017 gated outcomes return
  `AI_WRITEBACK_NOT_APPLIED` or `AI_WRITEBACK_GATED_REFUSED` with 0
  mutations.
- ASR uses official `SetCaptions` with `automatic: true`. Existing
  manual cues are kept. Overlap or same-id replacement is
  `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED`. Locked caption tracks stay
  `FIELD_LOCKED`.
- Other capabilities use one official `SetMarkers` merge. Entries are
  tagged `[studio-ai]`.
- A successful apply increments `revision` once, pushes one undo
  entry, and exposes exact `undo()` / `redo()`.
- Manual editing stays available.

`ai_project_writeback.dart` does not import `dart:io`.
`apps/studio_web` does not import desktop Linux helpers.

## Non-claims

- V-017 stays blocked and unpinned; V-025 stays planned
- Frozen tests are not rewritten
- `LICENSE.core` and `user_version=9` stay untouched
- No RNNoise / new SCUNet / CosyVoice3 / OpenVoiceV2 pack ids
- No paid API and no auto-promote of a missing local model
- No invented listening, IoU, or held-out medians
