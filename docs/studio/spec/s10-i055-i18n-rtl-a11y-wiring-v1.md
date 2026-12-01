# S10 I-055 i18n, RTL, and accessibility wiring (Increment 4.84)

This supplement binds a web-safe localization catalog, RTL direction
policy, live-region announcements, and keyboard-only shortcuts to the
editor UI. Official I-055 stays `planned`. SQLite `user_version`
stays 9. Frozen Increment 3.82 LocaleBundle / AccessibilityActionMap
and Increment 4.30 SemanticTree sources and tests are not rewritten.
`ReleaseQualifier.startI055()` is not called.

## Catalog and formatting

Locales: `en`, `zh-Hans`, `ja`, `es`, `ar`. `MessageCatalog` holds 36 keys
in parity across all five locales. Lookup order is the selected
locale, then English, then `MESSAGE_KEY_MISSING`. The resolver never
returns the raw key (`RAW_KEY_LEAKAGE`). Placeholders follow an
ICU-like subset: `{name}`, `{value, number}`, `{position, duration}`.
Number and duration formatting is locale-aware (Spanish uses
`.` thousands and `,` decimals; Arabic uses Eastern Arabic numerals).
Duration formatting is display-only and does not mutate the source
millisecond fact.

This catalog is independent of LocaleBundle, which continues to throw
`UNKNOWN_MESSAGE_KEY` with no English fallback.

## RTL and timeline invariants

Chrome direction follows Arabic or a manual QA `forceRtlPreview`
toggle (`TextDirection.rtl`). The timeline time axis stays LTR and
`playbackProgressesForward` remains true, so playback time still
advances unambiguously while chrome mirrors.

## Accessibility and keyboard

`reduceMotion` and `highContrast` default to off. Text scale is
clamped to 1.0–2.0 with stops at 1.0, 1.5, and 2.0. Live regions
announce play/pause, export status, and errors. Shortcuts (scoped
inside the panel, not globally on MaterialApp):

- Space: play / pause
- Ctrl+Z: undo
- Ctrl+Shift+Z: redo
- F6: focus panels
- Ctrl+Shift+L: cycle locale
- Ctrl+Shift+H: toggle high contrast

## UI

`LocaleAccessibilityPanel` exposes the locale selector, RTL
indicator and preview toggle, high-contrast and reduce-motion
switches, text-scale stops, a shortcut cheat-sheet, and the honesty
badge “code-layer i18n/a11y / I-055 remains planned”. It is wired
into FoundationApp and WebStudioApp. `i055Claimed`,
`marketedLanguageQualityClaimed`, and `realScreenReaderQualified`
stay false.
