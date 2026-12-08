# phase40-distinct-0613 evidence

- ADR: `docs/studio/adr/0613-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0613*_linux_test.dart`
- Count: **473** `testWidgets`
- Command:

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
flutter test test/commercial/commercial_ui_interactive_0613_{1..13}_linux_test.dart
```

- Result: **All tests passed!** (+473)
- coveredInteractiveUi ≈ 985; interactiveUiGapToFloor ≈ 9015; densityBarMet=false
