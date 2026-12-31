# 组 A #4 后台任务中心：本地 AI 后台任务跨重启持久化与工作台右上角常驻进度提示 规划 R1

> **For agentic workers:** 规划设计阶段使用 brainstorming、writing-plans。本文件是纯规划 R1，经字幕导出、音频、跨端、美术设计 4/4 审查同意前不得编码。编码阶段在隔离工作区使用 using-git-worktrees、test-driven-development，以及 subagent-driven-development（无子代理时用 executing-plans）；测试阶段使用 verification-before-completion、systematic-debugging。

- **日期**：2027-01-01（Asia/Shanghai，UTC+8）
- **负责方**：`@啾啾`
- **工作区 / 分支**：`/workspace/studio-jiujiu-bg-task-persistence-20270101` · `jiujiu/bg-task-persistence-20270101`
- **基线**：`origin/feat/studio-foundation-20261125` @ `98a372e0`
- **状态**：纯规划 R1，待 4/4 独立只读审查；本提交仅新增 1 个 Markdown 文件，零 `.dart` 改动
- **诚实口径**：仅限云端 Linux 静态核对与后续串行测试；不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## Global Constraints

- 遵循 `docs/studio/DEVELOPMENT-PROCESS.md`：规划设计 → 审核优化 → 编码 → 测试。实现中发现规划缺口，先补充规划并重新送审。
- `studio_editor_ui` 与 `studio_media_cache` 新增代码保持 Web-safe：UI 只用 `package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`。`dart:io` 只允许出现在 `apps/studio_demo/lib/` 的桌面适配文件。
- 零弹窗：不新增 `showDialog`、`showModalBottomSheet`、`AlertDialog`、模态浮层；展开列表、确认与错误提示全部内联。
- 新增代码零 `DateTime.now`、零 `Timer.`；时间戳取 `session.backgroundSchedulerClock()`，合批用 microtask 或事件触发。
- 颜色只读 `EditingBayPalette.of(context)`；禁止新增硬编码 `Color(0x...)`。
- 所有交互控件实际热区 ≥ 48×48 dp（`EditingBayTokens.minTouch`）。
- 界面文案不使用「剪映式」字样，只在规划中说明交互对齐。
- 零字幕或标记烧录；不改字幕轨、导出渲染、音频 underrun 与跨端协议。
- 零新增依赖，不改任何 `pubspec.yaml`。
- Web 降低优先级但不删除：保持可编译，不伪造磁盘持久化或本地 AI 结果。

## 1. Studio 总清单

### 组 A（2026-12-18 五项）
1. **Undo/Redo**：包括可视化编辑历史、面板会话撤销与多步跳转。本刀的保存、恢复、清理任务记录均不产生撤销记录；恢复后应用产物仍沿用既有单步撤销。
2. **Agent 时间线路由**。
3. **跨端工程互通与归档**。
4. **后台任务中心**：本刀属于此项。后台任务按效果依赖顺序执行，上游效果变化时下游重跑。
5. **全量测试**：继续暂停，待其他功能与 UI 工作完成后恢复，避免返工。

### 组 B（四项）
1. **时间线预览与导出一致性（PEC）**：组 B #1 根序列上轨调节层 Push / Slide / Zoom 规划 `0ef9bfb1` 仍待第 4 票，本刀不碰、不编码。
2. **美术设计与商业化 UI 工作台**。
3. **音频/字幕/跨端三条专项线收口**。
4. **六端全量可视化交互测试**：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实点击、输入和面板切换用例，串联数据、逻辑、UI 展示与交互响应，按平台分别设计与断言；继续暂停。

### 2026-12-31 商业化新增条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言（`zh-CN`/`en`/`ja`/`es`/`ar`）与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本刀新增 UI 自带 5 语种与 RTL。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension/令牌层。本刀新增 UI 直接使用 M47 动态调色板。

三组完整保留，互不替代。所有功能的详细规划与实现继续对齐剪映的交互逻辑与行为习惯，技术基座对齐剪映和 Adobe，并支持扩展。Web 按用户要求降低优先级，但不删除、不标为通过。

## 2. 协作避让与认领

立项时已拉取远端 `98a372e0`，读取 `docs/plans/HANDOFF.md` 双账号分工表与切片认领表，并只读核对队友工作区。另一个账号已于 2026-12-31 23:53 交棒。本刀不修改以下文件：

| 在途切片 | 文件 | 本刀 |
| --- | --- | --- |
| M53（代码 `4a44d724`） | `agent_approval_diff_card.dart`、`qa_erase_workbench_panel.dart`、`play_presentation_host.dart`、`streaming_archive_panel.dart`、`qa_erase_workbench_panel_m17_20261225_test.dart`、`workbench_agent_qa_play_archive_skin_m53_20270101_test.dart` | 不改 |
| C44 | `caption_bilingual_export_panel.dart`、`caption_motion_import_panel.dart`、`caption_bilingual_motion_i18n.dart` 及测试 | 不改 |
| X44 | `device_pairing_panel.dart` 及测试 | 不改 |
| A42 | `audio_envelope_loudness_strip.dart`、`audio_v024_parity_diagnostics_strip.dart` 及测试 | 不改 |
| PEC `0ef9bfb1` | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 及相关测试 | 不改 |

另外不改共享 barrel、`professional_workbench_panels.dart`、`professional_workbench_controller.dart`、`workbench_session.dart`、`workbench_editing_bay_theme.dart`、`background_task_center_panel.dart`、`background_task_pipeline_panel.dart`、`export_rail_taskbar.dart`。第 7 节文件范围与上述文件零交集。

本提交按要求只写 1 个规划文件，因此认领记录写在本文件；在远端合入本刀时，由入库方把本刀「切片、第 7 节文件、待审状态」登记到 `docs/plans/HANDOFF.md`。编码前与合入前再次拉取远端并核对本表；出现新冲突则先修订规划并重审。

## 3. 现状核对：已完成、已决定与真实缺口

| 能力 | 代码证据 | 结论 |
| --- | --- | --- |
| 导出渲染队列跨重启恢复 | `apps/studio_demo/lib/main.dart:553` `_FileRenderQueueStoragePort` 写 `projectRoot/render_queue.json` 或 `unsaved-queues/<draft>.json`；`studio_desktop_shell_app.dart` `_performOpenWorkbench` 调用 `restoreRenderQueue` | **已完成，不重复实现，不改格式** |
| 效果依赖与级联重跑 | `effect_dependency_cascade.dart`、`local_ai_background_tasks.dart` 的 `_resolveUpstream`、`_reconcile`、`_rerunInOrder` | 会话内**已完成**，本刀复用 |
| 五类本地 AI 任务 | `local_ai_background_tasks.dart`：`stemSplit`、`inpaint`、`superResolution`、`tts`、`musicGeneration`，经 `BackgroundTaskCoordinator.runScheduled` 入统一队列 | **已完成**入队、取消、重试和单步撤销应用 |
| 底部任务栏 | `export_rail_taskbar.dart:1095` `ProfessionalTaskBar`，由 `buildTaskCenterSummary` 汇总，且只监听 session 和语言 store | **已完成**，保留 |
| 本地 AI 任务持久化 | `LocalAiBackgroundTaskController._tasks` 仅在内存；前一规划 `2026-12-31-group-a4-local-ai-background-tasks-wiring-r1.md` 第 10 节把它列为后续项 | **真实缺口** |
| 上游效果产物持久化 | `EffectDependencyCascadeController._syncProjectIdentity`（224 行起）在工程变化时清空 `_runtimeByNodeId`、`_registeredStagesByClip`、`_effectChainArtifactByClipAndFp` | **真实缺口**；只恢复任务而不恢复上游产物，会把下游误判为过期或上游不可用 |
| 控制器生命周期 | `local_ai_background_task_panel.dart:48-65` 面板自行创建并在卸载时 dispose 控制器 | **真实缺口**；顶栏与面板必须共用一个控制器 |
| 调度器序列化 | `BackgroundMediaJobScheduler.toJson/fromJson` 已存在，产品代码未用它落盘；闭包任务恢复到调度器后会因缺少原调用上下文失败（`task_coordinator.dart`） | 不直接恢复整个调度器，按保存的参数重新提交 |
| 调度器变更通知 | `BackgroundTaskCoordinator` 只有 `addCompletionListener`；`BackgroundMediaJobScheduler._jobs` 的写入没有统一通知 | 需补事件通知，保证顶栏实时更新 |
| 右上角常驻进度 | `2026-12-31-group-a-background-effect-dependency-cascade-r1.md` 后续路线第 1、2 项已决定要做；`desktop_workbench_shell.dart:651` `_TopBar` 尚无该入口 | **已决定但未实现** |

## 4. 方案比较

| 方案 | 做法 | 取舍 |
| --- | --- | --- |
| A. 把整个 `BackgroundMediaJobScheduler` 写入磁盘 | 保存 `toCanonicalJson()`，重开时 `fromJson` | 闭包无法序列化，缺少五类任务的完整参数和产物记录；与旧任务 ID 冲突风险高。 |
| B. 把本地 AI 任务并入 `render_queue.json` | 扩展导出队列格式 | 混淆两个已独立的队列，影响已完成的 D7 导出恢复。 |
| **C. 每个草稿独立的本地 AI 任务快照 + 会话级共享控制器（推荐）** | 单独保存任务、产物引用和效果依赖快照；先恢复上游，再核对下游 | 不动导出队列；可按任务类型扩展；符合既有 D7「未完成任务由用户决定是否重试」的安全原则。 |

推荐方案 C。

## 5. 设计

### 5.1 会话级共享控制器

在 `packages/studio_editor_ui/lib/local_ai_background_tasks.dart` 新增：

```dart
abstract final class LocalAiBackgroundTaskRegistry {
  static final Expando<LocalAiBackgroundTaskController> _shared =
      Expando<LocalAiBackgroundTaskController>('localAiBackgroundTasks');

  static LocalAiBackgroundTaskController of(DesktopWorkbenchSession session) {
    final existing = _shared[session];
    if (existing != null && !existing.isDisposed) return existing;
    final created = LocalAiBackgroundTaskController(session: session)
      .._isShared = true;
    _shared[session] = created;
    return created;
  }

  static LocalAiBackgroundTaskController? peek(DesktopWorkbenchSession session) =>
      _shared[session];

  static void release(DesktopWorkbenchSession session) {
    final c = _shared[session];
    _shared[session] = null;
    c?.dispose();
  }
}
```

- `LocalAiBackgroundTaskController` 直接构造仍保留，供既有单元测试使用。新增 `bool get isDisposed => _disposed;`。
- `LocalAiBackgroundTaskPanel` 改为取得 `LocalAiBackgroundTaskRegistry.of(widget.controller.session)`；面板卸载、切换面板或更换 session 时，只释放自己的文本编辑控制器，不 dispose 共享控制器。切换面板后任务继续运行并继续级联。
- `StudioDesktopShellAppState.dispose` 在释放 session 之前调用持久化管理器的 `detach`；该管理器刷新最后一次快照，并释放共享控制器。
- `Expando` 依赖 Dart 核心库，Web-safe。

### 5.2 存储位置与端口

新增 Web-safe 文件 `packages/studio_editor_ui/lib/local_ai_task_persistence.dart`：

```dart
enum LocalAiFileCheck { valid, missing, mismatch }

abstract interface class LocalAiTaskStoragePort {
  Future<String?> read({required String draftId});
  Future<void> write({required String draftId, required String jsonText});
  Future<String?> hashFile(String path);
  Future<LocalAiFileCheck> checkArtifact(String path, String? sha256Hex);
}

abstract final class LocalAiTaskStorageRegistry {
  // Expando<LocalAiTaskStoragePort>，与现有执行器登记表相同。
  static void register(DesktopWorkbenchSession session, LocalAiTaskStoragePort port);
  static LocalAiTaskStoragePort? of(DesktopWorkbenchSession session);
  static void unregister(DesktopWorkbenchSession session);
}
```

新增桌面文件 `apps/studio_demo/lib/linux_local_ai_task_storage.dart`，由 `apps/studio_demo/lib/main.dart` 的 `onWorkbenchSessionBound` 登记：

- 存储目录：`$root/local-ai-tasks/`，`$root` 为 `main.dart` 中现有桌面数据根目录。
- 文件名：`<sha256Hex(utf8.encode(draftId))>.json`，即对草稿 ID 的 UTF-8 字节计算 `package:studio_model_install/studio_model_install.dart` 已提供的 `sha256Hex`，避免不同 draftId 清洗后重名，也避免路径穿越。文件内容同时保存原始 `draftId` 并在读取时核对。
- 按草稿 ID 存放在应用数据目录，而不是工程目录：未保存草稿与已保存草稿使用同一位置，首次保存、更改 `projectRoot` 不需要迁移；备份和复制草稿不会因共用目录而串任务。该快照是本机派生任务记录，不进入可移植工程 JSON、跨端归档或云同步。
- 写入：同目录创建唯一临时文件（进程内递增序号 + 进程标识），`writeAsString(..., flush: true)` 后 `rename` 覆盖主文件。覆盖前若主文件存在且可解析，则复制为 `<name>.bak`。同一草稿的所有读写由全局串行队列执行。
- `hashFile`：流式读取普通文件并计算 SHA-256；不存在、目录、空文件或读取失败返回 null。`file://` URI 先转为本地路径。
- `checkArtifact`：文件缺失返回 `missing`；提供了哈希且不一致返回 `mismatch`；其余返回 `valid`。
- 快照不含图片、音频或模型二进制，只保存引用。参数中的用户文本（语音合成文本、歌词）是恢复任务所必需，仅保存在本机；不保存令牌、凭据或闭包。

### 5.3 纯 Dart JSON 格式

```json
{
  "format": "studio.localAiTasks",
  "schemaVersion": 1,
  "draftId": "draft-a",
  "revision": 12,
  "savedAt": "2027-01-01T00:00:00.000Z",
  "autoRerunEnabled": true,
  "cascade": {
    "registeredStages": {"clip-1": ["aiDenoise"]},
    "cancelledClips": [],
    "effectChainArtifacts": [
      {"clipId": "clip-1", "fingerprint": "...", "path": "...", "sha256": "..."}
    ],
    "nodes": [
      {
        "nodeId": "...",
        "clipId": "clip-1",
        "stage": "aiDenoise",
        "status": "upToDate",
        "inputFingerprint": "...",
        "dependsOn": [],
        "artifactPath": "...",
        "artifactSha256": "...",
        "upstreamArtifacts": {},
        "errorCode": null,
        "previousLastJobId": "..."
      }
    ]
  },
  "tasks": [
    {
      "recordId": "r3",
      "jobId": "旧调度器任务 ID",
      "previousRecordId": null,
      "kind": "superResolution",
      "clipId": "clip-1",
      "inputPath": null,
      "resolvedInputPath": "...",
      "params": {},
      "state": "completed",
      "progress": 1,
      "errorCode": null,
      "userCanceled": false,
      "upstreamLabel": "inpaint",
      "inputFingerprint": "...",
      "dependencyRecordIds": ["r2"],
      "cascadeNodeIds": [],
      "artifacts": [
        {"role": "image", "path": "...", "sha256": "...", "durationUs": 0, "mediaType": "image"}
      ]
    }
  ]
}
```

- `LocalAiTaskRecord` 增加稳定 `recordId`，进程间关联用它，不依赖会重新从起始值生成的调度器 jobId。恢复记录的内存 `jobId` 使用 `restored-<draft命名空间>-<recordId>`，保证与当前调度器新任务不冲突；原调度器 ID 只作历史信息。
- `LocalAiTaskState` 新增 `interrupted`（上次关闭时中断，待恢复）。所有对 `LocalAiTaskState` 的穷举 switch 同步补齐。`interrupted` 视为非活动状态，因此既有 `isTerminal` 对它返回 true。
- `LocalAiBackgroundTaskController.encodeSnapshot()` 与解码器为纯 Dart `dart:convert` 代码。保存当前草稿的全部五类任务，不保存 `draftId` 不符的记录。
- 容量上限：每草稿最多 200 条任务、JSON 最大 2 MiB。超过时只从最旧记录开始移除**已被后续记录取代**或处于 canceled/discarded 的记录，且不得移除仍被其他记录依赖的上游。若仍超限，停止写入并显示 `LOCAL_AI_PERSIST_LIMIT`，保留磁盘上的上一份快照和内存任务，提供「清除已结束记录」。
- 解码校验：格式、版本、draftId、字段类型、枚举、进度 0–1、SHA-256 格式、recordId 唯一、依赖引用存在且无环。未知的更高版本不读取、不覆盖，显示「任务记录来自较新版本」，本次会话该草稿只读保留原文件。

### 5.4 效果依赖级联的快照与恢复

在 `effect_dependency_cascade.dart` 增加两个方法。校验结果使用 `Map<String, String>`，键为文件路径，值为 `valid`、`missing`、`mismatch`，避免级联控制器反向依赖持久化文件：

```dart
Map<String, Object?> exportPersistentSnapshot();
void restorePersistentSnapshot(
  Map<String, Object?> snapshot,
  Map<String, String> fileChecks,
);
```

1. **导出**：保存已登记的 AI 阶段、用户取消过级联的片段、`_effectChainArtifactByClipAndFp` 中与当前指纹对应的效果链产物，以及已处理过的视觉效果、`aiCutout`、`aiMaskTracking`、`aiDenoise`、`localAsr` 节点。不保存预渲染和导出节点，也不恢复运行中的调度任务。哈希由持久化管理器在写盘前异步补齐，并按路径缓存；同一路径重新产出时使缓存失效。
2. **恢复顺序**：先同步工程身份，再恢复 `registeredStages`，用当前工程重建图（`_buildCurrentGraph`），按当前图 `topologicalOrder` 逐节点处理。
3. **有效节点**：片段仍存在、当前节点输入指纹等于保存指纹、所有上游节点有效、产物文件校验为 `valid`，则恢复为 `upToDate`，写回 `artifactPath` 并填充该指纹的 `completedByFingerprint`。`lastJobId` 置空，因为旧调度任务不存在。
4. **本地字幕识别**：`localAsr` 可以没有独立产物文件。若指纹一致且保存时为 `upToDate`，恢复节点状态；不重新写入字幕，保留人工编辑的字幕内容。
5. **失效节点**：指纹变化、上游失效或产物缺失时，设为 `stale` 或 `upstreamUnavailable`，清除运行态 `artifactPath`，防止 `artifactFor` 返回已不存在的文件。旧路径仍保留在快照记录中供 UI 显示失效原因。
6. **中断节点**：保存时为 `queued`/`running` 的节点恢复为 `stale`，在 UI 中计入「上次中断」。失败节点保留 `failed`。
7. 恢复过程设置抑制标志，不触发自动运行。用户之前取消的片段继续保留在 `_cancelledClips`。恢复用户的 `autoRerunEnabled` 偏好，但不调用会立即排队的 setter 副作用；在级联控制器中增加仅赋值的恢复写入。

### 5.5 打开工程与恢复时机

在 `studio_desktop_shell_app.dart` 的 `_performOpenWorkbench` 中：

1. 调用 `session.bindDraft` **之前**，若当前已加载另一个草稿，先让持久化管理器捕获并写出旧草稿快照，再关闭旧草稿的写入。写入失败时显示内联错误，并停止本次切换，与现有保存失败时留在当前草稿的行为一致。
2. 保持原有 `bindDraft`、设置 `projectRoot`、`restoreRenderQueue` 和 `restoreProjectJson` 顺序。
3. 在 `restoreProjectJson` 完成后、`_syncing = false` 附近，工程确实加载成功时，调用共享控制器的 `openDraftForPersistence(draft.id)`。加载异步进行，不阻塞工作台显示；加载期间新提交按钮暂时禁用，徽章显示「正在恢复任务记录」。
4. 若 `restoreProjectJson` 返回 false，不加载、不覆盖该草稿的任务快照，显示「工程未能恢复，任务记录已保留」。
5. 每次打开递增 `_openEpoch`。异步读取或哈希完成后，若 epoch、draftId 或 generation 不一致，丢弃结果。
6. 同一草稿、同一代次再次进入工作台且控制器仍持有该草稿时，不重复加载、不重复提交。

**切换工程时保护磁盘**：现有 `_syncProjectIdentity` 会在内存中把旧任务改为 `discarded` 并清空产物。持久化管理器必须在这之前保存旧草稿。另外，控制器在切换时只保存「切换前的最后状态」；任何晚到的旧任务回调不得写入新草稿，也不得用被清空的旧记录覆盖旧草稿已保存的快照。具体做法：持久化管理器对每个已加载草稿维护一份 `_lastDurableOrPendingSnapshot`；检测到身份变化时，只使用切换前捕获的快照，并解除该草稿的写绑定。切回原草稿时重新从磁盘读取。

**代次变化但仍是同一草稿**：同一草稿内非撤销性恢复工程快照也会推进 generation。此时重新读取该草稿最近一次快照，并按新工程内容重新核对；不得把旧记录永久写成 discarded。

**未绑定草稿**：`boundDraftId == null` 时只保留内存任务，UI 显示「打开或保存草稿后可保留任务记录」，不写入共享的兜底文件。首次从 null 绑定到草稿时，沿用现有控制器的工程切换语义，不自动把无归属任务合并进草稿。

### 5.6 恢复策略

重开工程后显示内联提示：「已恢复上次的后台任务：N 项已完成，M 项上次中断，K 项需要重新处理」。

| 保存状态 | 重开后的行为 |
| --- | --- |
| `completed`，指纹一致、依赖有效、全部产物存在且 SHA-256 一致 | 保持 `completed`，重建 `_completedByFingerprint`，可直接「添加到素材库 / 添加到时间线」。不自动写入工程。多分轨全部保留。 |
| `completed`，产物缺失或哈希不符 | 标为 `stale`，错误码 `LOCAL_AI_ARTIFACT_MISSING` 或 `LOCAL_AI_ARTIFACT_MISMATCH`；清空运行态产物，禁止应用。 |
| `completed`，上游效果或片段内容变化 | 标为 `stale`，显示「上游已变化，待重跑」。 |
| `queued` / `running` | 标为 `interrupted`，错误码 `LOCAL_AI_INTERRUPTED`，进度归零。提供「继续」和「取消任务」。 |
| `interrupted` | 保持 `interrupted`，不丢失。 |
| `stale` / `upstreamUnavailable` | 重新核对；若当前条件恢复且缓存有效可变为 `completed`，否则保留。 |
| `failed` | 保留失败及规范错误码，可手动重试。 |
| `canceled` | 保留已取消，永不自动恢复运行；可手动重试。 |
| `discarded` | 不保存为有效任务；切换草稿前保存的是切换前快照，因此不会产生此类有效记录。解码遇到该状态时忽略该条。 |
| 片段已删除 | 标为 `failed`，错误码 `LOCAL_AI_CLIP_NOT_FOUND`，禁止提交和应用，保留记录供用户清除。 |

**默认不在打开工程的瞬间自动启动模型**，与剪映重开草稿后提示异常中断、以及 Adobe Media Encoder 不静默重复执行的保守恢复方式一致。重开后立即显示恢复提示，用户点一次「继续全部」即可按依赖顺序续跑。这样打开工程不会突然占满 CPU，也不会重复生成。后续同一会话中的上游编辑，仍按既有 `autoRerunEnabled` 自动级联：上游变化时，已完成的下游标为过期，自动重跑开启时按依赖顺序重跑；对仍处于 `interrupted` 且用户尚未继续的任务，只更新其过期标记，等待用户点击继续。

**从当前任务起点重新执行**：现有本地执行器不提供逐帧检查点，因此界面明确写「将从该任务起点重新处理」，不宣称断点续算。

**继续算法** `Future<void> resumeRecovered({String? recordId})`：

1. 处于面板编辑会话时拒绝并显示 `LOCAL_AI_PANEL_SESSION_ACTIVE`；执行器不可用时显示 `LOCAL_RUNTIME_UNAVAILABLE`，任务保持 `interrupted`。
2. 仅选择仍为 `interrupted` 的最新记录；已被后续记录取代的旧记录不重复提交。单条「继续」只处理该条及其必需的未完成上游。
3. 收集涉及片段，按片段首次出现顺序调用 `effectDependencyCascade.rerunDownstreamForClip(clipId)`，等待级联完成。若该片段的级联曾被用户取消，单条继续或「继续全部」表示用户明确要求恢复，因此先调用 `retryCascadeForClip` 并等待；实现上给级联控制器增加一个手动恢复方法 `Future<void> resumeCanceledOrPendingForClip(String clipId)`，清除该片段取消标记后调用 `rerunDownstreamForClip`。只对确实需要更新的片段执行。
4. 本地 AI 任务按固定拓扑阶段排序：人声分轨、智能擦除、超分辨率、语音合成、本地音乐生成；同阶段保持原提交顺序。同时尊重保存的 `dependencyRecordIds`。若保存的上游已被新任务取代，沿取代链找到最新任务。
5. 逐条重新计算上游。上游仍不可用时，当前任务标 `upstreamUnavailable`，**不回退到原始媒体**，继续处理无关分支。
6. 提交前再次核对工程身份。用保存的 `kind`、`clipId`、`inputPath`、`params` 调用现有 `submit(..., previousJobId: ...)`，生成**新的**调度任务，不把旧调度器 ID 传给 `dependsOn`。
7. 等待该任务进入终态，再提交下一条。等待使用控制器 `_notify()` 触发的完成信号，避免新增忙循环；若发生终止异常：调度任务已终止而记录未终止时，将记录标为失败。
8. 新记录入队后，把旧记录标记为已被取代（新增字段 `supersededByRecordId`），UI 默认只显示最新记录。重复点击「继续」由 `_resumeInFlight` 防重入，不产生重复任务。
9. 切工程或销毁时停止后续提交。恢复期间用户再次修改上游，沿用既有指纹核对丢弃旧结果。

**恢复记录的取消**：`cancel` 目前对活动记录调用 `backgroundCoordinator.cancel(jobId)`。对 `interrupted` 记录只改为 `canceled`、设置 `userCanceled`，不调用调度器。下游依赖这些被取消上游的任务保持不可用。

**恢复后的缓存**：恢复出的 `stale` 任务不再把缺失产物留作可用输入。`_latestUsable` 会返回带产物的 completed 或 stale 记录，因此恢复时缺失的产物必须清空；指纹变化但文件仍在的 stale 产物，仍由既有 `_resolveUpstream` 作为过期上游阻止下游回退。若某片段最近一次擦除产物缺失：记录保留「该片段存在失效的擦除上游」标志，`_resolveUpstream` 对同片段超分返回缺失，直到擦除重新完成，避免超分直接读取原始媒体。

**语音合成与音乐生成**：不依赖片段画面效果；重开后只核对自身参数和产物文件，画面效果变化不使它们过期。

### 5.7 保存时机、损坏恢复与应用前校验

- 任务入队、开始运行、完成、失败、取消、过期、清除记录，以及级联控制器通知时，持久化管理器在同一 microtask 合并保存一次。播放头移动等不改变任务内容的 session 通知不写盘；序列化内容与上次相同则跳过。
- 加载完成之前禁止写盘，防止空列表覆盖磁盘快照。
- `didChangeAppLifecycleState` 进入 inactive、paused、hidden、detached 时，同时 `flush` 任务快照。销毁时同样发起 flush。正常关闭、切草稿以 flush 完成为准；崩溃时最多丢失尚未完成写入的最后一次状态变化，不承诺跨进程的强同步。
- 写入失败：显示 `LOCAL_AI_PERSIST_WRITE_FAILED` 和「重试保存」，内存任务继续可用，不显示「已保存」。
- 主文件损坏：尝试读取 `.bak`，备份有效则载入并显示「已从备份恢复任务记录」。两者都损坏时保留原文件，禁止覆盖，显示错误；提供内联两步操作「保留损坏文件并新建记录」，桌面端把损坏文件改名为带序号的 `.corrupt-N` 后再新建。
- **应用前校验**：对恢复出的 completed 任务，用户点击添加时，先异步重新检查产物文件，再调用现有同步的 `applyToMediaBin` / `applyToTimeline`。新增 `Future<String?> verifyAndApply(...)`：检查后重新确认工程身份和指纹；缺失则改为 `stale` 并拒绝。原同步方法在面板中不再直接用于恢复记录。复用现有单步撤销，不新增撤销类型。
- 「清除已结束记录」只移除任务记录，不删除产物文件、素材库或时间线内容。仍被未完成任务依赖的记录保留。

### 5.8 实时任务变更通知

在 `packages/studio_media_cache/lib/src/scheduler/background_scheduler.dart` 为 `_jobs` 增加可观察包装：当前 `final Map<String, BackgroundMediaJob> _jobs = {};` 改为实现 `Map<String, BackgroundMediaJob>` 的私有包装，委托给内部 Map，并在 `[]=`、`remove`、`clear`、`addAll`、`addEntries`、`putIfAbsent`、`update`、`updateAll`、`removeWhere` 后发出变更。暂停、播放让路等不改 `_jobs` 的状态字段，在对应 setter/方法中调用同一通知。

```dart
void addChangeListener(void Function() listener);
void removeChangeListener(void Function() listener);
```

通知合并到一个 microtask，监听器异常不得中断调度。没有监听器时不安排 microtask，避免影响既有纯调度测试。监听器只刷新 UI，不递归修改调度器。这样顶栏在进度、入队、暂停、完成、取消时实时刷新，无需 `Timer.`。导出队列继续使用 `controller.queue` 的 Listenable。

### 5.9 右上角常驻进度徽章

新增 `packages/studio_editor_ui/lib/workbench_task_progress_badge.dart`，包含徽章、内联任务列表和 5 语种目录。

**挂载**：
- 在 `desktop_workbench_shell.dart` 的 `_TopBar` 末尾、所有现有顶栏控件之后，增加独立的 `WorkbenchTaskProgressBadge`，键 `Key('workbench-topbar-task-badge')`。
- 现有右侧操作位于 `FittedBox(fit: BoxFit.scaleDown)`（约 755 行）内。新徽章放在该 `FittedBox` **之外**、同一 `Row` 的最末端，避免缩放后实际热区小于 48×48。宽屏显示图标、文字和百分比，最大宽度 168；`width < 1100` 时显示 48×48 图标和进度环，计数通过语义标签与提示文字提供。
- 窄屏 390 宽：保留既有按钮及其键。新增徽章只占固定 48 dp。标题 `Expanded` 与右侧 `Flexible` 负责吸收剩余空间变化；标题沿用现有省略显示。不得为适配窄屏而缩放新徽章，以实际渲染坐标换算后的尺寸验证热区。
- 844×390 等短横屏的媒体标签会隐藏整个顶栏以节省空间。此时在该布局内容区顶部末端不叠加浮层，保留底部 `ProfessionalTaskBar`；切回预览或检视器标签后，顶栏徽章立即可见，展开状态仍保留。

**常驻显示**：
- 没有任务时仍显示图标，语义为「后台任务：暂无任务」，点击可展开空态。
- 有活动任务时显示活动数量和总体进度。数据来自既有 `buildTaskCenterSummary`，排除 demo 任务；再合并恢复记录。同一 jobId 的本地 AI 记录与调度任务只计一次。
- 本地 AI 执行期间没有细粒度进度（现有记录完成前 `progress` 为 0）：徽章结合调度器的 `isProgressIndeterminate` 与本地 AI 运行状态显示不确定进度，不把 0% 当作真实进度。总体进度为活动任务中确定进度的平均值；存在不确定任务时显示不确定指示并附活动数量。
- 优先级：有中断或待恢复任务 → 「N 项待恢复」；有活动任务 → 运行/排队；有失败 → 失败数；有过期 → 待重跑；否则空闲或已完成。同时存在多种状态时，展开列表显示全部。
- 只统计用户发起的任务与本地 AI、级联任务；`filmstrip`、`waveform`、`sourceProbe` 等后台轻量缓存任务不计入主数字，在展开列表的「其他后台任务」中折叠显示，避免缩略图刷新导致徽章跳动。导出任务只读显示，点击「打开导出队列」调用既有 `session.openExportRail(includeDeliveryHost: true)`。

**展开交互**：
- 点击徽章在顶栏下方内联展开 `WorkbenchTaskProgressList`，与语言、外观、布局、历史内联栏互斥。再次点击、点击「收起」或按 Esc 收起，焦点回到徽章。
- 列表最大高度为视口高度的 35%，超出可滚动；窄屏使用全宽。每行显示任务类型、状态、进度、上游依赖，以及可用操作：取消、继续、重试、「添加到素材库」、「添加到时间线」。提供「继续全部」「取消全部待恢复」「清除已结束记录」。
- 顶部列表与 `LocalAiBackgroundTaskPanel` 使用同一个共享控制器，任一处操作立即同步。面板顶部增加同样的恢复提示和存储错误提示，复用新文件中的提示组件。
- 切换草稿时自动收起并清除旧草稿内容，不改变当前片段选择、播放状态或时间线。
- 与底部 `ProfessionalTaskBar` 互补：底部任务栏保持原有汇总和管线视图；顶部徽章让用户在常规剪辑时无需下滑即可看到进度并恢复中断任务。

**多语言与 RTL**：
- 通过 `WorkbenchLocaleScope.maybeOf(context)` 读取当前语言，回退 `WorkbenchLocaleStore.shared`；提供 `zh-CN`、`en`、`ja`、`es`、`ar` 全部文案。状态、恢复提示、错误都保存为稳定代码，显示时按当前语言翻译，切换语言不丢展开状态。
- 使用方向性布局 `PositionedDirectional`、`EdgeInsetsDirectional`、`AlignmentDirectional`。阿拉伯语下徽章随布局方向位于顶栏末端，即视觉上的左侧，与其他顶栏控件一致。
- 百分比、计数、任务 ID、文件路径、哈希使用既有 `LocalAiLtrText` 或 Unicode 隔离符 `U+2066…U+2069` 保持 LTR。用户输入的文字保持原文，不参与「零残留中文」断言。
- 其他调度任务的标题：新列表不直接显示 `metadata['titleZh']`；在新文件中按 `BackgroundTaskKind` 建立覆盖全部枚举值的 5 语种映射，导出任务显示用户输出文件名。未知情况显示通用「后台任务」，不泄漏中文标题。

**M47 动态皮肤**：
- 背景 `palette.surface` / `palette.surfaceRaised`，边框 `palette.hairline`，文字 `palette.textPrimary` / `palette.textSecondary`。
- 运行中直接使用 `palette.statusInfo`，完成 `palette.statusOk`，待恢复与过期 `palette.statusWarn`，失败 `palette.statusError`；展开选中态使用 `palette.accent` 和 `palette.onAccent`。
- 支持 `darkPro`、`lightStudio`、`highContrastDark`、`highContrastLight`，以及 `iceBlue`、`emerald`、`amber`、`coral`；切换主题时不关闭列表。

**无障碍**：徽章为单一合并语义按钮，带 `toggled` 状态和完整描述；运行数量变化不抢焦点。仅在完成或失败的状态转换时使用 live region。

## 6. 平台差异

| 平台 | 行为 |
| --- | --- |
| Linux | 登记文件存储和本地执行器；支持本刀完整持久化、校验与恢复。后续云端验证以此为准。 |
| macOS / Windows | 桌面存储适配器本身是通用 `dart:io` 文件实现，可同样登记并恢复记录；本地 AI 执行器目前仅 Linux 可用，因此中断任务显示为待恢复，「继续」禁用并说明当前平台不可用本地 AI 处理。 |
| iOS / Android | 不新增平台端口；未登记存储时徽章照常显示本次会话任务，不宣称跨重启保存。 |
| Web | 低优先级，不登记文件存储，保持可编译；徽章显示当前会话任务及「当前平台不保存本地 AI 任务记录」。 |

## 7. 精确文件范围

| # | 文件 | 操作 | 说明 |
| --- | --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/local_ai_task_persistence.dart` | 新建 | 存储端口、登记表、JSON 编解码、保存队列、加载与草稿切换管理 |
| 2 | `packages/studio_editor_ui/lib/local_ai_background_tasks.dart` | 修改 | 会话级共享控制器、`interrupted`、恢复、继续、取消与应用前校验 |
| 3 | `packages/studio_editor_ui/lib/effect_dependency_cascade.dart` | 修改 | 导出与恢复上游效果指纹和产物引用 |
| 4 | `packages/studio_editor_ui/lib/local_ai_background_task_panel.dart` | 修改 | 使用共享控制器，显示中断状态和恢复提示，应用前校验 |
| 5 | `packages/studio_editor_ui/lib/local_ai_background_task_i18n.dart` | 修改 | 新增状态与错误的 5 语种文案 |
| 6 | `packages/studio_editor_ui/lib/workbench_task_progress_badge.dart` | 新建 | 顶栏徽章、内联列表、对应 5 语种目录 |
| 7 | `packages/studio_editor_ui/lib/desktop_workbench_shell.dart` | 修改 | `_TopBar` 挂载徽章及内联展开区，管理互斥展开 |
| 8 | `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 修改 | 打开工程后加载、切换前与生命周期 flush、销毁释放 |
| 9 | `packages/studio_media_cache/lib/src/scheduler/background_scheduler.dart` | 修改 | 增加只读变更通知 |
| 10 | `apps/studio_demo/lib/linux_local_ai_task_storage.dart` | 新建 | 桌面原子文件存储与文件哈希 |
| 11 | `apps/studio_demo/lib/main.dart` | 修改 | 仅登记桌面存储 |
| 12 | `packages/studio_editor_ui/test/group_a4_local_ai_task_persistence_20270101_test.dart` | 新建 | T1–T6 |
| 13 | `apps/studio_demo/test/linux_local_ai_task_storage_20270101_test.dart` | 新建 | D1–D3 桌面存储 |
| 14 | `docs/plans/2027-01-01-group-a4-local-ai-task-persistence-and-topbar-badge-r1.md` | 本文件 | 规划与后续实测记录 |

共 11 个实现文件、2 个新测试文件、1 个规划文档。与第 2 节所有在途文件零冲突。若需要修改范围外文件，先修订规划并重新送审。

本规划提交只包含第 14 项。

## 8. RED → GREEN 实施步骤

- [ ] **步骤 1**：拉取 `origin/feat/studio-foundation-20261125`，核对 `docs/plans/HANDOFF.md` 和队友工作区。
- [ ] **步骤 2**：只新增第 12、13 项测试，以及编译所需的最小可编译桩（桩不改变产品行为），运行两个测试文件。预期 T1–T6、D1–D3 在行为断言上失败，记录退出码；不以缺库编译错误代替行为 RED。
- [ ] **步骤 3**：实现共享控制器和 JSON 编解码，通过 T1 的共享与序列化部分。
- [ ] **步骤 4**：实现级联快照和恢复，完成 T1。
- [ ] **步骤 5**：实现按依赖顺序继续，完成 T2。
- [ ] **步骤 6**：实现缺失产物、损坏文件和切草稿保护，完成 T3、T4。
- [ ] **步骤 7**：实现调度器变更通知、顶栏徽章和内联列表，完成 T5、T6。
- [ ] **步骤 8**：实现桌面存储与 `main.dart` 登记，完成 D1–D3。
- [ ] **步骤 9**：运行静态检查、红线扫描和第 10 节串行回归，把实测结果追加到本文件，提交 4/4 代码复测。

## 9. T1–T6 测试矩阵

测试使用脚本化、可门闩控制的执行器和内存存储端口；内存端口保存 JSON 字符串。模拟重启用全新的 `DesktopWorkbenchSession` 和全新控制器读取同一存储，不复用旧控制器对象。

| 用例 | 操作 | 预期 |
| --- | --- | --- |
| **T1 跨重启序列化与上游效果恢复** | 提交五类任务；分轨返回 4 条产物；为片段登记降噪、画面效果链及其产物，使分轨和智能擦除依赖它们。保存后用新会话打开同一草稿。卸载再挂载 AI 面板，并比较顶栏与面板的控制器。 | JSON 往返后五类参数、状态、全部产物路径和哈希一致；上游降噪与效果链产物恢复；下游任务保持 `completed`，不误报过期；执行器调用次数为 0；顶栏和面板共用同一控制器，面板卸载不丢任务；撤销深度不变。 |
| **T2 重开后按依赖顺序重跑** | 保存智能擦除（运行中）和依赖它的超分（排队中），另存一条已取消、一条失败任务。重启后先观察，再点「继续全部」两次。第二组：重启前修改画面效果；第三组：恢复完成后修改上游效果。 | 点继续前不调用执行器，徽章显示待恢复；重复点击只产生一组新任务。顺序为效果链/降噪 → 擦除 → 超分，超分读取新擦除产物。新任务使用新调度 ID 和原参数。已取消和失败任务不自动运行。恢复后修改上游时，自动重跑开启则下游按序重跑，无关片段与语音合成不受影响。 |
| **T3 产物缺失 fail-closed** | 分别删除擦除产物、篡改超分产物、删除上游降噪产物；另有一条恢复后文件完好、点击添加前被删除的任务。 | 对应任务标为过期并显示缺失或不匹配；依赖它们的下游不可用；不回退原始媒体；添加按钮禁用，应用前校验拒绝写入，素材库、时间线和撤销深度不变。 |
| **T4 草稿隔离、损坏与真实入口** | 通过 `StudioDesktopShellApp` 打开草稿 A，A 有运行任务时切到 B，再切回 A；延迟 A 的读取后打开 B；分别注入损坏主文件+有效备份、双损坏、更高版本、写入失败。 | 加载发生在工程内容恢复之后；B 不显示 A 的任务；A 的磁盘记录不被写成 discarded；晚到结果不串草稿；备份可恢复；双损坏和更高版本不覆盖原文件；写入失败显示错误且不声称已保存；未注入存储时仅内存工作。既有 `render_queue.json` 内容不变。 |
| **T5 顶栏实时进度与交互** | 在真实 `DesktopWorkbenchShell` 中观察空态；提交本地 AI 任务和普通后台任务；控制器单独上报进度；插入 demo 与缩略图任务；从顶栏展开、取消、继续、添加结果；打开语言栏。 | 空态徽章常驻；无需移动播放头即可实时更新；同一任务不重复计数；demo 不计入；缩略图任务只进折叠区；不确定进度不显示为 0%；顶栏取消后 AI 面板同步；展开与其他内联栏互斥；Esc 收起并恢复焦点；添加结果只产生一条撤销记录。 |
| **T6 4 皮肤、5 语种、RTL、三视口与红线** | 在 1280×800、800×600、390×844 下，遍历 4 种皮肤 `darkPro/lightStudio/highContrastDark/highContrastLight`、4 种强调色和 5 种语言；另测 844×390 短横屏。展开列表并切换语言。 | 无溢出异常；徽章位于顶栏末端且不在缩放的 `FittedBox` 内，实际热区 ≥ 48×48；阿拉伯语为 RTL，百分比、计数、路径和 ID 为 LTR；非中文界面控件无残留中文，用户文本保留；颜色与当前 `EditingBayPalette` 一致，运行态直接用 `statusInfo`；不存在 `AlertDialog`、`Dialog`、`BottomSheet`；新增 UI 代码红线扫描通过。 |

桌面存储测试：
- **D1**：写入后用新的存储实例读取，内容一致；不同草稿互不影响；含 `../` 的 draftId 不会写出存储目录。
- **D2**：连续多次写入保持最后一次内容；备份有效；损坏主文件可从备份读取；不残留无法识别的半写主文件。
- **D3**：存在文件返回正确 SHA-256；删除、空文件、目录返回缺失；内容改变返回不匹配。

## 10. 串行回归

全部使用 `--concurrency=1`，一次运行一个测试进程：

- `packages/studio_editor_ui`：`test/group_a4_local_ai_task_persistence_20270101_test.dart`、`test/group_a4_local_ai_background_tasks_20261231_test.dart`、`test/group_a_effect_dependency_cascade_20261231_test.dart`、`test/group_a_background_auto_rerun_20261231_test.dart`、`test/background_task_b3_task_center_test.dart`、`test/background_task_center_panel_m37_20261226_test.dart`、`test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart`、`test/desktop_workbench_shell_landscape_m8_20261225_test.dart`、`test/desktop_workbench_shell_transport_m9_20261225_test.dart`。
- `packages/studio_media_cache`：`test/background_scheduler_test.dart`、`test/background_task_b1_test.dart`、`test/group_a_step3_t20_t21_t22_scheduler_20261228_test.dart`。
- `apps/studio_demo`：`test/linux_local_ai_task_storage_20270101_test.dart`、`test/linux_local_ai_background_executor_20261231_test.dart`。
- 对第 7 节所有 Dart 文件运行 `flutter analyze --no-pub`，区分既有 info 与新增问题。

这些是定向回归，不恢复暂停中的全量测试，也不代表六端验收。

## 11. 后续路线（保留在总清单）

1. 其他非闭包后台派生任务（代理、波形、缩略图）的持久化；目前重开工程时由现有逻辑按需重新生成。
2. 任务完成后「定位素材 / 打开输出位置」。
3. 把五类本地 AI 任务统一登记进共享效果依赖图并展示在效果依赖链区块。
4. `remotePrerender` 继续受直接 RTC 策略限制；智能预渲染消费效果链需与 PEC 协调。
5. Web、iOS、Android 的任务持久化适配。
6. 旧 AI 操作面板传递参数并暴露全部产物；移除任务中心调试开关。

## 文档修改记录

| 版本 | 日期 | 修改人 | 修改前 | 修改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2027-01-01 | `@啾啾` | 无本切片规划；导出队列已可跨重启恢复，本地 AI 任务与效果依赖产物仅存内存，顶栏无常驻任务进度 | 基于 `98a372e0` 提出会话级共享控制器、独立草稿任务快照、上游效果恢复、手动继续中断任务和顶栏常驻进度徽章，列出文件范围与 T1–T6 | 组 A #4 后台任务中心；后台任务按效果依赖顺序执行，上游变化时下游重跑 |
---

## 十一、实现与验证实测记录（R2，2027-01-01）

- **纯 RED（实现前与行为 RED）**：
  - 实现前首次运行两份新测试均失败（`exitCode=1`，`+0 -1`）；
  - 临时停用持久化写入与顶栏进度徽章后做可编译行为 RED：`group_a4_local_ai_task_persistence_20270101_test.dart` `+1 -5`，`linux_local_ai_task_storage_20270101_test.dart` `+0 -3`，加强 T6（强制 1280×800 / 800×600 / 390×844 三视口必现顶栏徽章）后单独复测 `+0 -1`；随后撤销临时停用改动。
- **静态分析与红线检查**：
  - `flutter analyze --no-pub`：`studio_media_cache` 0 issues、`studio_editor_ui` 0 issues、`apps/studio_demo` 2 个新文件 0 issues（仅 `lib/main.dart` 保留既有 3 条 info，无新增问题）；
  - 共享 UI 代码零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `Color(0x`、零 `showDialog`、零 `DateTime.now`、零 `Timer.`、零用户可见「`剪映式`」。
- **14 文件串行全回归（`--concurrency=1 --timeout=30s`，共 116/116 通过）**：
  - `studio_editor_ui`：56/56 通过（含新增 `group_a4_local_ai_task_persistence_20270101_test.dart` T1–T6 6/6）；
  - `studio_media_cache`：52/52 通过；
  - `apps/studio_demo`：8/8 通过（含新增 `linux_local_ai_task_storage_20270101_test.dart` D1–D3 3/3）。
- **修改记录**：
  - **R2（2027-01-01，编码与串行回归收口）**：
    - 文档：`docs/plans/2027-01-01-group-a4-local-ai-task-persistence-and-topbar-badge-r1.md`
    - 节次：第十一节（新增）
    - 改前：无（R1 仅含纯规划与第 1–10 节）
    - 改后：补录纯 RED / 行为 RED 证据、静态分析结果与 14 文件 116/116 串行回归实测记录，严格按第 7 节文件边界提交本地 commit 提请 4/4 独立只读复测。
