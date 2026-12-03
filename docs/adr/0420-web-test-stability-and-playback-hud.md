# ADR 0420 — Web inspector test stability and playback performance HUD

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.00

## Context

`apps/studio_web/test/inspector_test.dart` intermittently failed under
`flutter_test` with `Asset 'packages/material_ui/shaders/ink_sparkle.frag' not
found` because the default Material 3 theme uses InkSparkle splash, whose
shader asset is not reliably registered for that app's unit-test asset bundle.
Separately, the default workbench lacked a compact readout of preview FPS,
J-K-L shuttle rate, proxy-vs-master source, prerender hit rate, and background
idle scheduler state at the preview/timeline junction.

## Decision

1. **Inspector host theme** — `inspectorHost` now sets
   `ThemeData(useMaterial3: true, splashFactory: NoSplash.splashFactory)`,
   matching `EditingBayTokens.themeData()` so taps never request InkSparkle.
2. **`PlaybackPerfHudStrip`** — pure Widget strip mounted above the smart
   prerender bar in `DesktopWorkbenchShell`, with discrete HUD rates via
   `DesktopWorkbenchSession.setShuttleRateHud`. Chip faces use
   `-2x/-1x/0x/1x/2x` (avoids colliding with render-queue 「暂停」); status /
   Semantics keep the spoken ladder including 暂停. Accessibility labels cover
   FPS, rate, source, prerender hit rate, and scheduler state.

## Consequences

- Does not modify `studio_interchange`, `studio_media_cache`,
  `studio_color_hdr`, or `studio_document`.
- Does not claim real device-clock playback or GPU frame timing; HUD rates are
  workbench shuttle state for preview UX.
