# ADR 0378 — Four-zone high-contrast editing-bay workbench shell

## Status

Accepted for Increment 4.95 (t174u visual follow-up, second baton).
This increment lands a mountable, high-contrast dark four-zone
editing-bay workbench on top of the already-admitted Increment 4.90
theme, Increment 4.72–4.89 capability panels, Increment 4.92 prefab
library, and Increment 4.30 12D semantic tree. This baton was
locally numbered Increment 4.94 / ADR 0377 because 4.93 / ADR 0376
was reserved for the in-flight starter-prefab expansion slice on a
sibling clone. Isolated replay onto `feat/studio-foundation-20261125`
tip `90014fe` (which already occupied Increment 4.94 / ADR 0377 for
prefab library shell wiring) renumbered this increment to 4.95 /
ADR 0378.

This increment does not rewrite FoundationApp, does not amend frozen
Increment 2.22 / 3.82 / 4.30 / 4.90 contracts, does not mark I-025,
I-055, I-061, V-026, or I-008 complete, does not claim real-device
screen-reader, paid-API, or store-release acceptance, and does not
open NeRF/3DGS, I-007, maskWipe, assetLuma, assetAlpha, colorBasic
animation, or a new render backend.

## Context

Increment 4.90 unified the twelve 4.72–4.89 editor panels onto a
professional dark editing-bay ThemeData. Increment 4.92 added a
packable original starter prefab library. Increment 4.30 officialized
the 12D clip/layer semantic-tree alternatives, and Increment 4.91
added a creation-hub plus a session-backed desktop shell. The
finished four-zone *editing-bay* product chrome — transport, media /
prefab rail, program monitor, inspector, and a visually coded
multi-track timeline — was still missing as a mountable widget that
Linux/Web tests can exercise without rewriting FoundationApp.

The visual direction borrows only a generic professional NLE
information structure: a high-contrast dark bay, a clear toolbar /
media / monitor / inspector / timeline hierarchy, and restrained
chrome feedback. It does not copy or embed any third-party editor's
assets, icons, fonts, names, or brand marks.

## Decision

1. `StudioWorkbenchShell` (typedef `EditingBayWorkbench`) in
   `packages/studio_editor_ui/lib/studio_workbench_shell.dart` is the
   official mountable shell. State lives in
   `StudioWorkbenchController`. The shell wraps `EditingBayTheme`
   and therefore preserves an already-applied I-055 high-contrast
   paper/ink theme. `FoundationApp` and `DesktopWorkbenchShell` are
   left unchanged.

2. Wide (≥ 1280), medium (960–1279), and narrow/compact (< 960)
   layouts follow the existing `layoutWidthFor` breakpoints. Wide
   shows all four upper zones plus the timeline. Medium keeps the
   icon rail and inspector and slides the rail content over the
   monitor. Narrow uses a four-page zone switcher. Overflow is
   refused.

3. The left rail hosts `PrefabAssetBrowser` for filter, transition,
   caption, sticker, and template destinations, and can host the
   twelve official 4.72–4.89 panels through `ShellPanelControllers`
   and `featureEntryForPanel`. The inspector reuses
   `EditingBayParameterRow`, `EditingBayActionButton`,
   `EditingBaySectionTitle`, `AdmittedMotionLane`, and new
   `WorkbenchSteppedSlider` / `WorkbenchKeyframeButton` widgets for
   admitted opacity / transform2d / gain keyframes. The timeline
   exposes 12D list alternatives via `SemanticTree` and never
   requires pinch or pointer-drag.

4. Honesty copy, reduced-motion chrome policy, and "no device
   playback clock" are kept visible. New libraries are web-safe and
   do not import `dart:io`. Frozen tests, including
   `foundation_app_test.dart` and the Increment 2.22 / 3.82 / 4.30 /
   4.90 visual-language, I-055, chrome, and semantic-tree suites,
   are not rewritten.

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
four-zone product chrome.

## Consequences

Linux/Web widget tests can pump the shell at wide, medium, narrow,
and compact widths, drive transport / rail / monitor / inspector /
timeline interactions, and verify reduced-motion and I-055
high-contrast compatibility without a real device, a GPU preview,
or a store submission. Marketing language quality and OS
assistive-device qualification remain out of scope.
