# ADR 0419 — Phase 10 workflow workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 10.05

## Context

Increments 10.01–10.04 delivered Web-safe contracts for idle background media
scheduling, beat-sync cut planning, project archive/migration, and social
delivery matrix + preflight. The default workbench needed honest entry points
without introducing `dart:io` on Web.

## Decision

1. **Timeline dock** — `BackgroundIdleSchedulerStatusBar` next to the smart
   prerender bar; demo play/idle toggle drives `BackgroundMediaJobScheduler` +
   `IdleThrottlePolicy` and surfaces pending/running counts with reason codes.
2. **混音 tab** — `BeatSyncCutPlanner` strong-beat / measure / every-beat preview
   with recommended transitions on a deterministic 120 BPM grid.
3. **渲染队列** — `BatchDeliveryMatrixPlanner` + `DeliveryPreflightChecker` for
   YouTube 16:9 / TikTok 9:16 / Bilibili 60fps matrix with blocking/warning list.
4. **渲染队列 + 工程互通** — `ProjectArchivePlanner` + `ProjectArchiveVerifier`
   for `fullMaster` / `trimmedWithHandles`, POSIX remaps, and SHA-256 pass state.

## Consequences

- Default export stays Web-safe (zero `dart:io` in new workbench paths).
- No claim that real FFmpeg packing, network handoff, or platform certification
  APIs were executed from the workbench chrome itself.
