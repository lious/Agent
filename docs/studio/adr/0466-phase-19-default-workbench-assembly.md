# ADR 0466 — Phase 19 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 19.05

## Context

Increments 19.01–19.04 delivered Web-safe contracts for a multicam
timecode and audio-envelope sync engine with an FFmpeg 7.1.5
alignment E2E, a highlight-reel hook planner with a trim/atrim/concat
E2E, a proxy transcode policy and cache lifecycle manager, and an
export bitrate / quality tradeoff planner. The default workbench
needed honest entry points on the same clean assembly pattern used
in Phase 17 (ADR 0456) and Phase 18 (ADR 0461), without adding a new
inspector tab, introducing `dart:io` on Web, or overflowing desktop
or compact shells.

## Decision

1. **混音 tab** — `MulticamSyncStrategy` exposes `timecode_first`
   (时间码优先), `audio_waveform_xcorr` (音频互相关), and
   `hybrid_verify` (混合校验). `MulticamSyncEngine` aligns a
   deterministic 3-camera, 6.000 s fixture (reference `cam_a`,
   `cam_b` +600 ms / 18 frames, `cam_c` −300 ms / −9 frames at
   30 fps) and reports per-camera offset ms / frames / confidence
   plus the common overlap window (5100 ms under timecode-first).
   This is a planner preview; it does not spawn FFmpeg inside the
   workbench.
2. **动效 tab** — `HighlightReelConfig` lists `tiktok_30s_hook`,
   `youtube_shorts_60s`, and `trailer_90s_arc`, with a 钩子置顶
   toggle. `HighlightReelPlanner` scores a four-candidate fixture
   into a Hook → Build → Climax → CTA reel, reporting duration,
   source coverage, budget utilization, and the compiled
   `trim` / `atrim` / `concat` graph. Pinning crops the golden
   hook; unpinning leaves `hasPinnedHook` false. The planner does
   not spawn FFmpeg.
3. **Left Project / Media pane (预制 tab)** —
   `ProxyTranscodePolicy` switches `half_res_h264_fast`,
   `quarter_res_mobile_edit`, and `prores_proxy_1080p`.
   `ProxyTranscodePlanner` classifies a four-asset fixture as
   skip / reuse / generate / rebuild, and `CacheLifecycleManager`
   dry-runs a 15 MB / 7-day policy that evicts an orphan, a
   TTL-expired proxy, and an LRU preview while never touching
   pinned, open-project, or locked-asset entries. The media-pane
   header (insert/overwrite, Phase 17 relink, and this block) is
   wrapped in a `Flexible` + `SingleChildScrollView` so the
   readout cannot overflow the 1600×1100 assembly viewport. This
   is a dry run; it does not write cache files.
4. **渲染队列 / 导出交付 dialog** — `ExportBudgetPreset` lists
   `discord_25mb`, `email_50mb`, `tiktok_vertical_1080p`,
   `youtube_4k_hdr`, and `archive_master_prores`, with scene
   chips for `static_talking_head`, `standard_vlog`, and
   `high_motion_gaming`. `ExportBudgetPlanner.compare` plans a
   180 s 4K60 source, shows bitrate / resolution / fps, a 0–100
   quality score, a VMAF *proxy* interval, a 2-pass suggestion,
   and a side-by-side H.264 / H.265 / AV1 (or ProRes) comparison.
   Tight Discord gaming budgets downscale or drop frame rate and
   recommend 2-pass; talking-head scores higher at the same cap;
   generous YouTube 4K HDR need not use 2-pass. The planner does
   not encode. This increment does **not** add a new inspector
   tab.

Phase 19 controller state is named `sync*` / `highlight*` /
`proxy*` / `cache*` / `export*` so it does not collide with
existing Phase 6, 17, or 18 fields.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 19 panels are engine demos driven by deterministic
  fixtures; they do not run FFmpeg, write proxies, evict real
  cache, or encode a deliverable.
- Directed workbench + persistence regression, package tests,
  Python guardrails, and Web / Linux debug builds were observed
  as follows (2026-12-04, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence
    suite (`test/workbench`, `test/professional`, `test/prefab`,
    the Phase 10–19 assembly tests, `proxy_prerender_workbench_test.dart`,
    `qa_erase_workbench_panel_test.dart`, and
    `ai_workbench_action_ui_test.dart`, including the four new
    19.05 assembly tests): **239/239**, zero RenderFlex overflow
    at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 19.05 diff found no new `dart:io` imports
  under `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`
  (the two pre-existing editor_ui imports in `studio_editor_ui.dart`
  and `resource_preservation_panel.dart` are unchanged) and no
  JS-unsafe int64-max literals (`0x7fff…` / `1 << 63`). Redlines
  held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
