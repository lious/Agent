# Increment 4.75 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

t205u asked to execute items 1, 2, and 3 in order. This increment is
item 1: write succeeded workbench AI results into the official project
document with single-transaction undo and redo. Increment 4.74 already
produced structured `EditorAiActionOutcome` values. Official caption
and marker algebras (`SetCaptions`, `SetMarkers`) already exist and
already invert through the workspace and browser command stacks. The
official V-017 card remains
`https://huggingface.co/stabilityai/stable-audio-open-small`.

This increment adds `EditorAiWritebackController` and
`ProjectCommandPort`, binds `WorkspaceProjectCommandPort` in
`FoundationApp` and `BrowserProjectCommandPort` in `WebStudioApp`,
extends `AiWorkbenchActionPanel` with Apply / Undo / Redo, and leaves
official remainingAcceptance exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

## Review 2 — acceptance gates

`packages/studio_editor_ui/test/ai_project_writeback_test.dart`
verified:

- ASR subtitle writeback is one revision; `undo()` drops the added
  cue and `redo()` restores the exact text.
- Demucs stems, an image inpaint layer, and a V-025 attachment index
  each apply as one `SetMarkers` transaction; stepwise undo/redo
  leaves no leftover entries from the undone transaction.
- ASR refuses overlap with manually edited subtitles
  (`AI_WRITEBACK_MANUAL_CAPTION_PROTECTED`) with 0 mutations.
- Failed, canceled, and V-017 outcomes are rejected with 0 mutations.
- An invalid empty writeback leaves revision and content unchanged.
- The panel Apply → Undo → Redo path updates revision and applied
  badges while manual editing stays available.

`ai_project_writeback.dart` does not import `dart:io`.
`apps/studio_web` does not import desktop Linux helpers.
`LICENSE.core` is untouched. Counts stay 0 complete / 62 partial / 12
planned / 13 blocked. V-017 stays blocked. V-025 stays planned.
Weights and tokens are not committed.

## Review 3 — non-claims

This increment is official-document writeback only. It does not
download or pin official V-017 weights, does not invent file digests,
and does not start pack-install progress UI or a full Web/Linux build
walkthrough (t205u items 2 and 3). It does not rewrite frozen tests,
including I-028, I-036, I-037, or 4.58–4.74 untouched-field snapshot
tests. It does not invent an RNNoise pack id, a new SCUNet Studio pack
id, or CosyVoice3 / OpenVoiceV2 pack ids. It does not open a paid API,
auto-promote a missing local model, or start typography / XD v1.8 /
schema v10 / I-004 attach. Human listening or IoU medians are not
invented.
