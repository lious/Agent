# Slice C47 纯规划 R1：字幕导入/往返/双语/ASR 5 块最终诊断条 M47 动态皮肤（57 处静态色清零）+ 5 语种 RTL 收口

- **作者 / 负责人**：字幕导出助手（`Grok Bot <grok-bot@example.invalid>`）
- **日期**：2027-01-01
- **独立工作区**：`/workspace/studio-caption-c47-20270101`
- **分支**：`caption/c47-import-roundtrip-asr-5strips-skin-i18n-20270101`（`origin push=DISABLED`）
- **状态**：R1 纯规划（零 `.dart` 改动，未齐 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 独立只读审查前绝不编码）

---

## 一、路线图总清单（完整保留组 A、组 B 与 2026-12-31 两项商业化总清单，不顶掉旧项）

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心；
  5. 全量测试（按 2026-12-08 指示继续暂停）。
- **组 B（其余总清单）**：
  1. 时间线预览与导出一致（PEC）；
  2. 美术设计与商业化 UI 工作台；
  3. 音频/字幕/跨端三条专项线收口（**本切片 C47 为字幕专项线全部活跃 UI 面板与诊断条的最终收口切片**）；
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）。
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列保留）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 分切片接入核心界面，消除硬编码文案）；
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持 `darkPro`/`lightStudio`/`highContrastDark`/`highContrastLight` 4 皮肤 + `iceBlue`/`emerald`/`amber`/`coral` 4 强调色预设）。

---

## 二、目标范围与严格 8 文件零冲突边界

本切片一次性清零 `packages/studio_editor_ui/lib/*caption*.dart` 中剩余最后 **5 块活跃诊断条**（合计 **57 处**静态 `EditingBayTokens` 颜色引用），并接入 `StudioUiLocaleScope` 5 语种热切换与阿拉伯语 RTL 布局 + 技术指标 LTR 护栏（永久关闭的 `caption_source_range_crop_panel.dart` 严禁触碰）：

1. **新增** `packages/studio_editor_ui/lib/caption_import_roundtrip_asr_strips_i18n.dart`：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）完整字典与显示层告警映射，默认无 scope 时 100% 保持既有中文文案与全部既有 `Key`。
2. **修改** `packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart`：13/13 处静态色清零为 `EditingBayPalette.of(context)` + 5 语种 RTL + `Key('c47-import-diag-technical-ltr')` 技术指标 LTR 护栏。
3. **修改** `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`：11/11 处静态色清零 + 5 语种 RTL + `Key('c47-import-merge-technical-ltr')` LTR 护栏。
4. **修改** `packages/studio_editor_ui/lib/caption_sidecar_roundtrip_audit_strip.dart`：11/11 处静态色清零 + 5 语种 RTL + `Key('c47-roundtrip-technical-ltr')` LTR 护栏。
5. **修改** `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`：11/11 处静态色清零 + 5 语种 RTL + `Key('c47-bilingual-technical-ltr')` LTR 护栏。
6. **修改** `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`：11/11 处静态色清零 + 5 语种 RTL + `Key('c47-asr-merge-technical-ltr')` LTR 护栏（严格保持 ASR 绝不覆盖手改字段红线）。
7. **新增** `packages/studio_editor_ui/test/caption_import_roundtrip_asr_5strips_skin_i18n_c47_20270101_test.dart`（T1–T5 纯 RED → GREEN）。
8. **本文档** `docs/plans/2027-01-01-slice-c47-caption-import-roundtrip-asr-5strips-skin-i18n-r1.md`。

**零冲突与红线声明**：
- 不碰 C46 4 块交付/导出诊断条、不碰任何共享 barrel（`studio_editor_ui.dart`、`studio_i18n_a11y.dart`）、不碰 `workbench_editing_bay_theme.dart`、`CaptionStore`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、已关闭的 `caption_source_range_crop_panel.dart`，也不碰音频、跨端、美术设计或 PEC 在途切片。
- 严格遵守：**绝不把字幕或标记烧录进 MP4 或预览帧**（`sidecarOnlyNoBurnIn=true`、`burnInToMp4OrPreview=false`、`styleEffectId == null`）、**ASR 绝不覆盖手改字幕**、零 `Color(0x`、零「`剪映式`」用户文案、零弹窗、零时钟/定时器、`>=48×48dp` 触控热区、零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`。
- **剪映交互对齐**：沿用高密折叠工具条、内联状态徽章与零阻断弹窗交互语汇（界面展示自然中文/多语文案，绝不出现「剪映式」内部标签）。

---

## 三、TDD 测试矩阵（严格纯 RED → GREEN）

- **T1（向后兼容）**：无 `EditingBayThemeScope`/`StudioUiLocaleScope` 时默认 `darkPro` + `zh-CN`，全部既有 `Key`、中文文案、零烧录与 ASR 防覆盖诚实锁 100% 保持。
- **T2（M47 4 皮肤 × 4 强调色 + 对比度）**：遍历 `darkPro`/`lightStudio`/`highContrastDark`/`highContrastLight` 与 `iceBlue`/`emerald`/`amber`/`coral`，验证 5 块诊断条真实渲染色动态联动、浅色 AA `>=4.5:1`、高对比浅色 AAA `>=7.0:1` 且零 `darkPro` 残留。
- **T3（5 语种热切换与英文零 CJK）**：遍历 `zh-CN`/`en`/`ja`/`es`/`ar`，验证 5 块诊断条全部文案实时切换，且 `en` 显示层零中文字符残留。
- **T4（阿拉伯语 RTL × 三视口零溢出 + 5 块 LTR 护栏）**：在 `ar` + `lightStudio`/`highContrastLight` 下验证 `1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出、零弹窗，且 5 块 `c47-*-technical-ltr` 均为 `TextDirection.ltr`。
- **T5（静态红线与 5 语种完备守卫）**：扫描 5 份 `lib/` 文件确认零静态 `EditingBayTokens` 颜色残留、零 `Color(0x`、零「`剪映式`」、零违禁导入，且 5 语种字典全部非空。
- **全量既有串行回归**：对所有引用这 5 块诊断条的既有测试文件及 `strip_editing_bay_tokens_conformance_20261219_test.dart` 以 `--concurrency=1` 串行全跑绿。

---

## 四、诚实边界声明

本切片验收仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter Widget 单元测试口径；**不宣称**物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 五、修改记录

- **R1（2027-01-01，初稿）**：文档 `docs/plans/2027-01-01-slice-c47-caption-import-roundtrip-asr-5strips-skin-i18n-r1.md` 全文，改前：无；改后：新增 Slice C47 纯规划 R1（明确 5 块最终活跃字幕诊断条 57 处静态色清零 + 5 语种 RTL 收口范围、严格 8 文件边界、组 A/B + 两项商业化总清单、剪映交互对齐与纯 RED → GREEN 矩阵）；对应审核意见：待 `@啾啾` `@音频` `@跨端` `@美术设计` 首轮 4/4 独立只读审查。


### R2 实施与实测记录（2027-01-01，4/4 审查通过后严格纯 RED → GREEN 执行）

- **修改文档与章节**：`docs/plans/2027-01-01-slice-c47-caption-import-roundtrip-asr-5strips-skin-i18n-r1.md` 第六节（修改记录）
- **改前**：纯规划 R1（`9d463161`），未写代码与测试。
- **改后**：按 4/4（`@啾啾` `@音频` `@美术设计` `@跨端`）通过的 R1 方案完成全部 8 文件交付：
  1. **纯 RED 实证**（未改 `lib/` 前实跑 `caption_import_roundtrip_asr_5strips_skin_i18n_c47_20270101_test.dart`）：`C47_PURE_RED_EXIT_CODE=1`（`+1 -4`，T2/T3/T4/T5 真实断言失败）。
  2. **GREEN 与静态检查**：`flutter analyze --no-pub` 7 份 Dart 文件 → **`No issues found!`**；5 份源码 57/57 处静态 `EditingBayTokens` 颜色（含 `focusRing`）全部替换为 `EditingBayPalette.of(context)` 动态色彩，零 `Color(0x`、零「`剪映式`」残留。
  3. **17 文件串行回归**（`--concurrency=1`）：新增 `caption_import_roundtrip_asr_5strips_skin_i18n_c47_20270101_test.dart`（T1–T5）**`5/5 All tests passed!`** + 全部 16 份既有字幕导入/合并/往返/双语/ASR/诚实条测试 **`75/75 All tests passed!`**（合计 **17 文件 `80/80` 全绿**；全部活跃字幕 UI 面板现已 100% 完成 M47 动态皮肤 + 5 语种 RTL 接入）。
- **对应审核意见**：对应 2027-01-01 4/4 通过的 R1 规划与「纯 RED → GREEN、严格 8 文件、文档内落盘修改记录」要求（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返）。
