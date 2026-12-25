# Slice AG8 规划 R1：Agent 不透明度 / 二维变换 / 音频增益关键帧的添加与删除自然语言路由

> **状态**：规划 R1 已齐 4/4 同伴审查；代码已按纯 RED → GREEN 完成，待 4/4 代码复测。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `fe012b11`（已含 AG7 `3a05f542` 与 M18 `0e73ac9e`）。AG7 已合入，AG8 直接建立在主线之上，不依赖未合入的前置切片。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag8-agent-routing-20261225` / `jiujiu/ag8-agent-timeline-routing-20261225` · `origin` = 本地 `/workspace/agent-foundation-20261125` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG8 的每一条关键帧写入都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色均已合入主线（AG7 随 `35c39776` 合入）。**本切片 AG8 继续这一项**：选中片段上不透明度、二维变换（单通道）、音频增益关键帧的添加与删除。
3. 跨端工程互通与归档：X12、X13、X14 已合入；X15 代码 `feed0450`（`collab_edit_panel.dart`）待同伴复测。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。关键帧路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称关键帧动画的预览与导出一致。
7. 美术设计与商业化 UI 工作台：M16、M17、M18 已合入（M18 随 `fe012b11` 合入）；M19 规划 R1 `1df9f09e`（`hw_codec_diagnostics_panel.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16 已合入；A17 规划 R1 `52a08f61`（`audio_i023_closure_evidence_gate_strip.dart`）、C14 规划 R1 `f741c785`（`caption_sidecar_bundle_export_strip.dart`）、X15 代码 `feed0450` 在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG8 完成后，第 2 项仍有未接入 Agent 对话框的已注册能力（见 §2.3），不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 2. 实码核对（基线 `fe012b11`，逐项读自源码，不凭记忆）

### 2.1 六个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`（第 3 节 Keyframes）；文档层行为来自 `packages/studio_document/lib/edit_algebra.dart`（`_opacityKeyframeEdit`）、`transform_edit.dart`（`_transformKeyframeEdit`）、`clip_gain_edit.dart`（`_gainKeyframeEdit`）、`effect_registry.dart`（`identityTransform2d`）。

| 能力 | 参数（schema） | 必填 | 文档层行为与准入错误码 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.keyframe.setOpacity` | `clipId` id；`localTime` 非负有理时间；`value` 0.0–1.0；`interpolation` ∈ {`linear`, `hold`} | `clipId`、`localTime`、`value` | 编译为 `SetOpacityKeyframe`，`interpolation` 缺省 `linear`。只接受视频轨上的有源片段，否则 `UNSUPPORTED_EDIT_TECHNIQUE`；片段不存在 → `CLIP_NOT_FOUND`；轨道或效果字段锁定 → `FIELD_LOCKED`；`localTime` 不在 [0, 片段时长] → `KEYFRAME_OUT_OF_RANGE`（**闭区间，片段末尾允许**）；不在帧网格 → `KEYFRAME_NOT_ON_FRAME`；值越界 → `OPACITY_RANGE`。片段没有 opacity 效果时新建一个，并把静态参数写为该值；同一时刻已有关键帧则覆盖；值与插值都相同 → 原样返回。 | reversibleEdit |
| `timeline.keyframe.removeOpacity` | `clipId`；`localTime` | 两者 | 编译为 `RemoveOpacityKeyframe`。准入同上（视频轨、锁定、范围、帧网格）；该时刻没有关键帧或没有 opacity 效果 → `KEYFRAME_NOT_FOUND`。 | reversibleEdit |
| `timeline.keyframe.setTransform` | `clipId`；`localTime`；`param` ∈ `identityTransform2d` 的 7 个键：`translateX`、`translateY`、`scaleX`、`scaleY`、`rotationDeg`、`anchorX`、`anchorY`；`value` 数字；`interpolation` ∈ {`linear`, `hold`} | `clipId`、`localTime`、`param`、`value` | 编译为 `SetTransformKeyframe`。**一次只写一个通道**。只接受视频轨有源片段；范围与帧网格同上；缩放通道要求 0 < 值 ≤ 100，且 ≥ 0.000001，否则 `TRANSFORM_SCALE_RANGE` / `TRANSFORM_CPU_PROFILE_RANGE`；锚点通道要求 [0, 1]，否则 `TRANSFORM_ANCHOR_RANGE`；位移与旋转绝对值 ≤ 1000000。关键帧总数上限 256，超出 → `TRANSFORM_KEYFRAME_LIMIT`。没有 transform2d 效果时以恒等值新建。 | reversibleEdit |
| `timeline.keyframe.removeTransform` | `clipId`；`localTime`；`param` | 三者 | 编译为 `RemoveTransformKeyframe`。按「通道 + 时刻」精确删除；不存在 → `KEYFRAME_NOT_FOUND`。 | reversibleEdit |
| `timeline.keyframe.setGain` | `clipId`；`localTime`；`gainDb` 数字；`interpolation` ∈ {`linear`, `hold`} | `clipId`、`localTime`、`gainDb` | 编译为 `SetGainKeyframe`。**只接受音频轨片段**，视频片段 → `UNSUPPORTED_EDIT_TECHNIQUE`；锁定 → `FIELD_LOCKED`；范围同上；`localTime` 必须落在 48000 Hz 采样网格（`quantizeAudioSample`），否则 `KEYFRAME_NOT_ON_SAMPLE`；`gainDb` 须有限且 ∈ [-96, 12]，否则 `AUDIO_PARAMETER_RANGE`。没有 gain 效果时新建，静态参数为 0 dB。 | reversibleEdit |
| `timeline.keyframe.removeGain` | `clipId`；`localTime` | 两者 | 编译为 `RemoveGainKeyframe`。只接受音频轨片段；该时刻没有关键帧 → `KEYFRAME_NOT_FOUND`。 | reversibleEdit |

参数校验失败由路由器返回 `TOOL_SCHEMA_INVALID`（时间不是 `{n, d}` 有理对象时为 `TIME_ENCODING`）；未注册能力返回 `CAPABILITY_UNKNOWN`。`localTime` 一律以 `Q.toJson()` 的 `{n, d}` 形式写入，与 AG1–AG7 写入 `at`、`time` 的方式一致。

**单步约束（如实记录）**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`（「Multi-step atomic apply requires Undo R1 U1 CompoundEditOperation support」）。因此 AG8 每个意图只生成 **1 个步骤**，一次只写一个变换通道，不把「等比缩放」拆成 `scaleX` + `scaleY` 两步。

**`syncLock` 说明**：六个能力都不涉及轨道新建，不传、不改、不打开 `syncLock`。

### 2.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG7 之后）

1. G0 字幕轨守卫（AG6）；H6 画布背景色（AG7）
2. 1 字幕（「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. 2 标记（「标记 / 打点 / marker」）→ `timeline.marker.set`
4. G1 擦除转场（AG6）；2b 叠化
5. 2c 不透明度（「不透明度 / 透明度 / opacity」）→ `clip.setOpacity`
6. 2d 变换（「缩放 / 放大 / 缩小 / 旋转 / scale / rotate」等）→ `clip.setTransform`
7. 2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
8. G2 轨道增删与锁定（AG6）；H1–H5 编组 / 留空隙删除 / 解除链接 / 提取音频 / 链接（AG7）
9. 3 波纹删除；4 裁剪；5 切分；6 删除；6b 移动
10. G3 主总线；G4 轨道静音 / 独奏
11. 7 音量（「音量 / 增益 / 降音 / gain / audio」）→ `audio.setClipGain`
12. 重命名 → `project.rename`
13. 其余 → `timeline.intent.unrecognized`

由此得到的冲突事实：
- 「关键帧打点」含「打点」，若不提前拦截会落入第 2 步 `marker.set`，凭空新增一个标记。
- 「在播放头添加不透明度关键帧 50%」含「不透明度」，会落入 2c，把静态不透明度改成 50%，而不是打关键帧。
- 「旋转关键帧 30 度」「缩放关键帧」含「旋转 / 缩放」，会落入 2d 改静态变换。
- 「删除不透明度关键帧」含「删除」，若不提前拦截会落入第 6 步 `clip.delete`，删除整个片段。
- 「音量关键帧 -6dB」「gain keyframe」含「音量 / gain」，会落入第 7 步 `setClipGain`。

已接入对话框的能力共 **32** 个：AG1–AG5 的 18 个、AG6 的 7 个、AG7 的 7 个。

### 2.3 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`（`timeline_capability_catalog.dart`、`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`）：目录共注册 **83** 个 `timeline.*` 能力。AG7 之后对话框已接入 32 个，未接入 **51** 个（与 AG7 规划 §8.6「AG7 之后仍剩 51 个」一致）。

**AG8 覆盖项（6）**：`timeline.keyframe.setOpacity`、`timeline.keyframe.removeOpacity`、`timeline.keyframe.setTransform`、`timeline.keyframe.removeTransform`、`timeline.keyframe.setGain`、`timeline.keyframe.removeGain`。

**AG8 之后仍剩余的 Agent 路由项（45）**，继续留在第一组第 2 项：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 其余转场（14）：`setLumaWipe`/`removeLumaWipe`、`setPush`/`removePush`、`setSlide`/`removeSlide`、`setDipToColor`/`removeDipToColor`、`setIrisWipe`/`removeIrisWipe`、`setClockWipe`/`removeClockWipe`、`setZoom`/`removeZoom`（均为 `timeline.transition.*`）。
- 关键帧（2）：`timeline.keyframe.setRasterEffect`、`timeline.keyframe.removeRasterEffect`（裁剪 / 基础调色关键帧，需要 `effectType` + `param` 两级判定，留给后续切片）。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`（需要会话剪贴板载荷，公共签名拿不到，不伪造）。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**为什么选这 6 个**：它们同属「关键帧」这一组剪映高频操作（在播放头处给选中片段的某个属性打点或删点），都由真实 `studio_document` 命令支撑，参数都能从原话、选中片段、播放头和文档本身确定，不需要外部载荷；且都是单步 reversibleEdit，天然满足 1 步 Undo/Redo。定格、倒放、镜像、恒定变速在能力目录中没有对应的已注册能力，不发明命令，因此不选。

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜目标、不静默补默认值、不静默量化时间。

### 3.1 插入位置与优先级（精确）

新增 **K1 关键帧分支**，插入在 **1 字幕之后、2 标记之前**。

- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支，AG8 不接管，避免「添加字幕：关键帧」这类原话被改写。
- 放在标记之前：「关键帧打点」含「打点」，必须早于 `marker.set`。
- 该位置同时早于 2c 不透明度、2d 变换、第 6 步删除、第 7 步音量，覆盖 §2.2 列出的全部冲突。

K1 只在原话含「关键帧」或 `keyframe`（不区分大小写）时接管。一旦接管，参数不全或目标歧义就返回 `unrecognizedPlan()`，**不向后落入** `marker.set`、`clip.setOpacity`、`clip.setTransform`、`clip.delete` 或 `setClipGain`。不含关键帧词的原话完全不受影响。

不改任何 AG1–AG7 分支的条件、参数与顺序；不改公共函数签名 `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead, selectedClipIds})`。

### 3.2 目标片段（对齐剪映：关键帧打在已选中的片段上）

- 使用 AG5 `ag5ValidSelected` 口径：`selectedClipIds` 中存在于根序列、非 gap 的片段，按输入顺序去重；`playhead == null` 时也读取。
- 恰有 1 个有效选中片段 → 该片段为 `clipId`。
- 0 个或多于 1 个 → fail-closed。不按播放头位置猜片段，不默认取第一条片段，也不因为多个选中片段而生成多步计划。
- 片段种类与通道不匹配（例如对音频片段打不透明度关键帧、对视频片段打增益关键帧）时仍路由到对应能力，由文档层返回 `UNSUPPORTED_EDIT_TECHNIQUE`，在审批卡内联如实显示；路由层不改写成别的通道。

### 3.3 关键帧时刻 `localTime`（片段局部时间）

`localTime` 是相对片段起点的时间。按以下顺序判定：

1. **显式局部时间**：原话含「片段内 / 局部 / local」并带时间：
   - 「N 帧 / N frames」→ `fps.frameTime(N)`，N = 0 表示片段起点；
   - 「N 秒 / N s / N sec」→ 十进制精确转 `Q`；
   - 「N 毫秒 / N ms」→ 十进制精确转 `Q` 后除以 1000。
   帧率取 `_rootSequenceFrameRate(json)`。出现两个及以上显式局部时间 → fail-closed。
2. **其他时间表述**：原话出现带单位的时间（秒 / s / ms / 毫秒 / 帧），但不带「片段内 / 局部 / local」→ 无法区分是时间线时间还是片段局部时间 → fail-closed。
3. **播放头**：没有时间表述时，使用播放头：
   - `playhead == null` → fail-closed；
   - 片段起点 `start`、终点 `end = start + duration`；要求 `start ≤ playhead ≤ end`（闭区间，与文档层允许片段末尾一致）；否则 fail-closed；
   - `localTime = playhead − start`。
4. 计算出的 `localTime` 若不在帧网格（不透明度、变换）或 48000 Hz 采样网格（增益），**不静默量化**，仍路由，由文档层返回 `KEYFRAME_NOT_ON_FRAME` / `KEYFRAME_NOT_ON_SAMPLE`，在审批卡内联显示。

对齐剪映：关键帧默认打在播放头所在位置；播放头不在选中片段上时，剪映的关键帧按钮不可用，这里对应 fail-closed。

### 3.4 添加还是删除

- **删除**：「删除 / 删掉 / 移除 / 去掉 / remove / delete」与关键帧词同时出现 → 删除。
- **添加**：其余含关键帧词的原话 → 添加（「添加 / 打 / 设置 / 设为 / add / set」均可，也可省略动词）。
- 删除分支不需要数值；若删除原话里带了数值，忽略数值，只按通道与时刻删除。

### 3.5 通道判定

在去掉时间表述后的原话中判定通道，命中两类及以上 → fail-closed。

| 通道 | 关键词 | 添加 | 删除 |
| --- | --- | --- | --- |
| 不透明度 | 「不透明度 / 透明度 / opacity」 | `keyframe.setOpacity` | `keyframe.removeOpacity` |
| 增益 | 「音量 / 增益 / gain / 分贝 / dB」 | `keyframe.setGain` | `keyframe.removeGain` |
| 变换 | 见下表的单通道词 | `keyframe.setTransform` | `keyframe.removeTransform` |

没有任何通道词（如「在播放头添加关键帧」）→ fail-closed。剪映的菱形按钮会给当前面板中的属性打点，但对话框拿不到「当前面板属性」，因此不猜。

**变换单通道词**（必须唯一确定一个 `param`）：

| `param` | 关键词 |
| --- | --- |
| `translateX` | 「水平位置 / 横向位置 / X 位置 / X位置 / position x / translate x」 |
| `translateY` | 「垂直位置 / 纵向位置 / Y 位置 / Y位置 / position y / translate y」 |
| `scaleX` | 「水平缩放 / 横向缩放 / scale x / scalex」 |
| `scaleY` | 「垂直缩放 / 纵向缩放 / scale y / scaley」 |
| `rotationDeg` | 「旋转 / 角度 / rotation / rotate」 |
| `anchorX` | 「水平锚点 / 锚点 X / anchor x」 |
| `anchorY` | 「垂直锚点 / 锚点 Y / anchor y」 |

- 只说「缩放 / 放大 / 缩小 / scale」「位置 / 移动 / position」「锚点 / anchor」而未指明轴向 → fail-closed（一次只能写一个通道，多步原子应用不可用，见 §2.1）。
- 命中两个及以上变换通道 → fail-closed。
- 裁剪 / 调色关键帧（raster）→ 本切片不接管：若原话只含「裁剪 / 调色 / 曝光 / 对比度 / 饱和度」等而没有上表通道，按「没有通道词」fail-closed，留给后续切片。

### 3.6 添加时的数值

- **不透明度**：`N%` → N/100，要求 0 ≤ N ≤ 100；否则取不带单位的数字，要求 0 ≤ 值 ≤ 1。没有数值或越界 → fail-closed。解析时先剔除已识别的时间表述，避免把「2 秒」当成数值。
- **增益**：必须出现带 `dB / db / 分贝` 的数字。符号规则与既有 `_parseGainDbArg` 一致：数字自带正负号时照用；不带符号且含「降低 / 压低 / 减小 / 调低 / 降音」→ 取负；含「提高 / 增大 / 调高」→ 取正。**没有 dB 数值时 fail-closed**，不沿用 `_parseGainDbArg` 缺省 -6 dB 的行为。超出 [-96, 12] → 仍路由，由文档层返回 `AUDIO_PARAMETER_RANGE`。
- **变换**：
  - 旋转：数字（可带「度 / ° / deg」），可带正负号；
  - 缩放：`N%` → N/100，或 `N 倍 / Nx`，或不带单位的数字；
  - 位置、锚点：数字，可带正负号。
  没有数值 → fail-closed。缩放、锚点越界 → 仍路由，由文档层返回对应范围错误。
- 数值出现两个及以上且无法区分 → fail-closed。

### 3.7 插值

- 含「保持 / 阶跃 / hold」→ `interpolation: 'hold'`。
- 含「线性 / linear」或不提插值 → 不写 `interpolation`，使用编译默认 `linear`。
- 同时含保持与线性 → fail-closed。
- 含「缓动 / 缓入 / 缓出 / ease / easing」→ fail-closed（文档层只接受 `linear` / `hold`，不改写成线性）。
- 删除关键帧不写 `interpolation`。

### 3.8 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步，`capabilityId` 为上表六个之一，`args` 含 `clipId`、`localTime`（`{n, d}`），添加时含数值，变换时含 `param`。
- 审批卡沿用既有内联 Diff 展示步骤与参数；用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 恢复到打点 / 删点之前，Redo 重做。覆盖同一时刻已有关键帧时，Undo 恢复被覆盖的旧值（文档层既有行为）。
- 文档层拒绝时，文档不变，错误码内联显示。

### 3.9 多端说明

AG8 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内新增 K1 分支与私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG7 既有分支。
2. `packages/studio_editor_ui/test/agent_keyframe_routing_ag8_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag8-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- X15：`/workspace/studio-x15-collab-edit-desktop-mobile-20261225` @ `feed0450`，改 `collab_edit_panel.dart` 及其测试与规划。
- C14：`/workspace/studio-caption-c14-20261225` @ `f741c785`（规划），工作区未提交改动为 `caption_sidecar_bundle_export_strip.dart` 与新测试 `caption_sidecar_bundle_export_c14_20261225_test.dart`。
- A17：`/workspace/studio-audio-a17-i023-closure-gate-polish-20261225` @ `52a08f61`（规划），工作区未提交改动为 `audio_i023_closure_evidence_gate_strip.dart`、新测试 `audio_i023_closure_evidence_gate_strip_a17_20261225_test.dart`，另有 `apps/studio_demo/analysis_options.yaml`。
- M19：`/workspace/studio-art-m19-hw-codec-dark-touch-20261225` @ `1df9f09e`（规划），编码范围为其规划 §4 所列 `hw_codec_diagnostics_panel.dart` 及其测试与规划。

以上均不涉及 `agent_approval_diff_card.dart`，与 AG8 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`，不引入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG7 的做法，用 `dart:io` 读取库源码做静态守卫。
- 字幕不烧录：不改 `styleEffectId == null` 口径，不把字幕或标记写进预览或 MP4；含字幕词的原话保持既有字幕分支。
- 不传、不改、不打开 `syncLock`。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`。
- 不改任何永久诚实锁：`directRtcAvailable=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`。
- 不推送、不合入 `main`、不 force-push。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称六端、真机、PEC 整体一致、付费接口或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 不透明度关键帧添加**：「在播放头添加不透明度关键帧 50%」+ 选中 1 条视频片段 + 播放头在片段内 → `timeline.keyframe.setOpacity`，`value: 0.5`，`localTime = playhead − start`；「opacity keyframe 0.3」同理；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 不透明度关键帧删除与零回退**：「删除不透明度关键帧」+ 该时刻已有关键帧 → `timeline.keyframe.removeOpacity`，不落入 `clip.delete`；该时刻没有关键帧 → router 返回 `KEYFRAME_NOT_FOUND`，文档不变；「关键帧打点 不透明度 40%」不落入 `marker.set`；「不透明度 50%」（不含关键帧词）仍 → `clip.setOpacity`。
- **T3 变换关键帧**：「旋转关键帧 30 度」→ `timeline.keyframe.setTransform`，`param: 'rotationDeg'`，`value: 30`；「水平缩放关键帧 120%」→ `param: 'scaleX'`，`value: 1.2`；「删除旋转关键帧」→ `timeline.keyframe.removeTransform`；「缩放关键帧 120%」（未指明轴向）→ `unrecognized`；「旋转 30 度」（不含关键帧词）仍 → `clip.setTransform`。
- **T4 增益关键帧**：「音量关键帧 -6dB」+ 选中 1 条音频片段 → `timeline.keyframe.setGain`，`gainDb: -6`；「降低音量关键帧 3 分贝」→ `gainDb: -3`；「gain keyframe」不落入 `setClipGain`；没有 dB 数值 → `unrecognized`；「删除音量关键帧」→ `timeline.keyframe.removeGain`；「音量 -6dB」（不含关键帧词）仍 → `setClipGain`。
- **T5 目标与时刻的 fail-closed**：未选中或选中 2 条 → `unrecognized`；`playhead == null` 且无显式局部时间 → `unrecognized`；播放头在选中片段之外 → `unrecognized`；「在 2 秒处添加不透明度关键帧 50%」（时间未标明局部）→ `unrecognized`；「在播放头添加关键帧」（无通道）→ `unrecognized`；「添加不透明度关键帧」（无数值）→ `unrecognized`；含「缓动」→ `unrecognized`。
- **T6 显式局部时间与文档层拒绝**：「在片段内第 15 帧添加不透明度关键帧 0.4」+ `playhead == null` → `localTime` 为第 15 帧；播放头恰在片段末尾 → `localTime = duration`，允许；对音频片段打不透明度关键帧 → 路由后 router 返回 `UNSUPPORTED_EDIT_TECHNIQUE`；`localTime` 不在帧网格 → `KEYFRAME_NOT_ON_FRAME`，文档不变。
- **T7 审批 Diff 预览与插值**：「保持插值 添加不透明度关键帧 20%」→ `interpolation: 'hold'`；dryRun 计划为单步，审批卡内联展示该步骤，不弹窗；apply 计划沿用 dryRun 的 `planId`。
- **T8 既有意图零回退**：「添加字幕：你好世界」仍 → `caption.set`；「添加标记」仍 → `marker.set`；「删除当前片段」仍 → `clip.delete`；「编组选中片段」仍 → `clip.group`；「背景色设为红色」仍 → `project.setBackgroundRgba`。
- **T9 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart`；串行回归 AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_keyframe_routing_ag8_20261225_test.dart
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

- **音频**：通过 ✅（独立只读审查规划 R1 `3eed53a7`：SetGainKeyframe / RemoveGainKeyframe 仅接受音频轨片段，偏离 48000 Hz 采样网格不静默量化，gainDb 必须显式给出 dB 数值，不含关键帧词的「音量 -6dB」仍保持 setClipGain；零触碰 SetAudioTrackState、syncLock、I-023 Pulse 或 limiter）。
- **字幕导出**：通过 ✅（独立只读审查规划 R1 `3eed53a7`）。
- **美术设计**：通过 ✅（独立只读审查规划 R1 `3eed53a7`：A/B 两组总清单、剪映关键帧交互 fail-closed 对齐与永久诚实锁完整；限定 `agent_approval_diff_card.dart` 零新增 import、不改 AG1–AG7 分支、不碰 UI 视觉层）。
- **跨端**：通过 ✅（独立只读审查规划 R1 `3eed53a7`：纯规划 1 文件 +301，单选校验、默认按播放头换算片段内时间、偏离网格不静默量化、多通道/无通道 fail-closed 设计严谨；零触碰跨端协议与 schema）。

规划 R1 已齐 **4/4**，按纯 RED → GREEN 开工编码。

---

## 8. 修订记录与 TDD 实测记录位

### 8.1 修订记录
- **R1（2026-12-25）**：初版。基于主线 `fe012b11` 实码核对 6 个关键帧能力的参数、默认值与准入错误码；列出 83 个已注册能力中 AG7 之后未接入对话框的 51 个，其中 AG8 覆盖 6 个，AG8 之后剩余 45 个；定义 K1 插入位置（1 字幕之后、2 标记之前）、选中片段口径、局部时间判定、通道与数值解析、插值、剪映对齐细则、零文件冲突核对、红线与 T1–T9。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

### 8.2 开工前提核验
- 工作区 `/workspace/studio-jiujiu-ag8-agent-routing-20261225`，分支 `jiujiu/ag8-agent-timeline-routing-20261225`，HEAD `3eed53a7`（基线 `fe012b11`），工作区干净，`origin push=DISABLED`。
- `flutter pub get --offline` 后 `apps/studio_demo/analysis_options.yaml` 被工具改写，已 `git checkout --` 还原，未进入提交。

### 8.3 纯 RED 阶段证据
- 仅新增 `packages/studio_editor_ui/test/agent_keyframe_routing_ag8_20261225_test.dart`（T1–T9，共 9 条用例），未改 `lib/agent_approval_diff_card.dart`。
- `flutter test --no-pub --concurrency=1 test/agent_keyframe_routing_ag8_20261225_test.dart` → **PURE_RED_EXIT_CODE=1**，**+2 -7**：
  - T1 失败：期望 `timeline.keyframe.setOpacity`，实际 `timeline.clip.setOpacity`；
  - T2 失败：前置添加关键帧未生效（关键帧数期望 1，实际 0）；
  - T3 失败：期望 `timeline.keyframe.setTransform`，实际 `timeline.clip.setTransform`；
  - T4 失败：期望 `timeline.keyframe.setGain`，实际 `timeline.audio.setClipGain`；
  - T5 失败：期望 `timeline.intent.unrecognized`，实际 `timeline.clip.setOpacity`；
  - T6 失败：期望 `timeline.keyframe.setOpacity`，实际 `timeline.intent.unrecognized`；
  - T7 失败：期望 `timeline.keyframe.setOpacity`，实际 `timeline.clip.setOpacity`；
  - T8（既有意图零回退）与 T9（静态守卫）在 RED 阶段即通过，符合预期。
- 测试文件正常加载，无 Dart 编译/解析错误；失败全部来自缺失的 AG8 关键帧路由行为。

### 8.4 GREEN 与静态检查证据
- 仅修改 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（+252/-0）：新增私有 `_ag8BuildKeyframePlan` 及辅助函数，并在 1 字幕分支之后、2 标记分支之前插入 K1 分支；零新增 import，不改公共签名，不改 AG1–AG7 既有分支。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_keyframe_routing_ag8_20261225_test.dart` → **No issues found!**
- `flutter test --no-pub --concurrency=1 test/agent_keyframe_routing_ag8_20261225_test.dart` → **+9: All tests passed!**

### 8.5 串行回归证据（仅云端 Linux）
逐个串行 `flutter test --no-pub --concurrency=1`：

| 套件 | 结果 |
| --- | --- |
| AG8 `agent_keyframe_routing_ag8_20261225_test.dart` | 9/9 |
| AG7 `agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart` | 9/9 |
| AG6 `agent_track_master_wipe_routing_ag6_20261225_test.dart` | 8/8 |
| AG5 `agent_move_slip_slide_roll_routing_ag5_20261225_test.dart` | 18/18 |
| AG4 `agent_visual_and_transition_routing_ag4_20261225_test.dart` | 6/6 |
| AG3 `agent_selected_clip_priority_ag3_20261225_test.dart` | 6/6 |
| AG2 `agent_placeholder_source_projection_ag2_20261225_test.dart` | 5/5 |
| AG1 `agent_timeline_routing_playhead_ag1_20261225_test.dart` | 5/5 |
| M1 `agent_approval_diff_card_m1_test.dart` | 9/9 |
| M2 `agent_quick_intents_undo_bar_m2_20261225_test.dart` | 6/6 |
| **合计** | **81/81 All tests passed** |

### 8.6 最终提交说明
- 相对 `fe012b11` 严格 3 文件：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`、`packages/studio_editor_ui/test/agent_keyframe_routing_ag8_20261225_test.dart`、本规划文档；`git diff fe012b11 -- packages/studio_editor_ui/lib/agent_approval_diff_card.dart | grep '^+import'` 为空。
- 本地提交，未推送（`origin push=DISABLED`），待 4/4 代码复测后由啾啾合入主线。
- AG8 之后 Agent 对话框仍有 45 个已注册能力未接入，第一组第 2 项不标完成；两组总清单全部保留。

> 诚实边界：以上记录的结果只代表云端 Linux 下的静态检查与测试结果，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
