# ADR 0451 — Phase 16 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 16.05

## Context

Increments 16.01–16.04 delivered Web-safe contracts for an audio beat
/ energy detector with snap helpers and an FFmpeg 7.1.5 120 BPM E2E,
an Adobe `.cube` 3D LUT parser plus Rec.709 waveform / parade /
vectorscope and broadcast legal audit, a multi-platform thumbnail
layout engine with WCAG readability, and a BrandKit profile with
WCAG palette checks and a compliance auditor. The default workbench
needed honest entry points on the same clean assembly pattern used
in Phase 15 (ADR 0446), without introducing `dart:io` on Web or
overflowing desktop or compact shells.

## Decision

1. **混音 tab** — `AudioBeatEnergyDetector` analyzes a deterministic
   48 kHz mono 6.000 s 120 BPM kick-train fixture. A 4/4 / 3/4 meter
   toggle re-annotates downbeats on the live `BeatMarkerTrack`.
   `snapToNearestBeat` demonstrates a 2010 ms hit near 2000 ms and a
   250 ms miss outside a 20 ms window. This is a planner preview; it
   does not spawn FFmpeg inside the workbench.
2. **调色 tab** — `CubeLut3D` exposes identity, `teal_orange_cinematic`,
   and `warm_vintage_fade` with a `.cube` serialize preview and a
   shadow sample. `VideoScopeAnalyzer` grades a legal mid-grey field
   or a half-super-black / half-super-white fixture, showing luma
   waveform, RGB parade, vectorscope chroma radius, and broadcast
   legal ratios.
3. **动效 tab** — `PlatformThumbnailPreset` lists the four bilingual
   covers (YouTube 16:9, Shorts/TikTok 9:16, Instagram 4:5, X 16:9).
   `ThumbnailLayoutEngine` composes a typography request against a
   documented per-platform subject rect, reporting the rule-of-thirds
   slot, an honest collision state, and a WCAG 2.1 contrast diagnosis.
4. **动态字幕 tab** — `BrandKitProfile` switches `creator_clean_dark`
   and `editorial_warm_light`. `BrandComplianceAuditor` runs a
   self-check usage (pass) or a deliberate deviant usage (off-palette
   color, unauthorized font, weak contrast, over-long bumper) and
   reports `pass` / `warn` / `fail` plus auto-fix suggestion count.
   Phase 16 BrandKit state is named `brandKitNote` / `brandKitId` so
   it does not collide with the existing Phase 6 Brand Kit apply
   fields.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 16 panels are engine demos driven by deterministic fixtures;
  they do not run FFmpeg, rasterize a cover, or persist a brand kit.
- Directed workbench + persistence regression, package tests, Python
  guardrails, and Web / Linux debug builds were observed as follows
  (2026-12-03, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence suite
    (the 15.05 set plus the four new 16.05 assembly tests): **208/208**,
    zero RenderFlex overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`: **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 16.05 diff found no new `dart:io` imports under
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/` (the two
  pre-existing editor_ui imports in `studio_editor_ui.dart` and
  `resource_preservation_panel.dart` are unchanged) and no JS-unsafe
  int64-max literals (`0x7fff…` / `1 << 63`). Redlines held:
  `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
