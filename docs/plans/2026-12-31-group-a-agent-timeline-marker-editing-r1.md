# 组 A #2：Agent 时间线标记编辑（删除、重命名、移动、改色与区间标记）规划 R1

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task **only after 4/4 peer review approval**. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@啾啾`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `f02ecb58`
- **独立工作区**：`/workspace/studio-jiujiu-next-20261231-1609`
- **独立分支**：`jiujiu/agent-timeline-marker-editing-20261231`（`origin push=DISABLED`）
- **状态**：R2 已齐 4/4 审查同意（`@美术设计`、`@字幕导出`、`@跨端`、`@音频`），已无冲突 rebase 至 `origin/feat/studio-foundation-20261125` @ `c16afdac`，完成纯 RED → GREEN 编码与云端 Linux 串行复测，待 4/4 独立只读代码复测后合入。
- **流程依据**：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试），规划设计阶段使用 Superpowers `brainstorming` 与 `writing-plans`。本提交只新增本文件，零 `.dart` 改动。
- **分工**：另一 bot 账号（`lious` / `42fd44b3`）负责组 B #1 PEC。本切片不改 PEC 文件。也不改已认领的可视化编辑历史面板文件（`undo_history_panel.dart`、`workbench_session.dart`、`desktop_workbench_shell.dart`），以及在途 M44 / C35 / A33 文件。

**Goal:** 让 Agent 对话能删除、重命名、移动、改色时间线标记，并能添加区间标记；同时修正「添加标记」在重写整表时丢掉已有标记的 `colorRGBA` 和片段局部锚点 `anchor` 的问题。「删除标记」不再被当成新增。

**Architecture:** 继续复用已路由的 `timeline.marker.set`（编译为一次 `SetMarkers`，整表替换）。对话解析在 `buildAgentTimelinePlanFromIntent` 的既有标记分支内先区分编辑意图，再生成保留全部字段的完整标记列表。`timeline.marker.set` 的参数对象补上文档里已有的嵌套 `anchor`，使按文档形状回传的标记不会在 schema 校验时被拒绝，也不会被编译器默认成绝对锚点。审批差异卡沿用路由已经算出的 `TimelineEntityDiff.before` / `after`，对 `entityType == 'marker'` 显示变更前后。应用仍走 `WorkbenchTimelineEditPort.commit` → `applyDocumentEditOperation` → 一次 `_publish`。

**Tech Stack:** Flutter / Dart。`studio_agent` 与 `studio_editor_ui` 保持 Web-safe。

## 双总清单（完整保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试继续暂停。本切片不编写、不执行这两套用例，也不把它们写成已完成。

## Global Constraints

- 只改下列 4 个文件。不新增能力 id，不改 `SetMarkers`、`TimelineMarker`、schema、快捷键 `toggleMarker`。
- `studio_editor_ui` 与 `studio_agent` 不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`。
- 不新增 `showDialog`、`AlertDialog`、`SimpleDialog`、`showModalBottomSheet`。失败和差异都留在既有页内审批卡。
- 标记标签只作为工程元数据，不烧录进预览或导出。`TimelineMarker` 文档注释已写明这一点。
- 不改既有 `workbench-undo` / `workbench-redo`，不改面板编辑会话语义。面板会话进行中，`WorkbenchTimelineEditPort.commit` 与 `undo` 继续抛 `PANEL_SESSION_ACTIVE`。
- 不合入 `main`，不 force-push。
- 验证口径只限云端 Linux 静态检查与串行 Flutter 测试。不宣称真机、付费接口、商店发行、六端全量、PEC 达成。

## 1. 现状与根因（对照 `f02ecb58`）

### 1.1 对话把所有含「标记」的句子都当成新增

`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:3506-3540`：

```dart
// 2. Marker intent -> timeline.marker.set (preserves existing markers).
if (trimmed.contains('标记') || trimmed.contains('打点') || lower.contains('marker')) {
  final existing = <Map<String, Object?>>[
    for (final raw in (json['markers'] as List? ?? const []).cast<Map>())
      {
        if (raw['id'] != null) 'id': raw['id'],
        if (raw['sequenceId'] != null) 'sequenceId': raw['sequenceId'],
        'label': raw['label'] ?? '标记',
        'time': raw['time'] ?? Q.of(0).toJson(),
        if (raw['duration'] != null) 'duration': raw['duration'],
        if (raw['ripple'] != null) 'ripple': raw['ripple'],
      },
  ];
  final markerLabel = _extractPayloadAfterColon(trimmed) ?? trimmed;
  existing.add({
    'id': 'agent-marker-$sequence',
    'sequenceId': ?seqId,
    'label': markerLabel,
    'time': anchor.toJson(),
    'duration': Q.of(0).toJson(),
  });
  return TimelineEditPlan(
    planId: planId,
    expectedRevision: rev,
    mode: TimelinePlanMode.dryRun,
    label: trimmed,
    steps: [
      TimelinePlanStep(
        stepId: 's1-marker',
        capabilityId: 'timeline.marker.set',
        args: {'markers': existing},
      ),
    ],
  );
}
```

因此「删除标记」「重命名标记」「移动标记」只要含「标记」「打点」或 `marker`，都会再追加一条新标记。新标记的 `label` 是冒号后的文本；没有冒号时是整句，例如标签变成「删除标记」。

该分支位于转场分支之后、划像分支之前。更早的分支若已经接管，不会落到这里。本切片只改这个标记分支内部，不调整它与前后分支的先后。

既有测试锁定的是新增语义，必须保持：

- `添加标记` → `timeline.marker.set`（AG1、AG8、AG9、AG10、AG12）
- `添加标记 裁剪`、`添加标记 蒙版`、`添加标记 复合片段`、`添加标记 字幕样式`、`添加标记 曲线变速` 仍是 `timeline.marker.set`
- `时钟标记`、`亮度标记` 仍是 `timeline.marker.set`（`agent_remaining_wipe_routing_ag10_20261225_test.dart:903-904`）
- `在播放头添加标记：高潮` 仍是 `timeline.marker.set`

所以编辑意图必须同时出现标记词和明确的编辑动词。单独的「时钟标记」不能被改判。

### 1.2 重写整表时丢掉颜色和锚点

文档中的标记 JSON 由 `TimelineMarker.toJson()`（`packages/studio_document/lib/marker.dart:112-121`）写出：

- `id`、`sequenceId`、`label`
- `colorRGBA`：长度为 4、分量在 0..1
- `anchor`: `{'kind': anchorKind, 'clipId': anchorClipId}`，`kind` 为 `absolute` 或 `clipLocal`
- `time`、`duration`、`ripple`

`duration` 缺省为 `Q.of(0)`。`duration == 0` 是点标记；`duration > 0` 是区间标记。编辑器已有 `marker-duration`，说明文字为「Marker duration (milliseconds, 0 is a point)」（`studio_editor_ui.dart:2395`、`:2560`）。

对话复制已有标记时只保留 `id`、`sequenceId`、`label`、`time`、`duration`、`ripple`，丢掉 `colorRGBA` 和 `anchor`。

`timeline.marker.set` 编译器（`packages/studio_agent/lib/timeline_a2_capabilities.dart:783-811`）在缺省时：

- `colorRGBA` 缺省为 `[1, 0.8, 0.2, 1]`
- `anchorKind` 缺省为 `absolute`
- `anchorClipId` 只读扁平字段 `anchorClipId`，不读嵌套 `anchor`

参数 schema（同文件 `:756-781`）允许的字段是 `id`、`sequenceId`、`label`、`time`、`duration`、`ripple`、`anchorKind`、`anchorClipId`、`colorRGBA`。对象默认 `additionalProperties: false`（`timeline_route_types.dart:83`、`:100`）。因此即使对话把文档里的嵌套 `anchor` 原样放进参数，路由也会以 `Unknown field anchor` 拒绝。要保留片段局部锚点，对话必须改写成扁平的 `anchorKind` / `anchorClipId`；若希望文档形状也能通过，schema 需要接受嵌套 `anchor`。

结果：用户只是「添加标记」，已有标记的自定义颜色会回到默认色，`clipLocal` 锚点会变成 `absolute`。之后宿主片段移动时，这些标记不再跟随。

### 1.3 文档写入与撤销

- `SetMarkers` 由 `applyEdit` 分派到 `_setMarkers`（`edit_algebra.dart:2808-2809`、`:3663-3693`）。它用操作里的完整列表替换 `d['markers']`，并调用 `syncSequenceMarkerIds`。内容不变时返回原文档，不升版本。
- `sequenceId` 不等于当前序列时抛 `PARENT_MISMATCH`。
- `MarkerStore` 拒绝重复 id（`DUPLICATE_ID`）和超过 10000 条（`MARKER_RESOURCE_LIMIT`）。
- `WorkbenchTimelineEditPort.commit`（`agent_approval_diff_card.dart:1736` 起）在面板会话中拒绝，版本不符时拒绝，然后调用 `session.professional.applyDocumentEditOperation`。
- `_runInspectorEdit`（`professional_nle_adapter.dart:3022-3049`）在文档有变化时调用一次 `_publish`，状态文案带「可撤销」。一次 `SetMarkers` 因此只登记一步撤销。
- 审批卡已有 `Key('agent-diff-undo')`，文案「一步撤销」（`:1044-1054`），走 `WorkbenchTimelineEditPort.undo` → `session.undo()`。

### 1.4 差异数据已有前后值，界面没有画出来

`computeTimelineDiff` 把标记收成 `type: 'marker'` 的实体（`timeline_capability_router.dart:883-891`），修改项带 `before` 与 `after`（`TimelineEntityDiff`，`timeline_route_types.dart:697-710`）。

`_buildDiffSection`（`agent_approval_diff_card.dart:1356` 起）只显示「+新增 / ~修改 / -移除」、`entityType`、`entityId` 和可选 `trackId`，没有渲染 `before` / `after`。删除会表现为移除项，改名、移动、改色会表现为修改项，但用户看不到改前改后的标签、时间、颜色和锚点。

### 1.5 已有的非 Agent 标记编辑

`studio_editor_ui.dart` 的序列标记控件已能添加、编辑所选标记的标签/时间/时长/ripple、删除所选标记（`marker-delete`）、把所选标记锚到覆盖它的片段、改回绝对锚点。这些入口不经过 Agent 对话。本切片不改这些控件，也不改 `DesktopWorkbenchSession.toggleMarker()`（`workbench_session.dart:6417-6423`，按播放头微秒切换另一份 `markers` 列表）。

能力目录里标记只有 `timeline.marker.set`。A2 测试用 `contains` 检查该 id 存在，不要求目录恰好只有这些 id。本切片不新增能力 id。

## 2. 方案

### 2.1 不采用的做法

- 新增 `timeline.marker.remove` 等能力。删除、改名、移动都可以写成一次完整的 `SetMarkers`，新增 id 会扩大目录和展示分类，超出本切片。
- 让对话继续丢字段，只在编译器里从旧文档补回。编译器拿到的是调用方给出的列表，无法区分「调用方故意改回默认色」和「调用方漏传」。补字段应发生在对话生成列表时，按 id 从当前文档复制。
- 把「取消」单独当成删除。没有标记词时不进入本分支；有标记词时，「取消」与「删除 / 移除 / 去掉 / 清除 / delete / remove」一并视为删除，避免「取消这个标记」再新增一条。

### 2.2 意图分类

仅当现有条件成立时进入：`trimmed.contains('标记') || trimmed.contains('打点') || lower.contains('marker')`。

在分支内按下面顺序判定，命中一种编辑后不再追加新标记：

| 意图 | 触发词（须已含标记词） | 行为 |
| --- | --- | --- |
| 删除 | 删除、移除、去掉、清除、取消、delete、remove | 从完整列表中去掉目标标记 |
| 重命名 | 重命名、改名、rename | 只改目标标记的 `label` |
| 移动 | 移动、移到、挪到、move | 只改目标标记的 `time` |
| 改色 | 颜色、改色、color | 只改目标标记的 `colorRGBA` |
| 改区间 | 区间、时长、duration | 只改目标标记的 `duration`；未指定时长则拒绝 |
| 新增 | 以上都不命中 | 保持现有新增，但复制已有标记时保留颜色和锚点 |

同时命中两种编辑动词时，不猜测，返回 `timeline.intent.unrecognized`，不写文档。例如「删除并重命名标记」。

「添加」「打点」且不含编辑动词时仍是新增。

### 2.3 目标标记

编辑类意图按下面顺序选一个目标：

1. 提示中出现且只出现一个当前文档标记 `id`。
2. 否则，若有冒号，取 `_extractPayloadAfterColon`（`:5127`）的文本。删除、移动、改色、改区间时，该文本若与恰好一个标记的 `label` 完全相同，选它。重命名时，冒号后是**新标签**，不用它匹配旧标签；目标改由 id 或播放头决定。
3. 否则，选播放头所在的标记：点标记要求 `time == anchor`；区间标记要求 `time <= anchor < time + duration`，零时长仍按点比较。`anchor` 是 `playhead ?? Q.of(0)`，与现有新增落点相同。
4. 零个或多个候选时，返回 `timeline.intent.unrecognized`，计划 `label` 写明「未找到唯一的目标标记」或「目标标记不唯一」。不写文档，不进撤销栈。

### 2.4 保留字段的复制

新增辅助函数，把文档标记 JSON 转成 `timeline.marker.set` 参数：

- 复制 `id`、`sequenceId`、`label`、`time`、`duration`、`ripple`、`colorRGBA`。
- 若存在 `anchor` 且为 Map：写入 `anchorKind = anchor['kind']`；当 `kind == 'clipLocal'` 且 `clipId` 为非空字符串时写入 `anchorClipId`。`absolute` 不写 `anchorClipId`，因为 `TimelineMarker` 规定绝对锚点不能带 `anchorClipId`（`marker.dart:45-47`）。
- 不把嵌套 `anchor` 放进参数。这样即使 schema 尚未放行嵌套字段，对话生成的参数也能通过校验。

新增标记仍用 `id: 'agent-marker-$sequence'`、播放头时间、`duration` 为 0，除非用户明确给出区间时长。新标记不指定颜色时，由编译器使用默认 `[1, 0.8, 0.2, 1]`。

### 2.5 各编辑的写入规则

- **删除**：输出去掉目标后的完整列表。若目标不存在，走 2.3 的拒绝。
- **重命名**：新标签取冒号后文本。没有冒号或冒号后为空则拒绝。只替换目标的 `label`，其余字段含颜色和锚点不变。
- **移动**：目标时间取提示中的一个明确时间。复用已有 `_ag8SecTimeRe`、`_ag8MsTimeRe`、`_ag8FrameTimeRe`（`:2043-2051`）。帧按当前序列帧率换成秒；读不到帧率则拒绝。出现零个或多个时间则拒绝。新时间小于 0 则拒绝。若目标是 `clipLocal`，移动后仍保留原 `anchorClipId`；若新位置不再被该宿主覆盖，文档层会按既有锚点规则拒绝，审批卡显示该错误，不在本切片改文档规则。
- **改色**：只接受下列名称，写入对应 RGBA：红 `[1, 0, 0, 1]`、橙 `[1, 0.5, 0, 1]`、黄 `[1, 0.8, 0.2, 1]`（与默认色相同）、绿 `[0, 0.7, 0.2, 1]`、蓝 `[0.2, 0.5, 1, 1]`、紫 `[0.6, 0.3, 0.9, 1]`。未识别颜色则拒绝。不解析任意十六进制，避免和标记 id 混淆。
- **改区间**：时长取提示中的一个明确时间，规则同移动。`duration == 0` 合法，表示改回点标记。
- **新增区间**：仅当新增意图同时含「区间」并给出一个时长时，把新标记的 `duration` 设为该时长。否则新增仍是点标记，保持既有测试。

所有编辑步骤仍只有一步，`capabilityId` 仍为 `timeline.marker.set`，`stepId` 仍为 `s1-marker`。

### 2.6 `timeline.marker.set` 接受文档形状的锚点

在 `timeline_a2_capabilities.dart` 的标记项 schema 中增加可选 `anchor` 对象：

- `kind`：`absolute` 或 `clipLocal`
- `clipId`：可选 id

编译器取值顺序：

1. 若提供了扁平 `anchorKind` 或 `anchorClipId`，沿用现有扁平字段。
2. 否则若提供了嵌套 `anchor`，用 `anchor.kind` 和 `anchor.clipId`。
3. 否则保持现在的默认：`absolute`，`anchorClipId` 为空。
4. 扁平字段与嵌套 `anchor` 同时出现且不一致时，抛出既有风格的参数错误，不静默选一边。实现时使用 `StudioException`，错误码 `MARKER_ANCHOR_CONFLICT`。

`colorRGBA` 的现有读取不变。

### 2.7 审批差异卡的前后对比

在 `_buildDiffSection` 中，当 `entity.entityType == 'marker'` 时，在现有「类型 + id」下一行显示摘要：

- 新增：`之后：` + 标签、时间、时长、颜色、锚点
- 移除：`之前：` + 同样字段
- 修改：`之前：` … ` → 之后：` …

字段从 `entity.before` / `entity.after` 读取。缺字段时省略该字段，不编造。时间用已有 `formatRationalTimecode`。不改其他实体类型的展示，不改 Key `agent-diff-summary`、`agent-diff-tracks`、`agent-diff-range`。

### 2.8 一次撤销

- 预演（`dryRun`）不提交，不增加撤销步数。
- 用户确认后，一次 `SetMarkers` 经 `applyDocumentEditOperation` 只 `_publish` 一次。
- 审批卡「一步撤销」调用既有 `undo`，恢复该次编辑前的完整标记表，包括颜色和锚点。
- 拒绝、目标不唯一、面板会话进行中、版本冲突：不写文档，撤销步数不变。
- 结果与编辑前完全相同（例如把标记改成原来的名字）时，`_setMarkers` 返回原文档，`_runInspectorEdit` 不发布，不增加撤销步数。

## 3. 剪映与 Adobe 交互对齐

- **先选中再改**：剪映和 Premiere 都是先定位到某个标记，再改名称、颜色或删除。本切片用标记 id、唯一标签或播放头所在标记来确定目标；不唯一就拒绝，不改旁边的标记。
- **删除不是再打一个点**：剪映在标记上再次处理删除，Premiere 的标记菜单提供删除。对话里的「删除标记」必须减少标记，不能新增。
- **播放头是默认位置**：没有点名时，以播放头所在标记为对象，对齐在播放头添加标记的现有习惯（`在播放头添加标记：高潮`）。
- **颜色和区间是标记自身属性**：改色、改时长只动目标标记，不重置其他标记。区间标记对应已有的时长字段，0 仍表示点。
- **预览后确认**：沿用页内差异卡。确认前只预演。差异里能看到标记的改前和改后。
- **一步撤销**：一次确认对应一步撤销，对齐剪映和 Premiere 把一次标记编辑当作一次可撤销操作。
- **不烧录**：标记仍只是元数据。

## 4. 严格文件边界

编码阶段只允许这 4 个文件：

1. `docs/plans/2026-12-31-group-a-agent-timeline-marker-editing-r1.md`（本规划；审查修订时更新修改记录）
2. `packages/studio_agent/lib/timeline_a2_capabilities.dart`（仅 `timeline.marker.set` 的标记项 schema 与编译器锚点读取）
3. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（仅标记分支、字段保留辅助函数、标记差异前后对比）
4. `packages/studio_editor_ui/test/group_a_agent_timeline_marker_editing_20261231_test.dart`（新增 T1–T6）

明确不改：

- `packages/studio_document/lib/marker.dart`、`edit_algebra.dart`
- `packages/studio_editor_ui/lib/workbench_session.dart`、`desktop_workbench_shell.dart`、`undo_history_panel.dart`
- `packages/studio_editor_ui/lib/studio_editor_ui.dart` 的标记控件
- `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`professional_workbench_controller.dart`、`professional_workbench_panels.dart` 及 PEC 测试
- 在途 M44 / C35 / A33 文件
- 既有 Agent 路由测试文件。若实现后这些回归失败，先停下来补规划并重新送审，不在本边界外改测试。

## 5. 平台差异

- **桌面（云端 Linux 验证）**：Agent 页内对话与审批卡使用同一解析和同一 `SetMarkers`。
- **Web**：同一 Dart 代码，不新增 `dart:io`。不宣称真实浏览器验收。
- **Android / iOS**：若进入同一 Agent 页，使用同一规则。不新增移动端专属入口，不宣称真机验收。
- **macOS / Windows**：代码共用，不宣称真机验收。

## 6. 纯 RED → GREEN 测试清单

新文件：`packages/studio_editor_ui/test/group_a_agent_timeline_marker_editing_20261231_test.dart`。

先只加测试、不改 `lib/`，运行该文件，预期失败。再改两个 lib 文件，直到通过。然后串行回归既有标记相关测试。

- **T1 删除不再新增**：文档已有播放头处标记。提示「删除标记」。计划能力为 `timeline.marker.set`，参数列表不含该标记，且标记总数减 1。应用后该标记消失。当前实现会新增，故为 RED。
- **T2 添加时保留颜色和锚点**：已有标记带非默认 `colorRGBA`，另一条为 `clipLocal` 且带 `anchorClipId`。提示「添加标记：新点」。应用后原标记的颜色和 `anchor.kind` / `anchor.clipId` 不变，并多一条新标记。
- **T3 重命名与移动**：唯一目标被重命名后，只有 `label` 变化。移动到提示中的秒数后，只有 `time` 变化，颜色和锚点不变。
- **T4 改色与区间**：改色只改目标 `colorRGBA`。设置区间时长后 `duration` 大于 0。新增「区间标记」并给出时长时，新标记带该时长；普通「添加标记」仍是 `duration` 为 0。
- **T5 差异前后对比与一次撤销**：修改标记后，差异卡出现该标记的「之前」和「之后」文本。确认应用后撤销栈只增加一步；点 `agent-diff-undo` 后标记表回到编辑前，包括颜色和锚点。
- **T6 失败关闭与既有新增**：目标不唯一、找不到目标、重命名没有新标签、无法识别的颜色，均不改文档。`添加标记`、`时钟标记`、`亮度标记` 仍生成 `timeline.marker.set` 且仍是新增。面板会话进行中时提交仍拒绝 `PANEL_SESSION_ACTIVE`。

回归（`--concurrency=1`）：

- 新测试文件
- `packages/studio_agent/test/timeline_capability_router_a2_test.dart`
- `packages/studio_editor_ui/test/agent_timeline_routing_playhead_ag1_20261225_test.dart`
- `packages/studio_editor_ui/test/agent_remaining_wipe_routing_ag10_20261225_test.dart`

并对两个 lib 文件和新测试执行 `flutter analyze --no-pub`。

## 7. 明确不做

- 不改快捷键 M / Shift+M / Alt+M，不改 `toggleMarker`。
- 不改标记侧车导入导出，不改 OTIO / FCPXML / EDL。
- 不把标记画进预览或导出。
- 不实现标记拖拽，不新增弹窗。
- 不启动六端全量可视化交互测试。
- 不接手组 B #1 PEC。

## 8. 文档修改记录

| 日期 | 版本 | 修改内容 | 原因 |
| --- | --- | --- | --- |
| 2026-12-31 | R1 | 初稿。记录「删除标记」误走新增、复制整表时丢掉 `colorRGBA` 与嵌套 `anchor`、schema 拒绝嵌套 `anchor`、差异卡未显示前后值。规定继续使用 `timeline.marker.set`，4 文件边界，T1–T6。 | 组 A #2 Agent 时间线路由的实质缺口；避免再做界面无障碍打磨。 |
| 2026-12-31 | R2 | 补充 4/4 规划审批记录（`@美术设计`、`@字幕导出`、`@跨端`、`@音频`）与纯 RED → GREEN 编码实测证据；基线无冲突对齐 `c16afdac`；严格 4 文件落地。 | 规划齐 4/4 后按工程规范完成纯 RED → GREEN 编码与本地串行验证。 |

## 9. R2 审批记录与纯 RED → GREEN 实测证据

- **规划 R1 审批（4/4）**：`@美术设计`、`@字幕导出`、`@跨端`、`@音频` 全部只读审查通过（原纯规划提交 `e82100fb`，无冲突 rebase 至 `origin/feat/studio-foundation-20261125` @ `c16afdac` 后为 `09abeb0e`）。
- **纯 RED 阶段（零 `lib/` 改动）**：
  - 仅新增 `packages/studio_editor_ui/test/group_a_agent_timeline_marker_editing_20261231_test.dart`（T1–T6）。
  - 实跑 `flutter test --no-pub --concurrency=1 test/group_a_agent_timeline_marker_editing_20261231_test.dart` → 退出码 **`1`**（`+0 -6`，T1–T6 全部按预期因缺失标记编辑/字段保留/嵌套锚点/差异前后值失败）。
- **GREEN 阶段与逐文件串行验证**：
  - `packages/studio_agent`：`flutter analyze --no-pub lib/timeline_a2_capabilities.dart` → **`No issues found!`**
  - `packages/studio_agent`：`flutter test --no-pub --concurrency=1 test/timeline_capability_router_a2_test.dart` → **`22/22 All tests passed!`**
  - `packages/studio_editor_ui`：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/group_a_agent_timeline_marker_editing_20261231_test.dart` → **`No issues found!`**
  - `packages/studio_editor_ui`：`flutter test --no-pub --concurrency=1 test/group_a_agent_timeline_marker_editing_20261231_test.dart` → **`6/6 All tests passed!`**
  - `packages/studio_editor_ui`：`flutter test --no-pub --concurrency=1 test/agent_approval_diff_card_m1_test.dart` → **`9/9 All tests passed!`**
  - `packages/studio_editor_ui`：`flutter test --no-pub --concurrency=1 test/agent_timeline_routing_playhead_ag1_20261225_test.dart` → **`5/5 All tests passed!`**
  - `packages/studio_editor_ui`：`flutter test --no-pub --concurrency=1 test/agent_remaining_wipe_routing_ag10_20261225_test.dart` → **`10/10 All tests passed!`**
  - 静态红线检查（新增 `lib/` diff 与新测试文件）：`LIB_REDLINE_CLEAN=OK`、`TEST_REDLINE_CLEAN=OK`（Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`，零 `package:flutter/material.dart`，零弹窗，零新增硬编码 `Color(0x...)`，零 `DateTime.now`，零 `Timer.`）。

## 诚实边界

R2 编码与测试口径仅限云端 Linux 静态检查与串行 Flutter 测试，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；标记标签仍仅为工程元数据，不烧录进预览或导出。
