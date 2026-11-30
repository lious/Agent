# ADR 0280 — I-055 DEV LocaleBundle, semantics, and accessibility actions

Status: accepted Increment 3.82 plan plus DEV/interface implementation.
Base `a677fdfb99393d10efe9795dab1e4de6e16078ab` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s12d I-055 DEV LocaleBundle and accessibility actions v1](../studio/spec/s12d-i055-locale-accessibility-v1.md).

This increment officializes the already-named I-055 interfaces on
`packages/studio_editor_ui/lib/l10n/accessibility_actions.dart`: a
locale catalog, font fallback, semantic timeline list, keyboard
actions for split/trim/save/export, and an audit table. It reuses the
I-025 workbench visual-language auditor, uses fixtures only, and does
not claim real-device screen-reader acceptance or mark I-055 complete.
I-055 stays planned.
