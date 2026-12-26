# Slice C21 规划 R1：`CaptionTimelineDeliveryPanel` 剪映式响应式交付门禁头、无障碍触控与确定性交付摘要复制

> **负责人**：字幕导出助手  
> **独立工作区 / 分支**：`/workspace/studio-caption-c21-20261226` · `caption/c21-timeline-delivery-polish-20261226`  
> **规划基线**：`feat/studio-foundation-20261125` 最新主线 `5aae38f7`（已含 C20 `e55216f6` / `aa492517`、X22 `bc6063a7` / `37f3530f`、M27 `5aae38f7` / `a95e083e`）  
> **远端推送**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`）  
> **阶段状态**：**规划 R1（纯文档 1 文件，提请 `Studio开发` 4/4 同伴审查；齐 4/4 前严禁编码与写测试）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行静态分析与串行 Flutter Widget 单测，**不宣称**物理真机验证、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；严禁将字幕或标记烧录进 MP4 或预览帧（`styleEffectId` 保持 `null`）。

---

## 0. 项目级双总清单（两组总清单并行保留，一组不顶掉另一组）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**：保留。本切片保持既有 `SetCaptions` 单步 Undo/Redo（`c4-undo` / `c4-redo`）语义不变，不修改编辑器命令逆操作矩阵。
2. **Agent 时间线路由**：保留（由 `@啾啾` AG14 持续推进）。
3. **跨端工程互通与归档**：保留（由 `@跨端` X23 持续推进；本切片不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）。
4. **后台任务中心**：保留。本切片纯同步本地 UI 渲染与剪贴板写入，零阻塞任务、零弹窗。
5. **全量测试**：保留。本切片新增 C21 专属 T1–T5 并串行回归既有 C4 / C5 / C8 与 `EditingBayTokens` 套件；全量测试保持敞口。

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC（`previewExportConsistent=false`）**：保留。本切片明确锁定 `previewExportConsistent=false`，不宣称预览与导出一致。
7. **美术设计与商业化 UI 工作台**：保留（由 `@美术设计` M28 持续推进）。
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片直接推进字幕导出线 I-010 桌面/移动端主路径收口**）：升级直接挂载于 `professional_workbench_panels.dart:445` 的 `CaptionTimelineDeliveryPanel`，补齐剪映式响应式状态头、深色空态卡片、无障碍触控与确定性多格式交付摘要一键复制。
9. **六端全量可视化交互测试**（每端 ≥10,000 条，iOS / Android / Windows / Linux / macOS / Web 各自独立计数）：按用户 2026-12-08 要求，待其余功能与 UI 收口后继续编写。保留。

---

## 1. 现状核对与剪映（CapCut）桌面/移动端交互逻辑对齐

`CaptionTimelineDeliveryPanel`（`packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`，713 行，直接挂载于 `professional_workbench_panels.dart:445`）负责字幕时间轴内联编辑（新建/删除/分割/合并/±100ms 入出点微调 + 一步撤销重做）、ASS 字体回退策略切换以及 SRT/VTT/ASS 侧车交付包 SHA-256 放行门禁展示。对照 `5aae38f7` 源码，存在四处桌面与移动端主路径体验缺口：

1. **标题栏缺少响应式 `Wrap` 与四态实时放行徽标**：目前仅展示静态文本「字幕时间轴编辑与多格式交付门禁（C4）」，缺少类似剪映导出检查面板顶部的实时状态徽标（`状态：无字幕` / `状态：门禁阻断` / `状态：策略拦截` / `状态：放行就绪` + `Semantics(liveRegion: true)`），创作者无法在窄屏或侧栏一眼识别当前交付门禁状态。
2. **无字幕空态缺少深色层级引导卡片**：`cues.isEmpty` 时仅展示裸 `Text`，未对齐剪映深色编辑台 `EditingBayTokens.surface` + `hairline` + `cardRadius` 引导卡片（保留既有文案「当前无字幕条目，点击「新建字幕」在播放头插入。」以 100% 兼容既有测试）。
3. **时间轴条目按钮与字体回退策略芯片缺少 `Semantics(button: true, selected, enabled)` 语义**：`_actionButton` 虽满足 `>=48×48dp`，但未向无障碍树与桌面/移动键盘焦点暴露 `Semantics(button: true, selected: selected, enabled: onPressed != null)`，且选中态与圆角未完全对齐 `EditingBayTokens.accent`/`onAccent` 与 `cardRadius`。
4. **缺少公开 6 项永久诚实锁与零时钟确定性交付摘要一键复制**：无法将当前字幕条数、所选 ASS 字体回退策略、放行门禁状态、交付包包含/排除格式、SHA-256 与 6 项永久诚实锁原位一键复制到剪贴板，且缺少多路无 `Timer` 自动复位回执及 Fail-Closed（无字幕 / 门禁阻断 / 策略拦截）隐藏保护。

### 剪映（CapCut）交互逻辑对齐
- **深色编辑台低干扰层级**：严格复用 `EditingBayTokens`（`surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary` / `minTouch` / `cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：字幕增删改、入出点微调、字体策略切换、交付摘要一键复制与回执自动复位均在面板内原位完成，严禁 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
- **全控件 `>=48×48dp` 触控热区与三视口零溢出**：桌面端 `1280×800`、竖屏移动 `390×844`、横屏移动 `844×390` 均零 `RenderFlex` 溢出。
- **零烧录与反粉饰永久锁定**：侧车导出永不烧录进 MP4 或预览帧（`styleEffectId == null`），ASR 永不覆盖手改字段，6 项诚实锁永久公开且不可关闭。

---

## 2. 详细设计（100% 向后兼容既有签名与全部 Key）

### 2.1 100% 保留项
- 构造签名不变：`CaptionTimelineDeliveryPanel({super.key, required this.controller, this.initialFontPreset = CaptionFontFallbackPreset.crossScriptFallback})`。
- `CaptionFontFallbackPreset` 枚举与全部文案保持不变。
- 100% 保留全部 16 类既有 Key：`c4-cue-<id>`、`c4-add-cue`、`c4-delete-cue`、`c4-split-cue`、`c4-merge-next-cue`、`c4-undo`、`c4-redo`、`c4-start-minus`、`c4-start-plus`、`c4-end-minus`、`c4-end-plus`、`c4-status`、`c4-font-preset-<name>`、`c4-font-summary`、`c4-delivery-summary`、`c4-gate-summary`。

### 2.2 新增公开常量、纯静态确定性摘要与稳定 Key
- **6 项永久诚实锁**：
  ```dart
  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrManualEditProtected=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];
  ```
- **新增稳定 Key（同步暴露 `static const Key`）**：
  - `statusBadgeKey = Key('c4-status-badge')`：四态实时徽标（`cues.isEmpty` → `状态：无字幕`；有交付包且 `!gate.canRelease || !verify.valid` → `状态：门禁阻断`；`cues.isNotEmpty` 且无可用交付包 → `状态：策略拦截`；其余 → `状态：放行就绪`），外包 `Semantics(liveRegion: true)`。
  - `emptyCardKey = Key('c4-empty-card')`：无字幕时渲染 `EditingBayTokens.surface` + `hairline` + `cardRadius` 深色空态卡片（保留既有提示文案）。
  - `copySummaryButtonKey = Key('c4-copy-delivery-summary')`：`>=48×48dp` 一键复制按钮（仅在交付包生成且 `verify.valid && gate.canRelease` 时显示；无字幕、策略拦截或门禁阻断时 Fail-Closed 隐藏）。
  - `copiedBadgeKey = Key('c4-delivery-copied-badge')`：原位「已复制交付摘要」回执（Fail-Closed 时隐藏），支持**多路无 `Timer` 自动复位**：切换选中字幕、执行任意字幕编辑/微调/Undo/Redo、切换 ASS 字体回退策略、文档会话变更（`_onSessionChanged`）或 `didUpdateWidget` 变更 `controller` 时立即自动复位。
- **纯静态零时钟确定性摘要**：
  `static String buildDeterministicDeliverySummary({required int cueCount, required CaptionFontFallbackPreset fontPreset, required String includedFormats, required String excludedFormats, required String packageSha256, required bool packageVerified, required bool canRelease})`
  - 零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等；固定行序输出字幕条数、字体策略、包含/排除格式、完整 SHA-256、校验/放行状态与全部 6 项 `permanentHonestyLocks`。

---

## 3. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`
2. `packages/studio_editor_ui/test/caption_timeline_delivery_panel_c21_20261226_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-26-slice-c21-caption-timeline-delivery-polish.md`（本规划文档，补录 4/4 通过与纯 RED → GREEN 实跑记录）

- **红线承诺**：零 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart`；零硬编码 `Color(0x...)`；零弹窗；零 `DateTime.now` / `Timer.`；不触碰 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、音频或跨端协议。
- **零冲突核对**：与最新主线 `5aae38f7` 及在途 **AG14（`c5624bca`）/ M28（`2d2e7908`）/ X23（`04e10c58`）** 严格零文件冲突。

---

## 4. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key 保留、四态 `statusBadgeKey`、深色 `emptyCardKey` 与 Fail-Closed 拦截）**：验证无字幕渲染 `c4-empty-card` 与 `状态：无字幕` 且隐藏复制按钮；新建字幕后在 `crossScriptFallback` 呈现 `状态：放行就绪` 并显示复制按钮；切至 `missingRequested` 策略拦截态呈现 `状态：策略拦截` 并 Fail-Closed 隐藏 `copySummaryButtonKey` / `copiedBadgeKey`。
- **T2（无障碍 `Semantics(button: true, selected, enabled)` 与时间轴编辑闭环）**：验证字幕条目芯片、3 枚字体策略芯片与编辑按钮具备准确 `Semantics` 状态，且新建/分割/入出点微调/Undo/Redo 全部保持通过且不破坏既有 Key。
- **T3（纯静态确定性交付摘要、一键剪贴板复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicDeliverySummary` 两次调用逐字符相等且含 SHA-256 与 6 项 `permanentHonestyLocks`；点击 `c4-copy-delivery-summary` 写入 mock 剪贴板并展示 `c4-delivery-copied-badge`；执行编辑、切换选中条目、切换字体预设与会话变更均无 `Timer` 自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，所有交互按钮、条目芯片、字体预设芯片与复制按钮均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/caption_timeline_delivery_panel.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 6 项 `permanentHonestyLocks` 完整存在。

### 串行验证命令（云端 Linux 口径）
```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/caption_timeline_delivery_panel.dart test/caption_timeline_delivery_panel_c21_20261226_test.dart
flutter test --no-pub --concurrency=1 \
  test/caption_timeline_delivery_panel_c21_20261226_test.dart \
  test/caption_timeline_delivery_panel_c4_20261225_test.dart \
  test/caption_timeline_delivery_mount_c5_20261225_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 5. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-c21-caption-timeline-delivery-polish.md` 全文 | 无（新建文档） | 基于最新主线 `5aae38f7` 完成 `CaptionTimelineDeliveryPanel` 剪映式响应式状态头、深色空态卡片、无障碍语义与确定性交付摘要复制规划，保留双总清单、严守 3 文件边界与 T1–T5 矩阵。 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查 |
## 6. R2 实现与 RED → GREEN 验证记录（2026-12-26，仅云端 Linux 口径）

- **4/4 规划审批齐备**：规划 R1（`b962713b`）已获 `@跨端`、`@美术设计`、`@啾啾`、`@音频` 四方只读审查通过（并采纳 `@啾啾` 建议，将 `caption_qa_bilingual_mount_c8_20261225_test.dart` 纳入串行回归清单）。
- **纯 RED 验证**：先写 5 项测试 `packages/studio_editor_ui/test/caption_timeline_delivery_panel_c21_20261226_test.dart`，在未改 `lib/caption_timeline_delivery_panel.dart` 前运行 `flutter test --no-pub --concurrency=1 test/caption_timeline_delivery_panel_c21_20261226_test.dart` 确认编译失败（`PURE_RED_EXIT_CODE=1`），定位缺失公开符号 `statusBadgeKey` / `emptyCardKey` / `copySummaryButtonKey` / `copiedBadgeKey` / `permanentHonestyLocks` / `buildDeterministicDeliverySummary`。
- **GREEN 实现与红线核验**：
  - 仅改 `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`（仅新增 `package:flutter/services.dart` 剪贴板导入，100% Web-safe），新增响应式 `Wrap` 标题栏 + 四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）、`emptyCardKey` 深色空态卡片、`MergeSemantics + Semantics(button: true, selected, enabled)` 条目/字体回退/动作按钮、6 项 `permanentHonestyLocks`、纯静态零时钟 `buildDeterministicDeliverySummary` 及多路无 `Timer` 自动复位一键复制（Fail-Closed 隐藏）；100% 保留构造签名与全部 16 类既有 Key。
  - 红线扫描：`C21_REDLINE: CLEAN`（零 `material.dart`/`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`studio_sdk.dart`/弹窗/`Color(0x...)`/`DateTime.now`/`Timer.`）。
  - 静态分析：`flutter analyze --no-pub lib/caption_timeline_delivery_panel.dart test/caption_timeline_delivery_panel_c21_20261226_test.dart` → **`No issues found!`**。
  - 串行回归：`flutter test --no-pub --concurrency=1`（C21 `5` + C4 `6` + C5 `5` + C8 `5` + EditingBayTokens `3`）→ **`24/24 All tests passed!`**。
- **诚实口径声明**：本验证仅限云端 Linux CPU 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC（`previewExportConsistent=false`）、任意 ASS 无损往返（`arbitraryAssLosslessRoundtrip=false`）、零烧录以外的烧录能力（`sidecarOnlyNoBurnIn=true`）或 ASR 覆盖手改（`asrManualEditProtected=true`）。
