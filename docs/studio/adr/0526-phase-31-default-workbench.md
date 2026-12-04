# ADR 0526 — Phase 31 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 31.05

## Context

Increments 31.01–31.04 delivered Web-safe contracts for a
caller-driven keystone / perspective planner (ADR 0522), a
delivery delogo planner (ADR 0523), a declarative SDR colorspace
matrix planner (ADR 0524), and a standalone mains-hum notch
planner (ADR 0525). The default workbench needed honest entry
points on the same clean assembly pattern used in Phase 18–30
(ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 / 0496 /
0501 / 0506 / 0511 / 0516 / 0521), without adding a new inspector
tab, introducing `dart:io` on Web, or overflowing desktop or
compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts expand-rotate;
31.01 lands immediately after `phase30ExpandRotateWidgets`. 渲染队列
already hosts delivery photosensitivity; 31.02 lands immediately
after photosensitivity as a legal-delivery apply path, not in the
prefab area. 调色 already hosts deblock; 31.03 lands immediately
after deblock. 混音 already hosts hiss lowpass and still hosts the
Phase 20 dialogue-cleanup page and the Phase 29 rumble-highpass
tool; 31.04 lands immediately after hiss lowpass as a separate
mains-hum notch tool and must not reuse `cleanup*` /
`dialogueCleanup*`, the occupied `outdoor_wind_rumble` key,
`p29-rumble-*` / `rumbleHighpass*`, or `p30-hiss-*` /
`hissLowpass*`. The 预制 overflow wrapper was left unchanged. No
new tabs were added. `desktop_workbench_shell.dart` was not
modified. Planners do not spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase30ExpandRotateWidgets`; isolated from
   `socialFit*` / `deinterlace*` / `editTransition*` /
   `deliveryBumper*` / `chromaKey*` / `bookendFade*` /
   `freezeHold*` / `deskewRotate*` / `expandRotate*` /
   `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`) —
   `KeystonePerspectivePlanner` plans `keystone_mild`,
   `keystone_medium`, `keystone_strong`, and
   `keystonePerspectiveReportOnlyId` (wire `report_only`) from a
   deterministic 640×360 / 2.000 s / 30 fps fixture. Graphs are a
   single `perspective=x0:y0:x1:y1:x2:y2:x3:y3:interpolation:sense:eval`
   with `sense=source`, `eval=init`, default
   `interpolation=linear`, decimal corner literals (never `W` /
   `H` or `W-1` / `H-1`), and an appended `format=yuv420p`. Mild
   core is
   `perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=source:eval=init`;
   medium uses bottom inset 40 px (`x2=40` / `x3=600`); strong
   uses top 16 px + bottom 64 px. `report_only` emits an empty
   graph with `report_only_empty` (`ok=true`) and does not emit a
   default identity `perspective`. A dedicated empty-spec action
   (caller corners required, none supplied) emits an empty graph
   with `insufficientKeystoneSpec` (`ok=false`). A dedicated
   crossed-quad action emits an empty graph with
   `invalidKeystoneSpec` (`ok=false`). Output size stays 640×360.
   Never `rotate` / `transpose` / `lenscorrection`. State keys:
   `keystonePerspective*` / widget keys `p31-keystone-*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase30DeliveryPhotosensitivityWidgets`; isolated from
   `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` /
   `deliveryOrientation*` / `deliveryFlip*` /
   `deliveryPhotosensitivity*` / `broadcastLegalize*` /
   `chapterSuggest*`) — `DeliveryDelogoPlanner` plans
   `delogo_exact`, `delogo_padded_2`, `delogo_padded_4`, and
   `report_only` from a 320×180 fixture. Apply presets omit the
   four rectangle fields and use the documented E2E fixture
   `20,20,40,24`. Graphs are `delogo` only, never `show=1`,
   `enable=`, `x=-1`, `cover_rect`, privacy `boxblur` / `geq`,
   solid `drawbox`, or `fillborders`. Exact emits
   `[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]`;
   padded-2 is `x=18:y=18:w=44:h=28`; padded-4 is
   `x=16:y=16:w=48:h=32`. `report_only` with a legal rectangle
   emits an empty graph and echoes the rectangle (`ok=true`). A
   dedicated empty-spec action (`report_only` with no rectangle)
   and a dedicated invalid-rect action (`delogo_exact` with
   `x=-1`) both emit an empty graph with
   `insufficientDelogoSpec` (`ok=false`) and do not pretend the
   logo was removed. This is a legal-delivery apply path and was
   not squeezed into the prefab area. State keys:
   `deliveryDelogo*` / widget keys `p31-delogo-*`.

3. **调色 tab** (after `phase30DeblockWidgets`; isolated from
   `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` /
   `deband*` / `deblock*` / look-match / legalize / tonemap
   prefixes) — `ColorspaceMatrixPlanner` plans
   `matrix_601_525_to_709`, `matrix_601_625_to_709`,
   `matrix_709_to_601_525`, and `report_only`. Apply presets use
   the locked `colorspace` graph with key order
   `all` / `iall` / `range` / `irange` / `format` and keep
   `irange=tv:range=tv`. 601-525→709 is
   `colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`;
   601-625→709 uses `iall=bt601-6-625` (never emitted as
   `bt470bg`); 709→601-525 uses `all=smpte170m:iall=bt709`.
   `report_only` with an explicit legal matrix/range declaration
   emits an empty graph (`ok=true`). A dedicated empty-spec
   action plans `report_only` without that declaration and
   surfaces `insufficientColorspaceSpec` with an empty filter
   graph. Never `colormatrix` / `zscale` / `tonemap` / `enable=`.
   State keys: `colorspaceMatrix*` / widget keys
   `p31-colorspace-*`.

4. **混音 tab** (after `phase30HissLowpassWidgets`; isolated from
   `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` /
   `dubConform*` / `bookendAfade*` / `avDelay*` /
   `rumbleHighpass*` / `hissLowpass*` / **`cleanup*` /
   `dialogueCleanup*`**) — `MainsHumNotchPlanner` plans
   `hum_notch_50`, `hum_notch_60`, `hum_notch_50_harmonics`,
   `hum_notch_60_harmonics`, and `report_only` from a 3.000 s /
   48 kHz / 2-channel fixture. Graphs are `bandreject` only,
   Q=5, `mix=1.0`, labelled `[mhn_out]` — never the filter
   default 3000 Hz, `rhp_out` / `hlp_out`, `highpass`,
   `lowpass`, `afftdn`, `adeclick`, `adeclip`, `loudnorm`, or
   the occupied `outdoor_wind_rumble` identifier. 50 Hz emits
   `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]`;
   60 Hz uses `f=60.0`; harmonic presets chain 50/150/250 or
   60/180/300 and then label `[mhn_out]`. `report_only` emits an
   empty graph with warning `report_only_no_filter`. A dedicated
   invalid-frequency action (`fundamentalHz:3000`) emits an empty
   graph with `invalid_mains_frequency` and does not pretend a
   notch was applied. The Phase 20 dialogue-cleanup page, the
   Phase 29 rumble-highpass tool, and the Phase 30 hiss-lowpass
   tool remain on the same tab as separate tools. State keys:
   `mainsHumNotch*` / widget keys `p31-hum-*`.

Session payloads use those isolated prefixes only (also isolated
from `captionBurnin*` / `phase27*` / `phase28*` / `phase29*` /
`phase30*` / `expandRotate*` / `deliveryPhotosensitivity*` /
`deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` /
`deband*` / `rumbleHighpass*` / `cleanup*` /
`dialogueCleanup*`). Chrome lives in
`phase6_workbench_panels.dart`; controller methods live at the
end of `professional_workbench_controller.dart`; hook-up is four
spread lines in `professional_workbench_panels.dart`. Isolated
coverage is in `test/phase31_workbench_assembly_test.dart` (Phase
30 tests were not rewritten).

## Consequences

- No new inspector tab. The 预制 overflow wrapper and
  `desktop_workbench_shell.dart` were left unchanged.
- No new `dart:io` in `packages/studio_editor_ui/lib` or
  `apps/studio_web/lib`. No JS-unsafe int64-max literals.
  `LICENSE.core` / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched. Public counts stay 0/62/12/13
  (XD 0/8/1/1).
- Independent verification on dest HEAD
  `8ff111d3b7f73be596bba98d26413a71b0336e7b` (31.04 / ADR 0525)
  in `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–31 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **287/287**
    (30.05 baseline 283 + **4/4** in
    `phase31_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Keystone `keystone_mild` core
    `perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=source:eval=init`
    (output 640×360); medium `x2=40` / `x3=600`; strong
    `x0=16` / `x1=624` / `x2=64` / `x3=576`; `report_only`
    empty, pixels unchanged (`report_only_empty`, `ok=true`);
    empty spec empty + `insufficientKeystoneSpec` (`ok=false`);
    crossed quad empty + `invalidKeystoneSpec` (`ok=false`);
    never `rotate` / `transpose` / `lenscorrection` / `W-1` /
    `639`.
  - Delogo `delogo_exact` emits
    `[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]`;
    padded-2 `x=18:y=18:w=44:h=28`; padded-4
    `x=16:y=16:w=48:h=32`; `report_only` empty graph with an
    echoed legal rectangle; empty / `x=-1` specs
    `insufficientDelogoSpec` with empty graph; never `show=1` /
    `enable=` / `x=-1` in an applied graph / `cover_rect` /
    `boxblur` / `geq` / `drawbox` / `fillborders`.
  - Colorspace `matrix_601_525_to_709` emits
    `colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`;
    601-625 uses `iall=bt601-6-625` (never `bt470bg`);
    709→601-525 uses `all=smpte170m:iall=bt709`;
    `report_only` empty with an echoed legal declaration; empty
    spec `insufficientColorspaceSpec` with empty graph; never
    `colormatrix` / `zscale` / `tonemap` / `enable=`.
  - Hum `hum_notch_50` emits
    `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]`,
    output 3.000 s; 60 Hz / 50-harmonic / 60-harmonic graphs as
    planned; `report_only` empty with `report_only_no_filter`;
    invalid 3000 Hz empty + `invalid_mains_frequency`; never
    `f=3000` on an applied graph / `rhp_out` / `hlp_out` /
    `highpass` / `lowpass` / `outdoor_wind_rumble`. Phase 20
    cleanup title, Phase 29 rumble-highpass title, and Phase 30
    hiss-lowpass title remain present as separate paths.
