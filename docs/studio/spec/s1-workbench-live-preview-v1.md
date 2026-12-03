# s1 workbench live preview v1 (Increment 4.98)

Status: official DEV/interface implementation slice for a deterministic
Linux/Web live preview of already-admitted filters, transitions,
caption styles, and keyframes. Base
`38cd58ae88e66baffba06883d8841514d7058538` was clean Increment 4.95
(`feat/studio-foundation-20261125` at the time this clone was
prepared). The mainline already occupied Increment 4.97 / ADR 0380,
so this baton is numbered Increment 4.98 / ADR 0381. Isolated replay
may realign the number if the foundation tip has moved.

This increment does not rewrite FoundationApp, does not invent a new
effect or render backend, and does not claim that I-025, I-055,
I-061, V-026, or I-008 are complete.

## Sources

- [s1 four-zone editing-bay workbench shell v1](s1-studio-workbench-shell-v1.md)
- [s1 workbench editing-bay visual theme v1](s1-workbench-editing-bay-theme-v1.md)
- [s1 workbench product-chrome component interface v1](s1-workbench-product-chrome-v1.md)
- [Workbench visual language constraints (12D)](../../addenda/workbench-visual-language-12d.md)
- Official s8f incomingLuma formula (`lumaWipeWeight` in `packages/studio_document/lib/luma_wipe.dart`)
- ADR 0381

## Official surface

`workbench_live_preview.dart` (and the math / canvas / overlay /
curve libraries it exports) is the official live-preview surface,
mounted by `WorkbenchProgramMonitor` and the inspector tabs of
`StudioWorkbenchShell`.

1. **Filter preview** — a reference-chart canvas mixed through an
   already-packable `.cube` LUT (`CubeLut` trilinear sampling) with
   strength ∈ [0, 1], a before/after split, and a compare-original
   toggle. Strength 0 is the unfiltered chart; compare-original
   shows only the original.
2. **Transition preview** — dissolve and `incomingLuma` (alias
   `lumaWipe`) only. Endpoints are exact: p=0 is all A, p=1 is all
   B, including invert. Softness stays in [0.001, 0.5]. The s8f
   weight is computed from incoming-leg linear Rec.709 luma and is
   never silently rewritten as dissolve. `maskWipe`, `assetLuma`,
   `assetAlpha`, and any other technique raise
   `MOTION_TECHNIQUE_UNSUPPORTED`. When the playhead sits inside an
   already-authored transition window the monitor can follow that
   window; a manual preview disarms follow.
3. **Caption overlay** — a selected caption-style preset is laid out
   in normalized coordinates on the program monitor. Contrast is
   audited at 4.5:1 against the plate or background. Layout is
   checked against the style's own insets plus title-safe (10%) and
   action-safe (5%) boxes. No font file is embedded, and burn-in /
   I-055 completion is not claimed.
4. **Keyframe curve and gain** — only already-admitted
   `opacity`, `transform2d`, and `gainDb` channels with `hold` or
   `linear` interpolation are evaluated at the playhead and drawn on
   a mini-graph. Bezier and other interpolations are refused.
   Legacy transform2d marks without a component name are treated as
   uniform scale. The live canvas applies the evaluated opacity /
   translate / scale / rotation / anchor, and a gain meter shows the
   evaluated dB.

Inspector Color, Motion, and Captions tabs host the corresponding
controls. Prefab LUT / transition / caption assets can be applied
through `StudioWorkbenchController.applyPrefabAsset`. The live
preview honesty badge states that this is a local deterministic
real-time preview, not a GPU, WebGPU, or device-export qualification.

## Honesty and accessibility

- Chrome motion follows `MotionLanguagePolicy`. Feedback is 120 ms
  and emphasis is 180 ms, both collapsing to 0 ms when
  `MediaQuery.disableAnimations` is set. Authored program-motion
  preview is retained and does not autoplay on load.
- An already-applied I-055 high-contrast paper/ink theme is not
  overwritten. Title-safe and action-safe guides still mount over
  the live canvas.
- Color is never the only channel on keyframe marks (shape + label
  + color). 12D list alternatives and SemanticTree behavior are
  unchanged.
- New libraries do not import `dart:io` and can run on Linux and Web.

## Frozen leftovers

Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`task-status.json`, `foundation_app_test.dart`, and `LICENSE.core`
are not modified. I-025 remainingAcceptance stays
「恢复最后durable编辑；导出通过I-024。」
I-055 and I-061 stay planned. I-008 leftover remainingAcceptance
(缺handles拒；关键帧边界连续；一次提案原子undo恢复hash) is not
cleared. `user_version` stays 9. InversePatch stays
`restoreSnapshot`.
