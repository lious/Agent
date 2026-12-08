# Evidence · ADR 0609 · close Linux v4 gap toward ≥10000

- recordedAt: 2026-12-08T11:41:19+08:00 (Asia/Shanghai)
- baselineTip: c20beb76
- counting: v4
- designedDistinctApprox: 13763
- linuxCoveredDistinctApprox: 13753
- linuxGapToFloor: 0
- newDistinctTestsApprox: 2729
- flippedBehaviorRows: 2729
- newExistingRows: 2729
- densityBarMet: true (linux distinct floor only)
- formalGatesMarked: false

## Stats

| Kind | Covered | Designed | Gap |
| --- | ---: | ---: | ---: |
| EXISTING | 9934 | 9944 | 10 |
| EXC | 1033 | 1033 | 0 |
| BEHAVIOR | 2786 | 2786 | 0 |

## Verified suites

- `packages/*/test/commercial_distinct_v4_0609_*_linux_test.dart` — **145** files, **2729** tests, all pass (`dart test`, PATH=/workspace/toolchains/flutter/bin)
- Matching: every remaining BEHAVIOR gap id appears in exactly one 0609 test title (1:1)
- No allowlist flips; no param grids; no enum/Key padding

## Residual gap

10 EXISTING mega `commercial_platform_shortcuts_mega*` rows remain `gap` (correct under v4).
