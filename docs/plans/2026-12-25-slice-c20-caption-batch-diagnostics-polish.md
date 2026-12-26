# Slice C20 规划 R1：`CaptionBatchDiagnosticsPanel` 剪映式批量字幕筛选、响应式状态头与确定性旁挂导出复制

- **日期**：2026-12-25
- **负责人**：字幕导出助手
- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c20-20261225` · `caption/c20-batch-diagnostics-polish-20261225` · 基线 `d8f418f9`（已推送至 `origin/feat/studio-foundation-20261125`）
- **阶段**：R1 纯规划提交（仅 1 份规划文档，零 `.dart` 改动；须齐 4/4 审查通过后方按纯 RED → GREEN 编码）

---

## 1. 两组总清单（完整保留，不删改）

### 组 A（主线核心能力）
1. **Undo/Redo**（命令逆操作闭环）
2. **Agent 时间线路由**（自然语言指令到确定性时间线命令路由）
3. **跨端工程互通与归档**（跨设备工程包、离线/在线互通与校验）
4. **后台任务中心**（可观测异步任务队列、取消与回执）
5. **全量测试**（端到端回归与持续门禁）

### 组 B（体验、专项与交付收口）
6. **时间线预览与导出一致（PEC）**（诚实口径：`previewExportConsistent` 当前保持 `false`，不在本切片宣称已达成）
7. **美术设计与商业化 UI 工作台**（`EditingBayTokens` 深色编辑台、`>=48×48dp` 触控、零弹窗）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 C20 落点：字幕专项线 I-010 批量编辑与旁挂导出预览面板收口**）
9. **六端全量可视化交互测试**（Web / macOS / Windows / Linux / iOS / Android 真机验证；本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机或六端全量）

---

## 2. 背景与切入点

- 此前 C11–C19 已完成 `CaptionDeliveryDiagnosticsDock` 下挂全部 9 条旁挂诊断/审计/交付/合并条的深色编辑台响应式收口，但更早（Slice C2）落地的右侧主检查器 **「动态字幕」主交互面板 `CaptionBatchDiagnosticsPanel`**（挂载于 `professional_workbench_panels.dart`）仍停留在早期排版：
  1. 标题行无响应式状态徽标（无法一眼识别「无字幕 / 发现重叠 / 就绪」）；
  2. 字幕条目多了以后缺少**剪映式原位筛选**（按「全部 / 已手改 / 未手改 / 重叠」筛选 + 筛选命中 0 条时的原位空态卡片），且工程无字幕时仅显示一行裸文本而非深色卡片；
  3. 字幕行与 4 枚旁挂格式切换按钮（`SRT` / `VTT` / `ASS 静态` / `ASS 动效`）缺少 `Semantics(button: true, selected: ...)`；
  4. 旁挂导出只读预览区（`caption-batch-export-preview`）缺少**确定性零时钟摘要与一键复制回执**，创作者无法像剪映「导出字幕 → 复制旁挂内容」一样一键复制当前格式预览并得到原位无 `Timer` 自动复位回执。

---

## 3. 剪映（CapCut）交互逻辑与操作习惯逐条对齐

1. **右侧单列原位操作、零弹窗**：仿剪映「文本 → 字幕」右侧属性栏，全部筛选、行选、正文手改、撤销/重做、旁挂格式切换与复制回执均在面板原位完成，严禁 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **先选后改 + 状态徽标置顶**：顶部标题与三态徽标 `caption-batch-status-badge` 使用响应式 `Wrap`（240dp 窄右栏、1280×800 桌面、390×844 竖屏手机、844×390 横屏手机均零溢出）：
   - 无字幕：`状态：无字幕`（`textSecondary`）
   - 存在时间重叠：`状态：发现重叠`（`statusWarn`）
   - 正常就绪：`状态：就绪`（`statusOk`）
3. **四态原位字幕筛选条（带实时计数 + 筛选空态卡片）**：
   - 新增枚举 `CaptionBatchCueFilter`：`all`（全部）、`manual`（已手改）、`unlocked`（未手改）、`overlaps`（重叠）；
   - 4 枚筛选按钮（`caption-batch-filter-all` / `caption-batch-filter-manual` / `caption-batch-filter-unlocked` / `caption-batch-filter-overlaps`）展示实时计数（如 `全部 (3)`、`已手改 (1)`、`未手改 (2)`、`重叠 (0)`），选中态使用 `EditingBayTokens.accent`/`onAccent` + `Semantics(button: true, selected: true)`，全部满足 `>=48×48dp` 最小触控尺寸；
   - 当工程有字幕但当前筛选无命中时，原位渲染深色 `surfaceRaised` 空态卡片 `caption-batch-filter-empty`（不隐藏上方筛选条与下方编辑区，便于一键切回「全部」）；
   - 当工程无字幕时，原位渲染深色 `surfaceRaised` 空态卡片 `caption-batch-empty-card`（保留原提示文案 `当前工程暂无字幕条目。` 兼容既有查找）。
4. **选行高亮 + 语义可读 + 手改保护**：
   - 每条字幕行 `caption-batch-row-<id>` 外包 `Semantics(button: true, selected: cue.id == _selectedCueId)`，继续满足 `>=48×48dp` 最小触控，保留 `已手改: ...` 锁标识与「保存手改 / 模拟 ASR 重跑（`MANUAL_FIELD_LOCKED` 拒绝覆盖手改）/ 撤销 / 重做」一步 Undo/Redo 闭环。
5. **旁挂预览格式切换 + 确定性零时钟一键复制与多路无 `Timer` 自动复位**：
   - 4 枚格式按钮（`caption-export-chip-srt/vtt/ass-static/ass-animated`）补齐 `Semantics(button: true, selected: _previewMode == mode)`，选中态统一 `EditingBayTokens.accent`/`onAccent`；
   - 公开 6 项 `permanentHonestyLocks`（锁定 `sidecarOnlyNoBurnIn=true`、`asrManualEditProtected=true`、`arbitraryAssLosslessRoundtrip=false`、`previewExportConsistent=false`、`sixPlatformHardwareVerified=false`、`verifiedOnLinuxOnly=true`）与纯静态零时间戳 `buildDeterministicPreviewSummaryText(...)`（汇总格式、条目数、重叠数、帧率、`warnings` 计数、旁挂内容前导与 6 项诚实锁，零 `DateTime.now` / 零 `Timer`）；
   - 仅当 `preview.errorCode == null` 时展示 `>=48×48dp` 一键复制按钮 `caption-batch-copy-preview-button`（调用 `Clipboard.setData` 复制确定性摘要 + 旁挂文本），点击后原位显示 `caption-batch-copied-badge`（`已复制旁挂导出摘要`）；当用户切换筛选、切换选行、保存手改、ASR 重跑、撤销/重做、切换导出格式或 `didUpdateWidget` 时自动复位回执（零 `Timer`）。`preview.errorCode != null`（Fail-Closed，例如未配置 `AssFontLayoutPolicy` 时的 ASS 模式）时隐藏复制按钮与回执。

---

## 4. 严格 3 文件边界与兼容性保证

| 文件 | 变更性质 |
|---|---|
| `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart` | 升级响应式头、状态徽标、4 态字幕筛选 + 空态卡片、`Semantics(selected)`、`permanentHonestyLocks`、确定性摘要与一键复制（仅新增 `import 'package:flutter/services.dart';`） |
| `packages/studio_editor_ui/test/caption_batch_diagnostics_panel_c20_20261225_test.dart` | 新增 Slice C20 纯 RED → GREEN 5 条 Widget + 静态红线守卫测试（T1–T5） |
| `docs/plans/2026-12-25-slice-c20-caption-batch-diagnostics-polish.md` | 本规划文档（编码完成后补录 R2 4/4 通过与实跑证据） |

- **100% 向后兼容**：保留 `CaptionBatchDiagnosticsPanel` 构造签名（`controller` / `assFontPolicy` / `diagnosticCuesOverride`）、`CaptionSidecarPreviewMode` 枚举及全部既有 Key（`caption-diag-overlap`、`caption-diag-fps`、`caption-diag-style`、`caption-diag-burnin`、`caption-batch-row-<id>`、`caption-batch-text-field`、`caption-batch-save-manual`、`caption-batch-asr-rerun`、`caption-batch-undo`、`caption-batch-redo`、`caption-batch-status-banner`、`caption-export-chip-srt/vtt/ass-static/ass-animated`、`caption-batch-export-error`、`caption-batch-export-warnings`、`caption-batch-export-preview`）。
- **零冲突 / 零越界**：不改 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`CaptionStore`、`schemas/project.schema.json`、SQLite `user_version = 9`、音频或跨端文件，与在途 **M26 / AG13** 严格零文件冲突。
- **100% Web-safe 与 UI 红线**：仅引入 `package:flutter/services.dart`；严禁 `dart:io/ffi/isolate/html`、`package:flutter/material.dart`、硬编码 `Color(0x...)`、模态弹窗、`DateTime.now`、`Timer.` 或 MP4/预览字幕烧录。

---

## 5. TDD 验收计划（纯 RED → GREEN，T1–T5）

- **T1（既有 Key 保真 + 三态状态徽标 + 空字幕深色卡片）**：验证无字幕时渲染 `caption-batch-status-badge`（`状态：无字幕`）与 `caption-batch-empty-card`；有字幕正常态渲染 `状态：就绪`；存在 `diagnosticCuesOverride` 重叠时渲染 `状态：发现重叠` 并保留 4 枚既有 `caption-diag-*` 徽标与 `Semantics(selected)`。
- **T2（四态原位筛选 + 实时计数 + 原位筛选空态卡片）**：验证「全部 / 已手改 / 未手改 / 重叠」筛选实时过滤列表行与计数；命中 0 条时渲染 `caption-batch-filter-empty` 且筛选条保持可一键切回，零弹窗。
- **T3（确定性零时钟摘要 + 一键复制 + 多路无 `Timer` 自动复位 + Fail-Closed 隐藏）**：验证 `buildDeterministicPreviewSummaryText` 两次调用逐字符一致且包含 6 项 `permanentHonestyLocks`；点击 `caption-batch-copy-preview-button` 写入 `Clipboard` 并展示 `caption-batch-copied-badge`；切换导出格式/筛选/选行/保存手改后回执自动复位；未传 `assFontPolicy` 切至 ASS Fail-Closed 态时复制按钮隐藏。
- **T4（多视口零溢出 + 全量控件 `>=48×48dp` 触控）**：验证 240dp 窄右栏、1280×800、390×844、844×390 四视口均零 `RenderFlex` 溢出，且筛选芯片、字幕行、操作按钮、导出格式按钮、复制按钮全部满足 `>=48×48dp`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：扫描 `lib/caption_batch_diagnostics_panel.dart`（过滤 `//` 注释行），断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、零 `CaptionStore` 改动。
- **必跑回归集（云端 Linux 串行 `--concurrency=1`）**：
  - `flutter analyze --no-pub lib/caption_batch_diagnostics_panel.dart test/caption_batch_diagnostics_panel_c20_20261225_test.dart`
  - `test/caption_batch_diagnostics_panel_c20_20261225_test.dart`（5/5）
  - `test/caption_batch_diagnostics_panel_c2_20261225_test.dart`（既有 C2 全量）
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3/3）

---

## 6. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|
| R1（2026-12-25） | `docs/plans/2026-12-25-slice-c20-caption-batch-diagnostics-polish.md` 全文 | 无（新建文档） | 新增 Slice C20 R1 纯规划文档，完整保留组 A/B 双总清单、逐条对齐剪映操作逻辑、锁定 3 文件边界、定义 `CaptionBatchCueFilter` / 状态徽标 / 确定性复制摘要 / 6 项诚实锁与 T1–T5 纯 RED → GREEN 计划 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查 |

---

## 7. R2 实跑验收证据（云端 Linux 静态检查与串行 Flutter Widget 单测口径）

- **4/4 规划 R1（`1926da45`）审查通过**：`@跨端`、`@美术设计`、`@啾啾`、`@音频` 均已通过。
- **纯 RED 证据**（仅新增 `test/caption_batch_diagnostics_panel_c20_20261225_test.dart`、`lib/` 零改动）：`PURE_RED_EXIT_CODE=1`。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/caption_batch_diagnostics_panel.dart test/caption_batch_diagnostics_panel_c20_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1 test/caption_batch_diagnostics_panel_c20_20261225_test.dart test/caption_batch_diagnostics_panel_c2_20261225_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`15/15 All tests passed!`**（C20 `5/5` + 既有 C2 `7/7` + `strip_editing_bay_tokens_conformance` `3/3`）。
- **文档修改记录（R2）**：在 `docs/plans/2026-12-25-slice-c20-caption-batch-diagnostics-polish.md` 末尾新增第 7 节，补录 R1 4/4 通过与纯 RED → GREEN 实跑证据。
