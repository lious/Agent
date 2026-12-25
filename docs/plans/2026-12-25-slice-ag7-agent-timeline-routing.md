# Slice AG7 规划 R1：Agent 片段编组 / 留空隙提取删除 / 提取音频与音画链接 / 画布背景色自然语言路由

> **状态**：Plan R1（纯规划提交，齐 4/4 同伴审查前不编码、不写测试）。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `6649ccc1`（已含 AG6 `985f3149` 与 A15 `acc9c154`）。AG6 已合入，AG7 直接建立在主线之上，不依赖未合入的前置切片。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag7-agent-routing-20261225` / `jiujiu/ag7-agent-timeline-routing-20261225` · `origin` = `https://github.com/lious/Agent.git` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG7 的每一条写入都经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并在审批卡上确认（`lift` 为 destructiveEdit，apply 需审批凭据）；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场均已合入主线（AG6 随 `6649ccc1` 合入）。**本切片 AG7 继续这一项**：片段编组与取消编组、留空隙提取删除、从视频提取音频、音画链接与解除链接、序列画布背景色。
3. 跨端工程互通与归档：X12、X13 已合入，X14 代码 `6ee5692e`（`offline_media_relink_panel.dart`）待同伴复测。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。画布背景色只是把既有 PEC G16 命令接入 Agent 对话框，不改变 PEC 整体一致性结论。
7. 美术设计与商业化 UI 工作台：M16 已合入，M17 代码 `f691fd33`（`qa_erase_workbench_panel.dart`）待同伴复测。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A15 已合入；A16 规划 R1 `63699be1`（`audio_mixer_keyframes_strip.dart`）、C13 规划 R1 `7ce3da52`（`caption_export_readiness_gate_strip.dart`）、X14 在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

另：U10（P3 `844×390` 横屏工作台修复，`desktop_workbench_shell.dart`）代码 `a20fe984` 在途，属于工作台多端适配，不替代上述任何一项。

AG7 完成后，第 2 项仍有未接入 Agent 对话框的已注册能力（见 §2.3），不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 2. 实码核对（基线 `6649ccc1`，逐项读自源码，不凭记忆）

### 2.1 七个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`；文档层行为来自 `packages/studio_document/lib/clipboard.dart`（`GroupClips` / `UngroupClips` / `LiftClips`）、`persistent_audio.dart`（`ExtractAudioClip` / `LinkAudioVideo` / `UnlinkAudioVideo`）、`sequence_background_edit.dart`（`SetSequenceBackgroundRgba`）、`s5_video_track_stack.dart`（`parseOpaqueSequenceBackgroundRgba`）。

| 能力 | 参数（schema） | 必填 | 文档层行为与准入错误码 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.clip.group` | `clipIds` id 数组，`minItems: 2` | `clipIds` | 编译为 `GroupClips`。**编组不是链接：只按显式 id，绝不静默加入音画链接伙伴。** 片段不存在 → `CLIP_NOT_FOUND`；非 video/audio 轨上的有源片段 → `SELECTION_ITEM_UNSUPPORTED`；轨道或片段字段锁定 → `FIELD_LOCKED`；所选片段已同属一个组且成员完全相同 → 原样返回（无变化）；已属于某个组但不完全相同，或分属不同组 → `GROUP_ALREADY_MEMBER`；少于 2 个 → `GROUP_TOO_SMALL`；重复 id → `DUPLICATE_SELECTION`。新组 id 由文档层分配，写入 `selectionGroups`。 | reversibleEdit |
| `timeline.clip.ungroup` | `groupIds` id 数组，`minItems: 1` | `groupIds` | 编译为 `UngroupClips`。参数是**组 id**，不是片段 id。组不存在 → `GROUP_NOT_FOUND`；成员缺失 → `GROUP_MEMBERSHIP_MISMATCH`；成员所在轨或字段锁定 → `FIELD_LOCKED`；清除成员的 `selectionGroupId` 并移除组。 | reversibleEdit |
| `timeline.clip.lift` | `clipIds` id 数组，`minItems: 1` | `clipIds` | 编译为 `LiftClips`：非波纹移除，**保留时间线空隙，序列时长不变，不删除原始素材**。先经 `expandedEditClipIds` 扩展到完整的音画链接组与选择组闭包；闭包中含字幕 / 空隙 / 标记项 → `SELECTION_ITEM_UNSUPPORTED`；链接成员不一致 → `LINK_MEMBERSHIP_MISMATCH`；被移除片段是 clipLocal 标记的宿主 → `REF_NOT_FOUND`；source-anchored 字幕宿主被移除 → `ANCHOR_OUT_OF_RANGE`；clipLocal 字幕变为原时间位置的绝对残留（与留空隙 `DeleteClip` 同口径）；转场只覆盖一侧 → 按既有转场完整性规则拒绝；锁定 → `FIELD_LOCKED`。 | **destructiveEdit**（`requiresApproval`，apply 需审批凭据） |
| `timeline.audio.extract` | `videoClipId` id；`audioStreamId` id | 两者都必填 | 编译为 `ExtractAudioClip`。视频片段已链接 → `CLIP_ALREADY_LINKED`；不是视频轨片段、`timeMap` 非 linear 或速率不为 1 → `AUDIO_EXTRACTION_TIME_MAP_UNSUPPORTED`；素材中没有该 id 的 audio 流 → `AUDIO_STREAM_REQUIRED`；源区间不足 → `AUDIO_SOURCE_RANGE_UNAVAILABLE`；目标音频轨锁定 → `FIELD_LOCKED`。目标音频轨：没有音频轨时**新建一条音频轨**；否则恰有 1 条 `targeted` 音频轨时用它，不然用 order 最小的音频轨。新音频片段与原视频片段自动建立链接组。 | reversibleEdit |
| `timeline.audio.link` | `videoClipId` id；`audioClipId` id | 两者都必填 | 编译为 `LinkAudioVideo`。前者不在视频轨或后者不在音频轨 → `LINK_TRACK_MISMATCH`；任一方已链接 → `CLIP_ALREADY_LINKED`；锁定 → `FIELD_LOCKED`；片段不存在 → `CLIP_NOT_FOUND`。链接组以视频片段为锚点，`syncPolicy: 'preserve'`。 | reversibleEdit |
| `timeline.audio.unlink` | `groupId` id | `groupId` | 编译为 `UnlinkAudioVideo`。参数是**链接组 id**。找不到 → `LINK_GROUP_NOT_FOUND`；成员锁定 → `FIELD_LOCKED`；清除成员 `linkGroupId` 并移除链接组，不删除任何片段。 | reversibleEdit |
| `timeline.project.setBackgroundRgba` | `sequenceId` id；`rgba` 4 元数字数组（schema 写 0～255） | `rgba` | 编译为 `SetSequenceBackgroundRgba`；`sequenceId` 缺省 = `rootSequenceId`。**实际准入比 schema 更严**：`parseOpaqueSequenceBackgroundRgba` 要求每个分量是有限数且 ∈ [0, 1]，并且 `a == 1`（只接受不透明背景）；否则 → `TIMELINE_BACKGROUND_UNSUPPORTED`。工程 schema 中 `backgroundRGBA` 的范围也是 0～1，默认 `[0, 0, 0, 1]`。`sequenceId` 不是根序列 → `PARENT_MISMATCH`；与当前值相同 → 原样返回。 | reversibleEdit |

参数校验失败由路由器返回 `TOOL_SCHEMA_INVALID`；未注册能力返回 `CAPABILITY_UNKNOWN`。

**`syncLock` 说明（如实记录）**：`ExtractAudioClip` 在工程没有任何音频轨时会新建一条音频轨，文档层给这条新轨写入 `'syncLock': true`。这是既有文档层行为，AG7 不传、不改、不打开任何 `syncLock` 参数，也不修改 `studio_document`。编码阶段的测试须如实断言这一既有行为，不把它描述成 AG7 打开了 `syncLock`。

### 2.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG6 之后）

1. G0 字幕轨守卫（AG6）
2. 1 字幕（「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. 2 标记（「标记 / 打点 / marker」）→ `timeline.marker.set`
4. G1 擦除转场（AG6）→ `removeWipe` / `setWipe`
5. 2b 叠化 → `removeDissolve` / `setDissolve`
6. 2c 不透明度 → `clip.setOpacity`；2d 变换 → `clip.setTransform`
7. 2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
8. G2 轨道增删与锁定（AG6）
9. 3 波纹删除 → `clip.rippleDelete`
10. 4 裁剪 → `clip.trim`；5 切分 → `clip.split`
11. 6 删除（「删除 / 删掉 / delete / remove」）→ `clip.delete`
12. 6b 移动 → `clip.move` / `moveMany`
13. G3 主总线（AG6）→ `audio.setMaster`；G4 轨道静音 / 独奏（AG6）
14. 7 音量（「音量 / 增益 / 降音 / gain / **audio**」）→ `audio.setClipGain`
15. 重命名（「重命名 / 改名 / rename」）→ `project.rename`
16. 其余 → `timeline.intent.unrecognized`（`CAPABILITY_UNKNOWN`，内联显示，不弹窗）

由此得到的冲突事实：
- 「留空删除」「删除并保留空隙」「lift and delete」含「删除」，若不提前拦截会落入 `clip.delete`。
- 「取消编组」「解除组合」不含删除词，但「删除组合」这类说法含「删除」，须在 `clip.delete` 之前处理。
- 英文「extract audio」「unlink audio」含 `audio`，若不提前拦截会落入 `setClipGain`。
- 「字幕背景色」含「字幕」，会落入第 1 步字幕分支并新增一条字幕；「背景音乐」类说法不是背景色。
- 「把工程改名为背景」含「改名」，属于重命名，不应被背景色分支接管。

已接入对话框的能力共 **25** 个：AG1–AG5 的 18 个（`caption.set`、`marker.set`、`transition.setDissolve`、`transition.removeDissolve`、`clip.setOpacity`、`clip.setTransform`、`clip.slip`、`clip.slide`、`clip.roll`、`clip.rippleTrim`、`clip.rippleDelete`、`clip.trim`、`clip.split`、`clip.delete`、`clip.move`、`clip.moveMany`、`audio.setClipGain`、`project.rename`），加 AG6 的 7 个（`audio.setMaster`、`track.add`、`track.remove`、`track.setState`、`track.setAudioState`、`transition.setWipe`、`transition.removeWipe`）。

### 2.3 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`（`timeline_capability_catalog.dart`、`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`）：目录共注册 **83** 个 `timeline.*` 能力 = A1 只读查询 3 + A2 24 + A3 52 + 豁免 4。AG6 之后对话框已接入 25 个，未接入 **58** 个（与 AG6 规划 §2.3 的「AG6 之后剩余 58 个」一致）。

**AG7 覆盖项（7）**：`timeline.clip.group`、`timeline.clip.ungroup`、`timeline.clip.lift`、`timeline.audio.extract`、`timeline.audio.link`、`timeline.audio.unlink`、`timeline.project.setBackgroundRgba`。

**AG7 之后仍剩余的 Agent 路由项（51）**，继续留在第一组第 2 项：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`，AG6 已作为视频/字幕轨静音独奏的诚实拒绝出口使用，但不是可写目标）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 其余转场（14）：`setLumaWipe`/`removeLumaWipe`、`setPush`/`removePush`、`setSlide`/`removeSlide`、`setDipToColor`/`removeDipToColor`、`setIrisWipe`/`removeIrisWipe`、`setClockWipe`/`removeClockWipe`、`setZoom`/`removeZoom`（均为 `timeline.transition.*`）。
- 关键帧（8）：`timeline.keyframe.setOpacity`/`removeOpacity`、`setTransform`/`removeTransform`、`setRasterEffect`/`removeRasterEffect`、`setGain`/`removeGain`。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`（需要完整母线拓扑）、`timeline.audio.appendAsset`（需要 asset/blob/rights 载荷）。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径，不在 AG7 打开）。
- 片段组织（1）：`timeline.clip.paste`。粘贴需要完整 `ClipboardPayload`（含 hash），而 `buildAgentTimelinePlanFromIntent` 的入参只有 `prompt / document / sequence / playhead / selectedClipIds`，拿不到会话剪贴板；不改公共签名、不伪造载荷，因此本切片不接入，如实记为缺口。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

说明：`tool_registry.dart` 中的 `timeline.inspect` 是旧工具注册表名称，不是 `TimelineCapabilityCatalog` 能力，不计入上述清单。

**为什么选这 7 个**：它们都由真实 `studio_document` 命令支撑，参数都能从原话、选中片段和文档本身确定（不需要外部载荷），并且在剪映里都属于「选中片段后的组织与音频处理」和「画布背景」这一组高频操作：组合 / 取消组合、删除但保留空隙、提取音频、链接 / 取消链接、画布背景色。

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**，规划细节本身按剪映写清，而不只是编码时对齐。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜目标、不静默补默认值。

### 3.1 插入位置与优先级（精确）

| 新分支 | 插入位置 | 原因 |
| --- | --- | --- |
| H1 编组 / 取消编组（`clip.group` / `clip.ungroup`） | G2 轨道分支之后、**3 波纹删除之前** | 「删除组合」含「删除」，必须早于 `clip.delete`；G2 已先处理含「轨道」的说法 |
| H2 留空隙提取删除（`clip.lift`） | H1 之后、**3 波纹删除之前** | 「留空删除」「lift delete」含「删除」，必须早于波纹删除与 `clip.delete` |
| H3 解除音画链接（`audio.unlink`） | H2 之后、**3 波纹删除之前** | 先于链接分支识别「取消链接」，并早于第 7 步音量 |
| H4 提取音频（`audio.extract`） | H3 之后、**3 波纹删除之前** | 「extract audio」含 `audio`，必须早于第 7 步 `setClipGain` |
| H5 音画链接（`audio.link`） | H4 之后、**3 波纹删除之前** | 同上，英文含 `audio` |
| H6 画布背景色（`project.setBackgroundRgba`） | G0 之后、**1 字幕之前** | 「字幕背景色」含「字幕」，必须在字幕分支之前判定；H6 遇到含「字幕 / caption / subtitle」的原话时**不接管**，保持现状 |

各分支只在自己的关键词命中时接管；一旦接管，参数不全或目标歧义就返回 `unrecognizedPlan()`，**不向后落入** `clip.delete`、`setClipGain` 或 `caption.set`。

不改任何 AG1–AG6 分支的条件、参数与顺序；不改公共函数签名 `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead, selectedClipIds})`。

### 3.2 选中片段口径（H1–H5 共用）

- 使用与 AG5 `ag5ValidSelected` 相同的口径：`selectedClipIds` 中存在于根序列、非 gap 的片段，按输入顺序去重；**`playhead == null` 时也读取**。不改变 AG3 的 `validSelected`。
- 选中片段的种类取其所在轨道的 `kind`（`video` / `audio`）。
- 不按播放头位置猜片段，不默认取第一条片段。对齐剪映：组合、链接、提取音频都针对用户已经选中的片段；没选中就不替用户选。

### 3.3 编组 `timeline.clip.group` 与取消编组 `timeline.clip.ungroup`

**取消编组**（先判定，避免「取消组合」被当成编组）
- 关键词：「取消编组 / 解除编组 / 取消组合 / 解除组合 / 拆分组合 / ungroup」，或「删除」+「组合 / 编组」。
- 收集选中片段上非空的 `selectionGroupId`，去重。
- 没有任何组 id → fail-closed。
- 有 1 个或多个组 id → `groupIds` 写入这些组 id（排序后写入，保证确定性）。对齐剪映：选中组合中的片段后「取消组合」，解除的是这些片段所在的组合。
- 选中片段里混有未编组片段时，只解除已编组片段所在的组，不报错。

**编组**
- 关键词：「编组 / 组合 / 组成一组 / 建组 / group」（且不含取消编组关键词）。含「复合片段 / 嵌套 / compound」→ 不接管（`timeline.nest.makeCompound` 留给后续切片）。
- 选中的有效片段少于 2 个 → fail-closed（不猜，也不用播放头补足）。
- 选中片段中有字幕轨片段 → 路由层直接 fail-closed（文档层对此返回 `SELECTION_ITEM_UNSUPPORTED`），避免生成注定失败的审批卡。
- 否则 `clipIds` = 选中的有效片段 id。
- 对齐剪映：组合只作用于用户选中的片段，不会自动把链接的音频一起拉进组合（与文档层「编组不是链接」一致）。

### 3.4 留空隙提取删除 `timeline.clip.lift`

- 关键词：「留空删除 / 删除并保留空隙 / 删除并留下空隙 / 留下空隙删除 / 提取删除 / lift」。
- 含「波纹 / ripple」→ 不接管，保持既有波纹删除路径。
- **裸「删除」不改变**：单选或多选的裸「删除」继续走既有第 6 步，行为与 AG6 完全一致。只有明确说保留空隙的说法才进入 lift。
- 目标：选中的有效片段 ≥ 1 → `clipIds` = 这些片段 id；没有选中 → fail-closed。
- 文档层会把目标扩展到完整的链接组与选择组闭包，因此审批卡上的 Diff 可能显示比选中更多的片段被移除。这是既有 `LiftClips` 行为，规划如实记录，UI 不隐藏。
- `lift` 是 destructiveEdit，apply 必须带审批凭据，审批卡流程不变。
- 对齐剪映：普通删除保留空隙、波纹删除合拢空隙；「删除并保留空隙」对应前者的多片段形式。

### 3.5 提取音频 `timeline.audio.extract`

- 关键词：「提取音频 / 分离音频 / 音频分离 / extract audio / separate audio」。
- 目标视频片段：选中的有效片段中恰有 1 条视频片段 → 该片段；0 条或多于 1 条 → fail-closed。选中里同时有音频片段不影响，只要视频片段恰有 1 条。
- `audioStreamId`：读取该视频片段 `source.id` 对应素材的 `streams`，取 `type == 'audio'` 的流。
  - 恰有 1 条 → 该流 id；
  - 多条 → 只有原话中出现其中某条流的完整 id 且只命中 1 条时使用；否则 fail-closed；
  - 0 条 → 仍路由 `timeline.audio.extract`，`audioStreamId` 写该视频片段 `source.streamId`，由文档层返回 `AUDIO_STREAM_REQUIRED`，在审批卡内联如实显示。不改写成其他能力。
- 不指定目标音频轨：能力本身没有目标轨参数，落点由文档层决定（见 §2.1）。
- 对齐剪映：「提取音频 / 分离音频」把视频里的声音放到音频轨，并保持与原视频的对应关系（文档层自动建立链接）。

### 3.6 音画链接 `timeline.audio.link` 与解除链接 `timeline.audio.unlink`

**解除链接**（先判定）
- 关键词：「取消链接 / 解除链接 / 断开链接 / 分离音画 / 取消音画同步 / unlink」。
- 收集选中片段上非空的 `linkGroupId`，去重。
- 恰有 1 个 → `groupId`；0 个或多于 1 个 → fail-closed（能力一次只接受一个 `groupId`，多个链接组需要多步，不能合成 1 步 Undo，也不擅自只解除其中一个）。
- 解除链接不删除片段。

**链接**
- 关键词：「链接 / 建立链接 / 音画链接 / 绑定音画 / link」（且不含解除链接关键词）。
- 选中的有效片段恰为 1 条视频片段 + 1 条音频片段 → `videoClipId` / `audioClipId`；其他组合（数量不为 2、两条同类、含字幕片段）→ fail-closed。
- 对齐剪映：链接要求同时选中视频和它对应的音频；解除链接后两者可独立移动。

### 3.7 画布背景色 `timeline.project.setBackgroundRgba`

- 关键词：「背景色 / 背景颜色 / 画布背景 / 画布颜色 / background color / canvas background」。
- 含「字幕 / caption / subtitle」→ 不接管。
- 含「重命名 / 改名 / rename」→ 不接管，保持重命名分支。
- 不写 `sequenceId`，使用编译默认的根序列。
- 颜色解析，按顺序命中即停：
  1. 十六进制 `#RGB` 或 `#RRGGBB` → 每个通道除以 255，得到 [0, 1]；`#RRGGBBAA` 且 AA 不是 `FF` → 仍路由，alpha 写实际值，由文档层返回 `TIMELINE_BACKGROUND_UNSUPPORTED`。
  2. 颜色名：黑 / black → `[0,0,0,1]`；白 / white → `[1,1,1,1]`；红 / red → `[1,0,0,1]`；绿 / green → `[0,1,0,1]`；蓝 / blue → `[0,0,1,1]`；黄 / yellow → `[1,1,0,1]`；灰 / gray / grey → `[0.5,0.5,0.5,1]`。命中两个及以上颜色名 → fail-closed。
  3. 「透明 / transparent」→ 路由 `rgba: [0, 0, 0, 0]`，由文档层返回 `TIMELINE_BACKGROUND_UNSUPPORTED`，如实显示不支持透明背景；不改写成黑色。
  4. 其余（没有可识别颜色，或只说「换个背景」）→ fail-closed。
- 写入的 `rgba` 一律是 0～1 的四分量，alpha 为 1（透明请求除外）。不按 schema 的 0～255 写入，因为文档层会拒绝大于 1 的值。
- 对齐剪映：画布背景是整个序列的底色，与选中片段无关，因此不读取选中片段。

### 3.8 多端说明

AG7 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。审批卡在桌面与移动端的展示差异沿用现状。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内新增 H1–H6 分支与私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG6 既有分支。
2. `packages/studio_editor_ui/test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag7-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- U10：`/workspace/studio-jiujiu-p3-landscape-fix-20261225` @ `a20fe984`，改 `desktop_workbench_shell.dart` 及其测试与规划。
- M17：`/workspace/studio-art-m17-qa-erase-workbench-20261225` @ `f691fd33`，改 `qa_erase_workbench_panel.dart` 及其测试与规划。
- C13：`/workspace/studio-caption-c13-20261225` @ `7ce3da52`，规划阶段；工作区未提交改动为 `caption_export_readiness_gate_strip.dart` 与其新测试。
- X14：`/workspace/studio-x14-offline-relink-desktop-mobile-20261225` @ `6ee5692e`，改 `offline_media_relink_panel.dart` 及其测试与规划。
- A16：`/workspace/studio-audio-a16-mixer-selection-filter-summary-20261225` @ `63699be1`，规划阶段；未跟踪文件为其新测试 `audio_mixer_keyframes_strip_a16_20261225_test.dart`。

以上均不涉及 `agent_approval_diff_card.dart`，与 AG7 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`，不引入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/material.dart`。测试文件沿用 AG6 的做法，可用 `dart:io` 读取库源码做静态守卫，库文件本身不得出现这些导入。
- 字幕不烧录：不改 `styleEffectId == null` 口径，不把字幕或标记写进预览或 MP4。lift 对字幕的处理完全沿用文档层既有规则。
- 不传、不改、不打开 `syncLock`；`ExtractAudioClip` 自动新建音频轨时的既有 `syncLock: true` 如实记录（§2.1）。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`。
- 不改任何永久诚实锁：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`、`i023Closed`。
- 不推送、不合入 `main`、不 force-push。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称六端、真机、PEC 整体一致、付费接口或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 编组**：「编组选中片段」+ 选中 2 条及以上 → `timeline.clip.group`，`clipIds` 为选中 id；「组合这两个片段」同理；选中少于 2 个或未选中 → `unrecognized`；选中含字幕片段 → `unrecognized`；「创建复合片段」不被接管。经 router 实跑并 1 步 Undo/Redo。
- **T2 取消编组**：「取消组合」+ 选中已编组片段 → `timeline.clip.ungroup`，`groupIds` 为该组 id；选中跨两个组 → 两个组 id；选中片段都未编组 → `unrecognized`；「取消组合」不落入 `clip.group`。
- **T3 留空隙提取删除**：「删除并保留空隙」+ 选中片段 → `timeline.clip.lift`；dryRun 标记需要审批。「删除当前片段」仍 → `clip.delete`；「波纹删除」仍 → `clip.rippleDelete`；没有选中 → `unrecognized`。lift 一个带链接音频的视频片段时，文档层闭包同时移除链接音频，测试如实断言。
- **T4 提取音频**：「提取音频」+ 选中 1 条含 1 条音频流的视频片段 → `timeline.audio.extract`，`audioStreamId` 为该流 id；「extract audio」不落入 `setClipGain`；选中 2 条视频片段 → `unrecognized`；素材有多条音频流且未指明 → `unrecognized`；素材没有音频流 → 路由后 router 返回 `AUDIO_STREAM_REQUIRED`，文档不变。测试夹具需给视频素材加入音频流（AG6 夹具的视频素材只有视频流）。
- **T5 链接与解除链接**：「链接视频和音频」+ 选中 1 视频 + 1 音频 → `timeline.audio.link`；选中 2 条视频 → `unrecognized`；「取消链接」+ 选中已链接片段 → `timeline.audio.unlink`，参数为 `groupId`；选中片段分属 2 个链接组 → `unrecognized`；「unlink audio」不落入 `setClipGain`。
- **T6 画布背景色与零回退**：「背景色设为红色」→ `timeline.project.setBackgroundRgba`，`rgba: [1, 0, 0, 1]`，不带 `sequenceId`；「画布背景 #336699」→ 各通道 /255；「背景色设为透明」→ router 返回 `TIMELINE_BACKGROUND_UNSUPPORTED`；「换个背景」→ `unrecognized`；「字幕背景色设为黑色」不新增字幕也不改背景（保持现状）；「把工程改名为背景」仍 → `project.rename`；「添加字幕：你好世界」仍 → `caption.set`。
- **T7 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart`；串行回归 AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart
flutter test --no-pub test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart
flutter test --no-pub test/agent_track_master_wipe_routing_ag6_20261225_test.dart
flutter test --no-pub test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart
flutter test --no-pub test/agent_visual_and_transition_routing_ag4_20261225_test.dart
flutter test --no-pub test/agent_selected_clip_priority_ag3_20261225_test.dart
flutter test --no-pub test/agent_placeholder_source_projection_ag2_20261225_test.dart
flutter test --no-pub test/agent_timeline_routing_playhead_ag1_20261225_test.dart
flutter test --no-pub test/agent_approval_diff_card_m1_test.dart
flutter test --no-pub test/agent_quick_intents_undo_bar_m2_20261225_test.dart
```

---

## 7. 规划同行互审记录（4/4）

- **音频**：规划 R1（`a48ed222`）审查通过 ✅
- **字幕导出**：规划 R1（`a48ed222`）审查通过 ✅
- **跨端**：规划 R1（`a48ed222`）审查通过 ✅
- **美术设计**：规划 R1（`a48ed222`）审查通过 ✅

规划 R1 已齐 **4/4**（跨端、字幕导出、美术设计、音频均通过），据此按纯 RED → GREEN 开工编码。

---

## 8. 修订记录与 TDD 实测记录位

### 8.1 修订记录
- **R1（2026-12-25）**：初版。基于主线 `6649ccc1` 实码核对 7 个能力的参数、默认值与准入错误码；列出 83 个已注册能力中 AG6 之后未接入对话框的 58 个，其中 AG7 覆盖 7 个，AG7 之后剩余 51 个；定义 H1–H6 插入位置、选中片段口径、剪映对齐细则、零文件冲突核对、红线与 T1–T7。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

### 8.2 开工前提核验
- 工作区 `/workspace/studio-jiujiu-ag7-agent-routing-20261225`，分支 `jiujiu/ag7-agent-timeline-routing-20261225`，基线 `6649ccc1`，规划提交 `a48ed222`，`origin push=DISABLED`。
- 规划 4/4 通过后开工；测试文件名沿用本规划 §4 的 `packages/studio_editor_ui/test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart`。
- `flutter pub get --offline` 曾改写 `apps/studio_demo/analysis_options.yaml`，已还原，未进入提交。

### 8.3 纯 RED 阶段证据
- 先只新增测试文件，`lib/agent_approval_diff_card.dart` 保持未改（`git diff` 为空）。
- 首次运行因夹具复制时 `_createAg7Router` 被截断而加载失败（`Missing definition of main method`），该次**不是有效 RED**，不计入证据。修复夹具闭合与 `contentHash` 写法后，`dart analyze` 测试文件 `No issues found!`。
- 有效纯 RED：`flutter test --no-pub --concurrency=1 test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` → **exit code 1**，**`+2 -7`**：T1、T2、T3、T4（2 条）、T5、T6 背景色共 7 条在真实断言上失败（如期望 `timeline.clip.group` 实得 `timeline.intent.unrecognized`，期望 `timeline.clip.lift` 实得 `timeline.clip.delete`）；通过的 2 条是 T7 静态守卫与「粘贴不伪造 / 普通意图保持 AG6 路由」。

### 8.4 GREEN 与静态检查证据
- 在 `buildAgentTimelinePlanFromIntent` 内新增 H6（G0 之后、1 字幕之前）与 H1–H5（G2 之后、3 波纹删除之前），只新增代码，零删除、零新增 import；不传、不改 `syncLock`；不接入 `timeline.clip.paste`。
- 测试侧修正（不放宽断言）：apply 计划沿用 dryRun 的 `planId`（审批凭据绑定 `planId`）；提取音频改用 `clip-v2`（`clip-v1` 与音频轨上 `clip-a1` 时间重叠，文档层返回 `COLLISION`）；第二条音频片段前补显式空隙（否则 `IMPLICIT_GAP`）。
- 实现细节：多条音频流时，若某条流 id 只是另一条已命中流 id 的前缀（如 `stream-v1-audio` 之于 `stream-v1-audio-2`），不计为单独命中。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` → **`No issues found!`**
- AG7：`flutter test --no-pub --concurrency=1 test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` → exit code 0，**`+9: All tests passed!`**

### 8.5 串行回归证据（仅云端 Linux）
| 测试文件 | 结果 |
| --- | --- |
| AG7 `agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` | 9/9 |
| AG6 `agent_track_master_wipe_routing_ag6_20261225_test.dart` | 8/8 |
| AG5 `agent_move_slip_slide_roll_routing_ag5_20261225_test.dart` | 18/18 |
| AG4 `agent_visual_and_transition_routing_ag4_20261225_test.dart` | 6/6 |
| AG3 `agent_selected_clip_priority_ag3_20261225_test.dart` | 6/6 |
| AG2 `agent_placeholder_source_projection_ag2_20261225_test.dart` | 5/5 |
| AG1 `agent_timeline_routing_playhead_ag1_20261225_test.dart` | 5/5 |
| M1 `agent_approval_diff_card_m1_test.dart` | 9/9 |
| M2 `agent_quick_intents_undo_bar_m2_20261225_test.dart` | 6/6 |

合计 **72/72 All tests passed**（均 `--concurrency=1`）。

### 8.6 最终提交说明
- 相对 `6649ccc1` 严格 3 个文件：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`、`packages/studio_editor_ui/test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart`、本规划文档。仅本地提交，不推送。
- AG7 之后第一组第 2 项仍剩 51 个未接入对话框的能力，两组总清单均不因此关闭。

> 诚实边界：以上将来记录的结果只代表云端 Linux 下的静态检查与测试结果，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
