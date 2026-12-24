# Agent 时间线编辑操作能力路由 工程规划（R1）

- 对应需求：用户 `[t619u]` 第 2 项「时间线编辑操作能力路由建设（用来支持 Agent 时间线功能）」
- 基线：`feat/studio-foundation-20261125` @ `7c7a5eca`（PEC G52 合入后）
- 分支：`jiujiu/agent-timeline-routing-plan-20261224`（独立克隆 `/workspace/studio-agent-routing-plan-20261224`，push 已禁用）
- 性质：**纯文档 R1 规划**，只新增本文；不改任何生产代码、测试、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`，不改 SQLite `user_version=9`
- 关联规划：事务化 Undo / Redo R1（`b6bb903b`，`docs/studio/undo-redo/transactional-undo-redo-workbench-unification-plan-20261224.md`，下文简称「Undo R1」），其 U1 的 `CompoundEditOperation` / `beginEditSession` 是本规划「一次 Agent 意图 = 一步 undo」的底座
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试），本文属第一步，送字幕导出 / 音频 / 跨端 / 美术设计四方审阅，4/4 后进入各切片编码

---

## 1. 背景与目标

Agent 要能「看懂时间线 → 规划结构化编辑 → 安全落到工程 → 用户一步撤销」，前提是有一层**统一的时间线编辑操作能力路由**：把 Agent 发出的结构化调用（能力 id + JSON 参数）确定性地映射到文档层官方 `EditOperation`，并在映射前后做参数校验、并发守卫、审批与事务打包。当前代码里这层不存在（见第 2 节）：Agent 侧只有桩工具，工作台 AI 写回只认字幕和标记两类。

| 编号 | 目标 | 验收口径 |
| --- | --- | --- |
| G-1 | **读得准**：Agent 能读到真实时间线（轨道、片段、转场、效果、关键帧、字幕、标记、revision），不再是固定 `durationTicks: 24` | 只读能力返回值与 `ProjectDocument` 内容逐字段一致 |
| G-2 | **规划可校验**：Agent 输出的每个能力调用都有机器可读参数 Schema，未知字段、类型错、越界 tick、不存在的 id 一律拒绝并给出可修复提示 | 负例测试全覆盖 |
| G-3 | **不覆盖用户刚改的内容**：写入必须带 `expectedRevision`，与当前 revision 不一致即拒绝 | 冲突用例 |
| G-4 | **一次 Agent 意图 = 一步 undo/redo**：多步计划原子提交为一条历史记录，任一步失败整批不落库 | 提交后 `commands` 只增 1 条；失败后文档哈希不变 |
| G-5 | **预览与执行分离**：`dryRun` 返回将要发生的结构化 diff，不写库、不增 revision、不动 undo 栈 | dryRun 前后文档、revision、历史游标一致 |
| G-6 | **全量可扩展**：72 个 `EditOperation`（及 Undo R1 U3 补齐的新操作）都有路由或显式豁免，新增操作未登记即测试失败 | 守卫测试 |
| G-7 | **双端一套路由**：`StudioWorkspace`（SQLite 持久工程）与工作台 `ProjectCommandPort`（草稿 / 内存 / 浏览器）共用同一个路由器，不分叉 | 同一计划在两类端口上得到相同结果与相同错误码 |
| G-8 | **对齐剪映 / Adobe 的可扩展底座**：能力目录可被发现、可版本化，后续新增效果 / 转场 / 关键帧类型只需登记目录项与映射，不改路由核心 | 目录扩展用例 |

---

## 2. 主线 `7c7a5eca` 实码现状核对

### 2.1 `studio_agent`（纯 Dart 包，依赖 `studio_contracts`、`studio_model_install`、`crypto`，**不依赖 `studio_document`**）

| 文件:符号 | 现状 | 结论 |
| --- | --- | --- |
| `packages/studio_agent/lib/tool_registry.dart` `ToolRegistry.officialDefaults` | 注册 4 个工具：`timeline.inspect` 的 handler 固定返回 `{'clipId': args['clipId'], 'durationTicks': 24}`（桩）；`edit.propose` 为 `preview` 副作用且 `requiresApproval: true`，参数 `action` 只允许 `{'rename'}`，handler 只返回 `{'preview': true, ...}` 并累加计数；另有 `speech.preview`、`character.lookup` | **桩**，不读真实文档，不产生任何 `EditOperation` |
| 同文件 `ToolArgumentSchema` / `RegisteredTool.validate` | 参数只区分 `kind == 'string'`；**所有字符串值都经 `requireId`**（`studio_contracts.dart:12-15`，正则 `^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$`）；未知字段拒绝；无整数 / 有理数 / 布尔 / 数组 / 嵌套对象类型 | 无法表达 tick（`Q` 为 `{'n': '<整数字符串>', 'd': <int>}`）、字幕文本、标记标签等自由文本；**路由器需要新的参数 Schema**，且不能改坏现有 `ToolRegistry` 行为（既有 `format_repair_test` 依赖它） |
| 同文件 `ToolRegistry.forbiddenNames` | 禁止 `shell`、`net.*`、`payments.*`、`project.delete` 等 | 保留，路由器注册的能力沿用同一禁用名单 |
| `packages/studio_agent/lib/plan_validator.dart` `ToolCallPlan` / `PlanValidator` | `ToolCallPlan` 是**单个**调用 `{id, name, arguments}`；`PlanValidator.validate` 做解析、白名单、参数校验、不可信文本注入动词拒绝 | 没有「多步计划」结构，A1 需新增 `TimelineEditPlan`（有序步骤列表） |
| `packages/studio_agent/lib/agent_harness.dart` `AgentHarness` | 每轮最多执行一个工具调用；审批：`requiresApproval` 工具未批准则挂起，`applyApproved` 执行；格式修复后的提案使用新的确认键；`expectedRevision` 比对的是 `projectRevision[plan.arguments['clipId'] ?? 'project']`（`Map<String, int>`，由 `handEdit` 写入）；`applyLateResult` 丢弃过期结果 | 审批、去重、注入防护可复用；但 revision 守卫是**按 clipId 键的 int 旁路表**，与文档 `revision`（`BigInt`，`studio_document.dart:239`）不是同一个值，需要在 A4 统一到文档 revision |
| `packages/studio_agent/lib/format_repair.dart` `RepairCatalog` | 以已注册工具的名称 / 副作用 / 审批标记 / 参数 Schema 计算 `hash`，目录漂移即拒绝 | 能力目录变化会改变修复目录哈希，属预期；A1 需保证目录项排序稳定 |
| `packages/studio_agent/lib/edit_agent.dart` `EditAgentSession.proposeEditCommands` | 固定返回一条 `EditCommandProposal(commandId: 'cmd.cut.suggest', kind: 'Cut')`，并检查 Qwen3-1.7B 包是否安装 / 就绪；不调用付费 API、不打开 llama.cpp | **只建议，不执行**；A4 把它的建议改为能力调用（如 `timeline.clip.split`），不改变「缺包不阻塞手动编辑」规则 |
| `packages/studio_agent/lib/agent_scheduler.dart` `AgentScheduler` | Agent 作业排队 / 转向 / 取消 | 与时间线路由正交，A4 只复用，不改 |
| `packages/studio_agent/lib/capability_table.dart` `AgentCapabilityTable` | N0 本地 LLM 方案清单（planned / accepted 等状态） | 是模型 / 平台能力清单，不是时间线编辑能力目录；本规划另建目录，不混用 |
| `packages/studio_agent/lib/agent_codes.dart` | 已有 `TOOL_NOT_ALLOWED`、`TOOL_SCHEMA_INVALID`、`APPROVAL_REQUIRED`、`HAND_EDIT_CAS`、`LATE_RESULT_DROPPED`、`UNTRUSTED_INSTRUCTION_REFUSED` 等 | 复用；路由器新增码见 3.2.5 |
| Web 可用性 | `studio_agent.dart` 导出 `qwen_linux_runtime.dart`（`import 'dart:io'`） | 新路由库以**独立库入口**（如 `package:studio_agent/timeline_capability_router.dart`）暴露，Web 调用方按库导入，不经总入口；`dart compile js` 对 `dart:io` 不报错（本机实测），因此 Web-safe 以「新增文件及其导入闭包无 `dart:io` / `dart:ffi` / Flutter」静态扫描为准 |

### 2.2 工作台 AI 写回（`packages/studio_editor_ui/lib/ai_project_writeback.dart`）

- `ProjectCommandPort`（抽象）：`current`、`canUndo`、`canRedo`、`edit(EditOperation, {required BigInt expectedRevision})`、`undo`、`redo`。**端口本身能接收任意 `EditOperation`**，限制不在端口。
- 实现：`MemoryProjectCommandPort`（本文件，官方 `applyEdit` 代数 + 内存快照栈，revision 冲突抛 `REVISION_CONFLICT`）；`WorkspaceProjectCommandPort`（`studio_editor_ui.dart:74`，委托 `StudioWorkspace`）；`DraftBoundProjectPort`（`draft_bound_project_port.dart:12`，创作草稿，内部包 `MemoryProjectCommandPort`）；另有 `BrowserProjectCommandPort`（`studio_desktop_shell_app.dart` / `collab_session_bind.dart` 引用）。
- `EditorAiWritebackController.applySucceededOutcome`：`_operation` 只在 `outcome.capabilityId == 'asrSubtitles'` 时构造 `SetCaptions`（经 `CaptionAsrReapplyPlanner`，只追加不重叠的自动字幕，保护手改行，否则 `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED`），其余一律构造 `SetMarkers`（`[studio-ai]` 前缀标记）。调用点：`studio_editor_ui.dart:448`、`apps/studio_web/lib/main.dart:425`。
- 结论：**AI 写回只支持 `SetCaptions` / `SetMarkers` 两类**；没有能力目录、没有多步、没有 dryRun。

### 2.3 `studio_document` 的 `EditOperation`

- `packages/studio_document/lib/edit_algebra.dart:25` `sealed class EditOperation`，只有 `toJson()`；全仓非测试代码 `extends EditOperation` 共 **72** 个（`rg "extends EditOperation"` 统计，与 Undo R1 §2.3 一致）。
- `applyEdit(before, operation, {nextVersion, newId})`（`edit_algebra.dart:2345`）是纯函数：按运行时类型分派，失败抛 `StudioException(code)`。
- **没有通用的 `EditOperation` 反序列化入口**（全仓无 `EditOperation.fromJson` 之类），因此路由器需要自己维护「能力参数 → 构造 `EditOperation`」的映射表。
- 72 个操作按域：
  - 片段：`SplitClip`、`MoveClip`、`MoveClips`、`DeleteClip`、`TrimClip`、`SlipClip`、`RollCut`、`SlideClip`、`RippleDeleteClips`、`RippleTrimClip`、`LiftClips`、`PasteClips`、`GroupClips`、`UngroupClips`
  - 轨道：`AddTrack`、`RemoveTrack`、`SetTrackState`、`SetVisualTrackMuteSolo`、`SetAudioTrackState`
  - 画面 / 关键帧：`SetClipOpacity`、`SetOpacityKeyframe`、`RemoveOpacityKeyframe`、`SetClipTransform`、`SetTransformKeyframe`、`RemoveTransformKeyframe`、`SetClipCrop`、`SetClipColorBasic`、`SetRasterEffectKeyframe`、`RemoveRasterEffectKeyframe`
  - 转场：dissolve / lumaWipe / push / slide / wipe / dipToColor / irisWipe / clockWipe / zoom 各一对 Set / Remove（18 个）
  - 变速 / LUT：`SetSpeedCurve`、`RemoveSpeedCurve`、`SetFileLut`、`RemoveFileLut`
  - 音频：`SetClipGain`、`SetGainKeyframe`、`RemoveGainKeyframe`、`SetMasterAudio`、`SetAudioBusRoutes`、`ExtractAudioClip`、`LinkAudioVideo`、`UnlinkAudioVideo`、`AppendAudioAsset`
  - 字幕 / 标记：`SetCaptions`、`SetCaptionMotion`、`ExplicitSourceCaptionCrop`、`SetMarkers`
  - 素材 / 代理：`AppendVideoAsset`、`AttachPreviewProxies`、`DiscardPreviewProxies`
  - 嵌套 / 其他：`MakeCompound`、`UpgradeNest`、`CommitNestedWriteback`、`SetSequenceBackgroundRgba`、`RenameProject`
- 缺口（沿用 Undo R1 §2.4）：clip 遮罩增删改 / 反转 / 启停（M-1）、遮罩静态 transform（M-2）、遮罩 transform 关键帧（M-3）、字幕样式 `textStyle`（M-4）、通用效果启停（M-5）没有对应 `EditOperation`；工作台草稿专有字段 M-6～M-9 未走文档操作。

### 2.4 `studio_sdk` `StudioWorkspace`

- `edit(EditOperation, {required BigInt expectedRevision})`（`studio_sdk.dart:373`）：`AppendVideoAsset` / `AttachPreviewProxies` / `DiscardPreviewProxies` 直接拒绝 `CONTROLLED_IMPORT_REQUIRED`，其余走 `_commitImportedEdit` → 仓库命令 → `_durableCommit()`。
- `undo` / `redo` / `invertCommand`（`:297` / `:342` / `:322`）基于持久命令历史；`commandLog`（`:316`）列出命令；`canUndo` / `canRedo` 读历史游标。
- 每次成功提交 revision 递增；revision 不匹配由仓库拒绝（`REVISION_CONFLICT`）。
- 当前主线**没有** `CompoundEditOperation` / `beginEditSession`（Undo R1 U1 尚未编码）。

### 2.5 缺口小结

1. 没有能力目录：Agent 无法发现「能做哪些时间线编辑、参数是什么」。
2. `timeline.inspect` 是桩；没有真实只读观测。
3. 参数 Schema 只能校验 id 形态字符串，不能表达时间、数值、布尔、列表、嵌套结构与自由文本。
4. 没有多步计划结构，也没有把多步打包成一步 undo 的事务提交。
5. Agent harness 的 revision 守卫与文档 revision 脱节。
6. 工作台 AI 写回只支持字幕 / 标记，且与 Agent 工具侧没有共用路由。

---

## 3. 能力路由架构设计

### 3.1 总体结构

```
Agent（LLM / EditAgent / 工作台 AI 面板）
   │  TimelineEditPlan{planId, expectedRevision, mode: dryRun|apply, steps:[{stepId, capabilityId, args}], label}
   ▼
TimelineCapabilityRouter（纯 Dart，Web-safe）
   ├─ TimelineCapabilityCatalog   能力目录：Schema / 域 / 副作用等级 / 映射 / 支持状态
   ├─ 参数与引用校验             未知字段、类型、tick 范围、track/clip/effect id 存在性
   ├─ expectedRevision 守卫      与 TimelineEditPort.revision 比对
   ├─ 逐步编译 + applyEdit       在内存副本上顺序应用，收集结构化 diff
   ├─ dryRun                     返回 diff 与预测 revision，不写端口
   └─ apply                      单步 → port.edit(op)；多步 → port.edit(CompoundEditOperation)（U1）
   ▼
TimelineEditPort（路由器定义的端口）
   ├─ WorkspaceTimelineEditPort   → StudioWorkspace（SQLite）
   └─ CommandPortTimelineEditPort → ProjectCommandPort（Workspace / Memory / DraftBound / Browser）
```

放置位置（待审阅确认，默认方案）：
- 目录、计划结构、路由器、错误码、只读观测、`TimelineEditPort` 抽象放在 `packages/studio_agent/lib/`（独立库入口，纯 Dart）。需要让 `studio_agent` 新增对 `studio_document` 的依赖（`studio_document` 主入口可 `dart compile js` 成功，纯 Dart）。
- `StudioWorkspace` 适配器放 `studio_sdk`；`ProjectCommandPort` 适配器放 `studio_editor_ui`（A4）。这样 `studio_agent` 不依赖 `studio_sdk`（后者含 `dart:io`）。

### 3.2 能力目录与元数据（Capability Catalog / Discovery）

每个目录项 `TimelineCapabilityDescriptor`：

| 字段 | 说明 |
| --- | --- |
| `capabilityId` | 点分小写，如 `timeline.clip.trim`、`timeline.track.add`、`timeline.effect.set`、`timeline.caption.set`、`timeline.query.inspect` |
| `domain` | `query` / `clip` / `track` / `transition` / `effect` / `keyframe` / `mask` / `caption` / `audio` / `marker` / `nest` / `project` |
| `paramsSchema` | 结构化参数 Schema（见下），可导出为 JSON 供 LLM 工具描述与 `FormatRepair` 使用 |
| `sideEffect` | `readOnly` / `reversibleEdit` / `destructiveEdit`（删除片段 / 轨道 / 涟漪删除等大范围改动）/ `requiresApproval`（需用户显式确认后才执行） |
| `editOperationKinds` | 映射到的 `EditOperation.toJson()['kind']`，如 `trimClip`；只读能力为空 |
| `supportStatus` | `routed`（已落地）/ `pendingU3`（等待 Undo R1 U3 补齐操作）/ `exempt`（豁免，附理由与豁免码） |
| `since` / `deprecated` | 目录版本与废弃标记，便于扩展 |

参数 Schema 类型（替代 `ToolArgumentSchema` 的单一 id 字符串）：`id`（沿用 `requireId`）、`string`（自由文本，限制长度、禁 NUL）、`integer`、`number`（有限浮点）、`boolean`、`time`（`Q` JSON `{'n','d'}`，或 `{'ticks': <int>, 'timescale': <int>}`，A1 审阅定一种为主、另一种可选）、`enum`、`array<T>`、`object`（字段表 + `additionalProperties: false`）。默认**拒绝未知字段**。

目录发现：`catalog.describe({domain?, includeUnsupported = false})` 返回稳定排序的 JSON 列表；`catalog.hash` 供修复目录与审批绑定（目录变化后旧审批失效）。

首批目录（示意，A2 / A3 落地时以实码为准）：

| capabilityId | 域 | 副作用 | 映射 | 状态 |
| --- | --- | --- | --- | --- |
| `timeline.query.inspect` | query | readOnly | — | A1 |
| `timeline.query.clip` / `timeline.query.capabilities` | query | readOnly | — | A1 |
| `timeline.clip.split` | clip | reversibleEdit | `SplitClip` | A2 |
| `timeline.clip.trim` / `timeline.clip.rippleTrim` | clip | reversibleEdit | `TrimClip` / `RippleTrimClip` | A2 |
| `timeline.clip.move` / `timeline.clip.moveMany` | clip | reversibleEdit | `MoveClip` / `MoveClips` | A2 |
| `timeline.clip.delete` / `timeline.clip.rippleDelete` | clip | destructiveEdit + requiresApproval | `DeleteClip` / `RippleDeleteClips` | A2 |
| `timeline.clip.slip` / `roll` / `slide` | clip | reversibleEdit | `SlipClip` / `RollCut` / `SlideClip` | A2 |
| `timeline.clip.lift` / `paste` / `group` / `ungroup` | clip | reversibleEdit | `LiftClips` / `PasteClips` / `GroupClips` / `UngroupClips` | A3 |
| `timeline.track.add` / `remove` / `setState` | track | remove 为 destructiveEdit | `AddTrack` / `RemoveTrack` / `SetTrackState` | A2 |
| `timeline.track.setAudioState` | track | reversibleEdit | `SetAudioTrackState` | A2 |
| `timeline.track.setVisualMuteSolo` | track | — | `SetVisualTrackMuteSolo` | **exempt**：视频 / 字幕轨静音 / solo 在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`（`track_state.dart:164/167/227`），路由同样拒绝并透传该码，不打开 |
| `timeline.transition.set.<type>` / `remove.<type>`（9 类） | transition | reversibleEdit | 对应 Set / Remove | A2（dissolve、wipe）/ A3（其余） |
| `timeline.clip.setOpacity` / `setTransform` / `setCrop` / `setColorBasic` | effect | reversibleEdit | 对应 Set | A2（opacity、transform）/ A3 |
| `timeline.keyframe.setOpacity` / `setTransform` / `setRaster` 及 remove | keyframe | reversibleEdit | 对应 Set / Remove | A3 |
| `timeline.effect.setSpeedCurve` / `setFileLut` 及 remove | effect | reversibleEdit | 对应 | A3 |
| `timeline.caption.set` / `setMotion` / `explicitSourceCrop` | caption | reversibleEdit | `SetCaptions` / `SetCaptionMotion` / `ExplicitSourceCaptionCrop` | A2（set，复用 ASR 手改保护规则）/ A3 |
| `timeline.marker.set` | marker | reversibleEdit | `SetMarkers` | A2 |
| `timeline.audio.setClipGain` / `setGainKeyframe` / `removeGainKeyframe` / `setMaster` / `setBusRoutes` / `extract` / `link` / `unlink` / `appendAsset` | audio | reversibleEdit | 对应 | A2（gain、master）/ A3 |
| `timeline.asset.appendVideo` / `attachPreviewProxies` / `discardPreviewProxies` | project | — | 对应 | **exempt**：`StudioWorkspace.edit` 拒绝 `CONTROLLED_IMPORT_REQUIRED`，只能走受控导入；路由返回同码 |
| `timeline.nest.makeCompound` / `upgrade` / `commitWriteback` | nest | requiresApproval | 对应 | A3（`CommitNestedWriteback` 需 blob，端口能力不足时返回明确码） |
| `timeline.project.rename` / `timeline.sequence.setBackground` | project | reversibleEdit | `RenameProject` / `SetSequenceBackgroundRgba` | A3 |
| `timeline.mask.*`（M-1～M-3）、字幕样式（M-4）、通用效果启停（M-5） | mask / caption / effect | reversibleEdit | U3 新操作 | **pendingU3**，目录中可见但执行返回 `CAPABILITY_PENDING` |

### 3.3 统一路由器 `TimelineCapabilityRouter`

#### 3.3.1 计划结构

```json
{
  "planId": "plan-0001",
  "expectedRevision": "12",
  "mode": "dryRun",
  "label": "Agent：删除静音段并补字幕",
  "steps": [
    {"stepId": "s1", "capabilityId": "timeline.clip.split", "args": {"clipId": "c1", "at": {"n": "48", "d": 1}}},
    {"stepId": "s2", "capabilityId": "timeline.clip.rippleDelete", "args": {"clipIds": ["c1-r"]}}
  ]
}
```

- `expectedRevision` 用字符串承载 `BigInt`，与文档 JSON 中 revision 的表示一致。
- 后续步骤可以引用前面步骤新建的 id（如 split 的右半段 id）：A2 规定由路由器按确定性规则生成新 id（见 3.3.4），或允许步骤用 `"$s1.rightId"` 形式引用前步输出；二选一，审阅定。

#### 3.3.2 校验顺序（任一失败即返回，不写端口）

1. 计划结构：未知顶层字段、`steps` 为空或超过上限（默认 64 步，审阅定）、重复 `stepId`。
2. 能力存在：未知 `capabilityId` → `CAPABILITY_UNKNOWN`，并在 `hint` 中给出同域相近能力。
3. 支持状态：`pendingU3` → `CAPABILITY_PENDING`；`exempt` → 该豁免码。
4. 参数 Schema：缺必填、类型错、未知字段、枚举越界、文本超长。
5. 引用存在性：`trackId` / `clipId` / `effectId` / `transitionId` / `assetId` 在（当前步之前的）内存副本中存在；不存在 → `REF_NOT_FOUND`，`hint` 列出可选 id（截断到前 N 个）。
6. 时间范围：tick 非负、分母合法（`Q.fromJson` 规则）、位于片段 / 序列范围内；越界 → `TIME_OUT_OF_RANGE`。
7. 文档代数：在内存副本上 `applyEdit`，其抛出的 `StudioException.code` 原样透传（如 `FEATURE_NOT_IMPLEMENTED`、轨道锁定等既有拒绝码），路由器不放宽任何既有准入规则。

#### 3.3.3 乐观并发 `expectedRevision`

- `dryRun` 与 `apply` 都要求 `expectedRevision`；与 `port.revision` 不同 → `REVISION_CONFLICT`，`hint` 给出当前 revision，Agent 需重新 inspect 后再规划。
- `apply` 提交时再把同一个 `expectedRevision` 传给端口，由端口 / 仓库做最终 CAS，防止校验与提交之间被插入修改。
- 与 `AgentHarness.handEdit` 的关系：A4 让 harness 以文档 revision 作为 `expectedRevision` 来源，逐步取代按 clipId 键的 int 旁路表（保留旧接口兼容既有测试）。

#### 3.3.4 干跑 / 预览 diff 与真实执行分离

- `dryRun`：只在内存副本上执行，返回 `TimelinePlanResult{ok, baseRevision, predictedRevision, steps:[{stepId, ok, code?, diff}], diff, approvalRequired}`。`diff` 为结构化差异：新增 / 删除 / 修改的实体 id 与字段前后值（按实体 id 对齐，忽略 `version` 字段变化），以及总时长变化。
- `dryRun` 前后：端口文档哈希、revision、`canUndo` / `canRedo`、`commandLog` 条数全部不变。
- 确定性：内存 `applyEdit` 需要 `newId` / `nextVersion`。路由器使用**确定性分配器**（如 `agent-<planId>-<stepId>-<n>` 与版本号 = 当前最大值 + 1），保证同一计划同一文档的 dryRun 结果与随后 apply 的结果 id 一致；持久端口提交时若由仓库分配 id，A2 需核对二者一致或在结果中返回实际 id 映射（列入审阅问题）。

#### 3.3.5 事务打包：一次 Agent 意图 = 一步 undo/redo

- 单步计划：`port.edit(op, expectedRevision)`，本来就是一条历史记录。
- 多步计划：全部步骤先在内存副本上顺序编译并应用；**全部成功**后，把步骤封装为 Undo R1 U1 的 `CompoundEditOperation(label, steps)`，以计划的 `expectedRevision` 一次提交 → `commands` 只增 1 条，一次 undo 回到计划前，一次 redo 重做整段。
- 任一步失败：不调用端口，返回失败步骤的 `stepId` 与错误码；文档、revision、历史不变，**不留半截脏状态**。
- 多步计划结果与原文档内容相同（no-op）：不写命令，返回 `noDocumentChange: true`。
- 依赖：U1 未合入前，多步 `apply` 返回 `TRANSACTION_UNAVAILABLE`，**不退化为逐条提交**（否则一次意图会变成多步 undo）；多步 `dryRun` 不受影响。单步路由可先行。
- 审批：计划中任一步为 `requiresApproval` 或 `destructiveEdit`，`apply` 必须携带与「计划内容哈希 + 目录哈希 + expectedRevision」绑定的审批凭据；缺失 → `APPROVAL_REQUIRED` 并附 dryRun diff 供界面展示；计划或目录变化后旧凭据失效。复用 `AgentHarness` 的审批与修复后新确认键机制。

#### 3.3.6 统一结构化错误

`TimelineRouteError{code, stepId?, path, message, hint?, recoverable, currentRevision?}`。

| 码 | 含义 | 可恢复 |
| --- | --- | --- |
| `PLAN_INVALID`（复用） | 计划结构错误 | 是（`FormatRepair` 可修格式） |
| `CAPABILITY_UNKNOWN` | 能力不存在 | 是（改用相近能力） |
| `CAPABILITY_PENDING` | 已登记但待 U3 补齐 | 否 |
| `CAPABILITY_EXEMPT` | 显式豁免（附原始码） | 否 |
| `TOOL_SCHEMA_INVALID`（复用） | 参数不合 Schema / 未知字段 | 是 |
| `REF_NOT_FOUND`（透传） | id 不存在 | 是（hint 给候选） |
| `TIME_OUT_OF_RANGE` | tick 越界 | 是 |
| `REVISION_CONFLICT`（复用） | revision 过期 | 是（重新 inspect） |
| `APPROVAL_REQUIRED`（复用） | 需要审批 | 是（走审批） |
| `TRANSACTION_UNAVAILABLE` | 多步提交依赖的 U1 未就绪 | 否 |
| 文档代数既有码 | 原样透传 | 视码而定 |

`recoverable: true` 的错误交给 `FormatRepair` / Agent 重试修正；重试次数沿用 `BudgetController`。

### 3.4 只读时间线观测能力（Read / Inspect Surface）

替换 `timeline.inspect` 桩，新增（均为 `readOnly`）：

- `timeline.query.inspect`：参数 `{sequenceId?, trackIds?, range?, detail?: summary|full, limit?, cursor?}`。返回 `{revision, sequenceId, duration, tracks:[{trackId, kind, index, locked, syncLock, muted?, clips:[{clipId, start, end, sourceIn, sourceOut, assetId?, effects:[...], keyframes 摘要}]}], transitions:[...], markers:[...], captions 摘要, playhead?, selection?}`。
- `timeline.query.clip`：单个片段完整结构。
- `timeline.query.capabilities`：目录发现（3.2）。
- 输出大小受限：默认摘要 + 分页 `cursor`，避免超出本地小模型上下文。
- 播放头 / 选区不属于文档数据：由宿主通过可选的 `TimelineViewStateProvider` 提供；没有提供者时字段省略，不伪造。
- 兼容：`ToolRegistry.officialDefaults` 的 `timeline.inspect` 保持原样（既有测试依赖），新能力以新 id 注册；是否在后续把旧桩改为委托新能力，列入审阅问题。

### 3.5 工作台与 SDK 双端桥接

```dart
abstract interface class TimelineEditPort {
  ProjectDocument get current;
  BigInt get revision;
  bool get supportsCompound;          // U1 合入后为 true
  Future<ProjectDocument> commit(EditOperation op, {required BigInt expectedRevision});
  Future<ProjectDocument> undo({required BigInt expectedRevision});
  Future<ProjectDocument> redo({required BigInt expectedRevision});
}
```

- `WorkspaceTimelineEditPort`（`studio_sdk`）：委托 `StudioWorkspace.edit/undo/redo`，持久历史。
- `CommandPortTimelineEditPort`（`studio_editor_ui`）：委托任意 `ProjectCommandPort`（`WorkspaceProjectCommandPort` / `MemoryProjectCommandPort` / `DraftBoundProjectPort` / `BrowserProjectCommandPort`）。
- 路由、校验、diff、错误码只实现一次；端口只负责提交与 revision 读取，避免两套路由分叉。
- 工作台草稿时间线（Undo R1 S-1 `DesktopWorkbenchSession` 的内存快照栈）在 U2 统一历史门面落地前，不直接接入路由；A4 只接 `ProjectCommandPort` 系列，草稿主栈接入随 U2 评估，避免 Agent 写入绕过 undo。
- `EditorAiWritebackController`：A4 改为把 AI 结果转换为能力调用（`timeline.caption.set` / `timeline.marker.set`），经路由器执行；保留 ASR 手改保护与 `AI_WRITEBACK_*` 错误码的对外行为。

---

## 4. 分片规划

顺序：A1 → A2（多步提交依赖 Undo R1 U1 合入）→ A3（依赖 U1，遮罩等依赖 U3）→ A4。每个切片独立分支、TDD、四方复测，4/4 后由啾啾核验合入 `feat/studio-foundation-20261125` 并推送；不合 `main`。

### 4.1 A1：只读观测 + 路由器核心框架（纯 Dart，Web-safe）

- 新增：`TimelineCapabilityCatalog`、参数 Schema、`TimelineEditPlan`、`TimelineCapabilityRouter`（校验、`expectedRevision` 守卫、内存逐步应用、结构化 diff、dryRun）、`TimelineRouteError`、`TimelineEditPort` 抽象、只读能力 `timeline.query.*`。
- 内存端口实现（基于 `applyEdit`）用于测试。
- 不改 `ToolRegistry.officialDefaults` 与既有 `studio_agent` 测试行为。
- 验收：真实文档 inspect 与文档逐字段一致；各类负例错误码与 hint；dryRun 不改文档 / revision / 历史；revision 冲突拒绝。

### 4.2 A2：首批高频编辑能力 + 一步 undo

- 能力：split / trim / rippleTrim / move / moveMany / delete / rippleDelete / slip / roll / slide、track add / remove / setState / setAudioState、dissolve 与 wipe 转场 set / remove、opacity / transform、caption set（含 ASR 手改保护）、marker set、clip gain / master audio。
- 单步提交；多步经 `CompoundEditOperation` 一次提交（依赖 U1）；审批凭据绑定。
- 验收：每个能力 dryRun diff 与 apply 结果一致；多步成功只增 1 条命令，一次 undo / redo 往返；多步中途失败零写入；U1 未就绪时多步 apply 返回 `TRANSACTION_UNAVAILABLE`。

### 4.3 A3：全量覆盖 + 自动发现 + 守卫

- 覆盖其余 `EditOperation`（剪贴板、分组、其余 7 类转场、关键帧、变速、LUT、音频路由 / 提取 / 链接、字幕动效、嵌套、背景、重命名等）；显式豁免受控导入 3 个与视频 / 字幕轨静音 solo。
- 接入 U3 补齐的遮罩 / 字幕样式 / 通用效果操作，状态由 `pendingU3` 改为 `routed`。
- `timeline.query.capabilities` 输出完整目录。
- 守卫测试：枚举 `sealed EditOperation` 全部子类（或静态扫描 `extends EditOperation`），每个子类必须出现在某目录项的 `editOperationKinds` 中，或在豁免表中有理由；新增子类未登记即失败。`CompoundEditOperation` 作为事务容器单独登记，不作为 Agent 可直接调用的能力。

### 4.4 A4：工作台与 Agent 端到端闭环

- `WorkspaceTimelineEditPort`、`CommandPortTimelineEditPort`；`EditorAiWritebackController` 改走路由；`AgentHarness` 接入多步计划、审批、文档 revision 守卫；`EditAgentSession` 建议改为能力调用。
- 端到端用例：inspect → 规划多步 → dryRun → 审批 → apply → 一步 undo → redo；失败回滚；过期 revision 拒绝；草稿 / 内存 / 浏览器端口与 SQLite 端口结果一致。
- UI 展示（审批 diff、错误提示）的视觉与交互交由美术设计侧对齐，A4 只提供数据接口与最小接入。

---

## 5. 测试矩阵（TDD）

| 切片 | 用例 | 期望 |
| --- | --- | --- |
| A1 | R1 inspect 真实多轨工程 | 与 `ProjectDocument.toJson()` 逐字段一致，含 revision |
| A1 | R2 inspect 分页 / 大小上限 | 返回 `cursor`，不超上限 |
| A1 | R3 未知能力 / 未知字段 / 类型错 / 缺必填 | `CAPABILITY_UNKNOWN` / `TOOL_SCHEMA_INVALID`，带 path |
| A1 | R4 不存在的 clipId / trackId | `REF_NOT_FOUND`，hint 给候选 |
| A1 | R5 tick 越界 / 非法 `Q` | `TIME_OUT_OF_RANGE` / `TIME_*` |
| A1 | R6 `expectedRevision` 过期 | `REVISION_CONFLICT`，带 currentRevision |
| A1 | R7 dryRun 前后 | 文档哈希、revision、`canUndo`/`canRedo` 不变 |
| A1 | R8 `pendingU3` / 豁免能力 | `CAPABILITY_PENDING` / 豁免码 |
| A1 | R9 目录哈希稳定 | 注册顺序不同，哈希相同 |
| A2 | E1 每个首批能力 dryRun 与 apply | diff 与实际变化一致 |
| A2 | E2 3 步计划 apply | `commands` +1，revision +1 |
| A2 | E3 E2 后一次 undo / redo | 回到计划前 / 重做整段 |
| A2 | E4 第 2 步失败 | 零写入，返回 stepId 与码 |
| A2 | E5 删除类无审批凭据 | `APPROVAL_REQUIRED`，附 diff |
| A2 | E6 审批后计划被改 | 旧凭据失效 |
| A2 | E7 ASR 字幕覆盖手改行 | `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED` 语义保留 |
| A2 | E8 视频轨静音 | `FEATURE_NOT_IMPLEMENTED` 透传 |
| A3 | C1 守卫：72 + U3 新操作全登记或豁免 | 未登记即失败 |
| A3 | C2 每个 routed 能力 undo/redo 往返 | 内容一致 |
| A4 | W1 SQLite 端口与各 `ProjectCommandPort` 同一计划 | 结果与错误码一致 |
| A4 | W2 harness 端到端：inspect → dryRun → 审批 → apply → undo | 一步还原 |
| A4 | W3 用户手改后 Agent 迟到计划 | `REVISION_CONFLICT`，不覆盖 |
| 全部 | Web-safe 扫描 | 新增文件及导入闭包无 `dart:io` / `dart:ffi` / Flutter |

以上均为云端 Linux CPU 本机口径，不代表真机、付费接口或商店发行验收。

---

## 6. 红线与边界

- 零触碰付费 API、大模型权重下载；不宣称真实推理。
- 零字幕烧录：字幕能力只改字幕数据 / 侧车，不把字幕或标记烧进 MP4 或预览。
- 不改 `schemas/project.schema.json`，SQLite `user_version` 保持 9；事务记录格式沿用 U1 的 `compoundEdit` 命令 payload，不新增表。
- `studio_agent` 与 `studio_document` 保持纯 Dart、Web-safe；新路由库独立入口，不经导出 `dart:io` 运行时的总入口。
- 不放宽既有准入：视频 / 字幕轨静音 solo `FEATURE_NOT_IMPLEMENTED`、`SetAudioTrackState` 语义、`syncLock` 不开、受控导入 `CONTROLLED_IMPORT_REQUIRED`、PEC 遮罩准入拒绝码。
- 不改 `ExplicitSourceCaptionCrop` 的既有关闭语义；源字幕裁切能力只按现状路由。
- 不改编辑器命令逆操作、音频 underrun、跨端 / RTC 范围。
- 不触碰共享检出 `/workspace/agent-foundation-20261125` 与他人工作区；不推送、不合 `main`。

---

## 7. 待四方审阅的问题

**字幕导出**
1. `timeline.caption.set` 是否必须复用 `CaptionAsrReapplyPlanner` 的「只追加不重叠、保护手改行」规则？Agent 明确要求替换手改字幕时，是否需要单独的 `requiresApproval` 能力，还是一律拒绝？
2. 字幕样式（M-4）在 U3 给出结论前，目录标 `pendingU3` 是否合适？

**音频**
1. 音频能力（gain、gain 关键帧、master、bus 路由、提取、链接）首批范围是否合理？是否需要把 `SetAudioTrackState` 的静音 / solo 纳入 A2？
2. Agent 多步计划中音频与画面编辑混合时，是否有需要在路由层保证的顺序约束（例如先提取音频再调增益）？

**跨端**
1. 路由核心放 `studio_agent` 并新增 `studio_document` 依赖、SDK / 工作台适配器分开放置，是否会造成 Web 或移动端依赖问题？
2. `expectedRevision` 以字符串承载 `BigInt`、时间参数以 `Q` JSON 表示，跨端（含 Web、协同）是否一致？
3. 确定性 id 分配与持久仓库分配是否需要统一规则？

**美术设计**
1. dryRun diff 的结构（实体增删改、字段前后值、时长变化）是否足以支撑审批界面里「将要发生什么」的可视化展示？
2. 能力目录的域划分与 `capabilityId` 命名是否便于后续在 Agent 面板 / 能力清单中分组展示？
3. 遮罩、滤镜、特效、转场类能力在 `pendingU3` 阶段的展示方式（可见但不可用 + 原因）是否可接受？

**共同**
1. 多步计划在 U1 未合入时返回 `TRANSACTION_UNAVAILABLE` 而不逐条提交，是否同意？
2. 步骤间引用前步新建 id 采用「确定性生成」还是「`$stepId.field` 引用」？

---

---

## 9. R2 补全：剪映交互与行为对齐明细（2026-12-24）

依据用户 `[t623u]` 与 `[t624u]` 要求（所有功能规划与编码均须对齐剪映交互逻辑与行为习惯），在不改 `schemas/project.schema.json`、不打破红线的前提下，将以下剪映对齐细则固化为 A2–A4 验收标准：

| 维度 | 剪映行为习惯 | 本路由规划对应细则 |
| --- | --- | --- |
| 轨道角色模型 | 明确区分「主轨（磁吸/连续）」「画中画（叠层自由定位）」「音频轨」「字幕/文本轨」 | `timeline.query.inspect` 对每条轨道输出确定性 `role`（`mainVideo` / `pipVideo` / `audio` / `caption`），首条视频轨默认 `mainVideo`，其余视频轨为 `pipVideo`；Agent 规划与预览卡片均按中文轨道角色展示 |
| 主轨删除与裁剪 | 主轨删片段/修剪后默认波纹闭合不留黑场，画中画删除只删本段不动主轨 | 区分 `timeline.clip.delete`（留空）与 `timeline.clip.rippleDelete`（波纹闭合）、`trim` 与 `rippleTrim`；A4 Agent 规划提示默认主轨删除优先选 `rippleDelete`、画中画优先选 `delete`，且破坏性删除均强制绑定 `approvalToken` |
| 分割与连续编排 | 在播放头/指定点分割后立即选中后半段并可接续加转场、变速或删除 | `timeline.clip.split` 确定性产出 `leftClipId` / `rightId` / `rightClipId`，后续步骤通过 `$stepId.rightClipId` 衔接，无需二次查询 |
| 局部属性修改 | 在剪映属性面板只调缩放或旋转时，位置/锚点等未改动参数原样保留 | `timeline.clip.setTransform` 与 `timeline.audio.setMaster` 均为局部增量合并（patch），未传键保留既有值或标准默认单位变换，严禁整包覆盖清零 |
| 字幕自动生成与手改保护 | 剪映智能字幕识别/批量改字不随意覆盖用户精修文本，且字幕与画面可独立开关 | `timeline.caption.set` 默认 `automatic: true` 守住 `MANUAL_FIELD_LOCKED` 保护，零烧录进 MP4/预览；样式独立能力待 U3 落地后由 `pendingU3` 晋升 |
| 多步 AI 剪辑撤销粒度 | 一次 AI 粗剪/批处理操作在用户点「撤销」时整组一次退回，不碎成十几步 | 多步计划强制通过 U1 `CompoundEditOperation` 打包为 1 条命令、1 次 revision 递增、1 步 Undo/Redo，中途任一步失败全量原子回滚 |
| 审批与预览体验 | 剪映 AI 操作先给可见预览/改动摘要再确认执行，无弹窗打断 | `dryRun` 返回与 `apply` 同构的实体增删改与受影响区间摘要，A4 接入页内审批卡片（遵循 `EditingBayTokens`、触控 `>= 48×48dp`、零弹窗） |

## 8. 修改记录（R1–R2）

| 日期 | 版本 | 修改内容 | 依据 |
| --- | --- | --- | --- |
| 2026-12-24 | R1 | 新建本文：核对 `7c7a5eca` 实码（`ToolRegistry.officialDefaults` 桩、`ToolArgumentSchema` 仅 id 字符串、`ToolCallPlan` 单调用、`AgentHarness` 按 clipId 键的 int revision 旁路、`EditAgentSession` 只建议 `cmd.cut.suggest`、`EditorAiWritebackController` 仅 `SetCaptions` / `SetMarkers`、72 个 `EditOperation` 且无反序列化入口、`StudioWorkspace.edit` 受控导入拒绝），设计能力目录、`TimelineCapabilityRouter`、只读观测、`TimelineEditPort` 双端桥接，规划 A1～A4、测试矩阵、红线与四方审阅问题 | 用户 `[t619u]` 第 2 项 |
| 2026-12-24 | R2 | 增补 §9「剪映交互与行为对齐明细」，将轨道角色（主轨/画中画/音频/字幕）、主轨波纹与画中画非波纹语义、分割后确定性接续 ID、变换/主总线局部更新、字幕手改保护、多步 AI 剪辑一步撤销及页内审批预览对齐剪映固化为规划验收标准 | 用户 `[t623u]`、`[t624u]` |
