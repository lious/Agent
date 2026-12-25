# Slice C12 规划 R1：`CaptionSidecarImportDiagnosticsStrip` 桌面/移动端预检交互收口（响应式头部、冲突逐条跳转、一键清空与确定性预检摘要复制）

> **日期**：2026-12-25（Asia/Shanghai，UTC+8）
> **负责线**：字幕导出（I-010 字幕边车导入预检、手改/锁定轨保护与降级告警桌面/移动端主路径）
> **工作区 / 分支 / 基线**：`/workspace/studio-caption-c12-20261225` · `caption/c12-sidecar-import-diagnostics-polish-20261225` · 基线 `f53d96d5`（`origin push=DISABLED`）
> **阶段门禁**：纯规划 R1（仅 1 份文档，零源码改动）；须 4/4 同伴审查通过（含 `@啾啾`）后方可按严格 RED → GREEN TDD 编码。

---

## 1. 背景与实码缺口（基线 `f53d96d5`）

逐行核对 `packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart`（408 行，已挂载于 `CaptionDeliveryDiagnosticsDock`），发现 4 处可独立收口的桌面/移动端主路径交互缺口：

1. **头部单行 `Row` 在移动端窄屏易挤压**：第 142–193 行使用单行 `Row` 同时摆放标题与 `caption-import-ready-badge` / `caption-import-blocked-badge`，在 `390×844` 竖屏下易挤压折行；且卡片尚未接入 `EditingBayTokens` 暗色语义分层（`surfaceRaised` / `statusOk` / `statusWarn` / `statusError`）。
2. **格式选择与操作区缺少快捷清空与主操作高亮**：`caption-format-srt` / `vtt` / `ass` 缺少 `EditingBayTokens.accent`/`onAccent` 选中态高亮与 `>=48×48dp` 宽高双维约束；创作者粘贴错误或切换边车文本时，缺少原位「清空文本」（`caption-import-clear-button`）按钮，只能手动全选删除。
3. **手改 / 锁定轨冲突条目不可点击定位**：`report.manualConflicts` 目前仅为静态文本行（`• 导入 #N 与现有 <cueId> 冲突`），创作者在桌面/移动端看到冲突后无法像剪映那样直接点击冲突行定位到时间线对应字幕条目进行核对或解锁。
4. **缺少一键复制确定性预检摘要**：当预检出现 `CAPTION_OVERLAP`、手改/锁定轨冲突或 ASS/VTT 样式降级告警时，创作者无法一键复制确定性的纯文本预检摘要用于跨设备核对或排障。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe）

### 文件清单（编码阶段严格 3 文件）
1. **Modify** `packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart`（仅新增 `package:flutter/services.dart` 与同包 `workbench/editing_bay/workbench_editing_bay_theme.dart`）
2. **Create** `packages/studio_editor_ui/test/caption_sidecar_import_diagnostics_c12_20261225_test.dart`
3. **Modify** `docs/plans/2026-12-25-slice-c12-caption-sidecar-import-diagnostics-polish.md`（§8 补录 4/4 通过与 RED → GREEN TDD 实跑记录）

### 具体设计
1. **响应式 `Wrap` 头部 + `EditingBayTokens` 暗色语义分层**：
   - 将顶部 `Row` 升级为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，100% 保留 `Key('caption-import-diagnostics-strip')`、`Key('caption-import-ready-badge')`、`Key('caption-import-blocked-badge')`。
   - 预检报错（`caption-import-parse-error`）、内部重叠（`caption-internal-overlaps-list`）、手改/锁定轨冲突（`caption-manual-conflicts-list`）统一使用 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.statusError` 语义边框；样式降级告警（`caption-import-warnings-list`）使用 `EditingBayTokens.statusWarn` 语义边框；零硬编码 `Color(0x...)`。
2. **`>=48×48dp` 格式触控按钮 + 原位一键清空**：
   - `caption-format-srt` / `caption-format-vtt` / `caption-format-ass` 统一确保 `>=48×48dp`（`EditingBayTokens.minTouch`）宽高，选中态应用 `EditingBayTokens.accent`/`onAccent`，未选态应用 `EditingBayTokens.surfaceRaised`/`hairline`。
   - 操作区 `Wrap` 内新增 `>=48×48dp` 按钮 `Key('caption-import-clear-button')`（仅在文本、报告或报错非空时启用）：点击后原位清空 `_textController`、`_report`、`_parseError` 与 `_copied` 状态，绝不弹窗。
3. **手改 / 锁定轨冲突逐条点击跳转（100% 向后兼容）**：
   - 在 `CaptionSidecarImportDiagnosticsStrip` 构造函数新增可选回调 `this.onSelectConflictCueId`（`ValueChanged<String>?`，默认 `null`，不破坏任何既有调用方与测试）。
   - 每条 `report.manualConflicts` 使用 `Material(color: Color(EditingBayTokens.surfaceRaised), shape: RoundedRectangleBorder(side: BorderSide(color: Color(EditingBayTokens.statusError)), borderRadius: BorderRadius.circular(8)), clipBehavior: Clip.antiAlias)` 包裹 `InkWell`（`Key('caption-manual-conflict-${conflict.existingCueId}')`，最小尺寸 `>=48×48dp`）；仅当 `widget.onSelectConflictCueId != null` 时可点击回调 `conflict.existingCueId` 并展示原位「定位」提示，绝不写入 `CaptionStore` 或静默覆盖手改字段。
4. **一键复制确定性预检摘要（零弹窗、零磁盘 I/O）**：
   - 新增静态纯函数 `buildDeterministicImportSummaryText(doc.CaptionSidecarImportReport report)`：确定性输出格式、条目数、`importReady`、内部重叠数、手改/锁定轨冲突数及排序后的 `existingCueId`、降级告警数、RTL/Emoji/多行/非整数时码标记、排序后的脚本列表，以及 6 项永久诚实锁（`sidecarOnly=true; burnedIntoMp4=false; burnedIntoPreview=false; arbitraryAssLosslessClaimed=false; previewExportConsistent=false; silentOverwriteManualEdits=false`），零时间戳、零随机数。
   - 当 `report != null` 时，在操作区 `Wrap` 显示 `>=48×48dp` 按钮 `Key('caption-import-copy-summary')`，点击写入 `Clipboard.setData` 并在原位展示 `Key('caption-import-copied-badge')`（「已复制预检摘要」）；切换格式、重新预检或清空文本时自动复位 `_copied = false`，零弹窗。
5. **既有契约 100% 保留**：
   - 保留全部既有 16 个静态 `Key`、`canApply` fail-closed 准入条件（`report.importReady && report.manualConflicts.isEmpty && widget.onApplyVerifiedReport != null`）以及只读预检提示，绝不静默放行冲突、绝不烧录字幕进 MP4/预览。

---

## 3. 剪映（CapCut）交互与行为对齐要点（规划级，不只编码）

| 交互场景 | 剪映行为习惯 | Slice C12 规划落点 |
|---|---|---|
| 字幕导入前预检 | 在当前字幕面板原位切换格式、一键清空重贴、即时展示冲突/重叠/样式降级告警，不弹模态确认框打断剪辑 | 原位 `caption-format-*` + `caption-import-clear-button` + 语义卡片原位展示，零 `showDialog`/`AlertDialog`/`showModalBottomSheet` |
| 手改保护与冲突定位 | 手改字幕绝不静默覆盖；点击冲突条目直接定位到时间线对应字幕核对 | 可选 `onSelectConflictCueId` + `Material`/`InkWell` `>=48×48dp` 冲突行，点击即回传 `existingCueId`，仍严格拦截合入 |
| 桌面与移动端双端触控 | 窄屏头部自动折行不截断，所有格式/操作/冲突行满足拇指触控热区 | 头部与操作区统一 `Wrap`，所有交互控件 `>=48×48dp`，覆盖 `1280×800`/`390×844`/`844×390` 三视口零溢出 |
| 诚实边车口径 | 明确区分纯边车导入与烧录导出，不夸大 ASS 无损往返 | 摘要永久锁定 `sidecarOnly=true; burnedIntoMp4=false; burnedIntoPreview=false; arbitraryAssLosslessClaimed=false; previewExportConsistent=false; silentOverwriteManualEdits=false` |

---

## 4. 两组总清单（并行保留，不互相顶替）

**第一组（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1–AG4 已合入，AG5 代码在审）
3. 跨端工程互通与归档（X8–X11 已合入，X12 代码在审）
4. 后台任务中心
5. 全量测试

**第二组（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M15 已合入至 `f53d96d5`）
8. 音频 / 字幕 / 跨端三条专项线收口（A14、C11 已合入；**本切片 Slice C12 继续推进字幕导出专项线 I-010 桌面/移动端导入预检收口**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写）

---

## 5. 红线与零冲突边界

- **严格零冲突**：仅触及上述 3 文件，不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`CaptionStore`、任何音频/跨端/美术/Agent 文件；与最新主线 `f53d96d5` 及在途 **X12**（`streaming_archive_panel.dart`）、**AG5**（`agent_approval_diff_card.dart`）严格**零文件冲突**。
- **Web-safe 与纯 UI 边界**：仅新增 `package:flutter/services.dart` 与同包 `workbench_editing_bay_theme.dart`；零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/MP4 或预览烧录。
- **诚实口径**：仅报告云端 Linux Flutter Widget 静态分析与串行单元测试结果，绝不宣称任意 ASS 无损往返、六端真机验收或 PEC 整体一致。

---

## 6. TDD 验收测试矩阵（`caption_sidecar_import_diagnostics_c12_20261225_test.dart`）

编码前先跑新测试确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现至 GREEN：

- **T1（格式按钮 `>=48×48dp` + `accent`/`onAccent` 选中态 + 一键清空复位）**：验证 `caption-format-srt/vtt/ass` 与全部操作按钮均 `>=48×48dp`，切换格式高亮正确；点击 `caption-import-clear-button` 后清空文本、报告与报错，且 `caption-import-apply-button` 保持禁用，零弹窗。
- **T2（手改 / 锁定轨冲突逐条点击跳转 `onSelectConflictCueId` + 严格拦截合入）**：构造含手改字段冲突的 `targetDocument`，点击 `caption-manual-conflict-<cueId>` 验证精准回调对应 `existingCueId`，同时 `caption-import-blocked-badge` 可见、`caption-import-apply-button` 禁用且 `targetDocument` 零变更。
- **T3（确定性预检摘要 + 一键复制写入 `Clipboard` + 原位回执与复位）**：验证 `buildDeterministicImportSummaryText` 两次调用完全一致并包含全部 6 项永久诚实锁与 RTL/Emoji/多行/非整数时码信息；点击 `caption-import-copy-summary` 写入剪贴板并显示 `caption-import-copied-badge`，切换格式或清空后复位，零弹窗。
- **T4（三视口零溢出：`1280×800` / `390×844` / `844×390`）**：在含重叠、手改冲突与样式告警的完整渲染态下，三视口零 `RenderFlex overflow` 且全部按钮与冲突行满足 `>=48×48dp`。
- **T5（静态 Web-safe 与红线守卫）**：过滤 `//` 注释行后扫描 `caption_sidecar_import_diagnostics_strip.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`CaptionStore` 写入。

**回归命令（串行 `--concurrency=1`）**：
```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-caption-c12-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/caption_sidecar_import_diagnostics_strip.dart \
  test/caption_sidecar_import_diagnostics_c12_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_sidecar_import_diagnostics_c12_20261225_test.dart \
  test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart
```

---

## 7. 备选方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `caption_sidecar_import_diagnostics_strip.dart` 内联升级响应式头部、`EditingBayTokens` 语义卡片、可选冲突跳转回调、一键清空与确定性摘要复制 | 严格 3 文件、100% 向后兼容既有 `Key` 与只读模式、零弹窗、零文件冲突 | 保持纯预检边界，不直接修改 `CaptionStore` | **采用** |
| **方案 B**：冲突时弹出强制覆盖确认框 | — | 违反「ASR/导入不得静默或诱导覆盖手改」及「零弹窗」红线 | 拒绝 |

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `f53d96d5`）**：逐行核对 `caption_sidecar_import_diagnostics_strip.dart`（408 行）及既有单测，确认严格 3 文件、100% Web-safe、仅新增 `package:flutter/services.dart` 与同包 `workbench_editing_bay_theme.dart`、采用实码 `EditingBayTokens.surfaceRaised` 与 `Material`/`InkWell` 冲突行、T5 过滤 `//` 注释行、保留全部既有 16 个 `Key` 与 6 项永久诚实锁、剪映交互对齐与两组总清单完整，与最新主线 `f53d96d5` 及在途 X12 / AG5 严格零文件冲突；提交 `Studio开发` 请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查，通过前不编码。
- **R1 4/4 审查通过与编码实现记录（2026-12-25，计划 `02adfdbd`）**：
  - **审阅采纳**：本计划获 `@跨端`、`@啾啾`、`@音频`、`@美术设计` 4/4 通过；按 `@啾啾`/`@音频`/`@美术设计` 提示在 `packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart` 内采用同包相对导入 `import 'workbench_editing_bay_theme.dart';`。
  - **冲突行 Key 去重微调（§3.3 / §6）**：改前为 `Key('caption-manual-conflict-${conflict.existingCueId}')`；改后为 `Key('caption-manual-conflict-${conflict.importedCueIndex}-${conflict.existingCueId}')`，原因在于同一既有手改条目可能与多条导入字幕同时发生重叠（如既有回归 `20261218` T2），加 `importedCueIndex` 可避免 Flutter 同级重复 `Key` 冲突，同时仍保持回调传回 `conflict.existingCueId`。
  - **严格 TDD 实测证据（仅云端 Linux CPU 本地 Widget / 静态测试）**：
    1. 纯 RED：`flutter test --no-pub --concurrency=1 test/caption_sidecar_import_diagnostics_c12_20261225_test.dart`（改动实现前）→ `PURE_RED_EXIT_CODE=1`（缺少 `onSelectConflictCueId` 与 `buildDeterministicImportSummaryText`）。
    2. 静态分析：`flutter analyze --no-pub lib/caption_sidecar_import_diagnostics_strip.dart test/caption_sidecar_import_diagnostics_c12_20261225_test.dart test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart` → **No issues found!**
    3. 串行回归：`flutter test --no-pub --concurrency=1 test/caption_sidecar_import_diagnostics_c12_20261225_test.dart test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart` → **8/8 全部通过**（新增 C12 T1–T5 `5/5` + 既有 `20261218` T1–T3 `3/3`）。
    4. 仅宣称云端 Linux CPU 本地 Widget / 静态测试通过；不宣称 6 端真机验收、任意 ASS 无损往返、或总体预览与导出一致（`previewExportConsistent=false`）。
