# ADR 0353 — Official Linux multimodal ingest / OCR / video-frame-ASR probe for V-025

## Status

Accepted for Increment 4.70. Owner grant t170u / t189u / t190u / t199u
authorizes continuing official work one already-planned item at a
time. This increment officializes the already-planned Linux offline
multimodal ingest / OCR / video-frame-ASR text-projection path and a
V-025 objective probe. It does not invent a V-025 pass, official VL
visual-inference quality, or complete motion coverage from sampled
keyframes. RNNoise has no pack id and one is not invented. A new
SCUNet Studio pack id is not invented. CosyVoice3 / OpenVoiceV2 do
not get a new invented Studio pack id. Typography, XD v1.8, schema
v10, and I-004 attach are not started.

## Context

V-025 is already planned in `docs/studio/tasks/work-items.md` as
「多模态摄取/OCR/VL文本投影验证」. The planned probe path is
`tools/spikes/multimodal/run_probe.py`. Official remainingAcceptance
is:

「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

Official remainingScope is:

「含文本/分页文件/OCR与视觉推断/视频抽帧ASR；不声称抽帧覆盖完整运动。」

I-028 consumes V-025 and already has a first slice in
`packages/studio_context`. This increment adds a Linux coordinator in
that package and does not rewrite frozen I-028 / I-036 / I-037 tests.

## Decision

1. Official probe is `tools/spikes/multimodal/run_probe.py`. It accepts
   `--report /external/path.json` and does not also write in-tree
   evidence. Constructed fixtures are generated under `/tmp` and are
   not committed.
2. Real local tools on this host, with no paid API:
   - poppler-utils (`pdftotext` / `pdfinfo` / `pdftoppm`) for paged
     PDF text with exact page numbers and word bounding boxes
   - official Debian `tesseract-ocr` 5.5.0 for raster-page OCR plus
     word bounding boxes
   - `ffmpeg` I-frame extraction with exact PTS, plus already-verified
     `whisper-base@1.0.0` via `studio-whisper-run` for ASR segments
     with exact PTS
3. Official VL visual inference stays unprovisioned and is not
   claimed. Sampled keyframes do not claim complete motion coverage.
4. Dart `MultimodalIngestLinuxRunner` in `packages/studio_context`
   validates evidence refs, enforces same-hash / same-params parse
   execute-once with paid parse count 0, and drops facts to zero hits
   after source deletion. Unmet V-025 is not auto-accepted
   (`V025_GATE_UNMET`).
5. `V-025` stays `planned`. `v025RemainingAcceptanceMet` is false.
   Official remainingAcceptance is not rewritten. 87-task counts stay
   0 complete / 62 partial / 12 planned / 13 blocked.
6. `LICENSE.core` stays untouched. `user_version` stays 9. Frozen
   tests are not rewritten. Weights and generated media are not
   committed.

## Consequences

A Linux constructed-fixture smoke is now evidence for the planned
V-025 path. It is not a substitute for real-world VL visual
inference, multi-document QA, or a device-side ANALYSIS profile run.
I-028 remains partial; V-025 remains planned.
