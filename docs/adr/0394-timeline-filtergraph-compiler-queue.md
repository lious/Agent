# ADR 0394 — Timeline Filtergraph Compiler + Render Queue (6.07–6.08)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.07–6.08

## Context

Increment 5.10 wired `RenderQueueManager` to a real local `FfmpegRenderExecutor`, but
multi-clip dissolves, constant-rate retiming, LUT/`eq`, gain/fade, and subtitle burn-in
still needed a deterministic `filter_complex` compiler. Parallel Phase 6 streams own
`studio_audio_dsp` / `studio_document` / `studio_interchange` / `studio_motion_fx` /
`studio_prefab_assets`, so this slice stays inside `packages/studio_media_cache` (+ demo
host / ADR) with zero `dart:io` in the Web-safe compiler library.

## Decision

1. **6.07** Add pure Dart `TimelineFiltergraphCompiler` (`timeline_filtergraph.dart`):
   trim/`setpts`, `xfade=transition=fade`, `acrossfade`, `atempo` chains for arbitrary
   positive rates, `lut3d`/`eq`, volume + `afade`, optional `subtitles` + `loudnorm`
   parameter hooks, deterministic `argv` + `CacheFingerprint` payload, and an honest
   `FiltergraphCoverageReport` that lists compiled vs unsupported operators.
2. **6.08** Extend desktop `FfmpegRenderExecutor.executePlan` to run compiled plans,
   consult `SmartRenderCache`, capture stderr excerpts on failure/cancel, and delete
   unfinished `.stage.*` outputs. Web continues to use `UnavailableRenderExecutor`.
3. Keep `studio_interchange` contracts untouched; filtergraph results wrap
   `RenderExecutionResult` locally as `FiltergraphExecutionResult`.

## Consequences

- Desktop hosts can encode multi-clip dissolve timelines with cache reuse.
- Unsupported operators (speed curves, AI masks, nested sequences, …) are never implied
  burned-in.
- Real FFmpeg/`ffprobe` integration tests generate two short fixtures, encode dissolve +
  gain/fade, verify duration, cache hit, stderr capture, and stage cleanup.

## Verification (local, Asia/Shanghai)

- `dart analyze packages/studio_media_cache`: No issues found
- `dart test packages/studio_media_cache`: all green (incl. argv goldens + real multi-clip dissolve FFmpeg/`ffprobe`, cache hit, stderr + stage cleanup)
- `flutter analyze packages/studio_editor_ui apps/studio_demo apps/studio_web`: 0 issues
- `apps/studio_demo` / `apps/studio_web` flutter tests: pass
- Python guards: Ran 46 tests — OK
- `flutter build web --debug --output /tmp/studio-web-build-6.08`: exit 0
- `apps/studio_demo` `flutter build linux --debug`: exit 0
- Redlines: `LICENSE.core` sha256 unchanged; SQLite `user_version = 9`; ledger `0/62/12/13`; XD `0/8/1/1`; frozen tests untouched
- Parallel packages untouched: `studio_audio_dsp`, `studio_document`, `studio_interchange`, `studio_motion_fx`, `studio_prefab_assets`
