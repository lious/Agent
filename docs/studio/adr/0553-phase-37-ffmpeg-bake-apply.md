# ADR 0553 — Phase 37 FFmpeg executor finisher-bake apply

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 37.02

## Context

Phase 37.01 (ADR 0552) added Web-safe
`RenderExecutionRequest.videoFilterComplex` /
`audioFilterComplex` and `ExportBakeApplyPlanner` argv
fragments. Local `FfmpegRenderExecutor.execute` still encoded
codec-only argv and ignored bake graphs, so the same H.264
preset could change the Phase 36 fingerprint while pixels stayed
unbaked. Increment 37.02 binds validated bake graphs into the
desktop IO executor only.

The work belongs in
`packages/studio_media_cache/lib/studio_media_cache_io.dart`
(desktop-only; already `dart:io`), plus
`test/ffmpeg_export_bake_apply_test.dart` and
`tools/local_render_ai/ffmpeg_export_bake_apply_e2e.sh`
(mode `100755`, unique env
`STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR`). Isolated replay copied
only those three blobs from clone
`ef414b2c769eed25a228a7fa0d4f50ae6e1ad8fa` onto dest tip
`34824b77c8624a7114c3cd315a049d8a26c3eb97` (ADR 0552 already
present); the clone's uncommitted 37.01 overlay was not copied
and the clone was left untouched. No ADR 0553 existed in the
clone. `ai_pipeline_render_compiler`, `freeze_hold`,
`timeline_filtergraph.dart`, editor_ui, LICENSE.core, frozen
tests, remainingAcceptance, SQLite `user_version`, and public
counts were left untouched. 37.03–37.05 were not started.

## Decision

1. `FfmpegRenderExecutor.execute` calls
   `ExportBakeApplyPlanner.planRequest(request)` before building
   argv. Failures map to
   `invalidExportBakeSpec` / `insufficientExportBakeSpec` (or
   the first issue), clean partial stage outputs, and do not
   mark success.
2. Empty / no-op bake does not attach `-filter_complex` and
   remains bit-compatible with pre-37 single-input H.264 encode.
3. Non-empty bake + `inputs.length > 1` fails closed with
   `EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED` (never silently drop
   bake and succeed). Single-input is the deliverable path:
   append `filterComplexArgv` and bake-aware `-map` args.
4. Consume Phase 36 baked graphs only; do not hand-write a
   second set of filter semantics in the executor.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_media_cache packages/studio_interchange`:
  0 issues
- `dart test packages/studio_media_cache`: **72/72**
  (baseline 65 + 7)
- FFmpeg E2E OK under unique
  `STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR` with `/usr/bin/ffmpeg`
  7.1.5
- Optional Python guardrails: **44/44**

Independently measured E2E locks (record actual dest probes;
do not invent full H.264 SHAs beyond what was measured):

- source raw SHA
  `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
- mild raw SHA
  `a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42`
- default chain (motion mild → colorhold_red → crop then black
  1s) raw SHA
  `c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44`,
  72 frames / 160×90 / 3.000 s
- Independently measured executor H.264 SHAs (FFmpeg 7.1.5):
  none/empty `2df4ea62e77d31a99b0f847b6dd88be8372773a336beebab841c16f8f00b1549`
  (bitwise equal); mild
  `57360519d0f2d956de41ac40e5bae57982eec7e1053f7095c0f0bfe3ef95ae94`;
  default chain
  `79465ad8fbe619980229c8ec3c3a68b37e14912cd117a324847373b3500af95f`
  (160×90 / 72 frames / 3.000 s); with vs without bake differ

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; SQLite `user_version` still 9; public 87-task counts
untouched. Teammate clone
`/workspace/studio-p37-ffmpeg-bake-apply` left at
`ef414b2c769eed25a228a7fa0d4f50ae6e1ad8fa` with its uncommitted
37.01 overlay unchanged. This commit writes only ADR 0553.
