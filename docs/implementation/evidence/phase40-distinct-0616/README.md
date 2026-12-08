# phase40-distinct-0616 evidence

- ADR: `docs/studio/adr/0616-phase-40-visual-interactive-ui-t424u-t425u.md`
- New tests: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0616*_linux_test.dart` + helpers
- Count: **553** `testWidgets`
- Execution: **one file at a time** (avoid frontend_server OOM)

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0616_${i}_linux_test.dart
done
```

- Per-file: 1–13 = 40 each; 14 = 33; **553/553 All tests passed**
- coveredInteractiveUi ≈ 2672; interactiveUiGapToFloor ≈ 7328; densityBarMet=false
- Surfaces: richer mixer bus mute/solo + loudness presets, seeded drafts menus, marker toggle seeds, timeline/filmstrip/media 0616 ids, caption/AI under stubs, drawer/settings/hub/export/transport
- Logs: `run-01.txt` … `run-14.txt`
