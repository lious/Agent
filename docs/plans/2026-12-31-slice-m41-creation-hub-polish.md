# Slice M41 Plan R1: CreationHubScreen 剪映式深色创作主页与无障碍打磨

- **日期**：2026-12-31
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m41-creation-hub-polish-20261231` · `art/m41-creation-hub-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `8644ed9c`）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）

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
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦桌面端与移动端首屏核心入口 `packages/studio_editor_ui/lib/creation_hub.dart`（`CreationHubScreen`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）三层创作主页视觉与交互对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/creation_hub.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 7 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色三层创作主页对齐**：
  1. **100% 兼容既有构造与全部既有 Key**：完整保留 `CreationHubScreen` 既有构造签名与全部既有 Key（`creation-hub-screen`、`creation-hub-bottom-nav`、`creation-hub-honesty-badge`、`creation-hub-web-banner`、`creation-hub-handoff`、`creation-hub-start`、`creation-hub-agent`、`creation-hub-scenes-toggle`、`creation-hub-drafts`、`creation-hub-new-draft`、`creation-hub-search`、`creation-hub-drafts-empty`、`creation-hub-drafts-search-empty`、`creation-hub-draft-<id>`、`creation-hub-draft-menu-<id>`、`creation-hub-inline-draft-panel-<id>` 等），并在 `CreationHubScreen` 静态公开高频 Key 与 `draftCardKey(id)` / `draftMenuKey(id)` / `inlineDraftPanelKey(id)`。
  2. **剪映深色抗锯齿承载与内联草稿操作**：顶层容器、草稿卡片、内联草稿操作区（重命名/复制/删除确认）与场景展开面板统一升级为 `Material(clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 令牌与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `honestyBadgeKey`（`creation-hub-honesty-badge`）、`webBannerKey`（`creation-hub-web-banner`）、`draftsEmptyKey`（`creation-hub-drafts-empty`）与 `draftsSearchEmptyKey`（`creation-hub-drafts-search-empty`）补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮与开关语义及触控热区**：主创建按钮（`creation-hub-start`）、Agent 入口（`creation-hub-agent`）、新建草稿（`creation-hub-new-draft`）、场景折叠开关（`creation-hub-scenes-toggle`）及内联草稿菜单/确认按钮统一 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`，并确保桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：在 `CreationHubScreen` 静态公开 `permanentHonestyLocks`（`cloudAccountSyncClaimed=false`、`paidRemoteApiEnabled=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`）及零时钟 `buildDeterministicSummaryText(List<CreationDraft> drafts, StudioPlatformProfile profile)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/creation_hub.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/creation_hub_m41_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-m41-creation-hub-polish.md`（本规划文档）

与已合入主线 `8644ed9c` 及在途切片（C32 / A30 / X34 / `timeline.audio.appendAsset`）**零文件冲突**；不触碰字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 Key 兼容 + 静态公开 Key 与 `honestyBadgeKey`/`webBannerKey`/`draftsEmptyKey`/`draftsSearchEmptyKey` `Semantics(liveRegion: true)` 验证。
- **T2**：核心按钮（`creation-hub-start`、`creation-hub-agent`、`creation-hub-new-draft`、`creation-hub-scenes-toggle`）暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicSummaryText(drafts, profile)` 幂等性验证。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗，内联草稿重命名/删除确认正常展开与取消。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/creation_hub_m41_20261231_test.dart`（新增）
  2. `test/workbench/creation_hub/creation_hub_inline_actions_and_tokens_20261219_test.dart`
  3. `test/workbench/creation_hub/studio_platform_ux_test.dart`
  4. `test/prefab_shell_wiring_m28_20261226_test.dart`
  5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 修改说明 |
| --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | 初版规划 R1：基于主线 `8644ed9c` 对齐剪映深色三层创作主页、无障碍 `liveRegion`/`MergeSemantics`、6 项诚实锁与 T1–T5 矩阵 |
| 2026-12-31 | R2 | `@美术设计` | 齐 4/4 审查通过后按纯 RED (`M41_PURE_RED_EXIT_CODE=1`) → GREEN 完成编码：`buildDeterministicSummaryText` 入参对齐真实类型 `StudioPlatformUxProfile`；`flutter analyze --no-pub` → `No issues found!`；串行 5 文件回归 `29/29 All tests passed!`（仅限云端 Linux） |
