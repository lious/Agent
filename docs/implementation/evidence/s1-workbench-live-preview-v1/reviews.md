# Review notes — Increment 4.98

- Numbered Increment 4.98 / ADR 0381 because the mainline already
  occupied Increment 4.97 / ADR 0380. Please renumber on isolated
  replay if the foundation tip has moved.
- Live preview math reuses `CubeLut` trilinear sampling and the
  official s8f `lumaWipeWeight` path. IncomingLuma never falls back
  to dissolve. `maskWipe`, `assetLuma`, and `assetAlpha` raise
  `MOTION_TECHNIQUE_UNSUPPORTED`.
- Only `hold` and `linear` keyframe interpolations are admitted.
  Bezier is refused. Legacy transform2d marks without a component
  name are treated as uniform scale.
- Caption overlay audits 4.5:1 contrast and title/action/style safe
  areas. No font file is embedded and burn-in is not claimed.
- Chrome motion is 0 ms under `MediaQuery.disableAnimations`.
  Program-motion preview is retained and does not autoplay.
- Do not mark I-025, I-055, I-061, V-026, or I-008 complete when
  merging. Do not rewrite FoundationApp. Do not replace the shared
  preview library. Do not push this branch or merge it yourself.
