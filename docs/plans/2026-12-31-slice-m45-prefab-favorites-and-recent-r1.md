# Slice M45 Plan R1: 预制资源库（PrefabAssetBrowser）收藏、仅看收藏筛选与最近使用快速复用

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m45-prefab-favorites-recent-20261231` · `art/m45-prefab-favorites-recent-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `c16afdac`
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）
- **分工与防撞车声明**：立项前已核对远端 `c16afdac` 及 `docs/plans/HANDOFF.md` 双账号与多 Bot 认领表，严格避让另一账号组 B #1 PEC 轨道及 `@啾啾` 已认领的组 A #1（`80f3ef19`）、组 A #2（`e82100fb`）、组 A #3（`11225d53`）全部文件；同时撤回此前以无障碍微调为主的旧 M45 草案（`756f5d38`，对应工作区已清理），本规划转向**组 B #2 商业化 UI 与预制资源库实质性功能缺口**。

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
- **本切片主归属**：**组 B 第 7 项（美术设计与商业化 UI 工作台）**——补齐创作者在滤镜、转场、花字、贴纸、模板、角色外观、场景背景与道具贴片预制资源库中的高频复用能力。

## 二、现状核对与真实功能缺口（对照 `c16afdac`）
已核对 `packages/studio_prefab_assets/lib/prefab_preview.dart`（`PrefabAssetBrowser`）与 `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`：
- **已实现（保留不重做）**：分类泳道（`PrefabCatalogLane`）、二级子分类筛选、关键词搜索（`prefab-search-field`）、卡片网格预览、详情预览与 `onApply(PrefabAsset)` 回调。
- **真实功能缺口（本切片补齐）**：
  1. **无收藏（Star / Favorite）机制**：剪映（CapCut / Jianying）创作者高频将常用滤镜、转场、花字与贴纸标星收藏，目前无法在卡片或详情预览中收藏/取消收藏，也没有「仅看收藏」筛选入口。
  2. **无「最近使用（Recent）」快速复用条**：每次连续应用同一套滤镜/转场/花字，都要重新切换泳道或重新搜索，缺少最多 8 项的 LRU 去重「最近使用」快捷条（点选即可一键重新应用或定位预览）。
  3. **无宿主持久化回调接口**：`PrefabAssetBrowser` 缺少可选的 `initialFavoriteIds` / `onFavoritesChanged` 与 `initialRecentIds` / `onRecentChanged`，宿主无法跨会话持久化收藏与最近使用记录。

## 三、剪映（CapCut / Jianying）交互对齐与详细设计
1. **100% 向后兼容构造扩展**：在 `PrefabAssetBrowser` 新增 4 个可选参数（均带安全默认值，不破坏任何既有调用方）：
   - `Set<String> initialFavoriteIds = const <String>{}`
   - `ValueChanged<Set<String>>? onFavoritesChanged`
   - `List<String> initialRecentIds = const <String>[]`
   - `ValueChanged<List<String>>? onRecentChanged`
   - `int maxRecentCount = 8`（下限钳制 `>= 1`）
2. **静态公开 Key 契约**：
   - `favoritesFilterKey = Key('prefab-filter-favorites')`（「仅看收藏 (N)」筛选芯片，支持任意泳道与搜索词叠加筛选）
   - `favoritesEmptyKey = Key('prefab-favorites-empty')`（收藏筛选为空时的页内空态引导，含「查看全部」一键复位按钮 `prefab-favorites-clear-filter`，零弹窗）
   - `recentStripKey = Key('prefab-recent-strip')`（有最近使用记录时在筛选栏下方页内横向展示，最多 `maxRecentCount` 条，按最近应用倒序去重；点击快捷芯片直接触发对应预制的选中与 `onApply`）
   - `clearRecentKey = Key('prefab-recent-clear')`（一键清空最近使用列表并回调 `onRecentChanged([])`）
   - `favoriteButtonKeyFor(String assetId)` → `Key('prefab-favorite-$assetId')`（每张预制卡片右上角与详情栏均支持一键收藏/取消收藏，即时触发 `onFavoritesChanged`）
   - `recentChipKeyFor(String assetId)` → `Key('prefab-recent-$assetId')`
   - `statusBannerKey = Key('prefab-library-status')`（`Semantics(liveRegion: true)` 动态播报收藏/取消收藏/清空最近使用状态，零 `Timer.`）
3. **视觉与无障碍红线**：
   - 保持 100% Web-safe（零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`，`dart_io_absence_test.dart` 必绿）；
   - 纯页内交互，零 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`；
   - 所有新增按钮与筛选芯片热区 `>= 48×48dp`，统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`；
   - `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出；
   - 零 `DateTime.now` / `Timer.`，仅原创资产，绝不抓取剪映素材。

## 四、严格 3 文件边界与零冲突声明
1. `packages/studio_prefab_assets/lib/prefab_preview.dart`（原位增强 `PrefabAssetBrowser`）
2. `packages/studio_prefab_assets/test/prefab_favorites_recent_m45_20261231_test.dart`（新增 T1–T6）
3. `docs/plans/2026-12-31-slice-m45-prefab-favorites-and-recent-r1.md`（本规划文档）

不触碰 `packages/studio_editor_ui/` 任何文件、不触碰 PEC 轨道、`workbench_session.dart`、`desktop_workbench_shell.dart`、`agent_approval_diff_card.dart`、`streaming_project_archive.dart` 或 `offline_media_relink_panel.dart`。

## 五、测试矩阵（纯 RED → GREEN）与串行回归
- **T1**：收藏/取消收藏按钮（`favoriteButtonKeyFor`）切换收藏态、更新「仅看收藏」计数并触发 `onFavoritesChanged`；`initialFavoriteIds` 正确回显。
- **T2**：「仅看收藏」芯片（`favoritesFilterKey`）与泳道/搜索词组合筛选；收藏为空时页内展示 `favoritesEmptyKey` 及一键复位「查看全部」（零弹窗）。
- **T3**：点击应用触发 `onApply` 后自动写入「最近使用」条（`recentStripKey`），按 LRU 倒序去重并受 `maxRecentCount` 钳制，回调 `onRecentChanged`；点击最近使用芯片可一键复用，点击清空按钮置空。
- **T4**：动态状态播报 `statusBannerKey` 暴露 `Semantics(liveRegion: true)`，全部新增交互控件暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>= 48×48dp` 热区。
- **T5**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零模态弹窗。
- **T6**：静态 Web-safe（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`DateTime.now`/`Timer.`/弹窗）守卫。
- **串行回归（`--concurrency=1`）**：
  1. `packages/studio_prefab_assets/test/prefab_favorites_recent_m45_20261231_test.dart`（新增 T1–T6）
  2. `packages/studio_prefab_assets/test/prefab_browser_test.dart`
  3. `packages/studio_prefab_assets/test/prefab_expansion_browser_test.dart`
  4. `packages/studio_prefab_assets/test/dart_io_absence_test.dart`
  5. `packages/studio_editor_ui/test/prefab_shell_wiring_m28_20261226_test.dart`

## 六、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、云端素材同步、付费商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m45-prefab-favorites-and-recent-r1.md` 全文 | 撤回旧无障碍微调草案 `756f5d38` | 基于主线 `c16afdac` 并核对 `HANDOFF.md` 认领表，转向组 B #2 商业化 UI 实质性功能缺口：规划 `PrefabAssetBrowser` 收藏、仅看收藏筛选、LRU 最近使用快捷复用条及宿主持久化回调（严格 3 文件边界，T1–T6 TDD） | 初版提审（待 4/4 R1 审查） |
