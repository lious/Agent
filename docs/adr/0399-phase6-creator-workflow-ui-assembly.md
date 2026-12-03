# ADR 0399 — Phase 6 Creator Workflow UI Assembly (6.09)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.09
- Baseline tip: `672f8448eae2e44441d7636b5f0020e1e2071249`

## Context

Increments 6.01–6.08 landed Web-safe core engines. Creators still needed those
capabilities inside the default four-zone Jianying-style workbench without
breaking contrast hierarchy or injecting `dart:io` into UI paths.

## Decision

Assemble Phase 6 into `packages/studio_editor_ui`:

1. **动态字幕 / 粗剪检查器** — `SilenceCandidateDetector` (energy-RMS/dBFS,
   explicitly non-ASR) + `TextBasedEditEngine` word selection with honest
   degrade codes (`TEXT_EDIT_*`); never invents ASR or word timestamps.
2. **监视器 + 动效检查器** — aspect chips (`16:9 / 9:16 / 1:1 / 4:5`),
   `PlatformSafeZoneSpec` CustomPainter overlay (Shorts / TikTok / Reels / X),
   `AutoReframePlanner` crop preview with
   `performsModelInference: false` (not generic AI subject detection).
3. **混音检查器** — YouTube (-14) / Apple Podcasts (-16) / EBU R128 (-23)
   via `PlatformLoudnessPlanner`; loudnorm plan + cache fingerprint fields;
   measurement ≠ platform review claim.
4. **品牌 tab** — Brand Kit select/apply, title-card preview, structured Diff,
   missing-font refusal (`BRAND_KIT_FONT_POLICY_MISSING`).
5. **顶栏「审片与快照」** — `ReviewAnnotationStore` + `ProjectSnapshotManager`
   with Markdown/JSON preview, structured Diff hits, one-click rollback and
   honest external-media Relink boundary.
6. **渲染队列弹窗** — `TimelineFiltergraphCompiler` `filter_complex` summary +
   `FiltergraphCoverageReport` (compiled vs unsupported); desktop can call
   `FfmpegRenderExecutor.executePlan`, Web keeps `UnavailableRenderExecutor`.

Also set `splashFactory: NoSplash.splashFactory` on
`EditingBayTokens.themeData()` so Material 3 InkSparkle’s
`ink_sparkle.frag` is not required in headless desktop/web test envs.
Phase 6 selectable chips use a NoSplash `_p6SelectChip` helper.

## Boundaries (honest)

- No ASR / speaker diarization claims for silence rough-cut.
- No generic AI subject detection for auto-reframe.
- Loudness plan is not a platform review / monetization guarantee.
- Brand Kit is not Adobe MOGRT binary compatible.
- Snapshot rollback may require external media Relink.
- Web encode path remains unavailable (honest capability note).

## Consequences

- Widget tests cover each Phase 6 interaction path (6/6).
- Engines remain the source of truth; UI never invents forbidden claims.
- Redlines and ledger counts stay untouched; Author/Committer
  `Grok Bot <grok-bot@example.invalid>`; local commit only (no push).

## Verification (local, Asia/Shanghai)

| Check | Result |
| --- | --- |
| `flutter analyze packages/studio_editor_ui apps/studio_demo apps/studio_web` | **0 issues** |
| `phase6_workbench_assembly_test.dart` | **6/6** |
| editor 定向 `test/professional` + `motion_fx_authoring` + `workbench` + `prefab` | **185/185**（含新增 6 项 Phase 6） |
| `apps/studio_demo/test`（在 app 目录） | **41/41** |
| `apps/studio_web/test`（在 app 目录） | **16/16** |
| 阶段 Python 护栏（11 模块） | **46/46** |
| `flutter build web --debug --output /tmp/studio-web-build-6.09` | exit **0**（未提交 `build/`） |
| `apps/studio_demo` `flutter build linux --debug` | exit **0**（未提交 `build/`） |
| 新增/改动 UI 代码 `dart:io` | **0** |
| `LICENSE.core` sha256 | `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`（未改） |
| SQLite `user_version` | **9**（未改） |
| 台账 `task-status.json` counts | **0/62/12/13**（未改） |
| XD `multidevice-status.json` counts | **0/8/1/1**（sha256 `7245d9b5…dd13`，未改） |
| 冻结测试 / 台账 / `LICENSE.core` / `studio_store` schema | 不在本笔 diff 中 |
