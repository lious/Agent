# ADR 0461 — Phase 18 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 18.05

## Context

Increments 18.01–18.04 delivered Web-safe contracts for a silence /
filler jump-cut planner with an FFmpeg 7.1.5 trim/concat E2E, a
broadcast and platform pre-delivery Master QC engine with Markdown
export, a video stabilization trajectory and crop-budget planner, and
a creator publish-metadata suite (chapter timestamps, platform copy
templates, and music attribution). The default workbench needed
honest entry points on the same clean assembly pattern used in
Phase 16 (ADR 0451) and Phase 17 (ADR 0456), without adding a new
inspector tab, introducing `dart:io` on Web, or overflowing desktop
or compact shells.

## Decision

1. **混音 tab** — `SilenceJumpCutPreset` exposes `podcast_tight`
   (播客紧凑), `youtube_talking_head` (YouTube 口播), and
   `interview_natural` (访谈自然呼吸). `SilenceJumpCutPlanner` plans
   a deterministic 8.000 s fixture with four silence ranges and
   reports retained-segment count, output / saved duration,
   compression ratio, and the compiled `trim` / `atrim` / `afade` /
   `concat` graph. Tighter presets keep a shorter output. This is a
   planner preview; it does not spawn FFmpeg inside the workbench.
2. **渲染队列 / 导出交付 dialog** — `MasterQcProfile` switches
   `youtube_4k_web`, `short_vertical_social`, and
   `broadcast_ebu_r128`. `MasterQcAnalyzer` grades a deterministic
   probe (mid-program black, freeze, 30 ms A/V offset, true-peak
   clipping, and an overflowing subtitle) and shows a
   `pass` / `warn` / `fail` badge, five-category issue counts, and
   a byte-stable Markdown report. The same 30 ms offset is a
   YouTube warning and a broadcast blocker. The analyzer does not
   decode media.
3. **动效 tab** — `StabilizationProfile` lists `handheld_natural`,
   `gimbal_smooth`, `locked_tripod`, and `action_fast`.
   `StabilizationTrajectoryPlanner` smooths a 60-frame jitter-plus-
   spike fixture, reporting jitter RMS reduction, required minimum
   zoom, applied zoom, overflow-alert count, and the zoom-versus-
   smoothness trade-off curve. Tight `action_fast` budgets surface
   alert frames. The planner does not warp pixels.
4. **渲染队列 / 导出交付 dialog** — The creator publish-metadata
   suite builds a valid four-chapter `00:00` block, validates a
   title / description / tag draft against `youtube_long`,
   `tiktok_short`, `instagram_reels`, or `bilibili_video`, and
   emits a CC-BY plus Royalty-Free music credit block inside a
   `CreatorPublishBundle` with a stable `sha256:` hash. It does not
   post to a platform. This increment does **not** add a new
   inspector tab.

Phase 18 controller state is named `jumpCut*` / `qc*` / `stab*` /
`publish*` so it does not collide with existing Phase 6, 16, or 17
fields.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 18 panels are engine demos driven by deterministic fixtures;
  they do not run FFmpeg, decode a master, warp pixels, or publish
  metadata.
- Directed workbench + persistence regression, package tests, Python
  guardrails, and Web / Linux debug builds were observed as follows
  (2026-12-03, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence suite
    (the 17.05 set plus the four new 18.05 assembly tests): **216/216**,
    zero RenderFlex overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`: **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 18.05 diff found no new `dart:io` imports under
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/` (the two
  pre-existing editor_ui imports in `studio_editor_ui.dart` and
  `resource_preservation_panel.dart` are unchanged) and no JS-unsafe
  int64-max literals (`0x7fff…` / `1 << 63`). Redlines held:
  `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
