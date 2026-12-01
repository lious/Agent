# ADR 0376 — Prefab asset library expansion (quantity and finish)

## Status

Accepted for Increment 4.93 (first of four visual-expansion slices:
quantity and finish of the packable prefab library). This local slice
is based on `37744f91c0b45f6474200c3a786a034677318e47` (Increment 4.92
starter library), because `packages/studio_prefab_assets` is not yet
on `origin/feat/studio-foundation-20261125` (tip `c52fa6d`, Increment
4.90). Renumber on merge if the live tip has already used 4.93 / 0376.

This increment expands the original, license-clean, Flutter-packable
starter prefab library in quantity and visual finish, and upgrades the
Web/desktop catalog with subcategory / tag filters, keyword search,
counts, and richer previews. It does not rewrite FoundationApp into a
four-zone product UI, does not mark I-055, I-061, I-036, I-026, or
V-026 complete, does not open NeRF/3DGS, maskWipe, assetLuma,
assetAlpha, I-007, paid APIs, or model-weight downloads, and does not
copy or scrape any third-party editor's assets, icons, fonts, names,
or brand marks. Design language is limited to a generic professional
dark-bay NLE information hierarchy.

## Context

The 4.92 starter pack (5 LUTs, 8 stickers, 7 caption styles, 6
transition presets, 3 covers, 5 app marks, one traveler three-view)
was reviewed as too thin. This slice fills out the already-admitted
categories rather than inventing new product surfaces or effects.

## Decision

1. Keep the `packages/studio_prefab_assets` registry, AssetBundle
   loaders, and `studio.prefab.registry.v1` schema. Every new byte is
   still produced by `tools/prefab_assets/generate_prefab_assets.py`.
   License remains `CC0-1.0`. Rights remain `commercial=true`,
   `redistributable=true`, `origin=original-procedural`,
   `thirdPartyCapture=false`.
2. Expand packed originals to 24 17×17×17 `.cube` LUTs (eight style
   subcategories with distinct grade math and swatch cards), 32
   layered SVG + 256×256 PNG stickers, 24 caption / lettering styles,
   18 dissolve / incomingLuma-only transition presets, 12 16:9 play
   covers, and 12 app marks / empty states / badges. The
   `example-traveler` four-face placeholder is kept complete and
   unclaimed.
3. Caption style JSON gains backward-compatible finish fields
   (subcategory, tags, highlight plate, gradient, inner outline, glow,
   tracking, leading, corner radius, padding) without embedding a font
   file or admitting refused timeline style fields. Every style still
   satisfies a 4.5:1 contrast floor and the existing safe-area contract.
4. Transition presets remain limited to already-admitted `dissolve`
   and `incomingLuma` (lumaWipe@1.0.0, `maskMode=incomingLuma`).
   `maskWipe` / `assetLuma` / `assetAlpha` stay refused.
5. `PrefabAssetBrowser` adds keyword search, subcategory chips, packed
   / visible counts, and a license badge. LUT cards show a before /
   after grey ramp plus skin / sky / foliage / primary chips;
   transitions show duration / rhythm ticks; captions render outline,
   plate, and glow; stickers and covers use their packed rasters.
   Chrome motion stays 120 ms and becomes 0 under reduced motion. An
   applied I-055 high-contrast paper/ink theme is not overwritten.

## Non-claims and frozen leftovers

Official I-025 remainingAcceptance stays exactly:
恢复最后durable编辑；导出通过I-024。

Official I-055 remainingAcceptance stays exactly as already recorded
in `docs/implementation/task-status.json` (planned). I-061 stays
planned. V-026 is not claimed. I-036 and I-026 stay partial and are
not completed here. I-008 leftover remainingAcceptance
(缺handles拒；关键帧边界连续；一次提案原子undo恢复hash)
is not cleared. Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`user_version` stays 9. InversePatch kind stays `restoreSnapshot`.
`LICENSE.core` is not modified. FoundationApp is not rewritten.
Frozen tests, including `foundation_app_test.dart` and the
Increment 2.22 / 3.82 / 4.30 suites, are not rewritten.

## Consequences

Linux/Web tests can load the expanded packed bytes through
`AssetBundle`, verify digests, sample all 24 LUTs deterministically,
and exercise search / subcategory browsing without a real device, a
GPU color runtime, or a store submission. Later slices may upgrade
the main editing bay, expand looks / play scenery, and motion /
live preview. Those surfaces are not opened here.
