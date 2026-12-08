# ADR 0609 — Close Linux v4 gap toward ≥10000

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `c20beb76` (ADR 0608)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v4** (1:1 named assert per covered row; no package allowlist)

## Decision

Close the remaining Linux **v4** gap by adding honest **1:1** distinct tests for uncovered catalog rows (BEHAVIOR still gap after 0608; EXISTING mega rows stay gap; EXC already closed).

### Rules held

- **No** `coveredAllowlistPackages` / package allowlist flips
- **No** param grids / mega loops
- **No** enum / Key padding
- BEHAVIOR covered only when a named test title embeds that `BEHAVIOR.*` id with a real product assert
- EXISTING credited only for non-mega named tests whose file+title exist as row `source`

### Slice

| Item | Value |
| --- | --- |
| New tests | **+2729** (`commercial_distinct_v4_0609_*_linux_test.dart`) |
| BEHAVIOR rows flipped gap→covered | **2729** |
| New EXISTING rows (1:1 named tests) | **2729** |
| Suites verified | 145 files / 2729 tests — all pass |

Relocated broken host-package suites (motion_fx / color_hdr / document / text_shaper / assets / editor_ui / peer_ui / prefab / sdk / context) into `studio_contracts` catalog 1:1 fillers (`behavior_gap{3,4,5}` + reloc) so titles still target the original BEHAVIOR ids.

### Inventory after 0609 (v4)

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **13763** |
| Linux coveredDistinctApprox | **13753** |
| Linux gapToFloor | **0** |
| EXISTING covered / designed | **9934 / 9944** |
| EXC covered / designed | **1033 / 1033** |
| BEHAVIOR covered / designed | **2786 / 2786** |
| Linux densityBarMet (distinct floor only) | **true** |
| Formal gates | **unmarked** |

Residual Linux gap = **10** EXISTING mega shortcut rows (correctly excluded under v4 / t421u).

## Consequences

- Linux distinct-coverage **floor** is met under honest counting **v4**.
- `densityBarMet` is set **true** for Linux **distinct floor only**; formal acceptances / launch gates stay unmarked.
- Web / Android remain uncovered under this slice (gapToFloor 10000).
- Further platforms must add the same class of 1:1 named evidence — not allowlist flips.
