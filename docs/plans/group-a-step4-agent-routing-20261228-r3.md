# 组 A 补缺·第四步规划：Agent 只读查询、视觉轨静音独奏、粘贴与嵌套写回路由（R3 修订稿）

- 日期：2026-12-28（Asia/Shanghai，UTC+8）
- 分支：`feat/studio-foundation-20261125`
- 核对基线：代码内容与远端 `28fecad5` 一致；起草 R3 时远端 `origin/feat/studio-foundation-20261125` 顶端为 `97655741`（`28fecad5` 之后仅更新了 `docs/plans/` 下的规划文档，源码无变化）
- 上位规划：`docs/plans/group-a-gaps-20261228-r7.md`（第二章、第五章第 4 项、第六章 T9–T11）与 `docs/plans/HANDOFF.md`
- 流程依据：`docs/studio/DEVELOPMENT-PROCESS.md`
- 状态：**R3 修订稿，供字幕导出、音频、跨端、美术设计四方审核；未获 4/4 同意前不开始编码。**

### 相对 R2（`group-a-step4-agent-routing-20261228-r2.md`）的修订说明

1. **粘贴恢复增益与静音**：按四方对 R2 的审核意见，复制时把每个源片段的会话 `gainDb` 与 `muted` 存入会话剪贴板；粘贴时按新片段与源片段的对应关系恢复，并保留覆盖/插入粘贴切出的剩余片段的原增益与静音。媒体映射、属性恢复与粘贴记为同一步撤销（3.2）。
2. **外部端口提交时拒绝**：`CommandPortTimelineEditPort.commit` 拒绝 `PasteClips` 与 `CommitNestedWriteback`，包括复合操作内的这两项；两个端口继续拦截 `PANEL_SESSION_ACTIVE`（3.1）。
3. **关闭工程清空剪贴板**：在 `_performOpenHub` 与同样离开工作台工程的 `openPlayPresentation` 中调用 `clearClipboard()`（3.2）。
4. **同步更新文件边界与 T10、T11**。其余 R2 决定保持不变，`timeline.audio.appendAsset` 仍不接线。

### 相对初稿（`group-a-step4-agent-routing-20261228.md`）的修订说明

1. **完整纳入粘贴与嵌套写回的前置条件建设与接线**：按 R7 第五章第 4 项，第四步是组 A 补缺最后一步。不再把 `timeline.clip.paste` 与 `timeline.nest.commitWriteback` 的前置条件推迟到「第四步续」，改为在第四步内按「4A 只读查询与视觉轨静音独奏 → 4B 粘贴前置条件与接线（T10）→ 4C 嵌套写回前置条件与接线（T11）」串行完成。`timeline.audio.appendAsset` 仍保持不接线。
2. **补齐 `CommandPortTimelineEditPort` 旁路核查**：实查 `UI/studio_desktop_shell_app.dart:494-498, 1221-1222` 与 `UI/command_port_timeline_edit_port.dart:13-46`，当 `widget.projectPort != null` 时，`AgentConversationPage` 使用的同一个 `agentHarness` 会走 `CommandPortTimelineEditPort` 而绕过 `WorkbenchTimelineEditPort`。R2 明确把 `PANEL_SESSION_ACTIVE` 拦截覆盖到两个端口，并明确视觉轨校验在目录编译器、文档层与端口层三处兜底，确保不可绕过。
3. **更新状态与基线说明**：明确本规划文稿会推送供审、编码在 4/4 前保持阻塞；更新顶端提交号 `b3af913e`（代码同 `28fecad5`）。

路径简称：`UI = packages/studio_editor_ui/lib`，`AGENT = packages/studio_agent/lib`，`DOC = packages/studio_document/lib`。

---

## 一、目标与范围对照

本步对应 R7 第五章第 4 项与 `HANDOFF.md` 第四步范围，按串行子阶段关闭组 A 补缺剩余全部 Agent 路由项：

| 子阶段 | 能力 / 事项 | R7 要求 | `28fecad5`（`b3af913e`）现状 | 本步处理 |
| --- | --- | --- | --- | --- |
| **4A** | 只读查询（3 项）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities` | 接入对话，页内显示结果，不写撤销历史；能力查询区分「已接对话」「仅目录注册」「豁免」「关闭」 | 目录已有读取处理（`AGENT/timeline_capability_catalog.dart:204-266`），对话意图解析未接入，`AgentTimelinePlanApprovalCard` 不渲染 `step.data` 且默认显示「应用到时间线」 | 补齐对话解析、`viewStateProvider` 透传、页内只读展示与四态分类；不写撤销历史、不进已应用历史 |
| **4A** | `timeline.track.setVisualMuteSolo` | 去豁免，参数增可选 `muted`/`solo`（至少给一个），对齐音频轨说法解析，调用 `setTrackMuteSolo` 前拒音频轨 `VISUAL_TRACK_REQUIRED`、拒锁定轨 `FIELD_LOCKED`，成功记 1 步撤销 | 目录仍标 `exempt`（`FEATURE_NOT_IMPLEMENTED`），schema 仅有 `trackId`，对话两处仅传 `trackId`，`commit` 未走 `setTrackMuteSolo` | 去豁免、扩 schema 与编译器、补齐两处对话解析、前置校验后调用 `setTrackMuteSolo`；同步更新 3 处旧测试断言 |
| **4A** | 活动面板会话拦截（`PANEL_SESSION_ACTIVE`） | Agent 提交时若有活动面板会话，返回 `PANEL_SESSION_ACTIVE`，不写入（R7 2.1、2.4） | `WorkbenchTimelineEditPort` 的 `undo`/`redo` 已查，`commit` 未查；`CommandPortTimelineEditPort` 完全无此检查 | 在 `WorkbenchTimelineEditPort` 与 `CommandPortTimelineEditPort` 双端口均做拦截，不可绕过 |
| **4B** | `timeline.clip.paste`（前置条件 + 接线） | 先新增默认工作台应用内剪贴板与复制入口并通过定向测试，修正目录 `ripple→insert`，接入宿主上下文与审批二次核对后接线（R7 2.2、2.3） | 默认工作台无应用内剪贴板；`_publish` 新片段 `assetId` 会丢，`gainDb` 与 `muted` 会回到默认值；目录枚举仍为 `ripple`；无宿主上下文与审批哈希核对 | 先完成工作台会话剪贴板、页内复制/粘贴按钮、新片段媒体映射与增益静音恢复并通过工作台测试；再修正目录枚举并接通 Agent 粘贴与审批核对（T10） |
| **4C** | `timeline.nest.commitWriteback`（前置条件 + 接线） | 只写回真实 `nestedEntryStack`，抽出 `commitNestedExit` 共用写回函数（含 `extend` 与不改栈的试运行），审批核对漂移后接线（R7 2.3） | D2 `nestedEntryStack` 已有；但 `commitNestedExit` 为 `void` 界面方法未抽出共用函数；无宿主上下文、无审批漂移核对、未对接 `extend` | 先抽出共用试运行/写回函数；再接入真实 `nestedEntryStack` 宿主上下文、审批漂移核对与 `extend` 写回（T11） |
| 保持不接 | `timeline.audio.appendAsset` | 保持不接线（R7 2.3、第八章） | 素材箱缺真实 blob 字节/MIME 与商业版权；适配器投影 `originalBlobHash: null` | **保持不接线**；对话提示走媒体库受控导入，不伪造哈希、字节数或默认版权 |
| 保持拒绝 | 其余 3 项豁免 + 1 项已关闭能力 | `appendVideo`、`attachPreviewProxies`、`discardPreviewProxies` 保持拒绝；`timeline.caption.explicitSourceCrop` 保持关闭 | 3 项在目录为 `exempt`（`CONTROLLED_IMPORT_REQUIRED`）；`explicitSourceCrop` 在目录为 A3 `routed`，对话层关闭 | **保持拒绝 / 保持关闭**；对话明确说明原因，能力查询如实标「豁免」与「关闭」 |

---

## 二、当前代码行为（`28fecad5` / `b3af913e` 实查）

### 2.1 三项只读查询与对话展示链路

- `AGENT/timeline_capability_catalog.dart:204-266` 已注册 `timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`（`TimelineSideEffect.readOnly`、`TimelineSupportStatus.routed`），处理函数在 `330-657`；其中 `_handleInspect`（`559-568`）读取 `ctx.viewState`（播放头与选区）。
- `AGENT/timeline_capability_router.dart:180-225, 297-307` 执行只读步骤时写入 `TimelineStepResult.data`，`compiledOps.isEmpty` 时不调用 `port.commit`、不递增版本号、不写撤销栈。
- 缺口：`UI/agent_approval_diff_card.dart:902-2596` 无只读查询意图分支；`createWorkbenchAgentHarness`（`643-657`）与 `UI/studio_desktop_shell_app.dart:494-498` 未传 `viewStateProvider`；`AgentTimelinePlanApprovalCard`（`45-180`）不展示 `step.data` 且 `result.ok` 时直接启用「应用到时间线」；`UI/art_reachability_surfaces.dart:226-287, 576-633` 未区分纯只读计划，且 `AGENT/agent_harness.dart:439-442` 会把预览结果留在 `pendingTimelinePlans`。

### 2.2 `timeline.track.setVisualMuteSolo` 与双端口旁路核查

1. **目录、schema 与对话解析**：
   - `AGENT/timeline_capability_catalog.dart:275-291` 仍标 `exempt`（`FEATURE_NOT_IMPLEMENTED`），schema 仅 `trackId`。`AGENT/timeline_route_types.dart:144-169` 的 `TimelineParamSchema.object` 不含原生 anyOf 约束。
   - `UI/agent_approval_diff_card.dart:1171-1222`（G0 字幕轨，`1219`）与 `2495-2526`（G4 轨道静音/独奏，`2507`）仅传 `trackId`；音频轨解析（`2512`）未含英文 `unsolo`。
   - `DOC/track_state.dart:64-113` 的 `SetVisualTrackMuteSolo` 已实现：非 `video`/`caption` 抛 `VISUAL_TRACK_REQUIRED`（`98-100`），锁定轨抛 `FIELD_LOCKED`（`101-103`），不改 `syncLock`。
   - `UI/professional_nle_adapter.dart:532-600` 的 `setTrackMuteSolo` 对 `audio` 轨走 `SetAudioTrackState`（不抛 `VISUAL_TRACK_REQUIRED`），且返回 `void`（拒绝只调 `status(...)`）。
   - 3 处既有测试断言旧豁免：`packages/studio_agent/test/timeline_capability_router_a1_test.dart:615`、`packages/studio_agent/test/timeline_capability_router_a2_test.dart:549`、`packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart:575`。
2. **端口旁路实查（关键发现）**：
   - `UI/studio_desktop_shell_app.dart:494-498` 构造 `agentHarness`：当 `widget.projectPort != null` 时传入 `CommandPortTimelineEditPort(widget.projectPort!)`，否则传入 `WorkbenchTimelineEditPort(session)`。
   - `UI/studio_desktop_shell_app.dart:1221-1222` 的 `AgentConversationPage` 使用的**正是同一个 `agentHarness`**。
   - 实查 `UI/command_port_timeline_edit_port.dart:13-46`：`CommandPortTimelineEditPort` 直接将 `commit`/`undo`/`redo` 转发给 `ProjectCommandPort`，不持有 `DesktopWorkbenchSession`，**完全绕过 `WorkbenchTimelineEditPort`**。因此：
     - 若只在 `WorkbenchTimelineEditPort.commit` 检查 `PANEL_SESSION_ACTIVE`，在 `widget.projectPort != null` 宿主下会被完全跳过；
     - `VISUAL_TRACK_REQUIRED` 与 `FIELD_LOCKED` 必须同时在目录编译器与文档层（`DOC/track_state.dart:98-103`）生效，才能保证走 `CommandPortTimelineEditPort` 时也不可绕过；
     - 粘贴与嵌套写回依赖工作台会话的剪贴板与 `nestedEntryStack`，当 `widget.projectPort != null`（外部 SDK 端口，不与 `session.professional` 同步）时不能把会话状态写到不同步端口，须在宿主上下文 / 审批检查以及 `CommandPortTimelineEditPort.commit` 中明确拒绝。
     - 目录中 `timeline.clip.paste`（`AGENT/timeline_a3_capabilities.dart:112-158`）与 `timeline.nest.commitWriteback`（同文件 `1508-1582`）均为 `routed`，编译器直接从步骤参数构造 `PasteClips` 与 `CommitNestedWriteback`。`AgentHarness.applyTimelinePlan`（`AGENT/agent_harness.dart:496`）不经对话或宿主审批守卫，直接交给 `TimelineCapabilityRouter.execute`；`EditorAiWritebackController` 默认构造 `CommandPortTimelineEditPort(port)`（`UI/ai_project_writeback.dart:327-337`），也经同一路由器提交。路由器对单步直接提交该操作，对多步提交 `CompoundEditOperation`（`AGENT/timeline_capability_router.dart:346-391`）。因此这两条路径都能到达外部端口。

### 2.3 粘贴（`timeline.clip.paste`）现状

- `DOC/clipboard.dart:5-72` 已有完整的 `ClipboardPayload` 与 `buildClipboard`（含 `projectId`、`origin`、`clipIds`、`tracks`、`clips`、`effects`、`linkGroups`、`selectionGroups`、`transitions`、`hash`），`DOC/overwrite.dart:3-8` 的 `PasteClips` 接受 `mode: 'reject' | 'overwrite' | 'insert'`。
- `UI/workbench_session.dart` 与 `UI/pro_timeline_editor.dart` 目前无会话内剪贴板，也无页内复制/粘贴按钮（`UI/os_clipboard.dart` 为系统剪贴板，R7 明确排除）。
- `UI/workbench_session.dart:4483-4529`（`bindDraft`，注意 `4520-4527` 的 `prefabId != null` 提前返回）与 `4223-4234`（非撤销 `restoreProjectJson`）是切换/重装工程的会话入口，需要在这些入口清空会话剪贴板。
- `ClipboardPayload` 与文档 `Clip` 不保存会话片段的 `gainDb` 和 `muted`。`_publish`（`UI/professional_nle_adapter.dart:416-417`）对新片段 id 使用 `muted: previous?.muted ?? false`、`gainDb: previous?.gainDb ?? 0`。`DOC/clipboard.dart:671-684` 为粘贴片段分配新 id，映射只存在于核心内部；`overwrite` 与 `insert` 还可能把既有片段切出新 id 的剩余片段（`DOC/overwrite.dart:142-244`、`DOC/insert.dart:150-208`）。同一素材的不同片段可以有不同的增益和静音，不能按素材 id 恢复。现有 `duplicateSelected()`（`UI/workbench_session.dart:3470-3497`）会复制 `gainDb` 与 `muted`。
- 关闭工程的实际入口是 `UI/studio_desktop_shell_app.dart:756-773` 的 `_performOpenHub()`：它调用 `drafts.close()`，而 `UI/creation_drafts.dart:205-208` 只把 `openDraftId` 设为 `null`，不调用 `bindDraft` 或 `restoreProjectJson`，也不清除 `boundDraftId`。重新打开同一草稿时，`bindDraft` 在 `boundDraftId == draftId` 时直接返回（`UI/workbench_session.dart:4488`）。`openPlayPresentation`（`UI/studio_desktop_shell_app.dart:1007-1026`）同样调用 `drafts.close()` 并切换到 `StudioDesktopRoute.playPresentation`，返回按钮 `onBack: openHub` 回到首页。
- `UI/professional_nle_adapter.dart:410` 在 `_publish` 中写死 `assetId: previous?.assetId`：对粘贴生成的新片段 `id`，`previous` 为 `null`，会导致新片段丢失媒体 `assetId` 绑定（而投影时真实素材使用 `'asset-${source.assetId}'`（`212`），占位素材使用 `'asset-placeholder-${c.assetId ?? c.id}'`（`123`））。
- `AGENT/timeline_a3_capabilities.dart:112-158` 的 `mode` 枚举写成了 `['reject', 'overwrite', 'ripple']`（`133`），须修正为 `['reject', 'overwrite', 'insert']`（现有 `timeline_capability_router_a3_test.dart:373-380` 用的是 `mode: 'reject'`，修正后不会破坏现有测试）。

### 2.4 嵌套写回（`timeline.nest.commitWriteback`）现状

- `UI/professional_nle_adapter.dart:853-893` 的 `enterNestedEditable` 与 `UI/professional_workbench_controller.dart:2128-2129` 已提供真实的 `nestedEntryStack`、`nestedChildWorkingCopy` 与 `nestedChildOriginalDuration`；`854` 的 `_findNestClipId` 会在未指定时回落到第一个复合片段（R7 2.3 明确禁止 Agent 使用此回落）。
- `UI/professional_nle_adapter.dart:1181-1276` 的 `commitNestedExit()` 是直接操作 `nestedEntryStack` 与 `status(...)` 的 `void` 方法，内部处理了 `pinnedVersion` 校验、时长变化判断、`clamp→trim`、`ripple→ripple`、以及 `extend`（`_extendWithoutShiftingLaterClips` 与 `_manualExtendWriteback`）。目前无法在不改动栈的前提下做试运行，也未抽出供 Agent 复用的共用写回函数。
- `AGENT/timeline_a3_capabilities.dart:836-910` 直接编译到核心 `CommitNestedWriteback`，仅支持 `lengthPolicy: ['fit', 'trim', 'ripple']`，不支持适配器的 `extend`。
- `UI/studio_desktop_shell_app.dart:1223-1232` 与 `UI/art_reachability_surfaces.dart:415-419` 调用 `buildAgentTimelinePlanFromIntent` 时均未传入只读宿主上下文。

### 2.5 追加音频、其余 3 项豁免与 1 项已关闭能力

- `timeline.audio.appendAsset`：`packages/studio_media_cache/lib/proxy_relink.dart:43-100`（`MediaBinEntry`）与 `UI/professional_nle_adapter.dart:218-245`（`originalBlobHash: null`、`verified: false`）缺少真实 blob 字节/MIME 与商业版权，**保持不接线**。
- `timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`：在 `AGENT/timeline_capability_catalog.dart:293-324` 保持 `exempt`（`CONTROLLED_IMPORT_REQUIRED`）。
- `timeline.caption.explicitSourceCrop`：在 `AGENT/timeline_a3_capabilities.dart:1233-1265` 保持目录 A3 注册（不破坏 `timeline_capability_router_a3_test.dart:706-717`），在产品对话层**保持关闭**，能力查询中显式标「关闭」。

---

## 三、提议方案（步内严格串行：4A → 4B → 4C）

本步内修改同一批文件（`UI/agent_approval_diff_card.dart`、`UI/art_reachability_surfaces.dart`、`UI/studio_desktop_shell_app.dart`、`UI/professional_nle_adapter.dart`），**严格按 4A → 4B → 4C 串行实施，不并行修改重叠文件**。

### 3.1 子阶段 4A：只读查询、`timeline.track.setVisualMuteSolo` 与双端口拦截

1. **三项只读查询接入对话（不写撤销历史）**：
   - 在 `buildAgentTimelinePlanFromIntent` 前部（写动词排除之后）解析 `timeline.query.capabilities`、`timeline.query.clip`（明确 id 或唯一选中片段，未选/多选拒猜）、`timeline.query.inspect`（支持 `summary`/`full`）。
   - `createWorkbenchAgentHarness` 增加可选 `viewStateProvider`；`UI/studio_desktop_shell_app.dart:494-498` 传入只读回调提供当前 `session.playheadUs` 与 `session.selected`。
   - `timeline.query.capabilities` 对话展示按「已接对话 / 仅目录注册 / 豁免 / 关闭」四态分组（4A 完成后 `setVisualMuteSolo` 与 3 项查询归「已接对话」；4B/4C 完成后 `paste` 与 `commitWriteback` 归「已接对话」；`appendAsset` 归「仅目录注册（未接对话）」；3 项受控导入归「豁免」；`explicitSourceCrop` 归「关闭」）。
   - `AgentConversationPage` 与 `AgentTimelinePlanApprovalCard` 识别纯只读计划（全部步骤 `sideEffect == readOnly`）：`previewTimelinePlan` 返回后立即清理 `pendingTimelinePlans` / `pendingTimelinePreviews`，页内直接展示结构化结果（无弹窗、按钮 ≥ 48 dp，桌面与紧凑宽度自适应），禁用「确认 / 应用到时间线」，不写入 `_appliedHistory`，不调 `port.commit`，不写撤销栈。
2. **`timeline.track.setVisualMuteSolo` 按 R7 2.1 接线**：
   - `AGENT/timeline_capability_catalog.dart:275-291`：去掉 `exempt` / `exemptCode` / `exemptReason`，改为 `routed`；schema 为必填 `trackId` + 可选布尔 `muted`、`solo`（`additionalProperties: false`）；`compiler` 入口校验 `muted` 与 `solo` 至少给一个（全缺省抛 `StudioException(toolSchemaInvalid, 'args')`），随后在 `ctx.document` 校验 `TRACK_NOT_FOUND`、`VISUAL_TRACK_REQUIRED`（非 `video`/`caption`）、`FIELD_LOCKED`（锁定轨），用当前轨道值补齐缺省布尔后构造 `SetVisualTrackMuteSolo`。
   - `UI/agent_approval_diff_card.dart`：抽出共用 `_parseTrackMuteSoloIntent`，统一覆盖 G0（`1219`）、G4（`2507`）与音频轨（`2512`），解析「静音 / 取消静音 / 解除静音 / mute / unmute / 独奏 / 取消独奏 / 解除独奏 / solo / unsolo」，仅写入明确表达的字段；同时冲突或无法判断目标状态时返回 `unrecognizedPlan()`，绝不猜测。
   - `WorkbenchTimelineEditPort.commit`（`574-598`）：单步 `SetVisualTrackMuteSolo` 在调用 `session.professional.setTrackMuteSolo` **之前**，依次校验轨道存在（`TRACK_NOT_FOUND`）、`trackKindFor(trackId)` 为 `'video'` 或 `'caption'`（音频轨调用前直接抛 `VISUAL_TRACK_REQUIRED`，避免 `setTrackMuteSolo` 走 `SetAudioTrackState`）、`!track.locked`（锁定轨调用前直接抛 `FIELD_LOCKED`），通过后调用 `session.professional.setTrackMuteSolo(op.trackId, muted: op.muted, solo: op.solo)` 并校验写入生效，仅记 1 步撤销。多步 `CompoundEditOperation` 仍走 `applyDocumentEditOperation` 保持单步原子提交，文档层 `DOC/track_state.dart:98-103` 同样执行 `VISUAL_TRACK_REQUIRED` 与 `FIELD_LOCKED` 校验。
3. **双端口不可绕过保障**：
   - `UI/command_port_timeline_edit_port.dart:13-46` 增加可选 `bool Function()? isPanelSessionActive`，在 `commit`、`undo`、`redo` 入口检查：为 `true` 时抛 `StudioException('PANEL_SESSION_ACTIVE', 'panelSession')`。
   - `UI/studio_desktop_shell_app.dart:496` 构造 `CommandPortTimelineEditPort` 时传入 `isPanelSessionActive: () => session.hasActivePanelSession`。
   - `WorkbenchTimelineEditPort.commit`（`UI/agent_approval_diff_card.dart:574`）入口同样检查 `session.hasActivePanelSession`（与既有 `undo`/`redo` 对齐）。
   - 由此，无论 `widget.projectPort` 是否为空、也无论调用来自 `AgentConversationPage` 还是直接调 `harness.applyTimelinePlan`，`PANEL_SESSION_ACTIVE`、`VISUAL_TRACK_REQUIRED`、`FIELD_LOCKED` 均不可跳过。
   - **外部端口拒绝粘贴与嵌套写回（4A 一并加入，先于 4B、4C 接线）**：`CommandPortTimelineEditPort.commit` 在调用 `port.edit` **之前**检查操作类型。先执行上述 `PANEL_SESSION_ACTIVE` 检查；面板会话活动时仍返回 `PANEL_SESSION_ACTIVE`。否则，若 `op` 是 `PasteClips`（`timeline.clip.paste`）或 `CommitNestedWriteback`（`timeline.nest.commitWriteback`），抛 `StudioException('WORKBENCH_PORT_REQUIRED', 'pasteClips')` 或 `StudioException('WORKBENCH_PORT_REQUIRED', 'commitNestedWriteback')`。若 `op` 是 `CompoundEditOperation`，递归检查其 `operations` 的全部子操作（构造时已展平嵌套复合操作，仍按递归方式检查）；任一子操作属于这两类，即拒绝整个复合操作，其中排在前面的其他操作也不写入。
   - 该拒绝适用于**每一个** `CommandPortTimelineEditPort` 实例，包括壳层在 `widget.projectPort != null` 时构造的实例，以及 `EditorAiWritebackController` 默认构造、未传 `isPanelSessionActive` 的实例。直接调用 `harness.applyTimelinePlan`、经 `EditorAiWritebackController` 提交，或直接调用该端口 `commit`，都在此被拒绝；路由器把 `StudioException` 转为失败结果。拒绝时不调用 `port.edit`，外部工程、工作台工程、版本、撤销/重做历史和嵌套栈均不变。对话解析与审批守卫中的拒绝保留。不含这两类操作的其他提交仍按原规则转发给 `port.edit`。`WorkbenchTimelineEditPort` 与 `CommandPortTimelineEditPort` 都保留 `PANEL_SESSION_ACTIVE` 拦截。
   - 路由器的 `dryRun` 只在内存中试算，不调用 `port.commit`，不写工程；外部端口的写入拦截以 `commit` 为准。

### 3.2 子阶段 4B：粘贴前置条件建设与 `timeline.clip.paste` 接线（先完成工作台测试再接 Agent）

1. **前置 1 — 工作台会话内剪贴板（`UI/workbench_session.dart`）**：
   - 新增不可变快照类型 `WorkbenchSessionClipboard`：保存 `ClipboardPayload payload`、`String? draftId`（当前 `boundDraftId`）、`int copySequence`（每次成功复制严格递增），以及不可变映射 `Map<String, ({double gainDb, bool muted})> clipAudioBySourceId`。
   - **复制时记录会话属性**：`copySelectedClipsToClipboard()` 生成载荷后，在同一同步过程中遍历 `payload.clipIds`（包含链接组和选择组扩展进来的全部片段），从 `session.clips` 按片段 id 找到对应 `WorkbenchClip`，记录其当时的 `gainDb` 与 `muted`，以源片段 id 为键存入 `clipAudioBySourceId`。该映射与 `payload`、`draftId`、`copySequence` 一起组成一个新的 `WorkbenchSessionClipboard`，全部成功后一次性替换旧剪贴板。任一源片段在会话中找不到时，整次复制失败，保留原剪贴板。快照不写入 `ClipboardPayload`、工程文档或系统剪贴板，不持久化。复制后原片段被修改或删除，仍使用复制时的值；重新复制才更新快照。
   - 新增 `copySelectedClipsToClipboard()`：调用 `doc.buildClipboard(professional.nleDocument, selectedClipIds)` 生成载荷并存入会话剪贴板；**不修改时间线、不递增工程版本、不写撤销历史、不持久化、不读写系统剪贴板**。无有效选中片段或核心拒绝时保持原剪贴板不变并给出页内状态提示。
   - 新增 `clearClipboard()`：在 `bindDraft`（切换草稿且在 `prefabId != null` 提前返回**之前**）、非撤销 `restoreProjectJson`（载入另一份工程）以及关闭工程时清空剪贴板，同时丢弃 `clipAudioBySourceId`。清空不写撤销历史，撤销/重做不恢复已清空的剪贴板。
   - **关闭工程的实际入口**：`UI/studio_desktop_shell_app.dart` 的 `_performOpenHub()` 在 `drafts.close()`（`759`）之后调用 `session.clearClipboard()`。`openHub()` 在活动面板会话中会先请求离开；只在用户确认离开并实际执行 `_performOpenHub()` 时清空，取消离开则保留剪贴板。重新打开同一草稿不恢复旧剪贴板。
   - `openPlayPresentation()` 也会保存、调用 `drafts.close()`（`1009`）并切换到演示路由，返回时进入首页，因此同样离开了工作台工程。该函数在 `drafts.close()` 之后也调用 `session.clearClipboard()`。若开头的 `_save()` 抛错而未离开，则不清空。
   - 新增工作台页内粘贴方法 `pasteClipboardAtPlayhead({String mode = 'reject'})`：检查剪贴板非空且 `draftId == boundDraftId`，通过 `professional.applyDocumentEditOperation(doc.PasteClips(...))` 写入，记 1 步撤销；跨类型轨道或碰撞拒绝时工程不变。
2. **前置 2 — 页内复制/粘贴入口（`UI/pro_timeline_editor.dart`）**：
   - 在现有时间线操作栏（`259-267`「分割 / 提升删除 / 提取删除」旁）增加页内「复制」与「粘贴」按钮（触控目标 ≥ 48 dp，无弹窗，不改自定义快捷键文件）。
3. **前置 3 — 新片段媒体映射（`UI/professional_nle_adapter.dart:386-421`）**：
   - 在 `_publish` 构造 `WorkbenchClip` 时，当 `previous == null`（粘贴产生的新片段 id）且 `item['source'] is Map && item['source']['kind'] == 'asset'` 时，从 `item['source']['id']` 解析原始素材 id（去 `'asset-'` 或 `'asset-placeholder-'` 前缀并对照 `session.media` 与源文档资产表），把正确的 `assetId` 绑定到新 `WorkbenchClip`，保证粘贴后的新片段预览与重连媒体绑定不丢失。
   - **恢复粘贴片段的增益与静音**：页内 `pasteClipboardAtPlayhead` 与 Agent 的 `WorkbenchTimelineEditPort.commit` 都经 `professional.applyDocumentEditOperation` 和 `_runInspectorEdit`。在 `_runInspectorEdit` 中，对单步 `PasteClips` 或包含 `PasteClips` 的 `CompoundEditOperation`，执行前取当前会话剪贴板的不可变快照，核对剪贴板非空、`draftId == session.boundDraftId`，且每个 `PasteClips.payload` 与当前剪贴板 `payload` 内容一致（比较完整载荷及其 `hash`）。不一致或快照缺少任一源片段时，拒绝整次粘贴，不发布、不写撤销历史。
   - **新片段对应回源片段**：核心 `_pasteClips` 不返回内部 id 映射，且本步不改 `packages/studio_document/`。适配器在自己的 `newId` 回调中按顺序记录本次分配的 id。单步 `PasteClips` 开始时，核心先按 `payload.clips` 顺序为源片段及其关联对象分配新 id（`DOC/clipboard.dart:671-684`），之后才为切分剩余片段和空隙等分配 id。适配器按同一顺序重建映射：遍历 `payload.clips`，依次处理片段 id、`effectIds`、`linkGroupId`、`selectionGroupId`，遇到尚未映射的 id 就取下一个已记录的分配 id；由此得到 **新片段 id → 源片段 id**。对每个对应项，在该次粘贴刚完成的文档（复合操作中为该子步骤之后的中间文档）中核对：新片段是本次新出现的片段，所在轨道为 `targetTrackMap[源轨道] ?? 源轨道`，起点为源片段起点加 `at - payload.origin`（用精确 `Q` 比较），时长与 `source` 和源片段一致。
   - **复合操作**：仍先用原来的 `doc.applyEdit` 原子计算整个操作，并记录全部分配 id。为取得各子步骤前后的文档，适配器在内存中按 `CompoundEditOperation.operations` 顺序，用记录下来的同一串 id 逐个子步骤重放 `doc.applyEdit`；每个 `PasteClips` 子步骤只在该子步骤分配的 id 区间内按上述规则建立对应关系。重放不发布、不写历史。最终重放结果须与原操作结果一致；若重放失败或结果不一致，整次提交拒绝且不发布。复合操作中后续步骤移动已粘贴片段时，仍按已建立的新片段 id 保留属性；后续粘贴切分了先前粘贴的片段时，剩余片段继承被切分片段当时对应的属性。
   - **覆盖/插入切出的剩余片段**：先排除本次粘贴产生的新片段。对 `overwrite` 或 `insert` 产生的其他新素材片段，在该次粘贴前的文档中找被切分的原片段：
     - `overwrite`：同一轨道上，原片段的时间范围包含该新片段；第一个保留区间沿用原 id，后续保留区间才是新 id。
     - `insert`：同一轨道上，原片段严格跨越插入起点（粘贴包的最早起点），右侧新片段位于插入区间之后。
     - 两种模式都核对 `source`、`timeMap.rate` 与源范围：新片段源起点 = 原片段源起点 + 速率 × 原片段内的偏移。`overwrite` 的偏移按时间线位置计算；`insert` 的偏移为插入起点减原片段起点。
     - 剩余片段取**该次粘贴前**被切分片段的会话 `gainDb` 与 `muted`（以及其 `assetId`），不取剪贴板中源片段的值。保留原 id 的剩余片段继续沿用 `previous` 的值。此规则只用于粘贴；其他操作的切分行为不变。
   - **同一步发布**：对应关系缺失、重复或核对失败时，在 `_publish` 之前拒绝整次提交，工程不变。核对通过后，把本次的 **新片段 id → {gainDb, muted}**（含剩余片段）作为局部参数传给 `_publish`，不使用跨调用残留的状态。`_publish` 构造新 `WorkbenchClip` 时，同时写入媒体 `assetId` 和该映射中的 `gainDb`、`muted`，然后只调用一次 `session.commitProfessional`。不在发布后再调用 `setClipGain` 或静音切换。撤销一次移除粘贴片段及其属性并恢复被覆盖或切分的片段；重做一次恢复相同的新片段、媒体绑定、增益与静音。`_Snapshot` 已保存完整 `clips`，无需新增历史结构。
   - **沿用既有增益规则**：新片段保存复制时的会话 `gainDb`。播放与导出仍由 `DOC/product_shell_program_audio.dart:252-348` 的 `patchProductShellClipStaticGains` 及其辅助函数决定：没有增益效果，或增益效果的 `keyframes` 为空时，使用会话片段 `gainDb`；`keyframes` 非空时，使用随剪贴板载荷复制到新片段的文档增益关键帧，不合并会话 `gainDb`。粘贴不把会话增益或静音写进文档效果或片段 JSON。静音只恢复片段自身的 `muted`，不改目标轨道的静音。
4. **前置 4 — 目录枚举修正（`AGENT/timeline_a3_capabilities.dart:117, 132-134`）**：
   - 仅将 `timeline.clip.paste` 的 `mode` 枚举与摘要从 `['reject', 'overwrite', 'ripple']` 修正为 `['reject', 'overwrite', 'insert']`，对齐 `DOC/overwrite.dart:3-8`。
5. **前置验收闸门**：
   - 先运行工作台剪贴板、页内复制/粘贴、切工程与关闭工程清空、新片段媒体映射、增益与静音恢复与 1 步撤销定向测试，**全部通过后再接 Agent**。
6. **接线 — 只读宿主上下文与 `timeline.clip.paste` 路由（`UI/agent_approval_diff_card.dart`、`UI/art_reachability_surfaces.dart`、`UI/studio_desktop_shell_app.dart`）**：
   - 新增可选只读 `AgentWorkbenchHostContext`（绝不从提示词构造），由 `studio_desktop_shell_app.dart:1223` 与 `art_reachability_surfaces.dart:415` 按需传入，包含：`draftId`、`clipboard`（`WorkbenchSessionClipboard?`）、`nestedState`（见 4C）、以及 `usesWorkbenchPort`（`widget.projectPort == null`）。
   - 对话中请求「粘贴 / 粘贴剪贴板 / 覆盖粘贴 / 插入粘贴」时：
     - Agent 只能请求「粘贴当前剪贴板」，**绝不接受模型自行提供的片段载荷**；若 `!usesWorkbenchPort`、无剪贴板、或 `clipboard.draftId != hostContext.draftId`，明确拒绝（不写文档）。
     - 由宿主填充参数：`payload = clipboard.payload.toJson()`（不包含 `clipAudioBySourceId`；应用时由工作台适配器从当前会话剪贴板恢复）、`at = 用户指定时间或当前播放头 {n, d}`、可选 `targetTrackMap`（仅允许同类型源轨→目标轨，跨类型拒绝）、`mode`（默认 `reject`；`overwrite` 与 `insert` 必须在审批差异卡片中显式标出；`insert` 时可带 `rippleTrackIds`）。
     - 记录审批绑定元数据（`draftId`、`copySequence`、`clipboardHash`）。在 `AgentConversationPage._confirmAndApplyPlan`（及可测试的宿主审批守卫函数）调用 `harness.applyTimelinePlan` **之前**二次核对当前宿主上下文的 `draftId`、`copySequence` 与 `payload.hash`：任一变化或已清空即拒绝（返回明确错误，不调用 `applyTimelinePlan`，工程不变）。
     - 审批通过并应用后只记 1 步撤销。

### 3.3 子阶段 4C：嵌套写回前置条件建设与 `timeline.nest.commitWriteback` 接线

1. **前置 1 — 从 `commitNestedExit` 抽出共用写回函数（`UI/professional_nle_adapter.dart:1181-1276`）**：
   - 抽出共用函数 `evaluateNestedWriteback({required bool dryRun, List<String>? rippleTrackIds})`（返回结构化结果：`ok`、`code`、`message`、`afterDocument`、`usedAdapterExtend`）：
     - 校验 `nestedEntryStack.isNotEmpty && nestedChildWorkingCopy != null`（否则拒绝 `NOT_IN_NESTED_SEQUENCE`）；
     - 逐层核对 `entryPath` 与实时 `_nestRef(frame.nestClipId)` 的 `pinnedVersion`（失效拒绝 `PINNED_VERSION_STALE`），并核对无循环嵌套（`NEST_CYCLE_DETECTED`）；
     - 计算子序列时长是否变化：未变化时 `layerPolicies[i].lengthPolicy = null`；已变化且未选择策略时拒绝 `NEST_LENGTH_POLICY_REQUIRED`；
     - 策略映射：`clamp → trim`，`ripple → ripple`（可带 `rippleTrackIds`），`extend` 复用既有 `_extendWithoutShiftingLaterClips` / `_manualExtendWriteback` 路径（绝不直接把 `'extend'` 传给核心）；
     - **`dryRun == true`**：仅计算 `afterDocument` 与差异，**绝不调用 `_publish`、绝不修改 `nestedEntryStack`、`nestedChildWorkingCopy` 或 `nestedChildOriginalDuration`**；
     - **`dryRun == false`**：调用 `_publish(afterDocument, ..., operation: 'CommitNestedWriteback')` 记 1 步撤销，并弹出栈顶、按既有逻辑恢复父层 `nestedChildWorkingCopy` 与 `nestedChildOriginalDuration`。
   - 现有工作台按钮 `commitNestedExit()` 改为直接调用该共用函数（`dryRun: false`），确保界面与 Agent 行为完全一致。
2. **前置 2 — 宿主上下文传入真实嵌套栈**：
   - `AgentWorkbenchHostContext.nestedState` 仅从 `session.professional.nestedEntryStack` 与 `nestedChildWorkingCopy` 构造只读快照（含 `draftId`、逐层 `{nestClipId, pinnedVersion, sequenceId, lengthPolicy}`、`durationChanged`、`editedChildSequence` 深拷贝及其 `contentHash`）。
   - Agent **不自行进入嵌套**，**绝不调用 `_findNestClipId` 回落到第一个复合片段**。
3. **接线 — `timeline.nest.commitWriteback` 路由、审批漂移核对与 `extend` 执行**：
   - 对话中请求「写回嵌套 / 提交嵌套子序列 / 写回父序列」时：
     - 若 `!usesWorkbenchPort` 或 `nestedState == null`（未进入嵌套）、或时长已变但未选择策略，直接拒绝（不改文档与栈）。
     - 宿主构造 `timeline.nest.commitWriteback` 步骤参数：`entryPath`、`editedChildSequence`（深拷贝）、`layerPolicies`（`clamp→trim`、`ripple→ripple`；`extend` 见下条）、以及仅在存在 `ripple` 时提供 `rippleTrackIds`。
     - **`extend` 策略与试运行/提交一致性**：因核心 `DOC/nest_edit.dart` 与 `AGENT/timeline_a3_capabilities.dart:867` 只接受 `fit/trim/ripple`，当用户选择了 `extend` 且时长已变化时，由宿主写回桥接调用共用 `evaluateNestedWriteback(dryRun: true)` 生成审批差异（不改栈），审批通过后经 `WorkbenchTimelineEditPort`（含 `PANEL_SESSION_ACTIVE` 与 `expectedRevision` 检查）调用 `evaluateNestedWriteback(dryRun: false)` 完成 1 步撤销写入并更新 `nestedEntryStack`；`clamp→trim` 与 `ripple` 同样复用该共用写回函数保证栈更新与界面一致。
     - **审批前漂移核对**：调用提交前二次核对 `draftId`、完整 `entryPath`、各层 `pinnedVersion` 与 `nestedChildWorkingCopy` 内容哈希；任一变化则拒绝，文档与嵌套栈均不变。
     - 成功后登记 1 步撤销并同步弹出/更新 `nestedEntryStack`。

### 3.4 保持不接线、保持豁免与保持关闭项

- **`timeline.audio.appendAsset`**：保持不接线；对话请求返回「尚未接入 Agent，请通过媒体库受控导入后添加到时间线」，不生成默认版权、占位哈希或占位字节数。
- **3 项受控导入豁免**（`appendVideo` / `attachPreviewProxies` / `discardPreviewProxies`）：维持 `CONTROLLED_IMPORT_REQUIRED`，对话中明确说明须走受控导入。
- **1 项已关闭能力**（`timeline.caption.explicitSourceCrop`）：保持目录 A3 注册不变以免破坏现有 A3 测试，对话入口继续关闭，能力查询中显式标为「关闭」。

---

## 四、文件边界与禁止改动项

### 4.1 本步允许改动文件（严格对齐 R7 2.5，并补充双端口与旧测试文件）

| 文件 | 子阶段 | 本步允许改动范围 |
| --- | --- | --- |
| `packages/studio_agent/lib/timeline_capability_catalog.dart` | 4A | 去掉 `timeline.track.setVisualMuteSolo` 豁免改 `routed`；schema 增可选 `muted`/`solo`；`compiler` 校验至少给一个及 `TRACK_NOT_FOUND`/`VISUAL_TRACK_REQUIRED`/`FIELD_LOCKED` 并补全缺省值 |
| `packages/studio_editor_ui/lib/command_port_timeline_edit_port.dart` | 4A | 增加可选 `bool Function()? isPanelSessionActive`，在 `commit`/`undo`/`redo` 入口拒绝 `PANEL_SESSION_ACTIVE`；`commit` 检查操作类型并递归检查 `CompoundEditOperation`，拒绝 `PasteClips` 与 `CommitNestedWriteback`（`WORKBENCH_PORT_REQUIRED`）；允许为抛出 `StudioException` 导入 `package:studio_contracts/studio_contracts.dart`（R7 2.5 之外新增，解决 `projectPort != null` 旁路漏洞） |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 4A → 4B → 4C | 4A：`viewStateProvider`、`WorkbenchTimelineEditPort.commit` 面板会话拦截与 `setTrackMuteSolo` 前置校验、只读查询解析与页内展示、四态能力分类、共用静音/独奏解析；4B：`AgentWorkbenchHostContext` 与 `timeline.clip.paste` 路由及审批元数据；4C：`timeline.nest.commitWriteback` 路由、审批漂移守卫与共用写回桥接 |
| `packages/studio_editor_ui/lib/art_reachability_surfaces.dart` | 4A → 4B → 4C | 4A：纯只读查询不留 pending、禁用确认、不写 `_appliedHistory`；4B/4C：透传只读宿主上下文并在审批提交前执行剪贴板/嵌套漂移二次核对 |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 4A → 4B → 4C | 4A：向 `createWorkbenchAgentHarness` 传 `viewStateProvider`、向 `CommandPortTimelineEditPort` 传 `isPanelSessionActive`；4B：在 `_performOpenHub` 与 `openPlayPresentation` 中调用 `session.clearClipboard()`；4B/4C：向 `buildAgentTimelinePlanFromIntent` 与 `AgentConversationPage` 传入只读宿主上下文回调 |
| `packages/studio_editor_ui/lib/workbench_session.dart` | 4B | 新增会话内剪贴板 `WorkbenchSessionClipboard`（含复制时记录的源片段 id → `gainDb`/`muted` 不可变快照）、`copySelectedClipsToClipboard`、`pasteClipboardAtPlayhead`、`clearClipboard`（在 `bindDraft` 提前返回前与非撤销 `restoreProjectJson` 清空） |
| `packages/studio_editor_ui/lib/pro_timeline_editor.dart` | 4B | 仅在时间线操作栏增加页内「复制」「粘贴」按钮（≥ 48 dp，无弹窗，不改快捷键） |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 4B → 4C | 4B：`_publish` 补齐新片段媒体 `assetId` 映射；`_runInspectorEdit` 建立粘贴新片段与源片段、切分剩余片段与被切分片段的对应关系，`_publish` 在同一次提交中恢复 `gainDb` 与 `muted`；4C：从 `commitNestedExit` 抽出 `evaluateNestedWriteback(dryRun: ...)` 共用写回函数（含 `extend`，`dryRun` 不改栈） |
| `packages/studio_agent/lib/timeline_a3_capabilities.dart` | 4B | **仅**修正 `timeline.clip.paste` 的 `mode` 枚举与摘要：`ripple` → `insert`（117, 133 行）；不改其他能力 |
| `packages/studio_agent/test/timeline_capability_router_a1_test.dart` | 4A | 仅更新第 615 行一带对 `timeline.track.setVisualMuteSolo` 原 `FEATURE_NOT_IMPLEMENTED` 的旧断言 |
| `packages/studio_agent/test/timeline_capability_router_a2_test.dart` | 4A | 仅更新第 549 行一带对 `timeline.track.setVisualMuteSolo` 为 `exempt` 的旧断言 |
| `packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart` | 4A | 仅更新第 575 行一带对「主视频轨静音」「字幕轨独奏」返回 `FEATURE_NOT_IMPLEMENTED` 的旧断言 |
| 新增定向测试（T9 / T10 / T11，`packages/studio_editor_ui/test/group_a_step4_agent_routing_t9_t10_t11_20261228_test.dart` 或按子阶段拆分） | 4A → 4B → 4C | 完整覆盖 R7 T9、T10、T11 及双端口拦截 |

### 4.2 禁止改动项

- **禁止修改** `apps/studio_demo/analysis_options.yaml`。
- **禁止修改** `packages/studio_document/`（含 `AppendAudioAsset` 准入规则、`SetVisualTrackMuteSolo`、`overwrite.dart`、`nest_edit.dart`）与 `schemas/project.schema.json`。
- **禁止修改** `UI/os_clipboard.dart` 或读取系统剪贴板。
- **禁止修改** 自定义快捷键文件、合入 `main`，以及启动已暂停的全量测试或六端全量可视化交互测试。

---

## 五、定向测试（审核 4/4 通过后按 4A → 4B → 4C 串行先红后绿）

| 编号 | 子阶段 | 覆盖场景 | 关键断言 |
| --- | --- | --- | --- |
| **T9** | 4A | ① 3 项只读查询（`inspect` 含播放头与选区、`clip` 单选/拒猜、`capabilities` 四态分类）及桌面/紧凑宽度页内渲染；② 视频轨/字幕轨静音/取消静音/独奏/取消独奏（含 `unsolo`、单字段可选、1 步撤销与重做）；③ 音频轨调用前拒 `VISUAL_TRACK_REQUIRED`、锁定轨拒 `FIELD_LOCKED`、`muted`/`solo` 全缺省拒 `TOOL_SCHEMA_INVALID`、模糊/冲突话术拒猜；④ **双端口（`WorkbenchTimelineEditPort` 与 `CommandPortTimelineEditPort`）**在 `hasActivePanelSession == true` 时均拒 `PANEL_SESSION_ACTIVE`；⑤ 3 项受控导入豁免（`CONTROLLED_IMPORT_REQUIRED`）、`explicitSourceCrop` 对话关闭且查询标「关闭」、`timeline.audio.appendAsset` 保持不接线 | 只读查询不改文档/版本/撤销栈/已应用历史；视觉轨静音独奏成功写入且仅 1 步撤销；全部拒绝用例均不改动工程；双端口拦截不可绕过 |
| **T10** | 4B | ① 工作台页内复制（不进撤销）→ 粘贴（`reject`/`overwrite`/`insert`）→ 新片段媒体 `assetId` 绑定正确 → 1 步撤销；同一素材的两个片段设置不同增益和静音，覆盖无增益效果、空关键帧、非空增益关键帧；复制后修改或删除原片段再粘贴；`overwrite`/`insert` 切分既有片段；含粘贴的复合操作；② Agent 复制→审批→粘贴→1 步撤销；③ `widget.projectPort != null` 外部端口拒绝粘贴；④ 空剪贴板、切换工程/带模板 `bindDraft`/解包恢复/关闭工程后剪贴板清空、审批前剪贴板内容/序号/哈希变化、模型自带伪造载荷、跨类型轨道映射、`overwrite`/`insert` 在审批差异中显式显示、不读系统剪贴板 | 工作台剪贴板前置测试先通过再接 Agent；工作台与 Agent 粘贴成功时，逐个断言新片段媒体 `assetId` 绑定正确，且 `gainDb` 与 `muted` 和复制时对应的原片段一致，只记 1 步撤销；撤销后回到粘贴前，重做后媒体绑定、增益和静音恢复。无增益效果或空关键帧时实际增益为会话 `gainDb`；非空关键帧时实际增益为复制的文档关键帧，不合并会话增益。覆盖/插入切出的剩余片段保留被切分片段的媒体绑定、`gainDb` 与 `muted`。`widget.projectPort != null` 时，对话粘贴被拒绝，直接 `harness.applyTimelinePlan`、`EditorAiWritebackController.applyTimelinePlan` 及直接调用 `CommandPortTimelineEditPort.commit` 提交单步或复合粘贴均被拒绝，外部工程与工作台工程、版本和撤销历史不变；面板会话活动时两个端口仍返回 `PANEL_SESSION_ACTIVE`。经 `openHub()` → `_performOpenHub()` 关闭工程后剪贴板及其属性快照为空，重新打开同一草稿（含带模板草稿）不恢复；`openPlayPresentation()` 同样清空。所有失败/漂移/跨类型场景工程不变 |
| **T11** | 4C | ① 用户经 `enterNestedEditable` 进入后，Agent 试运行不改 `nestedEntryStack`，审批后写回父序列并同步更新栈、只记 1 步撤销；② 三种时长策略（`clamp→trim`、`extend` 走适配器路径不推移后续片段且重叠时拒绝、`ripple`）；③ 未进入嵌套（不回落到首个复合片段）、时长变化未选策略、`pinnedVersion` 失效、审批前工作副本内容变化、循环嵌套（`NEST_CYCLE_DETECTED`）、`projectPort != null` 外部端口拒绝（含直接 `harness.applyTimelinePlan`、`EditorAiWritebackController`，以及直接向 `CommandPortTimelineEditPort.commit` 提交的单步和复合 `CommitNestedWriteback`） | 只使用真实进入路径；试运行不改栈；成功 1 步撤销且栈与手动写回一致；所有失败/漂移场景文档与栈均不变 |

编码完成后同时重跑：
- `packages/studio_agent/test/timeline_capability_router_a1_test.dart` 至 `a4_test.dart`；
- `packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart` 与 `agent_approval_diff_card_m1_test.dart`；
- 第一步至第三步定向测试与 D1–D8 回归测试。
- **不运行**已暂停的组 A 第 5 项全量测试与组 B 第 4 项六端全量可视化交互测试。

---

## 六、不在本步范围

- `timeline.audio.appendAsset` 的实际接线，以及受控导入持久化真实 blob（哈希、字节数、MIME、role）与用户确认版权记录。
- 跨工程粘贴、读取系统剪贴板、复合片段与字幕片段的粘贴扩展。
- 开放 `timeline.caption.explicitSourceCrop` 或 3 项受控导入豁免。
- 新增 D5–D8 工作台功能的新 Agent 能力 id。
- 全量测试、六端可视化交互测试、修改自定义快捷键、修改 `apps/studio_demo/analysis_options.yaml`、合入 `main`。

---

## 七、本次请四方审核的决定

1. **第四步内按 4A → 4B → 4C 串行收口组 A 全部 Agent 路由**：4A 完成只读查询、`timeline.track.setVisualMuteSolo` 与双端口拦截（T9）；4B 先建工作台应用内剪贴板并通过工作台测试，再修 `ripple→insert` 并接通 `timeline.clip.paste`（T10）；4C 先从 `commitNestedExit` 抽出共用试运行/写回函数，再接通 `timeline.nest.commitWriteback`（T11）。`timeline.audio.appendAsset` 保持不接线。重叠文件严格串行，不并行修改。
2. **文件边界在 R7 2.5 基础上补充 `UI/command_port_timeline_edit_port.dart` 与 3 个既有旧测试文件**：前者用于堵住 `widget.projectPort != null` 时绕过 `PANEL_SESSION_ACTIVE` 的漏洞，并在该端口 `commit` 拒绝粘贴与嵌套写回；后者用于更新原断言 `timeline.track.setVisualMuteSolo` 返回 `FEATURE_NOT_IMPLEMENTED` 的旧断言（`a1_test:615`、`a2_test:549`、`ag6_test:575`）。
3. **只读查询不走审批应用、不写撤销历史**：纯只读计划预览后清理 `pendingTimelinePlans`，页内展示结果，禁用确认，不入 `_appliedHistory`；能力查询按「已接对话 / 仅目录注册 / 豁免 / 关闭」四态展示。
4. **`timeline.track.setVisualMuteSolo` 校验与接线**：`muted`/`solo` 至少给一个在 `timeline_capability_catalog.dart` 编译器入口校验（抛 `TOOL_SCHEMA_INVALID`），不改 `timeline_route_types.dart`；单步 `SetVisualTrackMuteSolo` 在 `WorkbenchTimelineEditPort.commit` 中完成面板会话、存在性、视频/字幕轨类型（音频轨调用前拒 `VISUAL_TRACK_REQUIRED`）与锁定检查（拒 `FIELD_LOCKED`）后调用 `setTrackMuteSolo`，只记 1 步撤销；多步复合操作维持 `applyDocumentEditOperation` 原子提交。
5. **`timeline.clip.paste` 与 `timeline.nest.commitWriteback` 的端口与 `extend` 边界**：两项依赖工作台会话状态（会话剪贴板与 `nestedEntryStack`），仅在 `WorkbenchTimelineEditPort`（`widget.projectPort == null`）生效，`widget.projectPort != null` 时拒绝写回不同步端口；所有 `CommandPortTimelineEditPort.commit` 均拒绝单步及复合操作内的 `PasteClips` 与 `CommitNestedWriteback`；嵌套写回的 `extend` 策略经共用适配器写回函数执行试运行与提交，不把 `'extend'` 直接传给核心 `CommitNestedWriteback`。
6. **`timeline.caption.explicitSourceCrop` 保持目录 A3 注册、对话层保持关闭**：不改动 `timeline_a3_capabilities.dart:1233-1265` 以维持现有 A3 回归通过，产品对话入口继续关闭并在能力查询中显式标为「关闭」。

---

## 诚实边界

本修订稿基于云端 Linux 只读核对远端 `origin/feat/studio-foundation-20261125`（代码基线 `28fecad5`，起草 R3 时顶端 `97655741`）源码起草，未修改仓库源码、未运行测试。本 R3 修订稿供字幕导出、音频、跨端、美术设计四方审核；未获 4/4 同意前不开始编码。
