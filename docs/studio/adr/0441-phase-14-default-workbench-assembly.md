# ADR 0441 — Phase 14 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 14.05

## Context

Increments 14.01–14.04 delivered Web-safe contracts for a speed-ramp retime
and optical-flow planner with FFmpeg 7.1.5 graph compilation, an HSL
qualifier plus Power Window secondary grade node, a kinetic title / 3D text
template evaluator, and an offline Frame.io-style review-comment checklist
with Markdown / CSV / EDL exports. The default workbench needed honest entry
points on the same clean assembly pattern used in Phase 10 (ADR 0419),
Phase 11 (ADR 0425), Phase 12 (ADR 0430), and Phase 13 (ADR 0436), without
introducing `dart:io` on Web or overflowing desktop or compact shells,
including the 800×600 persistence reopen path fixed in ADR 0431.

## Decision

1. **时间线 / 动效 inspector chrome** (visible on every named inspector
   tab, after the Phase 12 multicam and compound-clip strips) —
   `SpeedRampRetimePlanner` exposes 0.5× optical-flow, 2.0× nearest,
   freeze-frame, and reverse presets against a 2.000 s / 30 fps fixture.
   The compiled output duration and FFmpeg `-vf` / `-af` graphs are shown
   live. This is a planner preview; it does not spawn FFmpeg inside the
   workbench.
2. **调色 tab** — `HslQualifierSpec` chips select skin / sky / foliage /
   full-volume keys. `PowerWindowSpec` toggles circle, linear-gradient, or
   polygon windows. `QualifierCombineMode` (`and` / `or` / `subtract`) and
   invert compose a `SecondaryColorGradeNode`, which is sampled at a
   deterministic mid-skin pixel for a live mask-alpha and RGB summary.
3. **动态字幕 tab** — `KineticTitleTemplate` lists the six built-in
   bilingual presets. `KineticTitleEvaluator` plus `TitleSafeAreaSpec`
   evaluate glyph or word stagger at 0 / 50 / 100 percent of the template
   on 16:9 / 9:16 / 1:1 canvases, including the documented 9:16 clamp of a
   lower-third anchor.
4. **时间码评审批注** (same always-visible inspector chrome as 14.01) —
   `ReviewChecklistManager` seeds a two-thread fixture, supports add /
   resolve / status filters, and previews deterministic Markdown, RFC 4180
   CSV, and CMX 3600 EDL exports with a canonical hash. Export preview
   state is kept on `reviewChecklistExportPreview` so it does not collide
   with the pre-existing Phase 6 `ReviewAnnotationStore` preview. This is
   a document-layer checklist, not a cloud review service. New queue or
   interchange chrome is not added above existing enqueue / start / pause
   actions, so prior finders stay on-screen.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 14 panels are engine demos driven by deterministic fixtures; they
  do not run FFmpeg, rewrite the user's timeline, or persist a review
  journal.
- Directed workbench + persistence regression, package tests, Python
  guardrails, and Web / Linux debug builds were observed as follows
  (2026-12-03, Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **706/706**
  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence suite
    (the 13.05 set plus the four new 14.05 assembly tests): **200/200**,
    zero RenderFlex overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`: **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**
    (also exit 0 on the pre-fix tree; re-ran cleanly after the Dart2JS fix)

  The first `flutter build web --debug` failed dart2js on a JS-unsafe
  int64 sentinel in
  `packages/studio_document/lib/src/review/review_checklist_manager.dart`
  (`rangeEnd ?? 0x7fffffffffffffff`). Increment 14.05 treats a null
  `rangeEnd` as unbounded directly (`resolvedEndMs >= (rangeStart ?? 0)`)
  with no int64-max literal, which is representable under Dart2JS. A
  grep of Phase 14 `lib/` trees (`studio_document`, `studio_nle_ops`,
  `studio_color_hdr`, `studio_motion_fx`, plus `studio_editor_ui/lib`
  and `apps/studio_web/lib`) found no other `0x7fff…` or `1 << 63`
  literals. After that fix, the Web debug build exits 0.

  No new `dart:io` imports were added under `packages/studio_editor_ui/lib/`
  or `apps/studio_web/lib/` (the two pre-existing editor_ui imports in
  `studio_editor_ui.dart` and `resource_preservation_panel.dart` are
  unchanged). Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
