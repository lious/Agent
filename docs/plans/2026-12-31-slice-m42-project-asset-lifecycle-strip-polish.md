# Slice M42 Plan R1: ProjectAssetLifecycleStrip 剪映式深色素材生命周期条与无障碍打磨

- **日期**：2026-12-31
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m42-asset-lifecycle-strip-polish-20261231` · `art/m42-asset-lifecycle-strip-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `27575941`）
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
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦工作台核心素材生命周期内联控制条 `packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`（`ProjectAssetLifecycleStrip`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）深色工作台视觉与无障碍交互对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 4 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色素材生命周期条对齐**：
  1. **100% 兼容既有构造与全部既有 Key**：完整保留 `AppendVideoAssetRequest` 与 `ProjectAssetLifecycleStrip` 既有构造签名及全部既有 Key，并在 `ProjectAssetLifecycleStrip` 上静态公开 `stripKey`（`project-asset-lifecycle-strip`）、`statusBadgeKey`（`lifecycle-status-badge`）、`appendVideoAssetKey`（`lifecycle-append-video-asset`）、`attachProxiesKey`（`lifecycle-attach-proxies`）、`discardProxiesKey`（`lifecycle-discard-proxies`）、`emptyHintKey`（`lifecycle-empty-hint`）、`inlineFeedbackKey`（`lifecycle-inline-feedback`）以及 `assetChipKey(String id)`（`lifecycle-asset-chip-$id`）。
  2. **剪映深色抗锯齿承载与纯内联交互**：外层容器与状态反馈条统一升级为 `Material(clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 令牌与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`、`emptyHintKey` 与 `inlineFeedbackKey` 3 处状态/空态/操作反馈面补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮与素材芯片语义及触控热区**：3 枚生命周期操作按钮（追加视频素材 / 挂接预览代理 / 丢弃预览代理）与素材芯片统一包裹 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)`（保留既有 Key 在交互控件本体上以兼容既有 `tester.tap` / widget 断言；禁用态呈现诚实 `enabled: false` 语义而非隐藏），并确保桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：在 `ProjectAssetLifecycleStrip` 静态公开 `permanentHonestyLocks`（`localDiskBytesReadByUi=false`、`paidRemoteTranscodeEnabled=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`）及零时钟 `buildDeterministicLifecycleSummary(int assetCount, int proxiedCount, bool busy)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/project_asset_lifecycle_controls_m42_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-m42-project-asset-lifecycle-strip-polish.md`（本规划文档）

与已合入主线 `27575941` 及在途切片（M41 `83b1f135` / C33 `7bdc2269`）**零文件冲突**；不触碰字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 Key 兼容 + 静态公开 Key + 外层 `Material(clipBehavior: Clip.antiAlias)` + 3 处 `Semantics(liveRegion: true)` 验证。
- **T2**：3 枚操作按钮（含禁用态）与素材芯片暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicLifecycleSummary` 幂等性验证。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全按钮 `>=48×48dp`。
- **T5**：静态 Web-safe、零新增 import、红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` / `MergeSemantics` / 6 项诚实锁守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/project_asset_lifecycle_controls_m42_20261231_test.dart`（新增）
  2. `test/project_asset_lifecycle_controls_m26_20261225_test.dart`
  3. `test/media_bin_asset_lifecycle_m6_20261225_test.dart`
  4. `test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart`
  5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m42-project-asset-lifecycle-strip-polish.md` 全文 | 无（新建文档） | 基于主线 `27575941` 初版规划 R1：对齐剪映深色素材生命周期条、`Material(clipBehavior: Clip.antiAlias)`、3 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、6 项诚实锁与 T1–T5 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@美术设计` | 规划文档与实证记录 | 待 4/4 R1 审查 | 齐 4/4 通过后按纯 RED (`M42_PURE_RED_EXIT_CODE=1`) → GREEN 完成编码：`flutter analyze --no-pub` → `No issues found!`；串行 4 文件回归（M42 `5` + M26 `5` + M6 `5` + EditingBayTokens `3`）`18/18 All tests passed!`（另注：已对比未改动主线 `27575941` 核实 `test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart` 在基线即因 `MediaBinPanel` 滚动命中区域失败，本切片守 3 文件边界未越界改动） | 代码送审 |
