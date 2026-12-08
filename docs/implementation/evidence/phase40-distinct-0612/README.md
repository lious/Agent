# phase40-distinct-0612 evidence

- ADR: `docs/studio/adr/0612-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0612*_linux_test.dart`
- Count: **355** `testWidgets`
- Command:

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
flutter test test/commercial/commercial_ui_interactive_0612_1_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_2_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_3_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_4_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_5_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_6_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_7_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_8_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_9_linux_test.dart \
  test/commercial/commercial_ui_interactive_0612_10_linux_test.dart
```

- Result: **All tests passed!** (+355)
- coveredInteractiveUi ≈ 512; interactiveUiGapToFloor ≈ 9488; densityBarMet=false
