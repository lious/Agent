# Slice C27 规划 R1：`CaptionAsrFieldMergeStrip` 剪映式深色 ASR 手改保护条、五态总览徽标与全量无障碍打磨

> **日期**：2026-12-26  
> **负责助手**：字幕导出  
> **工作区 / 分支 / 基线**：`/workspace/studio-caption-c27-20261226` · `caption/c27-asr-field-merge-strip-polish-20261226` · 基线 `95a11772`（`origin push=DISABLED`）  
> **当前状态**：**代码已实现并完成云端 Linux 自测（严格 3 文件，零新增 import，纯 RED → GREEN，21/21 串行回归通过，提请 4/4 同伴独立只读复测）**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub -j 1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返（`arbitraryAssLosslessClaimed=false`）；严守 **ASR 绝不覆盖手改**（`asrNeverOverwritesManual=true`）、**绝不把字幕/标记烧录进 MP4 或预览**（`burnInToMp4OrPreview=false`）、零 `CaptionStore` 写入与零弹窗。

---

## 0. 全局路线图对齐（完整保留组 A / 组 B 双总清单，两组均未清零）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为只读字段级 ASR 合并诊断条，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：零新增 import、100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：不改后台任务队列协议）
5. **全量测试**（保留：本切片新增 C27 T1–T5 并串行回归 5 份既有相关测试；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 永久诚实锁不变）
7. **美术设计与商业化 UI 工作台**（保留：使用既有 `EditingBayTokens` 语义色，零硬编码 `Color(0x...)`，不改 `workbench_editing_bay_theme.dart`）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 C27 直接推进 I-010 字幕专项线核心红线「ASR 重跑绝不覆盖手改」对应的主壳内联诊断条 `CaptionAsrFieldMergeStrip`（挂载于 `caption_delivery_diagnostics_dock.dart:763`）的剪映式五态总览、全量无障碍语义、6 项永久诚实锁与多路无 `Timer` 自动复位闭环**）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态检查与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核查与剪映（CapCut / Jianying）交互逻辑对齐

核查基线 `95a11772` 上 `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`（540 行，真实挂载于 `CaptionDeliveryDiagnosticsDock`）：已具备字段级 ASR 重跑差分合并计划展示、缺失未保护句移除策略切换、三态决策筛选（全部 / 手改保护与拦截 / 仅 ASR 更新）、点击字幕决策卡回调跳转、零时钟确定性摘要 `buildDeterministicSummaryText` 与 `package:flutter/services.dart` 剪贴板复制（**零新增 import**）。

对照剪映（CapCut）专业深色工作台「智能字幕重跑 / 手改差异核对」交互习惯与 C24–C26 统一打磨规范，逐项列出当前五处缺口与对齐逻辑：
1. **剪映式顶部五态总览徽标（`statusBadgeKey` + `Semantics(liveRegion: true)`）**：剪映在字幕识别核对面板顶部以一眼可辨的语义状态色区分「校验异常 / 阻断未放行 / 已拦截手改覆盖 / 就绪（含待应用更新）/ 空载就绪」，而当前仅有 2 态且无 `liveRegion`，在输入校验失败（`caption_asr_merge_error_card`）时甚至未渲染状态徽标。
2. **剪映式无障碍与键盘焦点语义（`MergeSemantics + Semantics(button: true, selected: ...)`）**：剪映桌面与移动高密度工具条要求每枚策略开关、筛选芯片、复制按钮与可点选字幕决策行均暴露明确按钮角色与选中态；当前全文件 540 行**零 `Semantics` / `MergeSemantics`**，读屏器无法识别 5 枚交互按钮及可点选字幕决策卡（`onSelectCueId != null`）的选中态。
3. **关键提示与拦截横幅即时播报（`Semantics(liveRegion: true)`）**：剪映在手改删除被拦截、存在阻断项、筛选结果为空、复制成功或输入校验 Fail-Closed 报错时需即时向辅助技术播报，当前 5 处状态横幅均未包 `liveRegion`。
4. **6 项永久诚实锁（`permanentHonestyLocks`）统一暴露**：在 100% 保留既有 4 枚诚实芯片与 `buildDeterministicSummaryText` 既有字段的基础上，新增公开 `permanentHonestyLocks` 常量并完整写入确定性摘要，避免摘要口径漂移。
5. **剪映式无 `Timer` 多路自动复位与可选复制回调**：当前切换筛选芯片（`全部 / 手改保护 / 仅 ASR 更新`）或点击选中某条字幕决策卡时，`_copiedSummary` 不会自动复位；补齐「策略切换 / 筛选切换 / 决策点选 / `didUpdateWidget` 输入变化」四路零时钟无 `Timer` 自动复位，并新增向后兼容的可选 `onSummaryCopied` 回调。

---

## 2. 方案对比

| 方案 | 结论与理由 |
| --- | --- |
| **A. 原位打磨 `CaptionAsrFieldMergeStrip`（兼容构造签名 + 保留全部既有 Key 与业务计划逻辑）** | **选用**。零破坏 `CaptionDeliveryDiagnosticsDock` 挂载与既有 Batch 15 / C11 测试；零新增 import（100% Web-safe），一次性收口五态 `liveRegion` 徽标、全量按钮与决策卡语义、6 项 `permanentHonestyLocks` 与四路无 `Timer` 自动复位。 |
| B. 改写 `planCaptionAsrFieldMerge` 规划器或新建独立 Strip | 不选。规划器字段级保护逻辑已稳定且覆盖完备，新建 Strip 会造成主壳双份维护。 |

---

## 3. 详细设计

### 3.1 兼容签名、公开静态 Key 别名与既有不变量（100% 保留）
- **向后兼容构造签名**：保留原有必填/可选参数不变，仅追加可选 `final ValueChanged<String>? onSummaryCopied;`。
- **保留全部既有 Key 字符串并公开静态常量**（零破坏任何既有测试）：
  - `static const Key statusBadgeKey = Key('caption_asr_merge_status_badge');`
  - `static const Key errorCardKey = Key('caption_asr_merge_error_card');`
  - `static const Key toggleRemoveMissingKey = Key('caption_asr_toggle_remove_missing_unprotected');`
  - `static const Key copySummaryKey = Key('caption_asr_copy_summary_button');`
  - `static const Key copiedBadgeKey = Key('caption_asr_copied_badge');`
  - `static const Key filterAllKey = Key('caption_asr_filter_all');`
  - `static const Key filterProtectedKey = Key('caption_asr_filter_protected');`
  - `static const Key filterAppliedKey = Key('caption_asr_filter_applied');`
  - `static const Key filterEmptyKey = Key('caption_asr_filter_empty');`
- **保留全部既有 4 枚诚实芯片文案与规划器回调**（`ASR 绝不覆盖手改`、`绝不烧录字幕`、`不宣称任意 ASS 无损`、`仅云端 Linux 验证`）。

### 3.2 五态总览徽标（`statusBadgeKey`，`Semantics(liveRegion: true)`）
使用 `EditingBayTokens` 语义色（零硬编码 `Color(0x...)`），并保持既有 `'就绪'` / `'存在阻断'` 关键字兼容：
1. **输入校验失败（Fail-Closed）**（`_validationError != null || _plan == null`）：`校验失败（Fail-Closed）`（`EditingBayTokens.statusError`），渲染于 `errorCardKey` 顶部，且 Fail-Closed 隐藏 `copySummaryKey`。
2. **存在阻断**（`!plan.ready`）：`存在阻断（未放行）`（`EditingBayTokens.statusError`）。
3. **就绪 · 已拦截手改覆盖/删除**（`plan.ready && (plan.blockedOverrideCount > 0 || plan.blockedManualDeleteCueIds.isNotEmpty)`）：`就绪（手改受保护 · 已拦截覆盖）`（`EditingBayTokens.statusWarn`）。
4. **就绪 · 手改受保护**（`plan.ready && plan.decisions.isNotEmpty`）：`就绪（手改受保护）`（`EditingBayTokens.statusOk`）。
5. **就绪 · 空载无待合并字幕**（`plan.ready && plan.decisions.isEmpty`）：`就绪（空载无字幕）`（`EditingBayTokens.textSecondary`）。

### 3.3 全量无障碍语义、6 项永久诚实锁与四路无 `Timer` 复位
- **全量交互控件 `MergeSemantics + Semantics(button: true, selected: ...)` + `>= EditingBayTokens.minTouch`（48×48dp）**：
  1. `toggleRemoveMissingKey`（`selected: _allowRemoveMissingUnprotected`）
  2. `copySummaryKey`（`selected: _copiedSummary`）
  3. `filterAllKey`（`selected: _filter == _AsrDecisionFilter.all`）
  4. `filterProtectedKey`（`selected: _filter == _AsrDecisionFilter.protected`）
  5. `filterAppliedKey`（`selected: _filter == _AsrDecisionFilter.applied`）
  6. 可点选字幕决策卡 `Key('caption_asr_decision_${decision.cueId}')`（当 `widget.onSelectCueId != null` 时外包 `MergeSemantics + Semantics(button: true, selected: selected)`）。
- **`Semantics(liveRegion: true)`**：覆盖 `statusBadgeKey`、`copiedBadgeKey`、`errorCardKey`、拦截手改删除横幅、阻断项横幅与 `filterEmptyKey`。
- **6 项永久诚实锁（`permanentHonestyLocks`）**：
  - `asrNeverOverwritesManual=true`
  - `burnInToMp4OrPreview=false`
  - `arbitraryAssLosslessClaimed=false`
  - `verifiedOnCloudLinuxOnly=true`
  - `sixPlatformVerified=false`
  - `previewExportConsistent=false`
  - 并在 `buildDeterministicSummaryText(plan)` 保留全部既有字段行后追加 `honestyLocks: ...` 确定性行（严格零时钟，禁用 `DateTime.now` / `Timer.`）。
- **四路无 `Timer` 自动复位**：触发 `_toggleRemoveMissingUnprotected()`、切换 3 枚筛选芯片、点选决策卡或 `didUpdateWidget` 变更 `existingCues` / `asrCandidates` / `initialAllowRemoveMissingUnprotected` 时，立即置 `_copiedSummary = false`。

---

## 4. 文件边界（严格 3 文件，齐 4/4 后实施）

1. `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`（**零新增 import**，100% Web-safe）
2. `packages/studio_editor_ui/test/caption_asr_field_merge_strip_c27_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-c27-asr-field-merge-strip-polish.md`（编码后补录 R2 审批与 RED → GREEN 实证）

- 与最新主线 `95a11772` 及在途切片（M36 / X30 / A25 / AG19）**严格零文件冲突**。
- 绝不触碰 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、音频/I-023、跨端协议、编辑器逆操作、schema 或共享检出 `/workspace/agent-foundation-20261125`。

---

## 5. 纯 RED → GREEN 验收矩阵与串行回归集

- **T1（既有 Key 保真 + 五态 `liveRegion` `statusBadgeKey` + 校验失败 Fail-Closed 隐藏复制）**：依次覆盖校验失败、存在阻断、就绪·已拦截覆盖、就绪·手改受保护、就绪·空载 5 态，断言 `statusBadgeKey` 文案与 `isLiveRegion == true`，并验证校验失败态隐藏 `copySummaryKey`。
- **T2（全量 5 枚按钮 + 可点选决策卡 `MergeSemantics + Semantics(button, selected)` 与横幅 `liveRegion`）**：逐一断言 `toggleRemoveMissingKey`、`copySummaryKey`、`filterAllKey`、`filterProtectedKey`、`filterAppliedKey` 与 `caption_asr_decision_<cueId>` 的 `isButton == true` 及点击前后 `isSelected`（`Tristate.isFalse` ↔ `Tristate.isTrue`），并断言 `copiedBadgeKey` / `filterEmptyKey` / 拦截横幅 / 阻断横幅为 `liveRegion`。
- **T3（零时钟确定性摘要 + `onSummaryCopied` + 四路无 `Timer` 自动复位）**：验证 `buildDeterministicSummaryText` 同输入字节级恒等且包含既有 4 项及全部 6 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入剪贴板、触发 `onSummaryCopied` 并展示 `copiedBadgeKey`；分别经切换筛选芯片、点选决策卡、切换缺失移除策略及 `didUpdateWidget` 更新输入后立即自动复位 `_copiedSummary`。
- **T4（三视口零溢出 + `>= 48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染无 `RenderFlex` 溢出、零弹窗，且全部交互控件满足 `>= EditingBayTokens.minTouch`。
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/caption_asr_field_merge_strip.dart`（过滤注释行）断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`SimpleDialog`/`Dialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`/`CaptionStore`，并校验 6 项 `permanentHonestyLocks`。

### 串行回归集（实施后实跑，已逐一核实路径存在）
1. `test/caption_asr_field_merge_strip_c27_20261226_test.dart`（新增）
2. `test/caption_asr_field_merge_strip_20261218_test.dart`
3. `test/caption_asr_field_merge_c11_20261225_test.dart`
4. `test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`
5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 6. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 / 2026-12-26 | `docs/plans/2026-12-26-slice-c27-asr-field-merge-strip-polish.md` 全文 | 无（新建文档） | 基于最新主线 `95a11772` 撰写 Slice C27 规划 R1：完整保留组 A/B 双总清单，对齐剪映字幕重跑手改保护核对习惯，规划 `CaptionAsrFieldMergeStrip` 五态 `liveRegion` `statusBadgeKey`、全量 5 枚按钮与可点选决策卡 `MergeSemantics + Semantics(button, selected)`、5 处横幅 `liveRegion`、6 项 `permanentHonestyLocks`、四路无 `Timer` 自动复位、严格 3 文件零新增 import Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查 |
| R2 / 2026-12-26 | `docs/plans/2026-12-26-slice-c27-asr-field-merge-strip-polish.md` 状态与第 6 节；`lib/caption_asr_field_merge_strip.dart`；`test/caption_asr_field_merge_strip_c27_20261226_test.dart` | 规划 R1（纯规划 1 文件，零 `.dart` 改动） | 获 `@音频` `@啾啾` `@跨端` `@美术设计` 4/4 审批后按纯 RED → GREEN 完成编码：新增 T1–T5 先行纯 RED（`C27_PURE_RED_EXIT_CODE=1`）；零新增 import 原位实现 9 枚静态 Key 别名、五态 `liveRegion` `statusBadgeKey`（校验失败态 Fail-Closed 隐藏复制）、全量 5 枚按钮与可点选决策卡 `MergeSemantics + Semantics(button, selected)`、6 项 `permanentHonestyLocks`、可选 `onSummaryCopied` 与四路无 `Timer` 自动复位；`C27_REDLINE: CLEAN`、`flutter analyze --no-pub` 0 issues、5 文件串行回归 `21/21 All tests passed!`（限云端 Linux 口径） | 4/4 规划通过（`b4249208`），提交代码进入 4/4 独立只读复测 |
