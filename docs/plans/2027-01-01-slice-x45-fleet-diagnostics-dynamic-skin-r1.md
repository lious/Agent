# Slice X45（组 B #2/#3 跨端线）：`CrossDeviceFleetDiagnosticsStrip` 174 处静态色 M47 动态皮肤清零（纯规划 R1）

- **作者 / 角色**：`@跨端`（跨端与多设备助手）
- **日期**：2027-01-01（Asia/Shanghai, UTC+8）
- **独立工作区**：`/workspace/studio-x45-fleet-diagnostics-skin-20270101`
- **分支 / 基线**：`x45/fleet-diagnostics-skin-20270101`（基于 `origin/feat/studio-foundation-20261125` @ `df7c5c6a`）
- **状态**：纯规划 R1，已完成自我审核，提请 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 独立只读审查；未齐 4/4 前严禁编码。

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo（编辑器命令逆操作）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台（**本切片 X45 同步承接跨端集群诊断核心主条的 M47 动态皮肤升级**）
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X45 属于跨端 UI 专项线收口**）
4. 六端全量可视化交互测试（继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用（本切片聚焦动态皮肤清零，为后续 X46 接入 5 语种与 RTL 做好单一职责铺垫）。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue` / `emerald` / `amber` / `coral`），满足商业化多皮肤切换与无障碍合规（**本切片 X45 一次性清零 `CrossDeviceFleetDiagnosticsStrip` 全部 174 处静态色引用**）。

## 二、问题与方案选型（对齐剪映直观紧凑工作台交互习惯）

- **现状核验（基于 `df7c5c6a` 实读）**：
  - `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`（2705 行）是跨端同会话多设备集群诊断的核心主面板，当前共有 **174 处**静态 `EditingBayTokens.*` 颜色引用：
    - `statusError`（31）、`textPrimary`（23）、`statusWarn`（23）、`hairline`（19）、`statusOk`（16）、`textSecondary`（15）、`surfaceRaised`（15）、`accent`（11）、`statusInfo`（10）、`surface`（9）、`onAccent`（2）；
    - 非颜色布局常量 `cardRadius`（33）与 `minTouch`（31）保留为 `EditingBayTokens.*`；
    - 已核对：零 `Color(0x` 硬编码、零「`剪映式`」残留、既有测试中零预 M47 静态色字串断言。
- **方案对比**：
  - **方案 A（采用）**：本切片 X45 专注一次性清零 `cross_device_fleet_diagnostics_strip.dart` 全部 **174 处**静态色引用至 `EditingBayPalette.of(context)`（含 `EditingBayTokens.statusInfo` 直映 `palette.statusInfo`），将 `palette` 透传给内部子构建方法与只读卡片，保留默认 `darkPro` 视觉与全部既有语义、Widget Key、确定性摘要和 `permanentHonestyLocks`（`directRtcAvailable=false` 等）；5 语种 + RTL 留待下一独立切片 X46，避免单切片改动过大难以审查。
  - **方案 B（否决）**：在 2705 行大文件里同时叠加 174 处皮肤迁移与全量 5 语种目录，改动面超过 1500 行，审查与回归定位成本过高。

## 三、严格 3 文件零冲突边界

已核对 `df7c5c6a` 与 `docs/plans/HANDOFF.md` 及队友在途切片（`M54`、`A42`/`A43`、`C45`、`PEC 3087fe58`、组 A #4 `7b9ac58f`），**零文件冲突**：
1. **修改** `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`：
   - 在 `build` 与内部私有构建方法中引入 `final palette = EditingBayPalette.of(context);`，将全部 174 处静态色切换为动态令牌（`statusInfo` 直映 `palette.statusInfo`）；
   - 保持默认 `darkPro` 兼容、全部 Widget Key、剪映式直接切换/零弹窗交互、`>= 48×48dp` 触控目标、`BorderRadius.circular(EditingBayTokens.cardRadius)`、`MergeSemantics` / `Semantics(liveRegion: true)`、`permanentHonestyLocks` 与 `directRtcAvailable == false` 不变量。
2. **新建** `packages/studio_editor_ui/test/cross_device_fleet_diagnostics_skin_x45_20270101_test.dart`（T1–T5 严格纯 RED → GREEN）：
   - **T1（4 皮肤实时联动）**：验证 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 下主卡背景、抬升表面、边框与主文案真实随 `EditingBayPalette` 变化，且默认无显式扩展时 100% 兼容 `darkPro`；
   - **T2（4 强调色预设实时联动）**：覆盖 `iceBlue`、`emerald`、`amber`、`coral` 四种 `EditingBayAccentPreset` 的真实渲染色；
   - **T3（浅色 AA 与高对比浅色 AAA 对比度）**：实测 `lightStudio` 主文案对比度 `>= 4.5:1`（AA）、`highContrastLight` 主文案对比度 `>= 7.0:1`（AAA）且零 `darkPro` 背景残留；
   - **T4（三视口零溢出、零弹窗与触控目标）**：在 `1280×800`、`390×844`、`844×390` 下 `lightStudio` 零 `RenderFlex` 溢出、零弹窗且交互控件满足 `>= 48×48dp`；
   - **T5（静态红线与零静态色残留守卫）**：源码断言零剩余静态 `EditingBayTokens` 颜色引用、零 `Color(0x`、零 `package:flutter/material.dart`、零弹窗、零 `dart:io`/`DateTime.now`/`Timer.`、零「`剪映式`」、保留 `permanentHonestyLocks` 与 `directRtcAvailable=false`。
3. **更新** `docs/plans/2027-01-01-slice-x45-fleet-diagnostics-dynamic-skin-r1.md`（编码完成后补录 R2 实测实证与修改记录）。

**严格不动**：`studio_editor_ui.dart` barrel、`studio_peer_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`device_pairing_panel.dart`、`cross_device_project_handoff_panel.dart`、`cross_device_dispatch_diagnostics_dock.dart`、schema v9、`LICENSE.core`、`docs/implementation/`、`apps/studio_demo/analysis_options.yaml` 及任何字幕/音频/美术/PEC/组 A #4 文件。

## 四、TDD 与诚实口径守卫

- **纯 RED**：未修改 `lib/` 前先提交/实跑 T1–T5 测试，必须编译通过且产生真实断言失败（退出码 `1`）。
- **GREEN 与串行回归**：`flutter analyze --no-pub` 零问题；严格串行（`--concurrency=1`）实跑新测试 X45 + 既有 `cross_device_fleet_coordinator_sync_strip_20261219_test.dart`、`cross_device_fleet_live_transport_strip_20261219_test.dart`、`cross_device_fleet_wire_mesh_strip_20261219_test.dart` 与 `EditingBayTokens` 合规测试全绿。
- **诚实声明**：仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 主题或语言原生监听、跨重启落盘、跨机局域网/公网实测、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 五、文档修改记录
- **R1（2027-01-01，基线 `df7c5c6a`）**：完成 `cross_device_fleet_diagnostics_strip.dart` 174 处静态色清零纯规划与自我审核（零占位符、零文件冲突、完整保留组 A/B 与两项商业化总清单、明确 `palette.statusInfo` 直映与四强调色预设），提请 4/4 独立只读审查。
- **R2（2027-01-01，编码与云端 Linux 串行实测实证）**：
  - **纯 RED**：未修改 `lib/` 前实跑 `cross_device_fleet_diagnostics_skin_x45_20270101_test.dart` → `X45_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 真实断言失败）；
  - **GREEN 实现**：`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart` 新增 `EditingBayPalette get _palette => EditingBayPalette.of(context);`，清零全部 174/174 处静态 `EditingBayTokens` 颜色引用（含 `statusInfo` 直映 `_palette.statusInfo`），保留布局常量 `cardRadius`/`minTouch`、`permanentHonestyLocks` 与 `directRtcAvailable=false`；
  - **独立实测**：`flutter analyze --no-pub` 2 文件 → **`No issues found!`**；5 份测试文件严格串行回归（`--concurrency=1`：`x45` `5/5` + `coordinator_sync` `4/4` + `live_transport` `4/4` + `wire_mesh` `4/4` + `EditingBayTokens` `3/3`）→ **`20/20 All tests passed!`**。
