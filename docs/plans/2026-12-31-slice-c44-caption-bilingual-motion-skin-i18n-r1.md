# Slice C44（组 B #2/#3 字幕线）：双语外挂导出与动效字幕导入双主面板 M47 动态皮肤 89 处静态色清零 + 5 语种与阿拉伯语 RTL 守卫（纯规划 R1）

- **日期**：2026-12-31
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c44-20261231` · `caption/c44-bilingual-motion-skin-i18n-20261231` · 基线 `8eb00c48`（共享检出最新主线，含已合入 C43 `2170ac1b`；严禁自动推送、严禁合入 `main`）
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
1. 时间线预览与导出一致 PEC（另一账号独立推进中，本切片零触碰）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C44 归属字幕专项线双语导出与动效字幕导入双主面板收口**）
4. 六端全量可视化交互测试（按 2026-12-08 要求继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列完整保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案（**本切片 C44 落地双语导出与动效导入双主面板 5 语种 + 阿拉伯语 RTL + 技术字段 LTR 守卫**）。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens` 深色视觉规范，动态切换深色专业版 / 浅色版 / 高对比度 + 强调色预设（**本切片 C44 同步清零双主面板全部 89 处静态色至 `EditingBayPalette.of(context)`**）。

---

## 二、基线审计与剪映交互对齐

1. **基线静态色与硬编码中文审计（零 `Color(0x...)`）**：
   - `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`（951 行）：含 **44 处**静态 `EditingBayTokens` 色值常量（`surfaceRaised`×9、`hairline`×7、`textPrimary`×6、`statusOk`×6、`textSecondary`×5、`statusWarn`×4、`statusError`×3、`accent`×2、`surface`×1、`onAccent`×1；几何常量 `cardRadius`×8 与 `minTouch`×4 保留）及 41 行硬编码中文。
   - `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`（837 行）：含 **45 处**静态 `EditingBayTokens` 色值常量（`statusInfo`×7、`textPrimary`×6、`surfaceRaised`×6、`statusOk`×6、`statusError`×5、`textSecondary`×4、`hairline`×4、`statusWarn`×3、`accent`×2、`surface`×1、`onAccent`×1；几何常量 `minTouch`×4 与 `cardRadius`×3 保留）及 46 行硬编码中文。
2. **剪映交互对齐**：
   - 切换皮肤与 5 语种时，双语字幕导出配置（语言对、导出格式、外挂预览）与动效字幕导入草稿（SRT/VTT/ASS 输入、安全模式、导入结果）**实时刷新且不清空草稿或撤销/重做栈**；
   - 阿拉伯语（`ar`）RTL 下镜像面板排布，并对语言代码、SRT/VTT/ASS 文本预览、时间码、样式/动效元数据 JSON 与技术状态码加 `Directionality(textDirection: TextDirection.ltr)` 守卫；
   - 保持自然本地化中文文案，严禁出现「剪映式」等内部代称；严守 `styleEffectId == null`、零 MP4/预览烧录与 ASR 不覆盖手改字幕红线。

---

## 三、严格 5 文件边界（零冲突承诺）

已核对最新共享检出（`8eb00c48`）与 `docs/plans/HANDOFF.md`，与 `@美术设计` M52、`@音频` A41、`@跨端` X43、`@啾啾` 组 A #4 及另一账号 PEC **零文件冲突**：

1. **新建** `packages/studio_editor_ui/lib/caption_bilingual_motion_i18n.dart`：纯 Dart Web-safe 强类型 5 语种目录，复用 `WorkbenchLocaleScope.maybeOf(context)`，不碰共享 barrel，默认 `zh-CN` 100% 兼容。
2. **修改** `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`：44 处静态色清零至 `EditingBayPalette.of(context)` + 全量接入 5 语种（显示层翻译）+ 阿拉伯语 RTL 下外挂预览/语言代码/JSON 摘要 LTR 守卫，100% 保留既有 Widget Key、零烧录与 `zh-CN` 文案。
3. **修改** `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`：45 处静态色清零至 `EditingBayPalette.of(context)` + 全量接入 5 语种（显示层翻译）+ 阿拉伯语 RTL 下导入输入框/JSON/动效预览 LTR 守卫，100% 保留既有 Widget Key、ASR 不覆盖手改与零烧录。
4. **新建** `packages/studio_editor_ui/test/caption_bilingual_motion_skin_i18n_c44_20261231_test.dart`（T1–T5 严格纯 RED → GREEN）。
5. **更新** `docs/plans/2026-12-31-slice-c44-caption-bilingual-motion-skin-i18n-r1.md`（R2 实测结果与修改记录）。

**严格不动**：`CaptionStore`、`studio_editor_ui.dart` barrel、`studio_i18n_a11y.dart` barrel、`workbench_editing_bay_theme.dart`、schema v9、`LICENSE.core`、`docs/implementation/`、冻结测试、`apps/studio_demo/analysis_options.yaml` 及任何音频/跨端/编辑器逆操作/PEC 文件。

---

## 四、纯 RED → GREEN 验收矩阵（T1–T5）与回归范围

- **T1（默认 `zh-CN` 与 `darkPro` 100% 兼容）**：无 `WorkbenchLocaleScope` 及默认 `zh-CN` 下，双面板既有中文文案、全部 Widget Key、双语外挂导出与动效导入及零烧录守卫 100% 兼容。
- **T2（M47 动态皮肤实时切换）**：在 `darkPro` / `lightStudio` / `highContrastLight` + 强调色预设间切换，双面板 89 处色值全部跟随 `EditingBayPalette.of(context)` 刷新，且满足 `lightStudio >= 4.5:1` AA / `highContrastLight >= 7.0:1` AAA 实测对比度。
- **T3（5 语种热切换与显示层无残留中文）**：在 `zh-CN`/`en`/`ja`/`es`/`ar` 间切换，双面板标题、按钮、状态徽章、预设/选项与内联提示全部实时切换（含英文无残留中文回归断言），不丢选区或草稿。
- **T4（阿拉伯语 RTL × 浅色/高对比浅色 × 三视口零溢出 + 技术字段 LTR 守卫）**：在 `1440×900`、`1024×768`、`390×844` 三视口验证零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控目标，技术预览与输入框保持 `TextDirection.ltr`。
- **T5（5 语种完整率与静态红线守卫）**：源码静态扫描确认 5 语种非空完整、双面板零残留静态 `EditingBayTokens` 颜色常量、零硬编码 `Color(0x...)`、零禁止导入/弹窗/时钟/`剪映式`。

**串行回归计划（`--concurrency=1`）**：C44 新测试 + `caption_bilingual_export_panel_c7_20261225_test.dart` + `caption_bilingual_export_panel_c23_20261226_test.dart` + `caption_motion_import_panel_c3_20261225_test.dart` + `caption_motion_import_panel_c24_20261226_test.dart` + `caption_inspector_delivery_skin_i18n_c43_20261231_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`（仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，不宣称物理真机验收、六端全量完成、OS 语言/主题原生监听、跨重启落盘、任意 ASS 无损往返或 PEC 达成）。

---

## 五、文档修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `docs/plans/2026-12-31-slice-c44-caption-bilingual-motion-skin-i18n-r1.md` 第 1–5 节 | 无文档 | 基于最新主线 `8eb00c48` 新建 Slice C44 纯规划 R1：清零 `caption_bilingual_export_panel.dart`（44 处）与 `caption_motion_import_panel.dart`（45 处）共 89 处静态色并全量接入 5 语种与阿拉伯语 RTL 技术字段 LTR 守卫，明确严格 5 文件零冲突边界与 T1–T5 纯 RED → GREEN 计划 | 首版提请 4/4 独立只读审查 |
