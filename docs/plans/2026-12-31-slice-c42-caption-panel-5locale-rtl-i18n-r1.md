# Slice C42 纯规划 R1：`CaptionBatchDiagnosticsPanel` 全量接入 5 语种与阿拉伯语 RTL 布局守卫

> **工作流声明**：本稿严格遵循 `规划设计 → 审核优化 → 编码 → 测试` 流程，当前为**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@音频` `@跨端` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，**不宣称**物理真机验收、OS 语言原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

**Goal:** 紧接 C41 将 `CaptionBatchDiagnosticsPanel` 全量接入 M47 动态皮肤后，打通商业化 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿拉伯语 RTL 布局支持：通过新建独立目录 `packages/studio_editor_ui/lib/caption_batch_i18n.dart`（不触碰共享 `studio_i18n_a11y.dart` barrel，与全站多语言第四刀零文件冲突），将字幕批量编辑、查找替换、时码偏移、拆分合并、插删与防重叠、旁挂导入、样式预设与子集降级审计、诊断徽章与旁挂导出预览等全部界面文案切至 `StudioLocaleScope.maybeOf(context)`；默认 `zh-CN` 文案与全部既有 Widget Key 100% 兼容，阿拉伯语 RTL 下对时码（`00:00:00,000`）、字幕 ID（`cap-1`）、非整数帧率（`30000/1001`）及 SRT/WebVTT/ASS 旁挂源码编辑器/预览区加 `Directionality(textDirection: TextDirection.ltr)` 守卫，严守 `styleEffectId == null`、零烧录（`burnInToMp4OrPreview=false`）与 ASR 不得覆盖手改红线。

---

## 一、全局任务清单保留（完整保留旧项，不顶掉）

- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（已合入）
  2. Agent 时间线路由（组 A #2 多步组合剪辑 `69025d8a` 复测中）
  3. 跨端工程互通与归档（主体已合入）
  4. 后台任务中心（已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号并行推进中）
  2. 美术设计与商业化 UI 工作台（M47/M48/M49 已合入，M50 规划审查中）
  3. 音频/字幕/跨端三条专项线收口（**本切片 C42 归属字幕专项线 + 全站多语言接入**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列完整保留）**：
  1. **全站多语言接入**：将 `packages/studio_i18n_a11y` 5 语种与 RTL 分切片接入核心界面，消除硬编码文案（**本切片 C42 负责 `CaptionBatchDiagnosticsPanel` 全量 5 语种 + RTL + 技术字段 LTR 守卫**）。
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（C41 已全量接入并合入 `9fc9f7f1`，本切片 100% 保留零回归）。

---

## 二、严格 4 文件边界与零冲突核验

已拉取 `origin/feat/studio-foundation-20261125`（基线 `9fc9f7f1`）并核对 `docs/plans/HANDOFF.md`，与另一账号 PEC、组 A #2（`69025d8a`）、全站多语言第四刀、M50（`faad2225`）、X42（`7cbed52b`）及音频 A40 **零文件冲突**：

1. **新建** `packages/studio_editor_ui/lib/caption_batch_i18n.dart`：纯 Dart 强类型 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）字幕面板文案目录（复用 `StudioLocaleId` / `StudioLocaleScope`），默认 `zh-CN` 与既有文案逐字一致；不改 `studio_i18n_a11y.dart` barrel，不改 `studio_editor_ui.dart` barrel。
2. **修改** `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：
   - 接入 `CaptionBatchStrings.of(context)`，支持 5 语种实时切换且不丢失未保存正文草稿、选区或撤销栈；
   - 阿拉伯语 RTL 下对时码、字幕 ID、非整数帧率 `30000/1001`、SRT/WebVTT/ASS 旁挂导入框与导出预览区施加 `Directionality(textDirection: TextDirection.ltr)` 守卫；
   - 保留全部既有 Widget Key、`>=48×48dp` 触控目标、M47 动态皮肤、`styleEffectId == null`、零烧录与 Web-safe 红线（零 `dart:io`/`DateTime.now`/`Timer.`/弹窗）。
3. **新建** `packages/studio_editor_ui/test/caption_batch_i18n_rtl_c42_20261231_test.dart`（T1–T5 严格纯 RED → GREEN）：
   - **T1**：默认无 `StudioLocaleScope` 与 `zh-CN` 下全部既有文案与 Widget Key 100% 兼容；
   - **T2**：`en` / `ja` / `es` / `ar` 实时热切换，标题、筛选、样式预设、零烧录徽章与操作提示即时更新，且未保存字幕草稿、Emoji/RTL/换行正文与 Undo/Redo 栈零丢失；
   - **T3**：阿拉伯语 RTL 下整面板方向为 `TextDirection.rtl`，但字幕时码、ID、非整数帧率与 SRT/VTT/ASS 旁挂导入/预览区严格保持 `TextDirection.ltr`；
   - **T4**：`ar` RTL × `lightStudio` / `highContrastLight` 动态皮肤 × 3 视口（`1280×800`、`390×844`、`844×390`）零溢出、零弹窗、`>=48×48dp`；
   - **T5**：静态 Web-safe、零烧录、零残留静态 `EditingBayTokens` 颜色常量与 5 语种目录非空完整率守卫。
4. **更新** `docs/plans/2026-12-31-slice-c42-caption-panel-5locale-rtl-i18n-r1.md`（记录 R2 编码与 10 文件串行回归实证）。

---

## 三、修改记录

### R1 纯规划提交（2026-12-31）
- 调整文档与章节：新建本文档全部章节（一～三）。
- 改前：无（C41 `d8ff8483` 已齐 4/4 合入 `9fc9f7f1` 并完成工作区清理）。
- 改后：提交严格 1 文件纯规划 R1（零 `.dart` 改动），明确 4 文件零冲突边界、5 语种 + RTL + 技术字段 LTR 守卫方案与 T1–T5 纯 RED → GREEN 验证计划，提请 `Studio开发` 群 4/4 独立只读审查。

### R2 编码与测试实证（2026-12-31，4/4 放行后按纯 RED → GREEN 实施）
- 调整文档与章节：本文档「二、严格 4 文件边界与零冲突核验」「三、修改记录」
- 改前：纯规划 R1（`810b203f`），零 `.dart` 改动。
- 改后：
  1. 新建 `packages/studio_editor_ui/lib/caption_batch_i18n.dart`：复用 `workbench_locale.dart` 中的 `WorkbenchLocaleScope.maybeOf(context)` 与 `StudioUiLocale`（`zh-CN`/`en`/`ja`/`es`/`ar`），不触碰共享 barrel，默认 `zh-CN` 与既有文案逐字一致。
  2. 修改 `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：接入 `CaptionBatchStrings.of(context)` 实现 5 语种实时热切换（不丢失未保存字幕草稿与 Emoji/RTL/换行正文）；阿拉伯语 RTL 下对非整数帧率（`fpsBadgeLtrKey`）、字幕时码/ID（`cueTimecodeLtrKey`）、旁挂源码输入框（`importInputLtrKey`）与旁挂导出预览区（`sidecarPreviewLtrKey`）加 `Directionality(textDirection: TextDirection.ltr)` 守卫；严守 M47 动态皮肤、`styleEffectId == null`、零烧录与 Web-safe 红线。
  3. 新建 `packages/studio_editor_ui/test/caption_batch_i18n_rtl_c42_20261231_test.dart`：纯 RED（`C42_PURE_RED_EXIT_CODE=1`）→ GREEN，T1–T5 全绿。
  4. 实测：`flutter analyze --no-pub` 3 文件 `No issues found!`；10 文件串行回归（C42 `5` + C41 `4` + C40 `5` + C39 `7` + C38 `6` + C37 `6` + C36 `6` + C2 `7` + C20 `5` + EditingBayTokens `3`）→ **`54/54 All tests passed!`**。
