# ADR 0563 · Phase 40.02 Web encode blocker evidence (CST-W1)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md`
- Depends on: ADR 0562

## Context

Commercial launch on Web cannot claim local queue export while `apps/studio_web/lib/main.dart` injects `UnavailableRenderExecutor`. Phase 40 must not implement a full Web render executor; it must **prove** the refuse path so the blocker cannot silently regress into a fake success.

## Decision

Add `apps/studio_web/test/commercial_render_executor_blocker_test.dart`:

1. `supportsLocalEncode == false` and `execute` throws `RenderExecutionException(RENDER_EXECUTOR_UNAVAILABLE)`.
2. Host `lib/main.dart` still contains `UnavailableRenderExecutor()` and does not wire `FfmpegRenderExecutor`.

## Consequences

Web test count increases by 2. Launch checklist keeps CST-W1 open as a product gap. No `dart:io` added under `apps/studio_web/lib/`.
