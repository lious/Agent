# Slice C45（组 B #2/#3 字幕线）：字幕质检自动修复与时间线交付双主面板 M47 动态皮肤 58 处静态色清零 + 5 语种与阿拉伯语 RTL 守卫（纯规划 R1）

- **日期**：2027-01-01（Asia/Shanghai，UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c45-20270101` · `caption/c45-qa-timeline-delivery-skin-i18n-20270101` · 基线 `df7c5c6a`（`origin/feat/studio-foundation-20261125`，含已合入 C44 `a924c56f` 与 M53 `4a44d724`；`origin push=DISABLED`，严禁自动推送、严禁合入 `main`）
- **状态**：纯规划 R1（零 `.dart` 改动），待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按严格纯 RED → GREEN 流程编码。

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（本切片零触碰）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C45 完成最后 2 个字幕主面板的动态皮肤与 5 语种 RTL 收口**）
4. 六端全量可视化交互测试（按 2026-12-08 要求继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列完整保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入核心界面，消除硬编码中文（**本切片 C45 落地 `CaptionQaAutofixPanel` 与 `CaptionTimelineDeliveryPanel` 全量 5 语种 + 阿拉伯语 RTL + 技术字段 LTR 守卫**）。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）（**本切片 C45 同步清零双主面板全部 58 处静态色**）。

---

## 二、基线审计与剪映交互对齐（前置闭合所有审查经验）

1. **基线静态色与红线审计（零 `Color(0x...)`、零「`剪映式`」残留）**：
   - `packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart`（682 行）：含 **32 处**静态 `EditingBayTokens` 色值常量（`surfaceRaised`×5、`accent`×4、`hairline`×4、`statusOk`×4、`textPrimary`×4、`statusError`×3、`surface`×3、`textSecondary`×3、`statusWarn`×2；保留几何常量 `minTouch` / `cardRadius`）、26 行硬编码中文，零「`剪映式`」。
   - `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`（885 行）：含 **26 处**静态 `EditingBayTokens` 色值常量（`statusOk`×4、`surface`×4、`textPrimary`×4、`textSecondary`×4、`hairline`×3、`accent`×2、`statusError`×2、`onAccent`×1、`statusWarn`×1、`surfaceRaised`×1；保留几何常量 `minTouch` / `cardRadius`）、46 行硬编码中文，零「`剪映式`」。
   - 既有 6 份测试（`c6`/`c22`/`c8`/`c4`/`c21`/`c5`）经核对均不含预 M47 静态源码字串断言，无需修改既有测试文件。
2. **剪映交互对齐与热切换策略**：
   - 双面板 `_statusMessage`（`caption_qa_autofix_panel.dart:102`、`caption_timeline_delivery_panel.dart:94`）均改为显示层按当前 `WorkbenchLocaleScope` 动态重译（`_statusMessageBuilder`），确保先触发质检修复或时间线切分/交付操作后再切语言时，既有反馈横幅实时切换且保留规范错误码（如 `FIELD_LOCKED`）与命令历史撤销栈；
   - **区分面板 Chrome 与用户字幕正文**：非中文语种下「零残留中文」仅检查面板 Chrome 控件（标题、状态徽章、按钮、选项、摘要与内联反馈），保留用户自填的中文/阿拉伯语/Emoji 字幕正文；阿拉伯语 RTL 下 LTR 守卫仅包裹技术字段（时码、错误码、外挂导出预览与诚实锁标识），不干扰用户阿拉伯语字幕正文自然双向排版；
   - **严格零烧录与不碰已关闭项**：保持 `sidecarOnlyNoBurnIn=true`、`burnInToMp4OrPreview=false`、ASR 绝不覆盖手改，不触碰已关闭的 `caption_source_range_crop_panel.dart`。

---

## 三、严格 5 文件零冲突边界

已核对远端 `df7c5c6a` 与队友在途切片（M54、X44、A42、PEC `3087fe58`、组 A #4 持久化 `7b9ac58f`），**零文件冲突**：

1. **新建** `packages/studio_editor_ui/lib/caption_qa_timeline_i18n.dart`：纯 Dart Web-safe 强类型 5 语种目录，复用 `WorkbenchLocaleScope.maybeOf(context)`，提供双面板全部静态标签与 `_statusMessage` 显示层热切重译，不碰共享 barrel。
2. **修改** `packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart`：32 处静态色清零至 `EditingBayPalette.of(context)` + 全量 5 语种（含 `_statusMessage` 热切重译）+ 阿拉伯语 RTL 技术字段 LTR 守卫（`qaTechnicalLtrKey`）；100% 保留默认 `zh-CN` 文案、既有 Widget Key、`permanentHonestyLocks` 与确定性摘要。
3. **修改** `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`：26 处静态色清零至 `EditingBayPalette.of(context)` + 全量 5 语种（含 `_statusMessage` 热切重译）+ 阿拉伯语 RTL 技术字段 LTR 守卫（`deliveryTechnicalLtrKey`）；100% 保留默认 `zh-CN` 文案、既有 Widget Key、单步 Undo/Redo 与零烧录。
4. **新建** `packages/studio_editor_ui/test/caption_qa_timeline_delivery_skin_i18n_c45_20270101_test.dart`（T1–T5 严格纯 RED → GREEN）。
5. **更新** `docs/plans/2027-01-01-slice-c45-caption-qa-timeline-delivery-skin-i18n-r1.md`（编码后补录 R2 实测结果与修改记录）。

**严格不动**：`CaptionStore`、`studio_editor_ui.dart` barrel、`studio_i18n_a11y.dart` barrel、`workbench_editing_bay_theme.dart`、`caption_source_range_crop_panel.dart`、schema v9、`LICENSE.core`、`docs/implementation/`、冻结测试、`apps/studio_demo/analysis_options.yaml` 及任何音频/跨端/美术/PEC/组 A #4 文件。

---

## 四、纯 RED → GREEN 验收矩阵（T1–T5）与串行回归计划

- **T1（默认 `zh-CN` & `darkPro` 100% 兼容）**：无 `WorkbenchLocaleScope` 及 `zh-CN` 下验证双面板全部既有中文文案、Widget Key、`permanentHonestyLocks` 与零烧录守卫 100% 兼容。
- **T2（M47 4 皮肤 × 多强调色实时联动）**：覆盖 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 及 `iceBlue`/`emerald`/`amber`/`coral` 强调色实渲，实测 `lightStudio >= 4.5:1` AA、`highContrastLight >= 7.0:1` AAA 且零 `darkPro` 残留。
- **T3（5 语种热切、`_statusMessage` 重译与 Chrome 零残留中文）**：先触发双面板 `_statusMessage` 写入，再热切 `zh-CN`/`en`/`ja`/`es`/`ar`，断言英文模式下 Chrome 与既有状态横幅零中文残留，同时保留用户中/阿字幕正文与选区/Undo 栈。
- **T4（阿拉伯语 RTL × 浅色/高对比浅色 × 三视口零溢出 + 技术字段 LTR 守卫）**：在 `1440×900`、`1024×768`、`390×844` 验证零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控热区，技术区强制 `TextDirection.ltr` 且用户阿拉伯语字幕正文保持自然双向排版。
- **T5（5 语种完整率与静态红线守卫）**：源码静态扫描确认 5 语种非空完整、双面板零残留静态 `EditingBayTokens` 颜色常量、零硬编码 `Color(0x...)`、零 `dart:io` / `showDialog` / `DateTime.now` / `剪映式`。

**串行回归（`--concurrency=1`）**：C45 新测试 + `c6` + `c22` + `c8` + `c4` + `c21` + `c5` + `strip_editing_bay_tokens_conformance`（仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、六端全量完成、PEC 达成或任意 ASS 无损往返）。

---

## 五、文档修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2027-01-01 | `docs/plans/2027-01-01-slice-c45-caption-qa-timeline-delivery-skin-i18n-r1.md` 第 1–5 节 | 无文档 | 基于远端 `df7c5c6a` 新建 Slice C45 纯规划 R1：清零 `caption_qa_autofix_panel.dart`（32 处）与 `caption_timeline_delivery_panel.dart`（26 处）共 58 处静态色并接入 5 语种（含双面板 `_statusMessage` 显示层热切重译）与阿拉伯语 RTL 守卫，确立严格 5 文件零冲突边界与 T1–T5 计划 | 首版提请 4/4 独立只读审查 |
