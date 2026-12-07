# ADR 0546 — Phase 35 default workbench assembly

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 35.05

## Context

Increments 35.01–35.04 delivered Web-safe contracts for a
keep-edge soft blur `smartblur` planner (ADR 0542), a delivery
black-frame pad `tpad` planner (ADR 0543), a selective color-hold
`colorhold` planner (ADR 0544), and a standalone program-silence
`apad` planner (ADR 0545). The default workbench needed honest
entry points on the same clean assembly pattern used in Phase
18–34 (ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 /
0496 / 0501 / 0506 / 0511 / 0516 / 0521 / 0526 / 0531 / 0536 /
0541), without adding a new inspector tab, introducing
`dart:io` on Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts keep-size
directional blur; 35.01 lands immediately after
`phase34DirectionalBlurWidgets`. 渲染队列 already hosts
delivery crop; 35.02 lands immediately after delivery crop as a
legal-delivery apply path, not in the prefab area. 调色 already
hosts exposure compensation; 35.03 lands immediately after
exposure. 混音 already hosts dynaudnorm dynamic loudness and
still hosts the Phase 20 dialogue-cleanup page, the Phase 29
rumble highpass tool, the Phase 30 hiss lowpass tool, the Phase
31 mains-hum notch tool, the Phase 32 aemphasis de-emphasis
tool, and the Phase 33 extrastereo stereo-widen tool; 35.04
lands immediately after dynaudnorm as a separate program-silence
pad tool and must not reuse `dynaudNorm*` / `p34-dynaudnorm-*`,
`extraStereo*` / `p33-extrastereo-*`, `aemphasis*` /
`p32-emphasis-*`, `cleanup*` / `dialogueCleanup*`,
`p20-cleanup-*`, `p29-rumble-*` / `rumbleHighpass*`,
`p30-hiss-*` / `hissLowpass*`, or `p31-hum-*` /
`mainsHumNotch*`. The 预制 overflow wrapper was left unchanged.
No new tabs were added. `desktop_workbench_shell.dart` was not
modified. Planners do not spawn FFmpeg from the workbench. Dest
was at `3d7c146933000b3562236db82c579f5c9f8db85b` (35.01 /
ADR 0542) with 35.02 / 35.03 / 35.04 already landed; this
increment does not re-implement those planners.

## Decision

1. **动效 tab** (after `phase34DirectionalBlurWidgets`; isolated
   from `directionalBlur*` / `p34-dblur-*` / `frameShear*` /
   `p33-shear-*` / `inverseTelecine*` / `p32-ivtc-*` /
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `bookendFade*` /
   `freezeHold*` / `deskewRotate*` / `expandRotate*` /
   `keystonePerspective*` / `splitEditHandle*` / `fillerCut*` /
   `speakerEnergy*`) — `SmartblurPlanner` plans
   `smartblur_mild` (default), `smartblur_strong`, and
   `report_only` from a deterministic 320×180 / 2.000 s /
   24 fps fixture. Applied graphs are the locked labeled export
   strings
   `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
   and
   `[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]`.
   `report_only` is an empty graph (`ok=true`). A missing
   strength or `ls=0` yields `insufficientSmartblurSpec` and an
   empty graph (`ok=false`); a bare `smartblur` mutates pixels
   and is not treated as `report_only` or as applied proof of
   the locked mild/strong graphs. An out-of-range radius
   (`lr=6`) yields `invalidSmartblurSpec` and an empty graph
   (`ok=false`). Never `dblur` / `gblur` / `enable=` or a bare
   `smartblur`. Session prefix `smartBlur*` / widget keys
   `p35-smartblur-*`.

2. **渲染队列 / 导出交付** (after
   `phase34DeliveryCropWidgets`; isolated from
   `deliveryCrop*` / `p34-crop-*` / `deliveryScale*` /
   `p33-scale-*` / `deliveryFillborders*` /
   `p32-fillborders-*` / `letterboxCrop*` / `privacyBlur*` /
   `deliveryWatermark*` / `deliveryOrientation*` /
   `deliveryFlip*` / `deliveryPhotosensitivity*` /
   `deliveryDelogo*` / `broadcastLegalize*` /
   `chapterSuggest*` / `socialFit*` / `freezeHold*`) —
   `DeliveryBlackPadPlanner` plans `pad_black_1s`
   (`DeliveryBlackPadPreset.workbenchDefault`),
   `pad_black_2s`, and `report_only` from a 320×180 / 24 fps /
   2.000 s fixture. Locked applied graphs always write
   `tpad=stop_mode=add:stop_duration=…:color=black` plus
   `format=yuv420p`:
   `[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`
   and
   `[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]`.
   `report_only` with a legal positive echoed duration is an
   empty graph (`ok=true`) and does not invent a pad when the
   empty-spec path omits duration (`insufficientBlackPadSpec`,
   `ok=false`). A negative `stop_duration` yields
   `invalidBlackPadSpec` and an empty graph; values are not
   clamped. Never a bare `tpad`, `stop_mode=clone`,
   `start_mode` / `start_duration`, `enable=`, or a
   `stop_duration=0` identity treated as applied. This is a
   legal delivery apply path and is not parked in the prefab
   area. Session prefix `deliveryBlackPad*` / widget keys
   `p35-tpad-*`.

3. **调色 tab** (after `phase34ExposureCompWidgets`; isolated
   from `exposureComp*` / `p34-exposure-*` / `chromaShift*` /
   `p33-chromashift-*` / `chromaNr*` / `p32-chromanr-*` /
   `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` /
   `deband*` / `deblock*` / `colorspaceMatrix*` / look-match /
   legalize / tonemap prefixes) — `ColorholdPlanner` plans
   `colorhold_red` (default), `colorhold_blue`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Locked applied graphs always write the gbrp sandwich with
   every key and `blend` as `0.0`:
   `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
   and
   `[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]`.
   `report_only` is an empty graph (`ok=true`). A missing
   color+preset yields `insufficientColorholdSpec` and an empty
   graph (`ok=false`). An out-of-range `similarity=1.5` yields
   `invalidColorholdSpec` and an empty graph (`ok=false`).
   Never `eq=` / `chromashift` / `selectivecolor` / `enable=`
   or a bare `colorhold`. A max similarity/blend
   `color=black:similarity=1:blend=1` is still not identity and
   is not treated as `report_only`. Session prefix `colorHold*`
   / widget keys `p35-colorhold-*`.

4. **混音 tab** (after `phase34DynaudNormWidgets`; isolated
   from `dynaudNorm*` / `p34-dynaudnorm-*` / `extraStereo*` /
   `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` /
   `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*` / `avDelay*` /
   `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` /
   `cleanup*` / `dialogueCleanup*` / `p20-cleanup-*` /
   `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*`) —
   `ApadPlanner` plans `apad_1s` (default), `apad_whole_4s`,
   and `report_only` from a 3.000 s / 48000 Hz / 2 ch fixture.
   Locked graphs are
   `[0:a]apad=pad_dur=1[ap_out]` and
   `[0:a]apad=whole_dur=4[ap_out]`. Output pad is `ap_out`,
   never `dn_out` / `es_out` / `aem_out` / `mhn_out`.
   `report_only` is an empty graph with
   `report_only_no_filter`. A missing pad declaration yields
   `insufficientApadSpec` plus an empty graph; bare `apad`
   pads forever and is not treated as applied. A negative
   `pad_dur` yields `invalidApadSpec` and an empty graph;
   values are not clamped. Never `loudnorm` / `dynaudnorm` /
   `alimiter` / `enable=` or a bare `apad`. Phase 20 cleanup,
   Phase 29 rumble, Phase 30 hiss, Phase 31 hum, Phase 32
   aemphasis, Phase 33 extrastereo, and Phase 34 dynaudnorm
   titles remain present as separate paths. Session prefix
   `audioPad*` / widget keys `p35-apad-*`.

Session payloads use those isolated prefixes only (also
isolated from `captionBurnin*` / `phase27*` / `phase28*` /
`phase29*` / `phase30*` / `phase31*` / `phase32*` /
`phase33*` / `expandRotate*` / `deliveryPhotosensitivity*` /
`deblock*` / `hissLowpass*` / `deskewRotate*` /
`deliveryFlip*` / `deband*` / `rumbleHighpass*` /
`keystonePerspective*` / `deliveryDelogo*` /
`colorspaceMatrix*` / `mainsHumNotch*` / `inverseTelecine*` /
`deliveryFillborders*` / `chromaNr*` / `aemphasis*` /
`frameShear*` / `deliveryScale*` / `chromaShift*` /
`extraStereo*` / `directionalBlur*` / `deliveryCrop*` /
`exposureComp*` / `dynaudNorm*` / `cleanup*` /
`dialogueCleanup*`). Chrome lives in
`phase6_workbench_panels.dart`; controller methods live at the
end of `professional_workbench_controller.dart`; hook-up is
four spread lines in `professional_workbench_panels.dart`.
Isolated coverage is in
`test/phase35_workbench_assembly_test.dart` (Phase 9–34 tests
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
  `3d7c146933000b3562236db82c579f5c9f8db85b` (35.01 / ADR 0542)
  in `/workspace/agent-foundation-20261125` (2026-12-07,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–35 assembly tests
    including `test/phase10_workflow_workbench_test.dart`,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **303/303**
    (34.05 baseline 299 + **4/4** in
    `phase35_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Smartblur `smartblur_mild` emits
    `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
    (output 320×180); `smartblur_strong` uses
    `lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0`; `report_only` empty,
    pixels unchanged (`ok=true`); `ls=0` empty +
    `insufficientSmartblurSpec` (`ok=false`); `lr=6` empty +
    `invalidSmartblurSpec` (`ok=false`); never `dblur` /
    `gblur` / `enable=` / a bare `smartblur` in an applied
    graph.
  - Delivery black pad `pad_black_1s` emits
    `[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`;
    `pad_black_2s` uses `stop_duration=2` with the same
    trailing `format=yuv420p`; `report_only` with a legal
    echoed duration is an empty graph (`ok=true`); empty spec
    `insufficientBlackPadSpec` with an empty graph; negative
    `stop_duration` is `invalidBlackPadSpec` with an empty
    graph; never a bare `tpad`, `clone` / `enable=`.
  - Colorhold `colorhold_red` emits
    `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`;
    blue uses `color=blue`; `report_only` empty (`ok=true`);
    missing color+preset is `insufficientColorholdSpec` with
    an empty graph; `similarity=1.5` is
    `invalidColorholdSpec` with an empty graph; never `eq=` /
    `chromashift` / `selectivecolor` / `enable=` or a bare
    `colorhold`.
  - Apad `apad_1s` emits
    `[0:a]apad=pad_dur=1[ap_out]`, output 4.000 s on the 3 s
    board; whole uses `whole_dur=4` on the same board;
    `report_only` empty with `report_only_no_filter`; missing
    pad declaration empty + `insufficientApadSpec`; negative
    `pad_dur` empty + `invalidApadSpec`; never `loudnorm` /
    `dynaudnorm` / `alimiter` / a bare `apad` / `enable=` /
    `dn_out` / `es_out` / `aem_out`. Phase 20 cleanup title,
    Phase 29 rumble-highpass title, Phase 30 hiss-lowpass
    title, Phase 31 hum title, Phase 32 aemphasis title,
    Phase 33 extrastereo title, and Phase 34 dynaudnorm title
    remain present as separate paths.

  Teammate clones were left untouched at
  `/workspace/studio-p35-smartblur` `01cbfa2ab758ec44f97b014d6501bb25f183a46f`,
  `/workspace/studio-p35-delivery-black-pad` `e5d9a27b2db2c8f11404973c15e418581fc82327`,
  `/workspace/studio-p35-colorhold` `ee19c2cfa0c421847b67c8a40820a4a22a2df362`,
  and `/workspace/studio-p35-apad` `e2840973920173564e9a91986bca5722484a323f`.
  This commit writes only ADR 0546. No Phase 36 plan was
  written, and no teammates were dispatched.
