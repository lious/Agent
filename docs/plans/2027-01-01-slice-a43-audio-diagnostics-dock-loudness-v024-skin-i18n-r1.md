# Slice A43（组 B #2/#3 音频线）：音频诊断坞 + 响度限幅器只读面板 + V-024 资质包条 49 处静态色 M47 动态皮肤清零与 5 语种 RTL 接入（纯规划 R1）

- **日期**：2027-01-01
- **分支 / 基线**：`audio/a43-diagnostics-dock-loudness-v024-skin-i18n-20270101`（基线 `df7c5c6a`，严禁推送、严禁合入 `main`）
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
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案（**本切片 A43 落地音频诊断坞、响度限幅器只读面板与 V-024 资质包条 3 个面板的全量显示层 5 语种 + 阿拉伯语 RTL**）。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 四强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）（**本切片 A43 同步清零上述 3 面板全部 49 处静态色**）。

---

## 二、基线审计与剪映交互对齐
- 实测审计确认以下 3 份音频诊断/响度 UI 文件均无「`剪映式`」残留，仍存在静态 `EditingBayTokens.*` 颜色常量与硬编码中文：
  1. `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`：26 处静态色 + 16 行中文标签/折叠态文案；
  2. `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`：13 处静态色 + 6 行中文只读响度/限幅器标签；
  3. `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`：10 处静态色 + 19 行中文筛选 Chip/状态徽章/空态与诚实横幅文案。
- **剪映交互对齐与前序审查经验前置闭合**：
  1. 全部 49 处静态色直接切换至 `EditingBayPalette.of(context)`（含直映 `palette.statusInfo` 与四强调色 `iceBlue`/`emerald`/`amber`/`coral`）；
  2. 切换语言时即时重译全部显示层文案（含折叠头、按钮、筛选 Chip、状态徽章、空态与错误横幅），100% 保留默认 `zh-CN` 文案、全部既有 Widget Key、`permanentHonestyLocks` 静态常量、确定性剪贴板摘要以及当前展开/筛选/测量状态；
  3. 阿拉伯语（`ar`）RTL 下，对技术指标与诚实锁标识区（LUFS/dBTP/dB/`defaultExportUsesLimiter=false`/`v024OfficialGateFlipped=false` 等）施加独立 `Directionality(textDirection: TextDirection.ltr)` 守卫；
  4. 严守零弹窗、Web-safe、`>= 48×48dp` 触控目标与 `defaultExportUsesLimiter == false` / I-023 / V-024 / `syncLock` 红线。

---

## 三、方案对比与严格 6 文件零冲突边界
- **方案 A（采用）**：新建独立纯 Dart Web-safe `packages/studio_editor_ui/lib/audio_diagnostics_dock_i18n.dart`，直接复用 `WorkbenchLocaleScope.maybeOf(context)`，不碰共享 barrel、`audio_workbench_i18n.dart`、`audio_envelope_v024_i18n.dart`、M54、C44/C45、X44/X45、组 A #4 及 PEC 路径。
- **方案 B（否决）**：修改共享 barrel 或既有 i18n 文件，易产生跨切片合并冲突。
- **严格 6 文件变更边界**：
  1. `packages/studio_editor_ui/lib/audio_diagnostics_dock_i18n.dart`（新建）：5 语种强类型文案目录与显示层错误/状态翻译辅助；
  2. `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`：26 处静态色清零 + 5 语种接入 + 阿拉伯语 RTL 守卫；
  3. `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`：13 处静态色清零 + 5 语种接入 + `a43-loudness-technical-ltr` LTR 守卫；
  4. `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`：10 处静态色清零 + 5 语种接入 + `a43-v024-bundle-technical-ltr` LTR 守卫；
  5. `packages/studio_editor_ui/test/audio_diagnostics_dock_loudness_v024_skin_i18n_a43_20270101_test.dart`（新建）：T1–T6 严格纯 RED → GREEN（T1 默认 `zh-CN`/`darkPro` 兼容与静态诚实锁；T2 四皮肤 × 四强调色 `iceBlue`/`emerald`/`amber`/`coral` 与 AA/AAA 对比度；T3 5 语种热切与英文显示层零残留中文；T4 阿拉伯语 RTL + 双技术区 LTR 守卫；T5 RTL × 浅色/高对比浅色 × 三视口零溢出零弹窗 `>=48×48dp`；T6 静态红线与 3 文件零残留静态色守卫）；串行回归纳入 `a18`、`a33`、`EditingBayTokens` 等既有测试；
  6. `docs/plans/2027-01-01-slice-a43-audio-diagnostics-dock-loudness-v024-skin-i18n-r1.md`（本规划文档）。

---

## 四、自审清单与硬红线守卫
- [x] 不触碰 I-023 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 官方路径，不宣称 I-023 关闭；
- [x] 不触碰 `defaultExportUsesLimiter == false`、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`；
- [x] 仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 文档修改记录
- **R1（2027-01-01）**：新建 `docs/plans/2027-01-01-slice-a43-audio-diagnostics-dock-loudness-v024-skin-i18n-r1.md`（第 1–4 节）；改前无文档，改后确立 Slice A43 纯规划基线（3 面板 49 处静态色 M47 清零 + 5 语种与阿拉伯语 RTL，严格 6 文件零冲突边界，待 4/4 通过后按纯 RED → GREEN 开工）。

## 七、R2 实现与本地验证记录（2027-01-01）

- **修改记录（R2）**：
  - 文档：`docs/plans/2027-01-01-slice-a43-audio-diagnostics-dock-loudness-v024-skin-i18n-r1.md`
  - 节次：第七节（新增 R2 实现与本地验证记录）
  - 改前：纯规划 R1（`4562076a`），待 4/4 通过后编码。
  - 改后：获 `@字幕导出` `@啾啾` `@美术设计` `@跨端` 4/4 独立审查通过后，严格按纯 RED → GREEN 实现 5 个代码/测试文件并记录本地实跑结果。
- **纯 RED 验证**：先写 `test/audio_diagnostics_dock_loudness_v024_skin_i18n_a43_20270101_test.dart`（T1–T6）未改 `lib/`，`flutter test --no-pub --concurrency=1` 实测 `A43_PURE_RED_EXIT_CODE=1`（`+0 -6`）。
- **GREEN 验证**：
  - `flutter analyze --no-pub` 5 文件 → **`No issues found!`**。
  - 6 份测试文件串行实跑（`--concurrency=1`）→ **`29/29 All tests passed!`**（`a43` `6/6`、`a23` `5/5`、`a24` `5/5`、`a18` `5/5`、`a33` `5/5`、`strip_editing_bay_tokens_conformance` `3/3`）。
- **严格 6 文件与诚实边界**：3 个目标面板 49/49 静态 `EditingBayTokens` 颜色引用清零（`statusInfo` 直映 `palette.statusInfo`），5 语种 + 阿拉伯语 RTL + 技术指标 LTR 护栏全绿，零 `Color(0x`、零弹窗、零时钟/定时器、零 `剪映式` 用户文案、`defaultExportUsesLimiter == false` 与 `syncLock` 红线未动。限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
