# phase40-distinct-0617 evidence

- ADR: `docs/studio/adr/0617-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0617*_linux_test.dart` + helpers
- Count: **560** `testWidgets`
- Execution: **one file at a time** (avoid frontend_server OOM)

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0617_${i}_linux_test.dart
done
```

- Per-file: 1–14 = 40 each; **560/560 All tests passed**
- coveredInteractiveUi ≈ 3232; interactiveUiGapToFloor ≈ 6768; densityBarMet=false
- Surfaces: model-pack row/install/capability keys, collab chrome follows, drawer pack↔collab matrix, timeline 0617 media/clips, settings/export/clipboard/transport, hub drafts 0617-*, AI prompts under Unavailable stubs
- Logs: `run-01.txt` … `run-14.txt`
