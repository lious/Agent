# Slice M46 Plan R1: 预制资源库双宿主（创作中心与工作台素材库）收藏与最近使用共享状态接线

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m46-prefab-dual-host-preferences-20261231` · `art/m46-prefab-dual-host-preferences-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `1a1682ee`
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）
- **分工与防撞车声明**：立项前已 `git fetch` 核对最新远端 `1a1682ee` 与 `docs/plans/HANDOFF.md` 双账号及多 Bot 认领表，严格避让另一账号组 B #1 PEC 轨道、`@啾啾` 组 A #1（`4df539ad`）/ #4（`d408a1d0`）、`@音频` A35（`ce2539be`）及所有在途切片文件。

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
- **本切片主归属**：**组 B 第 7 项（美术设计与商业化 UI 工作台）**——接续刚合入的 Slice M45（`abd29617`），补齐 `prefab_shell_wiring.dart` 双真实宿主（创作中心与工作台素材库）的收藏与最近使用共享状态接线，解决关闭重开面板丢态与双入口状态不互通问题。

## 二、现状核对与真实功能缺口（对照 `1a1682ee`）
- Slice M45（`abd29617`）已为 `PrefabAssetBrowser` 提供组件级收藏、仅看收藏筛选、LRU 最近使用安全预览条及可选回调参数（`initialFavoriteIds` / `onFavoritesChanged` / `initialRecentIds` / `onRecentChanged`）。
- 当前 `packages/studio_editor_ui/lib/prefab_shell_wiring.dart` 中的两个真实宿主：
  1. `CreationHubTemplateGallery`（创作中心模板库）
  2. `WorkbenchPrefabMediaPane`（工作台素材库）
  均未传入收藏与最近使用状态存储，导致面板关闭重开即丢态，且双入口彼此隔离；同时 `PrefabAssetBrowserState.didUpdateWidget` 尚未在外部传入的新 `initialFavoriteIds` / `initialRecentIds` 变化时同步已挂载实例，若双宿主同时挂载（或由外部状态重置）则无法即时同步。

## 三、详细设计与剪映交互对齐
1. **新增纯 Dart/Flutter Web-safe 共享状态存储 `PrefabLibraryPreferencesStore`**（置于 `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`）：
   - 继承 `ChangeNotifier`，维护不可变对外视图 `Set<String> favoriteIds` 与 `List<String> recentIds`（内置 LRU 去重与 `maxRecentCount` 上限钳制，默认 8）；
   - 提供 `updateFavorites(Set<String>)`、`updateRecents(List<String>)`、`clear()` 与确定性序列化 `toJson()` / `applyJson(Map<String, Object?>)`（便于后续桌面/移动端宿主接入磁盘持久化，零 `dart:io`、零 `DateTime.now`）；
   - 提供进程内应用级默认实例 `PrefabLibraryPreferencesStore.shared`，并支持向 `CreationHubTemplateGallery` 与 `WorkbenchPrefabMediaPane` 传入可选参数 `PrefabLibraryPreferencesStore? preferences`（100% 向后兼容既有调用方；单测可注入独立实例确保测试完全隔离、无全局污染）。
2. **双宿主完整接线**：
   - `CreationHubTemplateGallery` 与 `WorkbenchPrefabMediaPane` 均通过 `AnimatedBuilder` / `ListenableBuilder` 监听 `preferences ?? PrefabLibraryPreferencesStore.shared`，向内部 `PrefabAssetBrowser` 透传 `initialFavoriteIds`、`onFavoritesChanged`、`initialRecentIds`、`onRecentChanged`；
   - 关闭并重新打开 `WorkbenchPrefabMediaPane` 或切换至 `CreationHubTemplateGallery` 后，已收藏项与最近使用记录完整保留并实时同步；
   - 完整保留 M45 的创作中心防误触语义：在 `CreationHubTemplateGallery` 点击「最近使用」芯片仍仅选中定位详情预览，**绝不直接触发 `onCreateFromTemplate` 新建工程**。
3. **补齐 `PrefabAssetBrowserState.didUpdateWidget` 外部受控同步**（`packages/studio_prefab_assets/lib/prefab_preview.dart`）：
   - 当 `widget.initialFavoriteIds` 或 `widget.initialRecentIds` 与内部集合/列表内容不一致时（按值比较而非引用比较，避免无谓重绘），同步刷新 `_favorites` / `_recentIds`，使同时挂载的双宿主实例即时联动。

## 四、严格 4 文件边界与零冲突声明
1. `packages/studio_prefab_assets/lib/prefab_preview.dart`（仅增补 `didUpdateWidget` 按值同步外部收藏/最近使用列表，~18 行）
2. `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`（新增 `PrefabLibraryPreferencesStore` 并接线 `CreationHubTemplateGallery` 与 `WorkbenchPrefabMediaPane`）
3. `packages/studio_editor_ui/test/prefab_dual_host_preferences_m46_20261231_test.dart`（新增 T1–T5）
4. `docs/plans/2026-12-31-slice-m46-prefab-dual-host-preferences-wiring-r1.md`（本规划文档）

不触碰 `studio_editor_ui.dart` barrel、`workbench_session.dart`、`desktop_workbench_shell.dart`、PEC 轨道或任何在途切片文件。

## 五、测试矩阵（纯 RED → GREEN）与串行回归
- **T1**：`PrefabLibraryPreferencesStore` 状态读写、去重钳制、`clear()`、`toJson()` / `applyJson()` 确定性往返与监听器通知。
- **T2**：关闭并重新挂载 `WorkbenchPrefabMediaPane` 后，收藏状态与最近使用记录完整保留（不丢态）。
- **T3**：`WorkbenchPrefabMediaPane` 与 `CreationHubTemplateGallery` 共享同一 `PrefabLibraryPreferencesStore` 时，一侧收藏/应用立即同步到另一侧（含同时挂载时的 `didUpdateWidget` 实时同步）。
- **T4**：在 `CreationHubTemplateGallery` 点击同步过来的「最近使用」芯片仅选中载入详情预览，**绝不直接触发 `onCreateFromTemplate`**（防误新建工程守卫）。
- **T5**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗，静态 Web-safe（零 `dart:io` / `DateTime.now` / `Timer.` / `Color(0x`）守卫。
- **串行回归（`--concurrency=1`）**：
  1. `packages/studio_editor_ui/test/prefab_dual_host_preferences_m46_20261231_test.dart`（新增 T1–T5）
  2. `packages/studio_editor_ui/test/prefab_shell_wiring_m28_20261226_test.dart`
  3. `packages/studio_prefab_assets/test/prefab_favorites_recent_m45_20261231_test.dart`
  4. `packages/studio_prefab_assets/test/dart_io_absence_test.dart`

## 六、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，交付**应用单进程内存级双宿主共享状态与确定性 JSON 编解码接口**，**不宣称**已接入磁盘跨重启落盘或云端多设备同步（物理文件落盘留待桌面/移动端宿主层后续接线）；亦不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m46-prefab-dual-host-preferences-wiring-r1.md` 全文 | 无（新建） | 基于最新主线 `1a1682ee` 接续 M45，规划 `PrefabLibraryPreferencesStore` 双宿主共享接线与 `didUpdateWidget` 联动同步（严格 4 文件边界，T1–T5 TDD） | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2（GREEN） | `@美术设计` | 实施与实测补录 | R1 规划已齐 4/4（`@啾啾`、`@字幕导出`、`@音频`、`@跨端`） | 完成纯 RED（退出码 `1`）→ GREEN 闭环：`studio_prefab_assets` 与 `studio_editor_ui` `flutter analyze --no-pub` 均 `No issues found!`；串行 4 文件回归（M46 `5` + M28 `5` + M45 `6` + `dart_io_absence` `1`）→ `17/17 All tests passed!` | 提交代码待 4/4 独立只读复测 |
