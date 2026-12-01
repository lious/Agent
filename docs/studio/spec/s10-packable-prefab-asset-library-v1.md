# s10 packable prefab asset library v1 (Increment 4.92)

Status: official DEV/interface implementation slice for an original,
Flutter-packable starter prefab library and its Linux/Web preview
catalog. Base `dbc63c1a6f9bd0e0765568e304fe09db4998c7d1` was clean
before editing. ADR 0375.

This increment does not invent a new product surface, does not
rewrite FoundationApp into four-zone product UI, and does not claim
I-055, I-061, I-036, I-026, or V-026 complete.

## Sources

- [Workbench visual language constraints (12D)](../../addenda/workbench-visual-language-12d.md)
- [s1 workbench product-chrome component interface v1](s1-workbench-product-chrome-v1.md)
- [s8e Look / three-view preview](s8e-look-three-view-preview-v1.md)
- [Play visual vocabulary](play-visual-vocabulary-v1.md)
- ADR 0375

## Design language (inspiration only)

The catalog uses a professional high-contrast dark editing-bay
hierarchy: a persistent honesty strip, a compact filter toolbar, a
grid of obvious preview cards (filter LUT swatches, transition
diagrams, readable caption / lettering styles, sticker thumbnails),
and a detail pane. Chrome feedback is 120 ms and is zeroed under
12D reduced motion. Autoplay and flicker previews are not used.

This is an information-architecture choice only. No third-party
editor asset, icon, font, name, or brand mark is copied, imitated as
a mark, or scraped. All packed bytes are original procedural
outputs of `tools/prefab_assets/generate_prefab_assets.py`.

## Pack contents

Package: `packages/studio_prefab_assets` (`assets/prefab/`, declared
in that package's `pubspec.yaml` `flutter.assets`). License:
`CC0-1.0`. Rights: commercial and redistributable, origin
`original-procedural`, `thirdPartyCapture=false`.

| Lane | Count | Format | Notes |
| --- | --- | --- | --- |
| Filter LUTs | 5 | `.cube` 17×17×17 | Neutral, warm cinema, cool documentary, film high contrast, soft Japanese. Deterministic trilinear sampling. |
| Transitions | 6 | JSON parameter packs | Dissolve short/medium/long; incomingLuma crisp/soft/inverted. maskWipe / assetLuma / assetAlpha refused. |
| Stickers | 8 | SVG + 128² PNG | Original geometric marks (clapboard, star, pin, heart, spark, chevron, check, film frame) with safe-area / anchor metadata. |
| Caption / lettering styles | 7 | JSON layout presets | High-contrast, accessibility large, lower-third, soft shadow, title card, outline poster, readable bar. No embedded font. Safe-area checked. |
| Look example | 1 set × 4 views | SVG + PNG | Front/left/right/back geometric mannequin. Placeholder only. I-061 / V-026 unclaimed. |
| Play covers | 3 | SVG + PNG | Crew, mystery, story covers aligned with existing vocabulary, not a new PlayRecipe. |
| App visuals | 5 | SVG + PNG | Original wordmark, empty-state, and badges. |

The registry (`assets/prefab/manifest.json`) records id, type, path,
byte length, sha256, license, and rights for every packed file.

## Loaders and preview

`PrefabAssetLoader` resolves `assets/prefab/...` or
`packages/studio_prefab_assets/assets/prefab/...` through an
`AssetBundle` (zero `dart:io`). `CubeLut.parse` reads IRIDAS 3D
tables. `PrefabAssetBrowser` / `PrefabAssetLibraryPanel` is the
Linux/Web catalog. High-contrast I-055 paper/ink themes are not
overwritten.

## Non-claims

I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
I-055 and I-061 stay planned. V-026 stays unmet. I-036 / I-026 are
not completed. Counts stay 0/62/12/13. XD counts stay 0/8/1/1.
`user_version` stays 9.
