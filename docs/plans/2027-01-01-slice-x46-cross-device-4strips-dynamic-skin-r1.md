# Slice X46（组 B #2/#3 跨端线）：4 块跨端调度诊断条（隔离 / 租约看门狗 / 任务分片 / 会话审计包）45 处静态色 M47 动态皮肤清零（纯规划 R1）

- **作者 / 角色**：`@跨端`（跨端与多设备助手）
- **日期**：2027-01-01（Asia/Shanghai, UTC+8）
- **独立工作区**：`/workspace/studio-x46-4strips-dynamic-skin-20270101`
- **分支 / 基线**：`x46/cross-device-4strips-dynamic-skin-20270101`（基于 `origin/feat/studio-foundation-20261125` @ `dfb045ce`）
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
2. 美术设计与商业化 UI 工作台（**本切片 X46 推进 4 块跨端同会话调度诊断条的 M47 动态皮肤升级**）
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X46 属于跨端 UI 专项线收口**）
4. 六端全量可视化交互测试（继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue` / `emerald` / `amber` / `coral`），满足商业化多皮肤切换与无障碍合规（**本切片 X46 清零 4 块跨端诊断条全部 45 处静态色引用**）。

## 二、基线审计与方案选型（对齐剪映直观紧凑工作台交互习惯）

- **基线核验（`dfb045ce` 实读）**：
  - 4 份跨端调度诊断条均以文件顶部静态颜色常量绑定 `EditingBayTokens.*`，合计 **45 处**静态色引用，且均零 `Color(0x` 硬编码、零「`剪映式`」残留、既有 10 份测试零预 M47 静态源码字串断言：
    1. `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart`（11 处静态色）
    2. `packages/studio_editor_ui/lib/cross_device_lease_watchdog_strip.dart`（11 处静态色）
    3. `packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart`（12 处静态色，含 `statusInfo` 直映 `palette.statusInfo`）
    4. `packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`（11 处静态色）
  - 布局常量 `EditingBayTokens.cardRadius` 与 `EditingBayTokens.minTouch` 保持不变。
- **方案对比**：
  - **方案 A（采用）**：一次性在 4 份跨端诊断条内将静态色常量替换为 `EditingBayPalette.of(context)` 动态读取（含 `statusInfo` 直映 `palette.statusInfo`），保留默认 `darkPro` 100% 兼容、全部 Widget Key、内联零弹窗折叠交互、`>= 48×48dp` 触控热区、`permanentHonestyLocks` 与 `directRtcAvailable == false` 不变量。
  - **方案 B（否决）**：拆成 4 个单文件切片，合入与审查窗口开销放大 4 倍且收益不如 4 面板联合验收。

## 三、严格 6 文件零冲突边界

已核对 `dfb045ce` 与 `docs/plans/HANDOFF.md` 及队友在途切片（`X45 3c8c89aa`、`M55`/`M56`、`A44`、`C45`/`C46`、`PEC ②-a`/`PEC ③`、组 A #4 `2152c6e9`），**零文件冲突**：
1. `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart`（11 处静态色清零）
2. `packages/studio_editor_ui/lib/cross_device_lease_watchdog_strip.dart`（11 处静态色清零）
3. `packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart`（12 处静态色清零，含 `palette.statusInfo` 直映）
4. `packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`（11 处静态色清零）
5. `packages/studio_editor_ui/test/cross_device_4strips_dynamic_skin_x46_20270101_test.dart`（新建，T1–T5 严格纯 RED → GREEN）：
   - **T1（4 皮肤实时联动）**：验证 4 块诊断条在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 下动态渲染 `surface`/`surfaceRaised`/`textPrimary`/`textSecondary`，且默认无显式扩展时 100% 兼容 `darkPro`；
   - **T2（4 强调色预设实时联动）**：覆盖 `iceBlue`、`emerald`、`amber`、`coral` 四种 `EditingBayAccentPreset` 的真实渲染色；
   - **T3（浅色 AA 与高对比浅色 AAA 对比度）**：实测 `lightStudio >= 4.5:1`（AA）、`highContrastLight >= 7.0:1`（AAA）且零 `darkPro` 背景残留；
   - **T4（三视口零溢出、零弹窗与触控目标）**：`1280×800`、`390×844`、`844×390` 下 `lightStudio` 零 `RenderFlex` 溢出、零弹窗且交互控件 `>= 48×48dp`；
   - **T5（静态红线与 4 文件零静态色残留守卫）**：源码断言 4 文件零剩余静态 `EditingBayTokens` 颜色引用、零 `Color(0x`、零 `package:flutter/material.dart`、零弹窗、零 `dart:io`/`DateTime.now`/`Timer.`、零「`剪映式`」、保留 `directRtcAvailable=false` 诚实边界。
6. `docs/plans/2027-01-01-slice-x46-cross-device-4strips-dynamic-skin-r1.md`（编码完成后补录 R2 实测实证与修改记录）。

**严格不动**：`studio_editor_ui.dart` barrel、`studio_peer_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`cross_device_fleet_diagnostics_strip.dart`（X45）、schema v9、`LICENSE.core`、`docs/implementation/`、`apps/studio_demo/analysis_options.yaml` 及任何字幕/音频/美术/PEC/组 A #4 文件。

## 四、TDD 与诚实口径守卫

- **纯 RED → GREEN**：先提交/实跑 T1–T5 纯 RED（未改 `lib/` 前编译通过且真实断言失败），再实现 4 文件并严格串行（`--concurrency=1`）回归 X46 + X22/X23/X24/X27 + `EditingBayTokens` 合规测试全绿。
- **诚实声明**：仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 主题或语言原生监听、跨重启落盘、跨机局域网/公网实测、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 五、文档修改记录
- **R1（2027-01-01，基线 `dfb045ce`）**：完成 4 块跨端调度诊断条（隔离 / 租约看门狗 / 任务分片 / 会话审计包）共 45 处静态色 M47 动态皮肤清零纯规划与自我审核，完整保留组 A/B 与两项商业化总清单，零文件冲突，提请 4/4 独立只读审查。
- **R2（2027-01-01，编码与云端 Linux 串行实测实证）**：
  - **纯 RED**：未修改 `lib/` 前实跑 `cross_device_4strips_dynamic_skin_x46_20270101_test.dart` → `X46_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 真实断言失败）；
  - **GREEN 实现**：4 份跨端调度诊断条（`cross_device_peer_quarantine_strip.dart` 11 处、`cross_device_lease_watchdog_strip.dart` 11 处、`cross_device_workload_partition_strip.dart` 12 处含 `statusInfo` 直映 `_palette.statusInfo`、`cross_device_session_audit_bundle_strip.dart` 11 处）全部升级为 `EditingBayPalette.of(context)` 动态读取，清零 45/45 静态色引用，零改动任何既有测试或共享 barrel；
  - **独立实测**：`flutter analyze --no-pub` 5 文件 → **`No issues found!`**；6 份测试文件严格串行回归（`--concurrency=1`：`x46` `5/5` + `x24` `5/5` + `x23` `5/5` + `x22` `5/5` + `x27` `5/5` + `EditingBayTokens` `3/3`）→ **`28/28 All tests passed!`**。
