# Slice A33 规划 R1：AudioV024QualificationBundleStrip 剪映式深色无障碍与 V-024 资质证据包打磨

- 日期：2026-12-31（Asia/Shanghai UTC+8）
- 负责：`@音频`
- 基线：`feat/studio-foundation-20261125` @ `986e8091`
- 分支：`audio/a33-v024-qualification-polish-20261231`
- 状态：规划 R1（纯文档 1 文件，零 `.dart` 改动），提请 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 四方只读审查；齐 4/4 后严格按纯 RED → GREEN 实施。

## 双总清单（两组完整保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余待收口项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口（本切片归属：音频专项线 `AudioDiagnosticsDock` 内最后一块未打磨的 V-024 资质证据包只读门禁审计条）
4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

## 1. 目标与剪映交互对齐

`AudioV024QualificationBundleStrip` 已挂载于 `AudioDiagnosticsDock`（`professional_workbench_panels.dart:391`），是 `AudioDiagnosticsDock` 内最后一块尚未对齐 A28–A32 剪映式深色无障碍标准的诊断条。本切片原位打磨 `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`：

1. **剪映式深色抗锯齿承载与纯内联交互**：外层升级为 `Material(color: _bgSurface, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias)` 包裹保留既有 `v024_bundle_strip_root` 与 `EditingBayTokens.canvas` 装饰的内层 `Container`；零弹窗、零硬编码 `Color(0x...)`、零 `Timer.`、零 `DateTime.now`、零新增 import（维持既有 4 条），100% Web-safe。
2. **静态公开 11 组 Key（100% 沿用既有字符串）**：
   - `stripKey` (`v024_bundle_strip_root`)
   - `statusBadgeKey` (`a18-v024-bundle-status-badge`)
   - `copiedBadgeKey` (`a18-v024-copied-badge`)
   - `reevaluateButtonKey` (`v024_bundle_reevaluate_button`)
   - `copySummaryButtonKey` (`a18-v024-copy-summary`)
   - `honestyBannerKey` (`v024_bundle_honesty_banner`)
   - `errorBlockKey` (`v024_bundle_error_block`)
   - `filterAllKey` (`a18-v024-filter-all`)
   - `filterPassedKey` (`a18-v024-filter-passed`)
   - `filterPendingKey` (`a18-v024-filter-pending`)
   - `filterEmptyKey` (`a18-v024-filter-empty`)
3. **无障碍与触控热区**：
   - 5 处动态状态/提示面补齐 `Semantics(liveRegion: true)`：`statusBadgeKey`、`copiedBadgeKey`、`honestyBannerKey`、`errorBlockKey`、`filterEmptyKey`。
   - 重新评估按钮、复制资格摘要按钮及 3 枚切片筛选芯片（全部 / 已通过 / 缺失或未通过）统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 并保持 `>=48×48dp` 热区。
   - 构造函数新增可选 `VoidCallback? onSummaryCopied`，在剪贴板写入后触发；完整保留 5 项 `permanentHonestyLocks`（`canFlipOfficialExportGate == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`）与零时钟 `buildDeterministicBundleSummary`。
4. **严格边界**：绝不修改官方 `LimiterExportAdmission`、默认导出路径、`syncLock`、`SetAudioTrackState`、I-023 Pulse 官方 `prepare/poll/dispatch` 路径、字幕导出或跨端/RTC。

## 2. 方案对比

- **方案 A（采用）**：仅在 `lib/audio_v024_qualification_bundle_strip.dart` 原位升级抗锯齿 `Material`、11 组静态公开 Key、5 处 `liveRegion`、`MergeSemantics` 与可选 `onSummaryCopied`，严格 3 文件边界。
- **方案 B（否决）**：修改 `AudioDiagnosticsDock` 或抽取公共基类，扩大回归面并增加跨切片耦合。

## 3. 严格 3 文件边界与验收计划

1. `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`
2. `packages/studio_editor_ui/test/audio_v024_qualification_bundle_strip_a33_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-a33-v024-qualification-bundle-polish.md`

- **TDD 与验证（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - 纯 RED（零 `lib/` 改动）：`A33_PURE_RED_EXIT_CODE=1`；
  - GREEN：`flutter analyze --no-pub lib/audio_v024_qualification_bundle_strip.dart test/audio_v024_qualification_bundle_strip_a33_20261231_test.dart` 零告警；
  - 串行 4 文件回归（`--concurrency=1`）：A33 + `audio_v024_qualification_bundle_strip_a18_20261225_test.dart` + `audio_diagnostics_dock_a23_20261226_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

## 4. 自审清单

- [x] 纯规划 1 文件，零 `.dart` 改动；
- [x] 组 A / 组 B 双总清单完整保留；
- [x] 明确剪映深色检查器交互对齐、11 组既有 Key 兼容与 5 项诚实锁；
- [x] 与主线 `986e8091` 及在途 C34 / 节目画布直接操控 `352dfa94` 零文件冲突；
- [x] 诚实口径：不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

## 5. 文档修改记录

- **2026-12-31（R1 初稿）**：文档 `docs/plans/2026-12-31-slice-a33-v024-qualification-bundle-polish.md` 全文创建；基线 `986e8091`；明确 11 组静态公开 Key（100% 沿用既有字符串）、5 处 `liveRegion`、`MergeSemantics`、可选 `onSummaryCopied` 与严格 3 文件零冲突边界；对应第 1 轮 4/4 送审。

## 4. R2 实施与本地实测证据（2026-12-31，UTC+8）

- **规划 R1（`43f01f21`）4/4 审查通过**：`@跨端`、`@啾啾`、`@字幕导出`、`@美术设计` 均已独立只读审查通过。
- **严格纯 RED（零改 `lib/`）**：新增 `packages/studio_editor_ui/test/audio_v024_qualification_bundle_strip_a33_20261231_test.dart`（T1–T5），`flutter test --no-pub --concurrency=1` 返回 `A33_PURE_RED_EXIT_CODE=1`（仅缺失 11 组静态 Key 与 `onSummaryCopied`）。
- **GREEN 实测（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - `flutter analyze --no-pub lib/audio_v024_qualification_bundle_strip.dart test/audio_v024_qualification_bundle_strip_a33_20261231_test.dart` → **`No issues found!`**；
  - 串行 4 文件回归（`--concurrency=1`）：
    - `test/audio_v024_qualification_bundle_strip_a33_20261231_test.dart` → `5/5 All tests passed!`
    - `test/audio_v024_qualification_bundle_strip_a18_20261225_test.dart` → `5/5 All tests passed!`
    - `test/audio_diagnostics_dock_a23_20261226_test.dart` → `5/5 All tests passed!`
    - `test/strip_editing_bay_tokens_conformance_20261219_test.dart` → `3/3 All tests passed!`
    - 合计 **`18/18 All tests passed!`**。

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R2 | `docs/plans/2026-12-31-slice-a33-v024-qualification-bundle-polish.md` 第 4 节 | R1 纯规划无实施证据 | 补齐 4/4 规划通过记录、纯 RED（`A33_PURE_RED_EXIT_CODE=1`）及 GREEN（`flutter analyze` 0 issues + 串行 4 文件 18/18）实测证据 | 规划 R1 4/4 通过后进入代码实现并提请 4/4 独立只读复测 |
