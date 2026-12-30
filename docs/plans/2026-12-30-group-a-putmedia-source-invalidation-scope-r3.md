# 组 A：`putMedia` / 批量重链 / 外部收纳精准收敛 `ChangeDomain.sourceMedia` 失效范围（R3）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `dfc20461b4110fbea78a1d365dc16895838834c0`）
- **归属**：组 A #4（后台任务中心：改前面是否重算后面、互斥与并发安全、避免误取消正在运行的用户任务）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R2 → R3 修订摘要**（闭合跨端 1 项必改 + 1 项建议）：
  1. **[跨端必改 1]** 新增 `_matchesWorkbenchAssetIds(Object? rawSourceId, Set<String> assetIds)`，按 `professional_nle_adapter.dart:405-440`（`_resolveWorkbenchAssetId`）同一规则依次兼容直接相等、`asset-placeholder-` 前缀、`asset-` 前缀，彻底解决真实 `nleDocument` 中 `source['id'] == 'asset-m1'` / `'asset-placeholder-m1'` 漏匹配复合片段的问题。
  2. **[T4 & T5 强化]** T4 使用真实 `asset-` 与 `asset-placeholder-` 前缀（含经 `ProfessionalNleAdapter.compound()` 生成真实复合片段的场景），并补齐「同一素材既被根序列普通片段直接引用、又在复合片段内被引用，两者同时进入 `affectedClipIds`」的专项断言；T5 补充「批量提交中既有未上轨素材源信息变更仍正常广播 `ChangeDomain.sourceMedia`」断言。

## 1. 背景与已复现问题

只读审计与复现发现，`WorkbenchSession.putMedia(MediaBinEntry entry)`（`packages/studio_editor_ui/lib/workbench_session.dart:2011-2019`）每次被调用都会无条件全工程广播 `notifyProjectChanged(domain: ChangeDomain.sourceMedia)`（且 `affectedClipIds` 为空集合，被调度器解释为全工程失效）：

1. **导入新素材误杀并发任务**：素材箱导入一个全新素材（`media_bin_panel.dart:436`，此前 `_media` 中不存在且时间线/NLE 文档中尚无片段引用它），却触发全工程 `sourceMedia` 失效，直接取消并发中的其他导入/重链/收纳（`sourceProbe`）、胶片条与波形任务，并把全工程已完成的代理、ASR、语音增强、场景切点与导出任务全部标为 `stale`。
2. **仅绑定代理或切换代理模式误杀全工程**：生成代理后写回 `proxies`（`media_bin_panel.dart:645-649`）或切换单素材 `proxyOverride`（`media_bin_panel.dart:959-964`）时，源媒体的 `assetId`/`sourceHash`/`uri`/`durationUs`/`sampleRate`/`channels`/`offline`/`type` 均未变化，却依然全工程广播 `ChangeDomain.sourceMedia`，导致并发导入/重链被取消、所有已完成 AI/导出任务无故失效。
   - **有意设计说明**：`proxyOverride` 会影响实时预览播放源（原片 vs 代理），但源媒体本身的内容、哈希、路径、时长与音视频流参数未变，不需要因此取消并发导入或使已完成 ASR/语音增强/导出失效，故有意不将其视为 `ChangeDomain.sourceMedia`。
3. **重链/替换单个素材时波及无关片段**：`relinkMedia`（`:2024`）、`replaceMedia`（`:2067`）、`commitExternalMediaCollection`（`:1865`）与 `commitBatchRelinkOfflineMedia`（`:2193`）均未传递 `affectedClipIds`，导致替换/重链素材 A 时把仅引用素材 B 的 `targetClipId` 任务也一并标为 `stale` 或取消。

## 2. 目标与边界

### 2.1 目标
- **跳过无效广播**：
  - 导入全新素材（`previous == null`）且 `_clips` 与 `_professional['nleDocument']`（含 `asset-` / `asset-placeholder-` 前缀与嵌套序列）中均无片段引用时，不广播 `ChangeDomain.sourceMedia`。
  - 更新既有素材（`previous != null`）但源媒体身份与流参数未变更（仅改 `proxies` / `proxyOverride` / `name` / `tags`）时，不广播 `ChangeDomain.sourceMedia`。
- **精准广播实际源变更**：
  - 既有素材源信息实际变更（`putMedia` 含 `relinkMedia`/`replaceMedia`、`commitExternalMediaCollection`、`commitBatchRelinkOfflineMedia` 中源信息确实变化的条目）时，**始终**广播 `ChangeDomain.sourceMedia`，并携带同时扫描 `_clips` 与 `_professional['nleDocument']`（兼容 `asset-`/`asset-placeholder-` 前缀 + 多层复合嵌套防环向上传播）算出的 `affectedClipIds`：
    - 当 `affectedClipIds` 非空时，保护仅引用其他素材且携带 `targetClipId` 的衍生任务不被误标 `stale`；
    - 当 `affectedClipIds` 为空（无时间线引用的既有素材被替换/重链）时，仍正常广播以使该素材的 `sourceId` 级胶片条/波形/素材箱代理任务失效（相对现状零回归）。
- 不改变任何 Undo/Redo 行为（`_pushUndo()` 与 `notifyListeners()` 100% 保持原样）。

### 2.2 明确不做的事（边界）
- 不修改 `packages/studio_media_cache` 中的 `InvalidationPolicy`、`BackgroundMediaJobScheduler` 或 `ProjectInvalidationBridge`（`targetClipId == null` 任务与 `RenderQueue` 导出继续遵循既有调度器/桥接规则）。
- 不修改任何现有测试文件，不触碰任何诚实性门禁，不引入 `dart:io`。

## 3. 具体设计（仅改 1 个产品文件：`packages/studio_editor_ui/lib/workbench_session.dart`）

1. **新增私有辅助函数**：
   ```dart
   static bool _mediaSourceIdentityUnchanged(
     MediaBinEntry previous,
     MediaBinEntry next,
   ) =>
       previous.type == next.type &&
       previous.offline == next.offline &&
       previous.source.assetId == next.source.assetId &&
       previous.source.sourceHash == next.source.sourceHash &&
       previous.source.uri == next.source.uri &&
       previous.source.durationUs == next.source.durationUs &&
       previous.source.sampleRate == next.source.sampleRate &&
       previous.source.channels == next.source.channels;

   static bool _matchesWorkbenchAssetIds(
     Object? rawSourceId,
     Set<String> assetIds,
   ) {
     if (rawSourceId is! String || rawSourceId.isEmpty) return false;
     if (assetIds.contains(rawSourceId)) return true;
     const placeholderPrefix = 'asset-placeholder-';
     if (rawSourceId.startsWith(placeholderPrefix)) {
       final stripped = rawSourceId.substring(placeholderPrefix.length);
       if (stripped.isNotEmpty && assetIds.contains(stripped)) return true;
     }
     const assetPrefix = 'asset-';
     if (rawSourceId.startsWith(assetPrefix)) {
       final stripped = rawSourceId.substring(assetPrefix.length);
       if (stripped.isNotEmpty && assetIds.contains(stripped)) return true;
     }
     return false;
   }

   Set<String> _clipIdsReferencingAssets(Set<String> assetIds) {
     if (assetIds.isEmpty) return const <String>{};
     final result = <String>{
       for (final c in _clips)
         if (c.assetId != null && assetIds.contains(c.assetId)) c.id,
     };
     final nleDoc = _professional['nleDocument'];
     if (nleDoc is Map) {
       final seqs = nleDoc['sequences'];
       if (seqs is List) {
         final affectedSeqIds = <String>{};
         // Pass 1: direct asset references across all NLE sequences
         for (final seq in seqs) {
           if (seq is! Map) continue;
           final seqId = seq['id'];
           final tracks = seq['tracks'];
           if (tracks is! List) continue;
           for (final track in tracks) {
             if (track is! Map) continue;
             final items = track['items'];
             if (items is! List) continue;
             for (final item in items) {
               if (item is! Map) continue;
               final source = item['source'];
               if (source is Map &&
                   source['kind'] == 'asset' &&
                   _matchesWorkbenchAssetIds(source['id'], assetIds)) {
                 final itemId = item['id'];
                 if (itemId is String && itemId.isNotEmpty) {
                   result.add(itemId);
                 }
                 if (seqId is String && seqId.isNotEmpty) {
                   affectedSeqIds.add(seqId);
                 }
               }
             }
           }
         }
         // Pass 2: propagate upward through nested sequence references (cycle-safe)
         var frontier = affectedSeqIds;
         final visitedSeqIds = <String>{...affectedSeqIds};
         while (frontier.isNotEmpty) {
           final nextFrontier = <String>{};
           for (final seq in seqs) {
             if (seq is! Map) continue;
             final seqId = seq['id'];
             final tracks = seq['tracks'];
             if (tracks is! List) continue;
             for (final track in tracks) {
               if (track is! Map) continue;
               final items = track['items'];
               if (items is! List) continue;
               for (final item in items) {
                 if (item is! Map) continue;
                 final source = item['source'];
                 if (source is Map &&
                     source['kind'] == 'sequence' &&
                     frontier.contains(source['id'])) {
                   final itemId = item['id'];
                   if (itemId is String && itemId.isNotEmpty) {
                     result.add(itemId);
                   }
                   if (seqId is String &&
                       seqId.isNotEmpty &&
                       visitedSeqIds.add(seqId)) {
                     nextFrontier.add(seqId);
                   }
                 }
               }
             }
           }
           frontier = nextFrontier;
         }
       }
     }
     return result;
   }
   ```
2. **收窄 `putMedia(MediaBinEntry entry)`（`:2011-2019`）**：
   - 更新 `_media` 前先查找同 `id` 的旧条目 `previous`（若存在）。
   - 执行 `_pushUndo()` 与 `_media = [..._media.where((e) => e.id != entry.id), entry];`。
   - 构造 `final lookupAssetIds = <String>{entry.id, entry.source.assetId, if (previous != null) previous.source.assetId};`。
   - 分支判断：
     - 若 `previous == null`（新素材入箱）：计算 `affectedClipIds = _clipIdsReferencingAssets(lookupAssetIds)`，**仅当 `affectedClipIds.isNotEmpty`** 时调用 `notifyProjectChanged(domain: ChangeDomain.sourceMedia, affectedClipIds: affectedClipIds, reason: 'media_updated:${entry.id}')`。
     - 若 `previous != null && _mediaSourceIdentityUnchanged(previous, entry)`（仅改代理/代理模式/名称/标签）：不调用 `notifyProjectChanged`。
     - 若 `previous != null && !_mediaSourceIdentityUnchanged(previous, entry)`（既有素材源信息实际变更）：计算 `affectedClipIds = _clipIdsReferencingAssets(lookupAssetIds)`，**始终**调用 `notifyProjectChanged(domain: ChangeDomain.sourceMedia, affectedClipIds: affectedClipIds, reason: 'media_updated:${entry.id}')`。
   - 照常调用 `notifyListeners();`。
3. **同步收窄 `commitExternalMediaCollection`（`:1865`）与 `commitBatchRelinkOfflineMedia`（`:2193`）**：
   - 更新 `_media` 前先对比旧条目，收集实际发生源信息变更的 `changedAssetIds`（同时包含旧/新 `entry.id` 与 `source.assetId`）。
   - 仅当 `changedAssetIds.isNotEmpty` 时计算 `affectedClipIds = _clipIdsReferencingAssets(changedAssetIds)` 并带 `affectedClipIds` 调用 `notifyProjectChanged(domain: ChangeDomain.sourceMedia, ...)`（源信息均未变化时跳过广播；有变化且无时间线引用时仍正常广播以覆盖 `sourceId` 级派生任务）。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart（`workbench_session.dart`），零 `dart:io`，六端行为一致；与 `ProfessionalNleAdapter` 的 `asset-`/`asset-placeholder-` 文档素材 ID 命名完全对齐，真实复合片段与未上轨既有素材均无漏失效回归。
- **音频 / 字幕导出**：覆盖 `_professional['nleDocument']` 全序列与多层嵌套复合片段，NLE 音频轨/子序列内素材替换与重链后，ASR、语音增强、响度、预渲染与导出均精确标 `stale`；导入新素材或绑定代理不再误杀进行中的任务。
- **美术设计**：任务中心不再在导入素材或生成代理后大面积误闪现「已失效 / 已取消」徽章。

## 5. 测试计划（仅新增 1 个测试文件，不改现有测试）

新增 `packages/studio_editor_ui/test/group_a_putmedia_invalidation_scope_20261230_test.dart`：
- T1：向素材箱导入新素材（`_clips` 与 `nleDocument` 均无引用）时，不触发 `ChangeDomain.sourceMedia`，不取消正在运行的 `sourceProbe` 任务，也不把其他片段已完成任务标 `stale`。
- T2：对已被时间线引用的既有素材仅绑定 `proxies` 或切换 `proxyOverride` 时，不触发 `ChangeDomain.sourceMedia`，并发 `sourceProbe` 正常完成且已完成任务保持非 `stale`。
- T3：对被片段 `clipA` 引用的素材 A 调用 `replaceMedia` 或 `relinkMedia` 时，触发 `ChangeDomain.sourceMedia` 且 `affectedClipIds == {'clipA'}`：携带 `targetClipId: 'clipA'` 的任务被标 `stale`，携带 `targetClipId: 'clipB'` 的任务保持非 `stale`；同时验证替换**未被时间线引用**的既有素材仍触发 `ChangeDomain.sourceMedia`，使其 `sourceId` 级素材箱代理/波形任务正确标 `stale`。
- T4：真实 `nleDocument` 前缀与复合片段覆盖：
  - 使用真实 `asset-` 前缀（经 `ProfessionalNleAdapter.compound()` 创建真实复合片段）验证：同一素材 `m1` 同时被根序列普通片段直接引用、又在复合片段内被引用时，`replaceMedia`/`relinkMedia` 产生的 `affectedClipIds` 同时包含根序列直接片段 `id`、内层 NLE 片段 `id` 与外层复合片段 `id`，且对应衍生任务与导出任务均正确标 `stale`；
  - 复合片段内使用 `asset-placeholder-m1` 占位引用且 `m1` 首次导入时，仍能命中并广播；
  - 存在环状序列引用时不死循环。
- T5：`commitExternalMediaCollection` 与 `commitBatchRelinkOfflineMedia` 仅针对源信息实际变更的条目携带 `_clips` + `nleDocument` 算出的 `affectedClipIds` 广播；验证源信息均未变化时跳过广播，且批量提交中「既有未上轨素材源信息变更」仍正常广播 `ChangeDomain.sourceMedia`。

回归必跑：
- `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
- `packages/studio_editor_ui/test/background_task_b4_e2e_workbench_test.dart`
- `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`
- `packages/studio_editor_ui/test/preview_export_consistency/queued_job_keeps_its_media_bin_uri_test.dart`
- `packages/studio_editor_ui/test/preview_export_consistency/queued_job_picture_snapshot_keeps_media_bin_uri_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
