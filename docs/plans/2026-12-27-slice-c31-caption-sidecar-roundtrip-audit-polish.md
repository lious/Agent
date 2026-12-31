# Slice C31 规划 R1：`CaptionSidecarRoundtripAuditStrip` 剪映式深色往返保真度审计与无障碍打磨

- **负责助手**：`@字幕导出`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c31-20261227` · `caption/c31-sidecar-roundtrip-audit-polish-20261227` · 基线 `3b841f31`（`origin push=DISABLED`，齐 4/4 前不编码、零 `.dart` 改动）
- **目标文件（严格 3 文件边界，与主线及在途 C30 / M39 / A28 / B6 / U12 零文件冲突）**：
  1. `packages/studio_editor_ui/lib/caption_sidecar_roundtrip_audit_strip.dart`（主壳直挂于 `CaptionDeliveryDiagnosticsDock` 第 735 行，零新增 import，100% Web-safe）
  2. `packages/studio_editor_ui/test/caption_sidecar_roundtrip_audit_c31_20261227_test.dart`（新增 T1–T5）
  3. `docs/plans/2026-12-27-slice-c31-caption-sidecar-roundtrip-audit-polish.md`（本规划与 R2 实证）

## 一、全项目双总清单保留（原样锚定）
- **组 A（总控核心能力）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试。
- **组 B（专项与验收线）**：1. 时间线预览与导出一致 PEC；2. 美术设计与商业化 UI 工作台；3. 音频/字幕/跨端三条专项线收口；4. 六端全量可视化交互测试。
- **本切片归属**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（字幕专项线收口 — I-010 SRT/WebVTT/ASS 往返保真度与非整数帧时间码量化漂移审计）**。

## 二、剪映（CapCut）交互逻辑与本切片设计
1. **剪映式深色内联审计工作台（零弹窗、零模态）**：
   - 对齐剪映专业版字幕导出/往返检查面板的深色层次与即时内联反馈：外层容器与指标卡、阻断卡、逐条漂移明细卡、空筛选卡、告警卡统一升级为 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 令牌（`canvas` / `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary`），零硬编码 `Color(0x...)`，不弹 `showDialog` / `AlertDialog` / `SnackBar`。
   - 保持单屏内完成“切换格式（SRT / WebVTT / ASS）→ 立即重算并高亮当前三态徽章（已阻断 / 可导出精确无损 / 可导出非无损）→ 切换筛选（全部 / 仅漂移差异 / 精确无损）→ 重新审计或一键复制确定性摘要”的剪映直觉流。
2. **100% 既有构造与 Key 兼容 + 静态公开 Key**：
   - 完整保留 `CaptionSidecarRoundtripAuditStrip` 既有构造签名（仅追加可选 `ValueChanged<String>? onSummaryCopied`）与全部既有 Key 字符串。
   - 静态公开 `statusBadgeKey`、`copiedBadgeKey`、`rerunButtonKey`、`copySummaryButtonKey`、`filterAllKey`、`filterDriftedKey`、`filterExactKey`、`filterEmptyKey`、`blockingIssuesKey`、`warningsListKey`、`honestyNoticeKey`，以及 `formatChipKey(doc.CaptionFormat format)` 与 `cueDiffItemKey(String cueId)`。
3. **无障碍实时播报与 >=48×48dp 触控热区**：
   - 为 `statusBadgeKey`、`copiedBadgeKey`、`blockingIssuesKey`、`filterEmptyKey`、`warningsListKey` 统一补齐 `Semantics(liveRegion: true)`，确保读屏实时播报三态结果、复制成功、fail-closed 阻断项、筛选空态与边车告警。
   - 为 3 枚格式芯片、3 枚筛选芯片及 `重新审计往返保真度` / `复制审计摘要` 按钮统一补齐 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 与 `>=48×48dp` 触控热区（`EditingBayTokens.minTouch`）。
4. **6 项永久诚实锁与无 `Timer.` 多路复位**：
   - 静态公开 `permanentHonestyLocks`（`burnedIntoMp4OrPreview: false`、`claimsArbitraryAssLosslessRoundtrip: false`、`hasAnyRealDeviceVerification: false`、`sixPlatformVerified: false`、`previewExportConsistent: false`、`i023Closed: false`），由其驱动零时钟 `buildDeterministicAuditSummaryText(report)`，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。
   - 复制摘要触发 `onSummaryCopied`，并在格式切换、重新审计、筛选切换及 `didUpdateWidget` 时无 `Timer.` 自动复位 `_copiedSummary`。

## 三、纯 RED → GREEN 验证矩阵（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）
- **纯 RED**：先仅新增 `test/caption_sidecar_roundtrip_audit_c31_20261227_test.dart`（T1–T5：静态公开 Key 与 `liveRegion`；格式/筛选芯片与操作按钮 `MergeSemantics`/`selected`/`>=48×48dp`；6 项 `permanentHonestyLocks` + `onSummaryCopied` + 多路无 `Timer.` 复位；`390×844` / `768×1024` / `1280×800` 三视口零溢出零弹窗；静态 Web-safe/红线/`Clip.antiAlias` 守卫），零改动 `lib/` 确认红灯（`exit_code=1`）。
- **GREEN 串行 4 文件回归**（已核实路径均存在于 `3b841f31`）：
  1. `test/caption_sidecar_roundtrip_audit_c31_20261227_test.dart`（新增 5 项）
  2. `test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart`（既有 5 项）
  3. `test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart`（既有 4 项）
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（既有 3 项）
- **诚实声明**：本切片验收仅限云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 四、文档修改记录
- **R1（2026-12-27，初始规划提交）**：新建 `docs/plans/2026-12-27-slice-c31-caption-sidecar-roundtrip-audit-polish.md`，基于主线 `3b841f31` 完成组 A/B 锚定、剪映交互对齐、无障碍与 6 项诚实锁规划、纯 RED → GREEN 矩阵与严格 3 文件零冲突边界定义，提请 4/4 只读审查。
- **R2（2026-12-27，4/4 审查通过后纯 RED → GREEN 实证）**：
  - 4/4 规划审查通过：`@啾啾`、`@美术设计`、`@跨端`、`@音频`。
  - 改前：规划 R1 仅含设计，其中第 3 节误记 `test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart` 为 4 项（实际为 3 项）。
  - 改后：纯 RED（仅新增 `test/caption_sidecar_roundtrip_audit_c31_20261227_test.dart`，零 `lib/` 改动）→ `C31_PURE_RED_EXIT_CODE=1`；GREEN（严格 3 文件，零新增 import，100% Web-safe）→ `flutter analyze --no-pub lib/caption_sidecar_roundtrip_audit_strip.dart test/caption_sidecar_roundtrip_audit_c31_20261227_test.dart` 为 `No issues found!`，串行 4 文件回归（C31 `5` + C15 `5` + `test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart` `3` + EditingBayTokens `3`）→ `16/16 All tests passed!`。
