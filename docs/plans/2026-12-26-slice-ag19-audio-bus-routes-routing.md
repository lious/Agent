# Slice AG19 规划 R1：Agent 对话框接入音频母线路由（timeline.audio.setBusRoutes）

> **For agentic workers:** REQUIRED SUB-SKILL: 编码阶段使用 superpowers:test-driven-development 与 superpowers:verification-before-completion；齐 4/4 审查通过前不得编码。
>
> **日期**：2026-12-26
> **负责助手**：啾啾
> **工作区 / 分支 / 基线**：`/workspace/studio-jiujiu-ag19-audio-bus-routes-20261226` · `jiujiu/ag19-audio-bus-routes-20261226` · 基线 `95a11772`（`origin push=DISABLED`）
> **当前状态**：**规划 R1 已齐 4/4（字幕导出、音频、跨端、美术设计）审查通过；代码已按纯 RED → GREEN 实现，待 4/4 独立只读复测；未推送、未合入**
> **诚实口径**：仅云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试。不宣称物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false` 不变）、I-023 关闭、默认导出启用 limiter、V-024 / I-060 门禁翻转、直接 RTC 可用或任意 ASS 无损往返。零字幕烧录进 MP4 / 预览。零 `syncLock` 改动。不改 `schemas/project.schema.json`，不改 SQLite `user_version=9`。不下载大模型权重。

---

## 0. 全局路线图对齐（组 A / 组 B 双总清单都保留）

### 组 A（2026-12-18 五项）
1. **Undo/Redo**：母线路由走既有 `SetAudioBusRoutes`，确认后 1 步撤销、1 步重做；不改编辑器命令逆操作矩阵。Undo/Redo 面板会话仍按既有规划推进，本切片不标完成。
2. **Agent 时间线路由**：本切片接入 AG17 之后仍未接入的已注册能力 `timeline.audio.setBusRoutes`。接入后剩余未接入能力由 13 个降为 12 个（见 §1.4），第 2 项不标完成。
3. **跨端工程互通与归档**：100% Web-safe，零新增 import，不改 `schemas/project.schema.json` 或 SQLite `user_version=9`。
4. **后台任务中心**：本切片不涉及。
5. **全量测试**：新增 AG19 T1–T8，并串行回归全部 `test/agent_*_test.dart`。六端各 ≥10000 条可视化交互用例仍等其他功能与界面工作完成后再写。

### 组 B（其余四项）
6. **时间线预览与导出一致（PEC）**：`previewExportConsistent=false` 不变；本切片只改音频轨到母线的映射与母线表，不改预览或导出渲染。
7. **美术设计与商业化 UI 工作台**：不改面板视觉；审批仍走既有内联 Diff 卡，零弹窗。
8. **音频 / 字幕 / 跨端三条专项线收口**：只在 Agent 路由层接入已有 `SetAudioBusRoutes`，不改音频 underrun、字幕导出格式或跨端协议；不打开 syncLock；视频 / 字幕轨静音与独奏仍保持既有豁免。
9. **六端全量可视化交互测试**：本切片不宣称六端完成。

---

## 1. 现状核对（基线 `95a11772`）

### 1.1 文档层 `SetAudioBusRoutes`

`packages/studio_document/lib/audio_routes.dart`（`part of 'edit_algebra.dart'`，95 行）：

- 第 6–36 行 `final class SetAudioBusRoutes extends EditOperation`，构造签名：
  `SetAudioBusRoutes({required List<Map<String, dynamic>> buses, required this.masterId, Map<String, String> trackBusIds = const {}})`。
  - `masterId` 为空 → `AUDIO_MASTER_INVALID`（第 17 行）。
  - 构造时用 `AudioBusGraph` 校验整张母线表（第 19–22 行）。
  - 任一母线 `effectIds` 非空 → `AUDIO_EFFECT_NOT_IMPLEMENTED`（第 24 行）。
  - `toJson` 的 `kind` 为 `setAudioBusRoutes`（第 31–35 行）。
- 第 38–95 行 `_setAudioBusRoutes`：
  - `sequences.length != 1` 或 `sequences[0]['masterBusId'] != operation.masterId` → `AUDIO_MASTER_INVALID`（第 50–52 行）。
  - 对 `trackBusIds` 每一项（第 55–73 行）：轨道不存在 → `TRACK_NOT_FOUND`；`kind != 'audio'` → `FEATURE_NOT_IMPLEMENTED`；`locked == true` 且 `busId != 目标` → `FIELD_LOCKED`（第 65 行）（锁定但目标等于当前 `busId` 不报错）；目标母线不在图中 → `AUDIO_BUS_MISSING`；目标母线沿 `outputBusId` 走不到 master → `AUDIO_BUS_UNROUTED`。
  - `buses` 是**整张母线表的替换**；`trackBusIds` 只改列出的轨道，未列出的轨道保留原 `busId`（第 78–84 行）。
  - 母线表与轨道都没变 → 返回原文档（no-op，第 86 行）。
  - 有变化时写回 `audioBuses` 与轨道 `busId`，并递增序列 `version`（第 87–92 行），最后 `requireLocalEditingWritable`（第 93 行）。
- 环：`AudioBusGraph`（`packages/studio_document/lib/audio_bus.dart` 第 67 行起）在构造时检测环 → `AUDIO_ROUTE_CYCLE`（第 93 行）；母线数 > 64 → `AUDIO_GRAPH_RESOURCE_LIMIT`；重复 id → `DUPLICATE_ID`；master 不存在或 master 的 `output` 非空 → `AUDIO_MASTER_INVALID`；`inputBusIds` 与 `outputBusId` 不互相对应 → `AUDIO_ROUTE_MISMATCH`。
- 调度：`edit_algebra.dart` 第 2693–2694 行把 `SetAudioBusRoutes` 直接交给 `_setAudioBusRoutes`；第 2670 行把它排除在持久音频编辑包装之外。锁定语义以 `audio_routes.dart` 第 65 行的 `FIELD_LOCKED` 为准。
- 既有文档测试 `packages/studio_document/test/audio/automation/i009_official_mix_semantics_test.dart` 第 233 行起：子母线 id 使用 `music` / `voice`，master 为 `bus-master`，master 的 `inputBusIds` 为 `['music', 'voice']`；环被整组拒绝；锁定音频轨改路由得到 `FIELD_LOCKED` 且文档不变。
- 轨道 `busId` 在 schema 中可为 `null`（`schemas/project.schema.json` 第 1076–1082 行）。本切片不改 schema。
- 母线 JSON 字段（AG1 测试夹具）：`id`、`name`、`inputBusIds`、`gainDb`、`pan`、`effectIds`、`muted`、`solo`、`outputBusId`。

### 1.2 Agent 能力 `timeline.audio.setBusRoutes`

`packages/studio_agent/lib/timeline_a3_capabilities.dart` 第 1271–1308 行：

- `capabilityId: 'timeline.audio.setBusRoutes'`，标题「设置音频母线路由图」，`sideEffect: reversibleEdit`，`editOperationKinds: ['setAudioBusRoutes']`，`supportStatus: routed`。
- 参数：`masterId`（必填）、`buses`（必填，至少 1 项）、`trackBusIds`（可选）。
- 编译为 `SetAudioBusRoutes(masterId:, buses:, trackBusIds:)`。

结论：能力已注册，但 Agent 对话框目前没有任何分支生成它。此前 AG7–AG17 规划把它列为「需要完整母线拓扑」而暂缓。本切片的做法是：完整拓扑直接从当前文档的 `audioBuses` 读出，只改一条音频轨的目标母线，必要时追加一条明确要求新建的标准子母线。这不是冻结项解除，而是补上了此前缺少的拓扑来源。

### 1.3 审批卡现有路由顺序

`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（5646 行），`buildAgentTimelinePlanFromIntent` 从第 902 行开始。与本切片相关的顺序：

| 行 | 分支 | 与母线路由说法的关系 |
| --- | --- | --- |
| 1161 | G0 字幕轨守卫 | 只在含「字幕轨」时触发 |
| 1225 | AG7 H6 画布背景色 | 只在含背景色词时触发 |
| **1287** | **U1 (AG18) 字幕样式启用 / 停用** | 只在字幕样式语境触发 |
| 1299 | S1 (AG16) | 字幕样式 |
| 1314 | R1 (AG15) | 字幕样式 / 动效 |
| 1327 | 1. 字幕 | 含「字幕」即新建字幕，所以含字幕的母线说法必须在此之前处理或拒绝 |
| 1893 | G2 轨道新增 / 删除 / 锁定 | 「新建音乐总线并把音频轨路由过去」含「新建」和「轨」，若在 G2 之后会被当成新增音频轨 |
| 2292 | 6. 删除 | 含「删除」的说法 |
| 2382 | G3 主总线 | `主总线`、`lower.contains('master')` 都会进入；没有音量 / 静音 / 声像 / 独奏参数时 `args.isEmpty` → unrecognized。所以「路由到主总线」「route to master」若在 G3 之后会被吞掉 |
| 2472 | G4 音频轨静音 / 独奏 | 静音 / 独奏说法 |
| 2505 | 7. 音频增益 | 条件含 `lower.contains('audio')`，英文「route audio track …」若在其后会被当成片段增益 |

因此 AG19 必须放在 G0 之后的早期位置，并且一定在 1. 字幕、G2、G3、G4 和 7. 增益之前。选定位置：**紧接 `// U1 (AG18). Caption style enable / disable toggle, before S1 (AG16).`（第 1287 行）之前**。该位置在 G0、H6 之后，U1、S1、R1、1. 字幕及之后所有分支之前，插入点唯一。

### 1.4 既有 Agent 测试对母线说法的断言

`rg` 全部 `packages/studio_editor_ui/test/agent_*_test.dart`（共 20 个文件）：

- 唯一含「总线」的提示词是 AG6 `agent_track_master_wipe_routing_ag6_20261225_test.dart:445` 的 `'主总线声像偏左 50%'`，断言 `timeline.audio.setMaster`。
- 其余 `bus` 命中都是夹具字段（`busId`、`masterBusId`、`audioBuses`、`inputBusIds`）。
- 音频相关既有提示词：「降低音频增益 -3dB」「新增音频轨」「锁定音频轨 1」「音频轨静音」「取消音频轨独奏」「mute audio track」「主音量设为 -6dB」「提取音频」「链接视频和音频」。

兼容要求：AG19 的触发条件必须同时要求「母线语境词」和「路由动词」，上述提示词都不含路由动词，因此全部返回 `null`，既有断言不变。特别是「主总线声像偏左 50%」不含路由动词，交回 G3。

**AG18 之后仍剩余（13）**，沿用 AG17 §1.4 口径（AG18 只接管 `timeline.caption.setStyle` 的开关说法，不减少数量）：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`。
- 效果（1）：`timeline.effect.setFileLut`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（1）：`timeline.caption.explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（1）：`timeline.nest.commitWriteback`。

**AG19 覆盖项（1）**：`timeline.audio.setBusRoutes`。

**AG19 之后仍剩余（12）**：13 − 1 = 12。`explicitSourceCrop` 保持既有关闭口径；豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 结论 |
| --- | --- |
| **A. 在 U1（AG18）之前新增 V1 分支；拓扑从当前文档 `audioBuses` 复制，只改一条音频轨的 `trackBusIds`；明确要求新建时才追加标准子母线** | **选用**。不需要用户提供完整拓扑；保留其他轨道与既有母线；位置在所有会吞掉母线说法的分支之前；零新增 import。 |
| B. 要求原话给出完整母线表 | 不选。自然语言无法可靠给出整张拓扑，此前暂缓的原因正是这个。 |
| C. 放在 G3 主总线之前、G2 之后 | 不选。「新建…总线」含「新建」和「轨」，会被 G2 当成新增音频轨。 |
| D. 顺手接入 `timeline.audio.appendAsset` | 不选。仍需要 asset / blob / rights 载荷，暂缓理由仍成立，不是冻结。 |

---

## 3. 路由设计与剪映（CapCut）/ Adobe 交互对齐

剪映专业版与 Adobe Audition / Premiere 的习惯：在混音或轨道设置里，把某条音频轨的输出指定到一条子混音母线（人声、音乐、音效、对白）或直接到主输出；子母线再汇入主输出。改一条轨的输出不会改动其他轨，也不会改动母线上的音量、声像、静音。Agent 对齐这一行为：

- 一次只改**一条**音频轨的输出母线。
- 其他轨道的 `busId` 不变（`trackBusIds` 只放目标轨）。
- 既有母线的全部字段原样保留，顺序不变。
- 结果进入既有内联 Diff 审批卡（`dryRun`），确认后应用，成功后 1 步 Undo / Redo，失败在卡片内联显示，零弹窗。

### 3.1 插入位置

新增 **V1（AG19）**，注释 `// V1 (AG19). Audio track to bus routing via timeline.audio.setBusRoutes, before U1 (AG18).`，插在第 1287 行 `// U1 (AG18)` 之前。调用形式与 U1 相同：

```dart
  // V1 (AG19). Audio track to bus routing via timeline.audio.setBusRoutes, before U1 (AG18).
  final ag19Plan = _ag19BuildAudioBusRoutePlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    tracks: tracks,
    selected: ag5ValidSelected,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag19Plan != null) return ag19Plan;

  // U1 (AG18). Caption style enable / disable toggle, before S1 (AG16).
```

辅助函数 `_ag19BuildAudioBusRoutePlan` 放在文件末尾 U1 辅助函数（第 4928 行）之前，返回 `null` 表示不接管。

### 3.2 触发条件

同时满足以下两条才考虑接管：

1. **母线语境词**：`总线`、`母线`、`bus`、`submix`。
2. **路由动词**：`路由`、`输出到`、`发送到`、`送到`、`接入`、`分配到`、`指派到`、`改接到`、`route`、`send to`、`assign to`、`output to`。

只有母线词、没有路由动词（例如「主总线声像偏左 50%」「音乐总线音量」）→ 返回 `null`。

接管之后，下列情况**返回 unrecognized（fail-closed，不向后传递）**：

- 含「字幕」/ `caption` / `subtitle`：避免落到 1. 字幕新建字幕。
- 批量词：`全部`、`所有`、`每条`、`all`、`every`。本切片不做多轨批量路由。
- 删除 / 移除母线：`删除`、`删掉`、`移除`、`delete`、`remove`。本切片不删母线。
- 同时点名两个及以上不同目标母线。

接管之后，下列**混合了其他音频意图**的说法返回 `null`，交回既有分支：`音量`、`增益`、`静音`、`独奏`、`声像`、`平衡`、`闪避`、`淡入`、`淡出`、`限幅`、`均衡`、`gain`、`volume`、`mute`、`solo`、`pan`、`duck`、`fade`、`limiter`、`eq`、`equalizer`，以及 dB 数值。

### 3.3 目标音频轨

按顺序解析，命中即停：

1. **点名**：原话包含某轨道的 `id` 或非空 `name`。命中多于 1 条 → unrecognized。命中 1 条但 `kind != 'audio'` → unrecognized（不生成会被文档层以 `FEATURE_NOT_IMPLEMENTED` 拒绝的计划）。
2. **序号**：「第 N 条音频轨」或「音频轨 N」。N 越界 → unrecognized。
3. **选中**：`ag5ValidSelected` 所在轨道去重后恰好 1 条。该轨不是音频轨 → unrecognized。多于 1 条轨道 → unrecognized。
4. **唯一音频轨**：工程中音频轨恰好 1 条，且原话含「音频轨」/ `audio track` 或没有点名其他类型轨道。
5. 其余（多条音频轨且未点名、未选中）→ unrecognized。

不复用 `ag6ResolveTrack`：它把「主轨」解析为第一条视频轨，会把「主轨」误判成视频目标。

目标轨已锁定不在路由阶段拒绝：仍生成计划，应用时由文档层按 `audio_routes.dart` 第 65 行返回 `FIELD_LOCKED`，在审批卡内联显示，文档不变。若锁定轨的目标母线等于当前 `busId`，文档层视为无变化，不报错。

### 3.4 目标母线

- **主输出**：`主总线`、`主母线`、`主输出`、`master bus`、`master`、`main bus`，或「回到主输出」「恢复默认输出」「reset to master」。目标为 `sequences[0]['masterBusId']`。
- **既有母线**：原话包含某条非 master 母线的 `id`，或其非空 `name`。命中多于 1 条 → unrecognized。
- **标准子母线**（仅当没有命中既有母线时）：

| 标准键 / 新建 id | 名称 | 识别词 |
| --- | --- | --- |
| `voice` | 人声 | 人声、语音、voice |
| `music` | 音乐 | 音乐、music |
| `sfx` | 音效 | 音效、sfx |
| `dialogue` | 对白 | 对白、dialogue |

  - 已存在 id 等于标准键，或 `name` 等于上表任一识别词的母线 → 视为既有母线，直接使用，不新建。
  - 不存在时，只有原话含明确新建词（`新建`、`创建`、`新增`、`添加`、`create`、`add`）才新建；否则 unrecognized（不存在的母线且未明确要求新建）。
  - 同时命中两个标准键 → unrecognized。
- 目标母线无法解析 → unrecognized。

### 3.5 生成参数

- `masterId` = `sequences[0]['masterBusId']`。`sequences.length != 1` 或 master 不在 `audioBuses` 中 → unrecognized。
- `buses` = 当前 `audioBuses` 的深拷贝（逐项 `Map<String, dynamic>.from`，列表字段复制），顺序不变。
- 新建标准子母线时：
  - 追加 `{'id': 标准键, 'name': 上表名称, 'inputBusIds': <String>[], 'gainDb': 0, 'pan': 0, 'effectIds': <Object?>[], 'muted': false, 'solo': false, 'outputBusId': masterId}`。
  - 把该 id 追加到 master 的 `inputBusIds`，保证 `AUDIO_ROUTE_MISMATCH` 不发生。
  - 若标准键 id 已被占用但未被 §3.4 识别为同一母线 → unrecognized，避免 `DUPLICATE_ID`。
  - 追加后母线数 > 64 → unrecognized。
- 任一母线 `effectIds` 非空 → unrecognized（构造函数会抛 `AUDIO_EFFECT_NOT_IMPLEMENTED`，不生成注定失败的计划，也不清空效果）。
- 目标母线沿 `outputBusId` 走不到 master（含中途指向不存在的母线）→ unrecognized，对应文档层 `AUDIO_BUS_UNROUTED` / `AUDIO_BUS_MISSING`。路由阶段只沿输出链向上走，不改任何既有连线，因此不会制造环。
- `trackBusIds` = `{目标轨 id: 目标母线 id}`。
- 目标轨当前 `busId` 已等于目标母线且不新建母线：仍生成计划，由文档层 no-op 处理。

返回 `ag6Step('s1-audio-bus-routes', 'timeline.audio.setBusRoutes', {'masterId': masterId, 'buses': buses, 'trackBusIds': trackBusIds})`。

### 3.6 示例

| 原话 | 结果 |
| --- | --- |
| 「把音频轨路由到音乐总线」（唯一音频轨，已有 `music`） | `setBusRoutes`，该轨 `busId = music` |
| 「route audio track 1 to the voice bus」 | 同上，目标 `voice` |
| 「把选中的音频片段所在轨输出到音效总线」 | 选中片段所在音频轨 → `sfx` |
| 「新建对白总线并把第 2 条音频轨路由过去」 | 追加 `dialogue`，master `inputBusIds` 追加 `dialogue`，第 2 条音频轨 → `dialogue` |
| 「把音频轨路由回主总线」 | 该轨 → master |
| 「把音频轨路由到音乐总线」（没有 `music`，未说新建） | unrecognized |
| 「把所有音频轨路由到音乐总线」 | unrecognized |
| 「把音频轨路由到音乐总线并静音」 | `null`，交回 G4 |
| 「主总线声像偏左 50%」 | `null`，G3 `setMaster` |

---

## 4. 文件边界（齐 4/4 后实施）

严格 3 个文件：

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（只新增 V1 调用与 `_ag19BuildAudioBusRoutePlan`）
2. `packages/studio_editor_ui/test/agent_audio_bus_routes_routing_ag19_20261226_test.dart`（新增）
3. `docs/plans/2026-12-26-slice-ag19-audio-bus-routes-routing.md`

零新增 import（`dart:convert` 等如需深拷贝，优先用逐项复制；现有 import 见第 11–18 行：`material_ui`、`studio_agent`、`studio_contracts`、`studio_document`、`professional_nle_adapter.dart`、`workbench_session.dart`、`workbench_editing_bay_theme.dart`）。100% Web-safe。不改 `audio_routes.dart`、`timeline_a3_capabilities.dart`、schema、既有测试文件。

与在途切片零文件冲突：X30（`cross_device_dispatch_diagnostics_dock.dart` 及其测试）、M36（`model_pack_manager.dart` 及其测试）、A25（`inspector_audio_gain_keyframe_controls.dart` 及其测试）、C27（字幕线，尚未提交规划，预期不触及 Agent 审批卡）。若 C27 或其他在途切片改到 `agent_approval_diff_card.dart`，合入前重新核对插入位置。

---

## 5. 纯 RED → GREEN 验收矩阵

先只提交新测试并确认失败（RED），再实现（GREEN）。

- **T1 既有子母线**：工程含 master、`music`、`voice`，唯一音频轨在 master。「把音频轨路由到音乐总线」→ `timeline.audio.setBusRoutes`，应用后该轨 `busId == 'music'`，`audioBuses` 与应用前逐项相同；Undo 回到 master，Redo 再到 `music`。
- **T2 回到主输出与保留其他轨**：「把第 1 条音频轨路由回主总线」把已在 `music` 的轨改回 master；另一条音频轨原有 `busId` 不变；既有母线的 `gainDb`、`pan`、`muted`、`solo` 不变。
- **T3 明确新建标准子母线**：只有 master 时，「新建对白总线并把音频轨路由过去」→ `audioBuses` 追加 `dialogue`（`outputBusId == masterId`），master `inputBusIds` 含 `dialogue`，该轨 `busId == 'dialogue'`；「把音频轨路由到对白总线」（未说新建）→ unrecognized，文档不变。
- **T4 目标歧义**：两条音频轨且未点名、未选中 → unrecognized；点名视频轨或字幕轨 → unrecognized；选中片段位于视频轨 → unrecognized。
- **T5 锁定与不可达**：锁定音频轨改到另一母线，应用后内联 `FIELD_LOCKED`，文档不变；目标母线存在但输出链到不了 master → unrecognized。
- **T6 批量、混合与既有说法**：「把所有音频轨路由到音乐总线」→ unrecognized；「把音频轨路由到音乐总线并静音」不被 V1 接管；「主总线声像偏左 50%」仍为 `timeline.audio.setMaster`；「音频轨静音」「降低音频增益 -3dB」「新增音频轨」保持既有能力。
- **T7 选中与英文，产品入口**：选中音频片段后「route selected audio track to the voice bus」→ `voice`；从产品 Agent 入口发送「把音频轨路由到音乐总线」，出现内联审批卡，确认前文档不变，零弹窗。
- **T8 静态红线与顺序守卫**：`agent_approval_diff_card.dart` 无新增 import，无 `dart:io`、`dart:ffi`、`dart:html`；`// V1 (AG19)` 位于 `// U1 (AG18)` 之前；`syncLock` 相关代码未改。

串行回归（在 `packages/studio_editor_ui` 下）：

```bash
flutter analyze --no-pub
flutter test --no-pub test/agent_audio_bus_routes_routing_ag19_20261226_test.dart
for f in test/agent_*_test.dart; do flutter test --no-pub "$f" || break; done
```

若回归中出现既有测试断言与本切片冲突，先核对是否为本切片误接管；确需同步修改既有断言时，在本文档修改记录中写明原因，不静默改测试。

---

## 6. 文档修改记录

| 轮次 / 日期 | 修改摘要 |
| --- | --- |
| R1 / 2026-12-26 | 基于主线 `95a11772` 撰写 AG19 规划 R1：接入已注册能力 `timeline.audio.setBusRoutes`，拓扑取自当前文档 `audioBuses`，一次只改一条音频轨，明确新建时才追加标准子母线 `voice` / `music` / `sfx` / `dialogue`；插入点定在 `// U1 (AG18)` 之前，避开 G2 新增轨道、G3 主总线、G4 静音独奏与片段增益；锁定沿用文档层 `FIELD_LOCKED`；保留组 A/B 双总清单；剩余未接入能力 13 → 12；定义严格 3 文件边界与 T1–T8。待 4/4 审查。 |
| 编码 / 2026-12-26 | 规划 R1 `0b4a1018` 齐 4/4 后按 TDD 编码。先只新增 `test/agent_audio_bus_routes_routing_ag19_20261226_test.dart`（T1–T8，共 21 条），纯 RED：`AG19_PURE_RED_EXIT_CODE=1`（+8 −13；通过的 8 条是既有说法保持原能力的守卫用例）。再在 `lib/agent_approval_diff_card.dart` 紧接 `// U1 (AG18)` 之前插入 `// V1 (AG19)` 调用，并在 U1 辅助函数之前新增 `_ag19BuildAudioBusRoutePlan` 及 `_ag19DeepCopy` / `_ag19ReachesMaster` / `_ag19Word` / `_ag19StandardBuses`，只新增 288 行、零删除、零新增 import。GREEN：`flutter analyze --no-pub` 两个 Dart 文件 `No issues found!`；AG19 `+21 All tests passed!`；串行 21 个 `test/agent_*_test.dart` 全部 exit 0，合计 191 通过、0 失败。既有测试文件零修改。偏差 1：T5「目标母线存在但输出链到不了 master」无法构造合法文档——非 master 母线 `outputBusId` 为 null 时 `ProjectDocument.fromJson` 抛 `AUDIO_MASTER_INVALID`，指向不存在母线时抛 `REF_NOT_FOUND`；因此该用例改为断言这两种非法拓扑都无法载入，并静态断言 AG19 辅助函数包含 `_ag19ReachesMaster(` 守卫（§3.5 守卫本身已实现）。偏差 2：T8 原草稿断言文件含 `syncLock`，但基线 `95a11772` 的该文件本就不含 `syncLock`，改为断言 AG19 辅助函数段不含 `syncLock`。剩余未接入已注册能力 13 → 12，Agent 时间线路由不标完成；组 A / 组 B 双总清单保留。 |
