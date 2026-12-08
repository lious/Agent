# phase40-distinct-0614 evidence

- ADR: `docs/studio/adr/0614-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0614*_linux_test.dart` + helpers
- Count: **590** `testWidgets`
- Execution: **one file at a time** (avoid frontend_server OOM)

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 15); do
  flutter test test/commercial/commercial_ui_interactive_0614_${i}_linux_test.dart
done
```

- Per-file: 1–14 = 40 each; 15 = 30; **590/590 All tests passed**
- coveredInteractiveUi ≈ 1575; interactiveUiGapToFloor ≈ 8425; densityBarMet=false
- Fixes during run: StudioDesktopRoute import (file 6); reclass mis-mounted queue→media/基础/混音/动态字幕/settings (files 10/11/12/15)
