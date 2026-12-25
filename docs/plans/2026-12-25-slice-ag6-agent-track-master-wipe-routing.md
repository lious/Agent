# Slice AG6 规划 R1：Agent 主总线 / 轨道增删与状态 / 擦除转场自然语言路由

> **状态**：Plan R1 已齐 4/4。编码已按 RED→GREEN 完成，代码待同伴复测，未合入。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `2c96650b`（已含 X12 `ab10c211` 与 AG5 `cfba38b6`）。AG5 已合入，AG6 直接建立在主线之上，不依赖未合入的前置切片。
> **工作区 / 分支**：`/workspace/studio-jiujiu-agent-ag6-track-master-wipe-20261225` / `jiujiu/ag6-agent-track-master-wipe-20261225` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG6 的每一条写入都经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并在审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪均已合入主线（AG5 随 `2c96650b` 合入）。**本切片 AG6 继续这一项**：主总线、轨道增删与锁定、音频轨静音/独奏、擦除转场。
3. 跨端工程互通与归档：X12 已合入（`66b10ffa`），X13 规划 R1 `9d468c52`（`device_pairing_panel.dart`）在途。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。
7. 美术设计与商业化 UI 工作台：M15 已合入，M16 规划 R1 `f8032fbf`（`preview_3d_panel.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A15 规划 R1 `519af7f0`（`audio_envelope_loudness_strip.dart`）、C12 规划 R1 `02adfdbd`（`caption_sidecar_import_diagnostics_strip.dart`）在途，X13 在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG6 完成后，第 2 项仍有未接入 Agent 对话框的已注册能力（见 §2.3），不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 2. 实码核对（基线 `2c96650b`，逐项读自源码，不凭记忆）

### 2.1 七个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a2_capabilities.dart`，文档层行为来自 `packages/studio_document/lib/track_state.dart`、`persistent_audio.dart`、`edit_algebra.dart`、`wipe_transition.dart`、`audio_bus.dart`。

| 能力 | 参数（schema） | 必填 | 编译默认 / 文档层行为 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.audio.setMaster` | `gainDb` number；`pan` number（-1.0～1.0）；`muted` bool；`solo` bool | 无必填 | 未传字段保留主总线当前值（主总线 = `sequences[0].masterBusId` 对应的 `audioBuses` 项，缺省 gain 0.0 / pan 0.0 / muted false / solo false）。`AudioBus` 校验 `gainDb` ∈ [-96, 12]、`pan` ∈ [-1, 1]，越界抛错。主总线不存在 → `AUDIO_MASTER_INVALID` | reversibleEdit |
| `timeline.track.add` | `kind` enum `video`/`audio`；`trackId` id；`name` string（1～120）；`order` integer ≥0；`busId` id | `kind` | `trackId` 缺省由路由器 `allocateId()` 生成 `agent-<planId>-<stepId>-<n>`；`order` 缺省 = 现有最大 order + 1；`name` 缺省：audio 为「音频轨」，video 为「画中画轨道」；audio 的 `busId` 缺省 = `masterBusId`；新轨 `locked/muted/solo/syncLock/targeted` 全为 false，`items` 为空。order 重复 → `DUPLICATE_ORDER`；id 重复 → `DUPLICATE_ID` | reversibleEdit |
| `timeline.track.remove` | `trackId` id；`contentPolicy` enum `rejectIfNotEmpty`/`removeContents` | `trackId` | `contentPolicy` 缺省 `rejectIfNotEmpty`。只允许删除非主视频轨或音频轨：字幕轨、唯一视频轨、`tracks[0]`（主视频轨）→ `FEATURE_NOT_IMPLEMENTED`；锁定轨 → `FIELD_LOCKED`；非空轨且 `rejectIfNotEmpty` → `INVALID_TRACK_STATE`；`removeContents` 时联动组成员不全在该轨 → `LINK_MEMBERSHIP_MISMATCH` | **destructiveEdit**（`requiresApproval`，apply 需审批凭据） |
| `timeline.track.setState` | `trackId` id；`locked` bool；`syncLock` bool | `trackId` | `locked` 与 `syncLock` 都未传 → `INVALID_TRACK_STATE`；轨道不存在 → `TRACK_NOT_FOUND`；锁定轨本身仍可解锁。**`syncLock` 是该能力的合法参数，但 AG6 永不写入 `syncLock`** | reversibleEdit |
| `timeline.track.setAudioState` | `trackId` id；`muted` bool；`solo` bool | `trackId`、`muted`、`solo` **三者都必填** | 走官方 `SetAudioTrackState`；目标不是音频轨 → `AUDIO_TRACK_REQUIRED`；锁定轨 → `FIELD_LOCKED`；状态未变则原样返回 | reversibleEdit |
| `timeline.transition.setWipe` | `leftClipId` id；`rightClipId` id；`before` time（≥0）；`after` time（≥0）；`direction` enum `left`/`right`/`up`/`down` | `leftClipId`、`rightClipId`、`before`、`after` | `direction` 缺省 = `wipeTransitionDefaultDirection` = `'left'`。**没有羽化 / softness 字段**：擦除是硬边界（偶数像素边界），参数集合封闭为 `sequenceId, trackId, leftClipId, rightClipId, cut, before, after, direction`。`softness`/`invert` 属于 `timeline.transition.setLumaWipe`，不属于 setWipe。文档层要求 `before`、`after`、`cut` 都在帧网格上（`fps.quantize(q, Rounding.tiesToEven) == q`），且 `before + after > 0`；左右片段须同轨且首尾相接于 cut；与叠化 / 亮度擦除 / 推入 / 滑动 / 其他擦除在同一窗口互斥，违反 → `UNSUPPORTED_EDIT_TECHNIQUE`；片段不存在 → `CLIP_NOT_FOUND`；同一对片段已有擦除则原地更新 | reversibleEdit |
| `timeline.transition.removeWipe` | `effectId` id | `effectId` | 按效果 id 移除；注意字段名是 `effectId`，不是叠化的 `transitionId`。找不到或不是擦除效果 → `NOT_FOUND`；所在轨或左右片段锁定 → 拒绝 | reversibleEdit |

另：`timeline.track.setVisualMuteSolo` 在目录中登记为 **exempt**，路由器直接返回 `exemptCode = FEATURE_NOT_IMPLEMENTED`（说明：视频/字幕轨静音与 solo 在准入时被拒绝）。它不是 AG6 的可写目标，只作为视频/字幕轨静音、独奏请求的诚实拒绝出口（见 §3.5）。

参数校验失败由路由器返回 `TOOL_SCHEMA_INVALID`；未注册能力返回 `CAPABILITY_UNKNOWN`。

### 2.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG5 之后）

1. 字幕（「字幕 / caption / subtitle」）→ `timeline.caption.set`
2. 标记（「标记 / 打点 / marker」）→ `timeline.marker.set`
3. 2b 叠化（「叠化 / 转场 / dissolve」）→ 含删除词时 `removeDissolve`，否则 `setDissolve`
4. 2c 不透明度 → `timeline.clip.setOpacity`
5. 2d 变换 → `timeline.clip.setTransform`
6. 2e 滑移 → `timeline.clip.slip`；2f 滑动 → `timeline.clip.slide`；2g 滚动剪辑 → `timeline.clip.roll`；2h 波纹修剪 → `timeline.clip.rippleTrim`
7. 3 波纹删除 → `timeline.clip.rippleDelete`
8. 4 裁剪 → `timeline.clip.trim`
9. 5 切分 → `timeline.clip.split`
10. 6 删除（「删除 / 删掉 / delete / remove」）→ `timeline.clip.delete`
11. 6b 移动 → `timeline.clip.move` / `moveMany`
12. 7 音量（「音量 / 增益 / 降音 / gain / audio」）→ `timeline.audio.setClipGain`
13. 重命名 → `timeline.project.rename`
14. 其余 → `timeline.intent.unrecognized`（`CAPABILITY_UNKNOWN`，内联显示，不弹窗）

由此得到的冲突事实：
- 「删除擦除转场」「删除轨道」都含「删除」，若不提前拦截会落入 `clip.delete`。
- 「擦除转场」含「转场」，若不提前拦截会落入 2b 叠化分支。
- 「主音量」「音频轨静音」中，英文「audio track mute」含 `audio`，会落入 `setClipGain`；中文「主音量」含「音量」，同样会落入 `setClipGain`。
- 「锁定字幕轨」「字幕轨静音」含「字幕」，会落入第 1 步字幕分支并**新增一条字幕**，这是必须在字幕分支之前拦截的误写风险。

已接入对话框的能力共 18 个：`caption.set`、`marker.set`、`transition.setDissolve`、`transition.removeDissolve`、`clip.setOpacity`、`clip.setTransform`、`clip.slip`、`clip.slide`、`clip.roll`、`clip.rippleTrim`、`clip.rippleDelete`、`clip.trim`、`clip.split`、`clip.delete`、`clip.move`、`clip.moveMany`、`audio.setClipGain`、`project.rename`。

### 2.3 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`（`timeline_capability_catalog.dart`、`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`）：目录共注册 **83** 个 `timeline.*` 能力 = A1 只读查询 3 + A2 24 + A3 52 + 豁免 4。对话框已接入 18 个，未接入 **65** 个。

**AG6 覆盖项（7）**：`timeline.audio.setMaster`、`timeline.track.add`、`timeline.track.remove`、`timeline.track.setState`、`timeline.track.setAudioState`、`timeline.transition.setWipe`、`timeline.transition.removeWipe`。

**AG6 之后仍剩余的 Agent 路由项（58）**，继续留在第一组第 2 项：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 其余转场（14）：`setLumaWipe`/`removeLumaWipe`、`setPush`/`removePush`、`setSlide`/`removeSlide`、`setDipToColor`/`removeDipToColor`、`setIrisWipe`/`removeIrisWipe`、`setClockWipe`/`removeClockWipe`、`setZoom`/`removeZoom`（均为 `timeline.transition.*`）。
- 关键帧（8）：`timeline.keyframe.setOpacity`/`removeOpacity`、`setTransform`/`removeTransform`、`setRasterEffect`/`removeRasterEffect`、`setGain`/`removeGain`。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（5）：`timeline.audio.setBusRoutes`、`extract`、`link`、`unlink`、`appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径，不在 AG6 打开）。
- 片段组织（4）：`timeline.clip.group`、`ungroup`、`lift`、`paste`。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。
- 工程（1）：`timeline.project.setBackgroundRgba`。

说明：`tool_registry.dart` 中的 `timeline.inspect` 是旧工具注册表名称，不是 `TimelineCapabilityCatalog` 能力，不计入上述清单。

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**，规划细节本身按剪映写清，而不只是编码时对齐。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜目标、不静默补默认数量。

### 3.1 插入位置与优先级（精确）

| 新分支 | 插入位置 | 原因 |
| --- | --- | --- |
| G0 字幕轨守卫 | **第 1 步字幕分支之前** | 「锁定字幕轨」「解锁字幕轨」「删除字幕轨」「字幕轨静音 / 独奏」含「字幕」，否则会被写成新字幕 |
| G1 擦除转场（`removeWipe` / `setWipe`） | 第 2 步标记之后、**2b 叠化之前** | 「擦除转场」含「转场」；删除擦除也因此天然早于 `clip.delete`，满足 `removeWipe` 优先于 `clip.delete` |
| G2 轨道增删与锁定（`track.add` / `track.remove` / `track.setState`） | 2h 波纹修剪之后、**3 波纹删除之前** | 「删除轨道」含「删除」，必须早于 `clip.delete`；也早于波纹删除 |
| G3 主总线（`audio.setMaster`） | 6b 移动之后、**7 音量之前** | 「主音量」含「音量」，必须早于 `setClipGain` |
| G4 音频轨静音 / 独奏（`track.setAudioState`，视频/字幕轨走豁免拒绝） | G3 之后、**7 音量之前** | 「audio track mute」含 `audio`，必须早于 `setClipGain` |

G0 只在同时出现「字幕轨」且出现轨道动词（锁定、解锁、删除、删掉、静音、独奏、隐藏）时接管；普通「添加字幕：…」不含「字幕轨」，行为不变。G0 接管后按 §3.3 / §3.4 / §3.5 的字幕轨规则处理。

各分支只在自己的关键词命中时接管；一旦接管，参数不全或目标歧义就返回 `unrecognizedPlan()`，**不向后落入** `clip.delete`、叠化或 `setClipGain`。

不改任何 AG1–AG5 分支的条件、参数与顺序；不改公共函数签名 `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead, selectedClipIds})`。

### 3.2 目标轨道解析（G0 / G2 / G4 共用）

按以下顺序，命中即停；任何一步出现多个候选都 fail-closed：
1. 原话中出现某个轨道的 `id` 或完整 `name`，且只命中 1 条轨道 → 该轨道。命中多条 → fail-closed。
2. 原话给出同类轨道序号：「第 N 条音频轨」「音频轨 N」「第 N 条视频轨 / 画中画」→ 按根序列 `tracks` 中同类轨道的出现顺序取第 N 条；越界 → fail-closed。
3. 「主轨 / 主视频轨 / 主轨道」→ `tracks[0]`（仅当它是 video）。
4. 选中片段：`selectedClipIds` 中有效片段（非 gap、存在于根序列）全部位于同一条轨道 → 该轨道。位于多条轨道 → fail-closed。选中信息在 `playhead == null` 时也读取（与 AG5 的 `ag5ValidSelected` 同口径），不改变 AG3 的 `validSelected`。
5. 原话指明种类（音频轨 / 视频轨 / 画中画 / 字幕轨），且该种类只有 1 条轨道 → 该轨道；多于 1 条 → fail-closed。
6. 其余 → fail-closed。**不**按播放头位置猜轨道，**不**默认取第一条轨道。

这与剪映一致：轨道头操作针对用户明确点选的那条轨道；没说清是哪条时不替用户选。

### 3.3 轨道新增 `timeline.track.add`

- 关键词：「新增 / 添加 / 新建 / 加一条 / 加一个」+「轨道」，或 `add track` / `new track`。
- `kind`：含「音频」或 `audio` → `audio`；含「视频」「画中画」或 `video` → `video`。两者都有或都没有 → fail-closed。含「字幕轨」→ fail-closed（schema 只允许 `video`/`audio`，额外字幕轨在准入时为 `FEATURE_NOT_IMPLEMENTED`）。
- `name`：仅当原话有「命名为 / 名叫 / 叫做 / 名称：」后跟名称时写入；否则不传，使用编译默认名。
- `order`、`trackId`、`busId` 一律不传：新轨追加在最上层 / 末尾（最大 order + 1），id 由路由器分配，音频轨默认接入主总线。对齐剪映「新增轨道」默认追加新轨道。
- 不写 `syncLock`，新轨 `syncLock` 保持编译值 false。

### 3.4 轨道删除 `timeline.track.remove` 与轨道锁定 `timeline.track.setState`

**删除**
- 关键词：「删除 / 删掉 / 移除 / remove / delete」+「轨道」。
- `contentPolicy`：默认不传，即 `rejectIfNotEmpty`。只有原话明确说「连同内容 / 包括轨道内容 / 连同轨道上的片段 / 强制删除」时才写 `removeContents`。对齐剪映：删除非空轨道是破坏性操作，需要用户明确，且经审批卡确认。
- 目标按 §3.2。主视频轨、字幕轨仍照常路由，由文档层返回 `FEATURE_NOT_IMPLEMENTED`，UI 不改选其他轨道。
- `track.remove` 是 destructiveEdit，apply 必须带审批凭据，审批卡流程不变。

**锁定 / 解锁**
- 关键词：「锁定 / 解锁 / 取消锁定 / lock / unlock」+「轨道」。
- 「解锁 / 取消锁定 / unlock」→ `locked: false`；否则「锁定 / lock」→ `locked: true`。两者同时出现 → fail-closed。
- 只写 `trackId` 与 `locked`，**永不写 `syncLock`**。原话提到「同步锁定 / sync lock / 同步锁」→ fail-closed，不打开也不改写 `syncLock`。
- 「隐藏轨道 / 显示轨道」：`Track` schema 没有 hidden / visible 字段，已注册能力也没有对应写入 → fail-closed，并在本文如实记为能力缺口，不拿 `muted` 或 `locked` 冒充隐藏。

### 3.5 音频轨静音 / 独奏 `timeline.track.setAudioState`，视频 / 字幕轨拒绝

- 关键词：「静音 / 取消静音 / 解除静音 / mute / unmute / 独奏 / 取消独奏 / solo」并且指向轨道（含「轨道」「轨」或 `track`），或 G0 接管的字幕轨。
- 目标按 §3.2。
- 目标是**音频轨**：写 `timeline.track.setAudioState`，三个必填字段都给出：
  - 「静音 / mute」（非取消）→ `muted: true`，`solo` = 该轨当前 `solo`；
  - 「取消静音 / 解除静音 / unmute」→ `muted: false`，`solo` = 当前 `solo`；
  - 「独奏 / solo」（非取消）→ `solo: true`，`muted` = 当前 `muted`；
  - 「取消独奏」→ `solo: false`，`muted` = 当前 `muted`；
  - 同时要求改 muted 与 solo，或同时出现开启与取消 → fail-closed。
  - 对齐剪映：轨道头的静音与独奏是两个独立开关，切换一个不应改变另一个。
- 目标是**视频轨或字幕轨**：写 `timeline.track.setVisualMuteSolo`（只传 `trackId`），由路由器按豁免原样返回 `FEATURE_NOT_IMPLEMENTED`，在审批卡内联显示。绝不改走 `setAudioState`，绝不把视频轨静音改写成隐藏或锁定。
- 锁定的音频轨由文档层返回 `FIELD_LOCKED`，UI 不绕过。

### 3.6 主总线 `timeline.audio.setMaster`

- 关键词：含「主总线 / 主音量 / 全局音量 / 总音量 / 主轨音量 / master」，或「主轨 / 全局 / 全部」+「静音 / 声像」。单片段「音量 / 增益」不含这些词，继续走 `setClipGain`。
- 未传字段不写入 args，由编译器保留主总线当前值。至少写入一个字段，否则 fail-closed。
- **增益**：
  - 「设为 / 设置为 / 调到 / 调整为 / 设成」+ 数值 + dB → 绝对值 `gainDb`。
  - 「提高 / 调高 / 增大 / 加大」+ 数值 + dB → 当前 `gainDb` + 数值；「降低 / 调低 / 减小 / 压低」+ 数值 + dB → 当前 `gainDb` − 数值。
  - 没有上述动词、只有带符号数值（如「主音量 -3dB」）→ 视为绝对值。
  - 没有动词、只有不带符号数值 → 绝对还是相对不明确 → fail-closed。
  - 没有 dB 数值（例如只说「主音量调大一点」）→ fail-closed，不套用单片段音量的默认 -6dB。
  - 结果超出 `AudioBus` 允许的 [-96, 12] → fail-closed，不钳位。
- **静音**：「主总线 / 全局 / 主轨」+「静音」→ `muted: true`；「取消静音 / 解除静音」→ `muted: false`。
- **独奏**：主总线 +「独奏」→ `solo: true`；「取消独奏」→ `solo: false`。
- **声像**：「声像 / 平衡 / pan」：
  - 「居中 / 重置声像」→ `pan: 0`；
  - 「偏左 / 左」+ 数值 → 负；「偏右 / 右」+ 数值 → 正；
  - 数值 ≤ 1 按比例；数值带「%」则除以 100；
  - 超出 [-1, 1]、缺少数值、左右同时出现 → fail-closed。
- 对齐剪映：主音量 / 主轨静音作用在整条输出上，与选中片段无关，因此不读取选中片段。

### 3.7 擦除转场 `timeline.transition.setWipe` / `removeWipe`

- 关键词：含「擦除」或 `wipe`，但不含「亮度 / luma」「圆形 / 光圈 / iris」「时钟 / clock」。后三类是另外的已注册转场，AG6 不接管，保持现状（落入 2b 叠化分支或未识别），留给后续切片。
- **删除**：含「删除 / 移除 / 去掉 / 取消 / remove / delete」→ `timeline.transition.removeWipe`，参数 `effectId`：
  1. 恰好选中 2 条视频片段，且恰有 1 个擦除效果的 `leftClipId`/`rightClipId` 与之相同 → 该效果；选中 2 条但没有匹配 → fail-closed。
  2. 文档中恰有 1 个擦除效果 → 该效果。
  3. 播放头恰在某个擦除效果的 `cut` 上，且只命中 1 个 → 该效果。
  4. 其余 → fail-closed。不删除叠化，不猜。
- **设置**：解析相邻视频片段对，复用与叠化相同的相邻对规则（`_resolveAdjacentVideoClipPair`）：选中 2 条相邻视频片段 → 该对；播放头恰在切点 → 该切点；全片只有 1 个相邻切点 → 该切点；否则 fail-closed。
- **时长**：必须明确给出，缺失 → fail-closed（不沿用叠化缺省 0.5 秒）。
  - 「N 帧」→ `total = fps.frameTime(N)`，不再二次取整；
  - 秒 / 毫秒 → 先精确换成有理秒（沿用 AG5 的十进制字符串转有理数方式，不用二进制浮点），再 `total = fps.quantize(total, Rounding.tiesToEven)`；
  - `total <= 0` → fail-closed；
  - `before = fps.quantize(total / 2, Rounding.tiesToEven)`，`after = total - before`，保证 `before`、`after` 都在帧网格上且和为 `total`；`before + after <= 0` → fail-closed；`before` 或 `after` 单独为 0 是允许的（文档层只要求两者都 ≥ 0 且和 > 0）。
  - 覆盖 30fps 与 29.97fps（`30000/1001`）。
  - 对齐剪映：转场时长是整段转场的长度，跨在切点两侧。
- **方向**：`direction` ∈ `left`/`right`/`up`/`down`。
  - 先识别复合说法：「从右向左」→ `left`，「从左向右」→ `right`，「从下向上」→ `up`，「从上向下」→ `down`，识别后从原话中去掉该短语，避免「从左向右」同时被当成左和右。
  - 再识别单词：「向左 / 往左 / left」→ `left`；「向右 / 往右 / right」→ `right`；「向上 / 往上 / up」→ `up`；「向下 / 往下 / down」→ `down`。
  - 命中两个及以上方向 → fail-closed。
  - 未给方向 → 不写 `direction`，使用实码默认 `wipeTransitionDefaultDirection = 'left'`。
- **羽化**：用户提到「羽化 / 柔化 / 软边」→ fail-closed，因为 setWipe 没有该字段；不把它改写成亮度擦除的 `softness`。

### 3.8 多端说明

AG6 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。审批卡在桌面与移动端的展示差异沿用现状。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内新增 G0–G4 分支与私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG5 既有分支。
2. `packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag6-agent-track-master-wipe-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，不引入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/material.dart`。测试文件沿用 AG5 的做法，可用 `dart:io` 读取库源码做静态守卫，库文件本身不得出现这些导入。
- 与最新主线 `2c96650b` 及在途 **X13**（`device_pairing_panel.dart`）、**C12**（`caption_sidecar_import_diagnostics_strip.dart`）、**A15**（`audio_envelope_loudness_strip.dart`）、**M16**（`preview_3d_panel.dart`）严格零文件冲突。已只读核对：四个在途工作区目前各自只有规划文档提交，未提交的只有各自的新测试文件，均不涉及 `agent_approval_diff_card.dart`。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`；绝不打开或改写 `syncLock`。
- 不改任何永久诚实锁。不推送、不合入 `main`、不 force-push。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称六端、真机、PEC 整体一致、付费接口或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 主总线**： 「主音量设为 -6dB」→ `timeline.audio.setMaster`，`gainDb = -6`；「主音量降低 3dB」→ 当前值 − 3；「全局静音」→ `muted: true`；「主总线声像偏左 50%」→ `pan: -0.5`；未提及字段不出现在 args。无动词且无符号的数值、缺少数值、越界 → `unrecognized`。「降低音量 4dB」仍 → `timeline.audio.setClipGain`。经 router 实跑并 1 步 Undo/Redo。
- **T2 轨道新增与删除**：「新增音频轨」→ `track.add` `kind: audio`，不带 `order`/`trackId`/`syncLock`；「添加视频轨道」→ `kind: video`；种类缺失或冲突、字幕轨 → `unrecognized`。「删除轨道」+ 选中位于某条画中画轨的片段 → `track.remove`，不带 `contentPolicy`；明确「连同内容」→ `removeContents`；多条候选且无选中 → `unrecognized`；「删除当前片段」仍 → `clip.delete`。`track.remove` 的 dryRun 标记需要审批。
- **T3 轨道锁定与字幕轨守卫**：「锁定音频轨 1」→ `track.setState` `locked: true`，args 不含 `syncLock`；「解锁主视频轨」→ `locked: false`；「同步锁定」→ `unrecognized`；「隐藏轨道」→ `unrecognized`。「锁定字幕轨」→ `track.setState`，不新增字幕；「添加字幕：你好世界」仍 → `caption.set`。
- **T4 轨道静音 / 独奏**：「音频轨静音」→ `track.setAudioState`，`muted: true` 且 `solo` 保持当前值；「取消音频轨独奏」→ `solo: false` 且 `muted` 保持当前值；三个必填字段齐全。「视频轨静音」「字幕轨独奏」→ `timeline.track.setVisualMuteSolo`，router 返回 `FEATURE_NOT_IMPLEMENTED`，文档不变。「mute audio track」不落入 `setClipGain`。
- **T5 擦除转场与零回退**：「添加 1 秒向右擦除转场」→ `setWipe`，`direction: right`，`before + after = 1 秒` 且均在帧网格；「添加 15 帧擦除转场」在 30fps 与 29.97fps（`30000/1001`）下按帧网格拆分；未给方向 → 不写 `direction`（默认 `left`）；缺时长、方向冲突、提到羽化 → `unrecognized`。「删除擦除转场」→ `removeWipe`，参数名为 `effectId`，不落入 `clip.delete` 或 `removeDissolve`。「删除叠化转场」「添加叠化转场」仍 → 叠化；「亮度擦除」不被 AG6 接管。
- **T6 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart`；串行回归 AG5、AG4、AG3、AG2、AG1、M1、M2 全绿。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_track_master_wipe_routing_ag6_20261225_test.dart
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

- **音频**：通过 Plan R1
- **字幕导出**：通过 Plan R1
- **跨端**：通过 Plan R1。不阻塞小注：§5 仍写 X13/C12/M16 只有规划文档，而这三份代码后来已提交。编码后在 §8 同步。
- **美术设计**：通过 Plan R1

---

## 8. 修订记录与 TDD 实测记录位

### 8.1 修订记录
- **R1（2026-12-25）**：初版。基于主线 `2c96650b` 实码核对 7 个能力的参数、默认值与准入错误码；列出 83 个已注册能力中未接入对话框的 65 个，其中 AG6 覆盖 7 个，AG6 之后剩余 58 个；定义 G0–G4 插入位置、目标轨道解析、剪映对齐细则、红线与 T1–T6。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码。

### 8.2 开工前提核验（待填）
- Plan R1 是否齐 4/4：是。音频、字幕导出、跨端、美术设计均通过。
- 编码起点主线 commit：规划基线 `2c96650b`。编码期间主线已合入 M16、C12、X13，现为 `d8e883eb`。这三份合入不涉及 `agent_approval_diff_card.dart`。
- 跨端不阻塞小注已核对：X13 `20bb2736`、C12 `a8434d83`、M16 `71702965` 已于合并提交进入 `d8e883eb`，不再是仅规划。

### 8.3 纯 RED 阶段证据（待填）
- 命令：`flutter test --no-pub test/agent_track_master_wipe_routing_ag6_20261225_test.dart`
- 结果：exit code 1。新增 8 条中 7 条失败、1 条静态守卫通过（`+1 -7`）。失败原因是路由尚未实现，符合纯 RED。

### 8.4 GREEN 与静态检查证据（待填）
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_track_master_wipe_routing_ag6_20261225_test.dart` → `No issues found!`
- AG6 测试 8/8 通过。
- 测试口径说明：夹具同时有主视频轨和画中画轨，裸说「视频轨静音」按 §3.2 属于多候选，fail-closed。T4 改用「主视频轨静音」指向唯一主视频轨，仍断言 `timeline.track.setVisualMuteSolo` 且 router 返回 `FEATURE_NOT_IMPLEMENTED`。
- 非空画中画轨按默认 `rejectIfNotEmpty` 删除时，dry-run 返回 `INVALID_TRACK_STATE`，此时看不到审批标记。明确「连同内容」后 dry-run 成功，且 `approvalRequired == true`。

### 8.5 串行回归证据（待填，仅云端 Linux）
- 串行 AG6 + AG5 + AG4 + AG3 + AG2 + AG1 + M1 + M2 = 63/63 `All tests passed!`

> 诚实边界：以上将来记录的结果只代表云端 Linux 下的静态检查与测试结果，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
