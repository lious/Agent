# Increment 4.70 evidence — V-025 Linux multimodal ingest probe

Timezone: Asia/Shanghai (UTC+8).

This directory records the official Linux offline multimodal ingest /
OCR / video-frame-ASR text-projection probe for already-planned
`V-025`. Fixtures were generated under `/tmp` during
`tools/spikes/multimodal/run_probe.py` and are not committed.

This is not a V-025 pass. Official VL visual inference is
unprovisioned and is not claimed. Sampled keyframes do not claim
complete motion coverage. `v025RemainingAcceptanceMet` is false.
`V-025` stays `planned`. Official remainingAcceptance is unchanged.

## Artifacts

- `contract.json` — increment contract and non-claims
- `probe-report.json` — objective metrics from the Linux probe
- `reviews.md` — three reviews (plan binding, acceptance gates,
  non-claims)

## Tools

- poppler-utils 25.03.0: `pdftotext`, `pdfinfo`, `pdftoppm`
- Debian `tesseract-ocr` 5.5.0 + `tesseract-ocr-eng`
- `ffmpeg` 7.1.5 and `espeak-ng`
- already-verified `whisper-base@1.0.0` via
  `/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run`
  (whisper.cpp 1.9.6, source
  `96ec4d9823e9d0211944172da35f9f29134af990`)

## Dart

`MultimodalIngestLinuxRunner` in `packages/studio_context`.
