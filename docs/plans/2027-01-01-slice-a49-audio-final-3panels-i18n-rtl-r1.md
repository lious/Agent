# Slice A49 纯规划 R1：收尾全部音频专项 3 份面板 5 语种 + 阿语 RTL 清零（40 处残余中文归零）

- **作者 / 角色**：`@音频`
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a49-audio-final-3panels-i18n-rtl-20270101` · `audio/a49-audio-final-3panels-i18n-rtl-20270101` · 基线 `b2bc299b69d7769c3c3b17d84cff688e708b7d77`
- **前置门禁**：纯规划阶段仅新增本文档，**齐 4/4 审查通过前严禁改动任何 `.dart` 或测试代码**。

---

## 一、商业化总清单完整保留（逐项不删改）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续编写）

### 组 B（其余剩余项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 商业化新增两项
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、背景与严格 6 文件边界（与全员在途切片零冲突）

继 Slice A48 清零 `audio_mixer_keyframes_strip.dart` 与 `inspector_audio_gain_keyframe_controls.dart` 后，扫描 `packages/studio_editor_ui/lib/` 全部 12 份音频专项 UI 文件，仅余以下 **3 份文件共 40 行非注释中文**（且均已完成 M47 动态皮肤接入）：
1. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`（**37 行**非注释中文：淡入/淡出/对称淡入淡出反馈、拒绝提示、标题与诚实说明）
2. `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`（**2 行**非注释中文：`ArgumentError` / `StateError` 样本校验拒绝提示）
3. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`（**1 行**非注释中文：纯 Dart 诊断运行异常提示）

### 严格 6 文件变更边界（不触碰共享 barrel、不触碰既有测试、不越界）
1. **新增** `packages/studio_editor_ui/lib/audio_final_3panels_i18n.dart`（5 语 `zhHans`/`en`/`ja`/`es`/`ar` 强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持简体中文旧文案；零 `runtimeType.toString()`）
2. **修改** `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`（清零 37 行非注释中文 + 新增常驻纯技术 LTR 守卫 `Key('a49_envelope_loudness_technical_ltr')`，仅包裹 `[-96, 12] dB · LUFS / dBTP`）
3. **修改** `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`（清零 2 行非注释中文 + 新增常驻纯技术 LTR 守卫 `Key('a49_i023_phase_technical_ltr')`，仅包裹 `pa_mainloop_prepare/poll/dispatch`）
4. **修改** `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`（清零 1 行非注释中文 + 新增常驻纯技术 LTR 守卫 `Key('a49_v024_parity_technical_ltr')`，仅包裹 `V-024 · defaultExportUsesLimiter=false`）
5. **新增** `packages/studio_editor_ui/test/audio_final_3panels_i18n_rtl_a49_20270101_test.dart`（T1–T6，纯 RED → GREEN）
6. **修改** `docs/plans/2027-01-01-slice-a49-audio-final-3panels-i18n-rtl-r1.md`（R2 补录实测与修改记录）

与在途 **A48 / C48 / X51 / M63 / PEC ②-c2-a / PEC ②-c3-a** 严格零文件重叠。

---

## 三、方案对比与选型

| 方案 | 做法 | 优点 | 风险 / 结论 |
|---|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `audio_final_3panels_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 3 处常驻纯技术 LTR 守卫 | 零文件冲突、Dart Web `--minify` 安全（零 `runtimeType.toString()`）、100% 兼容无 Scope 旧单测与公开 `Key` | **采用**：最小风险完成全部音频专项 UI 5 语 + RTL 收官 |
| 方案 B（放弃） | 把 40 处文案塞进共享 `audio_workbench_i18n.dart` | 少 1 份文件 | 易与后续音频测试或维护产生耦合，增大单文件体积 |

---

## 四、剪映交互对齐设计（零内部术语外露）

- **单手内联反馈与零弹窗**：延续剪映「音频淡入/淡出即点即生效、顶部/底部内联轻提示、单步可撤销、重复点击零净变化保留 Redo 历史」的交互习惯，所有 5 语反馈均在原面板内联展示，不弹 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **自然用户文案**：面向用户界面严禁出现任何内部代称或硬编码英文占位；错误码前缀（`FEATURE_NOT_IMPLEMENTED`、`AMBIGUOUS_AUDIO_SELECTION`、`FIELD_LOCKED`）原样保留，后接对应语言自然说明。
- **RTL 与纯技术读数分离**：阿语 RTL 下外层流向自然镜像，但分贝范围（`[-96, 12] dB · LUFS / dBTP`）、官方 Pulse 路径（`pa_mainloop_prepare/poll/dispatch`）与 V-024 守卫标识（`V-024 · defaultExportUsesLimiter=false`）由独立常驻 `Directionality(textDirection: TextDirection.ltr)` 精准包裹，不夹带任何本地化说明文字。

---

## 五、TDD 纯 RED → GREEN 测试计划（T1–T6）

1. **T1（无 Scope 简体向后兼容）**：不包裹 `WorkbenchLocaleScope` 时 3 份面板 100% 渲染旧简体中文文案与公开 `Key`。
2. **T2（5 语全量热切换 + `en`/`es`/`ar` 零中文守卫）**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar`，显式断言 3 份面板标题、提示与异常/拒绝分支在 5 语下均正确切换，且 `en`/`es`/`ar` 零汉字残留。
3. **T3（阿语 RTL + 3 处常驻纯技术 LTR 精确守卫）**：验证阿语下外层 `TextDirection.rtl`，同时 3 处常驻 `Key` 严格为 `TextDirection.ltr` 且内部文本精确等于纯技术标识（零本地化说明文字）。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `390×844` / `820×1180` / `1440×900` 下验证零 `RenderFlex` 溢出与零弹窗。
5. **T5（音频核心红线诚实守卫）**：英文模式下验证 `[-96, 12] dB`、I-023 `pa_mainloop_prepare/poll/dispatch` 与「单次绿测不等于关闭 I-023」、V-024 默认关闭导出限幅器（`defaultExportUsesLimiter == false`）诚实声明无中文且无夸大。
6. **T6（全音频目录静态 Web-safe + 零非注释中文收官守卫）**：静态扫描 3 份目标源码及全音频专项面板（除 A48 已由自身守卫覆盖外），断言零禁止项（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/`runtimeType.toString`/不当术语）且 3 份目标源码非注释中文行数为 **0**。

---

## 六、诚实边界与自审清单

- **口径边界**：所有结论严格限定云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`），不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- **工程红线**：不改 `SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`（`defaultExportUsesLimiter == false`）、schema v9、字幕导出、跨端协议或任何既有测试；`origin push=DISABLED`；作者 `Grok Bot <grok-bot@example.invalid>`。

---

## 七、文档修改记录

- **R1（2027-01-01）**：新建 `docs/plans/2027-01-01-slice-a49-audio-final-3panels-i18n-rtl-r1.md` — 初始版本 — 明确最后 3 份音频面板 40 处残余中文清零范围、6 文件零冲突边界、剪映对齐、T1–T6 纯 RED → GREEN 计划与诚实声明 — 对应首次 4/4 纯规划提审。

### R2 代码实现与云端 Linux 实测记录（2027-01-01）
- **修改内容（严格 6 文件）**：
  - `packages/studio_editor_ui/lib/audio_final_3panels_i18n.dart`：新增 5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表 `AudioFinal3PanelsI18n`，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 默认简体中文，含 `normalizeOutcomeMessage` 同步本地化后端「（无变化）」后缀；零 `runtimeType.toString()`。
  - `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：清零全部 37 行非注释中文，新增常驻纯技术 LTR 守卫 `Key('a49_envelope_loudness_technical_ltr')`（仅包裹 `[-96, 12] dB · LUFS / dBTP`）。
  - `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`：清零全部 2 行非注释中文（`initState` 仅保存原始拒绝原因与类型，`build` 期按当前语种实时翻译），新增常驻纯技术 LTR 守卫 `Key('a49_i023_phase_technical_ltr')`（仅包裹 `pa_mainloop_prepare/poll/dispatch`）。
  - `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`：清零全部 1 行非注释中文，新增常驻纯技术 LTR 守卫 `Key('a49_v024_parity_technical_ltr')`（仅包裹 `V-024 · defaultExportUsesLimiter=false`）。
  - `packages/studio_editor_ui/test/audio_final_3panels_i18n_rtl_a49_20270101_test.dart`：新增 T1–T6。
- **纯 RED → GREEN 实证**：
  - **纯 RED**（未改 `lib/`）：`A49_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T5/T6 真实运行期与静态失败，零编译错误）。
  - **GREEN**：`flutter analyze --no-pub` 5 项 → `No issues found!`；7 份套件严格串行回归（`--concurrency=1`：`a49` `6/6`、`a40` `5/5`、`a42` `6/6`、`a44` `6/6`、`a31` `5/5`、`a32` `5/5`、`m62` `5/5`）→ **`38/38 All tests passed!`**。
- **修改记录**：`docs/plans/2027-01-01-slice-a49-audio-final-3panels-i18n-rtl-r1.md` — 新增「R2 代码实现与云端 Linux 实测记录」一节 — 改前为 4/4 通过的纯规划 R1；改后补录 TDD 纯 RED → GREEN 实测证据与严格 6 文件变更明细 — 对应本轮代码提审。

### R3 复测修正与实测记录（2027-01-01，对应 `@啾啾` 复测意见）
- **问题定位**：R2 在 `audio_envelope_loudness_strip.dart` 中仅保存触发当下语种的 `_feedbackText`，导致在简中下点击重置主总线增益后，不重新点击按钮直接热切换至英语/日语/西语/阿语时，既有反馈仍残留简中。
- **修正内容**：
  - `packages/studio_editor_ui/lib/audio_final_3panels_i18n.dart`：新增 `isBackendNoChange` 与 5 语 `noChangeSuffix`。
  - `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：新增响应式 `_feedbackResolver` 与 `_setLocalizedFeedback`，`_applyAtomicOperation` 与 `_updateMasterBus` 改为接收 `okMessageBuilder`，渲染阶段按当前 `AudioFinal3PanelsI18n.of(context)` 实时求值（后端错误回退 `_strings.localizeEnvelopeFeedback`），保障「先操作 → 不重按直接切语」5 语实时热翻译；非注释中文仍为 0 行。
  - `packages/studio_editor_ui/test/audio_final_3panels_i18n_rtl_a49_20270101_test.dart`：T2 强化为「简中下点按一次 `masterGainResetKey` → 断言简中反馈 → 不再点击任何按钮，连续热切 `zhHans`/`en`/`ja`/`es`/`ar` 并断言英文反馈实时译出且 `en`/`es`/`ar` 零汉字残留」。
- **R3 实测实证**：`flutter analyze --no-pub` 5 项 → `No issues found!`；7 份套件严格串行回归（`--concurrency=1`：`a49` `6/6`、`a40` `5/5`、`a42` `6/6`、`a44` `6/6`、`a31` `5/5`、`a32` `5/5`、`m62` `5/5`）→ **`38/38 All tests passed!`**。
- **修改记录**：`docs/plans/2027-01-01-slice-a49-audio-final-3panels-i18n-rtl-r1.md` — 新增「R3 复测修正与实测记录」一节 — 改前为 R2 代码实测记录（未覆盖不重按直接热切反馈路径）；改后补录响应式 `_feedbackResolver` 修正与 T2 热切断言及 `38/38` 实测结果 — 对应 `@啾啾` 对 `3d66ebed` 的复测意见。
