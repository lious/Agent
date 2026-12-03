# ADR 0381 — Live filter, transition, caption, and keyframe preview

## Status

Accepted for Increment 4.98 (t174u visual follow-up, fourth baton).
This increment lands a deterministic Linux/Web live preview for already
admitted LUT filters, dissolve / incomingLuma transitions, caption-style
overlays, and opacity / transform2d / gainDb hold-or-linear keyframes
on top of the Increment 4.95 four-zone workbench shell. The mainline
already occupied Increment 4.97 / ADR 0380, so this slice is numbered
Increment 4.98 / ADR 0381. Isolated replay may realign the number if
the foundation tip has moved.

This increment does not rewrite FoundationApp, does not amend frozen
Increment 2.22 / 3.82 / 4.30 / 4.90 / 4.95 contracts, does not mark
I-025, I-055, I-061, V-026, or I-008 complete, does not claim
real-device screen-reader, paid-API, GPU, WebGPU, or store-release
acceptance, and does not open NeRF/3DGS, I-007, maskWipe, assetLuma,
assetAlpha, colorBasic animation, voice cloning, or a new render
backend.

## Context

Increments 4.90–4.95 unified the editing-bay visual theme, prefab
library, and four-zone shell. Authored program motion (filters,
transitions, lettering, and admitted keyframes) was still previewed
only as static marks and honesty copy. The fourth baton is to give
the program monitor a deterministic, reduced-motion-safe live preview
that reuses already-admitted CPU math (`CubeLut` trilinear sampling
and the official s8f `incomingLuma` formula) without inventing a
RenderGraph or GPU FrameLease.

## Decision

1. `live_preview_math.dart` is the official CPU/Web-safe math library.
   LUT strength and before/after split-compare, dissolve, and
   incomingLuma (p=0 all A, p=1 all B, invert, softness ∈ [0.001, 0.5])
   are evaluated in linear Rec.709. `maskWipe`, `assetLuma`,
   `assetAlpha`, and any other technique raise
   `MOTION_TECHNIQUE_UNSUPPORTED` and are never rewritten as dissolve.
   Keyframe interpolation admits only `hold` and `linear`; bezier is
   refused.

2. The program monitor hosts `LiveFilterPreviewCanvas` and
   `LiveTransitionPreviewCanvas`, a live gain meter, and an optional
   `LiveCaptionOverlay` with 4.5:1 contrast and title/action/style
   safe-area audit. Playhead-evaluated opacity, transform2d, and
   gainDb are applied to the live canvas. Inspector tabs expose the
   corresponding controls and a `KeyframeCurveMiniGraph`. Selecting a
   prefab LUT, transition, or caption style drives this preview
   through `StudioWorkbenchController`.

3. Chrome motion (`WorkbenchChromeSwitcher`, `WorkbenchPulse`) follows
   `MotionLanguagePolicy`: duration is 0 ms when
   `MediaQuery.disableAnimations` is set. Authored program-motion
   preview is retained and never auto-starts. An already-applied I-055
   high-contrast paper/ink theme is not overwritten. Honesty badges
   stay visible and state that this is a local deterministic preview,
   not a GPU, WebGPU, or device-export qualification.

4. New libraries are web-safe and do not import `dart:io`. Frozen
   tests, including `foundation_app_test.dart` and the Increment 2.22
   / 3.82 / 4.30 / 4.90 visual-language, I-055, chrome, and
   semantic-tree suites, are not rewritten. InversePatch stays
   `restoreSnapshot`. `TRANSFORM_ANIMATION_NOT_IMPLEMENTED` is not
   rewritten.

## Non-claims and frozen leftovers

Official I-025 remainingAcceptance stays exactly:
恢复最后durable编辑；导出通过I-024。

Official I-055 remainingAcceptance stays exactly as already recorded
in `docs/implementation/task-status.json` (planned; 3.82 / 4.30
protocol text unchanged). I-061 stays planned. V-026 is not claimed.
I-008 leftover remainingAcceptance (缺handles拒；关键帧边界连续；一次提案原子undo恢复hash)
is not cleared. Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`user_version` stays 9. InversePatch kind stays `restoreSnapshot`.
`LICENSE.core` is not modified. FoundationApp is not rewritten into
four-zone product chrome. Caption overlay does not embed a font file
and does not claim burn-in or I-055 completion.

## Consequences

Linux/Web tests can evaluate the official s8f incomingLuma endpoints
and invert path, LUT split-compare, caption safe-area audit, and
admitted keyframe hold/linear curves, and can pump the four-zone
shell to confirm monitor / inspector / playhead linkage, reduced
motion 0 ms chrome, and I-055 paper/ink compatibility without a real
device or a GPU preview. Marketing language quality and OS
assistive-device qualification remain out of scope.
