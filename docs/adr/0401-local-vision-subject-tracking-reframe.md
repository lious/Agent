# ADR 0401 — Local Vision Subject Tracking → Auto-Reframe (7.02)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 7.02
- Baseline tip before cherry-pick: `9d6625136bc5a05f12a6eb621eb1f93fe4995584`
- Source commit (teammate clone, unchanged): `afb42bba224d40b448d0696dc38ad10068af350b`

## Context

Phase 6.03 `AutoReframePlanner` already supported rule/path crops with
`performsModelInference: false`. Creators asked for a **real local open-source**
subject detector/tracker that emits a `MotionTrackPath` for 9:16 / 1:1 / 4:5
reframe, without commercial SDKs or cloud vision APIs.

## Decision

1. **Web-safe Dart contracts** in `packages/studio_motion_fx` (zero `dart:io` in
   `lib/`): `LocalVisionTracker`, `VisionTrackRequest` / `VisionTrackResult`,
   `UnavailableLocalVisionTracker`, deterministic JSON schema
   `studio.localVisionTrack.v1` → `MotionTrackPath`, plus
   `AutoReframePlanner.planFromVisionTrack` and honest
   `AutoReframeMetadata` (`performsModelInference` true only when YuNet/HOG
   contributed frames; rule/unavailable paths stay `false`). 6.03 APIs remain
   backward compatible.

2. **Linux runner** under `tools/local_vision/` (venv `/workspace/venv-vision`,
   OpenCV 4.14 headless): YuNet ONNX face detect + OpenCV HOG people detect +
   MOG2/salient motion + Kalman smoothing. Weights cached **outside git** at
   `/workspace/models/vision/face_detection_yunet_2023mar.onnx` (~232 KB,
   OpenCV Zoo, Apache-2.0, SHA-256
   `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4`).

3. **Replay**: cherry-picked teammate commit onto tip; 14 files byte-identical
   to source; source clone left clean at `afb42bb`.

## Measured E2E (Asia/Shanghai)

`tools/local_vision/run_e2e_verify.sh` (temps under `/tmp/studio_p7_vision_e2e`,
never committed):

- Synthetic clip: ffmpeg 1280×720 16:9, 2.5 s @ 25 fps, moving person-like
  silhouette L→R.
- Track: 63/63 frames; HOG hit on 34 frames + smoothed path; subject center x
  `0.2508 → 0.7496`; `runnerId=studio.local_vision.track_subject.v1`;
  `modelId=opencv/hog_default_people_detector`; `performsModelInference=true`.
- `AutoReframePlanner` crop x follow: 9:16 `0.092578 → 0.591446`, 1:1
  `0.000000 → 0.437500`, 4:5 `0.025781 → 0.524649`.

## Boundaries (honest)

- Web: no local vision process; use `UnavailableLocalVisionTracker`.
- Not a claim of universal AI subject segmentation / SAM / commercial
  rotoscoping; YuNet faces + HOG pedestrians + motion fallback only.
- True-device GPU / CoreML / NNAPI / DirectML routing is Increment **7.03**,
  not claimed here.
- No ONNX/video/`build/` artifacts in git; `lib/` stays Web-safe (tests may use
  `dart:io` to invoke the external runner).

## Verification (parent replay, Asia/Shanghai)

| Check | Result |
| --- | --- |
| Source clone HEAD / clean | `afb42bb` clean; unique parent `9b07840` |
| Replayed 14 files vs source | **byte-identical** |
| `dart analyze packages/studio_motion_fx` | **0 issues** |
| `dart test packages/studio_motion_fx` | **90/90** |
| `tools/local_vision/run_e2e_verify.sh` | **E2E OK** (temps under `/tmp`, worktree clean) |
| `flutter analyze` editor/demo/web | **0 issues** |
| Python guards (11 modules) | **46/46** (motion_fx guard scoped to `lib/` Web-safety; E2E test may use `dart:io`) |
| web/linux debug builds | exit **0** |
| Weights / videos / `build/` in git | **none** |
| `LICENSE.core` / SQLite v9 / 台账 0/62/12/13 / XD 0/8/1/1 | **unchanged** |
