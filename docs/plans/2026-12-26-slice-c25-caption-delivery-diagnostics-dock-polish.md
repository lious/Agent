# Slice C25 规划 R1：`CaptionDeliveryDiagnosticsDock` 剪映式四态总览徽标、分区筛选与无障碍语义打磨

> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；**严守外挂字幕零烧录**（`burnInToMp4OrPreview=false`）与 **ASR 永不覆盖手改**（`asrOverwritesManualEdits=false`）。

---

## 一、总规划双清单对齐（保留组 A + 组 B 完整映射）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**：本切片聚焦 `CaptionDeliveryDiagnosticsDock` 只读交付/审计宿主展示层，不修改命令逆操作矩阵。
2. **Agent 时间线路由**：不修改 `agent_approval_diff_card.dart` 与 Agent 能力路由表。
3. **跨端工程互通与归档**：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或 XD10 协议。
4. **后台任务中心**：不修改后台任务队列与调度器。
5. **全量测试**：本切片新增 C25 T1–T5 并串行回归既有 `CaptionDeliveryDiagnosticsDock` 单测 + `EditingBayTokens` Conformance（全量测试继续保持敞口）。

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**：诚实锁定 `previewExportConsistent=false`，不夸大一致性结论。
7. **美术设计与商业化 UI 工作台**：严格使用既有 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusInfo`/`textPrimary`/`textSecondary`/`cardRadius`/`minTouch`），零硬编码 `Color(0x...)`，不修改 `workbench_editing_bay_theme.dart`。
8. **音频/字幕/跨端三条专项线收口**：**本切片 C25 直接推进字幕导出专项线（I-010）在桌面/移动主壳 `ProfessionalInspector`（“动态字幕”页签）已挂载的 9 项交付与审计宿主 `CaptionDeliveryDiagnosticsDock` 剪映式状态总览、分区筛选与无障碍语义闭环**。
9. **六端全量可视化交互测试**：本切片仅提供云端 Linux 1280×800 / 390×844 / 844×390 三视口零溢出与 `>=48×48dp` 触控单测，不宣称六端真机验收。

---

## 二、现状核对与剪映（CapCut / Jianying）交互对齐

核对主线 `f5bd075e` 上 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`（520 行），当前已承载 9 项外挂字幕交付与审计子条并具备 `studio.caption.delivery.evidence.v1` 确定性 JSON 证据导出，但对照剪映专业检查器交互习惯仍有四处可打磨缺口：
1. **缺少剪映式四态语义状态徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：折叠头与展开区缺少一眼可读且读屏自动播报的状态总览徽标，用户无法即时分辨当前是「暂无证据 / 9/9 全就绪 / 含导入/ASR 部分就绪 / 部分就绪」。
2. **9 项子条缺少剪映式分区筛选芯片**：当展开 9 项子条时在窄屏（390×844 / 844×390）需长距离滚动；按剪映检查器分区习惯拆分为「全部 / 导出与交付（4）/ 往返与双语（2）/ 导入与 ASR（3）」四枚高对比深色筛选芯片，只做客户端视图聚焦，**绝不伪造缺失工件**；当前分区无真实工件时展示 `filterEmptyKey` 诚实空态引导卡。
3. **芯片与操作按钮缺少 `MergeSemantics + Semantics(button: true, selected)` 统一无障碍语义**：折叠头、分区筛选芯片及 JSON 切换/复制按钮需统一暴露语义状态与 `>=48×48dp` 触控目标。
4. **`_copiedNoticeVisible` 缺少无 `Timer` 多路自动复位与公开 `permanentHonestyLocks`**：复制提示目前未在折叠/切换 JSON/切换筛选/输入 `data` 变化时自动复位，也未包裹 `Semantics(liveRegion: true)`；底部 6 项诚实锁未暴露为可静态审计的 `permanentHonestyLocks` 常量。

---

## 三、Slice C25 精确边界与设计（编码阶段严格 3 文件，零新增 import，100% Web-safe）

### 修改文件清单（仅限 3 文件）
1. `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`
2. `packages/studio_editor_ui/test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-c25-caption-delivery-diagnostics-dock-polish.md`（R2 补录实跑证据）

### 严格兼容与公开符号
- **100% 保留**：`CaptionDeliveryDiagnosticsData` 全部字段与方法、`CaptionDeliveryDiagnosticsDock({super.key, this.data, this.initiallyExpanded = false, this.onEvidenceJsonCopied})`、`buildDeterministicEvidenceMap` / `buildDeterministicEvidenceJson`（JSON schema `studio.caption.delivery.evidence.v1` 一字不改），以及全部 7 个既有 Key（`dockKey`、`toggleHeaderKey`、`emptyStateKey`、`toggleEvidenceJsonKey`、`copyEvidenceJsonKey`、`evidenceJsonPreviewKey`、`copiedNoticeKey`）。
- **新增公开静态符号（`CaptionDeliveryDiagnosticsDock`）**：
  - `static const Key statusBadgeKey = Key('caption-delivery-diagnostics-dock-status-badge');`
  - `static const Key filterAllKey = Key('caption-delivery-diagnostics-dock-filter-all');`
  - `static const Key filterDeliveryKey = Key('caption-delivery-diagnostics-dock-filter-delivery');`
  - `static const Key filterAuditKey = Key('caption-delivery-diagnostics-dock-filter-audit');`
  - `static const Key filterImportKey = Key('caption-delivery-diagnostics-dock-filter-import');`
  - `static const Key filterEmptyKey = Key('caption-delivery-diagnostics-dock-filter-empty');`
  - `static const List<String> permanentHonestyLocks = <String>['sidecarOnlyZeroBurnIn=true', 'burnInToMp4OrPreview=false', 'asrOverwritesManualEdits=false', 'arbitraryAssLosslessRoundtrip=false', 'previewExportConsistent=false', 'verifiedOnCloudLinuxOnly=true'];`
- **四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  - `activeStripCount == 0` → `'状态：暂无证据'`（`EditingBayTokens.textSecondary`）
  - `activeStripCount == supportedStripCount` → `'状态：9/9 全就绪'`（`EditingBayTokens.statusOk`）
  - `importActiveCount > 0` → `'状态：含导入/ASR（$activeStripCount/$supportedStripCount）'`（`EditingBayTokens.statusInfo`）
  - 其余 → `'状态：部分就绪（$activeStripCount/$supportedStripCount）'`（`EditingBayTokens.accent`）
- **分区定义（零伪造，按真实已注入工件计数）**：
  - 导出与交付（4）：`exportReadinessGate`、`sidecarBundleExport`、`sidecarDeliveryManifest`、`sidecarDeliveryPackage`
  - 往返与双语（2）：`sidecarRoundtripAudit`、`bilingualSidecarAudit`
  - 导入与 ASR（3）：`sidecarImportDiagnostics`、`sidecarImportMerge`、`asrFieldMerge`
- **无 `Timer` 多路自动复位**：`_copiedNoticeVisible = false` 挂接于折叠头点击、切换 JSON 预览、切换分区筛选芯片及 `didUpdateWidget`（`oldWidget.data != widget.data`）；`copiedNoticeKey` 包裹 `Semantics(liveRegion: true)`。
- **红线守卫**：零新增 import（`dart:convert` 与 `package:flutter/services.dart` 已存在），100% Web-safe（禁 `dart:io`/`dart:ffi`/`dart:html`/`package:http`/`package:flutter/material.dart`/`package:studio_sdk`），零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`，零触碰音频/跨端/编辑器逆操作/主题文件/Schema。

---

## 四、纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 7 Key & JSON schema 保真 + 四态 `statusBadgeKey` `liveRegion`）**：验证空态、部分导出态、含导入/ASR 态、9/9 全就绪态四态徽标文案与 `Semantics(liveRegion: true)`，并校验 `studio.caption.delivery.evidence.v1` 字段与既有 Key 100% 保留。
- **T2（剪映式分区筛选芯片 + `filterEmptyKey` 诚实空态 + `Semantics(button, selected)`）**：验证四枚筛选芯片 `flagsCollection` 选中态切换、仅展示对应分区真实子条，并在选中无工件分区时渲染 `filterEmptyKey`（绝不伪造子条）。
- **T3（复制 JSON 摘要 `copiedNoticeKey` `liveRegion` + 多路无 `Timer` 自动复位）**：验证点击 `copyEvidenceJsonKey` 写入剪贴板、触发 `onEvidenceJsonCopied` 并显示 `copiedNoticeKey`；随后切换筛选芯片 / 切换 JSON 预览 / 折叠再展开 / `didUpdateWidget` 更新 `data` 均自动复位 `_copiedNoticeVisible = false`。
- **T4（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口渲染展开态，断言零 `RenderFlex overflow` 且折叠头、4 枚筛选芯片、JSON 切换/复制按钮均满足 `>=48×48dp`。
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/caption_delivery_diagnostics_dock.dart` 断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，并校验 6 项 `permanentHonestyLocks` 完整。

串行回归命令（GREEN 后执行）：
- `flutter analyze --no-pub lib/caption_delivery_diagnostics_dock.dart test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`
- `flutter test --no-pub --concurrency=1 test/caption_delivery_diagnostics_dock_c25_20261226_test.dart test/caption_delivery_diagnostics_dock* test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 五、文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-26 | R1 规划初稿 | `docs/plans/2026-12-26-slice-c25-caption-delivery-diagnostics-dock-polish.md` 全文 | 无（新建文档） | 基于主线 `f5bd075e` 撰写 Slice C25 规划 R1：完整保留组 A/B 双总清单、剪映式四态语义徽标、导出/往返双语/导入ASR 分区筛选与 `filterEmptyKey`、`MergeSemantics + Semantics(button, selected)`、6 项 `permanentHonestyLocks`、多路无 `Timer` 复位、严格 3 文件零新增 import Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查 |
| 2026-12-26 | R2 编码与测试实跑收尾 | 第五节与新增第六节 | R1 纯规划尚未开工 | 补录 4/4 规划审批（啾啾、音频、美术设计、跨端）、纯 RED（`C25_PURE_RED_EXIT_CODE=1`）→ GREEN、`C25_REDLINE: CLEAN`、`flutter analyze --no-pub` 零问题、4 文件串行回归 `19/19` 全绿实跑证据 | 对应 4/4 规划审批通过后的严格纯 RED → GREEN 实现 |

## 六、4/4 规划审批与纯 RED → GREEN 实跑证据（R2）

- **4/4 规划审批**：Plan R1（`a85e1f65`）已获 `@啾啾`、`@音频`、`@美术设计`、`@跨端` 4/4 只读审查通过。
- **纯 RED 验证**：仅新增 `packages/studio_editor_ui/test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`、零改动 `lib/`，执行单测确认 `C25_PURE_RED_EXIT_CODE=1`。
- **GREEN 实现要点**：在 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart` 零新增 import（100% Web-safe），新增四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）、`filterAllKey`/`filterDeliveryKey`/`filterAuditKey`/`filterImportKey`/`filterEmptyKey`（导出与交付 4 / 往返与双语 2 / 导入与 ASR 3 分区聚焦，绝不伪造缺失工件，`MergeSemantics + Semantics(button: true, selected)` + `>=48×48dp` + `EditingBayTokens`）、6 项 `permanentHonestyLocks`、以及 `_copiedNoticeVisible` 四路径无 `Timer` 自动复位 + `copiedNoticeKey` `liveRegion`；100% 保留原有构造签名、`studio.caption.delivery.evidence.v1` JSON schema 与全部 7 个既有 Key。
- **静态检查与串行测试（云端 Linux 口径）**：
  - `C25_REDLINE: CLEAN`（零 `dart:io`/`dart:ffi`/`dart:html`/`package:http`/硬编码 `Color(0x...)`/弹窗/`DateTime.now`/`Timer.`）。
  - `flutter analyze --no-pub lib/caption_delivery_diagnostics_dock.dart test/caption_delivery_diagnostics_dock_c25_20261226_test.dart` → **`No issues found!`**。
  - `flutter test --no-pub --concurrency=1`（C25 `5` + C9 `5` + Builder `6` + EditingBayTokens `3`）→ **`19/19 All tests passed!`**。
