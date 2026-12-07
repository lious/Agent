# ADR 0557 — Phase 38 multi-input finisher-bake homogeneity preflight

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 38.01

## Context

Phase 37 applies finisher bake on single-input
`FfmpegRenderExecutor.execute`. Multi-input + non-empty bake was
hard-rejected with `EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED` because
FFmpeg concat demuxer can exit 0 on mismatched geometry/audio while
emitting the first clip’s parameters (live FFmpeg 7.1.5 probe).
Increment 38.01 adds a Web-safe preflight contract so 38.02 can
allow bake only when inputs are homogeneous.

## Decision

1. New module
   `packages/studio_interchange/lib/src/render/export_multi_input_bake/`
   with `ExportMultiInputStreamFacts`,
   `ExportMultiInputBakePreflight.plan`, and plan/issue types.
2. No-op (`ok=true`, `isNoOp=true`) when bake is empty or
   `inputCount <= 1`.
3. Fail closed with
   `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` when declared
   hasVideo/hasAudio or probed width/height/pixFmt /
   sampleRate/channels differ across inputs.
4. Fail closed with
   `EXPORT_BAKE_MULTI_INPUT_PROBE_FAILED` when required probe
   facts are missing or the fact list length mismatches.
5. Does not auto scale/pad/resample. Does not import `dart:io`.
   Does not modify `ai_pipeline_render_compiler`.

## Consequences

Independent verification on dest after this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`):

- `dart analyze packages/studio_interchange`: 0 issues
- `dart test packages/studio_interchange`: **472/472**
  (baseline 465 + 7)
- pytest guardrails: **44/44**
- LICENSE.core sha256 unchanged

Barrel append-only after `export_bake_apply`. Parent implements
38.02 next on dest; no teammate clones.
