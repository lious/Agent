# s12d I-055 DEV LocaleBundle and accessibility actions v1 (Increment 3.82)

Status: official PLAN plus a DEV/interface implementation slice.
Base `a677fdfb99393d10efe9795dab1e4de6e16078ab` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes the I-055 product loop that s12d and the
I-055 work item already name: `LocaleCatalog` / `LocaleBundle`,
`FontResolver`, `EditorSemantics`, `AccessibilityActionMap`, and an
audit table. It composes the Increment I-025 `WorkbenchVisualAuditor`
and does not rewrite that frozen suite. This is not a pixel editor
widget API, not a VoiceOver/TalkBack qualification, and not a
real-device accessibility pass.

## E1 — scope and non-claims

t170u authorizes completing planned leftovers, including protocol
bindings the official plans already describe. This increment does not
invent an unrelated product surface or guess art-page widget methods.
It does not claim OS assistive-device, real-device, or store-release
acceptance, does not auto-translate without a selected model, and does
not mark I-055 complete. I-055 stays planned: language quality is not
advertised, and s12d still requires human screen-reader testing.
Counts stay 0/62/12/13. user_version stays 9. Increments 3.74–3.81
are not requalified. I-035 stays planned. V-020 stays unmet.

## E2 — DEV bindings

Official paths stay `packages/studio_editor_ui/lib/l10n/` and a DEV
suite under `test/accessibility/`. Label and focus fixtures only.

- `LocaleBundle` looks up stable `messageKey` plus typed args. It
  refuses concatenating already-translated fragments. English and
  Simplified Chinese are the first copy set. `ar` is an RTL fixture
  only, not a marketed language. Date and currency formatting must
  not mutate the source Q time or original fact. Caption locale is
  not the UI locale. A translation model is not invoked automatically.
- `FontResolver` records CJK / Hangul / emoji / RTL fallback. A
  missing glyph is reported, not silently ignored.
- `AccessibilityActionMap` exposes split, trim, save, and export
  through keyboard and a timeline list alternative. Pointer drag may
  exist but must not be the only path (`DRAG_ONLY_ACTION`).
- `EditorSemantics` / `SemanticNode` and `TimelineListAlternative`
  follow s12d: track / order / PTS, select, jump-in, precise in/out,
  nudge, track lock, layer numeric controls. Focus returns to the
  origin after cancel or complete. A late AI result must not steal
  focus.
- The audit table records, per locale and key action, that the label
  is not truncated, the action is keyboard-reachable, and confirm /
  cancel still fit at 200% type scale via `WorkbenchVisualAuditor`.

## E3 — deferred

integration_test / real-device screen-reader runs, marketed language
packs beyond en and zh-Hans, I-059 / I-061, art-page widget APIs, and
FilmCraft operator mappings remain out of this slice.
