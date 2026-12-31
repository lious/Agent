# Slice A42（组 B #2/#3 音频线）：音频包络响度条与 V-024 诊断条全量接入 5 语种与阿拉伯语 RTL 守卫（音频 4 核心面板 i18n 全面收口，纯规划 R1）

- **日期**：2027-01-01
- **分支 / 基线**：`audio/a42-envelope-v024-5locale-rtl-i18n-20270101`（基线 `7294aa87` 含已合入的 A41 `0fb31a8f`，严禁推送、严禁合入 `main`）
- **状态**：纯规划 R1，待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按严格纯 RED → GREEN TDD 编码。

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，待其余功能与 UI 工作完成后继续）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（不触碰）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 >=10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用（**本切片 A42 完成剩余 2 个核心音频面板接入，实现音频 4 核心面板 100% 5 语种 + RTL 收口**）。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（音频全 4 面板已 100% 清零静态色，本切片保持零回退）。

---

## 二、问题背景与剪映交互对齐
- A41 已完成 `AudioMixerKeyframesStrip` 与 `InspectorAudioGainKeyframeControls` 的 5 语种 + RTL 接入；音频 4 核心面板中仅剩 `AudioEnvelopeLoudnessStrip`（淡入淡出、对称淡入淡出、主总线增益/声像/静音/独奏与响度表）与 `AudioV024ParityDiagnosticsStrip`（V-024/I-060 只读本地 CPU 对齐诊断条）尚未接入 5 语种。
- **剪映交互对齐与 A41 经验前置闭合**：
  1. 切换语言时即时翻译**全部显示层文案**——包括标题、按钮、预设、筛选 Chip（全部/失败/通过）、状态徽章、空态提示、诚实提示条显示文案与内联反馈，同时**原样保留**静态 `permanentHonestyLocks` 常量、确定性剪贴板诊断摘要（供机读比对）、既有 Widget Key、默认 `zh-CN` 文案以及当前自定义淡入时长、诊断报告、筛选态与 Undo/Redo 栈；
  2. 阿拉伯语（`ar`）RTL 布局下，对 LUFS / dBTP / dB / 时长（`0.5s`）、采样率（`48000 Hz`）、`defaultExportUsesLimiter=false`、`syncLock=false` 与技术诊断数值区强制施加 `Directionality(textDirection: TextDirection.ltr)` 隔离；
  3. 严禁在界面文案中出现「剪映式」字样。

---

## 三、方案对比与选型
- **方案 A（采用）**：新建独立纯 Dart Web-safe 目录 `packages/studio_editor_ui/lib/audio_envelope_v024_i18n.dart`，直接复用 `workbench_locale.dart` 的 `WorkbenchLocaleScope.maybeOf(context)`，不触碰共享 barrel（`studio_i18n_a11y.dart` / `studio_editor_ui.dart`）与 `audio_workbench_i18n.dart`，与 M52/M53、C44、X43/X44、组 A #4 及 PEC 零文件冲突。
- **方案 B（否决）**：修改共享 `studio_i18n_a11y.dart` 导出文件，易与并发切片产生合并冲突。

---

## 四、严格 5 文件变更边界（零冲突承诺）
1. `packages/studio_editor_ui/lib/audio_envelope_v024_i18n.dart`（新建）：纯 Dart Web-safe 强类型 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）文案目录与显示层翻译辅助（覆盖按钮、状态徽章、筛选 Chip、诚实锁显示文案、空态与规范错误码内联反馈）。
2. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：全量接入 `AudioEnvelopeV024Strings.of(context)`，阿拉伯语 RTL 下对主总线 dB/声像/自定义时长/响度技术区加 `Directionality(key: Key('a42-envelope-technical-ltr'), textDirection: TextDirection.ltr)` 守卫；100% 保留 A36 对称淡入淡出、A40 零净变化保 Redo 栈、M47 动态皮肤、`permanentHonestyLocks` 常量与 `SetAudioTrackState`/`syncLock` 红线。
3. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`：全量接入 `AudioEnvelopeV024Strings.of(context)`（含运行/复制按钮、全部/失败/通过筛选 Chip、状态徽章、空态与诚实横幅显示层翻译），阿拉伯语 RTL 下对 V-024 场景技术指标区加 `Directionality(key: Key('a42-v024-technical-ltr'), textDirection: TextDirection.ltr)` 守卫；100% 保留 `permanentHonestyLocks` 静态常量、确定性剪贴板摘要、M47 动态皮肤与 V-024/I-060 只读诚实红线。
4. `packages/studio_editor_ui/test/audio_envelope_v024_i18n_rtl_a42_20270101_test.dart`（新建）：严格纯 RED → GREEN 契约测试（T1–T6）：
   - **T1**：默认无 Scope 与 `zh-CN` 100% 兼容既有中文文案、Widget Key 与 `permanentHonestyLocks` 静态常量；
   - **T2**：5 语种实时热切换，不清空自定义淡入时长、已跑 V-024 报告与 Undo/Redo 栈；
   - **T3**：英文（`en`）显示层全量回归断言——按钮、筛选 Chip、状态徽章、空态、诚实提示与内联反馈均无残留中文且保留规范错误码；
   - **T4**：阿拉伯语 RTL 布局翻转 + 双面板技术指标区 `a42-envelope-technical-ltr` / `a42-v024-technical-ltr` 强制 `TextDirection.ltr`；
   - **T5**：阿拉伯语 RTL × `lightStudio` / `highContrastLight` × 三视口（`1440×900`、`1024×768`、`390×844`）零溢出、零弹窗、`>=48×48dp` 触控目标；
   - **T6**：Web-safe 红线与全部 4 核心音频 UI 面板零残留静态 `EditingBayTokens` 色值常量守卫。
   - 串行回归一并纳入 A40、A36、A32 与 `strip_editing_bay_tokens_conformance`。
5. `docs/plans/2027-01-01-slice-a42-audio-envelope-v024-5locale-rtl-i18n-r1.md`（本规划文档）。

---

## 五、自审清单与硬红线守卫
- [x] 不触碰 I-023 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 官方路径，不宣称 I-023 关闭；
- [x] 不触碰 `defaultExportUsesLimiter == false`、`LimiterExportAdmission`、`SetAudioTrackState` 语义、非音频轨静音/solo `FEATURE_NOT_IMPLEMENTED` 拒绝或 `syncLock`；
- [x] 仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 文档修改记录
- **R1（2027-01-01）**：新建 `docs/plans/2027-01-01-slice-a42-audio-envelope-v024-5locale-rtl-i18n-r1.md`（第 1–5 节）；改前无文档，改后确立 Slice A42 纯规划基线（严格 5 文件边界，待 4/4 审查通过后按纯 RED → GREEN 开工）。
- **R2（2027-01-01）**：更新 `docs/plans/2027-01-01-slice-a42-audio-envelope-v024-5locale-rtl-i18n-r1.md` 文档修改记录，补录 4/4 通过后的严格纯 RED → GREEN 实测结果：
  - 纯 RED（未改 `lib/` 前实跑 `audio_envelope_v024_i18n_rtl_a42_20270101_test.dart`）→ `A42_PURE_RED_EXIT_CODE=1`（`+2 -4`）；
  - GREEN：`flutter analyze --no-pub` 4 文件 → `No issues found!`；
  - 8 文件串行回归（`--concurrency=1`：`a42` `6/6` + `a40` `5/5` + `a36` `5/5` + `a22` `5/5` + `a32` `5/5` + `a18` `5/5` + `a33` `5/5` + `strip_editing_bay_tokens_conformance` `3/3`）→ **`39/39 All tests passed!`**；严格 5 文件、零共享 barrel 改动、实现音频 4 核心 UI 面板 100% 5 语种 + 阿拉伯语 RTL + 100% M47 动态皮肤全面收口。
