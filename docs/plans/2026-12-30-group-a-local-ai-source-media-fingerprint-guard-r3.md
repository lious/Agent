# 组 A 规划：本地 AI 写回基线指纹补齐源媒体身份与片段区间守卫（R3）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基线 `9c20352d`）
- **修订说明（R2 → R3）**：吸收跨端 R2 独立副本复核全部 2 项必改与 2 项小修：
  1. **必改 1（消除串行排队误杀与既有回归破坏）**：不再直接比较原始 `cfg[key]`（避免初始 `null` 在前置 ASR/视觉写回同一路径后触发 `onSourceStale`，破坏串行排队与 `group_a_bg_tasks_hardening_20261230_test.dart:1107`）；改按各功能优先级计算**有效输入路径**（取 `configuredMediaPathKeys` 中首个非空去空白值，全空时回退为入口 `resolvedInputPath`；若调用方传入显式 `mediaPath` 参数，则 `configuredMediaPathKeys` 传 `const []`），仅在有效路径真正变更为不同路径时判过期。
  2. **必改 2（消除启动前提前返回的忙循环挂起）**：`_runScheduledLocalAi` 中启动前源媒体基线校验明确置于 `professional_workbench_controller.dart:5636` `runnerLaunched = true;` **之后**、`final baseline = captureBaseline();`（`:5637`）之前，确保 `onSourceStale` 提前 `return` 后外层循环命中 `if (runnerLaunched) { return; }`（`:5717`）正常结束且不挂起。
  3. **小修 1–2**：`onSourceStale` 签名改为 `void Function()?`（`professional_workbench_controller.dart` 未导入 `VoidCallback`）；抠图方法名统一修正为源码实际名称 `runLocalPortraitMatte`（`:6080`）。
- **状态**：待 4/4 审核同意（字幕导出、音频、跨端、美术设计）后编码。

---

## 1. 背景与实测缺口

`packages/studio_editor_ui/lib/professional_workbench_controller.dart` 当前通过 `_runScheduledLocalAi`（`:5570`）为 5 类本地 AI 后台任务提供并发控制与写回保护：

| 功能 | 入口方法 | 当前写回基线指纹方法 | 写回状态 |
|---|---|---|---|
| 本地 ASR 字幕 | `runLocalAsr` (`:5738`) | `_asrOwnFingerprint` (`:5514`) | `captionSegments` / `asrMediaPath` / `asrModelId` |
| 视觉跟踪 | `runLocalVisionTrack` (`:5959`) | `_visionOwnFingerprint` (`:5523`) | `visionTracks` / `visionMediaPath` / `visionModelId` |
| 人像抠图 | `runLocalPortraitMatte` (`:6080`) | `_matteOwnFingerprint` (`:5536`) | `mattingEnabled` / `mattingModelId` / `mattingMaskCount` |
| 语音增强 | `runLocalVoiceEnhance` (`:6202`) | `_voiceEnhanceOwnFingerprint` (`:5546`) | `voiceEnhanceEnabled` / `voiceEnhanceProfile` |
| 场景切点检测 | `runLocalSceneCutDetect` (`:6380`) | `_sceneCutOwnFingerprint` (`:5556`) | `sceneCutSplitPlan` / `sceneCuts` |

> 注：字幕翻译方法 `runLocalCaptionTranslate`（`:6502`）以已有字幕段文本为输入，不读取源媒体文件，本切片不改其逻辑。

存在三类缺口：
1. **业务指纹缺失源媒体身份与片段有效区间**：上述 5 个指纹仅采样目标字段，忽略目标片段源区间（`startUs`/`durationUs`/`sourceInUs`/`speed`/`assetId`）、引擎实际读取的源媒体身份以及有效输入路径变更。
2. **未绑定片段与多素材路径回退盲区**：当片段 `assetId != null` 但引擎实际读另一素材（如 `resolveAsrMediaPath()` 回退首个非空 URI 或显式路径指向素材 B），或片段 `assetId == null`（如默认会话 3 个片段）时，必须同时跟踪片段绑定素材与引擎实际输入路径对应的素材，且不得依赖位置敏感的 `session.media.first`。
3. **排队等待互斥锁期间的源媒体变更盲区**：5 个方法均在入口同步解析 `path`，而原有 `captureBaseline()` 在获取 `_acquireLocalAiMutex()` 之后才执行，排队期间发生 `replaceMedia`/`relinkMedia` 会导致旧路径推理结果污染新源媒体；同时启动前若提前返回而未置位 `runnerLaunched = true`，会导致外层循环无限重试挂起。

---

## 2. 边界与约束

1. **允许改动文件**：
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（仅限本地 AI 源媒体/片段指纹辅助方法、`_runScheduledLocalAi` 入口源基线双校验与 5 个本地 AI 入口接线）
   - 新增独立测试文件：`packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`
2. **严禁改动**：
   - 不改动既有测试文件（全部原样复跑，包括 `group_a_bg_tasks_hardening_20261230_test.dart`）。
   - 不改动 UI 布局、不引入 `dart:io`、不触碰 `AUTO_CLOSE_NOT_INVENTED` / `permanentHonestyLocks` / `SPEED_NEST_RUNTIME_CLOSED`。
   - 不将无关状态（代理路径、代理状态、重命名/标签、其他片段编辑、无关新素材导入、`putMedia` 队尾重排、以及前置任务回写**同一**默认路径到 `asrMediaPath`/`visionMediaPath`）纳入源媒体指纹。

---

## 3. 具体设计（R3）

### 3.1 入口反查实际输入素材 ID（消除 `session.media.first` 位置敏感）

新增私有纯辅助方法 `_resolveMediaEntryIdForPath(String resolvedPath)`：
- 规范化 `target = resolvedPath.trim()`；若为空返回 `null`。
- 遍历 `session.media`：
  1. 优先匹配 `entry.source.uri.trim() == target`，命中即返回 `entry.id`。
  2. 其次匹配 `entry.proxies.any((p) => p.uri.trim() == target)`，命中即返回 `entry.id`。
- 无匹配则返回 `null`（绝不回退 `session.media.first`）。

### 3.2 单条素材源身份提取（8 项源身份字段）

新增私有纯辅助方法 `_mediaEntrySourceIdentity(String? mediaId)`：
- 当 `mediaId == null || mediaId.isEmpty` 时返回 `null`。
- 按精确 ID 查找 `session.mediaById(mediaId)`；若不存在（如素材被删除）返回 `{'id': mediaId, 'missing': true}`。
- 若存在，返回稳定键顺序的不可变 map（与 `workbench_session.dart:2019-2030` 源身份定义完全对齐）：
  ```dart
  {
    'id': entry.id,
    'type': entry.type.name,
    'offline': entry.offline,
    'sourceHash': entry.source.hash,
    'sourceUri': entry.source.uri,
    'sourceDurationUs': entry.source.durationUs,
    'sampleRate': entry.source.sampleRate,
    'channels': entry.source.channels,
  }
  ```
- **明确排除** `entry.proxies`、`entry.proxyStatus`、`entry.proxyOverride`、`entry.name`、`entry.tags`、`entry.width`/`height`/`fps` 与 `session.media` 列表顺序。

### 3.3 有效输入路径计算（消除串行排队误杀）

新增私有纯辅助方法 `_effectiveConfiguredMediaPath(Map<String, dynamic> cfg, List<String> configuredMediaPathKeys, String resolvedInputPath)`：
```dart
String _effectiveConfiguredMediaPath(
  Map<String, dynamic> cfg,
  List<String> configuredMediaPathKeys,
  String resolvedInputPath,
) {
  for (final key in configuredMediaPathKeys) {
    final raw = cfg[key]?.toString().trim();
    if (raw != null && raw.isNotEmpty) {
      return raw;
    }
  }
  return resolvedInputPath.trim();
}
```
- **行为验证**：
  - 初始 `cfg` 为空、入口解析 `resolvedInputPath = '/a.mp4'` → 入口有效路径为 `'/a.mp4'`。
  - 串行排队时前置 ASR 完成并回写 `cfg['asrMediaPath'] = '/a.mp4'` → 后续抠图/语音增强/视觉/场景切点校验有效路径仍为 `'/a.mp4'` → **不误杀**，`group_a_bg_tasks_hardening_20261230_test.dart:1107` 保持通过。
  - 若运行/排队期间配置被改为另一路径（如 `cfg['visionMediaPath'] = '/b.mp4'`）→ 有效路径变为 `'/b.mp4' != '/a.mp4'` → **正确判过期丢弃**。
  - 若调用方显式传入非空 `mediaPath` 参数，各入口传 `configuredMediaPathKeys: const []`，有效路径始终钉住该显式 `resolvedInputPath`，不受前置任务回写 `asrMediaPath`/`visionMediaPath` 干扰。

### 3.4 统一源媒体与片段区间指纹辅助方法

新增私有纯辅助方法 `_localAiSourceFingerprint`：
```dart
String _localAiSourceFingerprint(
  String clipId, {
  required String resolvedInputPath,
  required String? resolvedInputMediaId,
  List<String> configuredMediaPathKeys = const [],
})
```
使用 `jsonEncode` 序列化稳定键值结构：
1. `clip`：按 `clipId` 查找当前 `TimelineClip? target`：
   - 片段不存在（被删除）→ `null`。
   - 片段存在 → `{'id': target.id, 'assetId': target.assetId, 'startUs': target.startUs, 'durationUs': target.durationUs, 'sourceInUs': target.sourceInUs, 'speed': target.speed}`。
2. `clipMedia`：`_mediaEntrySourceIdentity(target?.assetId)`。
3. `inputMedia`：`_mediaEntrySourceIdentity(resolvedInputMediaId)`（与 `clipMedia` 独立记录，覆盖 `[A, B]` 多素材与显式路径指向另一素材场景）。
4. `inputPath`：`resolvedInputPath.trim()`。
5. `effectiveInputPath`：`_effectiveConfiguredMediaPath(_sessionAiConfig(), configuredMediaPathKeys, resolvedInputPath)`。

### 3.5 `_runScheduledLocalAi` 入口源基线双校验（闭合排队窗口 + 无忙循环挂起）

在 `_runScheduledLocalAi`（`:5570`）新增两个可选命名参数（全兼容现有签名，不使用 `VoidCallback`）：
```dart
String Function()? captureSourceBaseline,
void Function()? onSourceStale,
```
执行语义（严格对应 `professional_workbench_controller.dart:5600-5727`）：
1. **入口捕获（互斥锁/导出排队之前）**：在 `_runScheduledLocalAi` 顶部同步执行：
   ```dart
   final entrySourceBaseline = captureSourceBaseline?.call();
   ```
2. **获取互斥锁后、`runnerLaunched = true` 之后、`runRunner()` 之前校验**：
   紧接 `:5636` `runnerLaunched = true;` 之后、`:5637` `final baseline = captureBaseline();` 之前：
   ```dart
   runnerLaunched = true;
   if (captureSourceBaseline != null &&
       captureSourceBaseline() != entrySourceBaseline) {
     if (!writebackHandled) {
       writebackHandled = true;
       onSourceStale?.call();
     }
     return;
   }
   final baseline = captureBaseline();
   ```
   - `finally { release(); }` 正常释放互斥锁；
   - 外层 `while (true)` 命中 `:5717` `if (runnerLaunched) { return; }` 立即结束，任务 `Future` 干净完成，**绝不忙循环挂起**；
   - 不调用 `runRunner()`，避免用旧路径白跑引擎推理。
3. **写回前校验**：在 `runRunner()` 完成后的 `handleWriteback` 门控中（`:5642-5649`），在调用 `handleWriteback` 前再次检查 `captureSourceBaseline != null && captureSourceBaseline() != entrySourceBaseline`；若已变更则调用 `onSourceStale?.call()` 并跳过 `handleWriteback`。
4. **原有 `captureBaseline()` 保持启动时捕获**：保留既有业务状态基线在拿到互斥锁启动时捕获，不误杀同片段串行排队的合法任务。

### 3.6 5 个本地 AI 入口接线

| 入口方法 | 显式参数为空时的 `configuredMediaPathKeys` | 显式参数非空时 | `onSourceStale` 行为 |
|---|---|---|---|
| `runLocalAsr` | `const ['asrMediaPath']` | `const []` | `staleDiscarded = true`（不写回，返回 stale 状态提示，不覆盖现有字幕与 `asrMediaPath`） |
| `runLocalVisionTrack` | `const ['visionMediaPath', 'asrMediaPath']` | `const []` | `staleDiscarded = true`（不写回，返回 stale 状态提示，不覆盖现有轨道与 `visionMediaPath`） |
| `runLocalPortraitMatte` | `const ['visionMediaPath', 'asrMediaPath']` | `const []` | `staleDiscarded = true`（不写回，返回 stale 状态提示） |
| `runLocalVoiceEnhance` | `const ['asrMediaPath']` | `const []` | `staleDiscarded = true`（不写回，返回 stale 状态提示） |
| `runLocalSceneCutDetect` | `const ['visionMediaPath', 'asrMediaPath']` | `const []` | `staleDiscarded = true`（不写回，返回 stale 状态提示） |

- 每个入口在解析 `path` 后同步计算 `final resolvedInputMediaId = _resolveMediaEntryIdForPath(path);`，并构造闭包 `captureSourceBaseline: () => _localAiSourceFingerprint(startClipId, resolvedInputPath: path, resolvedInputMediaId: resolvedInputMediaId, configuredMediaPathKeys: mediaPathKeys)`。
- 5 个 `_*OwnFingerprint` 保持原业务字段指纹职责不变，与 `captureSourceBaseline` 正交配合。

---

## 4. 测试与验证计划

新增 `packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`：
- **T1（运行中 `replaceMedia` / `relinkMedia` 写回拦截）**：
  - ASR / 视觉跟踪 / 人像抠图 / 语音增强 / 场景切点 5 类任务运行期间发生 `replaceMedia`（或离线 `relinkMedia`）→ 旧结果全部丢弃，不污染新源媒体，且任务 `Future` 正常结束。
- **T2（多素材 `[A, B]` 与显式路径指向另一素材）**：
  - 素材箱 `[A, B]`、目标片段绑定 `B`、ASR 实际读取 `A` → 运行中 `replaceMedia(A)` 后丢弃旧结果；
  - 目标片段绑定 `A`、显式 `asrMediaPath` 指向 `B` → 运行中 `replaceMedia(B)` 后丢弃旧结果。
- **T3（片段区间 / 变速 / 删除变更拦截）**：
  - 运行中修改 `sourceInUs`/`durationUs`、修改 `speed`（变速）或删除目标片段 → 旧结果全部丢弃。
- **T4（排队等待互斥锁期间源媒体变更 + 无挂起断言）**：
  - 导出或前置任务占用互斥锁期间，后续 ASR/抠图已入队等待；排队期间对输入素材执行 `replaceMedia` → 解锁后跳过 `runRunner()`（引擎调用计数为 0）、直接丢弃且任务 `Future` 在有限时间内正常结束（无忙循环挂起）。
- **T5（默认路径串行排队不误杀）**：
  - 初始 `cfg` 为空，ASR 运行期间排入 `runLocalPortraitMatte`、`runLocalVoiceEnhance`、`runLocalSceneCutDetect`；ASR 完成并回写同一 `asrMediaPath` 后，后续排队任务全部正常执行并写回。
- **T6（场景切点 `visionMediaPath` 变更拦截）**：
  - `runLocalSceneCutDetect` 运行期间修改 `visionMediaPath` 指向新路径 → 旧切点结果被丢弃，不写入 `sceneCutSplitPlan`。
- **T7（非源变更免疫：无误丢弃）**：
  - 未绑定片段（`assetId == null`）在运行中切换首个素材 `proxyOverride`（触发 `putMedia` 移至队尾改变 `session.media.first`）→ ASR 有效结果正常写回；
  - 空素材箱 + 显式 `mediaPath` 运行中首次导入无关素材 → 有效结果正常写回；
  - 绑定片段运行中仅更新 `proxyStatus` / `name` / `tags` 或编辑无关片段 → 有效结果正常写回。

**必跑回归测试（全部原样不改）**：
- `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`（含 `:1107` 串行排队用例）
- `packages/studio_editor_ui/test/group_a_putmedia_invalidation_scope_20261230_test.dart`
- `packages/studio_editor_ui/test/b4_e2e_workbench_20261227_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `flutter analyze packages/studio_editor_ui/lib/professional_workbench_controller.dart packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`
