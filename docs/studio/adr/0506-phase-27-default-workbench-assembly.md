# ADR 0506 — Phase 27 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 27.05

## Context

Increments 27.01–27.04 delivered Web-safe contracts for a
single-stream video bookend fade planner (ADR 0502), a persistent
delivery watermark planner (ADR 0503), a Kelvin white-balance
apply planner (ADR 0504), and a program-level audio bookend afade
planner (ADR 0505). The default workbench needed honest entry
points on the same clean assembly pattern used in Phase 18–26
(ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 / 0496 /
0501), without adding a new inspector tab, introducing `dart:io`
on Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts deinterlace and
social-fit; 27.01 lands immediately after
`phase26DeinterlaceWidgets`. 渲染队列 already hosts letterbox
crop and privacy blur; 27.02 lands immediately after letterbox
crop. 调色 already hosts denoise and deflicker; 27.03 lands
immediately after denoise. 混音 already hosts adeclip and
declick; 27.04 lands immediately after adeclip. The 预制 overflow
wrapper was left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do not
spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase26DeinterlaceWidgets`; isolated from
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `splitEditHandle*` /
   `fillerCut*` / `speakerEnergy*`) — `BookendFadePlanner` plans
   `soft_black_inout`, `open_from_black`, `close_to_black`, and
   `report_only` from a deterministic 320×240 / 2.000 s / 30 fps
   fixture. Graphs never contain `xfade` / `fadeblack`. State
   keys: `bookendFade*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase26LetterboxCropWidgets`; isolated from `letterboxCrop*` /
   `privacyBlur*` / `broadcastLegalize*` / `chapterSuggest*`) —
   `DeliveryWatermarkPlanner` plans `corner_bug_text`,
   `center_watermark`, `lower_right_logo`, and `report_only` from
   a 640×360 / 30 fps / 8.000 s fixture using preset defaults (no
   logo detection). A second action plans with explicit empty
   text and surfaces `insufficientWatermarkPayload` with an empty
   filter graph. State keys: `deliveryWatermark*`.

3. **调色 tab** (after `phase26DenoiseWidgets`; isolated from
   `denoise*` / `deflicker*` / look-match / legalize) —
   `WhiteBalancePlanner` plans `daylight_5600`, `tungsten_3200`,
   `cloudy_6500`, and `report_only` from a 160×90 / 24 fps /
   2.000 s fixture. Graphs are `colortemperature=` only — never
   `colorbalance`, LUT, `eq`, optical, or look-match stand-ins.
   State keys: `whiteBalance*`.

4. **混音 tab** (after `phase26AdeclipWidgets`; isolated from
   `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*`) — `BookendAfadePlanner` plans
   `soft_hsin_inout`, `linear_tri_inout`, `music_exp_out`, and
   `report_only` from a 3.000 s / 48 kHz fixture. Graphs never
   contain `acrossfade`, `adeclick`, `adeclip`, `loudnorm`,
   `limiter`, or `adelay`. State keys: `bookendAfade*`.

Session payloads use those isolated prefixes only. Chrome lives
in `phase6_workbench_panels.dart`; controller methods live at the
end of `professional_workbench_controller.dart`; hook-up is four
spread lines in `professional_workbench_panels.dart`.

## Consequences

- No new inspector tab. The 预制 overflow wrapper and
  `desktop_workbench_shell.dart` were left unchanged.
- No new `dart:io` in `packages/studio_editor_ui/lib` or
  `apps/studio_web/lib`. No JS-unsafe int64-max literals.
  `LICENSE.core` / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched.
- Independent verification on dest HEAD
  `69ecf61b8e0d7cf3d47cd02526ffb24559bf64c4` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–27 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **271/271**
    (26.05 baseline 267 + **4/4** in
    `phase27_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Bookend fade `soft_black_inout` core
    `fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=1.5:d=0.5:c=black`;
    `open_from_black` / `close_to_black` cores as planned;
    `report_only` empty, pixels unchanged; no `xfade` /
    `fadeblack`.
  - Watermark `corner_bug_text` / `center_watermark` emit
    `drawtext=`; `lower_right_logo` emits `overlay=` with
    `wm_logo`; `report_only` empty graph; empty payload
    `insufficientWatermarkPayload` with empty graph.
  - White balance `daylight_5600` emits
    `colortemperature=temperature=5600.0:mix=1.0:pl=0.0`;
    tungsten / cloudy Kelvin graphs as planned; `report_only`
    empty.
  - Bookend afade `soft_hsin_inout` emits `afade=` with
    `curve=hsin`; linear tri / music exp as planned;
    `report_only` empty with `report_only_no_fade`; never
    acrossfade / adeclip / adeclick / loudnorm / limiter /
    adelay.
