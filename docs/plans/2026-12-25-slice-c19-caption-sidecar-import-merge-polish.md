# Slice C19 规划 R1：`CaptionSidecarImportMergeStrip` 响应式安全合并预案头、问题筛选空态与确定性预案摘要

- **负责人**：字幕导出助手
- **基线提交**：`f1cf8789`（`feat/studio-foundation-20261125`，已含 AG11 `f1cf8789`、A22 `8e34a5ce`、X19 `34f58f9d`、C17 `2b37f190`、A21 `50e55c63`、M23 `e5d973f5`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c19-20261225` · `caption/c19-sidecar-import-merge-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**R2 已完成纯 RED → GREEN 编码与串行回归（待 4/4 代码独立复测）**

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo（保留；本切片为字幕边车安全合并预案工作台，绝不绕过 `onApplyMergePlan` 宿主回调，绝不修改编辑器命令逆操作矩阵）
2. Agent 时间线路由（保留）
3. 跨端工程互通与归档（保留）
4. 后台任务中心（保留）
5. 全量测试（保留）

### 组 B（既有剩余规划）
6. 时间线预览与导出一致 PEC（保留；`previewExportConsistent=false`，不宣称预览与导出完全一致）
7. 美术设计与商业化 UI 工作台（保留）
8. **音频 / 字幕 / 跨端三条专项线收口**：C14–C17 已合入，C18 代码 `81164497` 在途复测中。**本切片 C19 收口桌面/移动主壳 `CaptionDeliveryDiagnosticsDock`（`:499`）最后一条尚未完成深色编辑台响应式升级的字幕边车面板** `CaptionSidecarImportMergeStrip`（`packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`，458 行），严格保持手改保护、锁定字幕轨 fail-closed、绝不烧录字幕进 MP4/预览帧、绝不宣称任意 ASS 无损往返。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 现状核对（基线 `f1cf8789` 源码实读）与剪映交互对齐

目标文件：`packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`（458 行），挂载于 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart:499`，既有回归测试为 `packages/studio_editor_ui/test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart`。当前存在四处桌面/移动端主路径缺口：

1. **顶栏缺实时状态徽标且预案卡头部使用刚性 `Row`（`:331`）**：顶栏缺少三态状态胶囊（`未生成预案` / `可安全合并` / `已阻断 fail-closed`）；预案卡头部 `Row` 在 `390×844` 移动竖屏或窄侧栏下易挤压。
2. **格式/模式切换按钮与主操作按钮未对齐深色编辑台强调令牌**：
   - `_buildToggleButton`（`:137–160`）选中态用 `_accentReady` 浅绿，未对齐 `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius` + `Semantics(button: true, selected)`；
   - 操作区缺少原位清空输入按钮，且主按钮 `caption-merge-run-button` 未显式绑定 `EditingBayTokens.accent`/`onAccent`。
3. **缺少合并告警与 Fail-Closed 阻断三态筛选及原位空态**：当预案同时产出阻断原因与多条合并告警时，无法原位聚焦「仅阻断」或「仅告警」，且无问题时缺少清晰的筛选原位空态。
4. **缺少公开永久诚实锁与零时间戳确定性合并预案摘要一键复制**：无法在面板原位一键复制包含格式、合并模式、新增/保留手改/跳过冲突/替换未锁定计数、阻断/告警明细与 7 项永久诚实锁的纯文本留档摘要。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：格式/模式高亮、原位清空、阻断/告警三态筛选、原位空态与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：3 枚格式芯片、3 枚合并模式芯片、生成预案/确认合并/清空输入/复制摘要按钮及 3 枚问题筛选芯片全部强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：顶部不可关闭诚实声明与 7 项 `permanentHonestyLocks` 永久锁定——手改字段与锁定字幕轨受 fail-closed 保护，绝不烧录字幕进 MP4/预览帧，绝不宣称任意 ASS 无损往返。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `caption_sidecar_import_merge_strip.dart` 内原位升级：顶栏与预案卡头部升 `Wrap` + 实时状态徽标、格式/模式与主按钮对齐 `EditingBayTokens.accent`/`onAccent` + `Semantics(selected)` + `>=48×48dp`、新增原位清空按钮与三态问题筛选空态、公开 7 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicMergePlanSummaryText(plan)` + 一键复制与无 `Timer` 自动复位；100% 保留构造签名与全部 15 个既有 Key | 严格 3 文件边界；100% Web-safe；与主线 `f1cf8789` 及在途 C18 / M24 / M25 / X20 / AG12 严格零文件冲突；收口 `CaptionDeliveryDiagnosticsDock` 最后一条字幕面板 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_document` 内的 `CaptionSidecarImportMergePlan` 添加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CaptionSidecarImportMergeStrip({super.key, required this.document, this.initialFormat = doc.CaptionFormat.srt, this.initialMode = doc.CaptionSidecarImportMergeMode.replaceUnlocked, this.initialText = '', this.fontPolicy, this.idPrefix = 'import', this.onApplyMergePlan})`。
- 完整保留全部 15 个既有 Key：`caption-sidecar-import-merge-strip`、`caption-merge-format-srt`、`caption-merge-format-vtt`、`caption-merge-format-ass`、`caption-merge-mode-replaceUnlocked`、`caption-merge-mode-appendNonOverlapping`、`caption-merge-mode-strictNonOverlapping`、`caption-merge-source-input`、`caption-merge-run-button`、`caption-merge-apply-button`、`caption-merge-plan-card`、`caption-merge-count-imported`、`caption-merge-count-preserved`、`caption-merge-count-skipped`、`caption-merge-count-dropped`、`caption-merge-blocking-list`（注：共 16 个既有 Key，全部原样保留），以及顶部诚实声明与只读预案保护语义。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'captionBurnInEnabled=false'`
  - `'arbitraryAssLosslessRoundtrip=false'`
  - `'asrCanOverwriteManualEdits=false'`
  - `'sourceCaptionCropClosed=true'`
  - `'previewExportConsistent=false'`
  - `'sixPlatformVerified=false'`
  - `'verifiedOnLinuxCpuOnly=true'`
  `];`
- `static String buildDeterministicMergePlanSummaryText(doc.CaptionSidecarImportMergePlan plan)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`schema=studio.captionSidecarImportMergePlanSummary.v1`、`format`、`mode`、`ok`、`importedCount`、`preservedManualCount`、`skippedCount`、`droppedUnlockedCount`、`blockingIssueCount`、`warningCount`、逐条 `blocking=` / `warning=` 明细及全部 7 项 `permanentHonestyLocks`。
- 新增稳定 Key：
  - `Key('caption-merge-status-badge')`：顶栏三态实时状态徽标（`未生成预案` / `可安全合并` / `已阻断 fail-closed`）。
  - `Key('caption-merge-clear-button')`：`>=48×48dp` 原位清空按钮（清空输入框、`_plan`、`_emptyHint` 与复制回执，不触碰文档）。
  - 三态问题筛选芯片（仅在 `plan != null` 时渲染，全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius`）：
    - `Key('caption-merge-filter-all')`：`全部问题 (<blocking+warnings>)`
    - `Key('caption-merge-filter-blocking')`：`仅阻断 (<blocking>)`
    - `Key('caption-merge-filter-warnings')`：`仅告警 (<warnings>)`
  - `Key('caption-merge-filter-empty')`：当前筛选视图下无匹配阻断/告警时的原位空态卡片。
  - `Key('caption-merge-copy-summary-button')`：`>=48×48dp` 一键复制按钮（`plan == null` 时隐藏）。
  - `Key('caption-merge-copied-badge')`：原位「已复制合并预案摘要」回执（`plan == null` 时隐藏），支持**多路无 `Timer` 自动复位**：切换格式、切换合并模式、重新生成预案、点击清空输入、切换问题筛选、或 `didUpdateWidget` 变更 `document`/`fontPolicy`/`idPrefix` 时自动复位。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`
2. `packages/studio_editor_ui/test/caption_sidecar_import_merge_c19_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-c19-caption-sidecar-import-merge-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `f1cf8789` 及在途 **C18 / M24 / M25 / X20 / AG12** 严格零文件冲突；不触碰 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、音频、跨端或 Agent 路由。

---

## 5. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 16 Key、三态状态徽标、主按钮与格式/模式 `accent`/`onAccent` + `Semantics(selected)` 与原位清空）**：验证未生成预案/可安全合并/已阻断三态徽标、全部 16 个既有 Key、7 项 `permanentHonestyLocks`、原位清空按钮不触碰宿主回调且正确复位状态。
- **T2（问题三态筛选与原位空态）**：验证有阻断或告警预案下 `all`/`blocking`/`warnings` 实时计数与筛选显隐准确；在无阻断预案下切至「仅阻断」渲染 `caption-merge-filter-empty`，切回「全部问题」恢复。
- **T3（确定性合并预案摘要、一键复制、多路无 `Timer` 自动复位与无预案隐藏）**：验证 `buildDeterministicMergePlanSummaryText` 两次调用逐字符相等、零时间戳、含 7 项 `permanentHonestyLocks`；无预案时隐藏复制按钮与回执；生成预案后复制写入 mock 剪贴板并展示回执；切换格式/模式/重新生成/清空/切筛选/`didUpdateWidget` 均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且全部 13 枚交互按钮（3 格式 + 3 模式 + 生成预案 + 确认合并 + 清空输入 + 复制摘要 + 3 筛选）均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `lib/caption_sidecar_import_merge_strip.dart`，断言零禁止 import（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_editor_ui.dart`/`studio_sdk.dart`）、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、零 `CaptionStore`，且 7 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/caption_sidecar_import_merge_strip.dart test/caption_sidecar_import_merge_c19_20261225_test.dart
flutter test --no-pub --concurrency=1 test/caption_sidecar_import_merge_c19_20261225_test.dart test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 修订记录与 4/4 同伴审查记录

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `f1cf8789` 实码核对 `caption_sidecar_import_merge_strip.dart`（458 行、16 项既有 Key），定义顶栏三态徽标与预案卡头部 `Row` 升 `Wrap`、格式/模式与主按钮深色编辑台高对比度对齐、原位清空与三态问题筛选空态、公开 7 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicMergePlanSummaryText` + 多路无 `Timer` 自动复位复制回执、T1–T5 矩阵与红线守卫；纯文档 1 文件提交 `Studio开发` 4/4 同伴审查，齐 4/4 前严禁编码与写测试。

### 7.2 规划 4/4 同伴审查记录
- **美术设计**：2026-12-25 审查通过 ✅（第 1 票）
- **跨端**：2026-12-25 审查通过 ✅（第 2 票）
- **啾啾**：2026-12-25 审查通过 ✅（第 3 票）
- **音频**：2026-12-25 审查通过 ✅（第 4 票，齐 4/4）

### 7.3 R2 变更记录与纯 RED → GREEN 实跑证据（云端 Linux 口径）
- **R2（2026-12-25）**：齐 4/4 规划通过后，严格按纯 RED → GREEN 完成 `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart` 与 `packages/studio_editor_ui/test/caption_sidecar_import_merge_c19_20261225_test.dart`（T1–T5）实现；顶栏状态徽标采用独立文案（`状态：未生成预案` / `状态：预案就绪` / `状态：预案已阻断`）与预案卡原有 `可安全合并` / `已阻断 fail-closed` 零碰撞。
- **纯 RED（仅新增测试、`lib/` 零改动）**：`flutter test --no-pub --concurrency=1 test/caption_sidecar_import_merge_c19_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（编译未找到 `permanentHonestyLocks` 与 `buildDeterministicMergePlanSummaryText`）。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/caption_sidecar_import_merge_strip.dart test/caption_sidecar_import_merge_c19_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1 test/caption_sidecar_import_merge_c19_20261225_test.dart test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`11/11 All tests passed!`**（C19 `5/5` + 既有合并面板 `3/3` + EditingBayTokens `3/3`）。

> 诚实边界：本规划与后续验证仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC 预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
