# ADR 0421 — Hardware codec probe and adaptive encoder selection

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.01 / @音频

## Context

Export needed a deterministic way to prefer hardware encoders when FFmpeg
reports them, and to fall back to software encoders with an honest bilingual
reason when the probe, a previous encode failure, or a quality/alpha constraint
rules a backend out — without importing `dart:io` into
`packages/studio_interchange`.

## Decision

1. **`HardwareCodecPlanner`** (Web-safe Dart) parses FFmpeg `-encoders` /
   `-hwaccels` probe text into `HardwareCodecProbeResult`, then
   `plan()` / `planFromProbeText()` selects from a catalog covering
   VideoToolbox, NVENC, QSV, and VAAPI families plus software fallbacks
   (`libx264` and peers).
2. **Adaptive selection** walks a deterministic candidate chain, honors
   `failedEncoders`, and when falling back sets `usedFallback` with required
   `fallbackReasonZh` / `fallbackReasonEn`.
3. **E2E** `tools/local_render_ai/hw_codec_probe_e2e.sh` runs a real FFmpeg
   probe, attempts hardware encoders, records failures, plans a software
   fallback, and `ffprobe`-checks a short 1080p MP4.

## Consequences

- `packages/studio_interchange/lib/` stays zero `dart:io`.
- Real hardware GPU acceleration on macOS VideoToolbox, Windows NVENC/QSV,
  and Linux VAAPI/NVENC remains device-specific verification and is not
  claimed from this increment's box E2E.
