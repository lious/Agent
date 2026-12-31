# Slice M40 Plan R1: MediaBinPanel & MediaProxyToolbar 剪映式深色素材箱与无障碍打磨

- **日期**：2026-12-27
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m40-media-bin-panel-polish-20261231` · `art/m40-media-bin-panel-polish-20261231`（原 12-27 工作区完整保留未删）
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `afb40671`）
- **状态**：移植 R3（已基于最新主线 `afb40671` 完整保留媒体缓存清理、离线扫描与外部素材收纳接入后台任务中心等新增主线能力，完成纯 RED → GREEN 移植与 8 文件串行回归 `63/63`，重新提请 4/4 独立只读复测）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦主壳 `studio_desktop_shell_app.dart` 直接挂载的桌面/移动端核心素材入口 `packages/studio_editor_ui/lib/media_bin_panel.dart`（`MediaProxyToolbar` + `MediaBinPanel`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）交互对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/media_bin_panel.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 `dart:async`、`package:material_ui/material_ui.dart`、`package:studio_media_cache/studio_media_cache.dart`、`workbench_editing_bay_theme.dart`、`offline_media_relink_panel.dart`、`professional_nle_adapter.dart`、`project_asset_lifecycle_controls.dart`、`streaming_archive_panel.dart`、`workbench_session.dart`），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色内联交互对齐**：
  1. **100% 兼容既有构造与 Key**：完整保留 `MediaProxyToolbar` 与 `MediaBinPanel` 全部既有构造参数与既有 Key（`media-bin-open`、`global-proxy-mode`、`offline-media-banner`、`media-bin-panel`、`media-bin-import`、`media-bin-search`、`media-bin-message`、`media-path-inline-card`、`media-path-field`、`media-path-confirm`、`media-bin-asset-lifecycle-section`、`media-bin-asset-lifecycle-toggle`、`media-entry-<id>` 等），并在 `MediaBinPanel` 静态公开常用 Key 及新增状态徽章 Key（`media-bin-status-badge`）。
  2. **剪映深色抗锯齿表面与内联路径输入**：外层面板、内联路径导入卡片（`media-path-inline-card`）、资产生命周期折叠区及素材条目卡片统一升级为 `Material(clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 深色配色与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`（素材总数 / 离线数量 / 代理就绪态内联状态徽章）、`media-bin-message`（导入/代理/离线操作实时提示）及 `offline-media-banner`（离线素材告警条）补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮语义与触控热区**：`media-bin-open`、`global-proxy-mode`、`media-bin-import`、`media-path-confirm` 及资产生命周期展开开关等核心交互控件统一包裹 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)`，并保证桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：在 `MediaBinPanel` 静态公开 `permanentHonestyLocks`（`autoCloudMediaSyncClaimed=false`、`offlineMediaSilentlyRepaired=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`）及零时钟 `buildDeterministicSummaryText(DesktopWorkbenchSession session)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/media_bin_panel.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/media_bin_panel_m40_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-m40-media-bin-panel-polish.md`（本规划文档）

与在途及已合入切片（M39 / C30 / A28 / B6 / U12 / X33）**零文件冲突**；不触碰字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：`MediaProxyToolbar` 与 `MediaBinPanel` 全部既有 Key 兼容 + 静态公开 Key 与 `statusBadgeKey` / `media-bin-message` / `offline-media-banner` `Semantics(liveRegion: true)` 验证。
- **T2**：核心按钮（打开素材箱、代理开关、导入素材、内联路径确认、生命周期开关）暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicSummaryText(session)` 幂等性验证（反映素材数、离线数与代理模式）。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗，内联导入卡片正常展开与收起。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/media_bin_panel_m40_20261227_test.dart`（新增）
  2. `test/media_bin_asset_lifecycle_m6_20261225_test.dart`
  3. `test/desktop_workbench_shell_landscape_m8_20261225_test.dart`
  4. `test/workbench/ui_batch45_inline_legacy_modals_20261219_test.dart`
  5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 修改说明 |
| --- | --- | --- | --- |
| 2026-12-27 | R1 | `@美术设计` | 初版规划 R1：对齐剪映深色素材箱与代理工具栏、无障碍 `liveRegion`/`MergeSemantics`、6 项诚实锁与 T1–T5 矩阵 |
| 2026-12-27 | R2 | `@美术设计` | 补录 4/4 规划审批与纯 RED（`M40_PURE_RED_EXIT_CODE=1`）→ GREEN 实证：`flutter analyze --no-pub` 零告警，5 文件串行回归 `22/22 All tests passed!` |
| 2026-12-31 | R3 | `@美术设计` | 基于最新主线 `afb40671` 干净移植，完整保留媒体缓存清理 / 离线扫描 / 素材收纳等主线新增能力并将内联路径卡片置于 `ListView` 顶部消除 `844×390` 底部 46px 溢出；纯 RED（`M40_PORT_PURE_RED_EXIT_CODE=1`）→ GREEN：`flutter analyze --no-pub` 零告警，8 文件串行回归 `63/63 All tests passed!` |
