# ADR 0379 — Original character three-views, expressions, scenes, and props

## Status

Accepted for Increment 4.96 (third of four visual-expansion slices:
character looks, expressions, play scenes, and prop tiles). Local
development started from the live tip of
`origin/feat/studio-foundation-20261125`,
`90014fef03343d5b45804d74f3bdc709d4d50eb5` (prefab library wired into
the hub), which is a descendant of the requested baseline
`0dc7b7501089f0e069c8d3ce09ddc71976909cba` (Increment 4.93 expanded
pack). Isolated replay onto tip `38cd58a` (which already occupied
Increment 4.95 / ADR 0378 for the four-zone workbench shell)
renumbered this increment to 4.96 / ADR 0379.

This increment expands the original, license-clean, Flutter-packable
starter prefab library with six original 2D character looks (the
existing traveler plus five new faces), expression portraits, ten 16:9
play/crew scene backgrounds, and sixteen prop tiles. It does not
rewrite FoundationApp, does not mark I-055, I-061, I-036, I-026, or
V-026 complete, does not open NeRF/3DGS, maskWipe, assetLuma,
assetAlpha, I-007, or voice cloning, and does not copy or scrape any
third-party editor's assets, icons, fonts, names, or brand marks.

The frozen Increment 4.93 Python contract pins
`manifest.increment == "4.93"` and `lookView == 4`. Those fields are
left unchanged so that contract stays green. This slice is recorded as
`castIncrement=4.96` / `castAdr=0379`. New character views are
registered as `characterLookView`, not additional `lookView` rows. The
191 previously packed asset digests are unchanged.

## Context

The 4.93 pack still had only one starter traveler three-view and no
play/crew scene backgrounds or clue/production props. Users asked to
fill this out next, in quantity and finish, as original 2D placeholders
aligned with `s8e-look-three-view-preview-v1`.

## Decision

1. Keep `packages/studio_prefab_assets`, `studio.prefab.registry.v1`,
   and AssetBundle loaders. Every new byte is produced by
   `tools/prefab_assets/generate_prefab_assets.py`. License remains
   `CC0-1.0`. Rights remain `commercial=true`,
   `redistributable=true`, `origin=original-procedural`,
   `thirdPartyCapture=false`.
2. Keep the frozen `example-traveler` four-face look.json and view
   bytes identical. Add five original characters (`mystery-detective`,
   `urban-director`, `ink-wanderer`, `orbital-engineer`,
   `campus-reporter`), each with front / left / right / back SVG +
   256×256 PNG, a proportion ruler, and layered wardrobe detail.
3. Add four expression portraits per character (`neutral`, `smile`,
   `surprised`, `focused`) as SVG + 128×128 PNG, including the
   traveler. Record outfit palettes, personality tags, and play-type
   tags in `looks/catalog.json`. Individual traveler `look.json` is
   not rewritten.
4. Add ten 16:9 scene backgrounds (SVG + 640×360 PNG) and sixteen
   transparent 256×256 prop tiles with safe-area marks and anchors.
5. `PrefabAssetBrowser` gains Looks / Scenes / Props lanes, a
   `CharacterLookPreview` (character / role / expression switcher,
   outfit swatches, honesty badge), 16:9 scene cards, and prop
   subcategory filters. Chrome motion stays 120 ms and becomes 0 under
   reduced motion. An applied I-055 paper/ink theme is not overwritten.
   Libraries never import `dart:io`.

## Non-claims and frozen leftovers

Official I-025 remainingAcceptance stays exactly:
恢复最后durable编辑；导出通过I-024。

I-055 and I-061 stay planned. V-026 is not claimed. I-036 and I-026
are not completed here. I-008 leftover remainingAcceptance is not
cleared. Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`user_version` stays 9. InversePatch kind stays `restoreSnapshot`.
`LICENSE.core` is not modified. FoundationApp is not rewritten.
Frozen tests, including `foundation_app_test.dart` and the Increment
2.22 / 3.82 / 4.30 / 4.93 suites, are not rewritten. These assets are
original 2D starter placeholders, not CharacterPack mutations, not
exact 3D reconstruction, and not a glTF / NeRF / 3DGS preview.

## Consequences

Linux/Web tests can load the expanded packed bytes through
`AssetBundle`, verify every digest, browse six character looks with
four official views and four expressions, and preview scene and prop
tiles without opening unfinished gates.
