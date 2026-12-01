# s10 — Prefab character, scene, and prop expansion v1

Official plan for Increment 4.96. Companion ADR:
`docs/adr/0379-prefab-character-scenes.md`.

## Goal

Expand the already-packable original starter prefab library
(`packages/studio_prefab_assets`) with original 2D character
three-views, expression portraits, play/crew scene backgrounds, and
prop tiles, plus a Linux/Web catalog preview. Do not invent unplanned
product surfaces or claim unfinished gates.

## Packed originals (procedural, CC0-1.0, thirdPartyCapture=false, origin=original-procedural)

| Category | Count | Notes |
| --- | --- | --- |
| Character three-views | 6 looks × 4 faces | Existing `example-traveler` (256×320) kept byte-identical. Five new looks at SVG + 256×256 PNG with a proportion ruler, layered wardrobe, and hair/accessory detail. |
| Expression portraits | 6 × 4 | `neutral`, `smile`, `surprised`, `focused`. SVG + 128×128 PNG. |
| Outfit / play metadata | catalog | `looks/catalog.json` records palettes/outfits, personality tags, and play types (crew, larp, vlog, interview, and so on). |
| Play / crew scenes | 10 | 16:9 SVG + 640×360 PNG: vintage study, neon rain street, theater stage, sunset deck, photo studio, teahouse, sci-fi lab, forest camp, train cabin, podcast studio. |
| Play / clue props | 16 | Transparent SVG + 256×256 PNG with safe area and anchor: magnifier, brass key, wax envelope, pocket watch, film camera, clapperboard, boom mic, spotlight, ID frame, evidence bag, timeline pointer, map pin, access card, flashlight, old diary, clue tape. |

Looks align with `s8e-look-three-view-preview-v1`: official completeness
is `front` + `left` + `right`, `back` is an extra official slot, and
the pack is clearly marked as an original 2D starter placeholder. I-061
and V-026=gltf-preview stay unclaimed. NeRF and 3DGS are not opened.

The frozen 4.93 contract keeps `manifest.increment=4.93` and
`lookView=4`. This slice is recorded as `castIncrement=4.96`. New
character views use `characterLookView`. The original 191 packed
digests stay unchanged.

## Catalog

`PrefabAssetBrowser` adds Looks, Scenes, and Props lanes.
`CharacterLookPreview` switches character, four-face view, and
expression, and shows outfit palettes plus honesty copy. Scene cards
are 16:9; prop tiles are transparent thumbnails with subcategory
filters. Chrome motion is 120 ms, 0 ms under reduced motion, and does
not overwrite an applied I-055 paper/ink theme. Libraries never import
`dart:io`.

## Non-goals

Do not complete I-055, I-061, I-036, I-026, or V-026. Do not open
NeRF/3DGS, maskWipe, assetLuma, assetAlpha, I-007, or voice cloning.
Do not scrape or copy third-party editor assets, icons, fonts, names,
or brand marks. Do not silently rewrite frozen remainingAcceptance
or official counts (`0/62/12/13`, XD `0/8/1/1`).
