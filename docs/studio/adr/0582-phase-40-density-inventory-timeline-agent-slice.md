# ADR 0582 · Phase 40 density inventory + timeline stress / multi-type / Agent dense slice (t418u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.16)
- Depends on: ADR 0581
- Prior tip: `1847304699d9ad9d88f0c8bb94bfdc704bc5e451`

## Context

Owner t418u (and t417u density bar): timeline edit coverage and Agent
conversation creation are far too shallow. Rule: **≥50 behavioral cases per
estimated person-day**. This ADR invents no Web encode and does not mark
I-010 / I-023 / 真机 / store / paid / XD formal complete.

## Decision

1. Publish `tools/3platform/phase40-density-inventory.json` with feature
   person-days, targets, current counts, and gaps.
2. Land first high-value slice:
   - `commercial_timeline_stress_linux_test.dart` — 250 ops + invariants
     (session_surface; no fake drag).
   - `commercial_timeline_multitype_linux_test.dart` — video/audio/image/prefab.
   - `commercial_timeline_ops_matrix_linux_test.dart` — parameterized core ops.
   - `commercial_agent_conversation_dense_test.dart` — ≥50 multi-turn
     apply/undo/redo/refuse writeback cases.
3. Ripple/roll/slip/slide remain inventoried against existing specialized
   suites; **not** duplicated or inflated this slice.
4. acceptancePolicy stays all false; plan-tap remains 8.

## Verified counts

| Suite | Result |
| --- | --- |
| commercial folder | **170/170 (+1 skipped)** |
| delta vs ADR 0581 | **+105** |
| web commercial combined | **14/14** (unchanged this tip) |
| estimated full directed + commercial | **488/488 (+1 skipped)** |

## Inventory gap (honest)

| Feature | PD | Target | After 0582 ≈ | Gap ≈ |
| --- | --- | --- | --- | --- |
| TL-core-edits | 3 | 150 | 64 | 86 |
| TL-ripple-roll-slip-slide | 4 | 200 | 16 | 184 |
| TL-media-types | 1 | 50 | 18 | 32 |
| AGENT-writeback | 3 | 150 | 73 | 77 |
| SHORTCUTS | 1 | 50 | 15 | 35 |
| XD unit | 2 | 100 | 21 | 79 |
| **Total** | **14** | **700** | **~207** | **~493** |

## Consequences

Density campaign continues in later ADRs. Launch checklist still red.
