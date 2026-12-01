# Multimodal ingest Linux spike (V-025)

Local, offline constructed-fixture probe for paged PDF extraction,
Tesseract OCR, ffmpeg keyframes with exact PTS, and official
`whisper-base@1.0.0` ASR. Fixtures are generated under `/tmp` and are
not committed.

This is not a V-025 pass. Official VL visual inference is unprovisioned
and is not claimed. Sampled keyframes do not claim complete motion
coverage.

- Probe: `tools/spikes/multimodal/run_probe.py --report /external/path.json`
- Dart: `MultimodalIngestLinuxRunner` in `packages/studio_context`
