# s10 — Prefab asset library expansion v1

Official plan for Increment 4.93. Companion ADR: `docs/adr/0376-prefab-asset-library-expansion.md`.

## Goal

Expand the already-packable original starter prefab library
(`packages/studio_prefab_assets`) in quantity and finish, and upgrade
its Linux/Web catalog, without inventing unplanned product surfaces
or claiming unfinished gates.

## Packed originals (procedural, CC0-1.0, thirdPartyCapture=false, origin=original-procedural)

| Category | Count | Notes |
| --- | --- | --- |
| Filter LUTs (`.cube` 17×17×17) | 24 | Subcategories: calibration, cinema, portrait, vintageFilm, cyberNight, landscape, japaneseSoft, monoArt. Each has distinct grade math, tags, and before/after swatches. |
| Stickers (SVG + 256×256 PNG) | 32 | Layered gradients, highlights, soft shadows, dual strokes. Subcategories: vlogMood, arrowsCallout, frameViewfinder, starburstFlare, bubbleTape, beatWave, productionSlate. |
| Caption / lettering styles | 24 | Variety, film bilingual, vlog journal, info bars, neon, minimal cards, outline posters, accessibility. Backward-compatible finish fields. No embedded fonts. Contrast ≥ 4.5:1. |
| Transition presets | 18 | Admitted `dissolve` and `incomingLuma` only. Includes micro/standard/slow dissolves, cinema fade, highlight/shadow first, sharp/soft/inverted luma, beat cuts. |
| Play / edit covers (16:9) | 12 | Layered gradient, glow, grid, and original geometric art. |
| App visuals | 12 | Wordmark, empty timeline / library / search, status badges, category rail. |
| Starter look | 4 faces | Existing `example-traveler` placeholder remains complete. I-061 / V-026 stay unclaimed. |

## Catalog

`PrefabAssetBrowser` / `PrefabAssetLibraryPanel` support lane chips,
subcategory chips, keyword search, visible/packed counts, and a
CC0-1.0 original license badge. Chrome motion is 120 ms, 0 ms under
reduced motion, and does not overwrite an applied I-055 paper/ink
theme. Libraries never import `dart:io`.

## Non-goals

Do not complete I-055, I-061, I-036, I-026, or V-026. Do not open
NeRF/3DGS, maskWipe, assetLuma, assetAlpha, I-007, or voice cloning.
Do not scrape or copy third-party editor assets, icons, fonts, names,
or brand marks. Do not silently rewrite frozen remainingAcceptance
or official counts (`0/62/12/13`, XD `0/8/1/1`).
