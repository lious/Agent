# ADR 0414 — Phase 9 AI pipeline workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.05

## Context

Increments 9.01–9.04 delivered Web-safe contracts and desktop runners for
scene cuts, offline caption translation, AI→FFmpeg export compilation, and
cross-device job handoff. The default workbench needed honest entry points and
desktop IO delegates without breaking Web (zero `dart:io`).

## Decision

1. **Desktop IO** in `studio_media_cache_io`: `LocalProcessSceneCutDetector`
   and `LocalProcessCaptionTranslator` call the Phase 9 Python runners.
2. **Workbench UI**:
   - 动效 tab — scene-cut detect + split plan preview
   - 动态字幕 tab — local en→zh translation with protected-skip counts
   - 渲染队列 — `AiPipelineRenderCompiler` deterministic argv/filter preview
   - 设置中心 — cross-device handoff status (`NO_ELIGIBLE_PEER` / peer assign)
3. Web injects `UnavailableLocalSceneCutDetector` /
   `UnavailableLocalCaptionTranslator`; demo injects the real process ports.

## Consequences

- Weights stay outside git (`/workspace/models/`).
- No claim that multi-device network transport or CoreML/DirectML/NNAPI is
  verified on-device.
