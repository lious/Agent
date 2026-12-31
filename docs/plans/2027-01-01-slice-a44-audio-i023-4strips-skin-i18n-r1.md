# Slice A44 纯规划 R1：4 块 I-023 音频诊断条（Closure Gate / Multi-Run Soak / Soak Trend / Underrun Phase）M47 动态皮肤 43 处静态色清零 + 5 语种 RTL 收口

- **日期**：2027-01-01
- **负责助手**：`@音频`
- **工作区 / 分支 / 基线**：`/workspace/studio-audio-a44-i023-4strips-skin-i18n-20270101` · `audio/a44-i023-4strips-skin-i18n-20270101` · 基线 `df3e49c3`
- **关联主线目标**：完成 `packages/studio_editor_ui/lib/*audio*.dart` 音频线最后 4 块 I-023 诊断条共 **43 处**静态 `EditingBayTokens` 颜色清零（直映 `EditingBayPalette.of(context)`，含 `statusInfo` 直映 `palette.statusInfo`）并同步接入 `WorkbenchLocaleScope` 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）与阿拉伯语 RTL + 技术指标 LTR 护栏。合入 A43 与本切片后，**音频专项线全部 UI 面板与诊断条达成 100% 动态皮肤 + 100% 5 语种 RTL 收口**。

---

## 一、总清单保留（按 2026-12-18 与 2026-12-31 商业化要求逐项原样保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，暂停至其他功能与 UI 工作完成后统一恢复）

### 组 B（其余剩余项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 新增两项商业化总清单
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、方案对比与选型

| 维度 | 方案 A（推荐，单切片一次收口 4 条 I-023 诊断条皮肤 + 5 语种 RTL） | 方案 B（拆成皮肤与多语言两个切片） |
| --- | --- | --- |
| 改动范围 | 严格 7 文件：新增 `audio_i023_strips_i18n.dart` + 修改 4 块 I-023 条（共 43 处静态色）+ 新增 `a44` 测试 + 本规划文档 | 同一批 4 个文件连续两次大改、两次 4/4 审查与两次全量回归 |
| 冲突风险 | 零冲突：不碰共享 barrel、`workbench_editing_bay_theme.dart`、A43、C45、M55、X45、PEC 或组 A #4 | 同左，但多占一轮合入窗口 |
| 回归保障 | 一次验证 4 皮肤 × 4 强调色 × 5 语种 × RTL 叠加矩阵及 8 份既有 I-023 测试 | 叠加态需延迟到第二切片才能闭环 |

**结论**：采用 **方案 A**，与 A43 保持一致架构，一次完成音频线最后 4 块 I-023 诊断条的动态皮肤 + 5 语种 RTL 完整收口。

---

## 三、严格 7 文件清单与零冲突边界

1. `packages/studio_editor_ui/lib/audio_i023_strips_i18n.dart`（新增）：提供 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）字典，涵盖 4 块 I-023 条的标题、状态徽章、筛选标签、按钮文案、回执文案、诚实边界提示及无 `WorkbenchLocaleScope` 时默认 `zh-CN` 回退。
2. `packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart`：清零全部 **12 处**静态 `EditingBayTokens` 颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种 + 阿拉伯语 RTL 外层方向与技术指标（`I-023`、`Pulse`、时间/数字/阶段码）`Directionality(textDirection: TextDirection.ltr)` 护栏。
3. `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`：清零全部 **10 处**静态颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种 + RTL + 技术指标 LTR 护栏。
4. `packages/studio_editor_ui/lib/audio_i023_soak_trend_strip.dart`：清零全部 **11 处**静态颜色引用（含 `statusInfo` 直映 `palette.statusInfo`）至 `EditingBayPalette.of(context)`，接入 5 语种 + RTL + 技术指标 LTR 护栏。
5. `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`：清零全部 **10 处**静态颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种 + RTL + 技术指标 LTR 护栏。
6. `packages/studio_editor_ui/test/audio_i023_4strips_skin_i18n_a44_20270101_test.dart`（新增，T1–T6 严格纯 RED → GREEN）：
   - **T1**：无 `WorkbenchLocaleScope` 与 `zh-CN` 下完整保留既有中文文案、全部公开 `Key` 与 `permanentHonestyLocks`（不宣称 I-023 已关闭、不改 Pulse `prepare/poll/dispatch` 官方路径）。
   - **T2**：4 皮肤（`darkPro`/`lightStudio`/`highContrastDark`/`highContrastLight`）× 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）实测渲染色切换与浅色 AA（≥4.5:1）/ 高对比浅色 AAA（≥7.0:1）对比度验证。
   - **T3**：5 语种热切换覆盖全部 4 块 I-023 条，英文显示层零残留中文汉字。
   - **T4**：阿拉伯语 `ar` 下外层翻转 `TextDirection.rtl`，同时技术指标/编号块强制 `TextDirection.ltr` 护栏。
   - **T5**：`ar` RTL × `lightStudio` / `highContrastLight` 在 `1280×800`、`390×844`、`844×390` 三视口下零 `RenderFlex` 溢出、零弹窗且交互触控区 `>= 48×48dp`。
   - **T6**：Web-safe 红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/barrel/`Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/用户文案「`剪映式`」）与 4 文件零静态 `EditingBayTokens` 颜色残留守卫。
7. `docs/plans/2027-01-01-slice-a44-audio-i023-4strips-skin-i18n-r1.md`（本文件）。

- **硬红线与零冲突**：不碰共享 barrel、`workbench_editing_bay_theme.dart`、A43、C45、M55、X45、PEC、组 A #4、`SetAudioTrackState`、`syncLock`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）、Pulse 原生路径或任何既有冻结测试。

---

## 四、剪映交互对齐说明

- **轻量内联诊断条与低打扰反馈**：对齐剪映工作台内联状态条与单行筛选芯片交互习惯，切换皮肤与语言时原地刷新徽章、筛选芯片与复制回执，不弹阻塞式对话框，触控热区保持 `>= 48×48dp`。
- **自然用户文案**：面向用户的界面标签严格使用自然中文及对应语种文案，不含字面「`剪映式`」。
- **单次全绿不粉饰**：继续保留全部 I-023 诚实边界提示，明确单次测试全绿不能当作间歇启动/恢复 underrun 已修好。

---

## 五、自审清单与回归计划

- [x] 纯规划 1 文件、零 `.dart` 改动，未齐 4/4 前绝不编码。
- [x] 完整保留组 A、组 B 与 2026-12-31 两项商业化总清单。
- [x] 4 份目标源码已核验零 `Color(0x`、零「`剪映式`」残留；8 份既有 I-023 测试零预 M47 静态色字串断言。
- [x] 编码后严格执行纯 RED → GREEN，串行运行 `flutter analyze --no-pub`（6 文件）+ 9 份测试文件（`a44` + `a17`/`a28`/`a19`/`a29`/`a20`/`a30`/`a21`/`a31`）+ `strip_editing_bay_tokens_conformance_20261219_test.dart`。
- [x] 诚实口径：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 六、修改记录

- **R1（2027-01-01，初稿送审）**：
  - 文档：`docs/plans/2027-01-01-slice-a44-audio-i023-4strips-skin-i18n-r1.md`
  - 节次：全篇（第一至六节）
  - 改前：无（基于 `df3e49c3` 新建 Slice A44 纯规划文档）
  - 改后：定义 4 块 I-023 诊断条共 43 处静态色清零 + 5 语种 RTL 收口方案、严格 7 文件边界、T1–T6 TDD 计划、剪映交互对齐与自审清单，提请 4/4 独立只读审查。

## 七、R2 实现与本地验证记录（2027-01-01）

- **修改记录（R2）**：
  - 文档：`docs/plans/2027-01-01-slice-a44-audio-i023-4strips-skin-i18n-r1.md`
  - 节次：第七节（新增 R2 实现与本地验证记录）
  - 改前：纯规划 R1（`70f218b2`），待 4/4 通过后编码。
  - 改后：获 `@啾啾` `@跨端` `@字幕导出` `@美术设计` 4/4 独立审查通过后，严格按纯 RED → GREEN 实现 6 个代码/测试文件并记录本地实跑结果。
- **纯 RED 验证**：先写 `test/audio_i023_4strips_skin_i18n_a44_20270101_test.dart`（T1–T6）未改 `lib/`，`flutter test --no-pub --concurrency=1` 实测 `A44_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T4/T6 真实失败）。
- **GREEN 验证**：
  - `flutter analyze --no-pub` 6 文件 → **`No issues found!`**。
  - 10 份测试文件串行实跑（`--concurrency=1`）→ **`49/49 All tests passed!`**（`a44` `6/6`、`a17` `5/5`、`a28` `5/5`、`a19` `5/5`、`a29` `5/5`、`a20` `5/5`、`a30` `5/5`、`a21` `5/5`、`a31` `5/5`、`strip_editing_bay_tokens_conformance` `3/3`）。
- **严格 7 文件与诚实边界**：4 块 I-023 诊断条最后 **43/43 处**静态 `EditingBayTokens` 颜色清零（含 `statusInfo` 直映 `palette.statusInfo`），5 语种 + 阿拉伯语 RTL + 4 处技术指标 LTR 护栏（`a44-gate/soak/trend/phase-technical-ltr`）全绿，零 `Color(0x`、零弹窗、零时钟/定时器、零「`剪映式`」用户文案、不碰共享 barrel / `syncLock` / `SetAudioTrackState` / `LimiterExportAdmission` / Pulse 原生路径。合入 A43 与本切片后，音频专项线全部 UI 面板与诊断条达成 100% M47 动态皮肤 + 100% 5 语种 RTL 收口。限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
