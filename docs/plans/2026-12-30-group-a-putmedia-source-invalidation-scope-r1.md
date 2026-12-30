# 组 A：`putMedia` / 批量重链 / 外部收纳精准收敛 `ChangeDomain.sourceMedia` 失效范围（R1）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `e70c3d6b56bee110b8baa8b1617cc8b1dbe385e8`）
- **归属**：组 A #4（后台任务中心：改前面是否重算后面、互斥与并发安全、避免误取消正在运行的用户任务）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）

## 1. 背景与已复现问题

只读审计与复现发现，`WorkbenchSession.putMedia(MediaBinEntry entry)`（`packages/studio_editor_ui/lib/workbench_session.dart:2011-2019`）每次被调用都会无条件全工程广播 `notifyProjectChanged(domain: ChangeDomain.sourceMedia)`（且 `affectedClipIds` 为空集合，被调度器解释为全工程失效）：

1. **导入新素材误杀并发任务**：素材箱导入一个全新素材（`media_bin_panel.dart:436`，此前 `_media` 中不存在且时间线上尚无片段引用它），却触发全工程 `sourceMedia` 失效，直接取消并发中的其他导入/重链/收纳（`sourceProbe`）、胶片条与波形任务，并把全工程已完成的代理、ASR、语音增强、场景切点与导出任务全部标为 `stale`。
2. **仅绑定代理或切换代理模式误杀全工程**：生成代理后写回 `proxies`（`media_bin_panel.dart:645-649`）或切换单素材 `proxyOverride`（`media_bin_panel.dart:959-964`）时，源媒体的 `assetId`/`sourceHash`/`uri`/`durationUs`/`sampleRate`/`channels`/`offline`/`type` 均未变化，却依然全工程广播 `ChangeDomain.sourceMedia`，导致并发导入/重链被取消、所有已完成 AI/导出任务无故失效。
3. **重链/替换单个素材时波及无关片段**：`relinkMedia`（`:2024`）、`replaceMedia`（`:2067`）、`commitExternalMediaCollection`（`:1865`）与 `commitBatchRelinkOfflineMedia`（`:2193`）均未传递 `affectedClipIds`，导致替换/重链素材 A 时把仅引用素材 B 的片段任务也一并标为 `stale` 或取消。

## 2. 目标与边界

### 2.1 目标
- 导入未被时间线引用的新素材、或仅更新既有素材的 `proxies` / `proxyOverride` / `name` / `tags`（源媒体身份、路径、离线状态、类型与音视频参数未变化）时，**不**广播 `ChangeDomain.sourceMedia`，避免误取消并发用户任务与误标 `stale`。
- 当 `putMedia`（含 `relinkMedia`、`replaceMedia`）、`commitExternalMediaCollection` 或 `commitBatchRelinkOfflineMedia` 确实改变了被时间线片段引用的素材源信息时，**仅**携带真正引用该素材的时间线片段集合 `affectedClipIds` 广播 `ChangeDomain.sourceMedia`（无时间线片段引用时不触发全工程失效）。
- 不改变任何 Undo/Redo 行为（`_pushUndo()` 与 `notifyListeners()` 100% 保持原样）。

### 2.2 明确不做的事（边界）
- 不修改 `packages/studio_media_cache` 中的 `InvalidationPolicy` 或 `BackgroundMediaJobScheduler`（保留既有调度器语义与测试）。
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

   Set<String> _clipIdsReferencingAssets(Set<String> assetIds) {
     if (assetIds.isEmpty) return const <String>{};
     return {
       for (final c in _clips)
         if (c.assetId != null && assetIds.contains(c.assetId)) c.id,
     };
   }
   ```
2. **收窄 `putMedia(MediaBinEntry entry)`（`:2011-2019`）**：
   - 更新 `_media` 前先查找同 `id` 的旧条目 `previous`（若存在）。
   - 执行 `_pushUndo()` 与 `_media = [..._media.where((e) => e.id != entry.id), entry];`（完全保持原有撤销与列表语义）。
   - 仅当 `previous == null || !_mediaSourceIdentityUnchanged(previous, entry)` 时，计算 `final affectedClipIds = _clipIdsReferencingAssets({entry.id});`；仅当 `affectedClipIds.isNotEmpty` 时调用：
     ```dart
     notifyProjectChanged(
       domain: ChangeDomain.sourceMedia,
       affectedClipIds: affectedClipIds,
       reason: 'media_updated:${entry.id}',
     );
     ```
   - 照常调用 `notifyListeners();`。
3. **同步收窄 `commitExternalMediaCollection`（`:1865`）与 `commitBatchRelinkOfflineMedia`（`:2193`）**：
   - `commitExternalMediaCollection`：仅针对实际变更的 `prepared.updates.keys` 计算 `affectedClipIds = _clipIdsReferencingAssets(prepared.updates.keys.toSet())`，仅当 `affectedClipIds.isNotEmpty` 时带 `affectedClipIds` 调用 `notifyProjectChanged`。
   - `commitBatchRelinkOfflineMedia`：仅针对 `prepared.replacements.keys` 计算 `affectedClipIds = _clipIdsReferencingAssets(prepared.replacements.keys.toSet())`，仅当 `affectedClipIds.isNotEmpty` 时带 `affectedClipIds` 调用 `notifyProjectChanged`。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart（`workbench_session.dart`），零 `dart:io`，六端行为一致；批量重链与外部收纳仅影响被引用片段，不再误杀并发导入/收纳任务。
- **音频 / 字幕导出**：导入新素材、生成代理、切换 `proxyOverride` 或替换无关素材 B 时，素材 A 上已完成或运行中的本地 Whisper ASR、语音增强、字幕翻译与导出任务不再被无故取消或标 `stale`；真正替换/重链素材 A 时，引用素材 A 的片段任务与相关导出仍按既有规则精确标 `stale`。
- **美术设计**：任务中心不再在导入素材或生成代理后大面积闪现虚假「已失效 / 已取消」红黄徽章，界面状态更准确。

## 5. 测试计划（仅新增 1 个测试文件，不改现有测试）

新增 `packages/studio_editor_ui/test/group_a_putmedia_invalidation_scope_20261230_test.dart`：
- T1：向素材箱导入新素材（无时间线片段引用）时，不触发 `ChangeDomain.sourceMedia`，不取消正在运行的 `sourceProbe` 任务，也不把其他片段已完成任务标 `stale`。
- T2：对已被时间线引用的既有素材仅绑定 `proxies` 或切换 `proxyOverride` 时，不触发 `ChangeDomain.sourceMedia`，并发 `sourceProbe` 正常完成且已完成任务保持非 `stale`。
- T3：对被片段 `clipA` 引用的素材 A 调用 `replaceMedia` 或 `relinkMedia` 时，触发 `ChangeDomain.sourceMedia` 且 `affectedClipIds == {'clipA'}`：`clipA` 的衍生任务被标 `stale`，仅引用素材 B 的 `clipB` 任务不受影响。
- T4：`commitExternalMediaCollection` 与 `commitBatchRelinkOfflineMedia` 仅影响引用被更新素材的片段；无时间线引用时不触发全工程失效。

回归必跑：
- `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
- `packages/studio_editor_ui/test/background_task_b4_e2e_workbench_test.dart`
- `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`
- `packages/studio_editor_ui/test/preview_export_consistency/queued_job_keeps_its_media_bin_uri_test.dart`
- `packages/studio_editor_ui/test/preview_export_consistency/queued_job_picture_snapshot_keeps_media_bin_uri_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
