# Slice C13 规划 R1：`CaptionExportReadinessGateStrip` 响应式门禁头部、逐格式导出入口与确定性摘要复制

> **状态**：Plan R1 已齐 4/4 审查通过；已按严格先纯 RED 后 GREEN TDD 完成代码实现与本地回归，待 `Studio开发` 4/4 同伴独立只读复测。
> **负责人**：字幕导出
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `d8e883eb`（已含 M16 `257c0106`、C12 `bc3e3bf6`、X13 `d8e883eb`）。
> **工作区 / 分支**：`/workspace/studio-caption-c13-20261225` · `caption/c13-export-readiness-gate-polish-20261225` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含生产代码与测试改动。
> **切片名**：Slice C13（已核对 `docs/plans/2026-12-25-*.md`，无重名）。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本切片仅做只读门禁与可选宿主导出回调，不改撤销栈核心。
2. Agent 时间线路由：保留。与在途 AG6（`985f3149`）严格零文件冲突。
3. 跨端工程互通与归档：保留。不改归档协议或跨端面板。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。本切片永久声明 `previewExportConsistent=false`，不把 PEC 标成通过。
7. 美术设计与商业化 UI 工作台：保留。与在途 M17（`716e05a7`）及 U10（`778c4aff`）严格零文件冲突。
8. 音频 / 字幕 / 跨端三条专项线收口：**本切片所在主线（字幕导出专项线 I-010）**，完善外挂字幕导出准入门禁条 `CaptionExportReadinessGateStrip` 的桌面/移动端交互与确定性诊断复制，与在途 A15（`acc9c154`）严格零文件冲突。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

C13 完成后，不把第一组或第二组中的任何一项标成完成。

---

## 2. 现状盘点（基线 `d8e883eb`）

文件：`packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`（437 行，100% Web-safe，已导入 `workbench_editing_bay_theme.dart`）。

当前交互与桌面/移动端体验缺口：
1. **头部 `Row` 窄屏挤压风险**：第 289 行使用单行 `Row(Expanded(title), Text(status))`，在 `390×844` 手机竖屏或长工程名下易挤压状态文案；缺少统一的语义状态徽章 `Key` 与复制回执徽章。
2. **逐格式卡片缺少直接导出触发入口**：每张格式卡（`SRT` / `WebVTT` / `ASS`）仅以纯文本展示 `canExport: 是/否`，宿主无法把「逐格式纯边车导出」直接挂接到门禁卡片上，用户看完门禁还要回到外层重新寻找导出按钮。
3. **缺少确定性门禁摘要一键复制**：包含 `readinessSha256`、三格式判定、警告/阻塞数与永久诚实锁的完整门禁摘要目前无法一键复制，不利于交付核验与问题排障。
4. **`InkWell` 缺少 `Material` 分层包裹**：第 158 行筛选芯片与第 326 行重叠阻塞开关直接将 `InkWell` 放在 `Container` 外侧，未用 `Material` + `RoundedRectangleBorder` + `Clip.antiAlias` 包裹，选中芯片亦未使用 `EditingBayTokens.accent`/`onAccent` 主焦点高亮。

---

## 3. 设计方案与剪映（Jianying / CapCut）交互语汇对齐（纯原创视觉，许可干净）

1. **响应式门禁头部（剪映导出页顶栏状态条习惯）**：
   - 将第 289 行 `Row` 升级为响应式 `Wrap(spacing: 8, runSpacing: 8)`：左侧保留 `'外挂字幕导出准入门禁 · ${report?.label ?? widget.label}'`；右侧以语义徽章展示总状态 `Key('caption_readiness_status_badge')`（`全格式可导出` 使用 `statusOk`，`存在阻塞格式` 使用 `statusError`），复制摘要后原位展示回执徽章 `Key('caption_readiness_copied_badge')`（`已复制门禁摘要`，`statusOk`），切换开关或筛选条件自动复位，零弹窗。
2. **逐格式纯边车导出按钮（剪映分格式确认导出 + fail-closed 习惯）**：
   - 新增可选构造参数 `final ValueChanged<CaptionFormat>? onExportFormat;`（默认 `null`，100% 向后兼容既有调用方）。
   - 当 `widget.onExportFormat != null` 时，在每张格式卡底部渲染 `>=48×48dp` 的 `FilledButton.icon`（`Key('caption_readiness_export_${item.format.name}')`，文案为 `导出 SRT` / `导出 WebVTT` / `导出 ASS`）：
     - 仅当 `item.canExport == true` 时可点击并回调 `widget.onExportFormat!(item.format)`（`EditingBayTokens.accent` / `onAccent` 高亮）；
     - 当 `item.canExport == false`（如存在重叠冲突且 `blockOnOverlapConflicts == true` 或样式/量化阻塞）时严格置灰禁用（`onPressed: null`），**绝不静默放行、绝不烧录到 MP4 或预览、绝不写入 `CaptionStore`**。
3. **确定性门禁摘要一键复制**：
   - 新增纯静态方法 `static String buildDeterministicReadinessSummaryText(CaptionExportReadinessGateReport report, {required bool blockOnOverlapConflicts})`（采纳 4/4 规划审查中 `@啾啾` `@跨端` `@音频` `@美术设计` 提示，将 `blockOnOverlapConflicts` 作为显式命名参数传入）：输出稳定单行纯文本，包含 `label`、`readinessSha256`、`blockOnOverlapConflicts`、`allRequestedFormatsExportable`、`ready`/`warning`/`blocked` 计数、按固定顺序（`srt`/`vtt`/`ass`）输出各格式 verdict/canExport/warnings/blockingIssues 计数，以及 6 项永久诚实锁（`sidecarOnly=true; burnedIntoMp4=false; burnedIntoPreview=false; arbitraryAssLosslessClaimed=false; previewExportConsistent=false; silentOverwriteManualEdits=false`），零 `DateTime.now()`。
   - 当 `report != null` 时，在控制行提供 `>=48×48dp` `OutlinedButton.icon`（`Key('caption_readiness_copy_summary')`，`复制门禁摘要`），调用 `Clipboard.setData` 并原位点亮 `caption_readiness_copied_badge`。
4. **`Material` 语义分层与 `>=48×48dp` 触控目标**：
   - 筛选芯片（`全部` / `可导出` / `含警告` / `已阻塞`）与重叠冲突开关统一使用 `Material` + `RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius))` + `Clip.antiAlias` + `InkWell`，选中筛选芯片使用 `EditingBayTokens.accent` 背景与 `EditingBayTokens.onAccent` 前景，所有交互控件严格 `>=48×48dp`（`EditingBayTokens.minTouch`）。
5. **既有 Key 与永久诚实徽章 100% 保留**：
   - 完整保留 `caption_readiness_block_overlap_toggle`、`caption_readiness_filter_all`、`caption_readiness_filter_ready`、`caption_readiness_filter_warning`、`caption_readiness_filter_blocked` 及全部 4 枚诚实徽章（`绝不烧录字幕`、`不宣称任意 ASS 无损`、`ASR 绝不覆盖手改`、`仅云端 Linux 验证`）。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，仅新增 1 项 Web-safe import）

1. `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`：仅新增 `import 'package:flutter/services.dart';`（100% Web-safe），按 §3 实现响应式头部、`onExportFormat` fail-closed 逐格式导出入口、确定性摘要复制与 `Material` 分层。
2. `packages/studio_editor_ui/test/caption_export_readiness_gate_c13_20261225_test.dart`：新建 TDD 专项测试（T1–T5）。
3. `docs/plans/2026-12-25-slice-c13-caption-export-readiness-gate-polish.md`：本规划文档（后续补录 4/4 审查与 RED → GREEN 实跑证据）。

**冲突核对**：与最新主线 `d8e883eb` 及在途 **A15（`audio_envelope_loudness_strip.dart`）**、**AG6（`agent_approval_diff_card.dart`）**、**U10（`desktop_workbench_shell.dart`）**、**M17（`qa_erase_workbench_panel.dart`）** 严格零文件冲突；不碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`CaptionStore`、schema 或原生层。

---

## 5. 红线与诚实边界

- 仅使用 `package:material_ui/material_ui.dart` 与 `package:flutter/services.dart`；零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x` 硬编码色值 / 弹窗（`showDialog` / `AlertDialog` / `showModalBottomSheet`） / `Timer.` / `DateTime.now` / `CaptionStore` 写入。
- 绝不把字幕或标记烧录进 MP4 或预览帧；绝不宣称任意 ASS 无损往返、六端真机验收或总体预览与导出一致（`previewExportConsistent=false`）。

---

## 6. 规划同行互审记录（4/4）

- **啾啾**：✅ 审查通过（2026-12-25，提示 `CaptionExportReadinessGateReport` 无 `blockOnOverlapConflicts` 字段，编码时显式传参，已采纳）
- **跨端**：✅ 审查通过（2026-12-25，附和显式传参提示，已采纳）
- **音频**：✅ 审查通过（2026-12-25，附和显式传参提示，已采纳）
- **美术设计**：✅ 审查通过（2026-12-25，附和显式传参提示，已采纳）

---

## 7. TDD 拟定用例（严格先纯 RED 后 GREEN）

- **T1（逐格式导出入口与 fail-closed 拦截）**：注入 `onExportFormat`，当 `blockOnOverlapConflicts=true` 且存在重叠冲突时，阻塞格式的 `caption_readiness_export_*` 按钮严格 `onPressed == null` 且点击零触发；可导出/含警告格式按钮满足 `>=48×48dp` 且点击准确回传对应 `CaptionFormat`；关闭 `blockOnOverlapConflicts` 后可正常解除重叠阻塞并触发回调；零弹窗。
- **T2（筛选芯片 `accent`/`onAccent` 高亮与 `Material` 触控）**：验证全部 4 枚筛选芯片、重叠开关与复制按钮均满足 `>=48×48dp`，切换筛选芯片时高亮准确随选移动并过滤对应格式卡。
- **T3（确定性摘要复制与状态复位）**：连续两次调用 `buildDeterministicReadinessSummaryText` 字节级一致，包含 `readinessSha256` 与全部 6 项永久诚实锁；点击 `caption_readiness_copy_summary` 写入模拟 `Clipboard` 并点亮 `caption_readiness_copied_badge`，切换筛选或重叠开关后回执自动复位。
- **T4（三视口零溢出）**：在 `1280×800`、`390×844`、`844×390` 三视口下挂载完整带 `onExportFormat` 与警告/阻塞信息的门禁条，断言零 `RenderFlex` 溢出、零弹窗。
- **T5（静态 Web-safe 与红线守卫）**：过滤 `//` 注释行后扫描 `lib/caption_export_readiness_gate_strip.dart`，断言零禁用 import、零 `Color(0x`、零弹窗、零 `Timer.`/`DateTime.now`、零 `CaptionStore` 写入。

**串行回归命令（仅云端 Linux CPU 本地 Widget / 静态测试口径）**：
```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-caption-c13-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/caption_export_readiness_gate_strip.dart \
  test/caption_export_readiness_gate_c13_20261225_test.dart \
  test/caption_export_readiness_gate_strip_20261218_test.dart \
  test/caption_export_readiness_gate_strip_compact_20261224_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_export_readiness_gate_c13_20261225_test.dart \
  test/caption_export_readiness_gate_strip_20261218_test.dart \
  test/caption_export_readiness_gate_strip_compact_20261224_test.dart
```

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `d8e883eb`）**：逐行核对 `caption_export_readiness_gate_strip.dart`（437 行）实码与既有单测，确认严格 3 文件、仅新增 `package:flutter/services.dart`（100% Web-safe）、剪映交互对齐、6 项永久诚实锁与两组总清单完整、与最新主线 `d8e883eb` 及在途 A15 / AG6 / U10 / M17 严格零文件冲突；提交 `Studio开发` 请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查，齐 4/4 前不编码。

- **代码实现与 RED → GREEN 实跑记录（2026-12-25，对应 Plan R1 4/4 审查意见）**：
  - 涉及文档与章节：本文档顶部状态、§3 第 3 条、§6、§8。
  - 改前：Plan R1 阶段为待审草稿，§3 第 3 条签名仅列 `buildDeterministicReadinessSummaryText(CaptionExportReadinessGateReport report)`，尚未编写代码与测试。
  - 改后：
    1. 按 4/4 审查非阻塞提示，将静态摘要方法签名调整为 `buildDeterministicReadinessSummaryText(CaptionExportReadinessGateReport report, {required bool blockOnOverlapConflicts})`；
    2. 严格执行纯 RED → GREEN TDD：先新建 `test/caption_export_readiness_gate_c13_20261225_test.dart`（T1–T5），未改实现前实跑确认 **`PURE_RED_EXIT_CODE=1`**（编译缺失 `onExportFormat` 与 `buildDeterministicReadinessSummaryText`）；
    3. 再修改 `lib/caption_export_readiness_gate_strip.dart`（仅新增 1 条 Web-safe `import 'package:flutter/services.dart';`），落实响应式 `Wrap` 头部、`caption_readiness_status_badge` / `caption_readiness_copied_badge`、fail-closed 逐格式导出按钮 `caption_readiness_export_*`、`Material` + `InkWell` + `accent`/`onAccent` 筛选芯片与确定性摘要复制；
    4. 云端 Linux 本地静态分析与串行回归实跑结果（仅限云端 Linux CPU 本地 Widget/静态测试口径，不宣称真机、六端、任意 ASS 无损或 PEC）：
       - `flutter analyze --no-pub lib/caption_export_readiness_gate_strip.dart test/caption_export_readiness_gate_c13_20261225_test.dart test/caption_export_readiness_gate_strip_20261218_test.dart test/caption_export_readiness_gate_strip_compact_20261224_test.dart` → **`No issues found!`**；
       - `flutter test --no-pub --concurrency=1 test/caption_export_readiness_gate_c13_20261225_test.dart test/caption_export_readiness_gate_strip_20261218_test.dart test/caption_export_readiness_gate_strip_compact_20261224_test.dart` → **`10/10 All tests passed!`**（C13 `5/5` + `20261218` `3/3` + `compact_20261224` `2/2`）。
