# ADR 0408 — Phase 8 AI Workbench Assembly (8.05)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 8.05
- Baseline tip before this commit: post-8.04 `0e6ce7e`

## Context

Increments 8.01–8.04 landed portrait matting, RNNoise voice enhance, model
download/offload contracts, and caption AI post-processing. Creators need
those capabilities reachable from the default workbench and settings center
without inventing Web filesystem access.

## Decision

1. Desktop IO delegates `LocalProcessPortraitMatter` and
   `LocalProcessVoiceEnhancer` in `studio_media_cache` IO library; Web injects
   unavailable ports.
2. Workbench panels: matting modes + run, voice presets + run, caption AI
   post-process preview with protected-cue counts.
3. Settings card surfaces 8.03 `ModelDownloadPlanner` chunk plans and
   `RemoteOffloadSessionCoordinator` peer lease status (protocol only).

## Honesty boundaries

Linux box E2E for 8.01/8.02 remains the proven inference path. True-device
backends, store packaging, and multi-device network transport stay unverified.

## Consequences

Widget coverage lives in `phase8_ai_workbench_assembly_test.dart`.

## Verification (2026-12-03 Asia/Shanghai)

| Check | Result |
| --- | --- |
| dart/flutter analyze (doc/model/motion/audio/media + editor/demo/web) | **0 issues** |
| `studio_document` (8.04) | **625/625** |
| editor 定向 professional+motion+workbench+prefab | **193/193** |
| `phase8_ai_workbench_assembly_test.dart` | **3/3** |
| `apps/studio_demo/test` | **41/41** |
| `apps/studio_web/test` | **16/16** |
| Python guards | **46/46** |
| web debug → `/tmp/studio-web-build-8.05` | exit **0** |
| linux debug (`studio_demo`) | exit **0** |
| Red lines / no weights in git | **unchanged** |
