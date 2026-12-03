# ADR 0403 — Phase 7 AI Runtime Workbench Assembly (7.04)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 7.04
- Baseline tip before this commit: post-7.03 `f98f798` (after ADR 0402 amend)

## Context

Increments 7.01–7.03 landed Whisper ASR, local vision tracking contracts /
Linux runners, and the Web-safe six-platform model runtime router. Creators
still needed those capabilities reachable from the default workbench and
settings center without inventing Web filesystem access or claiming
unverified device backends.

## Decision

1. **Desktop IO vision delegate** — `LocalProcessVisionTracker` in
   `packages/studio_media_cache` IO library calls
   `tools/local_vision/track_subject.py`, parses
   `studio.localVisionTrack.v1` JSON into `VisionTrackResult`. Weights stay
   under `/workspace/models/vision` (never git). Web injects
   `UnavailableLocalVisionTracker`.
2. **Workbench「本地视觉主体追踪」** — Motion / reframe panel button runs the
   tracker and feeds `AutoReframePlanner.planFromVisionTrack`, surfacing
   `performsModelInference`, `runnerId`, and `modelId` in the status note;
   successful crops enter undoable professional config.
3. **Settings「本地模型与跨端算力路由」** — Settings capability center hosts a
   card that maps `StudioPlatformUxProfile.kind` → `StudioPlatform`, runs
   `PlatformModelRouter` for ASR + visionTracking, toggles a simulated
   online desktop peer for `remotePeerOffload`, and previews
   `ModelCacheEvictionPlanner` LRU against the official catalog. No weight
   download; true-device CoreML / DirectML / NNAPI remain unverified.

## Honesty boundaries

- Web keeps zero `dart:io` in shared editor / motion / model_runtime cores.
- Catalog backends are a routing matrix, not a claim that converted runtimes
  shipped or were device-tested in this increment.
- Vision / ASR weights remain outside the repository.

## Consequences

Default Linux demo injects real local vision + Whisper delegates; Web keeps
unavailable delegates with honest copy. Widget coverage lives in
`phase7_ai_runtime_assembly_test.dart`.

## Verification (2026-12-03 Asia/Shanghai)

| Check | Result |
| --- | --- |
| `dart analyze` model_runtime + motion_fx + media_cache | **0 issues** |
| `flutter analyze` editor_ui + studio_demo + studio_web | **0 issues** |
| `dart test packages/studio_model_runtime` | **49/49** |
| `dart test packages/studio_motion_fx` | **90/90** |
| `phase7_ai_runtime_assembly_test.dart` | **3/3** |
| editor 定向 professional+motion+workbench+prefab | **190/190** |
| `apps/studio_demo/test` | **41/41** |
| `apps/studio_web/test` | **16/16** |
| Python stage guards (motion+5a+capability+prefab+hub+cast+chrome) | **46/46** |
| web debug → `/tmp/studio-web-build-7.04` | exit **0** |
| linux debug (`studio_demo`) | exit **0** |
| Web-safe cores `dart:io` imports | **0** (comments only) |
| `LICENSE.core` / SQLite v9 / 台账 0/62/12/13 / XD 0/8/1/1 | **unchanged** |
| Models / venv / build committed | **no** |
