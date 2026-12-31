# Slice X43：跨端协作双主面板全量接入商业化 5 语种与阿拉伯语 RTL 布局守卫（纯规划 R1）

**Goal:** 紧接 Slice X42（`d9292726` → `d04f6a26`）将跨端协作双主面板全量接入 M47 动态皮肤与 X41 批次进度遥测卡之后，补齐两块面板的商业化 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）实时切换与阿拉伯语 RTL 布局及技术字段 LTR 守卫，使全站语言切换无缝覆盖跨端协同工作流。

**Architecture:**
- 新建独立纯 Dart 强类型 5 语种文案目录 `packages/studio_editor_ui/lib/cross_device_panels_i18n.dart`，直接复用既有 `workbench_locale.dart` 中的 `WorkbenchLocaleScope.maybeOf(context)` / `WorkbenchLocaleStore.shared`（不触碰共享 `studio_i18n_a11y.dart` 或 `studio_editor_ui.dart` barrel，零文件冲突）。
- 在 `CrossDeviceProjectHandoffPanel`（49 处非注释中文）与 `CrossDeviceDispatchDiagnosticsDock`（32 处非注释中文，含 X41 批次进度遥测卡与伪造 `directRtcAvailable: true` 告警）接入 `CrossDevicePanelsStrings.of(context)`；默认 `zh-CN`（及无 `WorkbenchLocaleScope` 独立挂载）与既有中文文案和全部 Widget Key 100% 兼容。
- 阿拉伯语 RTL 模式下自动切换面板界面排版方向，并对工程 ID、节点 ID、批次操作 ID（`batchOperationId`）、SHA-256、证据 JSON 预览、角色/状态代码与 `directRtcAvailable == false` 技术标识统一加 `Directionality(textDirection: TextDirection.ltr)` 守卫，防止双向文本错序。
- 100% 保留 X42 M47 动态皮肤零残留静态色守卫、`directRtcAvailable == false` 诚实策略锁、Web-safe（零 `dart:io`/`dart:ffi`/`dart:html`/`studio_peer_io`）、零弹窗、`>= 48×48dp` 触控目标、零 `DateTime.now`/`Timer.` 与中文自然交互文案（对齐剪映跨设备协同交互习惯，界面文案不含「剪映式」）。

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化总清单，互不替代）

- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo
  2. Agent 时间线路由（组 A #2 多步组合剪辑已合入 `acfbe329`）
  3. 跨端工程互通与归档（**本切片 X43 归属跨端协同面板多语言与 RTL 商业化收口**）
  4. 后台任务中心
  5. 全量测试（继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致 PEC（另一账号独立推进，我方零触碰）
  2. 美术设计与商业化 UI 工作台
  3. 音频/字幕/跨端三条专项线收口（**本切片 X43 归属跨端专项线**）
  4. 六端全量可视化交互测试（继续暂停）
- **2026-12-31 新增两项商业化总清单（与组 A / 组 B 并列完整保留）**：
  1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用（**本切片 X43 负责跨端双主面板 5 语种 + RTL + 技术字段 LTR 守卫**）。
  2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（X42 已完成双面板全量接入，本切片 100% 保留零回归）。

---

## 二、防撞车与严格 5 文件边界

已拉取最新 `origin/feat/studio-foundation-20261125`（基线 `ffd47ca7`，含已合入的 X42 `d9292726` 与 M50 `6d31d9a3`）并核对 `docs/plans/HANDOFF.md`，与 `@美术设计` M51（4 个管线/媒资面板）、`@字幕导出` C42（`caption_batch_*`）、`@音频` A40（3 个音频面板）、`@啾啾` 全站多语言第四刀（`prefab_shell_wiring.dart` / `preset_thumbnail_preview_grid.dart` / `mounted_cast_panel.dart` / `studio_i18n_a11y.dart`）及另一账号 PEC（`studio_sdk` / `apps/studio_web`）**零文件重叠**：

1. **新建** `packages/studio_editor_ui/lib/cross_device_panels_i18n.dart`：纯 Dart 强类型 5 语种目录，复用 `WorkbenchLocaleScope.maybeOf(context)`。
2. **修改** `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`：全量接入 5 语种 + RTL 技术字段 LTR 守卫，零破坏既有 Widget Key 与 M47 动态皮肤。
3. **修改** `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`：全量接入 5 语种（含 X41 批次遥测卡与 fail-closed 告警）+ RTL 技术字段 LTR 守卫，零破坏既有 Widget Key 与 M47 动态皮肤。
4. **新建** `packages/studio_editor_ui/test/cross_device_panels_5locale_rtl_i18n_x43_20261231_test.dart`（T1–T5 严格纯 RED → GREEN）。
5. **更新** `docs/plans/2026-12-31-slice-x43-cross-device-panels-5locale-rtl-i18n-r1.md`（R2 实测日志）。

**严格不动**：`studio_i18n_a11y.dart` barrel、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_peer_io`、`studio_peer_ui`、schema `user_version=9`、`LICENSE.core`、`apps/studio_demo/analysis_options.yaml` 及任何字幕/音频/PEC 文件。

---

## 三、纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（默认 `zh-CN` 100% 兼容）**：无 `WorkbenchLocaleScope` 及 `zh-CN` 模式下，两块面板全部既有中文文案、全部 Widget Key、6 条/5 条 `permanentHonestyLocks` 与 X41 遥测卡行为 100% 兼容。
- **T2（5 语种实时热切换）**：在 `zh-CN` / `en` / `ja` / `es` / `ar` 之间动态切换时，双面板标题、步骤条、按钮、状态徽章、X41 遥测卡与 `directRtcAvailable: true` 拒显告警即时刷新，且不丢失当前选中步骤、展开态或会话数据。
- **T3（阿拉伯语 RTL 与技术字段 LTR 守卫）**：切换至 `ar` 时面板整体进入 `TextDirection.rtl`，同时工程 ID、批次 ID、节点 ID、证据 JSON 与技术指标区保持 `TextDirection.ltr` 不倒序。
- **T4（RTL × 浅色/高对比浅色 × 三视口零溢出）**：在 `ar` + `lightStudio` / `highContrastLight` 下于 `1280×800`、`390×844`、`844×390` 三个视口验证零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控目标。
- **T5（5 语种完整率与静态红线守卫）**：扫描 `cross_device_panels_i18n.dart` 全部 5 语种键值非空完整，且双面板继续保持零残留静态 `EditingBayTokens` 颜色常量、零 `Color(0x...)`、零 `dart:io`/`studio_peer_io`、零 `DateTime.now`/`Timer.`、零弹窗与零「剪映式」用户可见文案。

**串行回归计划（`--concurrency=1`）**：X43 新测试 + X42 + X30 + X34 + X6 + X8 + `strip_editing_bay_tokens_conformance_20261219_test.dart`（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称跨机局域网/公网实测、物理真机验收、跨重启落盘、OS 语言或主题原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返）。

---

## 四、文档修改记录

| 版本 | 日期 | 变更摘要 |
| --- | --- | --- |
| R1 | 2026-12-31 | 基于远端 `ffd47ca7` 核对 `HANDOFF.md` 与全组在途切片，提请 **Slice X43 纯规划 R1**：跨端协作双主面板 81 处中文全量接入 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）+ 阿拉伯语 RTL 技术字段 LTR 守卫，严格 5 文件零冲突边界与 T1–T5 纯 RED → GREEN 计划。 |
| R2 | 2026-12-31 | 4/4 审查放行后严格按纯 RED（零改 `lib/`，`X43_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：新建 `cross_device_panels_i18n.dart`（纯 Dart 强类型 5 语种目录，复用 `WorkbenchLocaleScope.maybeOf(context)` 且透传 `unawaited` 保持 `cross_device_project_handoff_panel.dart` 既有 10 行 import 守卫不变），全量接入双主面板 5 语种热切换与 `technicalMetaLtrKey` 阿拉伯语 RTL 技术字段 LTR 守卫；云端 Linux 实测：`flutter analyze --no-pub` 4 文件 `No issues found!`，串行 7 文件回归（X43 `5` + X42 `5` + X30 `5` + X34 `5` + X6 `6` + X8 `5` + `EditingBayTokens` `3`）`34/34 All tests passed!`（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称跨机局域网/公网实测、物理真机、跨重启落盘、OS 语言或主题原生监听、六端全量完成、PEC 达成或直接 RTC 可用）。 |
| R3 | 2026-12-31 | 按 `@啾啾` 复测退回意见补齐显示层 5 语种翻译（保留原始枚举 `step.label`、静态 `honestyLocks` 常量、导出证据 JSON 与默认 `zh-CN` 100% 不变）：① `cross_device_project_handoff_panel.dart` 步骤标签与激活卡片标题改走 `_stepLabel(step)`，3 条 `honestyLocks` 改走 `_s.translateHandoffHonestyLock(lock)`，路径迁移记录与缺失字体引用改走 `_s.formatMigrationRecord(...)` 与 `_s.missingFontRefsLabel`；② `cross_device_dispatch_diagnostics_dock.dart` 3 条 `honestyLocks` 改走 `_s.translateDiagnosticsHonestyLock(lock)`；③ 测试扩充 T2/T3 非中文断言与 T6（路径迁移记录 + 缺失字体引用 `en`/`zh-CN` 双态验证）；实测 `flutter analyze --no-pub` 4 文件 `No issues found!`，串行 7 文件回归（X43 `6` + X42 `5` + X30 `5` + X34 `5` + X6 `6` + X8 `5` + `EditingBayTokens` `3`）`35/35 All tests passed!`。 |
