# Slice A40 纯规划 R1：音频全系列剩余 3 面板 M47 动态皮肤令牌收口清零与淡入淡出重复应用零净变化保护

> **工作流声明**：本稿为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@跨端` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter 测试口径，**不宣称**物理真机验收、跨重启落盘、OS 主题原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

**Goal:** 在 A38/A39 已将 `AudioMixerKeyframesStrip` 静态色清零的基础上，将音频专项线剩余 **3 个 UI 面板**（`audio_envelope_loudness_strip.dart` 32 处、`audio_v024_parity_diagnostics_strip.dart` 10 处、`inspector_audio_gain_keyframe_controls.dart` 残留 9 处，合计 **51 处**）全部静态 `EditingBayTokens.*` 颜色常量收口升级为 M47 `EditingBayPalette.of(context)`，使 Studio 全部 4 个音频面板在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` × 4 强调色下均实现 100% 动态换肤与 WCAG AA/AAA 可读性；同时为 `AudioEnvelopeLoudnessStrip` 的淡入/淡出与清除淡入淡出操作补齐 **零净变化幂等守卫**，避免重复点击相同淡入淡出时长时清空用户既有 Redo 栈。

**Architecture:** 纯展示层动态令牌替换 + 淡入淡出前置零净变化比对（逐字段比对目标 `fadeIn`/`fadeOut` 是否与片段当前值完全一致），零改动音频 DSP、离线混音、`SetAudioTrackState` 语义、`syncLock`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）或 schema `user_version=9`。

**Tech Stack:** Flutter / Dart（`packages/studio_editor_ui`）、`package:material_ui/material_ui.dart`、M47 `EditingBayPalette.of(context)`、`EditingBayTokens`、`studio_document`。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 22:08（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `9fc9f7f1`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：零触碰 `studio_web`、`studio_sdk`、`studio_audio_dsp`、`studio_motion_fx` 及任何预览/导出后端管线文件。
- **避让全组在途切片**：零触碰 `@美术设计` M50（`project_inspector.dart`、`inspector_basic_color_mix_controls.dart`、`inspector_file_lut_push_controls.dart`、`inspector_dip_to_color_controls.dart`、`inspector_iris_wipe_controls.dart`）、`@跨端` X42（`cross_device_project_handoff_panel.dart`、`cross_device_dispatch_diagnostics_dock.dart`）、`@字幕导出` C42（字幕面板）、`@啾啾` 组 A #2（`art_reachability_surfaces.dart` / `agent_approval_diff_card.dart` / `agent_multistep_composer.dart`）与全站多语言第四刀，以及共享 barrel。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（本切片补齐淡入/淡出与清除淡入淡出零净变化保护，避免无谓清空 Redo 栈）
  2. Agent 时间线路由（组 A #2 代码 `69025d8a` 复测收口中）
  3. 跨端工程互通与归档（已合入）
  4. 后台任务中心（已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号并行推进）
  2. 美术设计与商业化 UI 工作台（本切片收口全部音频 UI 面板动态皮肤）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A40 归属音频专项线**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（第一、二、三刀均已合入，第四刀规划中）
  2. 多皮肤动态令牌系统（M47/M48/M49 已合入；**本切片 A40 完成全部 4 个音频面板的动态皮肤收口清零**）

---

## 2. 真实功能缺口与核心设计

1. **音频系列剩余 3 面板静态深色残留（共 51 处）**：
   - `audio_envelope_loudness_strip.dart` 仍有 32 处静态 `EditingBayTokens.*` 颜色常量，`audio_v024_parity_diagnostics_strip.dart` 有 10 处，`inspector_audio_gain_keyframe_controls.dart` 尚余 9 处（主要是辅助徽章与边框色）。切换 `lightStudio` 或 `highContrastLight` 时会出现暗底残片或对比度退化。
   - **升级方案**：将 3 个文件全部颜色读取统一切换为 `EditingBayPalette.of(context)`（默认 `darkPro` 字节一致零回归；`lightStudio` 正文/底色实测 WCAG AA `>= 4.5:1`，`highContrastLight` 实测 `>= 7.0:1`；静态扫描断言全部 4 个音频面板零残留 `EditingBayTokens` 颜色常量）。
2. **剪映对齐的淡入/淡出重复点击零净变化保护（Redo 栈安全）**：
   - 在 `AudioEnvelopeLoudnessStrip` 中，连续两次点击相同淡入时长（如 `500 ms`）、相同淡出时长、相同对称双端淡入淡出，或在当前片段本无淡入淡出时点击「清除淡入淡出」，目前仍可能触发无净变化的文档编辑从而清空用户既有 Redo 栈。
   - **升级方案**：新增纯静态比对函数 `AudioEnvelopeLoudnessStrip.hasFadeNetChange({required doc.Q currentFadeIn, required doc.Q currentFadeOut, required doc.Q targetFadeIn, required doc.Q targetFadeOut})`；当无净变化时直接输出自然中文页内提示（如「目标淡入/淡出时长已一致，无需重复修改」/「当前片段已无淡入淡出，无需清除」），零写入、零压撤销栈、完整保留既有 Redo 栈。

---

## 3. 严格 5 文件边界与硬红线

1. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`（32 处静态色清零 + 淡入/淡出与清除零净变化保护）
2. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`（10 处静态色清零，保持 V-024 / I-060 诚实锁与 `defaultExportUsesLimiter == false` 不变）
3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（补清剩余 9 处静态色）
4. `packages/studio_editor_ui/test/audio_panels_dynamic_skin_and_fade_idempotency_a40_20261231_test.dart`（新建 T1–T5）
5. `docs/plans/2026-12-31-slice-a40-audio-panels-dynamic-skin-closure-and-fade-idempotency-r1.md`（本规划与修改记录）

**严格不动**：`SetAudioTrackState` 语义、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED`、`syncLock`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）、schema `user_version=9`、`LICENSE.core`、`studio_editor_ui.dart` barrel、`apps/studio_demo/analysis_options.yaml` 及任何 PEC 文件；100% Web-safe、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、中文自然文案不含「剪映式」。

---

## 4. 严格纯 RED → GREEN TDD 测试计划（T1–T5）

1. **纯 RED 阶段**：仅落 `audio_panels_dynamic_skin_and_fade_idempotency_a40_20261231_test.dart`（零改 `lib/`），运行 `flutter test --no-pub --concurrency=1` 确认失败并记录 `A40_PURE_RED_EXIT_CODE=1`。
2. **T1（`AudioEnvelopeLoudnessStrip` 4 皮肤 × 强调色动态换肤 + `lightStudio`/`highContrastLight` WCAG AA/AAA 对比度）**。
3. **T2（`AudioV024ParityDiagnosticsStrip` 与 `InspectorAudioGainKeyframeControls` 4 皮肤动态换肤 + WCAG 对比度 + V-024 诚实锁不变）**。
4. **T3（`AudioEnvelopeLoudnessStrip` 重复淡入/淡出、对称淡入淡出与清除淡入淡出零净变化保护，实证 `canRedo == true` 完整保留）**。
5. **T4（3 视口 `1440×900` / `1024×768` / `390×844` 零溢出、`>=48×48dp` 热区与零弹窗）**。
6. **T5（静态红线 + 全部 4 个音频 UI 面板零残留 `EditingBayTokens` 颜色常量正则守卫 + 串行全量回归）**：串行回归 A40 + A39 + A38 + A36 + `EditingBayTokens`。

---

## 5. 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@音频` | 本文件全文 | 无；`AudioEnvelopeLoudnessStrip`（32 处）、`AudioV024ParityDiagnosticsStrip`（10 处）与 `InspectorAudioGainKeyframeControls`（9 处）共残留 51 处静态色值，且重复点击相同淡入/淡出会触发无效撤销记录 | 基于 `9fc9f7f1` 核对 `HANDOFF.md` 新建 Slice A40 纯规划 R1（全音频 4 面板 M47 动态皮肤收口清零 + 淡入/淡出零净变化 Redo 栈保护，严格 5 文件边界与 T1–T5 TDD 计划） | R1 初审（待 4/4） |

---

## R2 实施与云端 Linux 实测记录（2026-12-31）
- **修改记录**：
  - 对应轮次：R1（`de786f76`）获 4/4（`@字幕导出`、`@啾啾`、`@美术设计`、`@跨端`）放行后进入严格纯 RED → GREEN TDD 编码。
  - 修改文件与内容：
    1. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：改前 32 处静态 `EditingBayTokens` 色值常量且重复点击淡入/淡出/对称淡入淡出会无条件推送 `CompoundEditOperation` 清空 Redo 栈；改后全量切至 `EditingBayPalette.of(context)`，并新增 `_hasFadeNetChange` 零净变化守卫，重复点击同参淡入/淡出/双端对称淡入淡出时不写文档、不污染 Undo 且完整保留 Redo 历史。
    2. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`：改前 11 处 `static const Color` 绑定静态 `EditingBayTokens`；改后全量切至 `EditingBayPalette.of(context)` 实例读取，5 条 `permanentHonestyLocks` 与 V-024/I-060 只读红线零改动。
    3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：改前 `_GainStatusBadge` 残留 9 处静态 `EditingBayTokens` 色值常量；改后切为 `_GainStatusTone` 语义枚举并由 `EditingBayPalette.of(context)` 映射，音频系列 4 个核心 UI 面板静态色值常量全面清零。
    4. `packages/studio_editor_ui/test/audio_panels_dynamic_skin_and_fade_idempotency_a40_20261231_test.dart`：新增 T1–T5（4 皮肤 × 强调色联动、浅色 AA `>=4.5:1` / 高对比浅色 AAA `>=7.0:1` 对比度、重复淡入与对称淡入淡出零净变化保留 Redo 栈、三视口零溢出、4 音频面板静态红线与零残留静态色守卫）。
    5. `docs/plans/2026-12-31-slice-a40-audio-panels-dynamic-skin-closure-and-fade-idempotency-r1.md`：补录本 R2 实测与修改记录。
- **验证实证（仅限云端 Linux 静态检查与串行 Flutter 测试口径）**：
  - 纯 RED（零改 `lib/`）：`A40_PURE_RED_EXIT_CODE=1`（`+2 -3`）；
  - `flutter analyze --no-pub` 4 文件：`No issues found!`；
  - 串行 6 文件回归（`--concurrency=1`）：A40 (`5/5`) + A39 (`6/6`) + A38 (`6/6`) + A36 (`5/5`) + A32 (`5/5`) + `strip_editing_bay_tokens_conformance` (`3/3`) = **`30/30 All tests passed!`**。
