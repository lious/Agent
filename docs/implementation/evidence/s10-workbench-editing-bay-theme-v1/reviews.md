# Increment 4.90 reviews — dark editing-bay theme

Base `dbc63c1a6f9bd0e0765568e304fe09db4998c7d1` (Increment 4.89).
ADR 0373. Protocol binding:
`docs/studio/spec/s1-workbench-editing-bay-theme-v1.md`.

## Scope landed

- New web-safe token / ThemeData layer:
  `packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`
- Shared chrome: honesty frames, panel icons, section titles, parameter
  rows, metric bars, 48 lu actions:
  `packages/studio_editor_ui/lib/workbench_editing_bay_components.dart`
- Admitted motion language (opacity / transform2d / gain keyframes;
  dissolve / incomingLuma transitions; reduced-motion-safe chrome
  feedback):
  `packages/studio_editor_ui/lib/workbench_motion_language.dart`
- The twelve Increment 4.72–4.89 editor panels are wrapped in
  `EditingBayTheme` with consistent leading icons. Existing Keys,
  titles, and honesty / simulated / code-layer copy are preserved.
  Official I-055 high-contrast (paper white / ink black / black
  primary / `#7A0000` error) is not overwritten.

## Verification

- `flutter analyze packages/studio_editor_ui`: No issues found.
  Log: `flutter-analyze-editor-ui.log`.
- Targeted `flutter test` in `packages/studio_editor_ui` (cwd of that
  package): **113 passed**, 0 failed.
  - New official cases: **17** (theme 9, components 3, motion language 5)
  - Stock regression: **96** (frozen 12D visual language 8, product
    chrome 6, semantic tree 6, frozen I-055 actions 7, plus the
    4.72–4.89 panel suites: model pack 7, transfer 6, AI actions 13,
    writeback 6, collab 2, paywall 3, cloud 3, compliance 3, loudness
    3, locale 5, HDR 4, 3D preview 4, hardware codec 6, QA/erase 4)
  - Log: `flutter-test-targeted.log`.
- Admitted keyframe / transition UI tests (`opacity_keyframe_ui_test`,
  `transform_keyframe_ui_test`, `luma_wipe_ui_test`, `dissolve_ui_test`)
  were executed and **skipped** (they require the native media adapter
  / real fixtures). Sources were not modified. Log:
  `flutter-test-admitted-motion.log`.
- `foundation_app_test.dart` was not rewritten. It was not re-run in
  this slice; any pre-existing independent `find.textContaining`
  failure is not used as a regression to patch.
- Web zero `dart:io`: no new `import 'dart:io'` in
  `packages/studio_editor_ui/lib`. New theme / component / motion
  libraries and the twelve panel libraries import none. Pre-existing
  imports remain only in the Linux FoundationApp barrel and
  `resource_preservation_panel.dart`. Log: `dart-io-check.log`.

## Red lines (unchanged)

- Public 87-task counts stay `0/62/12/13`. `fullTasksCompleted` stays 0.
- XD counts stay `0/8/1/1`.
- I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
- I-055 stays planned. I-061 stays planned. V-026 is not claimed.
- I-008 leftover remainingAcceptance (缺handles拒；关键帧边界连续；一次提案原子undo恢复hash) is not cleared.
- Frozen visual-language, chrome, I-055, and semantic-tree tests were not rewritten.
- `LICENSE.core` hash unchanged:
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
- SQLite `user_version` stays 9.
- No `build/` or model weights. InversePatch kind stays `restoreSnapshot`.
- FoundationApp is not rewritten into four-zone product chrome.
