# Evidence · ADR 0611 · t424u visual interactive UI

- recordedAt: 2026-12-08T11:58:32+08:00 (Asia/Shanghai)
- baselineTip: 2054307e
- counting: v5
- ownerSteer: t424u
- newInteractiveUiTestWidgets: 50
- linuxCoveredDistinctApprox: 8487
- linuxCoveredInteractiveUi: 157
- interactiveUiGapToFloor: 9843
- densityBarMet: false
- formalGatesMarked: false

## Classification of Linux covered rows

{
  "ui_package_noninteractive_or_mixed": 634,
  "interactive_ui": 157,
  "api_unit_existing": 5575,
  "session_api_no_widgets": 131,
  "api_exc": 1734,
  "api_behavior": 256
}

## Verified

```
flutter test \
  test/commercial/commercial_ui_interactive_0611_linux_test.dart \
  test/commercial/commercial_ui_interactive_0611_2_linux_test.dart
# 50/50 passed
```

## Assert style samples

- pump StudioDesktopShellApp (linuxDesktop) → workbench
- tap pro-tab / drawer-tab / settings-entry Keys
- type workbench-rail-search
- tap clip + ruler scrub
- assert session fields + find.byKey visibility
