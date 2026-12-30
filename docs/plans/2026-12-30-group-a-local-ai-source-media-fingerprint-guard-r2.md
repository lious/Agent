# 组 A：本地 AI 写回基线指纹补齐源媒体身份与片段区间守卫（R2）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `436483c6e47d103a704fad89d045bf40d6f2d4c1`）
- **归属**：组 A #4（后台任务中心：改前面是否重算后面 / 防陈旧结果写回）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R1 → R2 修订摘要**（闭合跨端 4 项必改 + 字幕导出 2 项必改 + 音频 2 项必改 + 全部非阻塞建议）：
  1. **[多素材实际输入源跟踪]** 在 5 个媒体类 AI 入口解析出传给引擎的 `resolvedInputPath` 时，同步按 `m.source.uri == path || m.proxies.any((p) => p.uri == path)` 反查并锁定 `resolvedInputMediaId`；源媒体指纹同时纳入目标片段绑定的 `clipMedia` 与引擎实际读取的 `inputMedia`（覆盖多素材箱 `[A, B]` 片段绑 `B` 引擎读 `A`、或显式 `asrMediaPath`/`visionMediaPath` 指向 `B` 后替换 `B` 的场景）。
  2. **[彻底移除 `session.media.first` 位置敏感回退]** `target.assetId == null` 时绝不回退取 `session.media.first`；而是按入口锁定的 `resolvedInputMediaId` 精确查找（若显式路径不在素材箱中则 `resolvedInputMediaId == null`，仅钉住路径本身），彻底免疫 `putMedia` 队尾重排与空素材箱导入无关素材导致的误丢弃。
  3. **[场景切点补全路径覆盖键]** `runLocalSceneCutDetect` 同步传入 `configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath']`。
  4. **[入口捕获源媒体基线，闭合排队等待窗口]** `_runScheduledLocalAi` 新增可选参数 `captureSourceBaseline` 与 `onSourceStale`：在调用入口（`coordinator.runScheduled` / 互斥锁排队**之前**）同步捕获 `entrySourceBaseline`（原有业务字段 `captureBaseline` 保持在获取互斥锁启动时捕获，避免串行排队任务互相误杀），并在获取互斥锁后调用 `runRunner()` **之前**与 `handleWriteback` **之前**两次校验；若排队期间源媒体已变，直接丢弃且不再白跑旧路径推理。
  5. **[流参数对齐 & 用例完善]** `_mediaEntrySourceIdentity` 完整纳入 `id`、`type`、`offline`、`sourceHash`、`sourceUri`、`sourceDurationUs`、`sampleRate`、`channels`（与 `workbench_session.dart` 源身份定义 100% 一致）；修正文案中字幕翻译方法名为 `runLocalCaptionTranslate`（`:6502`）；测试补齐多素材、排队期 `replaceMedia`、`relinkMedia`、变速、删除片段、未绑定片段切换 `proxyOverride` 及空箱显式路径导入无关素材用例。

## 1. 背景与已复现问题

在 `packages/studio_editor_ui/lib/professional_workbench_controller.dart` 中，5 个基于源媒体的本地 AI 后台任务（`runLocalWhisperAsr`、`runLocalVisionTrack`、`runLocalPortraitMatting`、`runLocalVoiceEnhance`、`runLocalSceneCutDetect`）均在入口解析媒体路径后经 `_runScheduledLocalAi` 排队并在拿到 `_localAiMutex` 后捕获业务字段基线、运行推理并写回，但存在四类源媒体漏检：

1. **业务基线未覆盖源媒体身份与片段区间**：`_asrOwnFingerprint`、`_visionOwnFingerprint`、`_mattingOwnFingerprint`、`_voiceEnhanceOwnFingerprint` 未包含片段源区间（`assetId`/`sourceInUs`/`durationUs`/`rate`）与素材源身份；`_sceneCutOwnFingerprint` 漏了 `sourceHash`/`uri`/`rate` 及 `visionMediaPath`/`asrMediaPath`。
2. **引擎实际读取的素材可能与 `targetClip.assetId` 不同**：`resolveAsrMediaPath()` / `resolveVisionMediaPath()` 在无显式配置时取 `session.mediaSources.values` 首个非空 URI，或显式路径指向素材箱内另一素材，仅看 `targetClip.assetId` 会漏掉对引擎实际输入素材的 `replaceMedia`。
3. **排队等待导出/互斥锁期间的源变更漏检**：入口已捕获旧 `path`，若基线等到获取互斥锁时才捕获，排队期间替换素材会导致引擎用旧路径跑完后仍通过基线校验写入新素材。
4. **不能误杀合法并发操作**：导入无关素材、绑定代理（`proxies`）或切换 `proxyOverride`（会触发 `putMedia` 将条目挪到 `_media` 队尾）时，源媒体本身未变，不得误丢弃正在进行的 AI 写回。

## 2. 目标与边界

### 2.1 目标
- 为 5 个基于源媒体的本地 AI 任务统一接入**入口级源媒体基线守卫**（`captureSourceBaseline` + `onSourceStale`），覆盖：
  - 目标片段区间：`assetId`、`sourceInUs`、`durationUs`、`rate`（片段被删返回 `'missing'`）
  - 目标片段绑定素材 `clipMedia`（按 `target.assetId` 精确查找）与引擎实际读取素材 `inputMedia`（按入口 `resolvedInputPath` 锁定 `resolvedInputMediaId` 后精确查找）的 8 项源身份字段：`id`、`type`、`offline`、`sourceHash`、`sourceUri`、`sourceDurationUs`、`sampleRate`、`channels`
  - 入口解析路径 `resolvedInputPath` 与对应显式配置覆盖键（ASR/语音增强：`['asrMediaPath']`；视觉追踪/人像抠图/场景切点：`['visionMediaPath', 'asrMediaPath']`）
- 排队等待互斥锁/导出阻塞期间若源媒体变更，拿到互斥锁后直接丢弃、**不启动**旧路径 `runRunner()`；推理进行期间若源媒体变更，写回前直接丢弃、不提交撤销栈。
- 运行期间导入无关素材（含空素材箱配显式路径场景）、绑定代理（`proxies`）或切换 `proxyOverride`（含 `_media` 队尾重排）时，源媒体基线保持不变，有效写回不受影响。
- 第 6 个本地 AI（字幕翻译 `runLocalCaptionTranslate`，`:6502`）仅依赖 `sentSourceText`，不传 `captureSourceBaseline`，保持不变。

### 2.2 明确不做的事（边界）
- 不改动 `packages/studio_media_cache` 调度器或 `workbench_session.dart`；
- 不改动任何现有测试文件、诚实性门禁或 UI 布局，不引入 `dart:io`。

## 3. 具体设计（仅改 1 个产品文件：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`）

1. **新增私有纯函数**（位于 `:5500` 附近）：
   ```dart
   String? _resolveMediaEntryIdForPath(String? path) {
     if (path == null || path.isEmpty) return null;
     for (final m in session.media) {
       if (m.source.uri == path || m.proxies.any((p) => p.uri == path)) {
         return m.id;
       }
     }
     return null;
   }

   MediaBinEntry? _findMediaEntryById(String? mediaId) {
     if (mediaId == null || mediaId.isEmpty) return null;
     for (final m in session.media) {
       if (m.id == mediaId || m.source.assetId == mediaId) {
         return m;
       }
     }
     return null;
   }

   Map<String, Object?> _mediaEntrySourceIdentity(MediaBinEntry entry) =>
       <String, Object?>{
         'id': entry.id,
         'type': entry.type.name,
         'offline': entry.offline,
         'sourceHash': entry.source.sourceHash,
         'sourceUri': entry.source.uri,
         'sourceDurationUs': entry.source.durationUs,
         'sampleRate': entry.source.sampleRate,
         'channels': entry.source.channels,
       };

   String _clipSourceMediaFingerprint(
     String targetClipId, {
     required String? resolvedInputPath,
     required String? resolvedInputMediaId,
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
       return 'missing';
     }
     final clipMedia = _findMediaEntryById(target.assetId);
     final inputMedia = _findMediaEntryById(resolvedInputMediaId);
     final cfg = _previewClipConfig(targetClipId);
     return jsonEncode(<String, Object?>{
       'assetId': target.assetId,
       'sourceInUs': target.sourceInUs,
       'durationUs': target.durationUs,
       'rate': target.rate,
       'resolvedInputPath': resolvedInputPath,
       'resolvedInputMediaId': resolvedInputMediaId,
       if (clipMedia != null) 'clipMedia': _mediaEntrySourceIdentity(clipMedia),
       if (inputMedia != null)
         'inputMedia': _mediaEntrySourceIdentity(inputMedia),
       for (final key in configuredMediaPathKeys) key: cfg[key],
     });
   }
   ```
2. **扩展 `_runScheduledLocalAi<T>`（`:5564-5660`）**：
   - 新增两个可选参数：
     - `String Function()? captureSourceBaseline`
     - `VoidCallback? onSourceStale`
   - 在 `_runScheduledLocalAi` 入口处（`coordinator.runScheduled` 之前）同步捕获：
     ```dart
     final entrySourceBaseline = captureSourceBaseline?.call();
     ```
   - 在 `launchExecution()` 获取 `_acquireLocalAiMutex()` 并通过取消/代际校验后、调用 `runRunner()` **之前**：
     ```dart
     if (captureSourceBaseline != null &&
         captureSourceBaseline() != entrySourceBaseline) {
       onSourceStale?.call();
       return;
     }
     ```
   - 在 `await runRunner()` 成功返回后、调用 `handleWriteback` **之前**：
     ```dart
     if (!writebackHandled) {
       writebackHandled = true;
       if (captureSourceBaseline != null &&
           captureSourceBaseline() != entrySourceBaseline) {
         onSourceStale?.call();
       } else {
         handleWriteback(result, baseline, () {
           final latest = latestToken;
           return isTrueBackgroundTaskCancelReason(latest?.reason) ||
               isCanceledOrStale();
         });
       }
     }
     ```
   - 原有 `captureBaseline()`（业务字段基线）保持在获取互斥锁后启动时捕获不变。
3. **5 个媒体类本地 AI 入口统一接入**：
   - `runLocalWhisperAsr`：解析 `path` 后计算 `resolvedInputMediaId = _resolveMediaEntryIdForPath(path)`，传入 `captureSourceBaseline: () => _clipSourceMediaFingerprint(startClipId, resolvedInputPath: path, resolvedInputMediaId: resolvedInputMediaId, configuredMediaPathKeys: const ['asrMediaPath'])` 及 `onSourceStale`（写 `asrNote = '源媒体或片段区间已变更，本地 Whisper 结果已丢弃'; status(asrNote!);`）。
   - `runLocalVisionTrack`：同上，`configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath']`，`onSourceStale` 更新 `visionNote` 并 `status(...)`。
   - `runLocalPortraitMatting`：同上，`configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath']`，`onSourceStale` 更新 `mattingNote` 并 `status(...)`。
   - `runLocalVoiceEnhance`：同上，`configuredMediaPathKeys: const ['asrMediaPath']`，`onSourceStale` 更新 `voiceEnhanceNote` 并 `status(...)`。
   - `runLocalSceneCutDetect`：同上，`configuredMediaPathKeys: const ['visionMediaPath', 'asrMediaPath']`，`onSourceStale` 更新 `sceneCutNote` 并 `status(...)`。
   - `runLocalCaptionTranslate`（`:6502`）：不传 `captureSourceBaseline`，保持不变。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart，零 `dart:io`，六端行为一致；不依赖 `_media` 列表顺序，对 `putMedia` 队尾重排免疫。
- **音频**：语音增强与本地 Whisper ASR 覆盖 `sampleRate`/`channels`/源哈希/路径/片段区间与排队等待窗口，旧音频结果绝不污染新素材；代理绑定与无关导入不误丢弃。
- **字幕导出**：ASR 与场景切点均精确校验 `asrMediaPath`/`visionMediaPath` 与实际读取素材；`runLocalCaptionTranslate` 不受影响。
- **美术设计**：视觉追踪、人像抠图与场景切点在源替换、重链、裁切、变速或删片后准确丢弃陈旧写回并展示清晰中文提示，不改动 UI 布局。

## 5. 测试计划（仅新增 1 个测试文件，不改现有测试）

新增 `packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`：
- T1（ASR + 多素材 + 非误杀）：
  - 运行 ASR 期间对目标片段素材执行 `replaceMedia` / `relinkMedia` / 变速 / 删除片段 → 结果丢弃、不写入；
  - 多素材箱 `[A, B]`、目标片段绑 `B` 但 ASR 实际读 `A`，运行中 `replaceMedia(A)` → 结果丢弃；片段绑 `A`、`asrMediaPath` 指 `B`，运行中 `replaceMedia(B)` → 结果丢弃；
  - 未绑定素材片段（`assetId == null`）在素材箱 `[A, B]` 切换 `A` 的 `proxyOverride` 或绑定代理（触发 `_media` 队尾重排）→ ASR 正常写回；
  - 空素材箱配显式 `mediaPath` 运行 ASR 期间导入无关新素材 → ASR 正常写回。
- T2（排队等待窗口）：导出阻塞或前序 AI 占用互斥锁导致 ASR 排队期间执行 `replaceMedia` → 拿到互斥锁后直接丢弃、**不调用** `runRunner()`、不写入新素材。
- T3（语音增强）：运行期间执行 `replaceMedia` 或裁切目标片段 → 丢弃；仅绑定代理 → 正常写回。
- T4（视觉追踪 & 人像抠图）：运行期间执行 `replaceMedia` 或修改 `visionMediaPath` → 丢弃。
- T5（场景切点检测）：运行期间执行 `replaceMedia`（保留同 `assetId`/`sourceInUs`/`durationUs`）或修改 `visionMediaPath`/`asrMediaPath` → 丢弃，不再误切新视频。

回归必跑：
- `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
- `packages/studio_editor_ui/test/group_a_step3_t22_t23_workbench_20261228_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
