# ADR 0558 — Phase 38 homogeneous multi-input finisher-bake apply

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 38.02

## Context

Phase 37 rejected any multi-input + non-empty bake with
`EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED`. Live FFmpeg 7.1.5 can
concat mismatched geometry/audio and exit 0 while emitting the
first clip’s parameters. ADR 0557 added a Web-safe homogeneity
preflight. Increment 38.02 wires ffprobe + that preflight into
`FfmpegRenderExecutor.execute` so homogeneous concat may hang
Phase 36 bake graphs, while inhomogeneous inputs fail closed.

## Decision

1. When bake is non-empty and `inputs.length > 1`, probe each
   input with ffprobe, build `ExportMultiInputStreamFacts`, and
   run `ExportMultiInputBakePreflight`.
2. On preflight failure: clean stage output and throw
   `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` or
   `EXPORT_BAKE_MULTI_INPUT_PROBE_FAILED` (never succeed).
3. On preflight success: keep concat demuxer (single `-i`) and
   apply existing 37.01/37.04 bake argv + `-map` rules.
4. Do not auto scale/pad/resample. Empty bake multi-input concat
   unchanged. Single-input Phase 37 path unchanged.
5. E2E: `tools/local_render_ai/ffmpeg_multi_input_bake_e2e.sh`
   (mode `100755`, env `STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR`).

## Consequences

Independent verification on dest
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_media_cache packages/studio_interchange`:
  0 issues
- `dart test packages/studio_media_cache`: **96/96**
  (baseline 95; replaced blanket reject with homo success +
  mismatch reject)
- FFmpeg E2E OK: homogeneous none vs mild H.264 differ
  (`c859a657…` ≠ `5980777c…`); mismatch →
  `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` and no output file
- pytest guardrails: **44/44**
- LICENSE.core sha256 unchanged

No editor_ui change required (37.05 already binds bake into the
request). No teammate clones. I-023 / I-010 / I-060 / V-024 left
open.
