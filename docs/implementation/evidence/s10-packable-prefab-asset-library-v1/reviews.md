# Increment 4.92 reviews — packable original starter prefab library

Base `dbc63c1a6f9bd0e0765568e304fe09db4998c7d1`.
ADR 0375. Protocol binding:
`docs/studio/spec/s10-packable-prefab-asset-library-v1.md`.

## Scope landed

- New Flutter package `packages/studio_prefab_assets` with packable
  assets under `assets/prefab/`, a SHA-256 registry, a deterministic
  `.cube` LUT parser, transition / caption / look pack parsers, and
  an `AssetBundle` loader (zero `dart:io`).
- Original procedural starter pack (CC0-1.0, commercial allowed,
  `thirdPartyCapture=false`):
  - 5 × 17³ `.cube` LUTs
  - 6 admitted transition presets (dissolve + incomingLuma only)
  - 8 SVG stickers + PNG thumbnails
  - 7 caption / lettering style presets (no embedded font)
  - 1 starter three-view look (front/left/right/back placeholders)
  - 3 play-template covers
  - 5 app marks / empty-state / badges
- High-contrast dark-bay catalog (`PrefabAssetBrowser` and
  `PrefabAssetLibraryPanel`) with filter chips, visual preview cards
  (LUT swatches, original transition diagrams, lettering previews,
  thumbnails), and a license/digest detail pane. Chrome motion is
  120 ms and zero under 12D reduced motion. I-055 high-contrast
  paper/ink themes are not overwritten. User-facing copy does not
  use any third-party editor name, icon, font, or brand.

## Verification

- `flutter analyze packages/studio_prefab_assets packages/studio_editor_ui`:
  No issues found. Log: `flutter-analyze.log`.
- `flutter test` in `packages/studio_prefab_assets`: **18 passed**,
  0 failed. Log: `flutter-test-prefab.log`.
  - LUT parser / goldens: 5
  - Registry integrity / signatures: 3
  - Transition, caption, look contracts: 3
  - dart:io absence / AssetBundle load: 1
  - Catalog widget tests (honesty, LUT detail, high-contrast, filter,
    preview cards, reduced motion): 6
- Targeted `flutter test` in `packages/studio_editor_ui`: **29 passed**,
  0 failed. Log: `flutter-test-editor-targeted.log`.
  - New official cases: **2** (library panel)
  - Stock regression: **27** (frozen 12D visual language 8, product
    chrome 6, semantic tree 6, frozen I-055 actions 7)
- Python contract tests: **4 passed**. Log: `python-contract.log`.
- Registry sha256 matches unique files: 63/63. Inventory:
  `asset-sha256-inventory.tsv`, `asset-summary.txt`.
- Web zero `dart:io`: no `import 'dart:io'` in
  `packages/studio_prefab_assets/lib` or
  `packages/studio_editor_ui/lib/prefab_asset_library_panel.dart`.
  Log: `dart-io-check.log`.
- `foundation_app_test.dart` was not rewritten and was not used as a
  regression to patch.

Official new counts: document 2 / SDK 12 / UI 8. Python contract 4.

## Red lines (unchanged)

- Public 87-task counts stay `0/62/12/13`. `fullTasksCompleted` stays 0.
- XD counts stay `0/8/1/1`.
- I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
- I-055 stays planned. I-061 stays planned. V-026 is not claimed.
- I-036 / I-026 are not marked complete. I-008 leftover
  remainingAcceptance (缺handles拒；关键帧边界连续；一次提案原子undo恢复hash)
  is not cleared.
- Frozen visual-language, chrome, I-055, and semantic-tree tests were
  not rewritten.
- `LICENSE.core` hash unchanged:
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
- SQLite `user_version` stays 9.
- No `build/` or model weights. InversePatch kind stays `restoreSnapshot`.
- FoundationApp is not rewritten into four-zone product chrome.
- No Jianying / CapCut / 剪映 assets, icons, fonts, names, or brand
  marks are present in packed files or new libraries.
