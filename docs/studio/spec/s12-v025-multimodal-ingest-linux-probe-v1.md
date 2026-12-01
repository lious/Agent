# s12-v025-multimodal-ingest-linux-probe-v1

Increment 4.70 plan supplement for already-planned V-025. Timezone:
Asia/Shanghai (UTC+8). This is not a V-025 pass.

## Binding

- Task: `V-025` 「多模态摄取/OCR/VL文本投影验证」
- Probe: `tools/spikes/multimodal/run_probe.py`
- Acceptance command already named in work-items:
  `python tools/spikes/multimodal/run_probe.py --profile <FROZEN_PROFILE> --report artifacts/acceptance/V-025.json`
- Dart: `MultimodalIngestLinuxRunner` in `packages/studio_context`
- ADR: 0353
- Evidence: `docs/implementation/evidence/s12-v025-multimodal-ingest-linux-probe-v1/`

Official remainingAcceptance stays exactly:

「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

Official remainingScope stays and is only annotated:

「含文本/分页文件/OCR与视觉推断/视频抽帧ASR；不声称抽帧覆盖完整运动。」

## Local tools

- poppler-utils 25.03.0: `pdftotext`, `pdfinfo`, `pdftoppm`
- Debian `tesseract-ocr` 5.5.0 + `tesseract-ocr-eng`
- `ffmpeg` 7.1.5, `espeak-ng`
- `/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run`
  (whisper.cpp 1.9.6, source
  `96ec4d9823e9d0211944172da35f9f29134af990`) against installed
  `whisper-base@1.0.0` `ggml-base.bin`

The probe generates fixtures only under `/tmp`. `--report` writes only
that path and does not also write in-tree evidence.

## Objective probe

- Plain text fact `WILLOW-1188` with a character-span evidence ref
- Two-plus-one-page constructed PDF: `ALPHA-7259` on page 1 and
  `HARBOR-3302` on page 2, with poppler word bounding boxes
- Tesseract OCR of the rasterized third PDF page for `BRIDGE-4401`,
  with word bounding boxes
- `ffmpeg` I-frames with exact PTS from a short constructed clip;
  sampled keyframes do not claim complete motion coverage
- `whisper-base@1.0.0` ASR of spoken “Open the North Gate now!”
  with exact `ptsMs`
- Official VL visual-inference lane: `unprovisioned`, not claimed
- Dedupe: same `(contentHash, paramsHash)` executes at most one
  local parse; `sameHashSameParamsPaidParseCount <= 1` and is 0
  because no paid API is opened; `paidApiSpendUsd=0`
- Delete-after-ingest: `postDeleteHitCount=0`
- `networkRequestCount=0`
- Accuracy is constructed-fixture smoke and is reported honestly
- `v025RemainingAcceptanceMet` is false

v025RemainingAcceptanceMet is false because constructed fixtures plus local OCR / PDF / Whisper do not substitute for real-world VL visual inference and multi-document QA.

## Dart coordinator

`MultimodalIngestLinuxRunner` unit tests cover:

- valid / invalid evidence refs (`page`, `bbox`, `ptsMs`)
- same-hash / same-params execute-once and paid parse count 0
- post-delete `hitCount == 0`
- `vlVisualInferenceClaimed == false`
- `fullMotionCoverageClaimed == false`
- unmet V-025 is not auto-accepted (`V025_GATE_UNMET`)

Official I-028 tests and the two frozen I-036 `fts5Enabled == false`
assertions are not rewritten.

## Non-claims and hygiene

- Do not commit weights, generated PDFs, PNGs, or WAVs
- `LICENSE.core` stays untouched. `user_version` stays 9
- `V-025` remains `planned`. Official remainingAcceptance stays exact
- Frozen tests, including I-028, I-036, I-037, and 4.58 / 4.66 /
  4.67 / 4.68, are not rewritten
- Do not invent an RNNoise pack id, a SCUNet Studio pack id, or
  CosyVoice3 / OpenVoiceV2 pack ids
- Do not open a paid API or auto-promote a missing local model
