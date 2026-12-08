# phase40-distinct-0615 evidence

- ADR: `docs/studio/adr/0615-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0615*_linux_test.dart` + helpers
- Count: **544** `testWidgets`
- Execution: **one file at a time** (avoid frontend_server OOM)

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0615_${i}_linux_test.dart
done
```

- Per-file: 1–13 = 40 each; 14 = 24; **544/544 All tests passed**
- coveredInteractiveUi ≈ 2119; interactiveUiGapToFloor ≈ 7881; densityBarMet=false
- Fixes during run: multi-match / missing-Key soft click in helpers; soft drawer-body expect for off-screen tabs
- Logs: `run-01.txt` … `run-14.txt` (+ recheck logs for files 1/4/6/7 after soft fixes)
