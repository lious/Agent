# ADR 0516 — Phase 29 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 29.05

## Context

Increments 29.01–29.04 delivered Web-safe contracts for a
caller-driven deskew-rotate planner (ADR 0512), a delivery flip
planner (ADR 0513), a deband planner (ADR 0514), and a standalone
rumble highpass planner (ADR 0515). The default workbench needed
honest entry points on the same clean assembly pattern used in
Phase 18–28 (ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 /
0496 / 0501 / 0506 / 0511), without adding a new inspector tab,
introducing `dart:io` on Web, or overflowing desktop or compact
shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts freeze hold;
29.01 lands immediately after `phase28FreezeHoldWidgets`. 渲染队列
already hosts delivery orientation; 29.02 lands immediately after
orientation. 调色 already hosts sharpen; 29.03 lands immediately
after sharpen. 混音 already hosts A/V delay and still hosts the
Phase 20 dialogue-cleanup page; 29.04 lands immediately after
A/V delay as a separate rumble-highpass tool and must not reuse
`cleanup*` / `dialogueCleanup*` or the occupied
`outdoor_wind_rumble` key. The 预制 overflow wrapper was left
unchanged. No new tabs were added. `desktop_workbench_shell.dart`
was not modified. Planners do not spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase28FreezeHoldWidgets`; isolated from
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `bookendFade*` /
   `freezeHold*` / `splitEditHandle*` / `fillerCut*` /
   `speakerEnergy*`) — `DeskewRotatePlanner` plans
   `deskew_ccw_1deg`, `deskew_cw_1deg`, `deskew_ccw_2deg`, and
   `report_only` from a deterministic 640×360 / 2.000 s / 30 fps
   fixture. Graphs are same-size `rotate` only (`ow=iw:oh=ih`),
   with API-positive = visual counterclockwise compiled as
   `ffmpeg_deg = -api_deg` (ADR 0512) — never `transpose`,
   `hflip` / `vflip`, or a canvas-expanding rotate. State keys:
   `deskewRotate*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase28DeliveryOrientationWidgets`; isolated from
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `deliveryOrientation*` / `broadcastLegalize*` /
   `chapterSuggest*`) — `DeliveryFlipPlanner` plans
   `mirror_horizontal`, `mirror_vertical`, `mirror_both`, and
   `report_only` (the last with an explicit `flipId=horizontal`
   so the summary is echoed) from a 640×360 / 30 fps / 8.000 s
   fixture. A second action plans `report_only` without a flip
   and surfaces `insufficientFlipSpec` with an empty filter
   graph. Graphs are `hflip` / `vflip` only — never `transpose`,
   `rotate=`, or `enable=`. Width and height are never swapped.
   State keys: `deliveryFlip*`.

3. **调色 tab** (after `phase28SharpenWidgets`; isolated from
   `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` /
   look-match / legalize) — `DebandPlanner` plans
   `subtle_deband`, `medium_deband`, `strong_deband`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Graphs are long-name `deband=` only, with `direction`
   omitted (ADR 0514) — never `hqdn3d`, `nlmeans`, or `unsharp`.
   State keys: `deband*`.

4. **混音 tab** (after `phase28AvDelayWidgets`; isolated from
   `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*` / `avDelay*` / **`cleanup*` /
   `dialogueCleanup*`**) — `RumbleHighpassPlanner` plans
   `rumble_cut_40`, `rumble_cut_80`, `rumble_cut_120`, and
   `report_only` from a 3.000 s / 48 kHz / 2-channel fixture.
   Graphs are a single rumble-band `highpass` only — never
   `afftdn`, `adeclick`, `adeclip`, `adelay`, `loudnorm`, the
   3000 Hz default, or the occupied `outdoor_wind_rumble`
   identifier. The Phase 20 dialogue-cleanup page remains on
   the same tab as a separate tool. State keys:
   `rumbleHighpass*`.

Session payloads use those isolated prefixes only (also isolated
from `captionBurnin*` / `phase27*` / `phase28*`). Chrome lives in
`phase6_workbench_panels.dart`; controller methods live at the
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
  `6f45e420e8891a87cd9c129fff4d5dc8d7fc5676` (29.01 / ADR 0512)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–29 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **279/279**
    (28.05 baseline 275 + **4/4** in
    `phase29_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Deskew `deskew_ccw_1deg` core
    `rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1`
    (API +1°); `deskew_cw_1deg` core `a=PI*1/180` (API −1°);
    `deskew_ccw_2deg` core `a=PI*-2/180` (API +2°);
    `report_only` empty, pixels unchanged; no `transpose` /
    `hflip` / `vflip`.
  - Flip `mirror_horizontal` emits
    `[0:v]hflip,format=yuv420p[vout]` (640×360);
    `mirror_vertical` emits `vflip`; `mirror_both` emits
    `hflip,vflip` and keeps 640×360; `report_only` empty graph
    with echoed horizontal 640×360; empty spec
    `insufficientFlipSpec` with empty graph; never `transpose`
    / `rotate=` / `enable=`.
  - Deband `subtle_deband` emits
    `deband=1thr=0.02:2thr=0.02:3thr=0.02:4thr=0.02:range=16:blur=1:coupling=0`;
    medium 0.04 / 24; strong 0.08 / 32; `report_only` empty;
    hash `sha256:…`; never hqdn3d / nlmeans / unsharp /
    `direction`.
  - Rumble `rumble_cut_40` emits
    `[0:a]highpass=f=40.0:poles=2:mix=1.0[rhp_out]`, output
    3.000 s; 80 Hz / 120 Hz graphs as planned; `report_only`
    empty with `report_only_no_filter`; never afftdn /
    adeclick / adeclip / adelay / loudnorm / `f=3000` /
    `outdoor_wind_rumble`. Phase 20 cleanup title remains
    present as a separate path.
