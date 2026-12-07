# ADR 0551 — Phase 36 default workbench assembly

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 36.05

## Context

Increments 36.01–36.04 delivered Web-safe finisher-bake
planners for motion (ADR 0547), delivery geometry (ADR 0548),
color (ADR 0549), and audio (ADR 0550). Editors still needed a
single honest entry on the default workbench that composes those
domain bakers into export-bound video/audio graphs and extends
the render-queue fingerprint so the same codec preset with a
different bake cannot hit an old cache. The assembly follows
Phase 35.05 / ADR 0546: no new inspector tab, no
`desktop_workbench_shell.dart` change, no prefab overflow change,
no `dart:io` on Web, and planners never spawn FFmpeg from the
workbench.

Dest was at `f70ce7595bfc865382b0aa3c6a2d4a4ce8064920` (36.04 /
ADR 0550) with 36.01–36.03 already landed. This increment does
not re-implement those planners. Only ADR 0551 is created here.

## Decision

1. **渲染队列 / 导出交付** (immediately after Phase 35 delivery
   black pad `phase35DeliveryBlackPadWidgets`) — hang a
   「成片精修烘焙」 panel. Prefixes: `finisherBake*` /
   `p36-bake-*`.
2. Default one-click chain (each domain toggleable):
   - Video: `motion_bake_smartblur_mild` (can turn off) +
     `color_bake_colorhold_red` / segment `colorhold_red` +
     `delivery_bake_crop_then_black_1s` (crop can turn off,
     leaving only `pad_black_1s`)
   - Audio: `audio_bake_dynaudnorm_mild_then_apad_1s` (can turn
     off)
3. Workbench stitches video domain graphs in order
   **motion → color → delivery**, rewriting intermediate pads to
   unique `d{i}_*` / `fb*` labels with a single `[vout]` terminus.
   Audio is planned separately and must end at a single
   `[aout]` (never leave both `ap_out` and `dn_out`).
4. Session payload key is `finisherBake`. Render-queue
   `fingerprintFor` / `pinnedParameters` include the bake video
   and audio graphs so the same H.264 preset with a different
   bake yields a different fingerprint.
5. Isolation: do not overwrite `deliveryBlackPad*` /
   `p35-tpad-*`, `smartBlur*` / `p35-smartblur-*`, `colorHold*` /
   `p35-colorhold-*`, `audioPad*` / `p35-apad-*`, or Phase 9–34
   prefixes. Mixer must still show `p20-cleanup-title`,
   `p29-rumble-title`, `p30-hiss-title`, `p31-hum-title`, and
   Phase 32–35 titles.

Locked graphs honored by the default plan:

- motion mild:
  `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
- colorhold_red sandwich:
  `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
- delivery crop then black 1s:
  `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`
- audio mild then apad 1s:
  `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`

## Consequences

Independent verification on dest after this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
  0 issues
- Directed workbench suite from `packages/studio_editor_ui`
  (including `test/phase10_workflow_workbench_test.dart` and
  `test/phase36_workbench_assembly_test.dart`): **307+**
  (35.05 baseline 303 + Phase 36 cases)
- `flutter test` in `apps/studio_web`: **16/16**
- `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
  **44/44**
- Web debug build (`apps/studio_web`) and Linux
  `apps/studio_demo` debug build: exit 0

Fingerprint coverage: same `ExportPreset.h264`, different bake
toggles → different `fingerprintFor` and different
`pinnedParameters['finisherBakeVideo']`.

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io` in
`packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`; no
unsafe int64 literals; public 87-task counts `0/62/12/13`
untouched; frozen tests / remainingAcceptance / SQLite
`user_version` / `freeze_hold` / `ai_pipeline_render_compiler`
untouched. I-060 / V-024 not marked complete. Teammate clones
left untouched. No Phase 37 plan written; no teammates
dispatched.
