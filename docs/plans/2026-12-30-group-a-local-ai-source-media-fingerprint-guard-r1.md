# 组 A：本地 AI 写回基线指纹补齐源媒体身份与片段区间守卫（R1）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `204108720dddc39a7d1617f3f80660d3db9e55f7`）
- **归属**：组 A #4（后台任务中心：改前面是否重算后面 / 防陈旧结果写回）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）

## 1. 背景与已复现问题

在 `packages/studio_editor_ui/lib/professional_workbench_controller.dart:5501-5555` 中，5 个基于源媒体的本地 AI 后台任务均通过 `_runScheduledLocalAi` 捕获 `captureBaseline` 指纹并在写回前校验是否变更，但存在源媒体与片段区间漏检：

1. `_asrOwnFingerprint`（`:5501-5510`）：仅校验字幕文本与 `asrWords`/`asrLanguage`/`asrModel`，未包含目标片段的源媒体（`sourceHash`/`uri`/`sourceDurationUs`/`offline`）、`asrMediaPath` 或片段源区间（`assetId`/`sourceInUs`/`durationUs`/`rate`）。若运行期间用户对同 `assetId` 执行 `replaceMedia` 替换源文件、或裁切/变速目标片段，旧源文件的转写结果仍会写回新素材。
2. `_visionOwnFingerprint`（`:5512-5519`）、`_mattingOwnFingerprint`（`:5521-5529`）、`_voiceEnhanceOwnFingerprint`（`:5531-5539`）：仅校验各自的面板参数字段，同样未包含源媒体身份、`visionMediaPath`/`asrMediaPath` 与片段源区间。
3. `_sceneCutOwnFingerprint`（`:5541-5555`）：校验了 `assetId`/`sourceInUs`/`durationUs`，但漏掉了 `sourceHash`/`uri`/`sourceDurationUs`/`offline`/`rate`；当 `replaceMedia` 保留同 `assetId` 替换视频内容时，旧视频的切点仍会写回新视频。

与此同时，不能简单把调度器的 `job.stale` 直接当成写回取消条件（否则导入无关素材等不相关事件也会误杀推理）；应在每个本地 AI 的自身基线指纹中精准纳入目标片段的源媒体身份与源区间。

## 2. 目标与边界

### 2.1 目标
- 为 5 个基于源媒体的本地 AI 写回基线指纹（`_asrOwnFingerprint`、`_visionOwnFingerprint`、`_mattingOwnFingerprint`、`_voiceEnhanceOwnFingerprint`、`_sceneCutOwnFingerprint`）统一并入目标片段的源媒体身份与源区间快照：
  - `assetId`、`sourceInUs`、`durationUs`、`rate`
  - 关联素材箱条目的 `mediaId`、`sourceHash`、`sourceUri`、`sourceDurationUs`、`mediaOffline`
  - 对应的显式媒体路径覆盖键（ASR/语音增强为 `asrMediaPath`，视觉追踪为 `visionMediaPath` 与 `asrMediaPath`，抠图为 `visionMediaPath` 与 `asrMediaPath`）
- 确保：
  - 运行期间对目标片段执行 `replaceMedia`、`relinkMedia`（源路径/哈希变更）、修改 `asrMediaPath`/`visionMediaPath`、或裁切/变速目标片段时，旧推理结果被准确丢弃、不写入撤销栈也不污染新素材；
  - 运行期间导入无关素材、为目标素材绑定代理（`proxies`）或切换 `proxyOverride` 时，指纹保持不变，AI 写回不受干扰。
- 第 6 个本地 AI（字幕翻译 `runLocalCaptionTranslation`）仅依赖已发送的 `sentSourceText`，不读音视频文件，保持不变。

### 2.2 明确不做的事（边界）
- 不改动 `packages/studio_media_cache` 调度器或 `workbench_session.dart`；
- 不改动任何现有测试文件、诚实性门禁或 UI 布局，不引入 `dart:io`。

## 3. 具体设计（仅改 1 个产品文件：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`）

1. **新增私有纯函数 `_clipSourceMediaFingerprint`**（位于 `:5500` 附近）：
   ```dart
   Map<String, Object?> _clipSourceMediaFingerprint(
     String targetClipId, {
     List<String> configuredMediaPathKeys = const [],
   }) {
     WorkbenchClip? target;
     for (final c in session.clips) {
       if (c.id == targetClipId) {
         target = c;
         break;
       }
     }
     if (target == null) {
       return const <String, Object?>{'clipMissing': true};
     }
     final assetId = target.assetId;
     MediaBinEntry? mediaEntry;
     if (assetId != null) {
       for (final m in session.media) {
         if (m.id == assetId || m.source.assetId == assetId) {
           mediaEntry = m;
           break;
         }
       }
     } else if (session.media.isNotEmpty) {
       mediaEntry = session.media.first;
     }
     final cfg = _previewClipConfig(targetClipId);
     return <String, Object?>{
       'assetId': assetId,
       'sourceInUs': target.sourceInUs,
       'durationUs': target.durationUs,
       'rate': target.rate,
       if (mediaEntry != null) ...<String, Object?>{
         'mediaId': mediaEntry.id,
         'sourceHash': mediaEntry.source.sourceHash,
         'sourceUri': mediaEntry.source.uri,
         'sourceDurationUs': mediaEntry.source.durationUs,
         'mediaOffline': mediaEntry.offline,
       },
       for (final key in configuredMediaPathKeys) key: cfg[key],
     };
   }
   ```
2. **接入 5 处指纹函数**：
   - `_asrOwnFingerprint(targetClipId)`：并入 `'sourceMedia': _clipSourceMediaFingerprint(targetClipId, configuredMediaPathKeys: const ['asrMediaPath'])`。
   - `_visionOwnFingerprint(targetClipId)`：并入 `'sourceMedia': _clipSourceMediaFingerprint(targetClipId, configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath'])`。
   - `_mattingOwnFingerprint(targetClipId)`：并入 `'sourceMedia': _clipSourceMediaFingerprint(targetClipId, configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath'])`。
   - `_voiceEnhanceOwnFingerprint(targetClipId)`：并入 `'sourceMedia': _clipSourceMediaFingerprint(targetClipId, configuredMediaPathKeys: const ['asrMediaPath'])`。
   - `_sceneCutOwnFingerprint(targetClipId)`：直接返回 `jsonEncode(_clipSourceMediaFingerprint(targetClipId))`（当片段缺失时返回 `'missing'` 保持原样）。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart，零 `dart:io`，六端行为一致。
- **音频**：语音增强与本地 Whisper ASR 在运行期间遇到 `replaceMedia` / 裁切 / 变速 / `asrMediaPath` 变更时不会把旧音频结果误写到新素材；绑定代理或导入无关素材不误丢弃。
- **字幕导出**：本地 Whisper ASR 不会将旧源视频字幕写入替换后的新视频；字幕翻译仅依赖源文本不受影响。
- **美术设计**：视觉追踪、人像抠图与场景切点检测在源视频替换或裁切后不再把旧画面结果写回新片段，UI 状态提示与既有丢弃文案保持一致。

## 5. 测试计划（仅新增 1 个测试文件，不改现有测试）

新增 `packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`：
- T1（ASR）：运行本地 Whisper ASR 期间执行 `replaceMedia` 替换同 `assetId` 源文件 → 结果被丢弃、不写入 `primaryText`/`asrWords`；而运行期间仅绑定代理或导入无关新素材 → ASR 正常写回。
- T2（语音增强）：运行本地语音增强期间执行 `replaceMedia` 或裁切目标片段 → 结果被丢弃；仅绑定代理 → 正常写回。
- T3（视觉追踪 & 人像抠图）：运行期间执行 `replaceMedia` 或修改 `visionMediaPath` → 结果被丢弃。
- T4（场景切点检测）：运行期间执行 `replaceMedia`（保持同 `assetId`、`sourceInUs`、`durationUs` 仅替换 `sourceHash`/`uri`）→ 结果被丢弃，不再误切新视频。

回归必跑：
- `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
- `packages/studio_editor_ui/test/group_a_step3_t22_t23_workbench_20261228_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
