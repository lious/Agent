# ADR 0511 — Phase 28 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 28.05

## Context

Increments 28.01–28.04 delivered Web-safe contracts for a
caller-driven freeze-hold planner (ADR 0507), a delivery
orientation planner (ADR 0508), an unsharp sharpen planner
(ADR 0509), and a generic A/V delay planner (ADR 0510). The
default workbench needed honest entry points on the same clean
assembly pattern used in Phase 18–27 (ADR 0461 / 0466 / 0471 /
0476 / 0481 / 0486 / 0491 / 0496 / 0501 / 0506), without adding a
new inspector tab, introducing `dart:io` on Web, or overflowing
desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts deinterlace,
social-fit, and bookend fade; 28.01 lands immediately after
`phase27BookendFadeWidgets`. 渲染队列 already hosts letterbox
crop, privacy blur, and delivery watermark; 28.02 lands
immediately after watermark. 调色 already hosts denoise,
deflicker, and white-balance; 28.03 lands immediately after
white-balance. 混音 already hosts adeclip, declick, and bookend
afade; 28.04 lands immediately after bookend afade. The 预制
overflow wrapper was left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do not
spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase27BookendFadeWidgets`; isolated from
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `splitEditHandle*` /
   `fillerCut*` / `speakerEnergy*` / `bookendFade*`) —
   `FreezeHoldPlanner` plans `tail_hold_1s`, `head_hold_0_5s`,
   `tail_hold_2s`, and `report_only` from a deterministic
   320×240 / 2.000 s / 30 fps fixture. Graphs are single-stream
   `tpad` clone holds only — never `setpts` / `atempo` / `fade` /
   `xfade` / `loop`. State keys: `freezeHold*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase27DeliveryWatermarkWidgets`; isolated from
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `broadcastLegalize*` / `chapterSuggest*`) —
   `DeliveryOrientationPlanner` plans `rotate_clock_90`,
   `rotate_cclock_90`, `rotate_180_via_clock_flip_pair`, and
   `report_only` (the last with an explicit `orientationId=clock`
   so the summary is echoed) from a 640×360 / 30 fps / 8.000 s
   fixture. A second action plans `report_only` without an
   orientation and surfaces `insufficientOrientationSpec` with
   an empty filter graph. Graphs are `transpose` only — never
   `rotate=`, `passthrough=none`, social-fit, or letterbox crop.
   State keys: `deliveryOrientation*`.

3. **调色 tab** (after `phase27WhiteBalanceWidgets`; isolated from
   `denoise*` / `deflicker*` / `whiteBalance*` / look-match /
   legalize) — `SharpenPlanner` plans `subtle_luma`,
   `standard_luma`, `strong_luma`, and `report_only` from a
   160×90 / 24 fps / 2.000 s fixture. Graphs are `unsharp=` only
   — never `hqdn3d`, `nlmeans`, `eq`, or `colortemperature`.
   State keys: `sharpen*`.

4. **混音 tab** (after `phase27BookendAfadeWidgets`; isolated from
   `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*`) — `AvDelayPlanner` plans
   `audio_lag_40ms`, `audio_lag_80ms`, `stereo_uniform_20ms`,
   and `report_only` from a 1.000 s / 48 kHz / 2-channel
   fixture. Graphs are `adelay` only — never `acrossfade`,
   `afade`, `adeclick`, `adeclip`, `loudnorm`, or `highpass`.
   State keys: `avDelay*`.

Session payloads use those isolated prefixes only (also isolated
from `captionBurnin*` / `phase27*`). Chrome lives in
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
  `58312dd51e29c625ff94fae64cf9d4e4c03ddb86` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–28 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **275/275**
    (27.05 baseline 271 + **4/4** in
    `phase28_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Freeze hold `tail_hold_1s` core
    `tpad=stop_mode=clone:stop_duration=1`, output 3.000 s;
    `head_hold_0_5s` core
    `tpad=start_mode=clone:start_duration=0.5`, output 2.500 s;
    `tail_hold_2s` core
    `tpad=stop_mode=clone:stop_duration=2`, output 4.000 s;
    `report_only` empty, pixels unchanged, output 2.000 s; no
    `setpts` / `atempo` / `xfade` / `loop`.
  - Orientation `rotate_clock_90` emits
    `[0:v]transpose=dir=clock,format=yuv420p[vout]` (360×640);
    `rotate_cclock_90` emits `dir=cclock`; 180° emits
    `transpose=dir=clock,transpose=dir=clock` and restores
    640×360; `report_only` empty graph with echoed clock
    360×640; empty spec `insufficientOrientationSpec` with
    empty graph.
  - Sharpen `subtle_luma` emits
    `unsharp=lx=5:ly=5:la=0.5:cx=5:cy=5:ca=0.0`; standard
    `la=1.0`; strong `la=1.5`; `report_only` empty; hash
    `sha256:…`; never hqdn3d / nlmeans / eq / colortemperature.
  - A/V delay `audio_lag_40ms` emits
    `[0:a]adelay=delays=40.0ms:all=1[avd_out]`, output 1.040 s;
    80 ms / 20 ms graphs as planned; `report_only` empty with
    `report_only_no_delay`; never acrossfade / afade / adeclip /
    adeclick / loudnorm / highpass.
