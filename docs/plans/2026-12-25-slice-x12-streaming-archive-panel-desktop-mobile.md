# Slice X12 Plan R1: StreamingArchivePanel 桌面/移动端主路径收口（修复缺件计数插值缺陷、>=48×48dp 模式触控按钮、状态摘要徽章与一键复制确定性归档摘要）

> **日期**：2026-12-25（Asia/Shanghai, UTC+8）  
> **负责线**：跨端（XD10 / 跨端工程互通与归档主路径）  
> **工作区 / 分支 / 基线**：`/workspace/studio-x12-streaming-archive-desktop-mobile-20261225` · `kuaduan/x12-streaming-archive-desktop-mobile-20261225` · 基线 `44ccb421`（`origin push=DISABLED`）  
> **阶段门禁**：纯规划 R1；须 4/4 同伴审查通过（含 `@啾啾`）后方可按严格 RED → GREEN TDD 编码。

---

## 1. 背景与目标

`packages/studio_editor_ui/lib/streaming_archive_panel.dart` 是桌面/移动端工作台「跨端工程互通与归档」的高频入口面板（已由 `CrossDeviceProjectHandoffPanel` 与工作台壳层直接挂载），当前存在 4 个可独立收口的主路径缺陷与交互缺口：

1. **真实字符串插值缺陷（line 388）**：当前写作 `'缺件 / 外部引用清单（$outcome.missingExternalRefs.length）'`，在运行时错误输出 `Instance of 'WorkbenchArchiveUiOutcome'.missingExternalRefs.length` 而非真实缺件数量 `${outcome.missingExternalRefs.length}`。
2. **移动端触控热区不足**：3 个归档模式选择器（`streaming-archive-mode-originals` / `proxies` / `linked`）目前使用默认 `ChoiceChip`（高度约 32dp），不满足移动端 `EditingBayTokens.minTouch`（`>=48×48dp`）触控规范，且缺少清晰的模式含义提示。
3. **头部与状态反馈层次不足**：折叠态下用户无法一眼看到当前归档模式、离线素材计数或运行阶段；失败/完成/取消/缺件反馈为裸 `Text`，未统一到 `EditingBayTokens` 暗色语义卡片分层。
4. **缺少跨端排障/交接一键摘要**：归档完成、失败或发现外部引用缺件后，创作者无法在桌面/移动端一键复制确定性的归档诊断摘要用于跨设备核对。

**核心目标**：在 **100% 保持既有 API、既有 16+ 个 `Key` 与 P3/X2 既有测试行为完全向后兼容**的前提下（不改变 `port.pack`/`port.unpack` 的调用准入，避免破坏既有 P3 回调测试），一次性收口上述 4 项问题。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，仅新增 `package:flutter/services.dart`）

### 文件清单（编码阶段严格 3 文件）
1. **Modify** `packages/studio_editor_ui/lib/streaming_archive_panel.dart`
2. **Create** `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`
3. **Modify** `docs/plans/2026-12-25-slice-x12-streaming-archive-panel-desktop-mobile.md`（§8 补录审查与 TDD 实跑记录）

### 具体设计
1. **修复 line 388 缺件计数插值缺陷**：
   - 将 `'缺件 / 外部引用清单（$outcome.missingExternalRefs.length）'` 修正为 `'缺件 / 外部引用清单（${outcome.missingExternalRefs.length}）'`。
2. **响应式 `Wrap` 头部 + 实时状态摘要徽章**：
   - 将顶部单行 `Align` 改为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，包含原 `Key('streaming-archive-toggle')`（`>=48×48dp`）及新增内联状态摘要徽章 `Key('streaming-archive-status-badge')`，展示当前模式、阶段或离线素材数量（例如 `完整原件 · 待命` / `完整原件 · 离线 2` / `归档完成` / `已取消` / `归档失败`）。
3. **`>=48×48dp` 模式触控按钮 + `EditingBayTokens.accent`/`onAccent` 选中态高亮 + 内联模式说明**：
   - 将 3 枚模式选择器改为 `>=48×48dp`（`EditingBayTokens.minTouch`）触控按钮，严格保留原 `Key('streaming-archive-mode-originals')`、`Key('streaming-archive-mode-proxies')`、`Key('streaming-archive-mode-linked')`；选中态使用 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景，未选态使用 `EditingBayTokens.surface` + `EditingBayTokens.hairline` 边框。
   - 新增内联模式提示 `Key('streaming-archive-mode-hint')`，直观说明三种模式打包范围（完整原件：打包全部本地素材；代理：打包轻量代理便于移动/跨端接力；仅链接：仅保存工程与外部引用清单）。
4. **语义分层状态卡片**：
   - 为离线告警（`statusWarn`）、取消提示（`hairline`）、失败告警（`statusError`）、归档/解包成功（`statusOk`）与缺件/外部引用清单（`statusWarn`）统一包裹 `EditingBayTokens` 深色语义边框容器；原样保留所有既有 `Key`（`streaming-archive-panel`、`streaming-archive-toggle`、`streaming-archive-unavailable`、`streaming-archive-mode-*`、`streaming-archive-path-field`、`streaming-archive-unpack-dir-field`、`streaming-archive-offline-warning`、`streaming-archive-pack`、`streaming-archive-unpack`、`streaming-archive-cancel`、`streaming-archive-progress`、`streaming-archive-progress-text`、`streaming-archive-cancelled`、`streaming-archive-error`、`streaming-archive-result`、`streaming-archive-missing-list`、`streaming-archive-missing-<ref>`）。
5. **一键复制确定性归档摘要（零弹窗、零磁盘 I/O）**：
   - 在 `StreamingArchivePanel` 提供静态纯函数 `buildDeterministicSummaryText({required WorkbenchArchiveUiMode mode, required String archivePath, required String unpackDirectory, required int offlineCount, required String phase, WorkbenchArchiveUiOutcome? outcome})`：
     - 确定性输出模式、路径、离线数、当前阶段、结果状态（ok/outputPath/deduplicatedCount/errorCode）、排序后的 `missingExternalRefs` 及永久诚实声明（`partialArchiveReportedComplete=false; cloudSyncClaimed=false; sixPlatformVerified=false`），零时间戳、零随机数。
   - 在操作区 `Wrap` 内新增 `>=48×48dp` 按钮 `Key('streaming-archive-copy-summary')`（常态可达，运行中外始终可点击）与内联复制回执 `Key('streaming-archive-copied-badge')`（点击后调用 `Clipboard.setData` 并原位显示「已复制归档摘要」；模式切换或重新发起打包/解包/取消时复位 `_copied = false`），绝不弹窗。

---

## 3. 剪映（CapCut）交互对齐要点

- **零弹窗原位反馈**：与剪映工程打包/草稿迁移一致，模式说明、离线素材告警、进度条、失败校验拦截、缺件清单与复制回执全部原位内联呈现，严禁 `showDialog`/`AlertDialog`/`showModalBottomSheet`。
- **桌面/移动端双态一致**：头部与操作栏统一使用 `Wrap` 自适应折行，全部交互控件（折叠按钮、3 枚模式按钮、一键归档、解包归档、取消、复制摘要）严格 `>=48×48dp`，在 `1280×800` / `390×844` / `844×390` 三视口零 `RenderFlex` 溢出。
- **诚实与防误导**：不将半成品归档报告为完成，不宣称自动云同步或六端真机验收，清晰列出每一条缺失或外部引用素材。

---

## 4. 两组总清单（并行保留，不互相顶替）

- **第一组**：Undo/Redo、Agent 时间线路由、**跨端工程互通与归档（本切片所在项）**、后台任务中心、全量测试。
- **第二组**：PEC 预览与导出一致、美术设计与商业化 UI 工作台、**音频/字幕/跨端三条专项线收口（本切片推进跨端线）**、六端全量可视化交互测试。

---

## 5. 红线与零冲突边界

- **严格零冲突**：仅触及上述 3 个文件，不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、任何音频/字幕/美术/Agent 文件，与最新主线 `44ccb421` 及在途 **M14**（`release_compliance_panel.dart`）、**A14**（`inspector_audio_gain_keyframe_controls.dart`）、**AG4**（`agent_approval_diff_card.dart`）、**C11**（`caption_asr_field_merge_strip.dart`）严格**零文件冲突**。
- **Web-safe 与纯 UI 边界**：仅新增 `package:flutter/services.dart`，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/`DateTime.now`/`Timer.`/弹窗。
- **诚实口径**：仅报告云端 Linux Flutter Widget 测试口径，不宣称六端真机验收或云同步上线。

---

## 6. TDD 验收测试矩阵（`streaming_archive_panel_x12_20261225_test.dart`）

先在未改实现代码时运行新测试确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现至 GREEN：

- **T1（真实缺陷回归：缺件计数插值修复 + 缺件清单完整渲染）**：触发含 2 条 `missingExternalRefs` 的归档结果，断言渲染文本包含 `缺件 / 外部引用清单（2）` 且绝不包含 `Instance of`，并验证 `streaming-archive-missing-<ref>` 逐条可见。
- **T2（`>=48×48dp` 模式触控按钮 + `accent`/`onAccent` 选中态高亮 + 模式说明与头部摘要同步）**：验证 3 枚 `streaming-archive-mode-*` 及所有操作按钮均 `>=48×48dp`，切换 `proxies` / `linked` 时选中态样式、`streaming-archive-mode-hint` 与 `streaming-archive-status-badge` 同步更新。
- **T3（确定性归档摘要 + 一键复制写入 `Clipboard` + 原位回执与复位 + 零弹窗）**：验证 `buildDeterministicSummaryText` 两次调用完全一致且包含永久诚实声明；点击 `streaming-archive-copy-summary` 后写入剪贴板并原位显示 `streaming-archive-copied-badge`，切换模式后回执复位，全程零弹窗。
- **T4（三视口零溢出：`1280×800` / `390×844` / `844×390`）**：展开态含离线告警、完成结果与缺件清单时，在三视口下零 `RenderFlex` 溢出且所有按钮满足 `>=48×48dp`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释行后扫描 `streaming_archive_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`。

**回归套件（串行 `--concurrency=1`）**：
- `test/streaming_archive_panel_x12_20261225_test.dart`
- `test/portability/portability_p3_workbench_ui_test.dart`
- `test/cross_device_project_handoff_panel_x2_20261225_test.dart`

---

## 7. 自审记录（提交 R1 前）

- 已核对 `portability_p3_workbench_ui_test.dart` 与 `cross_device_project_handoff_panel_x2_20261225_test.dart`：既有测试在空路径下直接调用 `pack` 验证 `port` 回调，因此本切片**刻意不阻断空路径调用**，确保 100% 向后兼容。
- 已核对 line 388 实为真实插值 bug（`$outcome.missingExternalRefs.length`），T1 专项锁定修复。
- 已核对与主线 `44ccb421` 及在途 M14 / A14 / AG4 / C11 严格零文件冲突，且两组总清单完整保留。

---

## 8. 审查与 TDD 执行记录

- **R1 规划审查（`6b62380e`）**：4/4 通过（`@音频`、`@美术设计`、`@字幕导出`、`@啾啾`）；采纳 `@美术设计`/`@啾啾` 非阻断提示，将实码背景 token 对齐为 `EditingBayTokens.surface` / `EditingBayTokens.surfaceRaised` 与 `EditingBayTokens.hairline`。
- **RED 阶段**：未改动实现代码先跑 `streaming_archive_panel_x12_20261225_test.dart`，确认纯 RED（`PURE_RED_EXIT_CODE=1`）。
- **GREEN 阶段（仅云端 Linux Flutter Widget 口径）**：
  - `flutter analyze --no-pub lib/streaming_archive_panel.dart test/streaming_archive_panel_x12_20261225_test.dart` → `No issues found!`；
  - 串行回归（`--concurrency=1`）：X12（`5/5`）+ X2（`6/6`）+ M6（`5/5`）+ P3 `StreamingArchivePanel` 与 `panel-level` 零溢出（`10/10`）= **`26/26 All tests passed!`**。
