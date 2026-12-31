# 组 A #2 Agent 时间线路由：多步组合剪辑与逐步预览 规划 R1

> **For agentic workers:** 规划设计使用 Superpowers `brainstorming`、`writing-plans`；审核使用 `requesting-code-review`、`receiving-code-review`；编码使用 `using-git-worktrees`、`test-driven-development`、`executing-plans`（或多执行者时 `subagent-driven-development`）；测试使用 `verification-before-completion`、`systematic-debugging`。本文件为纯规划 R1，字幕导出、音频、跨端、美术设计 4/4 同意前不得编码。

**Goal:** 用户在真实的 Agent 对话页一次输入或逐条拼出最多 8 步剪辑（例如「在播放头切开并删除右半段；将音频音量设为 -6 dB；添加叠化转场」），逐步查看预览、编辑、排序和移除步骤后，一次确认写入同一份工程，并一次撤销或重做整组编辑。

**Architecture:** 复用 `TimelineCapabilityCatalog`、`TimelineCapabilityRouter` 和 `AgentHarness`。新组合器把用户指令解析为稳定步骤，在隔离的 `MemoryTimelineEditPort` 上逐步模拟，再把完整 `TimelineEditPlan` 交给现有 harness 做最终 dryRun；确认后经真实工作台端口以一个 `CompoundEditOperation` 提交。新增界面挂在既有 `AgentConversationPage` 内，不改应用根部路由。

**Tech Stack:** Flutter / Dart，`studio_agent`、`studio_document`、`studio_editor_ui`，`package:material_ui/material_ui.dart`，M47 `EditingBayPalette`，`WorkbenchLocaleStore`，flutter_test。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责方**：`@啾啾`
- **工作区 / 分支**：`/workspace/studio-jiujiu-next-20261231-2037` · `jiujiu/agent-multistep-composer-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `6998c7a66415e7946792f08d8981c83094469070`
- **状态**：纯规划 R1，待字幕导出、音频、跨端、美术设计 4/4 审查。本次仅提交本规划文档，不改代码。
- **需求来源**：组 A #2 Agent 时间线路由；用户要求规划细节与实现均对齐剪映的交互逻辑与行为习惯，目标对齐剪映和 Adobe。

## Global Constraints

- 不改工程 schema，不新增持久化字段，不付费 API，不调用云端模型，不下载模型权重；只使用已注册的本地时间线能力。
- UI 使用 `package:material_ui/material_ui.dart`；新增或修改代码不使用 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`，不弹窗，不硬编码 `Color(0x...)`，不用 `DateTime.now`、`Timer.`。
- 不烧录字幕或标记到 MP4 或预览；保留手改字幕；不自动导出、不自动启用 limiter、不改 `syncLock`；不自动解锁轨道或字段。
- 视频和字幕轨的静音/独奏仍在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频静音/独奏仍走 `SetAudioTrackState`；不打开 `timeline.caption.explicitSourceCrop`。
- 不合入 `main`；编码前须齐 4/4 规划审查，代码合入功能分支前须再经其他 bot 审查。

## 一、总清单（两组及商业化两项全部保留，互不替代）

**组 A（2026-12-18）**

1. Undo/Redo
2. Agent 时间线路由（本切片主归属：组 A #2 Agent 多步组合剪辑与逐步预览，并交叉第 1 项 Undo/Redo）
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**组 B**

1. 时间线预览与导出一致性 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

**2026-12-31 商业化新增两项**

1. 全站多语言接入（将 `studio_i18n_a11y` 5 语种与 RTL 逐步接入主工作台及各面板，替代硬编码文案）
2. 多皮肤动态令牌系统（深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension/令牌层）

以上各项均保留。全量跨平台可视化用例继续等待其他功能与 UI 收口后再编写；先完成全部跨平台用例设计目录，再按同一目录分平台落地。Web 优先级较低，但不删除、不标为通过。本切片的定向测试不计入六端全量可视化测试。

本切片主归属为组 A #2 Agent 时间线路由，并交叉组 A #1、组 B #2 及商业化两项。上表原样保留模板内容，其中组 A #4 括号内的归属说明是模板切片的标注。

## 二、现状核实与分工避让

### 2.1 已实现，不重复开发

- `packages/studio_agent/lib/timeline_capability_router.dart`：`TimelineCapabilityRouter.execute` 已支持按顺序在工作副本上编译多步计划，解析 `$stepId.field` 引用，检查 `expectedRevision`；多步应用经 `CompoundEditOperation` 一次提交，端口不支持复合事务时返回 `TRANSACTION_UNAVAILABLE`，不降级为逐步提交。
- `packages/studio_agent/lib/timeline_a2_capabilities.dart`：`timeline.clip.split`（29–59 行）已输出 `leftClipId`、`rightId`、`rightClipId`；删除、波纹删除、不透明度、变换、音频增益、字幕、标记和视频叠化均已路由。
- `packages/studio_agent/lib/agent_harness.dart`：已有 `previewTimelinePlan`、绑定计划内容的审批令牌、`applyTimelinePlan`、`undoTimeline`、`redoTimeline`。
- `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：既有 `AgentTimelinePlanApprovalCard` 可显示差异、确认、拒绝和撤销；同文件 2298 行的 `buildAgentTimelinePlanFromIntent` 是现有自然语言意图/计划构建器，AG1–AG20 及时间线标记编辑的单条指令均由此进入。
- 真实入口：创作中心 → Agent 对话 → `studio_desktop_shell_app.dart:1288` 的 `StudioDesktopRoute.agent` → `art_reachability_surfaces.dart:154` 的 `AgentConversationPage`。完成后可通过 `shell-agent-to-workbench` 带到剪辑台。

### 2.2 已经定下的规则，不重新送审

`docs/studio/agent/timeline-edit-capability-routing-plan-20261224.md` 第 9 节及多步提交规则已定：主轨删除默认波纹闭合，画中画删除只删本段；分割后可接续处理左右片段；局部变换保留未改参数；字幕保护手改字段；一个 Agent 多步计划只占一步撤销；先页内预览、再确认；零弹窗。本切片直接沿用这些规则。

### 2.3 基线仍存在的真实缺口

| 证据（基线 `6998c7a6`） | 用户可见问题 |
| --- | --- |
| `buildAgentTimelinePlanFromIntent` 按关键字分支顺序匹配并立即返回，例如 3695 行不透明度先于 4234 行分割；整段输入只生成一个意图的计划 | 用户把「分割」「删除右半段」「调音量」「加转场」写在一句话里时，只会得到先匹配到的一个动作，或得到无法识别；其余动作可能被静默丢掉。 |
| `art_reachability_surfaces.dart` 的 `_stageProposal`（518 行起）只调用一次 `planBuilder` 或上述构建器；快捷意图也只触发单条指令 | 用户必须逐条提交、逐条确认，连续剪辑会散成多条撤销记录。 |
| 既有解析器在构建时读取当前文档； `timeline.caption.set` 和 `timeline.marker.set` 每次重写整张列表 | 若简单地把两段文本分别按原文档解析再拼起来，后一条字幕或标记会覆盖前一条。 |
| `AgentTimelinePlanApprovalCard` 只显示「N 步」和总体差异，主要使用静态 `EditingBayTokens` | 用户不能在应用前指定分割后的左/右半段，也不能对单步编辑、上移、下移或移除；Agent 对话区尚未具备本功能所需的动态皮肤与五语种。 |
| 既有 `_undoAppliedPlan` 直接调用 `harness.undoTimeline()`；Agent 对话卡没有本组合计划专用的重做按钮 | 新组合功能必须防止卡片撤销覆盖用户随后的手动编辑，并提供整组重做。 |

结论：底层多步事务已经存在，缺的是面向用户的组合输入、依赖衔接和可编辑预览。以上为静态代码核查结论，本次规划未运行测试。

### 2.4 分工核对

已 fetch 并阅读基线 `6998c7a6` 的 `docs/plans/HANDOFF.md` 与 `docs/studio/DEVELOPMENT-PROCESS.md`，并核对本地在途规划。HANDOFF 中只有已合入的时间线标记编辑（`ae27ae91`）曾修改 `agent_approval_diff_card.dart`。本切片与以下在途切片零文件重叠：

- M49（美术设计）：`studio_desktop_shell_app.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart` 及 M49 测试与规划。
- A38（音频）：`inspector_audio_gain_keyframe_controls.dart` 及 A38 测试与规划。
- C40（字幕导出）：`caption_batch_diagnostics_panel.dart` 及 C40 测试与规划。
- X41（跨端）：基线 HANDOFF 与本地可见工作区中尚无 X41 的认领登记或文件清单；为此预留整个 `packages/studio_peer_io`（含 X40 已用的 `compute_live_failover_runner.dart`）及其测试，本切片一律不改。编码前和合入前再次 fetch，若 X41 届时登记了冲突文件，先修改本规划并重审。
- 另一账号 PEC：包括 `docs/plans/2026-12-31-group-b-pec-audio-equal-power-crossfade-r2.md` 的 `audioEqualPower` 文件（`local_admission.dart`、`timeline_graph.dart`、`s2_program_effects.dart`、`transition_conflicts.dart`、`edit_algebra.dart`、`audio_equal_power_transition.dart`、`studio_document.dart`、`product_shell_program_audio_evaluator.dart`、`studio_sdk.dart`、`audio_pipeline.dart` 及其测试），以及 Web 预览与导出 PEC 文件。
- 已合入的全站多语言第一、二刀共享目录同样只读，避免并发修改。

本规划不改 `HANDOFF.md`，以保持纯规划单文件边界；送审时由整合方在共享台账登记认领。

## 三、精确文件边界

严格 5 个文件（含本规划文档）：

| 操作 | 文件 | 范围 |
| --- | --- | --- |
| 新增 | `docs/plans/2026-12-31-group-a-agent-multistep-timeline-composer-r1.md` | 本规划及修改记录；本次提交唯一文件 |
| 修改 | `packages/studio_editor_ui/lib/art_reachability_surfaces.dart` | 仅 `AgentConversationPage` 及其 State：组合入口、挂载组合面板、统一面板按钮与页首确认/拒绝按钮、撤销重做、会话清理 |
| 修改 | `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 现有意图/计划构建器 `buildAgentTimelinePlanFromIntent` 所在文件；仅在文件末尾新增只读公共包装函数 `agentComposerCaptionArgs`、`agentComposerMarkerArgs`，复用私有 `_captionMapToCapabilityArg`、`_markerMapToCapabilityArg`，并让前者额外保留既有字幕锚点；不改变原构建器和旧审批卡的行为 |
| 新增 | `packages/studio_editor_ui/lib/agent_multistep_composer.dart` | 组合语法解析、逐步编译、锁定检查、组合面板及五语种文案 |
| 新增 | `packages/studio_editor_ui/test/group_a_agent_multistep_composer_20261231_test.dart` | T1–T8 |

其余文件只读，包括 `studio_desktop_shell_app.dart`、`workbench_session.dart`、`professional_workbench_controller.dart`、`timeline_capability_router.dart`、`timeline_a2_capabilities.dart`、共享多语言目录、`pubspec.yaml` 和共享 barrel。若编码中发现必须扩大边界，先修改本文档并重新送审。

## 四、方案比选

1. **只把复合句拆开后逐条执行（不采用）**：会丢失原子性，用户需要多次撤销。
2. **在 Agent 对话页增加组合解析与可编辑步骤面板（推荐）**：复用现有路由和事务，用户能看清每一步及其依赖，且不改 M49 占用的宿主文件。
3. **调用大模型生成任意多步计划（不采用）**：结果不稳定、可能产生费用，超出本切片范围。

## 五、对齐剪映与 Adobe 的交互细节

### 5.1 入口与复合句解析

1. 用户从创作中心打开「Agent 对话」。在既有输入框 `agent-input` 下新增「组合剪辑」按钮 `agent-multistep-toggle`。只有 `harness != null` 时显示；没有 harness 的轻量文本提案页保持原样。
2. 用户在 `agent-input` 输入复合句并点既有 `shell-agent-stage-demo`「放入候选」：识别到分隔符且分成至少两段时，自动打开组合面板并生成逐步预览。单条指令继续走原 `planBuilder` / `buildAgentTimelinePlanFromIntent`。既有快捷意图按钮保持单条行为。
3. 分隔符：换行（`\n`、`\r\n`）、中英文分号 `；`、`;`、阿拉伯语分号 `؛`、两侧留空格的 ` + `，以及连接词「然后」「接着」「随后」、英文整词 `then`、日文「その後」、西班牙文整词 `luego`、阿拉伯文独立词「ثم」。首段开头的「先」会去掉。逗号、顿号、小数点和时间码不作分隔符。
4. 固定短语先展开：「切开并删除右半段」「切开并删右半段」「分割并删除右半段」展开为「在播放头分割」和「删除右半段」；对应日文、英文等写法见 5.7。末尾单独的一个分隔符忽略；开头或中间出现空步骤时报错，不跳过。
5. 内容保护：`「」`、`『』`、`“”` 及成对英文双引号内的内容不拆分。字幕或标记的冒号后内容若未加引号，默认延续到下一个分号、换行或字符串结束；其中的「然后」等文字按原文保留。含分号或换行的内容必须放进引号。引号不匹配时报错。单条字幕或重命名若包含上述文字，用户可在原文外加引号；单条指令若没有任何可见分隔符，仍完全沿用旧路径。
6. 每个片段必须完整匹配下表中的一种语法；有多余文字、否定表达（如「不要删除」）或不支持的动作时，该步标为错误。不得像旧解析器那样只截取其中一部分执行。
7. 组合面板内可用 `agent-multistep-add-input` 添加一步或多步，并可点常用操作按钮把对应的当前语言示例填入添加框（只填入，不自动应用）。超过 8 步时整次添加被拒绝，保留输入和原有步骤，提示「一次最多组合 8 步」。允许从 1 步开始手动搭建；移除到 1 步仍须确认；移除到 0 步时显示空状态并禁用应用。

### 5.2 支持的步骤与剪映 / Adobe 语义

| 步骤 | 中文标准写法 | 路由与语义 |
| --- | --- | --- |
| 分割 | `在播放头分割`；`在 2秒分割`；`在 2秒分割左半段` | `timeline.clip.split`。同剪映「分割」和 Premiere Pro Add Edit，分割点必须严格位于片段内部；左半段保留原 ID，右半段获得新 ID。播放头来自生成预览时的快照。 |
| 删除右半段 / 左半段 / 当前片段 | `删除右半段`；`删除左半段`；`删除当前片段` | 主视频轨使用 `timeline.clip.rippleDelete`，后续片段左移闭合，类似剪映主轨磁吸和 Premiere Ripple Delete。画中画使用 `timeline.clip.delete`，其他轨道不动。 |
| 指定删除方式 | `波纹删除右半段`；`删除右半段并保留空隙` | 前者强制波纹删除；后者使用普通删除并保留空隙，类似 Premiere Lift。预览明确写出删除方式。删除步骤始终需要用户明确批准。 |
| 不透明度 | `将左半段不透明度设为 50%` | `timeline.clip.setOpacity`，0%–100%，对应当前片段的画面不透明度。 |
| 变换 | `将左半段缩放为 120%`；`将左半段旋转 90度`；`重置左半段变换` | `timeline.clip.setTransform`。缩放大于 0 且不超过 1000%，旋转 -3600°–3600°；只改指定参数，保留其他变换参数。 |
| 音频音量 | `将音频音量设为 -6 dB`；`降低音频增益` | `timeline.audio.setClipGain`，只作用于音频轨片段。本步骤设置的是绝对增益； `降低音频增益` 沿用既有快捷值 -6 dB。范围沿用现有 Agent 解析的 -60 到 +20 dB，预览显示目标音频片段及设置值。找不到音频时报错，不静默改其他音频。 |
| 视频转场 | `添加叠化转场`；`添加叠化转场 0.5秒` | 仅 `timeline.transition.setDissolve`，默认 0.5 秒，大于 0 且不超过 10 秒；前后各取总时长一半并按序列帧率取整。两端必须在同一视频轨且首尾相接。不创建或修改音频 `audioEqualPower` 转场。 |
| 新增字幕 | `加一条字幕：开场字幕` | `timeline.caption.set`，`automatic: true`，在快照播放头添加 3 秒字幕；保留已有字幕的全部内容、`manualFields` 和锚点。新字幕语言取当前界面语言。 |
| 新增标记 | `在播放头打点标记：转场点` | `timeline.marker.set`，保留已有标记的颜色、锚点和区间。 |

数值接受阿拉伯数字 0–9 和小数点；阿拉伯语界面同时接受阿拉伯-印度数字 ٠–٩ 和小数符 `٫`，只在数值位置规范化，不改字幕或标记内容。

### 5.3 目标与分割链接

- 首次创建组合草稿时保存快照：工程 `projectId`、`draftId`、`projectGeneration`、端口修订号、播放头和选中片段。真实产品入口的端口是 `WorkbenchTimelineEditPort`，直接读取其公开的 `session.playheadUs`、`session.selected`、`session.tracks`，因此无需修改 M49 的 `studio_desktop_shell_app.dart`。非工作台端口使用本文件 6.1 所述的可选上下文参数。
- 视频默认目标：选中片段中恰有一个视频片段时取它；选中多个视频片段时报歧义。未选中视频时，取播放头所在的半开区间 `[start, end)` 内的视频片段；多个视频轨同时命中时取首条视频轨（主轨）上的命中片段，主轨未命中则报歧义。完全找不到时报错，不回退到工程第一个片段。选中的原片段若已被前面步骤删除，默认目标报错，不改选相邻片段。
- 音频默认目标：恰有一个选中音频片段时取它；多个时报歧义。未选中时取快照播放头下的音频片段，必须唯一，否则报错。
- 显式目标：用户可写 `[clip-v1]` 指定已有片段 ID，例如 `删除[clip-v1]`；也可在每一步的目标下拉框中改选。替换目标只改变该步的目标前缀表达式，重新生成预览。
- 后续步骤写「左半段」「右半段」时，绑定到添加或解析该步时、它前面最近的一个分割步骤；写「第2步左半段」「第2步右半段」时绑定到当时显示为第 2 步的分割步骤。绑定时保存该分割步骤的稳定 `uid`，之后排序不改变绑定。
- 编译后的引用参数写为 `$ms1.leftClipId` 或 `$ms1.rightClipId`，界面显示「第 1 步 · 右半段」及解析出的片段名称和时间范围。用户不需要看到或输入 `$` 引用。
- 若首次添加时找不到可绑定的分割步骤，保留未绑定状态并报错，允许用户在下拉框中选择。若被引用的分割步骤被移除或移到依赖步骤之后，依赖步骤标为「依赖的分割步骤不可用」，不自动改绑到另一个分割。
- 某一侧再次被分割后，更早那一步对该侧的引用会变得不明确；若后续步骤仍引用较早的那一侧，报歧义并提示选择较晚分割的左半段或右半段。例外：再次分割本身若未指定目标，可在原视频片段的后代中选择唯一包含新分割时刻的片段。
- 原片段在本组合中已被分割后，后续未写明目标的视频属性修改或删除不会默认只改左半段，而是报歧义，要求用户选择左半段或右半段。
- 转场两端：最近一次分割产生的左右两段仍相邻时，使用该分割的 `leftClipId` 和 `rightClipId`。若其中一段被波纹删除，则取仍存在的那段，以及在原切点方向上与它首尾相接的同轨相邻片段。例如「在播放头切开并删除右半段 → 将音频音量设为 -6 dB → 添加叠化转场」，转场加在保留的左半段与其后移过来的下一个片段之间。若留下空隙、没有相邻片段或原片段在序列末尾，报错并提示用户移除转场步骤或改选两端。没有分割步骤时，取快照播放头恰好所在的唯一切点。用户也可在转场步骤中分别选择左右两端。

### 5.4 逐步预览、编辑、排序与移除

1. 组合面板 `agent-multistep-panel` 显示在对话区，标题显示「组合剪辑 · N/8 步」。每步一行，键为 `agent-multistep-row-<uid>`，显示序号、操作名称、目标轨道与片段、参数、该步前后差异，以及状态：预览通过、无变化、错误、因前步错误未检查。
2. 展开某一步可查看该步新增、删除、修改的实体及时间范围。面板底部显示整组对原工程的总体差异和时长变化。预览只读，不移动播放头，不改变用户选区，不写入时间线。
3. 每步提供「编辑」「上移」「下移」「移除」。编辑在行内展开文本框，保存后按新文本重新解析；取消编辑恢复原文。「上移」「下移」比拖拽更适合键盘、触屏和读屏，首步的上移和末步的下移禁用。移除只移除草稿步骤，不删除时间线内容；移除后可点「恢复刚移除的步骤」恢复最近一次移除（仅保存最近一次，且恢复不会超过 8 步）。
4. 任何编辑、排序、移除或添加都会立即作废旧预览和审批令牌，两个确认入口同时禁用，然后从原工程重新模拟全部步骤。旧的异步结果若代次不符，直接丢弃。
5. 只有全部步骤预览通过、确有变化且未处于忙碌状态时，「应用到时间线」才可用。含删除步骤时按钮显示「批准删除并应用全部」，并列明将删除的片段数量和删除方式。整组无变化时显示「时间线没有变化」，不新增撤销记录。
6. 「放弃组合」清除本地草稿和对应的待审批计划，时间线不变。若主输入框已有新内容并再次提交复合句，且当前组合尚未应用，先在页内显示「替换当前组合」和「保留当前组合」，不覆盖用户已编辑的草稿。

### 5.5 应用、Undo/Redo 与锁定

- 确认前再次核对工程身份、修订号、锁定状态、面板会话和端口的 `supportsCompound`。通过后由现有 harness 签发与整个计划绑定的审批令牌并调用 `applyTimelinePlan`。不得循环调用单步 apply。
- 成功后只增加 1 条撤销记录，计划 `label` 保存为确认时当前界面语言的「组合剪辑（N 步）」。组合面板内显示的标题随语言切换而更新；已写入工程历史的标题保持提交时的文字。应用后保留用户原有选区；若选中片段已被删除，选区清理沿用现有工作台规则。
- 应用后显示「撤销整个组合」；撤销后显示「重做整个组合」。两者都调用同一端口，整组一次恢复分割、删除、音量、转场、字幕和标记。撤销后若用户做了新的编辑，重做失效。
- 组合卡记录应用后和本卡撤销后的端口修订号。只有当前修订号与记录一致且工程身份相同，卡片才允许撤销或重做。若用户随后在剪辑台手动编辑，卡片禁用这两个按钮并提示「时间线已有其他更改，请到剪辑台的历史记录中撤销或重做」，不会误撤销其他操作。
- 快捷键仅在组合面板获得焦点、且焦点不在文本输入框内时生效：Linux/Windows/Web 非 Mac 使用 Ctrl+Z 撤销、Ctrl+Shift+Z 或 Ctrl+Y 重做；macOS/iOS 使用 Cmd+Z 和 Cmd+Shift+Z。文本框内保留文本自身的撤销。移动端同时提供可见按钮。
- 锁定：每一步在沙箱执行前后检查文档轨道 `locked`、工作台 `session.tracks` 中同 ID 轨道的 `locked`，以及片段 `lockedFields`。检查范围包括直接目标、波纹移动影响的后续片段、片段所拥有的效果、转场两端和被改动的字幕/标记所涉及的锁定对象。锁定字段 `*` 视为全部锁定；父子字段按前缀匹配。字幕列表发生变化且存在锁定字幕轨时整步拒绝。任一步命中锁定即整组不可应用，标出该步和轨道/片段名称，提示用户回剪辑台自行解锁后重新预览。确认时重新模拟并检查，防止预览后才加锁。
- 面板会话：`hasActivePanelSession` 为真时允许查看预览，但禁用应用、撤销和重做，提示先应用或取消面板编辑。处于嵌套子序列编辑时，本组合拒绝应用到根时间线，提示退出嵌套编辑后再试。

### 5.6 错误、冲突与生命周期

| 情况 | 页内处理 |
| --- | --- |
| 无法识别、参数越界、目标缺失或歧义 | 标出第一个错误步骤；其后步骤显示「未检查」；保留全部输入；禁用组合面板和页面原有的两个确认按钮 |
| 锁定轨道或字段 | 显示「轨道或片段已锁定」，不跳过该步，不自动解锁 |
| `REVISION_CONFLICT` | 禁用旧确认，提供「按最新时间线重新预览」；重新预览保留原快照中的目标、播放头和步骤依赖，只读取最新文档；需要新选区时用户放弃组合并重新创建 |
| 切换工程或 `projectGeneration` 改变 | 旧组合作废，确认、撤销、重做均禁用；不允许把旧组合套用到新工程 |
| 端口不支持复合事务 | 显示「当前工程暂不支持一次应用多个步骤」，不允许部分应用 |
| 提交时文档层拒绝 | 显示失败，读取真实端口确认文档状态；保持原子语义，不显示部分成功 |

忙碌期间禁用重复提交。异步预览返回时页面已销毁或会话已切换，丢弃结果并清理该组合的待审批记录。新建会话会清空当前组合草稿，不回滚已经应用的工程修改。

### 5.7 五语种、RTL 与动态皮肤

- 新增组合面板的标题、按钮、操作名、状态、差异摘要、锁定和错误提示全部提供简体中文、English、日本語、Español、العربية。文案表放在新文件 `agent_multistep_composer.dart`，键集合五种语言一致；测试检查无缺键。已有单步界面保持原样。
- 语言来源优先 `WorkbenchLocaleScope.maybeOf(context)`；Agent 路由当前不一定挂有该 Scope，此时读取并监听 `WorkbenchLocaleStore.shared`，使创作中心或设置中心切换语言后，Agent 组合面板同步更新。切换语言不重新解析、不改变草稿、不使审批内容变化。
- 指令识别对五种语言同时开放。各语言的标准写法如下；方括号为目标占位，可省略时按默认目标处理。

| 操作 | English | 日本語 | Español | العربية |
| --- | --- | --- | --- | --- |
| 播放头分割 | `split at playhead` | `再生ヘッドで分割` | `dividir en el cursor` | `قسّم عند رأس التشغيل` |
| 删除右半段 | `delete right part` | `右半分を削除` | `eliminar parte derecha` | `احذف الجزء الأيمن` |
| 删除左半段 | `delete left part` | `左半分を削除` | `eliminar parte izquierda` | `احذف الجزء الأيسر` |
| 设置音频 | `set audio gain to -6 dB` | `音声を -6 dB に設定` | `ajustar audio a -6 dB` | `اضبط الصوت على -6 dB` |
| 叠化 | `add dissolve 0.5s` | `ディゾルブを追加 0.5秒` | `añadir disolvencia 0.5s` | `أضف تداخلًا 0.5s` |
| 不透明度 | `set opacity of left part to 50%` | `左半分の不透明度を50%に設定` | `ajustar opacidad de parte izquierda a 50%` | `اضبط شفافية الجزء الأيسر على 50%` |
| 缩放 | `scale left part to 120%` | `左半分を120%に拡大縮小` | `escalar parte izquierda a 120%` | `غيّر حجم الجزء الأيسر إلى 120%` |
| 旋转 | `rotate left part by 90deg` | `左半分を90度回転` | `girar parte izquierda 90deg` | `أدر الجزء الأيسر بمقدار 90deg` |
| 重置变换 | `reset transform of left part` | `左半分の変形をリセット` | `restablecer transformación de parte izquierda` | `أعد ضبط تحويل الجزء الأيسر` |
| 添加字幕 | `add caption: text` | `字幕を追加：text` | `añadir subtítulo: text` | `أضف ترجمة：text` 同时接受英文冒号 |
| 添加标记 | `add marker: text` | `マーカーを追加：text` | `añadir marcador: text` | `أضف علامة：text` 同时接受英文冒号 |

表中的左半段目标可替换为同语言的右半段、当前片段或 `[片段ID]`：English `left part/right part/current clip`，日本語 `左半分/右半分/現在のクリップ`，Español `parte izquierda/parte derecha/clip actual`，العربية `الجزء الأيسر/الجزء الأيمن/المقطع الحالي`。指定其他步骤产生的片段时，五种语言统一使用 `step2.left` 或 `step2.right`；中文另支持「第2步左半段」「第2步右半段」。

指定时间的分割：English `split at 2s`、日本語 `2秒で分割`、Español `dividir en 2s`、العربية `قسّم عند 2s`。分割指令需要指定目标时，在整句末尾统一加 ` @ <目标>`，例如 `split at 3s @ right part`。保留空隙的删除：在整条删除指令末尾统一加 ` [keep gap]`；强制波纹删除：在整条删除指令末尾统一加 ` [ripple]`。中文同时支持 5.2 表中的自然中文写法。目标下拉框会直接生成这些形式，用户无需记忆。

- 阿拉伯语及强制 RTL 预览下，新组合面板使用对应 `Directionality` 和 `EdgeInsetsDirectional`、`AlignmentDirectional`。时间轴、时间码、片段 ID、dB 和百分比用 `WorkbenchLtrMedia` 或 Unicode 隔离符 U+2066…U+2069 保持从左到右。「左半段」「右半段」始终指时间线上较早和较晚的部分，不因 RTL 对调。步骤执行顺序也不反转。
- 新增面板所有颜色读取 `EditingBayPalette.of(context)`：`surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`、`statusInfo`、`focusRing`、`disabled`。覆盖深色、浅色、高对比深色、高对比浅色及四种品牌强调色；无扩展时沿用该 API 的默认深色。状态同时用文字和图标表达，不只靠颜色。
- 新增可交互控件均 ≥ 48×48 dp；错误和结果使用 `Semantics(liveRegion: true)`。步骤按钮使用 `Wrap`，长文本换行。窄屏与桌面都不使用弹窗。

### 平台差异

- **Linux / Windows**：创作中心进入同一 `AgentConversationPage`；支持鼠标和 Ctrl 快捷键。
- **macOS**：同一页面与数据路径；快捷键使用 Cmd。
- **iOS / Android**：`compact: true` 时组合面板随既有页面纵向滚动，使用上移/下移按钮，不依赖拖拽。
- **Web**：只使用 Web-safe Dart 和既有端口；不新增原生依赖。Web 优先级较低，不删除、不标为通过。
- 验证视口：1440×900、1024×768、390×844。

## 六、实现设计

### 6.1 数据结构与上下文

在 `agent_multistep_composer.dart` 定义：

- `AgentMultistepContext`：`ProjectDocument document`、`BigInt revision`、`Q playhead`、`List<String> selectedClipIds`、`String? draftId`、`int projectGeneration`、`Set<String> sessionLockedTrackIds`、`bool hasActivePanelSession`、`bool nestedActive`。
- `AgentMultistepStep`：稳定 `uid`（创建时递增，永不因排序改变）、原文、解析后的操作类型、时间或数值参数、字幕/标记文本、目标描述。移除后恢复沿用原 `uid`。
- `AgentMultistepTarget`：默认视频、默认音频、显式片段 ID、分割结果引用（分割步骤 `uid` + left/right）或未绑定。
- `AgentMultistepPreview`：`TimelineEditPlan? plan`、每步结果、错误码及涉及的步骤 `uid`、起止文档差异。
- `AgentConversationPage` 增加可选参数 `AgentMultistepContext Function()? multistepContextProvider`，供非工作台端口和测试提供上下文。未提供且端口为 `WorkbenchTimelineEditPort` 时，从该端口会话读取。未提供且为其他端口时，用端口当前文档、时间 0 和空选区；此时用户仍可用 `[片段ID]` 指定目标。产品入口属于前一种工作台端口。

上下文每次读取都生成新快照用于比较；草稿自身保存创建时的快照。

### 6.2 逐步编译

1. 解析文本为草稿步骤。无法解析的步骤保留原文和错误，仍显示在列表中。
2. 以真实端口当前文档创建隔离沙箱 `MemoryTimelineEditPort(seed, supportsCompound: true)`，并用真实 harness 的同一 `TimelineCapabilityCatalog` 创建沙箱 `TimelineCapabilityRouter`。
3. 按当前顺序逐步解析目标。构造 `TimelinePlanStep`，`stepId` 为 `ms<uid>`。新实体 ID 使用 `agent-ms-<draft>-<uid>-r`、`agent-ms-<draft>-<uid>-c`、`agent-ms-<draft>-<uid>-m`，若与现有 ID 冲突则递增后缀；ID 长度必须符合 `requireId` 的 128 字符限制。
4. 每一步先在沙箱中 dryRun；若该能力需要审批，仅对沙箱计划使用沙箱路由生成审批令牌，再以 apply 推进沙箱。沙箱写入不影响真实工程。随后执行 5.5 的锁定检查。
5. 字幕和标记步骤从沙箱当前文档读取最新列表，因此连续添加两条字幕或两个标记都会保留。公共包装函数返回追加前的既有条目；字幕锚点从文档 `anchor.kind`、`anchor.clipId`、`anchor.range` 转成能力参数 `anchorKind`、`anchorClipId`、`anchorRange`。沙箱执行字幕或标记步骤后，按 ID 逐条比较既有条目的完整 JSON；若既有条目的文字、时间、轨道、样式、锚点、手改标记、逐词数据或颜色发生变化，则整步拒绝并提示用户单独处理，不悄悄丢弃数据。仅版本号字段 `version` 的变化可忽略。

## 六、实现设计

### 6.1 数据结构与上下文

在 `agent_multistep_composer.dart` 定义：

- `AgentMultistepContext`：`ProjectDocument document`、`BigInt revision`、`Q playhead`、`List<String> selectedClipIds`、`String? draftId`、`int projectGeneration`、`Set<String> sessionLockedTrackIds`、`bool hasActivePanelSession`、`bool nestedActive`。
- `AgentMultistepStep`：稳定 `uid`（创建时递增，永不因排序改变）、原文、解析后的操作类型、时间或数值参数、字幕/标记文本、目标描述。移除后恢复沿用原 `uid`。
- `AgentMultistepTarget`：默认视频、默认音频、显式片段 ID、分割结果引用（分割步骤 `uid` + left/right）或未绑定。
- `AgentMultistepPreview`：`TimelineEditPlan? plan`、每步结果、错误码及涉及的步骤 `uid`、起止文档差异。
- `AgentConversationPage` 增加可选参数 `AgentMultistepContext Function()? multistepContextProvider`，供非工作台端口和测试提供上下文。未提供且端口为 `WorkbenchTimelineEditPort` 时，从该端口会话读取。未提供且为其他端口时，用端口当前文档、时间 0 和空选区；此时用户仍可用 `[片段ID]` 指定目标。产品入口属于前一种工作台端口。

上下文每次读取都生成新快照用于比较；草稿自身保存创建时的快照。

### 6.2 逐步编译

1. 解析文本为草稿步骤。无法解析的步骤保留原文和错误，仍显示在列表中。
2. 以真实端口当前文档创建隔离沙箱 `MemoryTimelineEditPort(seed, supportsCompound: true)`，并用真实 harness 的同一 `TimelineCapabilityCatalog` 创建沙箱 `TimelineCapabilityRouter`。
3. 按当前顺序逐步解析目标。构造 `TimelinePlanStep`，`stepId` 为 `ms<uid>`。新实体 ID 使用 `agent-ms-<draft>-<uid>-r`、`agent-ms-<draft>-<uid>-c`、`agent-ms-<draft>-<uid>-m`，若与现有 ID 冲突则递增后缀；ID 长度必须符合 `requireId` 的 128 字符限制。
4. 每一步先在沙箱中 dryRun；若该能力需要审批，仅对沙箱计划使用沙箱路由生成审批令牌，再以 apply 推进沙箱。沙箱写入不影响真实工程。随后执行 5.5 的锁定检查。
5. 字幕和标记步骤从沙箱当前文档读取最新列表，因此连续添加两条字幕或两个标记都会保留。公共包装函数返回追加前的既有条目；字幕锚点从文档 `anchor.kind`、`anchor.clipId`、`anchor.range` 转成能力参数 `anchorKind`、`anchorClipId`、`anchorRange`。原有字幕若含当前能力无法表达、且重写会丢失的字段，则整步拒绝并提示用户，不悄悄丢弃数据。具体检查项：既有字幕 JSON 中除 `id`、`trackId`、`range`、`timelineRange`、`text`、`language`、`manualFields`、`anchor`、`styleEffectId` 外的非空字段；以及非空 `styleEffectId` 或非空 `trackId`。沙箱执行字幕步骤后再逐条比较既有字幕，若原有内容变化则拒绝。
6. 任一步失败，停止后续模拟，记录错误步骤。全部成功后组装一个 `TimelineEditPlan`，`planId` 为 `agent-ms-<页面递增序号>-<预览序号>`，并调用 `harness.previewTimelinePlan` 做最终预览。最终差异必须与沙箱从开始到结束的总体差异一致；不一致则禁用确认。
7. 若期间真实端口修订号或工程身份变化，丢弃本次结果并显示冲突。

### 6.3 页面接线

- `_stageProposal`：在忙碌时忽略新的提交；识别复合句则进入组合流程。其余情况先按新输入处理；若存在未应用组合，按 5.4 询问是否替换。
- `_buildProposalBody`：存在组合草稿时显示组合面板，不再同时渲染会产生第二个确认入口的旧审批卡。已应用历史条仍保留。
- `shell-agent-confirm` 与组合面板的 `agent-multistep-confirm` 调用同一个 `_confirmMultistep`；两个拒绝入口调用同一个放弃逻辑。
- 组合面板激活期间，旧的 `_replanAtLatestRevision` 不重建组合文本；组合使用自己的重新预览。
- 页面在初始化及 widget 更新时监听工作台会话；会话变化只刷新组合状态，不自动应用。释放页面时移除监听。
- 应用成功后沿用 `onPlanApplied` 回调并写入既有 `AgentAppliedHistoryEntry`。组合记录同时绑定该历史项；历史条撤销最新组合时也走相同的修订号检查。

## 七、纯 RED → GREEN 测试计划

测试文件：`packages/studio_editor_ui/test/group_a_agent_multistep_composer_20261231_test.dart`。夹具参照 `group_a_agent_timeline_marker_editing_20261231_test.dart`：30 fps，主视频轨 `clip-v1` 0–4 秒、`clip-v2` 4–12 秒，并增加音频轨、画中画轨、手改字幕和带颜色的标记。所有新行为测试只通过已存在的 `AgentConversationPage` 公共控件和稳定 Key 操作，使 RED 阶段能编译并以行为断言失败。

| 测试 | 操作 | 断言 |
| --- | --- | --- |
| T1 复合句与兼容性 | 在 `AgentConversationPage` 输入「在播放头切开并删除右半段；将音频音量设为 -6 dB；添加叠化转场」，点「放入候选」；另输入含分隔符的带引号字幕和单条旧指令 | 显示 3 步；字幕内分隔符不拆分；单条旧指令仍显示旧审批卡；预览不改文档和撤销深度 |
| T2 左右片段链接与逐步数据 | 分割后分别修改左半段不透明度、右半段缩放，再连续添加两条字幕和两个标记 | 每步差异对应正确的左/右片段；最终应用结果与预览一致；两条字幕和两个标记都存在，原有手改字幕和标记颜色、锚点不变 |
| T3 编辑、排序、移除与上限 | 打开组合面板添加步骤；编辑参数；把删除步骤移到分割之前；恢复顺序；移除并恢复步骤；尝试添加第 9 步 | 修改后旧确认立即失效；依赖错误时两个确认入口均禁用；恢复后可应用；第 9 步被拒绝且原 8 步保留 |
| T4 一次应用与整组撤销重做 | 通过真实工作台会话和 `WorkbenchTimelineEditPort` 预览并连续点击确认；撤销整组；重做整组；另测应用后再手动编辑 | 只增加 1 条撤销记录；撤销恢复全部内容；重做恢复全部修改；主轨波纹闭合、画中画不波纹；手动编辑后卡片不能误撤销 |
| T5 锁定与错误 fail-closed | 分别锁定文档轨道、会话轨道、片段字段、波纹影响的后续片段和字幕轨；预览后再加锁；输入未知指令、越界数值、端点分割 | 对应步骤报错；两个确认入口均不能写入；文档、修订号和撤销深度不变；不自动解锁 |
| T6 冲突、取消与工程切换 | 预览后修改文档；切换工程；开启面板会话；使用不支持复合事务的端口；放弃组合；快速连续编辑 | 冲突时可重新预览但不会自动应用；切工程后旧组合不能应用或撤销；不支持事务时无部分写入；放弃和过期异步结果不写文档 |
| T7 主轨、画中画与转场边界 | 分别在主轨和画中画删除右半段；保留空隙后加转场；在末尾片段删除右半段后加转场；选择多个视频片段 | 主轨闭合、画中画保留其他轨道；空隙或无相邻片段时转场报错；多选歧义时报错；音频转场数据不变 |
| T8 五语种、RTL、动态皮肤与三视口 | 用五种语言分别输入并生成组合；在 1440×900、1024×768、390×844 渲染；切换四种皮肤和强调色；切换阿拉伯语 | 新面板文案随语言切换；阿拉伯语为 RTL，时间码和片段 ID 为 LTR；面板颜色等于当前 `EditingBayPalette`；控件 ≥48×48 dp；无溢出、无弹窗；切换语言或皮肤不改变草稿 |

串行回归（逐个文件执行，均加 `--no-pub --concurrency=1`）：

`packages/studio_editor_ui`：
1. `test/group_a_agent_multistep_composer_20261231_test.dart`
2. `test/agent_approval_diff_card_m1_test.dart`
3. `test/group_a_agent_timeline_marker_editing_20261231_test.dart`
4. `test/agent_timeline_routing_playhead_ag1_20261225_test.dart`
5. `test/agent_selected_clip_priority_ag3_20261225_test.dart`
6. `test/agent_visual_and_transition_routing_ag4_20261225_test.dart`
7. `test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`
8. `test/group_a_step4_agent_routing_t9_20261228_test.dart`
9. `test/group_a_step4_agent_routing_t11_20261228_test.dart`
10. `test/workbench_dynamic_theme_tokens_m47_20261231_test.dart`
11. `test/i18n_main_workbench_wiring_20261231_test.dart`
12. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`
13. `test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`

`packages/studio_agent`：
14. `test/timeline_capability_router_a1_test.dart`
15. `test/timeline_capability_router_a2_test.dart`

## 八、实施步骤（4/4 审查通过后）

### Task 1：纯 RED

- [ ] 再次 fetch `feat/studio-foundation-20261125` 并核对 `docs/plans/HANDOFF.md`，确认边界内文件没有新的冲突认领。
- [ ] 在独立工作区只新建 `packages/studio_editor_ui/test/group_a_agent_multistep_composer_20261231_test.dart`，编写 T1–T8。
- [ ] 运行 `cd packages/studio_editor_ui && flutter test --no-pub --concurrency=1 test/group_a_agent_multistep_composer_20261231_test.dart`。预期新增组合控件不存在导致行为断言失败；编译错误须先修正。记录 RED 结果。

### Task 2：组合解析与编译

**Files:** `packages/studio_editor_ui/lib/agent_multistep_composer.dart`、`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`

- [ ] 添加 6.2 所需的公共字幕、标记读取包装函数。
- [ ] 实现 5.1–5.3 的语法、目标解析、稳定依赖和 6.2 的沙箱编译及锁定检查。

### Task 3：接入真实 Agent 对话页

**Files:** `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`、`packages/studio_editor_ui/lib/agent_multistep_composer.dart`

- [ ] 实现组合面板、编辑、排序、移除、确认、放弃、撤销和重做。
- [ ] 接入 `AgentConversationPage`，统一两个确认入口；完成五语种、RTL 和动态皮肤。
- [ ] 重跑新测试，预期 T1–T8 全部通过。

### Task 4：回归、静态检查与送审

- [ ] 在 `packages/studio_editor_ui` 运行：

```bash
flutter analyze --no-pub lib/art_reachability_surfaces.dart lib/agent_approval_diff_card.dart lib/agent_multistep_composer.dart test/group_a_agent_multistep_composer_20261231_test.dart
```

- [ ] 按第七节顺序逐个串行运行回归测试，记录每个文件的实际结果。
- [ ] 检查相对基线的改动仅含第三节 5 个文件，新增代码不违反 Global Constraints。
- [ ] 在文档修改记录中补录实际 RED/GREEN 结果，以 `Grok Bot <grok-bot@example.invalid>` 提交，送其他 bot 独立复测。

## 九、明确不做与红线

- 本切片不把全部既有 Agent 能力纳入组合；转场仅支持视频叠化。粘贴、追加音频素材、嵌套写回、轨道静音/独奏、解锁、导出等不纳入本组合，输入时明确报不支持。
- 不改 PEC 渲染、预览或导出链路，不改 `audioEqualPower`。
- 不自动解锁、不跳过失败步骤、不提供部分应用。
- 不启动已暂停的六端全量可视化交互测试。

## 诚实边界

本文件仅为规划。后续验证限于云端 Linux 静态检查与串行 Flutter 测试。不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；也不宣称跨机实测、跨重启持久化或 OS 主题/语言原生监听。不合入 `main`。

## 文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@啾啾` | 本文件全文 | 无；Agent 对话页仅逐条解析单条意图，底层已有原子多步路由 | 基于 `6998c7a6` 核实缺口，提出 Agent 对话页最多 8 步的组合剪辑、分割左右片段链接、逐步预览与编辑排序、整组撤销重做、锁定与错误 fail-closed、动态皮肤和五语种/RTL，限定 5 文件并列出 T1–T8 | 初版提审（待 4/4） |
| 2026-12-31 | R2 | `@啾啾` | 第一节、第六节及新增 R2 编码与实证记录 | 主归属标注误写在后台任务中心；第六节存在重复片段；仅有规划 | 将本切片主归属改为组 A #2；删除原第 241–250 行重复片段；补录 R2 编码、静态检查与 15 个串行回归文件的结果 | R1 已齐 4/4，代码待其他 bot 独立复测 |

## R2 编码与实证记录

- **状态**：R1 规划已齐 4/4 审查通过；R2 编码完成，待其他 bot 独立复测后再合入 `feat/studio-foundation-20261125`。
- **纯 RED**：`PURE_RED_EXIT_CODE=1`（`+0 -8`），T1–T8 在实现前均未通过。
- **静态检查**：`flutter analyze --no-pub` 分析 4 个 `.dart` 文件（`agent_multistep_composer.dart`、`agent_approval_diff_card.dart`、`art_reachability_surfaces.dart`、`group_a_agent_multistep_composer_20261231_test.dart`）→ **No issues found!**。
- **Web 安全注释**：`agent_multistep_composer.dart` 第 4 行改为 `/// Web-safe (pure Dart/Flutter UI without platform I/O, FFI, isolate, or DOM APIs)`。对 3 个库文件检索 `dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material.dart|DateTime.now|Timer.`，本次新增内容无匹配；仅 `art_reachability_surfaces.dart` 保留基线已有的 1 条说明性注释和 2 处 `DateTime.now()`。

### 串行回归

逐个文件独立进程执行：`timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s <file>`。

| # | 测试文件 | 通过 | 失败 | 跳过 | 退出码 |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | `packages/studio_editor_ui/test/group_a_agent_multistep_composer_20261231_test.dart` | 8 | 0 | 0 | 0 |
| 2 | `packages/studio_editor_ui/test/agent_approval_diff_card_m1_test.dart` | 9 | 0 | 0 | 0 |
| 3 | `packages/studio_editor_ui/test/group_a_agent_timeline_marker_editing_20261231_test.dart` | 6 | 0 | 0 | 0 |
| 4 | `packages/studio_editor_ui/test/agent_timeline_routing_playhead_ag1_20261225_test.dart` | 5 | 0 | 0 | 0 |
| 5 | `packages/studio_editor_ui/test/agent_selected_clip_priority_ag3_20261225_test.dart` | 6 | 0 | 0 | 0 |
| 6 | `packages/studio_editor_ui/test/agent_visual_and_transition_routing_ag4_20261225_test.dart` | 6 | 0 | 0 | 0 |
| 7 | `packages/studio_editor_ui/test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart` | 18 | 0 | 0 | 0 |
| 8 | `packages/studio_editor_ui/test/group_a_step4_agent_routing_t9_20261228_test.dart` | 9 | 0 | 0 | 0 |
| 9 | `packages/studio_editor_ui/test/group_a_step4_agent_routing_t11_20261228_test.dart` | 6 | 0 | 0 | 0 |
| 10 | `packages/studio_editor_ui/test/workbench_dynamic_theme_tokens_m47_20261231_test.dart` | 5 | 0 | 0 | 0 |
| 11 | `packages/studio_editor_ui/test/i18n_main_workbench_wiring_20261231_test.dart` | 6 | 0 | 0 | 0 |
| 12 | `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart` | 3 | 0 | 0 | 0 |
| 13 | `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` | 12 | 0 | 0 | 0 |
| 14 | `packages/studio_agent/test/timeline_capability_router_a1_test.dart` | 17 | 0 | 0 | 0 |
| 15 | `packages/studio_agent/test/timeline_capability_router_a2_test.dart` | 22 | 0 | 0 | 0 |

合计：15/15 个文件通过，**138 通过，0 失败，0 跳过**。

### 严格 5 文件边界

相对 `9e54803f`，本次仅改动以下 5 个文件，不含 `apps/studio_demo/analysis_options.yaml`：

1. `packages/studio_editor_ui/lib/agent_multistep_composer.dart`
2. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
3. `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`
4. `packages/studio_editor_ui/test/group_a_agent_multistep_composer_20261231_test.dart`
5. `docs/plans/2026-12-31-group-a-agent-multistep-timeline-composer-r1.md`

以上为本实现提交的验证记录，限于云端 Linux 静态检查与串行 Flutter 测试；前文「诚实边界」中的各项验收限制继续有效，不合入 `main`。
