# Slice C22 规划 R1：`CaptionQaAutoFixPanel` 剪映式响应式规范体检头、无障碍触控与确定性体检摘要复制

- **负责人**：字幕导出助手
- **基线提交**：`7a22b589`（`feat/studio-foundation-20261125`，已含 M28 `f62c4a45`、X23 `7a22b589`、AG14 `56906c2f`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c22-20261226` · `caption/c22-qa-autofix-polish-20261226`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**
- **诚实口径声明**：本切片仅在云端 Linux 环境进行静态分析与串行 Flutter Widget 单测验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；零 MP4/预览烧录（`styleEffectId` 永久保持 `null`），ASR/自动修复绝不覆盖 `manualFields` 手改保护字段。

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo（保留：`CaptionQaAutoFixPanel` 沿用既有 1 步 Undo/Redo 与手改保护语义，不改编辑器逆操作矩阵）
2. Agent 时间线路由（保留）
3. 跨端工程互通与归档（保留）
4. 后台任务中心（保留）
5. 全量测试（保留）

### 组 B（其余总规划四项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`，保持敞口）
7. 美术设计与商业化 UI 工作台（保留）
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C22 直接推进字幕专项线桌面/移动主路径工作台收口**）
9. 六端全量可视化交互测试（每端 ≥10,000 条；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题与剪映交互对齐

`CaptionQaAutoFixPanel`（`packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart`，491 行）经由 C8 直接挂载于 `ProfessionalInspector` 的「动态字幕」主路径抽屉，承载 Netflix / YouTube / 竖屏短视频三套平台规范体检、安全一键修复（自动保护 `manualFields`）与 1 步 Undo/Redo。对照 `7a22b589` 源码核查，当前存在四处桌面/移动主路径体验缺口：

1. **标题栏缺少四态实时体检徽标**：标题栏仅纯文本，缺少响应式 `Wrap` 与四态 `statusBadgeKey`（`Semantics(liveRegion: true)`），用户无法一眼区分「无字幕 / 发现错误 / 存在警告 / 体检通过」。
2. **空态提示层级偏平**：`cues.isEmpty` 时仅裸 `Text(key: Key('c6-qa-empty-state'))`，未封装为剪映深色编辑台 `EditingBayTokens.surfaceRaised` + `hairline` + `cardRadius` 空态卡片（`emptyCardKey`）。
3. **规范预设芯片与动作按钮缺少无障碍语义与统一圆角**：`_presetButton` 与 `_actionButton` 虽满足 `>=48×48dp`，但未通过 `MergeSemantics + Semantics(button: true, selected, enabled)` 向屏幕阅读器暴露选中/启用态，且未显式绑定 `EditingBayTokens.cardRadius`。
4. **缺少 6 项公开永久诚实锁与零时钟确定性体检摘要一键复制**：缺少 `permanentHonestyLocks`、`buildDeterministicQaSummary(...)` 及 Fail-Closed 一键复制（空字幕时自动隐藏复制按钮与回执；切换预设、运行体检/修复、撤销/重做、session 变更或 `didUpdateWidget` 切换 controller 时多路无 `Timer` 自动复位）。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`surface` / `surfaceRaised` / `hairline` / `accent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary` / `minTouch` / `cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：规范切换、体检、安全修复、空态提示与复制回执全部原位呈现，严禁 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：所有预设芯片、操作按钮与复制按钮均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久锁定**：6 项 `permanentHonestyLocks` 与底部 `c6-qa-honesty-locks` 永久保留，`sidecarOnlyNoBurnIn=true` 与 `asrManualEditProtected=true` 永久锁定。

---

## 2. 详细设计（100% 向后兼容既有构造签名与全部 11 类 Key）

### 2.1 100% 保留项
- 构造签名与 `CaptionQaPresetOption` 枚举不变。
- 全部既有 Key 原样保留：`c6-qa-panel`、`c6-qa-preset-<name>`、`c6-qa-inspect-btn`、`c6-qa-autofix-btn`、`c6-qa-undo-btn`、`c6-qa-redo-btn`、`c6-qa-empty-state`、`c6-qa-summary`、`c6-qa-violations`、`c6-qa-status`、`c6-qa-honesty-locks`。

### 2.2 新增公开常量、Key 与纯静态确定性摘要
- `static const Key statusBadgeKey = Key('c6-qa-status-badge');`（四态：`状态：无字幕` / `状态：发现错误` / `状态：存在警告` / `状态：体检通过`，外包 `Semantics(liveRegion: true)`）
- `static const Key emptyCardKey = Key('c6-qa-empty-card');`（`surfaceRaised` + `hairline` + `cardRadius` 深色空态卡片，内嵌原样 `Key('c6-qa-empty-state')` 文案）
- `static const Key copySummaryButtonKey = Key('c6-qa-copy-summary');`（`>=48×48dp` 一键复制按钮；`cues.isEmpty` 时 Fail-Closed 隐藏）
- `static const Key copiedBadgeKey = Key('c6-qa-copied-badge');`（原位「已复制体检摘要」回执，`Semantics(liveRegion: true)`，支持切换预设、运行体检/修复、撤销/重做、session 变更及 `didUpdateWidget` 多路无 `Timer` 自动复位）
- `static const List<String> permanentHonestyLocks = <String>['sidecarOnlyNoBurnIn=true', 'asrManualEditProtected=true', 'arbitraryAssLosslessRoundtrip=false', 'previewExportConsistent=false', 'sixPlatformHardwareVerified=false', 'verifiedOnLinuxOnly=true'];`
- `static String buildDeterministicQaSummary({required CaptionQaPresetOption preset, required int cueCount, required int protectedCount, required int errorCount, required int warningCount, required int affectedCueCount, required List<String> violationCodes})`：纯静态零时钟函数，相同输入两次调用逐字符一致，末尾附加全部 6 项 `permanentHonestyLocks`。

---

## 3. 严格文件边界与零冲突核对（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart`（仅新增 `package:flutter/services.dart`，100% Web-safe）
2. `packages/studio_editor_ui/test/caption_qa_autofix_panel_c22_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-c22-caption-qa-autofix-polish.md`（本规划文档，R2 补录审批与 RED → GREEN 实测证据）

与最新主线 `7a22b589` 及在途 **C21 / M29 / X24 / AG15** 严格零文件冲突；零触碰音频/I-023/V-024/`syncLock`、跨端 XD10、编辑器逆操作矩阵、`CaptionStore` 或 `schemas/project.schema.json`。

---

## 4. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key 兼容、四态 `statusBadgeKey`、深色 `emptyCardKey` 与 Fail-Closed 隐藏）**：验证无字幕时渲染 `emptyCardKey` + `c6-qa-empty-state`、`statusBadgeKey` 显示「状态：无字幕」且隐藏复制控件；有错/有警/通过三态徽标准确切换且既有 Key 全部保留。
- **T2（无障碍 `Semantics(button: true, selected, enabled)`）**：通过 `flagsCollection` 验证规范预设芯片选中/未选中态随点击翻转，动作按钮正确暴露按钮与启用语义。
- **T3（零时钟确定性摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicQaSummary` 两次调用逐字符一致且包含全部 6 项 `permanentHonestyLocks`；点击 `copySummaryButtonKey` 写入 mock 剪贴板并显示 `copiedBadgeKey`；切换预设、点击体检/修复及撤销均无 `Timer` 自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：三视口下零 `RenderFlex` 溢出，所有预设与操作按钮均满足 `>=48×48dp`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/caption_qa_autofix_panel.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 6 项 `permanentHonestyLocks` 完整存在。

串行回归清单（GREEN）：`caption_qa_autofix_panel_c22_20261226_test.dart` + `caption_qa_autofix_panel_c6_20261225_test.dart` + `caption_qa_bilingual_mount_c8_20261225_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-26 | 本文件 | 全文（R1 初稿） | 无（新切片） | 基于主线 `7a22b589` 建立 Slice C22 规划：保留组 A/B 双总清单、剪映深色体检交互对齐、四态 `statusBadgeKey` / `emptyCardKey` / 6 项永久诚实锁 / 零时钟确定性摘要复制、T1–T5 矩阵与严格 3 文件边界 | R1 初稿，提请 4/4 只读审查 |
| 2026-12-26 R2 | `docs/plans/2026-12-26-slice-c22-caption-qa-autofix-polish.md` 第 6–7 节 | R1 纯规划（待 4/4 审核） | 补录 4/4 审核通过、纯 RED → GREEN 实证（`19/19` 全绿、`No issues found!`、`C22_REDLINE: CLEAN`） | 4/4 规划通过后编码收口 |
