# Slice AG9 规划 R1：Agent 推入 / 滑动 / 闪黑闪白 / 缩放转场的添加与删除自然语言路由

> **状态**：规划 R1 已齐 4/4 同伴审查（字幕导出、跨端、音频、美术设计）；已按纯 RED → GREEN 完成编码与串行回归，待提交代码 4/4 复测。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `f7ae815d`（已含 AG8 合并 `79cffe88` 与 X16 合并 `f7ae815d`）。AG8 已合入，AG9 直接建立在主线之上，编码时 K1 已在基线中，不需要再等待或变基 AG8。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag9-agent-routing-20261225` / `jiujiu/ag9-agent-timeline-routing-20261225` · `origin` = 本地 `/workspace/agent-foundation-20261125` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG9 的每一条转场写入都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除均已合入主线（AG8 随 `79cffe88` 合入）。**本切片 AG9 继续这一项**：相邻视频片段切点上推入、滑动、闪黑/闪白、缩放转场的添加与删除。
3. 跨端工程互通与归档：X12、X13、X14、X15 已合入；X16 代码 `78dbaaa8` 已随 `f7ae815d` 合入。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。转场路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称这四类转场的预览与导出一致。
7. 美术设计与商业化 UI 工作台：M16、M17、M18、M19 已合入（M19 随 `b3024985` 合入）；M20 代码 `d79777d2`（`inspector_basic_color_mix_controls.dart`）、M21 规划 R1 `b18ac3e8`（`inspector_file_lut_push_controls.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16、A17、C14、X15 已合入；A18 代码 `27667f4a`（`audio_v024_qualification_bundle_strip.dart`）、C15 代码 `38d5d04a`（`caption_sidecar_roundtrip_audit_strip.dart`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG9 完成后，第 2 项仍有未接入 Agent 对话框的已注册能力（见 §2.3），不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 2. 实码核对（基线 `f7ae815d`，逐项读自源码，不凭记忆）

### 2.1 八个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`（第 2 节 Remaining 7 Transitions）；文档层行为来自 `packages/studio_document/lib/edit_algebra.dart`（`_pushTransitionEdit`、`_slideTransitionEdit`、`_dipToColorTransitionEdit`、`_zoomTransitionEdit`、`_requireLumaTargetsUnlocked`）以及 `push_transition.dart`、`slide_transition.dart`、`dip_to_color_transition.dart`、`zoom_transition.dart`。

| 能力 | 参数（schema） | 必填 | 文档层行为与准入错误码 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.transition.setPush` | `leftClipId`、`rightClipId` id；`before`、`after` 非负有理时间；`direction` ∈ {`left`, `right`, `up`, `down`} | 前四项 | 编译为 `SetPushTransition`，`direction` 缺省 `pushTransitionDefaultDirection = 'left'`。效果类型 `studio.fx/pushTransition`，归属序列。同一对片段已有推入转场时原地更新并保留 effectId；参数与启用状态都相同则原样返回。左片段不存在 → `CLIP_NOT_FOUND`；右片段不在同一轨 → `CLIP_NOT_FOUND`；轨道锁定或目标片段字段锁定 → `FIELD_LOCKED`；方向非法、两片段不相邻、时间不在帧网格、变速或曲线变速片段、与同一切点上的其他转场互斥 → `UNSUPPORTED_EDIT_TECHNIQUE`；素材余量不足 → `HANDLE_UNAVAILABLE`。 | reversibleEdit |
| `timeline.transition.removePush` | `effectId` id | `effectId` | 编译为 `RemovePushTransition`。按 effectId 查找，且该效果必须是 `studio.fx/pushTransition`，否则 `NOT_FOUND`；所在轨道不存在 → `NOT_FOUND`；轨道或目标片段锁定 → `FIELD_LOCKED`。 | reversibleEdit |
| `timeline.transition.setSlide` | 同 setPush：`leftClipId`、`rightClipId`、`before`、`after`、`direction` ∈ {`left`, `right`, `up`, `down`} | 前四项 | 编译为 `SetSlideTransition`，`direction` 缺省 `slideTransitionDefaultDirection = 'left'`。效果类型 `studio.fx/slideTransition`。准入与错误码同推入（`CLIP_NOT_FOUND`、`FIELD_LOCKED`、`UNSUPPORTED_EDIT_TECHNIQUE`、`HANDLE_UNAVAILABLE`）。 | reversibleEdit |
| `timeline.transition.removeSlide` | `effectId` | `effectId` | 编译为 `RemoveSlideTransition`。effectId 不存在或不是 `studio.fx/slideTransition` → `NOT_FOUND`；锁定 → `FIELD_LOCKED`。 | reversibleEdit |
| `timeline.transition.setDipToColor` | `leftClipId`、`rightClipId`、`before`、`after`；`colorRgb` 为 3 个 0–255 整数 | 前四项 | 编译为 `SetDipToColorTransition`，`colorRgb` 缺省 `dipToColorDefaultRgb = [0, 0, 0]`（黑色）。效果类型 `studio.fx/dipToColorTransition`。`requireValidDipToColorRgb` 只校验 3 个 0–255 整数，不限定黑白；本切片路由层只产出黑色或白色，不产出其他颜色。其余准入与错误码同推入。 | reversibleEdit |
| `timeline.transition.removeDipToColor` | `effectId` | `effectId` | 编译为 `RemoveDipToColorTransition`。effectId 不存在或不是 `studio.fx/dipToColorTransition` → `NOT_FOUND`；锁定 → `FIELD_LOCKED`。 | reversibleEdit |
| `timeline.transition.setZoom` | `leftClipId`、`rightClipId`、`before`、`after`；`mode` ∈ {`zoomIn`, `zoomOut`} | 前四项 | 编译为 `SetZoomTransition`，`mode` 缺省 `zoomTransitionDefaultMode = 'zoomIn'`。效果类型 `studio.fx/zoomTransition`。其余准入与错误码同推入。 | reversibleEdit |
| `timeline.transition.removeZoom` | `effectId` | `effectId` | 编译为 `RemoveZoomTransition`。effectId 不存在或不是 `studio.fx/zoomTransition` → `NOT_FOUND`；锁定 → `FIELD_LOCKED`。 | reversibleEdit |

参数校验失败由路由器返回 `TOOL_SCHEMA_INVALID`（时间不是 `{n, d}` 有理对象时为 `TIME_ENCODING`）；未注册能力返回 `CAPABILITY_UNKNOWN`。`before` / `after` 一律以 `Q.toJson()` 的 `{n, d}` 形式写入，与 AG6 擦除转场一致。

**存储位置**：这四类转场与 AG6 擦除转场一样，是序列归属的 `effects` 条目，参数里带 `leftClipId`、`rightClipId`、`cut`、`before`、`after`，不是 `transitions` 数组里的叠化条目。因此删除时按 AG6 `removeWipe` 的方式在 `json['effects']` 中按 `type` 查找 effectId。

**单步约束**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`。因此 AG9 每个意图只生成 **1 个步骤**，一次只处理一个切点上的一种转场。

**`syncLock` 说明**：八个能力都不涉及轨道新建，不传、不改、不打开 `syncLock`。

### 2.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG8 之后）

1. G0 字幕轨守卫（AG6）；H6 画布背景色（AG7）
2. 1 字幕（「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. K1 关键帧（AG8，含「关键帧 / keyframe」即接管，不全则 fail-closed）
4. 2 标记（「标记 / 打点 / marker」）→ `timeline.marker.set`
5. G1 擦除转场（AG6；含「擦除 / wipe」且不含「亮度 / 光圈 / 时钟」等）
6. 2b 叠化（「叠化 / 转场 / dissolve」）
7. 2c 不透明度 → `clip.setOpacity`
8. 2d 变换（「缩放 / 放大 / 缩小 / 旋转 / scale / rotate」等）→ `clip.setTransform`
9. 2e 滑移；2f 滑动（「滑动 / slide」）→ `clip.slide`；2g 滚动剪辑；2h 波纹修剪
10. G2 轨道增删与锁定（AG6）；H1–H5 编组 / 留空隙删除 / 解除链接 / 提取音频 / 链接（AG7）
11. 3 波纹删除；4 裁剪；5 切分；6 删除；6b 移动
12. G3 主总线；G4 轨道静音 / 独奏
13. 7 音量 → `audio.setClipGain`
14. 重命名 → `project.rename`
15. 其余 → `timeline.intent.unrecognized`

**现状冲突（实码）**：
- 「推入转场 1 秒」「滑动转场 1 秒」「闪黑转场 1 秒」「缩放转场 1 秒」都含「转场」，目前落入 2b，被当成叠化。
- 「滑动转场」若不含「转场」二字（如「slide transition」）会落入 2f `clip.slide`。
- 「缩放转场」若先经过 2d，会被当成片段缩放。
- 「删除推入转场」若落到第 6 步，会被当成删除片段。

### 2.3 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`（`timeline_capability_catalog.dart`、`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`）：目录共注册 **83** 个 `timeline.*` 能力。主线 `f7ae815d` 的对话框引用了其中 39 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG8 的口径属于豁免（视频 / 字幕轨静音独奏在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`），仍计入未接入。因此 AG8 之后未接入 **45** 个，与 AG8 规划 §8.6 一致。

**AG9 覆盖项（8）**：`timeline.transition.setPush`、`timeline.transition.removePush`、`timeline.transition.setSlide`、`timeline.transition.removeSlide`、`timeline.transition.setDipToColor`、`timeline.transition.removeDipToColor`、`timeline.transition.setZoom`、`timeline.transition.removeZoom`。

**AG9 之后仍剩余的 Agent 路由项（37）**，继续留在第一组第 2 项：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 其余转场（6）：`timeline.transition.setLumaWipe`/`removeLumaWipe`、`setIrisWipe`/`removeIrisWipe`、`setClockWipe`/`removeClockWipe`。
- 关键帧（2）：`timeline.keyframe.setRasterEffect`、`timeline.keyframe.removeRasterEffect`。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`（需要会话剪贴板载荷，公共签名拿不到，不伪造）。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**为什么选这 8 个**：它们同属「转场」这一组剪映高频操作（在两个相邻片段的切点上加一种转场，或删掉它），添加时的参数都能从原话、选中片段、播放头和文档本身确定：切点由既有 `_resolveAdjacentVideoClipPair` 确定，时长由原话显式给出，方向 / 颜色 / 模式要么由原话给出，要么使用编译器登记的默认值；删除时的 effectId 由文档中的 `effects` 确定。都是单步 reversibleEdit，天然满足 1 步 Undo/Redo。

**为什么不选其余 6 个转场**：`timeline.transition.setLumaWipe` 的 `softness` 是必填参数，schema 为 0.0–1.0，文档层 `lumaWipeSoftnessMin = 0.001`、`lumaWipeSoftnessMax = 0.5`，没有登记默认值；原话不给柔化值时只能编造或静默补默认，留给后续切片单独定义「必须显式给出柔化值」的口径。光圈、时钟擦除本身参数可解析，但与亮度擦除同属「其余擦除」一组，且 AG6 G1 已用「亮度 / 光圈 / 时钟」把它们从普通擦除中排除，后续切片一并处理更清晰。

**为什么不选效果组**：`timeline.effect.setFileLut` 必填 `cubeText`（内联 .cube 文本，1–262144 字符），提示词、选中片段、播放头和文档都给不出这份外部文本；`timeline.effect.setSpeedCurve` 必填至少 2 个 `{u, rate}` 控制点，自然语言无法在不编造曲线的情况下确定；`removeSpeedCurve` 与 `setEnabled` 需要 `effectId`，且 `setEnabled` 还要区分任意效果类型。`setCrop` 与 `setColorBasic` 可以确定性解析，但与 LUT、曲线变速不同组，留作后续切片。

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜切点、不静默补时长、不把一种转场改写成另一种。

### 3.1 插入位置与优先级（精确）

新增 **L1 转场分支**，插入在 **K1 关键帧（AG8）之后、2 标记之前**。

- 放在 K1 之后：含「关键帧 / keyframe」的原话保持 AG8 处理，例如「在播放头添加缩放关键帧」不会被 AG9 接管。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- 放在标记之前，并且同时早于 G1 擦除、2b 叠化、2d 变换、2f 滑动和第 6 步删除，覆盖 §2.2 列出的全部冲突。
- 相对 AG1–AG8：不改任何既有分支的条件、参数与顺序，只在上述位置插入 L1。

L1 只在原话命中 §3.2 的**明确转场类型词**时接管。一旦接管，参数不全或切点歧义就返回 `unrecognizedPlan()`，**不向后落入** `marker.set`、`setWipe`、`setDissolve`、`clip.setTransform`、`clip.slide` 或 `clip.delete`。不含这些类型词的原话完全不受影响。

不改公共函数签名 `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead, selectedClipIds})`。

### 3.2 转场类型词（必须明确说出类型）

| 类型 | 触发词 | 添加 | 删除 |
| --- | --- | --- | --- |
| 推入 | 「推入」「推入转场」，或英文 `push transition` | `transition.setPush` | `transition.removePush` |
| 滑动 | 「滑动转场」，或英文 `slide transition` | `transition.setSlide` | `transition.removeSlide` |
| 闪黑 / 闪白 | 「闪黑」「闪白」「闪黑转场」「闪白转场」，或英文 `dip to color` | `transition.setDipToColor` | `transition.removeDipToColor` |
| 缩放 | 「缩放转场」，或英文 `zoom transition` | `transition.setZoom` | `transition.removeZoom` |

- 单独的「滑动 / slide」不含「转场」，不触发 L1，仍由 2f 处理为 `timeline.clip.slide`。
- 单独的「缩放 / 放大 / 缩小」不含「转场」，不触发 L1，仍由 2d 处理为 `timeline.clip.setTransform`。
- 单独的「转场 / 叠化 / dissolve」不含类型词，不触发 L1，仍由 2b 处理为叠化。
- 「擦除转场」不含上表类型词，仍由 G1 处理。
- 命中两个及以上类型（如「推入转场和滑动转场」）→ fail-closed。
- 命中一个类型，同时又含「叠化 / dissolve」或「擦除 / wipe」 → fail-closed，不改写成叠化或擦除。

### 3.3 添加还是删除

- **删除**：「删除 / 删掉 / 移除 / 去掉 / 取消 / remove / delete」与类型词同时出现 → 删除。
- **添加**：其余命中类型词的原话 → 添加（「添加 / 加 / 设置 / add / set」均可，也可省略动词）。
- 删除不需要时长、方向、颜色或模式；删除原话里带了这些内容时忽略，只按类型与切点定位 effectId。

### 3.4 添加时的切点（对齐剪映：转场加在两个相邻片段之间）

复用既有 `_resolveAdjacentVideoClipPair`，选中口径用 AG5 `ag5ValidSelected`（存在于首个序列、非 gap，按输入顺序去重，`playhead == null` 时也读取），与 AG6 擦除一致：

1. 有效选中恰好 2 条：二者必须是同一视频轨上首尾相接的相邻片段，否则 fail-closed。
2. 有效选中多于 2 条 → fail-closed。
3. 否则若 `playhead` 恰好落在某个相邻切点上，且该切点唯一 → 该切点。
4. 否则若整个根序列只有 1 个相邻视频切点 → 该切点。
5. 其余 → fail-closed。不默认取第一对片段，也不在多个切点之间猜测。

对齐剪映：转场只能放在两个相邻片段的衔接处；衔接处不明确时不自动放到别处。

### 3.5 添加时的时长（必须显式给出）

- 复用 AG6 `_ag6WipeTotal(trimmed, fps)`：
  - 「N 帧 / N frames」→ `fps.frameTime(N)`，N = 0 → fail-closed；
  - 「N 毫秒 / N ms」→ 精确换算后按帧率量化（ties to even）；
  - 「N 秒 / N s / N sec」→ 精确换算后按帧率量化（ties to even）。
- 没有时长，或时长为 0 → fail-closed。**不沿用** 2b 叠化 `_parseTransitionDurationSec` 缺省 0.5 秒的行为。
- 总时长按 AG6 擦除的方式对半拆分：`before = fps.quantize(total / 2)`，`after = total − before`；`before + after ≤ 0` → fail-closed。
- 拆分后若不满足文档层帧网格或素材余量，不在路由层改写，仍路由，由文档层返回 `UNSUPPORTED_EDIT_TECHNIQUE` / `HANDLE_UNAVAILABLE`，在审批卡内联显示。

对齐剪映：转场时长是用户明确设置的参数；对话框里没说时长时，不替用户选一个时长。

### 3.6 方向、颜色与模式

**推入、滑动的方向**：复用 AG6 `_ag6WipeDirection`。
- 「向左 / 往左 / 从右向左 / left」→ `left`；「向右 / 往右 / 从左向右 / right」→ `right`；「向上 / 往上 / 从下向上 / up」→ `up`；「向下 / 往下 / 从上向下 / down」→ `down`。
- 命中两个及以上方向 → `_ag6WipeDirection` 返回空串 → fail-closed。
- 没有方向词 → 不写 `direction`，使用编译器默认 `left`（与 AG6 擦除省略方向时的做法一致）。

**闪黑 / 闪白的颜色**：
- 含「闪黑」→ `colorRgb: [0, 0, 0]`。
- 含「闪白」→ `colorRgb: [255, 255, 255]`。
- 只说 `dip to color` 而未指明黑白：若含「黑色 / 黑 / black」→ 黑色；含「白色 / 白 / white」→ 白色；都没有 → 不写 `colorRgb`，使用编译器默认黑色。
- 同时出现黑与白 → fail-closed。
- 出现其他颜色（「红色 / 蓝色 / 绿色 / 黄色 / red / blue / green / yellow」等）→ fail-closed。文档层虽然接受任意 0–255 RGB，但本切片不把颜色名映射成自定 RGB，避免编造。

**缩放转场的模式**：
- 「推进 / 放大 / zoom in / zoomin」→ `zoomIn`。
- 「拉远 / 缩小 / zoom out / zoomout」→ `zoomOut`。
- 同时出现推进与拉远 → fail-closed。
- 都没有 → 不写 `mode`，使用编译器默认 `zoomIn`。

### 3.7 删除时的 effectId

按 AG6 `removeWipe` 的查找方式，只把 `type` 换成对应类型：推入 `studio.fx/pushTransition`、滑动 `studio.fx/slideTransition`、闪黑/闪白 `studio.fx/dipToColorTransition`、缩放 `studio.fx/zoomTransition`。

1. 在 `json['effects']` 中筛出该 `type` 的效果。
2. 有效选中恰好 2 条：取参数中 `leftClipId` 与 `rightClipId` 正好是这两条的效果；恰好 1 个 → 其 `id`，否则 fail-closed。
3. 否则若该类型效果恰好 1 个 → 其 `id`。
4. 否则若 `playhead != null`，且参数 `cut` 等于播放头的该类型效果恰好 1 个 → 其 `id`。
5. 其余（没有该类型转场、多个且无法唯一定位）→ fail-closed。

与 AG6 相同的既有口径如实记录：第 3 步在该类型全片只有 1 个转场时直接选它，即使当前选中的是别的片段。AG9 不单独改变这一口径，避免与已合入的擦除删除行为不一致。

### 3.8 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步。添加时 `args` 含 `leftClipId`、`rightClipId`、`before`、`after`（`{n, d}`），以及原话明确给出的 `direction` / `colorRgb` / `mode`；删除时 `args` 只含 `effectId`。
- 审批卡沿用既有内联 Diff 展示步骤与参数；用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 移除刚加的转场，或恢复刚删掉 / 被更新覆盖的转场；Redo 重做。
- 文档层拒绝时，文档不变，错误码（如 `HANDLE_UNAVAILABLE`、`FIELD_LOCKED`、`UNSUPPORTED_EDIT_TECHNIQUE`、`NOT_FOUND`）内联显示。

### 3.9 多端说明

AG9 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内、K1 之后、2 标记之前新增 L1 分支，以及私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG8 既有分支。可调用同文件既有的 `_resolveAdjacentVideoClipPair`、`_ag6WipeTotal`、`_ag6WipeDirection`、`_rootSequenceFrameRate`、`ag6Step`，不修改它们。
2. `packages/studio_editor_ui/test/agent_transition_routing_ag9_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag9-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**AG8 依赖**：AG8 已随 `79cffe88` 合入主线 `f7ae815d`，本分支已在 `f7ae815d` 上，K1 已在基线中。编码直接在此基线上进行，不需要等待 AG8，也不需要变基。

**与在途切片零文件冲突（已只读核对）**：
- M20：`/workspace/studio-art-m20-inspector-basic-color-mix-dark-touch-20261225` @ `d79777d2`，改 `inspector_basic_color_mix_controls.dart`、其测试与规划。
- M21：`/workspace/studio-art-m21-inspector-file-lut-transitions-dark-touch-20261225` @ `b18ac3e8`（规划），新增 `docs/plans/2026-12-25-slice-m21-inspector-file-lut-transitions-dark-touch.md`；编码范围为其规划所列 `inspector_file_lut_push_controls.dart` 及其测试。
- A18：`/workspace/studio-audio-a18-v024-qualification-bundle-polish-20261225` @ `27667f4a`，改 `audio_v024_qualification_bundle_strip.dart`、其测试与规划。
- C15：`/workspace/studio-caption-c15-20261225` @ `38d5d04a`，改 `caption_sidecar_roundtrip_audit_strip.dart`、其测试与规划。

以上均不涉及 `agent_approval_diff_card.dart`，与 AG9 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`，不引入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG8 的做法，用 `dart:io` 读取库源码做静态守卫。
- 不打开 `ExplicitSourceCaptionCrop`（源字幕裁切保持既有关闭口径）。
- 字幕不烧录：不改 `styleEffectId == null` 口径，不把字幕或标记写进预览或 MP4；含字幕词的原话保持既有字幕分支。
- 不传、不改、不打开 `syncLock`。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`，不改 `SetAudioTrackState`。
- 不改任何永久诚实锁：`directRtcAvailable=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`。
- 不推送、不合入 `main`、不 force-push。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称六端、真机、PEC 整体一致、付费接口或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 推入转场添加**：「添加推入转场 1 秒」+ 唯一相邻视频切点 → `timeline.transition.setPush`，`before + after = 1 秒`（按帧量化后对半拆分），不写 `direction`；「向右推入转场 1 秒」→ `direction: 'right'`；「向左向右推入转场 1 秒」→ `unrecognized`；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 滑动转场添加与 AG5 零回退**：「添加滑动转场 1 秒」→ `timeline.transition.setSlide`，不落入 `clip.slide`，也不落入 `setDissolve`；「向上滑动转场 12 帧」→ `direction: 'up'`；「滑动 10 帧」（不含转场类型词）仍 → `timeline.clip.slide`。
- **T3 闪黑 / 闪白转场**：「添加闪黑转场 1 秒」→ `timeline.transition.setDipToColor`，`colorRgb: [0, 0, 0]`；「添加闪白转场 1 秒」→ `colorRgb: [255, 255, 255]`；「dip to color transition 1 s」不写 `colorRgb`；「闪黑闪白转场 1 秒」→ `unrecognized`；「红色 dip to color transition 1 s」→ `unrecognized`。
- **T4 缩放转场与 2d 零回退**：「添加缩放转场 1 秒」→ `timeline.transition.setZoom`，不写 `mode`，不落入 `clip.setTransform`；「拉远缩放转场 1 秒」→ `mode: 'zoomOut'`；「推进并拉远缩放转场 1 秒」→ `unrecognized`；「缩放 120%」仍 → `clip.setTransform`。
- **T5 删除四类转场**：「删除推入转场」「移除滑动转场」「去掉闪白转场」「删除缩放转场」分别 → `removePush` / `removeSlide` / `removeDipToColor` / `removeZoom`，`effectId` 为文档中该类型效果的 id，不落入 `clip.delete`；该类型转场不存在 → `unrecognized`，文档不变；effectId 指向其他类型时由文档层返回 `NOT_FOUND`（路由层不会产生这种 id）。
- **T6 时长与切点的 fail-closed**：「添加推入转场」（无时长）→ `unrecognized`，不使用 0.5 秒；存在多个相邻切点、未选中 2 条、播放头不在切点 → `unrecognized`；选中 2 条但不相邻 → `unrecognized`；选中 3 条 → `unrecognized`；选中 2 条相邻片段 + 播放头为空 → 仍可按选中对路由。
- **T7 审批 Diff 预览与文档层拒绝**：「添加推入转场 1 秒」的 dryRun 计划为单步，审批卡内联展示该步骤，不弹窗；apply 计划沿用 dryRun 的 `planId`；同一对片段已有叠化时再加推入 → 路由后文档层返回 `UNSUPPORTED_EDIT_TECHNIQUE`，文档不变；素材余量不足 → `HANDLE_UNAVAILABLE`，文档不变。
- **T8 既有意图零回退**：「添加叠化转场 1 秒」仍 → `setDissolve`；「添加转场」仍按 2b 既有行为；「擦除转场 1 秒」仍 → `setWipe`；「删除擦除转场」仍 → `removeWipe`；「在播放头添加缩放关键帧 120%」仍由 K1 处理；「添加字幕：推入转场」仍 → `caption.set`；「添加标记」仍 → `marker.set`；「亮度擦除转场 1 秒」不被 AG9 接管。
- **T9 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart`；串行回归 AG8、AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_transition_routing_ag9_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_transition_routing_ag9_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_keyframe_routing_ag8_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_track_master_wipe_routing_ag6_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_visual_and_transition_routing_ag4_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_selected_clip_priority_ag3_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_placeholder_source_projection_ag2_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_timeline_routing_playhead_ag1_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_approval_diff_card_m1_test.dart
flutter test --no-pub --concurrency=1 test/agent_quick_intents_undo_bar_m2_20261225_test.dart
```

---

## 7. 规划同行互审记录（4/4）

- **字幕导出**：通过 ✅（AG9 规划 R1 `0cd842de`；新增 L1 位于字幕分支与 K1 关键帧之后，仅明确转场类型词接管）。
- **音频**：通过 ✅（AG9 规划 R1 `0cd842de`；L1 对 AG8 音频增益关键帧零冲突，不传/不改/不打开 `syncLock`，保留 `i023Closed=false`）。
- **跨端**：通过 ✅（AG9 规划 R1 `0cd842de`；L1 位序、缺时长 Fail-Closed、严格 3 文件、零新增 import）。
- **美术设计**：通过 ✅（AG9 规划 R1 `0cd842de`，规划齐 4/4，可按纯 RED → GREEN 开工）。

规划 R1 已齐 4/4，进入编码。

---

## 8. 修订记录与 TDD 实测记录位

### 8.1 修订记录
- **R1（2026-12-25）**：初版。基于主线 `f7ae815d`（已含 AG8 `79cffe88`）实码核对 8 个转场能力的参数、默认值与准入错误码，以及删除时按 `effects` 类型与切点查找 effectId 的方式；列出 83 个已注册能力中 AG8 之后未接入对话框的 45 个，其中 AG9 覆盖 8 个，AG9 之后剩余 37 个；说明不选亮度擦除（`softness` 必填且无默认值）与效果组（LUT 需要外部 .cube 文本、曲线变速需要控制点）的原因；定义 L1 插入位置（K1 之后、2 标记之前）、明确类型词、切点判定、显式时长、方向 / 颜色 / 模式解析、删除查找、剪映对齐细则、零文件冲突核对、红线与 T1–T9。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

### 8.2 开工前提核验
- 规划 R1 `0cd842de` 齐 4/4 后开工。分支 `jiujiu/ag9-agent-timeline-routing-20261225` 基于 `f7ae815d`。
- 主线此后推进到 `caa5eed8`（M20、A18、C15 合入）。`git diff --name-only f7ae815d caa5eed8` 共 9 个文件，与 AG9 的 3 个文件零交集，因此未变基。
- 新工作区缺少 `.dart_tool`，先执行 `flutter pub get`；该命令顺带改写了 `apps/studio_demo/analysis_options.yaml`，已 `git checkout` 还原，不计入变更。

### 8.3 纯 RED 阶段证据
- 只新增 `packages/studio_editor_ui/test/agent_transition_routing_ag9_20261225_test.dart`，库文件未改。
- `flutter test --no-pub --concurrency=1 test/agent_transition_routing_ag9_20261225_test.dart` → **`PURE_RED_EXIT_CODE=1`**，**`+2 -8`**：T1–T7 共 8 条失败（T7 含 2 条），T8、T9 通过。
- 失败原因均为功能缺失：T1/T2/T3/T4/T7 期望 `setPush` / `setSlide` / `setDipToColor` / `setZoom`，实际 `timeline.intent.unrecognized`；T5 应用添加计划时 `CAPABILITY_UNKNOWN Unknown capability timeline.intent.unrecognized`；T6 在播放头位于 4 秒切点时「添加推入转场 1 秒」实际落入 `timeline.transition.setDissolve`。
- 首次 RED 中 T8 把「在播放头添加缩放关键帧 120%」期望为 `keyframe.setTransform`，但 AG8 对不带「水平 / 垂直」的「缩放关键帧」本就按通道歧义 fail-closed（`unrecognized`）。已改为断言该句不被 AG9 接管且保持 `unrecognized`，并补「在播放头添加水平缩放关键帧 120%」→ `timeline.keyframe.setTransform`，随后重跑 RED，结果同上。

### 8.4 GREEN 与静态检查证据
- 在 `buildAgentTimelinePlanFromIntent` 中 K1 之后、2 标记之前插入 L1；文件末尾新增私有辅助 `_ag9TransitionKind`、`_ag9DipColor`、`_ag9ZoomMode`、`_ag9BuildTransitionPlan` 与类型 / 能力映射常量。库文件只增不删（`+208/-0`），公共签名不变，零新增 import，AG1–AG8 既有分支未改。
- GREEN 过程中修正两处测试期望（均非实现缺陷）：
  - T2「滑动 10 帧」：AG5 `clip.slide` 需要明确方向，无方向时 AG5 本就返回 `unrecognized`。改为「向右滑动 10 帧」「slide right 10 frames」→ `timeline.clip.slide`，并断言无方向的「滑动 10 帧」不被 AG9 接管。
  - T6「缩放擦除转场 1 秒」不含连续类型词「缩放转场」，按 §3.2 不触发 L1，仍由 G1 处理为 `setWipe`。改为含类型词的「缩放转场擦除 1 秒」，断言 fail-closed。
- `flutter test --no-pub --concurrency=1 test/agent_transition_routing_ag9_20261225_test.dart` → **`+10 All tests passed!`**。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_transition_routing_ag9_20261225_test.dart` → **`No issues found!`**（先出现的字符串拼接 / 多余花括号 info 已修正）。
- 静态守卫：库文件 import 列表与基线一致（7 条），过滤注释后无 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart`。

### 8.5 串行回归证据（仅云端 Linux）
`flutter test --no-pub --concurrency=1`，逐个文件串行：

| 文件 | 结果 |
| --- | --- |
| `test/agent_keyframe_routing_ag8_20261225_test.dart` | 9/9 |
| `test/agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` | 9/9 |
| `test/agent_track_master_wipe_routing_ag6_20261225_test.dart` | 8/8 |
| `test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart` | 18/18 |
| `test/agent_visual_and_transition_routing_ag4_20261225_test.dart` | 6/6 |
| `test/agent_selected_clip_priority_ag3_20261225_test.dart` | 6/6 |
| `test/agent_placeholder_source_projection_ag2_20261225_test.dart` | 5/5 |
| `test/agent_timeline_routing_playhead_ag1_20261225_test.dart` | 5/5 |
| `test/agent_approval_diff_card_m1_test.dart` | 9/9 |
| `test/agent_quick_intents_undo_bar_m2_20261225_test.dart` | 6/6 |

合计 **81/81** 全绿，另加 AG9 自身 10/10。

### 8.6 最终提交说明
编码提交仅含 3 个文件：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`、`packages/studio_editor_ui/test/agent_transition_routing_ag9_20261225_test.dart`、本规划文档。未推送，`origin push=DISABLED`，未合入 `feat/studio-foundation-20261125`，待代码 4/4 复测。AG9 之后 Agent 对话框仍有 37 个已注册能力未接入，第一组第 2 项不标完成；两组总清单全部保留。

> 诚实边界：本规划只定义云端 Linux 下的静态检查与 Widget 测试口径，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
