# ADR 0562 · Phase 40.01 Commercial system-test program (Linux / Web / Android)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md`
- Baseline tip: `bbceeb69f37c4dce37f3fb74cfdd3f4a43448644`

## Context

Owner (t400u) required commercial-launch-grade systematic testing on Linux, Web, and Android, with explicit attention to cross-platform common issues. Prior phases delivered contract depth and directed workbench greens, not a named system-test program. ADR **0561** remains reserved for the optional caption LockedCue sample bridge (file not created); this program starts at **0562**.

## Decision

Adopt Phase 40 as a **test program**, not a feature grab-bag:

1. Re-run existing package / directed / web / pytest / debug-build gates once as regression baseline (no padding).
2. Maintain a shared CST matrix (import → edit → preview → export → reopen; captions; fail-closed export; errors; startup; bounds).
3. Treat Web `UnavailableRenderExecutor` as a **documented launch blocker** with automated evidence; do not implement a full Web encode executor in this phase.
4. Android: build harness APK; attempt emulator with time cap; nested-KVM failure → blocked, not pass.
5. Never mark I-010, I-023, 真机, paid-API, or store acceptance complete from cloud/emulator results.

## Consequences

Follow-on increments add evidence tests and platform reports (0563+). Product fixes only for evidenced in-scope defects. Out of scope: iOS, user Mac, Windows/macOS full system test, merge to main.
