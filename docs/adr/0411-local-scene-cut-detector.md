# ADR 0411 — Local open-source scene-cut detector

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.01 / @美术设计

## Context

Editors need automatic shot/scene boundaries to batch-split timelines without
shipping a cloud model or importing `dart:io` into `studio_nle_ops`.

## Decision

1. **Web-safe Dart contracts** (`SceneCutDetectRequest` / `Result` /
   `SceneCutPoint` / `SceneCutSplitPlanner` / `LocalSceneCutDetector`) accept
   detector JSON and emit a deterministic multi-segment split plan.
2. **`tools/local_scene/`** runs an offline HSV frame-diff detector
   (`engineId=studio.local_scene.hsv_framediff.v1`) against host-synthesized
   clips and prints `E2E OK` with ±200 ms cut tolerance.
3. No weights are vendored; fixtures stay under `/tmp`.

## Consequences

- `packages/studio_nle_ops/lib/` stays Web-safe (zero `dart:io`).
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
