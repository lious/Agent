# ADR 0541 — Phase 34 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 34.05

## Context

Increments 34.01–34.04 delivered Web-safe contracts for a
keep-size directional blur `dblur` planner (ADR 0537), a
delivery even-crop planner (ADR 0538), an exposure-compensation
`exposure` planner (ADR 0539), and a standalone `dynaudnorm`
dynamic-loudness planner (ADR 0540). The default workbench
needed honest entry points on the same clean assembly pattern
used in Phase 18–33 (ADR 0461 / 0466 / 0471 / 0476 / 0481 /
0486 / 0491 / 0496 / 0501 / 0506 / 0511 / 0516 / 0521 / 0526 /
0531 / 0536), without adding a new inspector tab, introducing
`dart:io` on Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts keep-size
shear; 34.01 lands immediately after
`phase33FrameShearWidgets`. 渲染队列 already hosts delivery
scale; 34.02 lands immediately after delivery scale as a
legal-delivery apply path, not in the prefab area. 调色 already
hosts chromashift; 34.03 lands immediately after chromashift.
混音 already hosts extrastereo stereo-widen and still hosts
the Phase 20 dialogue-cleanup page, the Phase 29 rumble
highpass tool, the Phase 30 hiss lowpass tool, the Phase 31
mains-hum notch tool, and the Phase 32 aemphasis de-emphasis
tool; 34.04 lands immediately after extrastereo as a separate
dynamic-loudness tool and must not reuse `extraStereo*` /
`p33-extrastereo-*`, `aemphasis*` / `p32-emphasis-*`,
`cleanup*` / `dialogueCleanup*`, `p20-cleanup-*`,
`p29-rumble-*` / `rumbleHighpass*`, `p30-hiss-*` /
`hissLowpass*`, or `p31-hum-*` / `mainsHumNotch*`. The 预制
overflow wrapper was left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do
not spawn FFmpeg from the workbench. Dest was at
`e71509f517de7a5917ebca575c07ff93fdc8f394` (34.04 / ADR 0540)
with 34.01 / 34.02 / 34.03 already landed; this increment
does not re-implement those planners.

## Decision

1. **动效 tab** (after `phase33FrameShearWidgets`; isolated
   from `frameShear*` / `p33-shear-*` / `inverseTelecine*` /
   `p32-ivtc-*` / `socialFit*` / `deinterlace*` /
   `editTransition*` / `deliveryBumper*` / `chromaKey*` /
   `bookendFade*` / `freezeHold*` / `deskewRotate*` /
   `expandRotate*` / `keystonePerspective*` /
   `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`) —
   `DblurPlanner` plans `dblur_horizontal` (default),
   `dblur_vertical`, and `report_only` from a deterministic
   320×180 / 2.000 s / 24 fps fixture. Applied graphs are the
   locked labeled export strings
   `[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]`
   and
   `[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]`.
   `report_only` is an empty graph (`ok=true`). A missing
   radius or `radius=0` yields `insufficientDblurSpec` and an
   empty graph (`ok=false`); a bare `dblur` and a `radius=0`
   graph are not identity in the same way on this host, and
   `radius=0` is identity so it is not treated as applied. An
   out-of-range angle (`angle=361`) yields `invalidDblurSpec`
   and an empty graph (`ok=false`). Never `shear` / `gblur` /
   `enable=` or a bare `dblur`. Session prefix
   `directionalBlur*` / widget keys `p34-dblur-*`.

2. **渲染队列 / 导出交付** (after
   `phase33DeliveryScaleWidgets`; isolated from
   `deliveryScale*` / `p33-scale-*` /
   `deliveryFillborders*` / `p32-fillborders-*` /
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `deliveryOrientation*` / `deliveryFlip*` /
   `deliveryPhotosensitivity*` / `deliveryDelogo*` /
   `broadcastLegalize*` / `chapterSuggest*` / `socialFit*`)
   — `DeliveryCropPlanner` plans `crop_160x90`
   (`DeliveryCropPreset.workbenchDefault`),
   `crop_160x90_topleft`, and `report_only` from a 320×180 /
   24 fps / 2.000 s fixture. Locked applied graphs always
   write `crop=W:H:X:Y,format=yuv420p`:
   `[0:v]crop=160:90:80:45,format=yuv420p[vout]` and
   `[0:v]crop=160:90:0:0,format=yuv420p[vout]`. `report_only`
   with a legal even target and origin is an empty graph
   (`ok=true`) and does not invent a size when the empty-spec
   path omits both sides (`insufficientCropSpec`,
   `ok=false`). An odd target (`161×90`) yields
   `invalidCropSpec` and an empty graph; values are not
   clamped and odd dimensions are not silently evened. Never
   a bare `crop`, `crop=W:H` without `X:Y`, `scale` / `pad` /
   `zoompan` / `enable=`, or a same-size identity treated as
   applied. This is a legal delivery apply path and is not
   parked in the prefab area. Session prefix `deliveryCrop*`
   / widget keys `p34-crop-*`.

3. **调色 tab** (after `phase33ChromashiftWidgets`; isolated
   from `chromaShift*` / `p33-chromashift-*` / `chromaNr*` /
   `p32-chromanr-*` / `denoise*` / `deflicker*` /
   `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` /
   `colorspaceMatrix*` / look-match / legalize / tonemap
   prefixes) — `ExposurePlanner` plans `exposure_plus_half`
   (default), `exposure_plus_1`, and `report_only` from a
   320×180 / 24 fps / 2.000 s fixture. Locked applied graphs
   write every key and never append `format=yuv420p` (same
   policy as chromashift):
   `[0:v]exposure=exposure=0.5:black=0[vout]` and
   `[0:v]exposure=exposure=1:black=0[vout]`. `report_only` is
   an empty graph (`ok=true`). A missing exposure+preset
   yields `insufficientExposureSpec` and an empty graph
   (`ok=false`). An out-of-range `exposure=4` yields
   `invalidExposureSpec` and an empty graph (`ok=false`).
   Never `eq=` / `chromashift` / `enable=` or a bare
   `exposure`. A zero-EV `exposure=0:black=0` graph is not
   identity on this host and is not treated as applied.
   Session prefix `exposureComp*` / widget keys
   `p34-exposure-*`.

4. **混音 tab** (after `phase33ExtrastereoWidgets`; isolated
   from `extraStereo*` / `p33-extrastereo-*` / `aemphasis*` /
   `p32-emphasis-*` / `adeclip*` / `declick*` /
   `editJoinSmooth*` / `roomTone*` / `dubConform*` /
   `bookendAfade*` / `avDelay*` / `rumbleHighpass*` /
   `hissLowpass*` / `mainsHumNotch*` / `cleanup*` /
   `dialogueCleanup*` / `p20-cleanup-*` / `p29-rumble-*` /
   `p30-hiss-*` / `p31-hum-*`) — `DynaudnormPlanner` plans
   `dynaudnorm_mild` (default), `dynaudnorm_strong`, and
   `report_only` from a 3.000 s / 48000 Hz / 2 ch fixture.
   Locked short-window graphs are
   `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`
   and
   `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`.
   Output pad is `dn_out`, never `es_out` / `aem_out` /
   `mhn_out`. `report_only` is an empty graph with
   `report_only_no_filter`. A missing window or peak without
   a preset yields `insufficientDynaudnormSpec` plus an empty
   graph; default-window FFmpeg settings are not treated as
   applied identity on a short board. An even `gausssize=4`
   yields `invalidDynaudnormSpec` and an empty graph; values
   are not clamped. Never `loudnorm` / `alimiter` / `enable=`
   or a bare `dynaudnorm`. Phase 20 cleanup, Phase 29 rumble,
   Phase 30 hiss, Phase 31 hum, Phase 32 aemphasis, and Phase
   33 extrastereo titles remain present as separate paths.
   Session prefix `dynaudNorm*` / widget keys
   `p34-dynaudnorm-*`.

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
`extraStereo*` / `cleanup*` / `dialogueCleanup*`). Chrome
lives in `phase6_workbench_panels.dart`; controller methods
live at the end of `professional_workbench_controller.dart`;
hook-up is four spread lines in
`professional_workbench_panels.dart`. Isolated coverage is in
`test/phase34_workbench_assembly_test.dart` (Phase 9–33 tests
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
  `e71509f517de7a5917ebca575c07ff93fdc8f394` (34.04 / ADR 0540)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–34 assembly tests
    including `test/phase10_workflow_workbench_test.dart`,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **299/299**
    (33.05 baseline 295 + **4/4** in
    `phase34_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Directional blur `dblur_horizontal` emits
    `[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]`
    (output 320×180); `dblur_vertical` uses `angle=90`;
    `report_only` empty, pixels unchanged (`ok=true`);
    `radius=0` empty + `insufficientDblurSpec` (`ok=false`);
    `angle=361` empty + `invalidDblurSpec` (`ok=false`);
    never `shear` / `gblur` / `enable=` / a bare `dblur` in
    an applied graph.
  - Delivery crop `crop_160x90` emits
    `[0:v]crop=160:90:80:45,format=yuv420p[vout]`;
    `crop_160x90_topleft` uses `160:90:0:0` with the same
    trailing `format=yuv420p`; `report_only` with a legal
    even 160×90 / 80,45 target is an empty graph (`ok=true`);
    empty spec `insufficientCropSpec` with an empty graph;
    odd `161×90` is `invalidCropSpec` with an empty graph;
    never a bare `crop`, `scale` / `pad` / `zoompan` /
    `enable=`.
  - Exposure `exposure_plus_half` emits
    `[0:v]exposure=exposure=0.5:black=0[vout]`; plus-one uses
    `exposure=1:black=0`; no trailing `format=yuv420p`;
    `report_only` empty (`ok=true`); missing exposure+preset
    is `insufficientExposureSpec` with an empty graph;
    `exposure=4` is `invalidExposureSpec` with an empty
    graph; never `eq=` / `chromashift` / `enable=` or a bare
    `exposure`.
  - Dynaudnorm `dynaudnorm_mild` emits the locked
    short-window graph
    `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`,
    output 3.000 s; strong uses `maxgain=100` on the same
    window; `report_only` empty with `report_only_no_filter`;
    missing window/peak with no preset empty +
    `insufficientDynaudnormSpec`; even `gausssize=4` empty +
    `invalidDynaudnormSpec`; never `loudnorm` / `alimiter` /
    a bare `dynaudnorm` / `enable=` / `es_out` / `aem_out` /
    `mhn_out`. Phase 20 cleanup title, Phase 29
    rumble-highpass title, Phase 30 hiss-lowpass title,
    Phase 31 hum title, Phase 32 aemphasis title, and Phase
    33 extrastereo title remain present as separate paths.

  Teammate clones were left untouched at
  `/workspace/studio-p34-dblur` `40f987565b9c14e851bd7bdd2dee0aaea2ffbc94`,
  `/workspace/studio-p34-delivery-crop` `cba67041d7e31a73b1f1dc27987e1843a5b48c53`,
  `/workspace/studio-p34-exposure` `ab51783419a2d34aeafb965e882538aea316b6f2`,
  and `/workspace/studio-p34-dynaudnorm` `49e842dbb88a096c67208d5295853784d4054522`.
  This commit writes only ADR 0541. No Phase 35 plan was
  written, and no teammates were dispatched.
