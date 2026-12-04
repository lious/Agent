# ADR 0531 — Phase 32 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 32.05

## Context

Increments 32.01–32.04 delivered Web-safe contracts for a
caller-declared 2:3 inverse-telecine planner (ADR 0527), a
delivery fillborders planner (ADR 0528), a chroma-NR
`chromanr` planner (ADR 0529), and a standalone aemphasis
de-emphasis planner (ADR 0530). The default workbench needed
honest entry points on the same clean assembly pattern used in
Phase 18–31 (ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 /
0491 / 0496 / 0501 / 0506 / 0511 / 0516 / 0521 / 0526),
without adding a new inspector tab, introducing `dart:io` on
Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts keystone
perspective; 32.01 lands immediately after
`phase31KeystonePerspectiveWidgets`. 渲染队列 already hosts
delivery delogo; 32.02 lands immediately after delogo as a
legal-delivery apply path, not in the prefab area. 调色 already
hosts colorspace matrix; 32.03 lands immediately after
colorspace matrix. 混音 already hosts mains-hum notch and still
hosts the Phase 20 dialogue-cleanup page, the Phase 29 rumble
highpass tool, and the Phase 30 hiss lowpass tool; 32.04 lands
immediately after mains-hum notch as a separate de-emphasis
tool and must not reuse `cleanup*` / `dialogueCleanup*`, the
occupied `outdoor_wind_rumble` key, `p29-rumble-*` /
`rumbleHighpass*`, `p30-hiss-*` / `hissLowpass*`, or
`p31-hum-*` / `mainsHumNotch*`. The 预制 overflow wrapper was
left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do
not spawn FFmpeg from the workbench. Dest was at
`bf36eea00426f1c747d166d3807c667f22844ff3` (32.03 / ADR 0529)
with 32.01 / 32.02 / 32.04 already landed; this increment does
not re-implement those planners.

## Decision

1. **动效 tab** (after `phase31KeystonePerspectiveWidgets`;
   isolated from `socialFit*` / `deinterlace*` /
   `editTransition*` / `deliveryBumper*` / `chromaKey*` /
   `bookendFade*` / `freezeHold*` / `deskewRotate*` /
   `expandRotate*` / `keystonePerspective*` / `p31-keystone-*`
   / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`) —
   `InverseTelecinePlanner` plans `ivtc_23_tff` (default),
   `ivtc_23_bff`, and `inverseTelecineReportOnlyId` (wire
   `report_only`) from a deterministic 320×180 / 2.000 s /
   30 fps telecine-plate fixture. Applied graphs are the
   locked labeled export strings
   `[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
   (or `order=bff`). `order` is always explicit; `mode=pc` is
   written; the graph never appends `fps=` / `setpts` /
   `minterpolate` / `bwdif` / `yadif` / `detelecine` and never
   emits `enable=` or `order=auto`. `report_only` is an empty
   graph (`ok=true`). A missing complete declaration yields
   `insufficientIvtcSpec` and an empty graph (`ok=false`). An
   illegal `auto` field-order token yields `invalidIvtcSpec`
   and an empty graph (`ok=false`). Session prefix
   `inverseTelecine*` / widget keys `p32-ivtc-*`.

2. **渲染队列 / 导出交付** (after
   `phase31DeliveryDelogoWidgets`; isolated from
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `deliveryOrientation*` / `deliveryFlip*` /
   `deliveryPhotosensitivity*` / `deliveryDelogo*` /
   `p31-delogo-*` / `broadcastLegalize*` / `chapterSuggest*`)
   — `DeliveryFillbordersPlanner` plans `fill_smear`
   (default), `fill_mirror`, `fill_fixed_black`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Applied presets that omit all four sides use the catalogued
   fixture 8,8,8,8. Locked graphs are
   `[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]`
   (and `mode=mirror`, or `mode=fixed:color=black`).
   `report_only` with a legal border is an empty graph
   (`ok=true`) and does not invent a mode or width when the
   empty-spec path omits sides (`insufficientFillbordersSpec`,
   `ok=false`). An oversize border (`left+right >= width`)
   yields `invalidFillbordersSpec` and an empty graph. Never
   `crop` / `delogo` / `pad` / `boxblur` / `cover_rect` /
   `enable=`. This is a legal delivery apply path and is not
   parked in the prefab area. Session prefix
   `deliveryFillborders*` / widget keys `p32-fillborders-*`.

3. **调色 tab** (after `phase31ColorspaceMatrixWidgets`;
   isolated from `denoise*` / `deflicker*` / `whiteBalance*` /
   `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` /
   `p31-colorspace-*` / look-match / legalize / tonemap
   prefixes) — `ChromanrPlanner` plans `chromanr_mild`,
   `chromanr_medium` (default), `chromanr_strong`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Locked applied graphs write the full key set without
   trailing `format=yuv420p`:
   `chromanr=thres=20|30|50:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`.
   `report_only` is an empty graph (`ok=true`). A missing
   `thres`+preset or an illegal `thres=0` yields
   `invalidChromanrSpec` and an empty graph (`ok=false`).
   Never `hqdn3d` / `nlmeans` / `enable=` or reused
   `denoise*` codes. Session prefix `chromaNr*` / widget keys
   `p32-chromanr-*`.

4. **混音 tab** (after `phase31MainsHumNotchWidgets`; isolated
   from `adeclip*` / `declick*` / `editJoinSmooth*` /
   `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` /
   `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` /
   `cleanup*` / `dialogueCleanup*` / `p29-rumble-*` /
   `p30-hiss-*` / `p31-hum-*` / `outdoor_wind_rumble`) —
   `AemphasisPlanner` plans `deemph_cd` (default),
   `deemph_riaa`, `deemph_75fm`, `deemph_50fm`, and
   `report_only` from a 3.000 s / 48000 Hz / 2 ch fixture.
   Locked graphs are
   `[0:a]aemphasis=mode=reproduction:type=cd[aem_out]`
   (and `type=riaa` / `75fm` / `50fm`). Output pad is
   `aem_out`, never `mhn_out` / `rhp_out` / `hlp_out`.
   `report_only` is an empty graph with
   `report_only_no_filter`. An explicit `mode=production`
   override yields `production_mode_unsupported` and an empty
   graph. Never `highpass` / `lowpass` / `bandreject` /
   `enable=`. Phase 20 cleanup, Phase 29 rumble, Phase 30
   hiss, and Phase 31 hum titles remain present as separate
   paths. Session prefix `aemphasis*` / widget keys
   `p32-emphasis-*`.

Session payloads use those isolated prefixes only (also
isolated from `captionBurnin*` / `phase27*` / `phase28*` /
`phase29*` / `phase30*` / `phase31*` / `expandRotate*` /
`deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` /
`deskewRotate*` / `deliveryFlip*` / `deband*` /
`rumbleHighpass*` / `keystonePerspective*` / `deliveryDelogo*` /
`colorspaceMatrix*` / `mainsHumNotch*` / `cleanup*` /
`dialogueCleanup*`). Chrome lives in
`phase6_workbench_panels.dart`; controller methods live at the
end of `professional_workbench_controller.dart`; hook-up is
four spread lines in `professional_workbench_panels.dart`.
Isolated coverage is in
`test/phase32_workbench_assembly_test.dart` (Phase 9–31 tests
were not rewritten).

## Consequences

- No new inspector tab. The 预制 overflow wrapper and
  `desktop_workbench_shell.dart` were left unchanged.
- No new `dart:io` in `packages/studio_editor_ui/lib` or
  `apps/studio_web/lib`. No JS-unsafe int64-max literals.
  `LICENSE.core` / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Public counts stay 0/62/12/13
  (XD 0/8/1/1).
- Independent verification on dest HEAD
  `bf36eea00426f1c747d166d3807c667f22844ff3` (32.03 / ADR 0529)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `dart analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–32 assembly tests
    including `test/phase10_workflow_workbench_test.dart`,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **291/291**
    (31.05 baseline 287 + **4/4** in
    `phase32_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Inverse telecine `ivtc_23_tff` emits
    `[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
    (output 320×180 / 24 fps); `ivtc_23_bff` uses `order=bff`;
    `report_only` empty, pixels unchanged (`ok=true`); empty
    spec empty + `insufficientIvtcSpec` (`ok=false`); illegal
    `order=auto` empty + `invalidIvtcSpec` (`ok=false`); never
    `order=auto` / `fps=` / `detelecine` / `bwdif` / `yadif` /
    `enable=` in an applied graph.
  - Fillborders `fill_smear` emits
    `[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]`;
    `fill_mirror` uses `mode=mirror`; `fill_fixed_black` uses
    `mode=fixed:color=black`; `report_only` with a legal 8 px
    border is an empty graph (`ok=true`); empty spec
    `insufficientFillbordersSpec` with an empty graph;
    `left=160,right=160` on width 320 is
    `invalidFillbordersSpec` with an empty graph; never
    `crop` / `delogo` / `pad` / `boxblur` / `cover_rect` /
    `enable=`.
  - Chromanr `chromanr_medium` emits
    `chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`;
    mild `thres=20`; strong `thres=50`; `report_only` empty
    (`ok=true`); missing `thres`+preset and illegal `thres=0`
    both `invalidChromanrSpec` with an empty graph; never
    `hqdn3d` / `nlmeans` / `enable=`.
  - Aemphasis `deemph_cd` emits
    `[0:a]aemphasis=mode=reproduction:type=cd[aem_out]`,
    output 3.000 s; RIAA / 75fm / 50fm graphs as planned;
    `report_only` empty with `report_only_no_filter`;
    `mode=production` empty + `production_mode_unsupported`;
    never `highpass` / `lowpass` / `bandreject` / `mhn_out` /
    `rhp_out` / `hlp_out` / `outdoor_wind_rumble` / `enable=`.
    Phase 20 cleanup title, Phase 29 rumble-highpass title,
    Phase 30 hiss-lowpass title, and Phase 31 hum title remain
    present as separate paths.

  Teammate clones were left untouched. This commit writes only
  ADR 0531. No Phase 33 plan was written or pushed.
