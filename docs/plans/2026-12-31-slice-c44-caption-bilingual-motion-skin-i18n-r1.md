# Slice C44（组 B #2/#3 字幕线）：双语外挂导出与动效字幕导入双主面板 M47 动态皮肤 89 处静态色清零 + 5 语种与阿拉伯语 RTL 守卫（纯规划 R2）

- **日期**：2026-12-31（R2 修订：2027-01-01，Asia/Shanghai，UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c44-20261231` · `caption/c44-bilingual-motion-skin-i18n-20261231` · 基线 `8eb00c48`（含已合入 C43 `2170ac1b`；严禁自动推送、严禁合入 `main`）
- **状态**：R3 编码与串行回归已完成（纯 RED → GREEN），待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 独立只读代码复测。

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
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C44 归属字幕专项线双语导出与动效字幕导入双主面板收口**）
4. 六端全量可视化交互测试（按 2026-12-08 要求继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列完整保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案（**本切片 C44 落地双语导出与动效导入双主面板 5 语种 + 阿拉伯语 RTL + 技术字段 LTR 守卫**）。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens` 深色视觉规范，动态切换深色专业版 / 浅色版 / 高对比度 + 强调色预设（**本切片 C44 同步清零双主面板全部 89 处静态色至 `EditingBayPalette.of(context)`**）。

---

## 二、基线审计、唯一文案例外与剪映交互对齐

1. **基线静态色与硬编码中文审计（零 `Color(0x...)`）**：
   - `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`（951 行）：含 **44 处**静态 `EditingBayTokens` 色值常量（`surfaceRaised`×9、`hairline`×7、`textPrimary`×6、`statusOk`×6、`textSecondary`×5、`statusWarn`×4、`statusError`×3、`accent`×2、`surface`×1、`onAccent`×1；几何常量 `cardRadius`×8 与 `minTouch`×4 保留）及 41 行硬编码中文。
   - `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`（837 行）：含 **45 处**静态 `EditingBayTokens` 色值常量（`statusInfo`×7、`textPrimary`×6、`surfaceRaised`×6、`statusOk`×6、`statusError`×5、`textSecondary`×4、`hairline`×4、`statusWarn`×3、`accent`×2、`surface`×1、`onAccent`×1；几何常量 `minTouch`×4 与 `cardRadius`×3 保留）及 46 行硬编码中文。
2. **唯一默认中文文案例外（闭合 R1 必改项）**：
   - `caption_motion_import_panel.dart:493` 当前硬编码为 `'1. 剪映式字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）'`。为同时满足 UI 自然文案规范与 T5「源码零 `剪映式`」守卫，本切片将其显式改为 **`'1. 字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）'`**，并登记为默认 `zh-CN` 兼容中的**唯一显式文案例外**（已核实既有测试 `c3` / `c24` 均未锁定此句）；除该行外，其余所有既有 `zh-CN` 文案与全部 Widget Key 保持 100% 兼容。
3. **剪映交互对齐与状态热切换策略（采纳 R1 建议）**：
   - 切换皮肤与 5 语种时，双语字幕导出配置（语言对、导出格式、外挂预览）与动效字幕导入草稿（SRT/VTT/ASS 输入、安全模式、导入结果）**实时刷新且不清空草稿或撤销/重做栈**；
   - `_motionStatus` 与 `_importStatus` 不再仅保存静态中文快照，改为在显示层按当前 `WorkbenchLocaleScope` 重新翻译（通过结构化状态或 `localizeStatus(...)` 映射），确保操作完成后再切换语言时，既有状态反馈横幅同步切换为目标语言且保留规范错误码；
   - **区分面板 Chrome 与用户字幕正文**：非中文语种下「零残留中文」断言仅作用于面板 Chrome 控件（标题、按钮、标签、徽章、选项与内联反馈），绝不限制或改写用户自填的中文/阿拉伯语/Emoji 字幕正文；阿拉伯语（`ar`）RTL 下，LTR 守卫（`Directionality(textDirection: TextDirection.ltr)`）仅包裹技术字段（语言代码、`SRT`/`VTT`/`ASS` 时码与标签预览、确定性 JSON 摘要与技术状态码），保留用户阿拉伯语字幕正文的自然双向/RTL 排版。

---

## 三、严格 5 文件边界（零冲突承诺）

已核对最新共享检出（`8eb00c48` / 远端 `9345fc4d`）与 `docs/plans/HANDOFF.md`，与 `@美术设计` M52、`@音频` A41、`@跨端` X43、`@啾啾` 组 A #4 及 PEC 轨道 **零文件冲突**：

1. **新建** `packages/studio_editor_ui/lib/caption_bilingual_motion_i18n.dart`：纯 Dart Web-safe 强类型 5 语种目录，复用 `WorkbenchLocaleScope.maybeOf(context)`，提供静态标签及 `_motionStatus` / `_importStatus` 显示层翻译，不碰共享 barrel。
2. **修改** `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`：44 处静态色清零至 `EditingBayPalette.of(context)` + 全量接入 5 语种（显示层翻译）+ 阿拉伯语 RTL 下外挂预览/语言代码/JSON 摘要 LTR 守卫，100% 保留既有 Widget Key、零烧录与默认 `zh-CN` 文案。
3. **修改** `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`：45 处静态色清零至 `EditingBayPalette.of(context)` + 全量接入 5 语种（含 `_motionStatus`/`_importStatus` 显示层热切重译与第 493 行唯一去「剪映式」文案例外）+ 阿拉伯语 RTL 下技术字段 LTR 守卫，100% 保留既有 Widget Key、ASR 不覆盖手改与零烧录。
4. **新建** `packages/studio_editor_ui/test/caption_bilingual_motion_skin_i18n_c44_20261231_test.dart`（T1–T5 严格纯 RED → GREEN）。
5. **更新** `docs/plans/2026-12-31-slice-c44-caption-bilingual-motion-skin-i18n-r1.md`（编码后补录 R3 实测结果与修改记录）。

**严格不动**：`CaptionStore`、`studio_editor_ui.dart` barrel、`studio_i18n_a11y.dart` barrel、`workbench_editing_bay_theme.dart`、schema v9、`LICENSE.core`、`docs/implementation/`、冻结测试、`apps/studio_demo/analysis_options.yaml` 及任何音频/跨端/编辑器逆操作/PEC 文件。

---

## 四、纯 RED → GREEN 验收矩阵（T1–T5）与回归范围

- **T1（默认 `zh-CN` 与 `darkPro` 兼容 + 唯一文案例外验证）**：无 `WorkbenchLocaleScope` 及默认 `zh-CN` 下，验证第 493 行已更新为 `'1. 字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）'`，其余全部既有中文文案、全部 Widget Key、双语外挂导出、动效导入与零烧录守卫 100% 兼容。
- **T2（M47 动态皮肤实时切换）**：在 `darkPro` / `lightStudio` / `highContrastLight` + 强调色预设间切换，双面板 89 处色值全部跟随 `EditingBayPalette.of(context)` 刷新，且满足 `lightStudio >= 4.5:1` AA / `highContrastLight >= 7.0:1` AAA 实测对比度。
- **T3（5 语种热切换、状态横幅重译与 Chrome 零残留中文）**：先触发 `_motionStatus` / `_importStatus` 写入，再在 `zh-CN`/`en`/`ja`/`es`/`ar` 间切换，验证双面板标题、按钮、状态徽章、选项与既有状态横幅全部实时切换；英文模式下针对面板 Chrome 断言零残留中文（同时明确允许输入框/字幕样例中保留用户自填中文或阿拉伯语字幕正文，互不误伤），且不丢选区或草稿。
- **T4（阿拉伯语 RTL × 浅色/高对比浅色 × 三视口零溢出 + 技术字段 LTR 守卫）**：在 `1440×900`、`1024×768`、`390×844` 三视口验证零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控目标；技术字段（语言代码、SRT/VTT/ASS 预览、JSON 摘要）保持 `TextDirection.ltr`，而用户阿拉伯语字幕正文保持自然 RTL/bidi。
- **T5（5 语种完整率与静态红线守卫）**：源码静态扫描确认 5 语种非空完整、双面板零残留静态 `EditingBayTokens` 颜色常量、零硬编码 `Color(0x...)`、零禁止导入/弹窗/时钟/`剪映式`。

**串行回归计划（`--concurrency=1`）**：C44 新测试 + `caption_bilingual_export_panel_c7_20261225_test.dart` + `caption_bilingual_export_panel_c23_20261226_test.dart` + `caption_motion_import_panel_c3_20261225_test.dart` + `caption_motion_import_panel_c24_20261226_test.dart` + `caption_inspector_delivery_skin_i18n_c43_20261231_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`（仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，不宣称物理真机验收、六端全量完成、OS 语言/主题原生监听、跨重启落盘、任意 ASS 无损往返或 PEC 达成）。

---

## 五、文档修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `docs/plans/2026-12-31-slice-c44-caption-bilingual-motion-skin-i18n-r1.md` 第 1–5 节 | 无文档 | 基于主线 `8eb00c48` 新建 Slice C44 纯规划 R1：清零 `caption_bilingual_export_panel.dart`（44 处）与 `caption_motion_import_panel.dart`（45 处）共 89 处静态色并接入 5 语种与阿拉伯语 RTL 守卫，确立严格 5 文件边界与 T1–T5 计划 | 首版提请 4/4 独立只读审查 |
| R2 | 2027-01-01 | 同上 第二节（2–3）、第三节（1, 3）、第四节（T1, T3, T4） | T1 泛写「默认中文 100% 不变」与 T5「源码零 `剪映式`」冲突；未写清 `_motionStatus`/`_importStatus` 切语种重译及 Chrome 与用户字幕正文区分 | ① 明确将 `caption_motion_import_panel.dart:493` 改为 `'1. 字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）'` 并登记为唯一默认中文文案例外；② 明确 `_motionStatus`/`_importStatus` 在显示层随语言热切重译；③ 明确「无残留中文」仅检查面板 Chrome，LTR 守卫仅作用于技术字段而不干扰用户中/阿字幕正文 | 闭合 `@啾啾` R1 1 项必改项与 2 条建议，提请 4/4 复核 |
| R3 | 2027-01-01 | 同上 状态行与第五节 | 纯规划 R2（4/4 通过，未编码） | 完成严格 5 文件编码与实测：① 新建 `caption_bilingual_motion_i18n.dart`；② `caption_bilingual_export_panel.dart`（44 处静态色清零 + 5 语种 + `c44-bilingual-audit-ltr` RTL 守卫）；③ `caption_motion_import_panel.dart`（45 处静态色清零 + 5 语种 + `_motionStatus`/`_importStatus` 显示层热切重译 + 第 493 行去「剪映式」+ `c44-motion-honesty-ltr` RTL 守卫）；④ 纯 RED `C44_PURE_RED_EXIT_CODE=1`（`+0 -5`）→ GREEN `flutter analyze --no-pub` 4 文件 `No issues found!` → 7 文件串行回归 `35/35 All tests passed!`（限云端 Linux 口径） | 4/4 规划放行后按纯 RED → GREEN 实施并提请 4/4 代码复测 |
