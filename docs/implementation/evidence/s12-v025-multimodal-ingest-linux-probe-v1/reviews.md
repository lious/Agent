# Increment 4.70 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

V-025 is already planned in `docs/studio/tasks/work-items.md` as
「多模态摄取/OCR/VL文本投影验证」. The planned entry file and
acceptance command name `tools/spikes/multimodal/run_probe.py`. The
planned scope is 「含文本/分页文件/OCR与视觉推断/视频抽帧ASR；不声称抽帧覆盖完整运动。」
and the official remainingAcceptance is
「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」
Profile ANALYSIS already says local OCR/ASR and optional approved VL,
and not to falsely claim VL quality. I-028 is the consumer of V-025
and already has a first slice in `packages/studio_context`; this
increment adds `MultimodalIngestLinuxRunner` in that same package
and does not rewrite the official I-028 suite or the two frozen I-036
`fts5Enabled == false` assertions.

The official probe path, Dart coordinator, ADR 0353, and
`s12-v025-multimodal-ingest-linux-probe-v1` plan supplement bind to
that already-planned path. They do not invent a new validation id.

## Review 2 — acceptance gates

The official Linux constructed-fixture smoke used real local tools
and measured:

- `factAccuracy=1.0` on five known constructed facts
  (`WILLOW-1188` plain text, `ALPHA-7259` PDF page 1,
  `HARBOR-3302` PDF page 2, `BRIDGE-4401` Tesseract OCR,
  `NORTH` + `GATE` whisper-base ASR of spoken
  “Open the North Gate now!”)
- `evidenceRefValidRate=1.0` (every fact carries a valid `page`,
  `bbox`, and/or `ptsMs`)
- `sameHashSameParamsPaidParseCount=0` (second identical
  `(contentHash, paramsHash)` call reused the first local parse;
  execute count stayed 1; no paid API was opened)
- `postDeleteHitCount=0`
- `networkRequestCount=0`, `paidApiSpendUsd=0`

Accuracy is constructed-fixture smoke only. Official remainingAcceptance
stays exactly:

「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

`v025RemainingAcceptanceMet` is false because constructed fixtures
plus local OCR / PDF / Whisper do not substitute for full real-world
VL visual inference and multi-document QA. `V-025` stays `planned`.
`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights, generated
PDFs, PNGs, and WAVs are not committed.

## Review 3 — non-claims

This increment is the official Linux offline probe and a Dart
coordinator only. It does not claim official VL visual inference
(`vlLane=unprovisioned`, `vlVisualInferenceClaimed=false`). Sampled
I-frames with exact PTS do not claim complete motion coverage
(`fullMotionCoverageClaimed=false`). It does not mark V-025 complete
or passed. It does not rewrite frozen tests, including I-028, the
two I-036 `fts5Enabled == false` assertions, I-037, or 4.58 / 4.66 /
4.67 / 4.68 untouched-field snapshot tests. It does not invent an
RNNoise pack id, a new SCUNet Studio pack id, or CosyVoice3 /
OpenVoiceV2 pack ids. It does not open a paid API or auto-promote a
missing local model to a paid cloud job. Typography, XD v1.8, schema
v10, and I-004 attach are not started.
