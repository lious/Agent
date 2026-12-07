# ADR 0565 · Phase 40 full commercial coverage bar (t404u / t403u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.1)
- Matrix: `tools/3platform/phase40-commercial-coverage-matrix.json` (v2)
- Supersedes interpretation of: ADR 0562 as “spot-check sufficient”
- Does not supersede: ADR 0563 (CST-W1), ADR 0564 (first-run numbers)

## Context

Owner raised the bar after the first Phase 40 baseline: testing must cover **all** product features and **all** operation paths to commercial-launch specifications (t404u). Linux/Web/Android first; iOS/Windows/macOS via later public Actions only (t403u). ADR 0561 remains reserved for optional LockedCue bridge.

## Decision

1. Treat Phase 40 as a **full coverage program**: 114 phase panel surfaces + shell surfaces + named operation chains, tracked in the v2 matrix JSON.
2. Require L0 inventory + L2 chains on Linux; Web/Android maximal honest coverage without faking encode or emulator success.
3. First-pass 311/18/apk greens remain regression evidence, **not** commercial-complete certification.
4. Do not implement GH Actions workflows or a Web render executor in this increment.

## Consequences

Follow-on commits add commercial_* operation-path tests and refresh the run report. Official I-010/I-023/device/store acceptance stay unmarked.
