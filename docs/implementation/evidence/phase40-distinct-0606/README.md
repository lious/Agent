# Evidence · ADR 0606 · accelerate covering designed gaps

- recordedAt: 2026-12-08 (Asia/Shanghai)
- baselineTip: 7d155bff
- designedDistinctApprox: 10109
- linuxCoveredDistinctApprox: 7855
- linuxGapToFloor: 2145
- newDistinctTestsApprox: 116
- existingGapsFlippedLinux: 1583
- unlockedAllowlistPackages: studio_motion_fx, studio_color_hdr, studio_interchange
- densityBarMet: false
- counting: v3
- verified: motion_fx 52/52, color_hdr 33/33, interchange 31/31

Suites:
- packages/studio_motion_fx/test/commercial_distinct_motion_fx_api_linux_test.dart
- packages/studio_color_hdr/test/commercial_distinct_color_hdr_api_linux_test.dart
- packages/studio_interchange/test/commercial_distinct_interchange_api_linux_test.dart
