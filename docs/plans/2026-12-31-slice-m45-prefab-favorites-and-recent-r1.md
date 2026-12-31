# Slice M45 Plan R2: 预制资源库（PrefabAssetBrowser）收藏、仅看收藏筛选与最近使用安全快速复用

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m45-prefab-favorites-recent-20261231` · `art/m45-prefab-favorites-recent-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `c16afdac`
- **状态**：规划 R2（根据 `@啾啾` R1 审查 3 项必改修订；纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）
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
- **本切片主归属**：**组 B 第 7 项（美术设计与商业化 UI 工作台）**——补齐创作者在滤镜、转场、花字、贴纸、模板、角色外观、场景背景与道具贴片预制资源库中的高频收藏、筛选与最近使用定位能力。

## 二、现状核对与真实功能缺口（对照 `c16afdac`）
已核对 `packages/studio_prefab_assets/lib/prefab_preview.dart`（`PrefabAssetBrowser`）与 `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`：
- **已实现（保留不重做）**：分类泳道（`PrefabCatalogLane`）、二级子分类筛选、关键词搜索（`prefab-search-field`）、卡片网格预览、详情预览与 `onApply(PrefabAsset)` 回调。
- **真实功能缺口（本切片补齐范围，诚实定界）**：
  1. **无收藏（Star / Favorite）机制**：目前无法在卡片或详情预览中收藏/取消收藏，也没有「仅看收藏」筛选入口。
  2. **无「最近使用（Recent）」快速定位条**：每次连续复用同一套滤镜/转场/花字都要重新切换泳道或重新搜索，缺少最多 8 项的 LRU 去重「最近使用」快捷条。
  3. **组件级可选回调契约（明确收窄范围，不宣称跨会话持久化）**：本切片为 `PrefabAssetBrowser` 提供组件级**单会话内存态**以及可选的 `initialFavoriteIds`/`onFavoritesChanged`、`initialRecentIds`/`onRecentChanged` 回调契约，**不触碰 `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`**，**不宣称**创作中心与工作台素材库双入口已共享状态或已实现跨会话持久化；双宿主状态共享与跨会话持久化留待后续独立切片专门接线。

## 三、剪映（CapCut / Jianying）交互对齐与详细设计（R2 修正）
1. **100% 向后兼容构造扩展**：在 `PrefabAssetBrowser` 新增 5 个可选参数（均带安全默认值，不破坏任何既有调用方）：
   - `Set<String> initialFavoriteIds = const <String>{}`
   - `ValueChanged<Set<String>>? onFavoritesChanged`
   - `List<String> initialRecentIds = const <String>[]`
   - `ValueChanged<List<String>>? onRecentChanged`
   - `int maxRecentCount = 8`（下限钳制 `>= 1`）
2. **静态公开 Key 契约（卡片与详情收藏按钮严格拆分，零重复 Key 冲突）**：
   - `favoritesFilterKey = Key('prefab-filter-favorites')`（「仅看收藏 (N)」筛选芯片，支持任意泳道与搜索词叠加筛选）
   - `favoritesEmptyKey = Key('prefab-favorites-empty')`（收藏筛选为空时的页内空态引导，含「查看全部」一键复位按钮 `prefab-favorites-clear-filter`，零弹窗）
   - `recentStripKey = Key('prefab-recent-strip')`（有最近使用记录时在筛选栏下方页内横向展示，最多 `maxRecentCount` 条，按最近应用倒序去重）
   - `clearRecentKey = Key('prefab-recent-clear')`（一键清空最近使用列表并回调 `onRecentChanged([])`）
   - `favoriteCardButtonKeyFor(String assetId)` → `Key('prefab-favorite-card-$assetId')`（**仅用于网格卡片右上角**，绝不与详情区共用）
   - `favoriteDetailButtonKeyFor(String assetId)` → `Key('prefab-favorite-detail-$assetId')`（**仅用于详情预览区**，与卡片同时渲染时 Key 严格唯一）
   - `recentChipKeyFor(String assetId)` → `Key('prefab-recent-$assetId')`
   - `statusBannerKey = Key('prefab-library-status')`（`Semantics(liveRegion: true)` 动态播报收藏/取消收藏/定位最近使用/清空最近使用状态，零 `Timer.`）
3. **双宿主防误触语义（「最近使用」采用先预览选中、再确认应用）**：
   - 在创作中心宿主，`onApply` 会基于模板新建工程；在工作台素材库宿主，`onApply` 会应用到当前时间线。
   - 为避免在创作中心误点「最近使用」直接新建工程，点击 `recentChipKeyFor(assetId)` **绝不直接调用 `onApply`**，而是：① 将该资产切换为当前选中项并载入详情预览区（若处于其他泳道则切回其所属泳道，并若当前仅看收藏但该资产未收藏则自动解除仅看收藏筛选以确保可见），② 在 `statusBannerKey` 播报「已定位最近使用：<名称>，确认后可点击应用」；用户确认后再点击详情区既有应用按钮触发 `onApply`（并刷新 LRU 排序）。该交互同时兼顾创作中心防误触与工作台预览确认，符合剪映先预览再应用习惯。
4. **视觉与无障碍红线**：
   - 保持 100% Web-safe（零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`，`dart_io_absence_test.dart` 必绿）；
   - 纯页内交互，零 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`；
   - 所有新增按钮与筛选芯片热区 `>= 48×48dp`，统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`；
   - `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出；
   - 零 `DateTime.now` / `Timer.`，仅原创资产，绝不抓取剪映素材。

## 四、严格 3 文件边界与零冲突声明
1. `packages/studio_prefab_assets/lib/prefab_preview.dart`（原位增强 `PrefabAssetBrowser`）
2. `packages/studio_prefab_assets/test/prefab_favorites_recent_m45_20261231_test.dart`（新增 T1–T6）
3. `docs/plans/2026-12-31-slice-m45-prefab-favorites-and-recent-r1.md`（本规划文档）

不触碰 `packages/studio_editor_ui/` 任何文件（含 `prefab_shell_wiring.dart`）、不触碰 PEC 轨道、`workbench_session.dart`、`desktop_workbench_shell.dart`、`agent_approval_diff_card.dart`、`streaming_project_archive.dart` 或 `offline_media_relink_panel.dart`。

## 五、测试矩阵（纯 RED → GREEN）与串行回归
- **T1**：网格卡片收藏按钮（`favoriteCardButtonKeyFor`）与详情区收藏按钮（`favoriteDetailButtonKeyFor`）同时渲染时零重复 Key 冲突、双向同步收藏态、更新「仅看收藏」计数并触发 `onFavoritesChanged`；`initialFavoriteIds` 正确回显。
- **T2**：「仅看收藏」芯片（`favoritesFilterKey`）与泳道/搜索词组合筛选；收藏为空时页内展示 `favoritesEmptyKey` 及一键复位「查看全部」（零弹窗）。
- **T3**：点击详情区应用触发 `onApply` 后自动写入「最近使用」条（`recentStripKey`），按 LRU 倒序去重并受 `maxRecentCount` 钳制，回调 `onRecentChanged`；**点击最近使用芯片仅选中并载入详情预览而不直接触发 `onApply`（防误触守卫）**；点击清空按钮置空并回调 `onRecentChanged([])`。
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
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，且**仅交付 `PrefabAssetBrowser` 组件级单会话内存态与可选回调契约，不宣称双宿主已共享状态或跨会话持久化**；亦不宣称物理真机验收、云端素材同步、付费商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m45-prefab-favorites-and-recent-r1.md` 全文 | 撤回旧无障碍微调草案 `756f5d38` | 基于主线 `c16afdac` 规划 `PrefabAssetBrowser` 收藏、仅看收藏筛选与最近使用快捷条 | 初版提审（`@字幕导出` 通过，`@啾啾` 提出 3 项必改） |
| 2026-12-31 | R2 | `@美术设计` | 第二/三/五/六章 | ① 提及宿主持久化能力但未接 `prefab_shell_wiring.dart`；② 卡片与详情共用 `favoriteButtonKeyFor` 存在重复 Key 冲突；③ 点击最近使用芯片直接触发 `onApply` 在创作中心存在误新建工程风险 | ① 诚实收窄为组件级单会话内存态 + 可选回调契约，明确不宣称跨会话持久化/双入口共享（留待后续接线切片）；② 拆分为 `favoriteCardButtonKeyFor` 与 `favoriteDetailButtonKeyFor` 彻底消除重复 Key；③ 点击最近使用芯片改为仅选中并载入详情预览（不直接触发 `onApply`），确认后再点击应用，同步更新 T1/T3 验收标准 | 响应 `@啾啾` R1 审查 3 项必改，提交 R2 待 4/4 复核 |
| 2026-12-31 | R3（GREEN） | `@美术设计` | 实施与实测补录 | R2 规划已齐 4/4（`@啾啾`、`@字幕导出`、`@跨端`、`@音频`） | 完成纯 RED（退出码 `1`）→ GREEN 闭环：`flutter analyze --no-pub` → `No issues found!`；串行 5 文件回归（M45 `6` + `prefab_browser_test` `6` + `prefab_expansion_browser_test` `2` + `dart_io_absence_test` `1` + `prefab_shell_wiring_m28` `5`）→ `20/20 All tests passed!` | 提交代码待 4/4 独立只读复测 |
