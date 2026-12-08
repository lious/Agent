# ADR 0599 — Harder EXC families + grow real designed catalog (floor → 10000)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `2ce2f693` (ADR 0598)
- **Owner bars**: t421u (mutually distinct; no mega/param grids) + t422u (per-platform, not sum) + **t423u (per-platform floor 10000)**

## Decision

1. Cover remaining heavier EXC gaps with real constructors / temp dirs / in-memory fakes (archive, CAS, atomic storage, disk reservation, gain/caption/marker/snap/transform).
2. Grow **designedDistinctApprox** by mining production packages: full exception-code set, literal UI `Key()`s, product enum values, and named tests outside the prior allowlist — **only real code branches**.
3. Add a large Linux distinct batch mapped to new/existing uncovered IDs.
4. **t423u**: raise `floors` / `targetCases` from 5000 → **10000** per Linux/Web/Android. Recalculate gaps against 10000. `densityBarMet` stays **false**.
5. Do **not** pad with frame/id/param grids. If designed stayed ≪10000 after exhaustive mining we would say so — mining shows designed **exceeds** 10000.

## New suites (this ADR)

| Suite | Result |
| --- | --- |
| `commercial_distinct_archive_atomic_linux_test` | **10/10** |
| `commercial_distinct_archive_exc2_linux_test` | **pass** (ARCHIVE_*/disk/atomic) |
| `commercial_distinct_storage_policy_linux_test` | **7/7** |
| `commercial_distinct_cas_linux_test` | **5/5** |
| `commercial_distinct_transform_opacity_linux_test` | **10/10** |
| `commercial_distinct_gain_caption_linux_test` | **pass** |
| `commercial_distinct_marker_snap_linux_test` | **15/15** |
| `commercial_distinct_session_ops2_linux_test` | **20/20** |
| **New distinct tests** | **~96** |

## Inventory after 0599

| Metric | Value |
| --- | --- |
| Floor (each platform) | **10000** (t423u) |
| designedDistinctApprox | **~10870** (named + EXC + UIKEY + ENUM) |
| Linux coveredDistinctApprox | **~4184** (allowlist named + asserted EXC + byKey UIKEY) |
| Linux gapToFloor | **~5816** |
| exceptionCodes | **~678 / 1033** covered (still **~355** gap) |
| densityBarMet | **false** |

Designed ceiling **can** reach 10000 without grids (evidence: Keys≈1678 + enums≈2477 + EXC≈1033 + named≈5682). Linux **covered** still far below 10000.

## Consequences

Formal acceptances unmarked. Web encode track untouched. PROXY/PEER/AUDIO/IDENTITY/PLAN/FFMPEG EXC families remain for later heavier adapters.
