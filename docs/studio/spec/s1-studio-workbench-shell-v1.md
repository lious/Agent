# s1 four-zone editing-bay workbench shell v1 (Increment 4.95)

Status: official DEV/interface implementation slice for a mountable
high-contrast dark four-zone editing-bay workbench. Base
`0e2d1526478d80ed3d24efaaadb6f7c16c8807e8` was clean and matched
`origin/feat/studio-foundation-20261125` (Increment 4.92) before
editing. This baton was originally local Increment 4.94 / ADR 0377
because Increment 4.93 / ADR 0376 was reserved for the in-flight
starter-prefab expansion slice; isolated replay onto tip `90014fe`
renumbered it to Increment 4.95 / ADR 0378.

This increment does not rewrite FoundationApp, does not invent a new
effect or render backend, and does not claim that I-025, I-055,
I-061, V-026, or I-008 are complete.

## Sources

- [Workbench visual language constraints (12D)](../../addenda/workbench-visual-language-12d.md)
- [s1 workbench product-chrome component interface v1](s1-workbench-product-chrome-v1.md)
- [s1 workbench editing-bay visual theme v1](s1-workbench-editing-bay-theme-v1.md)
- [s12d clip/layer semantic tree v1](s12d-clip-layer-semantic-tree-v1.md)
- ADR 0378

## Official surface

`StudioWorkbenchShell` (alias `EditingBayWorkbench`) in
`packages/studio_editor_ui` is an independently mountable top-level
widget. It applies `EditingBayTheme` unless an official I-055
high-contrast paper/ink theme is already in force.

Wide layout (`layoutWidthFor`, ≥ 1280 px) shows all five chrome
bands together:

1. **Top transport** — project title, resolution / frame-rate /
   color-space status capsules (the color space is honestly labeled
   as a local preview), undo / redo, workspace presets (Edit, Color,
   Captions, Play, Diagnostics), a primary Export action, and the
   honesty badge.
2. **Left media and prefab rail** — a 64 px icon column
   (Media, Filters, Transitions, Captions, Stickers, Templates,
   Tools) plus a content pane. Prefab destinations host
   `PrefabAssetBrowser` from the Increment 4.92 starter library.
   Tools lists all twelve Increment 4.72–4.89 `EditingBayPanelId`
   surfaces and can host them through `ShellPanelControllers`.
3. **Center program monitor** — charcoal/black canvas, 16:9 / 9:16 /
   1:1 aspect switch, title-safe (80%) and action-safe (90%) guides,
   large monospaced `HH:MM:SS:FF` timecode, previous/next frame,
   play/pause (preview state only; no device playback clock),
   monitor zoom, and a selected-clip overlay labeled as local
   preview.
4. **Right inspector** — tabs for Transform, Color, Audio, Captions,
   Motion, and Capabilities. Transform and audio rows use stepped
   sliders plus admitted keyframe toggles (opacity diamond,
   transform2d square, gain triangle). Motion hosts
   `AdmittedMotionLane`. Capabilities can open an official 4.72–4.89
   panel.
5. **Bottom multi-track timeline** — split / trim / snap / keyframe
   expand / zoom, 12D list alternatives aligned with `SemanticTree`
   / `TimelineListAlternative` (select, jump in, set in/out, nudge
   frame/sample, track lock, layer up/down, numeric transform, trim
   edge, plus split/trim/save/export). A ruler with a high-contrast
   playhead accepts click and keyboard (←/→) seeking. Tracks are
   visually coded (video, overlay/sticker, captions, audio) with
   mute / lock / visibility headers, rounded clip blocks, keyframe
   marks, and dissolve / incomingLuma capsules. Color is never the
   only channel.

Medium width (960–1279) keeps the icon rail and inspector visible
and folds the rail content into a slide-over pane. Narrow and
compact widths (< 960) use a four-page zone switcher (Media,
Monitor, Inspector, Timeline). Layouts must not RenderFlex-overflow.

## Honesty and accessibility

- Chrome motion follows `MotionLanguagePolicy`: duration is 0 when
  `MediaQuery.disableAnimations` is set. Authored program-motion
  marks stay visible. Play is user-initiated preview state and does
  not invent a device playback clock or autoplay on load.
- An already-applied I-055 high-contrast paper/ink theme is not
  overwritten.
- Touch targets start at 48 lu. Status is never color-only.
- The honesty badge stays visible:
  `local editing-bay preview / no device playback clock / not a real-device, cloud, or GPU qualification / I-055, I-061 and V-026 remain unclaimed`.
- New libraries do not import `dart:io`.

## Non-claims

I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
I-055 and I-061 stay planned. V-026 stays unmet. I-008 leftover
remainingAcceptance is not cleared. Counts stay 0/62/12/13. XD
counts stay 0/8/1/1. `user_version` stays 9. InversePatch kind
stays `restoreSnapshot`. FoundationApp and
`foundation_app_test.dart` are not rewritten. User-facing copy does
not use any third-party editor's name, icon, font, or brand element.
