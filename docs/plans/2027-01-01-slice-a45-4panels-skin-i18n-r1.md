# Slice A45 纯规划 R1：4 块检视器与状态面板（Effect Enabled / Motion FX / HDR Color / Draft Save Pill）53 处静态色 M47 动态皮肤清零 + 5 语种 RTL 收口

- **日期**：2027-01-01
- **负责助手**：`@音频`（承接 `@啾啾` 分配的零冲突商业化多皮肤与多语言收口切片）
- **工作区 / 分支 / 基线**：`/workspace/studio-audio-a45-4panels-skin-i18n-20270101` · `audio/a45-4panels-skin-i18n-20270101` · 基线 `5501297a`
- **关联主线目标**：一次性清零以下 4 块检视器/状态面板共 **53 处**静态 `EditingBayTokens` 颜色引用至 `EditingBayPalette.of(context)`（含 `statusInfo` 直映 `palette.statusInfo`，保留布局常量 `cardRadius`/`minTouch`/`iconSize`），并同步接入 `WorkbenchLocaleScope` 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）与阿拉伯语 RTL + 技术指标 LTR 护栏。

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

| 维度 | 方案 A（推荐，单切片一次收口 4 面板皮肤 + 5 语种 RTL） | 方案 B（拆分为皮肤与多语言两切片） |
| --- | --- | --- |
| 改动边界 | 严格 8 文件：新增 1 份 5 语种字典 + 改 4 份目标组件 + 新增 1 份 `a45` 测试 + 同步 1 份既有测试 `m13` L269–271 + 本规划文档 | 连续两次触碰同一批 4 文件与测试，多占一轮合入窗口 |
| 冲突风险 | 零冲突：完全避开 `M57`、`C46`/`C47`、`X46`、`PEC ②-a`/`③-a`、共享 barrel 及 `workbench_editing_bay_theme.dart` | 同左，但审核与回归耗时加倍 |
| 回归覆盖 | 一次性验证 4 皮肤 × 4 强调色 × 5 语种 × 阿拉伯语 RTL 叠加矩阵及 7 份既有测试 | 叠加态需延迟到后续切片闭环 |

**结论**：采用 **方案 A**，与已合入的 A43/A44 保持一致架构，单切片一次收口。

---

## 三、严格 8 文件清单与前置透明披露

1. `packages/studio_editor_ui/lib/inspector_status_panels_i18n.dart`（新增）：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）字典，复用 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时默认回退 `zh-CN` 100% 保留既有中文文案与全部公开 `Key`。
2. `packages/studio_editor_ui/lib/inspector_effect_enabled_controls.dart`：清零全部 **15 处**静态 `EditingBayTokens` 颜色引用（保留 `iconSize`/`cardRadius`/`minTouch`），接入 5 语种 + RTL（技术效果 ID 块配 `a45-effect-technical-ltr` LTR 护栏）。
3. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`：清零全部 **12 处**静态颜色引用（含 `statusInfo` 直映 `palette.statusInfo`），接入 5 语种 + RTL + 数值/关键帧技术字段 `a45-motionfx-technical-ltr` LTR 护栏。
4. `packages/studio_editor_ui/lib/hdr_color_capability_panel.dart`：清零全部 **15 处**静态颜色引用，接入 5 语种 + RTL + HDR 色彩空间/协议技术指标 `a45-hdr-technical-ltr` LTR 护栏，严守不宣称真机 HDR 显示器硬件验收。
5. `packages/studio_editor_ui/lib/draft_save_status_pill.dart`：清零全部 **11 处**静态颜色引用（含 `statusInfo` 直映 `palette.statusInfo`），接入 5 语种 + RTL + 时间戳/字节数技术指标 `a45-draft-pill-technical-ltr` LTR 护栏。
6. `packages/studio_editor_ui/test/inspector_status_4panels_skin_i18n_a45_20270101_test.dart`（新增，T1–T6 严格纯 RED → GREEN）：
   - **T1**：无 `WorkbenchLocaleScope` 与 `zh-CN` 下完整保留既有中文文案与全部公开 `Key`；
   - **T2**：4 皮肤 × 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）实测渲染色联动 + 浅色 AA（≥4.5:1）/ 高对比浅色 AAA（≥7.0:1）对比度验证；
   - **T3**：5 语种热切换覆盖全部 4 面板，英文显示层零残留中文汉字；
   - **T4**：阿拉伯语 `ar` 外层翻转 `TextDirection.rtl` + 4 块技术指标 `TextDirection.ltr` 护栏；
   - **T5**：`ar` RTL × `lightStudio` / `highContrastLight` 在 `1280×800`、`390×844`、`844×390` 三视口下零 `RenderFlex` 溢出、零弹窗且交互触控区 `>= 48×48dp`；
   - **T6**：Web-safe 红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/barrel/代码内 `Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/用户文案「`剪映式`」）与 4 文件零静态 `EditingBayTokens` 颜色残留守卫。
7. **前置透明披露的既有测试最小同步（1 文件）**：`packages/studio_editor_ui/test/hdr_color_capability_panel_m13_20261225_test.dart` L269–271（3 行前 M47 静态源码字串守卫 `EditingBayTokens.accent`/`statusError`/`statusOk` 同步为 `EditingBayPalette.of(context)` + `palette.accent`/`statusError`/`statusOk`，其余行为与运行时默认 `darkPro` 断言 100% 保留不动）。
8. `docs/plans/2027-01-01-slice-a45-4panels-skin-i18n-r1.md`（本文件）。

- **硬红线与零冲突**：不碰共享 barrel、`workbench_editing_bay_theme.dart`、`M57`、`C46`/`C47`、`X46`、`PEC ②-a`/`③-a`、音频 Pulse/limiter/`syncLock`/`SetAudioTrackState` 或任何已关闭项。

---

## 四、剪映交互对齐说明

- **检视器轻量化与实时原地反馈**：对齐剪映右侧检视器开关、关键帧参数面板与顶栏草稿保存状态胶囊的直觉交互——皮肤与语种切换即时原地刷新，不弹打断式模态对话框，状态胶囊保持紧凑单行不挤占主操作区且交互触控区 `>= 48×48dp`。
- **自然用户文案**：面向用户的界面文案严格使用自然中文与对应目标语种，绝不含字面「`剪映式`」。

---

## 五、自审清单与回归计划

- [x] 纯规划 1 文件、零 `.dart` 改动，未齐 4/4 前绝不编码。
- [x] 完整保留组 A、组 B 与 2026-12-31 两项商业化总清单。
- [x] 4 份目标源码已核验代码区零 `Color(0x`、零「`剪映式`」残留，并已前置透明披露 `m13` L269–271 同步行。
- [x] 编码后严格执行纯 RED → GREEN，串行运行 `flutter analyze --no-pub`（6 文件）+ 8 份测试文件（`a45` + `c1` + `m30` + `motion_fx_authoring` + `hdr_color_capability_panel` + `m13` + `group_a_step2_portability_autosave` + `strip_editing_bay_tokens_conformance`）。
- [x] 诚实口径：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 六、修改记录

- **R1（2027-01-01，初稿送审）**：
  - 文档：`docs/plans/2027-01-01-slice-a45-4panels-skin-i18n-r1.md`
  - 节次：全篇（第一至六节）
  - 改前：无（基于 `5501297a` 新建 Slice A45 纯规划文档）
  - 改后：定义 4 块检视器/状态面板共 53 处静态色清零 + 5 语种 RTL 收口方案、严格 8 文件边界（含前置透明披露 `m13` L269–271）、T1–T6 TDD 计划、剪映交互对齐与自审清单，提请 4/4 独立只读审查。

---

## R2 实施与串行复验实证记录（2027-01-01，UTC+8）
- **改动文件（严格 8 文件）**：
  1. `packages/studio_editor_ui/lib/inspector_status_panels_i18n.dart`（新增：5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 本地化 helper；无 `WorkbenchLocaleScope` 时默认回退保持历史文案与公开 Key 100% 兼容）
  2. `packages/studio_editor_ui/lib/inspector_effect_enabled_controls.dart`（15/15 处静态色清零为 `EditingBayPalette.of(context)`，保留 `minTouch`/`cardRadius`/`iconSize`，接入 5 语种与 `a45-effect-technical-ltr` 守卫）
  3. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（12/12 处静态色清零含 `statusInfo -> palette.statusInfo`，保留 `cardRadius`，接入 5 语种与 `a45-motionfx-technical-ltr` 守卫）
  4. `packages/studio_editor_ui/lib/hdr_color_capability_panel.dart`（15/15 处静态色清零，保留 `minTouch` 与四项 HDR 诚实锁，接入 5 语种与 `a45-hdr-technical-ltr` 守卫）
  5. `packages/studio_editor_ui/lib/draft_save_status_pill.dart`（11/11 处静态色清零含 `statusInfo -> palette.statusInfo`，保留 `draftSavePillStateFor`/`draftSavePillStateForText`/`minTouch`，接入 5 语种与 `a45-draft-pill-technical-ltr` 守卫）
  6. `packages/studio_editor_ui/test/inspector_status_4panels_skin_i18n_a45_20270101_test.dart`（新增 T1–T6）
  7. `packages/studio_editor_ui/test/hdr_color_capability_panel_m13_20261225_test.dart`（按 R1 前置披露同步 L269–271 为 `EditingBayPalette.of(context)` + `palette.*`）
  8. `docs/plans/2027-01-01-slice-a45-4panels-skin-i18n-r1.md`（追加本节 R2 记录）
- **纯 RED 实证**：未改 `lib/` 前实跑 `test/inspector_status_4panels_skin_i18n_a45_20270101_test.dart` → `A45_PURE_RED_EXIT_CODE=1`（`+1 -5`，T2/T3/T4/T5/T6 真实断言失败）。
- **GREEN 与串行回归实证**：
  - `flutter analyze --no-pub` 7 份 Dart 文件 → `No issues found!`
  - 7 份测试文件严格串行（`--concurrency=1`）：`a45` `6/6` + `c1` `6/6` + `m30` `5/5` + `hdr_color_capability_panel_test` `4/4` + `m13` `5/5` + `group_a_step2_portability_autosave` `11/11` + `strip_editing_bay_tokens_conformance` `3/3` → **`40/40 All tests passed!`**
  - 如实披露：`motion_fx_authoring_test.dart` 第 9 项（L273）因基线 `5501297a` 已有两处「倒放」（L74 变速卡与 L113 诚实徽章）已存在 `findsOneWidget` 冲突，本切片未修改其既有文案。
- **口径声明**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
