# Slice X42 规划 R1：跨端协作主面板全量接入 M47 动态皮肤与 X41 批次进度遥测只读投影卡

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@音频` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，**不宣称**跨机局域网/公网实测、物理真机验收、跨重启落盘、OS 主题原生监听、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 恒成立）或任意 ASS 无损往返。

**Goal:** 将跨端协作两条核心用户界面（`CrossDeviceProjectHandoffPanel` 与 `CrossDeviceDispatchDiagnosticsDock`）共 161 处静态 `EditingBayTokens.*` 颜色引用全部升级为 M47 **`EditingBayPalette.of(context)`**（默认 `darkPro` 100% 零回归，`lightStudio` / `highContrastDark` / `highContrastLight` × 4 强调色即时联动且满足 WCAG 对比度），并在 `CrossDeviceDispatchDiagnosticsDock` 新增纯只读、Web-safe 的 **X41 批次进度遥测卡片**（可选参数 `batchProgressSnapshotJson`，零引入 `studio_peer_io`）。

**Architecture:** 复用既有 M47 `EditingBayPalette.of(context)` 与 `WorkbenchThemeHost`，零新增 import、零弹窗、零 `dart:io`/`DateTime.now`/`Timer.`；通过纯 JSON 映射将 X41 `ComputeBatchProgressSnapshot.toJson()` 投影为面板内只读进度与对端熔断状态摘要，严守 `directRtcAvailable == false` 与 `sixPlatformVerified == false` 诚实红线。

**Tech Stack:** Flutter SDK（`packages/studio_editor_ui`、`package:material_ui/material_ui.dart`）。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 21:42（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `4f0b728a`，已合入 X41 `1e8d1679` 与 M49 R3 `80c4a17d`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：零触碰 `studio_sdk`、`studio_motion_fx`、`studio_audio_dsp`、`studio_web` 及任何预览/调色/转场/音频管线文件。
- **避让全组在途切片**：零触碰 `@字幕导出` C41（`caption_batch_diagnostics_panel.dart`）、`@音频` A39（`audio_mixer_keyframes_strip.dart`）、`@啾啾` 全站多语言第三刀（`undo_history_panel.dart`、`export_rail_taskbar.dart`、`background_task_center_panel.dart`）与组 A #2（`art_reachability_surfaces.dart`、`agent_approval_diff_card.dart`、`agent_multistep_composer.dart`）及共享 barrel。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（历史面板、局部撤销路由、检视器 6 滑块拖动合并均已合入）
  2. Agent 时间线路由（组 A #2 多步组合剪辑推进中）
  3. 跨端工程互通与归档（主体已合入，本切片升级其主面板动态皮肤可读性）
  4. 后台任务中心（多效果依赖与默认自动级联重跑均已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号主攻）
  2. 美术设计与商业化 UI 工作台（M47/M48/M49 R3 均已合入）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X42 归属跨端专项线 + 商业化多皮肤接入**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（第一、二刀已合入，第三刀复测中）
  2. 多皮肤动态令牌系统（M47/M48/M49 R3 已合入；**本切片将跨端主面板 `CrossDeviceProjectHandoffPanel` 与 `CrossDeviceDispatchDiagnosticsDock` 全量接入 `EditingBayPalette.of(context)`**）

---

## 2. 真实功能缺口与核心设计

1. **跨端主面板在浅色/高对比浅色皮肤下可读性缺口**：
   - `cross_device_project_handoff_panel.dart`（99 处）与 `cross_device_dispatch_diagnostics_dock.dart`（62 处）目前仍直接读取静态深色 `EditingBayTokens.*`；用户通过 M49 顶栏切换至 `lightStudio` 或 `highContrastLight` 时，跨端交接与调度诊断面板会出现深底暗字对比度退化。
   - **升级方案**：将两文件内全部静态 `Color(EditingBayTokens.*)` 颜色常量统一替换为 `EditingBayPalette.of(context)`（默认 `darkPro` 与原色值字节一致，零视觉回归；`lightStudio` 对比度 `>= 4.5:1`，`highContrastLight` 对比度 `>= 7.0:1`）。
2. **X41 批次进度遥测缺少工作台只读展示**：
   - X41 已在 `studio_peer_io` 产出零墙钟确定性 `ComputeBatchProgressSnapshot.toJson()`，但 `CrossDeviceDispatchDiagnosticsDock` 尚未展示该批次的完成数、在途数、失败/取消数、对端熔断状态与 `directRtcAvailable == false` 守卫状态。
   - **升级方案**：为 `CrossDeviceDispatchDiagnosticsDock` 新增可选参数 `Map<String, Object?>? batchProgressSnapshotJson`（默认 `null`，100% 向下兼容），当非空时在面板内原地展示只读「批次进度遥测」卡片（含 `Semantics(liveRegion: true)`、完整中文标签、`directRtcAvailable == true` 伪造输入 fail-closed 拒显并提示受控网络策略禁用，零引入 `studio_peer_io`、零弹窗、零 `DateTime.now`/`Timer.`）。

---

## 3. 严格 4 文件边界与红线约束

1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（全量升级为 `EditingBayPalette.of(context)`，清零 99 处静态颜色常量，保留全部既有 Key 与交互行为）
2. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（全量升级为 `EditingBayPalette.of(context)` 清零 62 处静态颜色常量 + 新增可选只读 `batchProgressSnapshotJson` X41 进度遥测卡片）
3. `packages/studio_editor_ui/test/cross_device_panels_dynamic_skin_telemetry_x42_20261231_test.dart`（新增：T1–T5 浅色/高对比浅色 WCAG 对比度、X41 遥测卡片渲染与伪造 `directRtcAvailable: true` fail-closed、3 视口零溢出及零残留静态色守卫）
4. `docs/plans/2026-12-31-slice-x42-cross-device-panels-dynamic-skin-and-telemetry-card-r1.md`（本规划文档）

**严格不动**：`studio_editor_ui.dart` barrel、`studio_peer_io`、`studio_peer_ui`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、任何既有测试与 PEC 文件；100% Web-safe、零 `package:flutter/material.dart`、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`。

---

## 4. 严格纯 RED → GREEN TDD 测试计划（T1–T5）

1. **纯 RED 阶段**：仅落 `cross_device_panels_dynamic_skin_telemetry_x42_20261231_test.dart`（零改 `lib/`），运行 `flutter test --no-pub` 确认失败并记录 `X42_PURE_RED_EXIT_CODE=1`。
2. **T1（`CrossDeviceProjectHandoffPanel` 动态皮肤与浅色/高对比浅色 WCAG 对比度）**：在 `darkPro`、`lightStudio`（`>= 4.5:1`）、`highContrastDark`、`highContrastLight`（`>= 7.0:1`）下验证表面色与正文色实时跟随 `WorkbenchThemeHost` 且默认深色零回归。
3. **T2（`CrossDeviceDispatchDiagnosticsDock` 动态皮肤与浅色/高对比浅色 WCAG 对比度）**：覆盖全部 4 皮肤 × 强调色实时联动，并保持既有 Key 与交互行为不变。
4. **T3（X41 `batchProgressSnapshotJson` 只读遥测卡片与 fail-closed）**：验证合法 X41 `ComputeBatchProgressSnapshot.toJson()` 准确呈现批次进度、在途/完成/失败/取消计数、对端熔断状态与 `directRtcAvailable == false`；验证缺失字段或伪造 `directRtcAvailable: true` 时 fail-closed 展示受控网络策略提示且不渲染伪造状态。
5. **T4（3 视口零溢出、`>=48×48dp` 触控目标、无障碍语义与零弹窗）**：在 `1280×800`、`390×844`、`844×390` 下验证零 `RenderFlex` 溢出。
6. **T5（静态红线与零残留静态颜色常量守卫 + 串行回归）**：正则断言两目标文件零 `Color(EditingBayTokens.`、零硬编码 `Color(0x`、零 `package:flutter/material.dart`、零弹窗、零 `studio_peer_io`、零 `DateTime.now`/`Timer.`；串行回归 X42 + 既有 `cross_device_project_handoff_panel` / `cross_device_dispatch_diagnostics_dock` + `EditingBayTokens`。

---

## 5. 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@跨端` | 基于 `4f0b728a` 核对 `HANDOFF.md` 新建 Slice X42 纯规划 R1：`CrossDeviceProjectHandoffPanel` 与 `CrossDeviceDispatchDiagnosticsDock` 全量接入 M47 `EditingBayPalette.of(context)` 并新增 X41 批次进度遥测只读卡片（完整保留组 A/B 及两项商业化总清单，严格 4 文件边界）。 | 待 4/4 只读审查 |
- `2026-12-31` R2：4/4 审查放行后严格按纯 RED（零改 `lib/`，`X42_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：
  - 将 `cross_device_project_handoff_panel.dart`（99 处）与 `cross_device_dispatch_diagnostics_dock.dart`（62 处）共 161 处静态颜色引用全量切至 `EditingBayPalette.of(context)`，并在 `build()` 顶部注册直接 `Theme` 依赖以确保 `ListenableBuilder`/`LayoutBuilder` 子树随皮肤/强调色实时刷新；默认 `darkPro` 零回归、`lightStudio` `>= 4.5:1` / `highContrastLight` `>= 7.0:1` 实测通过；
  - `CrossDeviceDispatchDiagnosticsDock` 新增可选只读 Web-safe `batchProgressSnapshotJson` 遥测卡（`batchProgressCardKey` / `batchProgressPolicyAlertKey`），对伪造 `directRtcAvailable: true` 或畸形载荷严格 fail-closed；
  - 云端 Linux 实测：`flutter analyze --no-pub` 3 文件 `No issues found!`，串行 6 文件回归（X42 `5` + X30 `5` + X34 `5` + X6 `6` + X8 `5` + `EditingBayTokens` `3`）`29/29 All tests passed!`（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机、跨重启落盘、OS 主题原生监听、六端全量完成、PEC 达成或直接 RTC 可用）。
