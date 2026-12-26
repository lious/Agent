# Slice A23 规划 R1：`AudioDiagnosticsDock` 剪映式五态总览徽标、I-023 / V-024 分区筛选与无障碍语义打磨

> **负责人**：音频助手（Studio 音频与预览专项线）  
> **独立工作区 / 分支**：`/workspace/studio-audio-a23-diagnostics-dock-polish-20261226` · `audio/a23-diagnostics-dock-polish-20261226`  
> **基线提交**：`ffc7a8f3`（`feat/studio-foundation-20261125`，已含 C22 / X25 / M31）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；已完成自审清零，提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭（`i023Closed=false`、`canCloseI023=false`）、默认导出启用 limiter（`defaultExportUsesLimiter=false`、`v024OfficialGateFlipped=false`）、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为只读诊断宿主展示与筛选，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：不触碰 Agent 路由或审批 diff 卡）
3. **跨端工程互通与归档**（保留：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：所有诊断采集、分区筛选与确定性 JSON 证据预览/复制均在检查器内联完成，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 A23 T1–T5，并串行回归 `audio_diagnostics_dock_live_a7_20261225_test.dart`、`audio_diagnostics_dock_evidence_export_a11_20261225_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（本切片对齐 `EditingBayTokens` 剪映深色编辑台视觉层级、`surfaceRaised` / `accent` / `onAccent` / `cardRadius`、`Wrap` 响应式排版与 `>=48×48dp` 触控目标）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 A23 直接升级主壳 `ProfessionalInspector`「混音」页已挂载的 `AudioDiagnosticsDock` 总宿主**，与 A15–A22 已打磨的 6 条音频诊断子条形成统一剪映式总览、分区筛选与无障碍语义闭环；不改 `SetAudioTrackState` 语义、不打开 `syncLock`、不碰官方 `LimiterExportAdmission` 或 Pulse `prepare/poll/dispatch` 主路径）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户 2026-12-08 要求延后至其他功能与 UI 收口后执行）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

`AudioDiagnosticsDock`（`packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`，453 行）已真实挂载在桌面/移动主路径 `ProfessionalInspector`「混音」页中，统一托管 4 条 I-023 诊断子条（`AudioI023UnderrunPhaseStrip`、`AudioI023MultiRunSoakStrip`、`AudioI023SoakTrendStrip`、`AudioI023ClosureEvidenceGateStrip`）与 2 条 V-024/I-060 诊断子条（`AudioV024ParityDiagnosticsStrip`、`AudioV024QualificationBundleStrip`），并已支持 `ValueListenable` 实时刷新、清空采样与确定性 JSON 证据预览/复制。对照基线 `ffc7a8f3` 实码，存在四项明确缺口：

1. **折叠头缺少剪映式五态采集总览徽标（`statusBadgeKey` + `Semantics(liveRegion: true)`）**：折叠状态下只能看到静态副标题与 `activeStripCount/6` 文本，无法在标题区一眼分辨「未采集样本」「仅 I-023 采集」「仅 V-024 采集」「联合采集进行中」「6/6 完整采集（门禁未翻转）」。
2. **展开态缺少 I-023 / V-024 分区筛选芯片与分区空态卡**：6 条子条同时展开时在桌面诊断坞和移动端（`390×844` / `844×390`）需要长滚；对照剪映专业检查器「按分类标签快速聚焦」的习惯，新增 `全部 / I-023 / V-024` 筛选芯片（`>=48×48dp`、`EditingBayTokens.surfaceRaised` / `accent` / `onAccent` / `cardRadius`），在有采集但当前筛选分区无样本时显示带 `filterEmptyKey` 的诚实空态卡（绝不伪造样本）。
3. **复制提示 `_copiedNoticeVisible` 缺少多路无 `Timer` 自动复位与 `liveRegion` 播报**：当前实码（L178–L186）点击「复制 JSON 摘要」后 `_copiedNoticeVisible` 置 `true` 后永不复位，且 `copiedNoticeKey` 未包裹 `Semantics(liveRegion: true)`；需在折叠/展开、切换分区筛选、切换 JSON 预览、点击清空实时采样、`didUpdateWidget` 输入变化及 `dataListenable` 新值到达时无 `Timer` 自动复位为 `false`。
4. **折叠头、筛选芯片与操作按钮缺少显式 `MergeSemantics + Semantics(button: true, ...)` 语义，且缺少公开 `permanentHonestyLocks` 静态列表**。

---

## 2. 方案对比

| 方案 | 范围与影响 | 结论 |
| --- | --- | --- |
| **A. 升级 `AudioDiagnosticsDock` 总宿主（本切片 A23）** | 仅改 1 个已挂载主壳的纯 Web-safe UI 文件，零新增 import，补齐五态总览徽标、I-023/V-024 分区筛选、无 `Timer` 多路复位、`MergeSemantics` 无障碍语义与 `permanentHonestyLocks` | **选用**。桌面/移动主路径直接受益，与 A15–A22 6 条子条体验完全闭环，与在途 C23 / M32 / X26 / AG16 零冲突。 |
| B. 改动 `AudioDiagnosticsHostAdapter` 或 native Pulse 代码 | 涉及实时采样桥接或 C++ 引擎层 | 不选。本切片聚焦检查器 UI 总宿主体验收口，不扩大变更半径。 |

---

## 3. 变更边界与公开符号（编码阶段严格 3 文件，零新增 import）

1. **`packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`**（**零新增 import**，100% Web-safe）：
   - **100% 保留** `AudioDiagnosticsBundleData`、`AudioDiagnosticsDock` 构造签名（`data`、`dataListenable`、`onResetLiveCapture`、`onEvidenceJsonCopied`、`initiallyExpanded`）、`supportedStripCount = 6`、`evidenceSchemaVersion = 'studio.audio.diagnostics.evidence.v1'`、`buildDeterministicEvidenceMap` / `buildDeterministicEvidenceJson`（JSON schema 与 8 项 `i023HonestyLocks` + 4 项 `v024HonestyLocks` 100% 不变）以及全部 9 个既有静态 Key（`dockKey`、`toggleHeaderKey`、`emptyStateKey`、`liveSummaryKey`、`resetLiveCaptureKey`、`toggleEvidenceJsonKey`、`copyEvidenceJsonKey`、`evidenceJsonPreviewKey`、`copiedNoticeKey`）。
   - **新增公开静态 Key 与常量**：
     - `static const Key statusBadgeKey = Key('audio-diagnostics-dock-status-badge');`
     - `static const Key filterAllKey = Key('audio-diagnostics-dock-filter-all');`
     - `static const Key filterI023Key = Key('audio-diagnostics-dock-filter-i023');`
     - `static const Key filterV024Key = Key('audio-diagnostics-dock-filter-v024');`
     - `static const Key filterEmptyKey = Key('audio-diagnostics-dock-filter-empty');`
     - `static const List<String> permanentHonestyLocks = <String>['clockSource=pulse-service-noninterpolated', 'pumpPolicy=pulse-event-poll-max2000us', 'physicalPresentationVerified=false', 'i023Closed=false', 'canCloseI023=false', 'verifiedOnLinuxNullSinkOnly=true', 'singleRunPassIsSufficient=false', 'provesPhysicalHardwareFix=false', 'defaultExportUsesLimiter=false', 'v024OfficialGateFlipped=false', 'verifiedOnLinuxCpuOnly=true', 'platformReviewAccepted=false'];`
   - **五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
     - 0/6 未采集：`状态：未采集样本`（`textSecondary`）
     - 6/6 全部采集：`状态：6/6 已采集（门禁未翻转）`（`statusInfo`）
     - 同时有 I-023 与 V-024：`状态：I-023 / V-024 联合采集`（`statusWarn`）
     - 仅 I-023 采集：`状态：仅 I-023 采集`（`statusWarn`）
     - 仅 V-024 采集：`状态：仅 V-024 采集`（`statusInfo`）
   - **分区筛选与 `filterEmptyKey`**：展开态在有采集（`hasAny == true`）时渲染 `Wrap` 分区芯片（`全部 ($activeStrips/6)` / `I-023 ($i023Count/4)` / `V-024 ($v024Count/2)`），均包裹 `MergeSemantics + Semantics(button: true, selected)` 且 `>=48×48dp`；当当前筛选分区计为 0 时渲染 `filterEmptyKey` 诚实空态卡（不伪造样本）；`hasAny == false` 时保持既有 `emptyStateKey` 不变。
   - **无 `Timer` 多路复位**：`_copiedNoticeVisible` 在折叠/展开、切换筛选芯片、切换 JSON 预览、点击清空实时采样、`didUpdateWidget` 输入变化及 `dataListenable` 推送新值时自动复位为 `false`；`copiedNoticeKey` 包裹 `Semantics(liveRegion: true)`。
2. **`packages/studio_editor_ui/test/audio_diagnostics_dock_a23_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-a23-audio-diagnostics-dock-polish.md`**（本规划文档，R2 补录 4/4 审批与纯 RED → GREEN 实证）。

---

## 4. 零冲突与红线核对

- **零冲突**：与主线 `ffc7a8f3` 及在途 **C23 / M32 / X26 / AG16** 严格零文件重叠；不修改 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、字幕导出、跨端协议或 `syncLock`。
- **红线**：零新增 import、100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart`）、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、严守 I-023 与 V-024 全部 12 项永久诚实锁。

---

## 5. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（既有构造与 9 个 Key 保真 + 五态 `statusBadgeKey` + `Semantics(liveRegion: true)`）**：验证未采集 / 仅 I-023 / 仅 V-024 / 联合采集 / 6/6 完整采集五态徽标文案与 `liveRegion` 语义，确认 JSON 证据 schema 与 12 项诚实锁不变。
- **T2（I-023 / V-024 分区筛选与 `filterEmptyKey` + 无障碍 `Semantics(button: true, selected)`）**：验证仅 I-023 数据下切到 `V-024` 显示 `filterEmptyKey` 且不伪造样本，切回 `全部`/`I-023` 正常渲染子条；断言折叠头与筛选芯片 `Semantics` 标志（Flutter 3.32+ `flagsCollection`）。
- **T3（复制 JSON 摘要多路无 `Timer` 自动复位 + `copiedNoticeKey` `liveRegion`）**：验证点击复制后显示 `copiedNoticeKey`，随后切换筛选 / 切换 JSON 预览 / 折叠再展开 / `dataListenable` 推送新值均自动复位 `_copiedNoticeVisible = false`。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与 `>=48×48dp` 触控目标）**：折叠态与展开态（含筛选芯片与 JSON 预览展开）在桌面与移动端竖/横屏均零溢出且所有交互按钮 `>=48×48dp`。
- **T5（静态 Web-safe、红线与 12 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/audio_diagnostics_dock.dart` 断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，并校验 `permanentHonestyLocks` 完整覆盖 8 项 I-023 + 4 项 V-024 诚实锁。

串行回归清单（GREEN）：`audio_diagnostics_dock_a23_20261226_test.dart` + `audio_diagnostics_dock_live_a7_20261225_test.dart` + `audio_diagnostics_dock_evidence_export_a11_20261225_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 6. 文档修改记录

| 轮次/日期 | 修改文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| 2026-12-26 R1 | `docs/plans/2026-12-26-slice-a23-audio-diagnostics-dock-polish.md` 全文 | 无 | 新建 Slice A23 规划 R1（含组 A/B 双总清单、剪映交互对齐、五态总览徽标、I-023/V-024 分区筛选、无 `Timer` 多路复位、12 项 `permanentHonestyLocks`、严格 3 文件零新增 import 边界与 T1–T5 矩阵），完成自审清零 | 初始规划 R1，提请 4/4 只读审查 |

## 10. R2 实跑验证证据（4/4 审批后纯 RED → GREEN）
- **规划 4/4 审批记录**：`啾啾`、`字幕导出`、`美术设计`、`跨端` 全部只读审查通过（`d715f8eb`）。
- **纯 RED**：仅新增 `packages/studio_editor_ui/test/audio_diagnostics_dock_a23_20261226_test.dart`（零改 `lib/`）运行 `flutter test --no-pub --concurrency=1` → `A23_PURE_RED_EXIT_CODE=1`（因 `statusBadgeKey` / `filter*Key` / `permanentHonestyLocks` 未实现按预期编译失败）。
- **GREEN 实现**：仅修改 `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`（零新增 import，100% Web-safe），新增 `i023ActiveStripCount` / `v024ActiveStripCount`、五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）、`filterAllKey` / `filterI023Key` / `filterV024Key` / `filterEmptyKey`（`MergeSemantics + Semantics(button: true, selected)` + `>=48×48dp`）、12 项 `permanentHonestyLocks`，以及 `_copiedNoticeVisible` 多路无 `Timer` 自动复位 + `copiedNoticeKey` `liveRegion`。
- **静态分析与红线**：
  - `flutter analyze --no-pub lib/audio_diagnostics_dock.dart test/audio_diagnostics_dock_a23_20261226_test.dart` → **`No issues found!`**
  - `A23_REDLINE: CLEAN`（零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:studio_sdk/studio_sdk.dart`、`Color(0x...)`、`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`、`DateTime.now`、`Timer.`）。
- **串行回归测试**（`flutter test --no-pub --concurrency=1`）：
  - `test/audio_diagnostics_dock_a23_20261226_test.dart`（5）+ `test/audio_diagnostics_dock_live_a7_20261225_test.dart`（3）+ `test/audio_diagnostics_dock_evidence_export_a11_20261225_test.dart`（5）+ `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3）→ **`16/16 All tests passed!`**
- **诚实声明**：上述仅限云端 Linux 本机静态检查与 Flutter Widget 串行单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 11. 补充修改记录（R2）
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R2 | `docs/plans/2026-12-26-slice-a23-audio-diagnostics-dock-polish.md` 第 10–11 节 | 仅含 R1 纯规划设计（`d715f8eb`），无编码实跑证据 | 补录 4/4 审批记录、纯 RED（`exit=1`）→ GREEN 实现、静态分析、红线扫描与 16/16 串行回归实跑证据及本轮修改记录 | R1 4/4 审查通过后按纯 RED → GREEN 收口 |
