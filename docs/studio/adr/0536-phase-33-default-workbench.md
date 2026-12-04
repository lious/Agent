# ADR 0536 — Phase 33 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 33.05

## Context

Increments 33.01–33.04 delivered Web-safe contracts for a
keep-size shear planner (ADR 0532), a delivery even-scale
planner (ADR 0533), a chroma-shift `chromashift` planner
(ADR 0534), and a standalone extrastereo stereo-widen planner
(ADR 0535). The default workbench needed honest entry points
on the same clean assembly pattern used in Phase 18–32
(ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 / 0496 /
0501 / 0506 / 0511 / 0516 / 0521 / 0526 / 0531), without
adding a new inspector tab, introducing `dart:io` on Web, or
overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts inverse
telecine; 33.01 lands immediately after
`phase32InverseTelecineWidgets`. 渲染队列 already hosts
delivery fillborders; 33.02 lands immediately after
fillborders as a legal-delivery apply path, not in the prefab
area. 调色 already hosts chromanr; 33.03 lands immediately
after chromanr. 混音 already hosts aemphasis de-emphasis and
still hosts the Phase 20 dialogue-cleanup page, the Phase 29
rumble highpass tool, the Phase 30 hiss lowpass tool, and the
Phase 31 mains-hum notch tool; 33.04 lands immediately after
aemphasis as a separate stereo-widen tool and must not reuse
`aemphasis*` / `p32-emphasis-*`, `cleanup*` /
`dialogueCleanup*`, `p20-cleanup-*`, `p29-rumble-*` /
`rumbleHighpass*`, `p30-hiss-*` / `hissLowpass*`, or
`p31-hum-*` / `mainsHumNotch*`. The 预制 overflow wrapper was
left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do
not spawn FFmpeg from the workbench. Dest was at
`c1f8c0a2a70e9f8ee82253bfd164f3b0e4ad5bb3` (33.04 / ADR 0535)
with 33.01 / 33.02 / 33.03 already landed; this increment
does not re-implement those planners.

## Decision

1. **动效 tab** (after `phase32InverseTelecineWidgets`;
   isolated from `inverseTelecine*` / `p32-ivtc-*` /
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `bookendFade*` /
   `freezeHold*` / `deskewRotate*` / `expandRotate*` /
   `keystonePerspective*` / `splitEditHandle*` / `fillerCut*`
   / `speakerEnergy*`) — `ShearPlanner` plans
   `shear_horizontal` (default), `shear_vertical`, and
   `report_only` from a deterministic 320×180 / 2.000 s /
   24 fps fixture. Applied graphs are the locked labeled
   export strings
   `[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
   and
   `[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]`.
   `report_only` is an empty graph (`ok=true`). A zero-factor
   declaration yields `insufficientShearSpec` and an empty
   graph (`ok=false`); a bare `shear` and a zero-factor shear
   graph are not identity on this host and are not treated as
   applied. An out-of-range factor (`shx=3`) yields
   `invalidShearSpec` and an empty graph (`ok=false`). Never
   `rotate` / `perspective` / `enable=` or a bare `shear`.
   Session prefix `frameShear*` / widget keys `p33-shear-*`.

2. **渲染队列 / 导出交付** (after
   `phase32DeliveryFillbordersWidgets`; isolated from
   `deliveryFillborders*` / `p32-fillborders-*` /
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `deliveryOrientation*` / `deliveryFlip*` /
   `deliveryPhotosensitivity*` / `deliveryDelogo*` /
   `broadcastLegalize*` / `chapterSuggest*` / `socialFit*`)
   — `DeliveryScalePlanner` plans `scale_1920x1080`
   (`DeliveryScalePreset.workbenchDefault`), `scale_640x360`,
   and `report_only` from a 320×180 / 24 fps / 2.000 s
   fixture. Locked applied graphs always write
   `flags=lanczos,setsar=1,format=yuv420p`:
   `[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]`
   and
   `[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]`.
   `report_only` with a legal even target is an empty graph
   (`ok=true`) and does not invent a size when the empty-spec
   path omits both sides (`insufficientScaleSpec`,
   `ok=false`). An odd target (`641×360`) yields
   `invalidScaleSpec` and an empty graph; values are not
   clamped. Never a bare `scale`, `scale=W:H` without
   `flags=`, `crop` / `pad` / `zoompan` / `enable=`, or a
   same-size identity treated as applied. This is a legal
   delivery apply path and is not parked in the prefab area.
   Session prefix `deliveryScale*` / widget keys
   `p33-scale-*`.

3. **调色 tab** (after `phase32ChromanrWidgets`; isolated
   from `chromaNr*` / `p32-chromanr-*` / `denoise*` /
   `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` /
   `deblock*` / `colorspaceMatrix*` / look-match / legalize /
   tonemap prefixes) — `ChromashiftPlanner` plans
   `chroma_shift_mild` (default), `chroma_shift_strong`, and
   `report_only` from a 320×180 / 24 fps / 2.000 s fixture.
   Locked applied graphs write every key and never append
   `format=yuv420p`:
   `[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]`
   and
   `[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]`.
   `report_only` is an empty graph (`ok=true`). A missing
   shift+preset yields `insufficientChromashiftSpec` and an
   empty graph (`ok=false`). An out-of-range `cbh=256` yields
   `invalidChromashiftSpec` and an empty graph (`ok=false`).
   Never `rgbashift` / `chromanr` / `hqdn3d` / `enable=` or a
   bare `chromashift`. Session prefix `chromaShift*` /
   widget keys `p33-chromashift-*`.

4. **混音 tab** (after `phase32AemphasisWidgets`; isolated
   from `aemphasis*` / `p32-emphasis-*` / `adeclip*` /
   `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*` / `avDelay*` /
   `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` /
   `cleanup*` / `dialogueCleanup*` / `p20-cleanup-*` /
   `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*`) —
   `ExtrastereoPlanner` plans `stereo_widen_mild` (default),
   `stereo_widen_strong`, and `report_only` from a 3.000 s /
   48000 Hz / 2 ch fixture. Locked graphs are
   `[0:a]extrastereo=m=1.5:c=1[es_out]` and
   `[0:a]extrastereo=m=2.5:c=1[es_out]`. Output pad is
   `es_out`, never `aem_out` / `mhn_out` / `rhp_out` /
   `hlp_out`. `report_only` is an empty graph with
   `report_only_no_filter`. `m=1` is identity and yields
   `insufficientExtrastereoSpec` plus an empty graph; it is
   not treated as applied. A bare `extrastereo` is the
   applied default `m=2.5:c=1` and is never emitted as
   `report_only`. Non-stereo input (mono) yields
   `unsupportedChannelLayout` and an empty graph, because
   this FFmpeg binary would silently upmix mono to 2 ch.
   Never `dialoguenhance` / `stereowiden` / `enable=`. Phase
   20 cleanup, Phase 29 rumble, Phase 30 hiss, Phase 31 hum,
   and Phase 32 aemphasis titles remain present as separate
   paths. Session prefix `extraStereo*` / widget keys
   `p33-extrastereo-*`.

Session payloads use those isolated prefixes only (also
isolated from `captionBurnin*` / `phase27*` / `phase28*` /
`phase29*` / `phase30*` / `phase31*` / `phase32*` /
`expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` /
`hissLowpass*` / `deskewRotate*` / `deliveryFlip*` /
`deband*` / `rumbleHighpass*` / `keystonePerspective*` /
`deliveryDelogo*` / `colorspaceMatrix*` / `mainsHumNotch*` /
`inverseTelecine*` / `deliveryFillborders*` / `chromaNr*` /
`aemphasis*` / `cleanup*` / `dialogueCleanup*`). Chrome lives
in `phase6_workbench_panels.dart`; controller methods live at
the end of `professional_workbench_controller.dart`; hook-up
is four spread lines in `professional_workbench_panels.dart`.
Isolated coverage is in
`test/phase33_workbench_assembly_test.dart` (Phase 9–32 tests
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
  `c1f8c0a2a70e9f8ee82253bfd164f3b0e4ad5bb3` (33.04 / ADR 0535)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–33 assembly tests
    including `test/phase10_workflow_workbench_test.dart`,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **295/295**
    (32.05 baseline 291 + **4/4** in
    `phase33_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Shear `shear_horizontal` emits
    `[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
    (output 320×180); `shear_vertical` uses `shx=0:shy=0.10`;
    `report_only` empty, pixels unchanged (`ok=true`);
    zero-factor empty + `insufficientShearSpec` (`ok=false`);
    `shx=3` empty + `invalidShearSpec` (`ok=false`); never
    `rotate` / `perspective` / `enable=` / a bare `shear` in
    an applied graph.
  - Delivery scale `scale_1920x1080` emits
    `[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]`;
    `scale_640x360` uses `640:360` with the same flags /
    `setsar=1` / `format=yuv420p`; `report_only` with a legal
    even 640×360 target is an empty graph (`ok=true`); empty
    spec `insufficientScaleSpec` with an empty graph; odd
    `641×360` is `invalidScaleSpec` with an empty graph;
    never a bare `scale`, `crop` / `pad` / `zoompan` /
    `enable=`.
  - Chromashift `chroma_shift_mild` emits
    `[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]`;
    strong uses `cbh=8` / `crh=-8`; no trailing
    `format=yuv420p`; `report_only` empty (`ok=true`);
    missing shift+preset is `insufficientChromashiftSpec`
    with an empty graph; `cbh=256` is
    `invalidChromashiftSpec` with an empty graph; never
    `rgbashift` / `chromanr` / `hqdn3d` / `enable=`.
  - Extrastereo `stereo_widen_mild` emits
    `[0:a]extrastereo=m=1.5:c=1[es_out]`, output 3.000 s;
    strong uses `m=2.5:c=1`; `report_only` empty with
    `report_only_no_filter`; `m=1` empty +
    `insufficientExtrastereoSpec`; mono empty +
    `unsupportedChannelLayout`; never `dialoguenhance` /
    `stereowiden` / a bare `extrastereo` / `enable=` /
    `aem_out` / `mhn_out` / `rhp_out` / `hlp_out`. Phase 20
    cleanup title, Phase 29 rumble-highpass title, Phase 30
    hiss-lowpass title, Phase 31 hum title, and Phase 32
    aemphasis title remain present as separate paths.

  Teammate clones were left untouched at
  `/workspace/studio-p33-shear` `16dea208`,
  `/workspace/studio-p33-delivery-scale` `cca0243a`,
  `/workspace/studio-p33-chromashift` `4717c7b4`, and
  `/workspace/studio-p33-extrastereo` `9286ec54`. This commit
  writes only ADR 0536. No Phase 34 plan was written, and no
  teammates were dispatched.
