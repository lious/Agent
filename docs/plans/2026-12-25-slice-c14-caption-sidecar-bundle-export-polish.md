# Slice C14 规划 R1：`CaptionSidecarBundleExportStrip` 响应式打包头部、单格式边车复制与确定性打包审计摘要

> **状态**：Plan R1 初版，待 `Studio开发` 4/4 同伴审查（`@啾啾` `@音频` `@跨端` `@美术设计`）。**齐 4/4 前不编码、不写测试。**
> **负责人**：字幕导出
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `dad28e97`（已含 M17 `96d5dd0d`、X14 `8e721dcf`、U10/C13 `524e06d1`、A16 `dad28e97`）。
> **工作区 / 分支**：`/workspace/studio-caption-c14-20261225` · `caption/c14-sidecar-bundle-export-polish-20261225` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含生产代码与测试改动。
> **切片名**：Slice C14（已核对 `docs/plans/2026-12-25-*.md`，无重名）。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本切片仅做只读多格式边车打包预览、剪贴板复制与既有 `onExportBundle` 回调，不改撤销栈核心。
2. Agent 时间线路由：保留。与在途 AG7（`a48ed222`）严格零文件冲突。
3. 跨端工程互通与归档：保留。与在途 X15（`60f64825`）严格零文件冲突。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。本切片永久声明 `previewExportConsistent=false`，不把 PEC 标成通过。
7. 美术设计与商业化 UI 工作台：保留。与在途 M18（`31f2d0b0`）严格零文件冲突。
8. 音频 / 字幕 / 跨端三条专项线收口：**本切片所在主线（字幕导出专项线 I-010）**，紧接 C13 准入门禁条，完善多格式边车打包导出与 ASS 字体回退覆盖审计条 `CaptionSidecarBundleExportStrip` 的桌面/移动端交互、单格式 fail-closed 复制与确定性审计摘要复制。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

C14 完成后，不把第一组或第二组中的任何一项标成完成。

---

## 2. 现状盘点（基线 `dad28e97`）

目标文件：`packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart`（426 行，100% Web-safe，已导入 `workbench_editing_bay_theme.dart`）。

当前交互与桌面/移动端体验缺口：
1. **缺少实时打包状态徽章与复制回执徽章**：第 145 行仅渲染静态标题，用户无法一眼辨识当前是 `未选格式`、`全就绪 N/M`、`部分就绪 N/M` 还是 `全部阻断 0/M`。
2. **格式卡片写死 `width: 280`**：第 271 行固定 `width: 280`，在 `390×844` / `320×568` 窄屏下与外层内边距叠加容易紧贴边缘，在 `1280×800` 桌面下也不能灵活适配容器。
3. **主按钮前景对比度与格式芯片焦点未统一**：第 168–169 行「生成打包预览」按钮将 `EditingBayTokens.accent` 与 `_textPrimary` 搭配，未使用 `EditingBayTokens.onAccent`；选中格式芯片未统一使用 `EditingBayTokens.accent`/`onAccent` 高亮。
4. **缺少单格式纯边车文本复制与确定性打包审计摘要复制**：
   - 看完每个格式卡（SRT / WebVTT / ASS）后无法一键复制单格式就绪边车正文（`entry.export!.text`），且需要阻塞态严格 fail-closed 禁用；
   - 看完多格式打包状态与 ASS 字体回退覆盖审计后，缺少一键复制确定性纯文本审计摘要（含 6 项永久诚实锁）的入口。

---

## 3. 设计方案与剪映（Jianying / CapCut）交互语汇对齐（纯原创视觉，许可干净）

1. **响应式打包头部 + 语义状态徽章（剪映导出页顶栏状态习惯）**：
   - 标题行升级为响应式 `Wrap(spacing: 8, runSpacing: 8)`：左侧保留 `'多格式字幕边车打包导出与字体审计'`；右侧新增实时状态徽章 `Key('caption_bundle_status_badge')`：
     - 未选择任何格式：`未选格式`（`statusWarn`）；
     - 全部选中格式就绪：`全就绪 $ready/$total`（`statusOk`）；
     - 部分格式就绪：`部分就绪 $ready/$total`（`statusWarn`）；
     - 全部选中格式阻断：`全部阻断 0/$total`（`statusError`）。
   - 复制打包审计摘要或单格式边车正文后，原位点亮回执徽章 `Key('caption_bundle_copied_badge')`（`已复制打包审计摘要` 或 `已复制 SRT/WebVTT/ASS 边车`，`statusOk`），切换格式、重新预览或点击导出自动复位，零弹窗。
2. **格式选择芯片与按钮规范化（`EditingBayTokens` + `>=48×48dp`）**：
   - 既有 3 枚格式芯片 `ValueKey<String>('caption_bundle_chip_${format.name}')` 选中态升级为 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景，圆角统一使用 `BorderRadius.circular(EditingBayTokens.cardRadius)`，最小热区严格 `EditingBayTokens.minTouch`（`48×48dp`）；
   - 修复 `caption_bundle_preview_button` 前景色为 `Color(EditingBayTokens.onAccent)`；完整保留 `caption_bundle_export_button` 与全部既有构造参数/默认值。
3. **响应式单格式卡 + 单格式纯边车 fail-closed 复制**：
   - 将 `_buildEntryCard` 的固定 `width: 280` 升级为 `ConstrainedBox(constraints: const BoxConstraints(minWidth: 220, maxWidth: 320))` 配合 `Wrap` 头部，确保 `1280×800` / `390×844` / `844×390` 三视口零溢出；
   - 每张格式卡底部提供 `>=48×48dp` 的 `OutlinedButton.icon`（`Key('caption_bundle_copy_entry_${entry.format.name}')`，文案 `复制 SRT 边车` / `复制 WebVTT 边车` / `复制 ASS 边车`）：
     - 仅当 `ready`（`entry.export != null && entry.preflight.exportReady`）时可点击，调用 `Clipboard.setData(ClipboardData(text: entry.export!.text))` 并点亮 `caption_bundle_copied_badge`；
     - 阻断态严格 `onPressed: null` 置灰禁用，**绝不导出或复制未通过预检的残缺内容，绝不烧录到 MP4 或预览，绝不写入 `CaptionStore`**。
4. **确定性打包审计摘要一键复制**：
   - 新增纯静态方法 `static String buildDeterministicBundleSummaryText(doc.CaptionSidecarBundleResult bundle)`：输出稳定单行纯文本，包含 `schema=studio.captionSidecarBundle.v1`、`allReady`、`requested`、`blocking`、按固定顺序（`srt`/`vtt`/`ass`）输出每格式 `ready`/`blockingCount`/`warningCount`/`overlapCount`、若有 `assFontAudit` 则包含 `assFontReady`/`assRequested`/`assResolved`/`assFallbackUsed`/`assMissingScripts`，以及 6 项永久诚实锁（`sidecarOnly=true; burnedIntoMp4=false; burnedIntoPreview=false; arbitraryAssLosslessClaimed=false; previewExportConsistent=false; silentOverwriteManualEdits=false`），零 `DateTime.now()`。
   - 当 `bundle != null` 时在控制行提供 `>=48×48dp` `OutlinedButton.icon`（`Key('caption_bundle_copy_summary')`，`复制打包审计摘要`），点击写入 `Clipboard` 并点亮 `caption_bundle_copied_badge`。
5. **永久诚实横幅 100% 保留**：完整保留 `'仅导出独立字幕边车文件，绝不烧录字幕进 MP4 或预览帧。'`。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，仅新增 1 项 Web-safe import）

1. `packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart`：仅新增 `import 'package:flutter/services.dart';`（100% Web-safe），按 §3 实现响应式头部徽章、单格式 fail-closed 边车复制、确定性打包审计摘要复制与 `EditingBayTokens` 规范化。
2. `packages/studio_editor_ui/test/caption_sidecar_bundle_export_c14_20261225_test.dart`：新建 TDD 专项测试（T1–T5）。
3. `docs/plans/2026-12-25-slice-c14-caption-sidecar-bundle-export-polish.md`：本规划文档（后续补录 4/4 审查与 RED → GREEN 实跑证据）。

**冲突核对**：与最新主线 `dad28e97` 及在途 **AG7（`agent_approval_diff_card.dart`）**、**M18（`nerf_3dgs_l1_inspection_panel.dart`）**、**X15（`collab_edit_panel.dart`）** 严格零文件冲突；不碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`CaptionStore`、schema 或原生层。

---

## 5. 红线与诚实边界

- 仅使用 `package:material_ui/material_ui.dart` 与 `package:flutter/services.dart`；零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x` 硬编码色值 / 弹窗（`showDialog` / `AlertDialog` / `showModalBottomSheet`） / `Timer.` / `DateTime.now` / `CaptionStore` 写入。
- 绝不把字幕或标记烧录进 MP4 或预览帧；绝不宣称任意 ASS 无损往返、六端真机验收或总体预览与导出一致（`previewExportConsistent=false`）。

---

## 6. 规划同行互审记录（4/4）

- **啾啾**：待审 Plan R1
- **音频**：待审 Plan R1
- **跨端**：待审 Plan R1
- **美术设计**：待审 Plan R1

---

## 7. TDD 拟定用例（严格先纯 RED 后 GREEN）

- **T1（状态徽章联动与单格式 fail-closed 复制）**：验证 `caption_bundle_status_badge` 在全就绪 / 部分就绪（ASS 缺字体阻断但 SRT/WebVTT 就绪）/ 未选格式下准确切换文案；阻断格式 `caption_bundle_copy_entry_ass` 严格 `onPressed == null`，就绪格式 `caption_bundle_copy_entry_srt` 满足 `>=48×48dp` 且点击将 `entry.export!.text` 写入模拟 `Clipboard` 并点亮 `caption_bundle_copied_badge`；零弹窗。
- **T2（格式芯片 `accent`/`onAccent` 高亮与热区尺寸）**：验证 3 枚格式芯片、预览按钮、导出按钮与复制摘要按钮均 `>=48×48dp`，切换芯片后高亮准确联动且自动复位复制回执。
- **T3（确定性打包审计摘要复制与自动复位）**：连续两次调用 `buildDeterministicBundleSummaryText` 字节级一致，包含 `studio.captionSidecarBundle.v1`、三格式状态、ASS 字体审计字段与全部 6 项永久诚实锁；点击 `caption_bundle_copy_summary` 写入模拟 `Clipboard` 并点亮 `caption_bundle_copied_badge`，点击格式芯片或重新预览后回执自动复位。
- **T4（三视口零溢出）**：在 `1280×800`、`390×844`、`844×390` 三视口下挂载含 ASS 字体回退/缺失脚本告警的打包条，断言零 `RenderFlex` 溢出、零弹窗，且永久不烧录横幅可见。
- **T5（静态 Web-safe 与红线守卫）**：过滤 `//` 注释行扫描 `lib/caption_sidecar_bundle_export_strip.dart`，断言零禁用 import、零 `Color(0x`、零弹窗、零 `Timer.`/`DateTime.now`、零 `CaptionStore` 写入。

**串行回归命令（仅云端 Linux CPU 本地 Widget / 静态测试口径）**：
```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-caption-c14-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/caption_sidecar_bundle_export_strip.dart \
  test/caption_sidecar_bundle_export_c14_20261225_test.dart \
  test/workbench/caption_sidecar_bundle_export_strip_20261218_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_sidecar_bundle_export_c14_20261225_test.dart \
  test/workbench/caption_sidecar_bundle_export_strip_20261218_test.dart
```

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `dad28e97`）**：逐行核对 `caption_sidecar_bundle_export_strip.dart`（426 行）与 `caption_sidecar_bundle.dart`（确认 `entry.export!.text` 与 `assFontAudit` 字段），确认严格 3 文件、仅新增 `package:flutter/services.dart`（100% Web-safe）、剪映交互对齐、6 项永久诚实锁与两组总清单完整、与最新主线 `dad28e97` 及在途 AG7 / M18 / X15 严格零文件冲突；提交 `Studio开发` 请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查，齐 4/4 前不编码。

- **4/4 规划审查与 RED → GREEN 编码验收记录（2026-12-25）**：
  - **4/4 规划通过**：`啾啾`、`音频`、`美术设计`、`跨端` 均审查通过 `f741c785`（零阻塞）。
  - **纯 RED 证据**：先新增 `packages/studio_editor_ui/test/caption_sidecar_bundle_export_c14_20261225_test.dart`（T1–T5）且不改源码，执行 `flutter test --no-pub --concurrency=1 test/caption_sidecar_bundle_export_c14_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（`Member not found: 'CaptionSidecarBundleExportStrip.buildDeterministicBundleSummaryText'`）。
  - **GREEN 静态检查与串行回归（仅云端 Linux CPU 本地 Widget / 静态测试口径）**：
    - `flutter analyze --no-pub lib/caption_sidecar_bundle_export_strip.dart test/caption_sidecar_bundle_export_c14_20261225_test.dart test/workbench/caption_sidecar_bundle_export_strip_20261218_test.dart` → **`No issues found!`**；
    - `flutter test --no-pub --concurrency=1 test/caption_sidecar_bundle_export_c14_20261225_test.dart test/workbench/caption_sidecar_bundle_export_strip_20261218_test.dart` → C14（`5/5`）+ 既有 20261218（`3/3`）= **`8/8 All tests passed!`**。
