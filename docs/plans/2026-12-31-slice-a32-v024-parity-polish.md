# Slice A32 规划 R1：AudioV024ParityDiagnosticsStrip 剪映式深色无障碍与 V-024 对等诊断打磨

- 日期：2026-12-31（Asia/Shanghai UTC+8）
- 负责：`@音频`
- 基线：`feat/studio-foundation-20261125` @ `4a58b590`
- 分支：`audio/a32-v024-parity-polish-20261231`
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
3. 音频 / 字幕 / 跨端三条专项线收口（本切片归属：音频专项线 V-024 自动化与手动增益一致度只读诊断条）
4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

## 1. 目标与剪映交互对齐

`AudioV024ParityDiagnosticsStrip` 已挂载于 `AudioDiagnosticsDock`（`professional_workbench_panels.dart:391`）。本切片对照剪映深色专业检查器习惯与 A28–A31 统一标准，补齐抗锯齿圆角容器、静态公开 Key、5 处 `Semantics(liveRegion: true)`、按钮与筛选芯片 `MergeSemantics + Semantics(button, enabled, selected)` 及可选 `onSummaryCopied` 回调：

1. **剪映式深色单页内联承载**：外层使用 `Material(color: _bgSurface, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias)` 包裹保留既有 `stripKey` 与 `EditingBayTokens.canvas` 装饰的内层 `Container`；零弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）、零硬编码 `Color(0x...)`、零 `Timer.`、零 `DateTime.now`。
2. **静态公开 Key（100% 沿用既有 Key 值）**：
   - `stripKey` (`audio-v024-parity-diagnostics-strip`)
   - `honestyBannerKey` (`v024-parity-honesty-banner`)
   - `runButtonKey` (`v024-parity-run-button`)
   - `copySummaryButtonKey` (`a22-v024-parity-copy-summary`)
   - `copiedBadgeKey` (`a22-v024-parity-copied-badge`)
   - `statusBadgeKey` (`a22-v024-parity-status-badge`)
   - `errorBannerKey` (`a22-v024-parity-error-banner`)
   - `filterAllKey` (`a22-v024-parity-filter-all`)
   - `filterFailedKey` (`a22-v024-parity-filter-failed`)
   - `filterPassedKey` (`a22-v024-parity-filter-passed`)
   - `filterEmptyKey` (`a22-v024-parity-filter-empty`)
3. **无障碍与触控热区**：
   - 5 处动态状态/提示面补齐 `Semantics(liveRegion: true)`：`honestyBannerKey`、`copiedBadgeKey`、`statusBadgeKey`、`errorBannerKey`、`filterEmptyKey`。
   - 运行诊断按钮、复制只读摘要按钮及 3 枚场景筛选芯片（全部 / 仅未通过 / 仅通过）统一 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 与 `>=48×48dp` 触控热区。
   - 构造函数新增可选 `VoidCallback? onSummaryCopied`，在剪贴板写入后触发；保留零时钟 `buildDeterministicParitySummary` 与全部 5 项 `permanentHonestyLocks`（`defaultExportUsesLimiter=false`、`v024OfficialGateFlipped=false`、`verifiedOnLinuxCpuOnly=true`、`canFlipOfficialExportGate=false`、`i023Closed=false`）。
4. **严格边界**：不触碰官方 `LimiterExportAdmission`、默认导出路径、`syncLock`、`SetAudioTrackState`、I-023 Pulse 官方 `prepare/poll/dispatch` 路径、字幕导出或跨端/RTC。

## 2. 方案对比

- **方案 A（采用）**：仅在 `lib/audio_v024_parity_diagnostics_strip.dart` 原位升级外层抗锯齿 `Material`、静态 Key、5 处 `liveRegion`、`MergeSemantics` 与 `onSummaryCopied`，零新增 import，100% Web-safe，严格 3 文件边界。
- **方案 B（否决）**：抽离公共音频诊断条基类或修改 `AudioDiagnosticsDock`，会扩大变更面并与其它切片形成耦合。

## 3. 严格 3 文件边界与验收计划

1. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`
2. `packages/studio_editor_ui/test/audio_v024_parity_diagnostics_strip_a32_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-a32-v024-parity-polish.md`

- **TDD 与验证（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - 纯 RED（零 `lib/` 改动）：`A32_PURE_RED_EXIT_CODE=1`；
  - GREEN：`flutter analyze --no-pub lib/audio_v024_parity_diagnostics_strip.dart test/audio_v024_parity_diagnostics_strip_a32_20261231_test.dart` 零告警；
  - 串行 4 文件回归（`--concurrency=1`）：A32 + `audio_v024_parity_diagnostics_strip_a22_20261225_test.dart` + `audio_diagnostics_dock_a23_20261226_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

## 4. 自审清单

- [x] 仅含 1 份规划文档，零 `.dart` 改动；
- [x] 组 A / 组 B 双总清单完整保留；
- [x] 明确写出剪映深色检查器交互对齐与 5 项诚实锁；
- [x] 与在途 A31 / 快捷键 / 素材箱低高度滚动 / PEC 规划零文件冲突；
- [x] 诚实口径：不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

## 5. 文档修改记录

- **2026-12-31（R1 初稿）**：文档 `docs/plans/2026-12-31-slice-a32-v024-parity-polish.md` 全文创建；基线 `4a58b590`；明确 11 组静态公开 Key（100% 沿用既有 Key）、5 处 `liveRegion`、`MergeSemantics`、可选 `onSummaryCopied` 与严格 3 文件零冲突边界；对应第 1 轮 4/4 送审。

## 6. R2 实施与验收实证（2026-12-31，4/4 规划审批通过后）

- **4/4 规划 R1（`d59c9b94`）审批记录**：`@啾啾`、`@美术设计`、`@字幕导出`、`@跨端` 四方只读审查全部通过 ✅。
- **纯 RED → GREEN 实证（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - 纯 RED（零 `lib/` 改动，仅写入 `test/audio_v024_parity_diagnostics_strip_a32_20261231_test.dart`）：`A32_PURE_RED_EXIT_CODE=1`。
  - GREEN：`flutter analyze --no-pub lib/audio_v024_parity_diagnostics_strip.dart test/audio_v024_parity_diagnostics_strip_a32_20261231_test.dart` → `No issues found!`。
  - 串行 4 文件回归（`--concurrency=1`）：A32 `5` + A22 `5` + A23 `5` + EditingBayTokens `3` → `18/18 All tests passed!`。

### 文档修改记录（R2 增补）
- **文档 / 章节**：`docs/plans/2026-12-31-slice-a32-v024-parity-polish.md`（新增第 6 节「R2 实施与验收实证」与本节修改记录）。
- **改前**：R1 处于「待 4/4 只读审查」，尚未开始编码。
- **改后**：补录 4/4 规划审批记录与纯 RED → GREEN 实证；落实 `@啾啾` 审查备注完整保留既有 `v024-parity-scenario-list` 列表 Key 及全部 10 组既有 Key，新增 `errorBannerKey`（`a22-v024-parity-error-banner`）内联错误卡与 5 处 `Semantics(liveRegion: true)`。
- **对应审核轮次**：规划 R1（`d59c9b94`）齐 4/4 后实施入库，提请 4/4 独立只读代码复测。
