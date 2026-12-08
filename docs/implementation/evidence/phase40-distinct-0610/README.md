# Evidence · ADR 0610 · counting v5 purge + honest recount

- recordedAt: 2026-12-08T11:48:47+08:00 (Asia/Shanghai)
- baselineTip: e3ee810c
- counting: v5
- revoked0609BarMet: true
- revokedClaim.covered: 13753
- revokedClaim.designed: 13763
- purgedWeak0609Files: 145
- purgedWeak0609Tests: 2729
- designedDistinctApprox: 11105
- linuxCoveredDistinctApprox: 8437
- linuxGapToFloor: 1563
- newRealProductTestsApprox: 71
- densityBarMet: false
- formalGatesMarked: false

## Stats

| Kind | Covered | Designed | Gap |
| --- | ---: | ---: | ---: |
| EXISTING | 7276 | 7286 | 10 |
| EXC | 1033 | 1033 | 0 |
| BEHAVIOR | 128 | 2786 | 2658 |

## Verified suites

- `packages/studio_color_hdr/test/commercial_distinct_v5_0610_behavior_linux_test.dart` (37)
- `packages/studio_interchange/test/commercial_distinct_v5_0610_behavior_linux_test.dart` (25)
- `packages/studio_audio_dsp/test/commercial_distinct_v5_0610_behavior_linux_test.dart` (8)
- `packages/studio_billing/test/commercial_distinct_v5_0610_behavior_linux_test.dart` (1)

All pass under `dart test` (PATH=/workspace/toolchains/flutter/bin).
