# ADR 0555 — Phase 37 export bake `-map` honesty and coverage

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 37.04

## Context

Phase 37.02 (ADR 0553) hung validated `-filter_complex` argv for
single-input `FfmpegRenderExecutor.execute`, but map selection and
coverage notes were incomplete: dual A/V bake, audio-track absence,
audioOnly ignore honesty, and intermediate `ap_out`/`dn_out` pads
could still encode dishonestly. Increment 37.04 clarifies terminal
`-map` rules and fail-closed honesty checks on the desktop IO
executor only.

The work belongs in
`packages/studio_media_cache/lib/studio_media_cache_io.dart`
(desktop-only; already `dart:io`), plus
`test/ffmpeg_av_bake_map_test.dart` and
`tools/local_render_ai/ffmpeg_av_bake_map_e2e.sh`
(mode `100755`, unique env
`STUDIO_P37_AV_BAKE_MAP_E2E_DIR`). Isolated replay copied only
those three committed blobs from clone
`5ea58160a402e4526bc25976a52b0ebcaf4bc82e` (unique parent
`59be24326d7480ed2b6dfcbb3756a1c944e5bf4b`) onto dest tip
`d2bda8fbc0fe66dff5a6f9c96f09a246e1a052fc` (ADR 0552–0554 already
present). The clone's uncommitted 37.01 interchange overlay and
uncommitted 37.02 test/e2e files were not copied; the clone was
left untouched. The `studio_media_cache_io.dart` blob is the
37.02+37.04 dest-overlay result (dest tip `io.dart` still matched
`178a51fa` before copy). No ADR 0555 existed in the clone.
`timeline_filtergraph.dart`, `ai_pipeline_render_compiler`,
`freeze_hold`, editor_ui, interchange sources, LICENSE.core,
frozen tests, remainingAcceptance, SQLite `user_version`, and
public counts were left untouched. 37.05 was not started. 音频
T-1 / I-023 was left open.

## Decision

1. Video-only bake: `-map [vout]`; when the source has audio,
   also `-map 0:a:0?` (`mappedVideoTerminalVout` /
   `mappedPassthroughAudio`). Missing audio track notes
   `sourceMissingAudioTrack` (no invented `[aout]`).
2. Audio-only bake: `-map [aout]` + `-map 0:v:0?`
   (`mappedAudioTerminalAout` / `mappedPassthroughVideo`).
3. Dual graphs in one encode: both `-map [vout]` and
   `-map [aout]`.
4. `ExportPreset.isAudioOnly` consumes planner coverage note
   `audioOnlyIgnoredVideoFilterComplex`; illegal video graphs
   still fail earlier via `invalidExportBakeSpec` /
   `insufficientExportBakeSpec`.
5. Audio bake with source `hasAudio=false` →
   `EXPORT_BAKE_AUDIO_TRACK_MISSING`, partial stage cleaned.
6. Non-no-op bake that does not hang `-filter_complex` or is
   missing a required terminal `-map` →
   `EXPORT_BAKE_ARGV_DISHONEST` (never mark success).
7. `executePlan` honesty: if `filter_complex` defines `[vout]` /
   `[aout]`, argv must already `-map` them; `ap_out`+`dn_out`
   without `[aout]` → `insufficientExportBakeSpec`, argv not
   rewritten.
8. Coverage notes are written into
   `RenderExecutionResult.encoderNote`.
9. 37.02 fail-closed preserved: empty graph does not attach
   `-filter_complex`; illegal graphs fail and clean; multi-input
   + non-empty bake → `EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED`;
   never silently drop bake and succeed.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_media_cache packages/studio_interchange`:
  0 issues
- `dart test packages/studio_media_cache`: **95/95** expected
  (dest after 37.03 was 85 = 65+7+13; +10 av-map tests)
- FFmpeg E2E OK under unique
  `STUDIO_P37_AV_BAKE_MAP_E2E_DIR` with `/usr/bin/ffmpeg`
  7.1.5
- Optional Python guardrails: **44/44**

Independently measured E2E locks (record actual dest probes):

- default video chain raw SHA
  `c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44`
  (72 frames / 160×90 / 3.000 s)
- official 3s board WAV
  `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`
- `dynaudnorm_mild` → `apad_1s` WAV
  `76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed`
- H.264 (FFmpeg 7.1.5; with vs without bake differ):
  none `2df4ea62e77d31a99b0f847b6dd88be8372773a336beebab841c16f8f00b1549`;
  mild `57360519d0f2d956de41ac40e5bae57982eec7e1053f7095c0f0bfe3ef95ae94`;
  chain `79465ad8fbe619980229c8ec3c3a68b37e14912cd117a324847373b3500af95f`;
  dual `b907884353f5d4a7d68810afeae33b12c9b64b2a62af5c9f49998fce1e68f333`

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; SQLite `user_version` still 9; public 87-task counts
untouched. Teammate clone
`/workspace/studio-p37-av-bake-map` left at
`5ea58160a402e4526bc25976a52b0ebcaf4bc82e` with its uncommitted
37.01 + 37.02 overlays unchanged. This commit writes ADR 0555
plus the three replayed blobs only.
