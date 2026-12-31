# 组 A #4 后台任务中心：五类本地 AI 任务接入统一后台队列（人声分轨、智能擦除、超分辨率、语音合成、本地音乐生成）规划 R1

> **For agentic workers:** 规划设计阶段使用 brainstorming、writing-plans；本文件是纯规划 R1，经字幕导出、音频、跨端、美术设计 4/4 审查同意前不得编码。编码阶段在隔离工作区按 test-driven-development 先写纯 RED 测试，再写最少实现；完成前按 verification-before-completion 实跑验证。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责方**：`@啾啾`
- **工作区 / 分支**：`/workspace/studio-jiujiu-next-20261231-2316` · `jiujiu/next-functional-gap-r1-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `33ffbe5d`（`029d95dd` 之后另一账号合入了组 B #1 PEC 产品快照内部叶子 `c53f1f69`、`8f424907`，并更新台账 `33ffbe5d`；这些提交只涉及 PEC 文件与 `HANDOFF.md`，与本切片计划修改的文件无交集）
- **状态**：纯规划 R1，待 4/4 独立只读审查；本提交零 `.dart` 改动
- **诚实口径**：仅限云端 Linux 静态核对与后续串行测试口径；不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返，也不宣称真实模型推理已在本环境跑通。

## 0. 范围与诚实验收边界

本切片把五类已有本地执行入口、但尚未进入统一后台队列的 AI 能力接入后台任务中心：**人声分轨**（`aiStemSplit`）、**智能擦除**（`aiInpaint`）、**超分辨率**（`aiSuperResolution`）、**语音合成**（`aiTts`）、**本地音乐生成**（`localMusicGeneration`）。用户在专业工作台内联面板提交后可以继续剪辑；任务在任务中心显示排队、运行、完成、失败、已取消和「上游已变化，待重跑」；完成后由用户点击「添加到素材库」或「添加到时间线」，一次应用只产生一条撤销记录。

不在本刀范围：`remotePrerender`（继续受直接 RTC 策略限制）、队列跨重启持久化、任务中心调试开关清理、智能预渲染消费效果链、声线克隆、V-017 本地音效门禁项。

## Global Constraints

- 遵循 `docs/studio/DEVELOPMENT-PROCESS.md`：规划设计（brainstorming、writing-plans）→ 审核优化（requesting-code-review、receiving-code-review）→ 编码（using-git-worktrees、test-driven-development、subagent-driven-development、executing-plans）→ 测试（verification-before-completion、systematic-debugging）。发现规划缺口先修订并重审。
- `studio_editor_ui` 与 `studio_media_cache` 新增代码保持 Web-safe：UI 只用 `package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`。`dart:io` 只允许出现在 `apps/studio_demo/lib/` 的桌面适配文件。
- 零弹窗：不新增 `showDialog`、`showModalBottomSheet`、`AlertDialog` 或其他模态层；参数输入、结果列表、确认与错误提示全部内联。
- 新增代码零 `DateTime.now`、零 `Timer.`；时间戳一律取 `session.backgroundSchedulerClock()`。
- 颜色只读 `EditingBayPalette.of(context)`；禁止新增硬编码 `Color(0x...)`。
- 所有交互控件热区 ≥ 48×48 dp（`EditingBayTokens.minTouch`）。
- 零字幕或标记烧录：不改字幕渲染、导出与预览路径。
- 零新增依赖，不改任何 `pubspec.yaml`；不提交 `apps/studio_demo/analysis_options.yaml` 的本地排除项。
- Web 降低优先级但不删除：Web 保持可编译，面板显示「当前平台不可用本地 AI 处理」，不伪造结果。

## 1. Studio 总清单

### 组 A（2026-12-18 五项）
1. **Undo/Redo**：包括可视化编辑历史、面板会话撤销与多步跳转。
2. **Agent 时间线路由**。
3. **跨端工程互通与归档**。
4. **后台任务中心**：本刀属于此项。
5. **全量测试**：继续暂停，待其他功能与 UI 工作完成后恢复，避免返工。

### 组 B（四项）
1. **时间线预览与导出一致性（PEC）**：由另一 bot 账号推进，本刀不碰。
2. **美术设计与商业化 UI 工作台**。
3. **音频/字幕/跨端三条专项线收口**。
4. **六端全量可视化交互测试**：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实点击、输入和面板切换用例，串联数据、逻辑、UI 展示与交互响应，按平台分别设计与断言；继续暂停，本刀不开始编写。

### 2026-12-31 商业化新增条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言（`zh-CN`/`en`/`ja`/`es`/`ar`）与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本刀新增面板自带 5 语种与 RTL。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension/令牌层。本刀新增面板直接使用 M47 动态调色板。

三组完整保留，互不替代。所有功能的详细规划与实现继续对齐剪映的交互逻辑与行为习惯，技术基座对齐剪映和 Adobe，并支持扩展。Web 按用户要求降低优先级，但不删除、不标为通过。

## 2. 协作避让与认领

立项前已 `git fetch` 远端 `33ffbe5d`，读取 `docs/plans/HANDOFF.md` 的双账号分工表与切片认领表，并只读核对 `/workspace/studio-*20261231*` 下队友工作区。本切片不修改以下已认领文件：

| 切片 | 负责方 | 已认领文件 | 本刀是否修改 |
| --- | --- | --- | --- |
| M51 | `@美术设计` | `hw_codec_diagnostics_panel.dart`、`background_task_pipeline_panel.dart`、`offline_media_relink_panel.dart`、`proxy_prerender_workbench_bar.dart` | 否 |
| A41 | `@音频` | `audio_workbench_i18n.dart`、`audio_mixer_keyframes_strip.dart`、`inspector_audio_gain_keyframe_controls.dart` | 否 |
| X43 | `@跨端` | `cross_device_panels_i18n.dart`、`cross_device_project_handoff_panel.dart`、`cross_device_dispatch_diagnostics_dock.dart` | 否 |
| C43 | `@字幕导出` | `caption_inspector_delivery_i18n.dart`、`inspector_caption_style_controls.dart`、`caption_delivery_diagnostics_dock.dart` | 否 |
| 组 B #1 PEC 产品快照 | 另一账号 | `program_compositor_monitor.dart`、`professional_workbench_controller.dart`、`reachable_document_clip_ids.dart`、`studio_sdk` PEC 文件 | 否 |

另外不改共享 barrel（`studio_editor_ui.dart`、`studio_i18n_a11y.dart`）、`workbench_session.dart`、`workbench_editing_bay_theme.dart`、`background_task_center_panel.dart`、`phase6_workbench_panels.dart`、`effect_dependency_cascade.dart`、`effect_dependency_graph.dart`、字幕与音频专项面板。

## 3. 现状核对：代码证据

### 3.1 五类任务尚未进入统一后台队列

`packages/studio_media_cache/lib/src/scheduler/task_kind.dart` 已声明五类任务：`aiStemSplit`（第 75 行，AI 人声分轨）、`aiInpaint`（第 89 行，AI 智能擦除）、`aiSuperResolution`（第 96 行，AI 超分辨率）、`aiTts`（第 117 行，AI 语音合成）、`localMusicGeneration`（第 124 行）。

在 `packages/*/lib` 与 `apps/*/lib` 中检索 `BackgroundTaskKind.<kind>`：

| 任务 | 产品代码引用 | 结论 |
| --- | --- | --- |
| `aiStemSplit` | 仅 `invalidation.dart:124` 的失效规则 | 未入队 |
| `aiInpaint` | 仅 `task_kind.dart` 声明 | 未入队 |
| `aiSuperResolution` | 仅 `task_kind.dart` 声明 | 未入队 |
| `aiTts` | 仅 `task_kind.dart` 声明 | 未入队 |
| `localMusicGeneration` | `task_kind.dart`；`model_pack_manager.dart:150` 仅登记能力 | 未入队 |

对照：`localAsr`、`aiCutout`、`aiDenoise`、`aiMaskTracking` 已由 `professional_workbench_controller.dart` 经 `_runScheduledLocalAi` 入队，并由效果依赖级联管理，不作为本刀缺口重做。此前记录的「6 个未接线本地 AI 类型」按当前代码核对为上述 5 类，加受直接 RTC 限制的 `remotePrerender`。

### 3.2 本地执行入口已存在，但没有接入桌面主工作台

`apps/studio_demo/lib/linux_ai_action_runner.dart` 的 `LinuxEditorAiActionRunner` 已绑定：`audioStemSplit` → HTDemucs（第 137 行）、`imageInpaint` → LaMa（第 143 行）、`superResolution` → Real-ESRGAN（第 145 行）、`tts` → Kokoro（第 149 行）、`localMusicGeneration` → ACE-Step / YuE2（第 155 行）。

但在 `apps/*/lib` 与 `packages/*/lib` 中，`LinuxEditorAiActionRunner` 只在其自身文件出现，没有任何产品入口构造它。`FoundationApp` 的 `aiActionRunner` 默认为 `LocalRuntimeUnavailableRunner`（`studio_editor_ui.dart:446`）；桌面主程序 `apps/studio_demo/lib/main.dart` 启动的是 `StudioDesktopShellApp`（第 258 行），只注入了 Whisper、视觉追踪、人像抠像、语音降噪等端口。

### 3.3 参数没有传给执行器

- `EditorAiActionRequest` 有 `params` 字段（`ai_workbench_actions.dart:32,37`）。
- `EditorAiActionController.run(String capabilityId, {String? inputPath})`（第 151 行）没有 `params` 参数，第 210 行构造请求时只传 `capabilityId` 与 `inputPath`。
- 面板重试按钮（第 697–701 行）同样只传 `inputPath`。
- 结果：LaMa 擦除需要的 `maskPath`、Kokoro 语音合成需要的 `text`、音乐生成的 `engine`/`caption`/`style`/`lyrics` 都无法从该入口传入，执行器只能返回 `AI_ACTION_INPUT_REQUIRED` 或使用内置默认文案。

### 3.4 人声分轨只保留第一条分轨

`linux_ai_action_runner.dart:296-304`：`_separate` 把 `result.stemPaths` 全部拼进摘要文字，但 `artifactPath` 只取 `result.stemPaths.values.first`；为空时退回 `checkpointPath`。`EditorAiActionOutcome` 只有单个 `artifactPath` 字段（`ai_workbench_actions.dart:46,59`）。因此人声、伴奏等其余分轨无法作为独立素材进入素材库。

### 3.5 可复用的既有底座

| 能力 | 位置 | 用法 |
| --- | --- | --- |
| 统一调度入队 | `BackgroundTaskCoordinator.runScheduled`（`task_coordinator.dart:213`），请求含 `kind`、`dependsOn`、`targetClipId`、`metadata`、`userInitiated` | 五类任务经此入队，遵守依赖、资源池、播放让路 |
| 闭包任务限制 | `retryFailed` / `rerunStaleJob` 对 `isClosureOwned` 任务抛 `JOB_NOT_RERUNNABLE`（第 287、336 行） | 重试与重跑由本切片自己的控制器重新提交，不改调度器规则 |
| 取消 | `BackgroundTaskCoordinator.cancel(jobId)`（第 300 行） | 面板取消按钮 |
| 进度 | `BackgroundTaskContext.reportProgress` / `reportIndeterminateProgress` | 本地模型无细粒度进度时显示不确定进度 |
| 效果依赖级联 | `session.professional.effectDependencyCascade`：`nodesForClip`、`artifactFor`、`resolveUpstreamInputPath`、`autoRerunEnabled`、`rerunDownstreamForClip` | 只读复用，读取上游效果链产物与自动重跑开关 |
| 会话监听 | `session.addProjectChangeListener`、`session.addHistoryRestoreListener` | 监听上游变化与撤销/重做恢复 |
| 工程写入 | `session.putMedia`、`session.insertClip`，二者都调用 `_pushUndo()` | 应用结果 |
| 单步撤销 | `session.beginUndoCoalesce` / `runInUndoCoalesce` / `endUndoCoalesce`（`workbench_session.dart:1093-1130`）；`_pushUndo` 在同一 owner 的合并组内只记录第一次写入（第 7077–7081 行） | 素材入库与插入时间线合并为一条撤销记录 |
| 语言与皮肤 | `WorkbenchLocaleScope.maybeOf(context)`、`StudioUiLocale { en, zhHans, ja, es, ar }`、`EditingBayPalette.of(context)` | 5 语种、RTL、动态皮肤 |
| 桌面绑定点 | `apps/studio_demo/lib/main.dart:411` `onWorkbenchSessionBound: (session)`，可取得 `session.professional` | 注册桌面执行适配器，不改 PEC 占用的控制器文件 |

## 4. 方案比较

| 方案 | 做法 | 取舍 |
| --- | --- | --- |
| A. 扩展现有 AI 操作面板 | 给 `EditorAiActionController.run` 增加 `params`，把结果写回 | 仍是前台阻塞式单任务，不进后台队列，任务中心看不到；`AiWorkbenchActionPanel` 还要补参数表单。不满足后台任务中心目标。 |
| B. 在 `ProfessionalWorkbenchController` 中照搬四个已接线 AI 的写法 | 新增五个 `runLocal...` 方法 | 与另一账号 PEC 正在修改的 `professional_workbench_controller.dart` 冲突；且该文件已很大。 |
| **C. 旁路新增本地 AI 后台任务控制器 + 独立面板 + 桌面适配器（推荐）** | 新控制器通过会话公开接口入队、监听变化、合并撤销；桌面端在 `onWorkbenchSessionBound` 注册执行适配器；面板挂到专业工作台字幕与文本区之后 | 不改 PEC 文件、不改共享 barrel、不改调度器核心规则；边界清楚，后续可扩展更多本地能力。 |

推荐方案 C。

## 5. 设计

### 5.1 执行端口（新增 `packages/studio_editor_ui/lib/local_ai_background_tasks.dart`，Web-safe）

```dart
enum LocalAiBackgroundKind { stemSplit, inpaint, superResolution, tts, musicGeneration }

final class LocalAiBackgroundRequest {
  const LocalAiBackgroundRequest({
    required this.kind,
    this.inputPath,
    this.params = const {},
    required this.cancelled,
  });
  final LocalAiBackgroundKind kind;
  final String? inputPath;
  final Map<String, String> params;
  final Future<void> cancelled;
}

final class LocalAiArtifact {
  const LocalAiArtifact({
    required this.role,
    required this.path,
    required this.sha256Hex,
    required this.durationUs,
    required this.mediaType,
  });
  final String role; // vocals / drums / bass / other / image / speech / music
  final String path;
  final String sha256Hex; // 64 位小写十六进制，满足 MediaCacheSource 校验
  final int durationUs;   // 图片使用固定静帧时长，由桌面探测或按既有图片默认值
  final String mediaType; // audio / image
}

final class LocalAiBackgroundResult {
  const LocalAiBackgroundResult.ok(this.artifacts)
      : isOk = true, errorCode = null, message = null;
  const LocalAiBackgroundResult.failure({required String this.errorCode, this.message})
      : isOk = false, artifacts = const [];
  final bool isOk;
  final List<LocalAiArtifact> artifacts;
  final String? errorCode;
  final String? message;
}

abstract interface class LocalAiBackgroundExecutor {
  bool get isAvailable;
  String get capabilityNote;
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request);
}

/// 按会话登记桌面执行器；Web 与未登记时返回不可用执行器。
abstract final class LocalAiBackgroundExecutorRegistry {
  static void register(DesktopWorkbenchSession session, LocalAiBackgroundExecutor executor);
  static LocalAiBackgroundExecutor of(DesktopWorkbenchSession session);
  static void unregister(DesktopWorkbenchSession session);
}
```

登记表使用 `Expando<LocalAiBackgroundExecutor>`，以会话对象为键，不引入全局可变状态泄漏；会话销毁后可回收。

### 5.2 桌面执行适配器（新增 `apps/studio_demo/lib/linux_local_ai_background_executor.dart`，允许 `dart:io`）

- 实现 `LocalAiBackgroundExecutor`，内部复用 `LinuxEditorAiActionRunner`（或其绑定的各 Linux 运行时）。
- **参数转发**：把 `request.params` 原样放进 `EditorAiActionRequest.params`，因此 `maskPath`、`text`、`engine`、`caption`、`style`、`lyrics` 都能到达执行器。
- **多分轨保留**：人声分轨不经单值 `artifactPath`，直接调用 `HtdemucsLinuxRuntime.separateWav` 并读取完整 `stemPaths`，每条分轨生成一个 `LocalAiArtifact`，`role` 为分轨名；没有任何分轨时返回失败 `STEM_OUTPUT_EMPTY`，不把 checkpoint 当成分轨。
- 计算每个产物文件的 SHA-256 与时长（音频用 ffprobe；探测失败返回 `ARTIFACT_PROBE_FAILED`，不伪造时长）。
- 取消：`request.cancelled` 完成后返回取消结果；底层进程能否被立即终止取决于运行时，若不能立即终止，结果仍按取消丢弃，不写回。
- `apps/studio_demo/lib/main.dart`：在既有 `onWorkbenchSessionBound` 回调中调用 `LocalAiBackgroundExecutorRegistry.register(session, LinuxLocalAiBackgroundExecutor())`。

同时修正 `linux_ai_action_runner.dart` 的 `_separate`：保留 `artifactPath` 兼容旧调用方，但在摘要之外不丢失分轨信息的前提下，本刀不改 `EditorAiActionOutcome` 结构；多分轨由新适配器直接读取运行时结果。若审查认为旧入口也应暴露全部分轨，另开切片扩展 outcome。

### 5.3 控制器（同文件 `local_ai_background_tasks.dart`）

`LocalAiBackgroundTaskController extends ChangeNotifier`，由面板创建并持有，构造参数为 `DesktopWorkbenchSession session`。

- **提交** `Future<String?> submit({required LocalAiBackgroundKind kind, String? clipId, String? inputPath, Map<String, String> params})`：
  1. 执行器不可用：记录 `LOCAL_RUNTIME_UNAVAILABLE`，不入队。
  2. 参数校验：擦除必须有 `maskPath`；语音合成必须有非空 `text`；分轨、超分必须有输入或选中片段的源媒体；音乐生成允许默认风格但记录实际使用的参数。缺失时返回对应错误码，不入队。
  3. 解析输入：若 `clipId` 非空，优先取上游产物（见 5.4），否则取片段源媒体路径。
  4. 计算输入指纹：源内容哈希 + 上游产物指纹 + 规范化参数 + 片段源区间。
  5. 通过 `session.professional.backgroundCoordinator.runScheduled` 入队，`kind` 映射为对应 `BackgroundTaskKind`，`targetClipId` 为片段，`dependsOn` 为上游任务 jobId（若存在），`userInitiated: true`，`metadata` 写入 `titleZh`、`localAiKind`、`inputFingerprint`、`upstreamLabel`。
  6. 立即返回 jobId，不阻塞界面。
- **完成**：成功时保存全部产物与输入指纹，状态为「已完成，待添加」；**不自动写入工程**，与剪映中 AI 结果先生成、再由用户决定放入素材或时间线的习惯一致，也避免后台结果悄悄改变工程。
- **取消**：`cancel(jobId)` 调用协调器 `cancel`。
- **重试 / 重跑**：闭包任务不能走 `retryFailed`，控制器用原参数重新 `submit`，生成新 jobId，并在记录中关联旧 jobId。
- **过期**：监听 `addProjectChangeListener` 与 `addHistoryRestoreListener`。若任务所属片段的源媒体、源区间、速率或上游效果链指纹变化，已完成或运行中的任务标记「上游已变化，待重跑」；运行中的旧任务完成后结果丢弃，不进入可添加列表。撤销/重做回到相同指纹时恢复为可用，并复用已生成产物。
- **自动重跑**：跟随 `session.professional.effectDependencyCascade.autoRerunEnabled`。开启时按依赖顺序自动重新提交；关闭时只标记过期，由用户点击「重新处理」。
- **面板编辑会话**：`session.hasActivePanelSession` 为真时，过期判定与应用都延后到会话应用或取消之后。
- **项目切换**：记录 `boundDraftId` 与 `projectGeneration`，不一致的完成结果丢弃。

### 5.4 依赖顺序与级联

| 任务 | 上游 | 上游变化时 |
| --- | --- | --- |
| 人声分轨 | 片段源音频；若该片段已做过语音降噪，则以上游降噪产物为输入 | 源音频或降噪结果变化 → 分轨过期并按顺序重跑 |
| 智能擦除 | 片段源画面经已启用画面效果链处理后的产物 | 前置画面效果新增、修改、删除、启停 → 擦除结果过期并重跑 |
| 超分辨率 | 同智能擦除；若同片段已有擦除结果，则接在擦除之后 | 前置效果或擦除结果变化 → 超分过期并重跑 |
| 语音合成 | 文本与参数；不依赖片段效果 | 文本或参数变化 → 结果过期；生成后放入时间线的片段若再叠加效果，其下游任务按既有级联处理 |
| 本地音乐生成 | 风格、歌词与引擎参数；不依赖片段效果 | 参数变化 → 结果过期 |

- 上游画面效果链产物通过 `session.professional.effectDependencyCascade` 读取；若该片段存在已启用画面效果但上游产物不可用（例如当前平台没有效果链处理器），任务进入「上游产物不可用」，**不回退到原始媒体冒充成功**。
- 依赖关系写入 job 的 `dependsOn` 与 `metadata['upstreamLabel']`，任务中心管线视图可显示上游名称。
- 本刀不修改 `effect_dependency_graph.dart` 与 `effect_dependency_cascade.dart`，避免影响已合入的级联行为；五类任务的依赖判定在新控制器内完成，复用 `UpstreamFingerprintChain.computeOutputFingerprint` 计算指纹。

### 5.5 应用结果与单步撤销

- **添加到素材库** `applyToMediaBin(jobId, {Set<String>? roles})`：为选中的产物调用 `session.putMedia`。
- **添加到时间线** `applyToTimeline(jobId, {required String trackId, Set<String>? roles})`：先入库，再 `session.insertClip` 到播放头位置；人声分轨的多条分轨依次放到目标音频轨或新建音频轨时，所有写入在同一合并组内完成。
- 两种操作都包在 `session.runInUndoCoalesce(owner, ...)` 中，结束后 `endUndoCoalesce(owner)`，因此一次应用（包括多条分轨）只产生一条撤销记录；一次撤销移除全部本次添加内容，重做整体恢复。
- 净零变化（例如产物已在素材库且内容相同）不留下空撤销记录，由 `endUndoCoalesce` 的既有空记录清理保证。
- 目标轨道锁定、面板编辑会话进行中、任务已过期或结果已丢弃时拒绝应用，显示原因，不写入、不产生撤销记录。
- 素材 id 由任务类型、角色与产物哈希确定，重复添加同一产物不产生重复素材。
- 后台任务本身不进入撤销栈；撤销只针对用户主动应用的结果。

### 5.6 面板（新增 `packages/studio_editor_ui/lib/local_ai_background_task_panel.dart`）

- 内联区块，挂载在 `professional_workbench_panels.dart` 中 `...phase6SilenceAndTextWidgets(c)` 之后（该列表末尾已包含效果依赖链区块），通过 `ProfessionalWorkbenchController` 取得 `session`。
- 内容：五个能力入口；按能力显示参数输入（擦除蒙版路径、朗读文本、音乐引擎与风格、歌词）；「后台处理」提交按钮；任务列表显示名称、目标片段、状态、进度、上游名称；每行提供取消、重试、重新处理、添加到素材库、添加到时间线；结果显示全部产物。
- 提交后立即返回，用户可继续剪辑；进度来自任务记录，不使用计时器轮询。
- 5 语种：新增 `local_ai_background_task_i18n.dart`，强类型目录，读取 `WorkbenchLocaleScope.maybeOf(context)`，无作用域或 `zh-CN` 时使用默认中文。
- RTL：阿拉伯语下整体 RTL；文件路径、哈希、任务 ID、进度百分比用 `WorkbenchLtrMedia` 或 LTR 隔离符保持从左到右。
- 动态皮肤：所有颜色来自 `EditingBayPalette.of(context)`，随深色、浅色、高对比度和强调色切换。
- 文案使用自然中文，不出现内部代号或实现方式类的说法。默认中文示例：「后台处理」「正在排队」「处理中」「已完成，待添加」「上游已变化，待重跑」「添加到素材库」「添加到时间线」「取消」「重试」「重新处理」「当前平台不可用本地 AI 处理」「请先选择擦除区域蒙版」「请输入要朗读的文本」「目标轨道已锁定，无法添加」。

### 5.7 平台差异

| 平台 | 行为 |
| --- | --- |
| Linux 桌面 | 注册桌面执行适配器，调用本地模型；测试使用脚本化执行器，不要求真实推理 |
| Web | 不注册执行器，面板显示不可用，保持可编译；Web 优先级较低 |
| macOS / Windows | 与 Linux 共用 Dart 层；本刀不接入其原生执行器，显示不可用 |
| iOS / Android | 同上，显示不可用 |

## 6. 精确文件边界

| # | 文件 | 操作 | 说明 |
| --- | --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/local_ai_background_tasks.dart` | 新建 | 执行端口、登记表、控制器、依赖判定、应用与单步撤销 |
| 2 | `packages/studio_editor_ui/lib/local_ai_background_task_panel.dart` | 新建 | 内联面板 |
| 3 | `packages/studio_editor_ui/lib/local_ai_background_task_i18n.dart` | 新建 | 5 语种目录 |
| 4 | `packages/studio_editor_ui/lib/professional_workbench_panels.dart` | 修改 | 仅新增 import 与一处挂载 |
| 5 | `apps/studio_demo/lib/linux_local_ai_background_executor.dart` | 新建 | 桌面执行适配器，参数转发、全部分轨、哈希与时长探测 |
| 6 | `apps/studio_demo/lib/main.dart` | 修改 | 仅在 `onWorkbenchSessionBound` 中登记执行器 |
| 7 | `packages/studio_editor_ui/test/group_a4_local_ai_background_tasks_20261231_test.dart` | 新建 | T1–T8 |
| 8 | `apps/studio_demo/test/linux_local_ai_background_executor_20261231_test.dart` | 新建 | 桌面适配器参数转发与多分轨 |
| 9 | `docs/plans/2026-12-31-group-a4-local-ai-background-tasks-wiring-r1.md` | 本文件 | 规划与后续实测记录 |

共 8 个代码与测试文件 + 1 个规划文档。若实现中发现必须修改边界外文件，先修订规划并重新送审。

## 7. 纯 RED → GREEN TDD 实施步骤

- [ ] **步骤 1：确认基线**。`git fetch origin feat/studio-foundation-20261125`，核对 `HANDOFF.md` 认领表；若出现新的文件占用，先调整边界并重新送审。
- [ ] **步骤 2：纯 RED**。只新增第 7、8 项测试文件，不改 `lib/`。运行：
  - `cd packages/studio_editor_ui && flutter test --concurrency=1 test/group_a4_local_ai_background_tasks_20261231_test.dart`，预期失败（新库不存在），记录 `UI_PURE_RED_EXIT_CODE=1`。
  - `cd apps/studio_demo && flutter test --concurrency=1 test/linux_local_ai_background_executor_20261231_test.dart`，预期失败，记录 `DEMO_PURE_RED_EXIT_CODE=1`。
- [ ] **步骤 3：执行端口与登记表**。实现 5.1，使端口相关测试可编译。
- [ ] **步骤 4：控制器提交、参数、状态、取消、重试**。实现 5.3，通过 T1–T3。
- [ ] **步骤 5：依赖判定与级联**。实现 5.4，通过 T4–T5。
- [ ] **步骤 6：应用与单步撤销**。实现 5.5，通过 T6。
- [ ] **步骤 7：面板、5 语种、RTL、动态皮肤与挂载**。实现 5.6，通过 T7–T8。
- [ ] **步骤 8：桌面适配器与主程序登记**。实现 5.2，通过桌面适配器测试。
- [ ] **步骤 9：静态检查与红线扫描**。`flutter analyze --no-pub` 覆盖全部新增与修改文件；扫描新增 `studio_editor_ui` 文件零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零 `Color(0x...)`、零 `DateTime.now`、零 `Timer.`。
- [ ] **步骤 10：串行回归**（第 9 节）。
- [ ] **步骤 11：提交并送 4/4 代码复测**。只提交第 6 节文件；若 `flutter pub get` 改写 `apps/studio_demo/analysis_options.yaml`，只还原本次造成的变化。不推送、不合入。

## 8. 验收矩阵

| 用例 | 操作 | 预期 |
| --- | --- | --- |
| T1 五类任务入队且不阻塞 | 用脚本化执行器分别提交五类任务 | 调度器中出现对应 `BackgroundTaskKind` 的任务，`userInitiated=true`；`submit` 在执行器完成前返回 jobId；任务记录依次为排队、运行、完成 |
| T2 参数转发 | 擦除带 `maskPath`、语音合成带 `text`、音乐生成带 `engine=yue2` 与自定义 `lyrics` | 执行器收到的 `params` 与提交一致；缺少 `maskPath` 或 `text` 时不入队并返回对应错误；桌面适配器测试确认参数进入 `EditorAiActionRequest.params` |
| T3 取消与重试 | 运行中取消；失败后重试 | 取消后状态为已取消，迟到结果被丢弃；重试生成新任务并关联旧任务，不触发 `JOB_NOT_RERUNNABLE` |
| T4 多分轨保留 | 分轨执行器返回 vocals、drums、bass、other 四条 | 结果保存四条产物；添加到素材库后四条都出现；旧入口的单值 `artifactPath` 行为不被本测试当作多分轨依据 |
| T5 上游效果变化级联 | 对已完成擦除、超分的片段修改前置画面效果；对已完成分轨的片段修改源音频或降噪结果；运行中再次修改上游 | 下游任务标记「上游已变化，待重跑」；自动重跑开启时按依赖顺序重新提交，且输入为新的上游产物；运行中的旧结果被丢弃；上游产物不可用时不回退原始媒体；语音合成与音乐生成不因无关画面效果变化而过期 |
| T6 单步撤销与重做 | 添加分轨结果到素材库；添加超分结果到时间线；锁定轨道；面板会话中应用；重复添加 | 每次应用只增加一条撤销记录，多条分轨也只一条；一次撤销全部移除，重做整体恢复；锁定轨道与面板会话中拒绝且撤销深度不变；重复添加不产生重复素材和空记录 |
| T7 撤销/重做与项目切换保护 | 上游变化后撤销，再重做；任务运行中切换草稿 | 撤销回到原指纹时结果恢复可用并复用产物；重做后再次过期；切换草稿后旧结果不写回 |
| T8 面板交互、5 语种、RTL、皮肤与红线 | 在 1280、800、390 宽度下点击提交、取消、重试、添加；切换 5 种语言与 4 种皮肤 | 真实点击驱动控制器；无弹窗；三视口零溢出；5 语种文案完整，阿拉伯语 RTL 且路径、哈希、ID 保持 LTR；颜色随 `EditingBayPalette` 变化；新增文件红线扫描干净；热区 ≥ 48×48 dp |

桌面适配器测试：参数转发、四条分轨全部返回、无分轨时失败、探测失败时失败、取消后结果按取消处理。

## 9. 串行回归

全部使用 `--concurrency=1`：

- `packages/studio_editor_ui`：
  - `test/group_a4_local_ai_background_tasks_20261231_test.dart`
  - `test/group_a_effect_dependency_cascade_20261231_test.dart`
  - `test/group_a_background_auto_rerun_20261231_test.dart`
  - `test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`
  - `test/group_a_local_ai_relative_media_paths_20261231_test.dart`
  - `test/background_task_b3_task_center_test.dart`
  - `test/background_task_center_panel_m37_20261226_test.dart`
  - `test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart`
  - `test/ai_workbench_actions_m35_20261226_test.dart`
- `packages/studio_media_cache`：`test/background_scheduler_test.dart`、`test/group_a_step3_t20_t21_t22_scheduler_20261228_test.dart`
- `apps/studio_demo`：`test/linux_local_ai_background_executor_20261231_test.dart`、`test/linux_ai_action_runner_test.dart`

这些是本切片定向回归，不恢复暂停中的全量测试，也不代表六端验收。

## 10. 后续路线（保留在总清单）

1. 让旧 AI 操作面板也能传递参数，并在结果中暴露全部产物。
2. 队列持久化与跨重启恢复，包含五类任务记录与输入指纹。
3. 任务完成后「定位素材 / 打开输出位置」。
4. 把五类任务登记进共享效果依赖图，在既有效果依赖链区块中统一展示。
5. `remotePrerender` 继续受直接 RTC 策略限制。
6. 智能预渲染消费效果链输出，与 PEC 轨道协调后另立项。
7. 全站多语言与多皮肤动态令牌继续按切片推进；六端全量可视化交互测试继续暂停。

## 文档修改记录

| 版本 | 日期 | 修改人 | 修改前 | 修改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@啾啾` | 无本切片规划；五类本地 AI 任务只在枚举或失效规则中声明，未进入统一后台队列 | 基于 `33ffbe5d` 核对五类未入队任务、参数未转发与分轨只保留首条的代码证据，提出旁路控制器、桌面适配器与内联面板方案，列出文件边界、T1–T8、串行回归与后续路线 | 组 A #4 后台任务中心；用户要求后台任务对齐剪映，多个效果叠加时前面的效果变化后下游任务重新执行 |

| R2 | 2026-12-31 | `@啾啾` | R1 已获字幕导出、音频、跨端、美术设计 4/4 同意，尚未编码 | 在合并远端 `9ac53832` 后的 `e725a755` 上完成组 A #4 编码与定向验证。新增 `local_ai_background_tasks.dart`、`local_ai_background_task_panel.dart`、`local_ai_background_task_i18n.dart`，在 `professional_workbench_panels.dart` 的 `phase6SilenceAndTextWidgets` 之后挂载面板；新增桌面适配器 `linux_local_ai_background_executor.dart`，并在 `main.dart` 的 `onWorkbenchSessionBound` 登记。五类任务进入共享调度器；参数转发到 `EditorAiActionRequest.params`；人声分轨直接读取 HTDemucs 的全部 `stemPaths`；上游效果变化后下游过期，超分在依赖的擦除完成后重新解析输入；添加结果合并为一步撤销。面板可见文案含状态、错误、空列表和上游名称，覆盖 zh-CN/en/ja/es/ar，阿拉伯语 RTL，颜色取 `EditingBayPalette`。 | 已批准的组 A #4 R1；实现前审查 4/4 |

### R2 实现与验证记录

- 基线：分支 `jiujiu/next-functional-gap-r1-20261231`，已合并 `origin/feat/studio-foundation-20261125`（`9ac53832`），合并提交 `e725a755`。未 rebase，未 force-push，未推送。
- UI RED：`packages/studio_editor_ui/test/group_a4_local_ai_background_tasks_20261231_test.dart` 先对可编译的临时桩运行，`EXIT=1`，8 条均在断言上失败（例如 `Expected: not null / Actual: <null>`、缺少「后台处理」），不是缺库编译失败。偏差：R1 写的是 RED 只新增测试文件；为让失败落在断言上，当时放入了临时桩，随后用正式实现替换。
- 桌面 RED：`apps/studio_demo/test/linux_local_ai_background_executor_20261231_test.dart` 先对返回 `STUB` 的可编译桩运行，`EXIT=1`，D1–D5 共 5 条断言失败（`Expected: true / Actual: <false>`，`Expected: 'STEM_OUTPUT_EMPTY' / Actual: 'STUB'`，`Expected: 'MODEL_PACK_MISSING' / Actual: 'STUB'`）。同样使用了临时桩，不是缺文件编译失败。
- 实现中的修正：超分在提交时若擦除尚未完成，会记下源画面指纹，擦除完成后被标成过期。改为任务真正执行时、依赖完成后再解析上游，并在超分提交时把仍在排队或运行的同片段擦除任务写入 `dependsOn`；任一本地 AI 完成后再次核对下游。T1 的门闩原先在串行调度下只释放了已经开始的任务，测试改为持续释放直到全部结束。上游名称改为稳定代码，由 5 语种目录显示。
- GREEN：UI 切片 `EXIT=0`，`+8`，All tests passed。桌面适配器 `EXIT=0`，`+5`，All tests passed。桌面测试使用注入的假运行时、假分轨和假时长探测，不调用付费接口，不下载大模型权重。
- 静态检查：`flutter analyze --no-pub`。`packages/studio_editor_ui` 5 个文件仅有 `professional_workbench_panels.dart` 原有 3 条 info（1069、1087、1142），新增文件无问题。`apps/studio_demo` 3 个文件仅有 `main.dart` 原有 3 条 info，新增执行器与测试无问题。analyze 因 info 退出码为 1。
- 串行回归（`--concurrency=1 --timeout=30s`，一次一个进程）全部 `EXIT=0`：
  - `group_a4_local_ai_background_tasks_20261231_test.dart` +8
  - `linux_local_ai_background_executor_20261231_test.dart` +5
  - `group_a_effect_dependency_cascade_20261231_test.dart` +5
  - `group_a_background_auto_rerun_20261231_test.dart` +12
  - `group_a_local_ai_source_fingerprint_guard_20261230_test.dart` +13
  - `group_a_local_ai_relative_media_paths_20261231_test.dart` +13
  - `background_task_b3_task_center_test.dart` +4
  - `background_task_center_panel_m37_20261226_test.dart` +5
  - `full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart` +6
  - `ai_workbench_actions_m35_20261226_test.dart` +5
  - `background_scheduler_test.dart` +22
  - `group_a_step3_t20_t21_t22_scheduler_20261228_test.dart` +11
  - `linux_ai_action_runner_test.dart` +9
- 红线：3 个新增 UI 文件没有 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、`package:flutter/material.dart`、`Color(0x`、`DateTime.now`、`Timer.`、模态对话框、`剪映式`。`EditingBayTokens` 只用于 `minTouch` 与 `cardRadius`，颜色来自 `EditingBayPalette`。注释中出现的 “dart:io” 字样是说明文字，不是导入。
- 未改 `linux_ai_action_runner.dart` 的 `_separate`。R1 5.2 提到可同时保留旧入口的 `artifactPath` 兼容；本刀文件边界不含该文件，全部分轨由新适配器直接读取运行时结果。
- 调度器任务元数据仍写入中文 `titleZh`，与既有后台任务记录一致。任务中心对非中文语言若目录没有对应条目，可能仍显示该中文标题。本刀未改任务中心文件。
- 未做真机、付费接口、商店发行或六端全量验收，也不把这些标成通过。未合入 main。
