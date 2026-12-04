# ADR 0521 — Phase 30 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 30.05

## Context

Increments 30.01–30.04 delivered Web-safe contracts for a
caller-driven bounding-box expand-rotate planner (ADR 0517), a
delivery photosensitivity planner (ADR 0518), a deblock planner
(ADR 0519), and a standalone hiss lowpass planner (ADR 0520). The
default workbench needed honest entry points on the same clean
assembly pattern used in Phase 18–29 (ADR 0461 / 0466 / 0471 /
0476 / 0481 / 0486 / 0491 / 0496 / 0501 / 0506 / 0511 / 0516),
without adding a new inspector tab, introducing `dart:io` on Web,
or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts deskew-rotate;
30.01 lands immediately after `phase29DeskewRotateWidgets`. 渲染队列
already hosts delivery flip; 30.02 lands immediately after flip as
a legal-delivery apply path, not in the prefab area. 调色 already
hosts deband; 30.03 lands immediately after deband. 混音 already
hosts rumble highpass and still hosts the Phase 20
dialogue-cleanup page; 30.04 lands immediately after rumble
highpass as a separate hiss-lowpass tool and must not reuse
`cleanup*` / `dialogueCleanup*`, the occupied
`outdoor_wind_rumble` key, or `p29-rumble-*` / `rumbleHighpass*`.
The 预制 overflow wrapper was left unchanged. No new tabs were
added. `desktop_workbench_shell.dart` was not modified. Planners
do not spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase29DeskewRotateWidgets`; isolated from
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `bookendFade*` /
   `freezeHold*` / `deskewRotate*` / `splitEditHandle*` /
   `fillerCut*` / `speakerEnergy*`) — `ExpandRotatePlanner` plans
   `expand_ccw_30deg`, `expand_cw_30deg`, `expand_ccw_45deg`, and
   `expandRotateReportOnlyId` (wire `report_only`) from a
   deterministic 640×360 / 2.000 s / 30 fps fixture. Graphs are
   canvas-expanding `rotate` with planner-computed even decimal
   `ow` / `oh` literals, with API-positive = visual
   counterclockwise compiled as `ffmpeg_deg = -api_deg`
   (ADR 0517) — never `rotw` / `roth` / `hypot` / `ow=iw`,
   `transpose`, or `hflip` / `vflip`. A dedicated 0° action emits
   an empty graph with `zero_angle_empty` (`ok=true`). A dedicated
   90° action emits an empty graph with
   `rightAngleUseOrientationOrFlip` (`ok=false`) and keeps the
   640×360 source size rather than clamping or swapping axes.
   State keys: `expandRotate*` / widget keys `p30-expand-*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase29DeliveryFlipWidgets`; isolated from `letterboxCrop*` /
   `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` /
   `deliveryFlip*` / `broadcastLegalize*` / `chapterSuggest*`) —
   `DeliveryPhotosensitivityPlanner` plans `photosens_standard`,
   `photosens_strict`, `photosens_mild`, and `report_only` from a
   640×360 / 30 fps / 8.000 s fixture. `report_only` is planned
   with an explicit legal frames/threshold/skip triple so the
   summary is echoed, and a second action plans `report_only`
   without that triple and surfaces
   `insufficientPhotosensitivitySpec` with an empty filter graph.
   Graphs are `photosensitivity` only — never `bypass=1`,
   `deflicker`, `tblend`, `tmix`, `hqdn3d`, or `enable=`. This is
   a legal-delivery apply path and was not squeezed into the
   prefab area. State keys: `deliveryPhotosensitivity*` / widget
   keys `p30-photosens-*`.

3. **调色 tab** (after `phase29DebandWidgets`; isolated from
   `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` /
   `deband*` / look-match / legalize) — `DeblockPlanner` plans
   `subtle_deblock`, `medium_deblock`, `strong_deblock`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Graphs are long-name `deblock=` only — never `deband`,
   `hqdn3d`, `nlmeans`, `unsharp`, or `eq`. State keys:
   `deblock*` / widget keys `p30-deblock-*`.

4. **混音 tab** (after `phase29RumbleHighpassWidgets`; isolated
   from `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*` / `avDelay*` /
   `rumbleHighpass*` / **`cleanup*` / `dialogueCleanup*`**) —
   `HissLowpassPlanner` plans `hiss_cut_8k`, `hiss_cut_10k`,
   `hiss_cut_12k`, and `report_only` from a 3.000 s / 48 kHz /
   2-channel fixture. Graphs are a single hiss-band `lowpass`
   only — never the 500 Hz default, `highpass`, `afftdn`,
   `adeclick`, `adeclip`, `loudnorm`, or the occupied
   `outdoor_wind_rumble` identifier. The Phase 20
   dialogue-cleanup page and the Phase 29 rumble-highpass tool
   remain on the same tab as separate tools. State keys:
   `hissLowpass*` / widget keys `p30-hiss-*`.

Session payloads use those isolated prefixes only (also isolated
from `captionBurnin*` / `phase27*` / `phase28*` / `phase29*`).
Chrome lives in `phase6_workbench_panels.dart`; controller methods
live at the end of `professional_workbench_controller.dart`;
hook-up is four spread lines in
`professional_workbench_panels.dart`.

## Consequences

- No new inspector tab. The 预制 overflow wrapper and
  `desktop_workbench_shell.dart` were left unchanged.
- No new `dart:io` in `packages/studio_editor_ui/lib` or
  `apps/studio_web/lib`. No JS-unsafe int64-max literals.
  `LICENSE.core` / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched. Public counts stay 0/62/12/13
  (XD 0/8/1/1).
- Independent verification on dest HEAD
  `c2000347522896312f08b218e5276977748d38f1` (30.03 / ADR 0519)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–30 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **283/283**
    (29.05 baseline 279 + **4/4** in
    `phase30_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Expand `expand_ccw_30deg` core
    `rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1`
    (API +30°, output 736×632); `expand_cw_30deg` core
    `a=PI*30/180` (API −30°); `expand_ccw_45deg` core
    `a=PI*-45/180:ow=708:oh=708` (API +45°); `report_only`
    empty, pixels unchanged; 0° empty + `zero_angle_empty`
    (`ok=true`, 640×360); 90° empty +
    `rightAngleUseOrientationOrFlip` (`ok=false`, 640×360);
    never `rotw` / `roth` / `hypot` / `ow=iw` / `transpose` /
    `hflip` / `vflip`.
  - Photosensitivity `photosens_standard` emits
    `[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,format=yuv420p[vout]`;
    strict `threshold=0.5`; mild `threshold=2.0`; `report_only`
    empty graph with an echoed legal triple; empty spec
    `insufficientPhotosensitivitySpec` with empty graph; never
    `bypass=1` / `deflicker` / `tblend` / `tmix` / `hqdn3d` /
    `enable=`.
  - Deblock `subtle_deblock` emits
    `deblock=filter=weak:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05`;
    medium `filter=strong` at the same default thresholds;
    strong `alpha=0.15` / `beta=gamma=delta=0.08`;
    `report_only` empty; hash `sha256:…`; never deband /
    hqdn3d / nlmeans / unsharp / eq.
  - Hiss `hiss_cut_8k` emits
    `[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]`, output
    3.000 s; 10 kHz / 12 kHz graphs as planned; `report_only`
    empty with `report_only_no_filter`; never `f=500` /
    `highpass` / afftdn / adeclick / adeclip / loudnorm /
    `outdoor_wind_rumble`. Phase 20 cleanup title and Phase 29
    rumble-highpass title remain present as separate paths.
