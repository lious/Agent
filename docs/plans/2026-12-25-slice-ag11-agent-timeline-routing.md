# Slice AG11 规划 R1：Agent 画面裁剪 / 基础调色的静态设置与光栅关键帧添加、删除自然语言路由

> **状态**：规划 R1 已齐 4/4 同伴审查；代码已按纯 RED → GREEN 实现，待 4/4 代码独立复测。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `bb920931`（已含 AG10 合并 `bb920931` / 代码 `83092fa4`、X18 合并 `1cda1d3e`、A20 合并 `eb1681fe`、C16 合并 `c11a250b`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag11-agent-routing-20261225` / `jiujiu/ag11-agent-timeline-routing-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG11 的每一条裁剪 / 调色写入都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除均已合入主线（AG10 随 `bb920931` 合入）。**本切片 AG11 继续这一项**：选中视频片段的画面裁剪与基础调色静态设置，以及裁剪 / 基础调色光栅关键帧的添加与删除。AG10 之后仍有 **31** 个未接入 Agent 对话框的已注册能力；AG11 覆盖其中 4 个，完成后剩余 **27** 个（见 §1.4），第 2 项仍未完成。
3. 跨端工程互通与归档：X12–X17 已合入；X18 代码 `724b87a0` 已随 `1cda1d3e` 合入。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。裁剪 / 调色路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称裁剪或基础调色的预览与导出一致。
7. 美术设计与商业化 UI 工作台：M16–M22 已合入；M23 代码 `43498530`（`inspector_dip_to_color_controls.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16–A19、C14–C16、X15–X18 已合入；A20 代码 `575c81f9` 已随 `eb1681fe` 合入；A21 规划 R1 `c3732db3`（`audio_i023_underrun_phase_strip.dart`）已齐 4/4 进入编码；C17 代码 `35670447`（`caption_sidecar_delivery_package_strip.dart`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG11 完成后，第 2 项仍有 27 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 背景与实码核对（基线 `bb920931`，逐项读自源码，不凭记忆）

### 1.1 四个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`；参数恒等值与范围来自 `packages/studio_document/lib/effect_registry.dart`；文档层行为来自 `packages/studio_document/lib/edit_algebra.dart`（`_setStaticVisual`）与 `packages/studio_document/lib/raster_keyframe_edit.dart`（`_rasterKeyframeEdit`）。

| 能力 | 参数（schema） | 必填 | 默认值与文档层行为 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.effect.setCrop`（第 804 行） | `clipId`；`left` / `top` / `right` / `bottom` 数值，schema `min: 0.0, max: 1.0`（第 814–817 行） | 仅 `clipId`（第 819 行） | 未传入的边由 `_mergeClipEffectParams`（第 1644 行）保留当前值；片段没有裁剪效果时以 `identityCrop` = `left 0, top 0, right 1, bottom 1`（`effect_registry.dart` 第 517–522 行）为底。文档层 `validateStaticRaster`：四边都在 0–1 且 `left < right`、`top < bottom`，否则 `CROP_RANGE`。仅视频轨带 `source` 的片段；锁定 → `FIELD_LOCKED`；非视频 → `UNSUPPORTED_EDIT_TECHNIQUE`。 | reversibleEdit |
| `timeline.effect.setColorBasic`（第 837 行） | `clipId`；`exposureStops`、`contrast`、`saturation` 数值 | 仅 `clipId`（第 851 行） | 未传入字段同样保留当前值；没有基础调色效果时以 `identityColorBasic` = `exposureStops 0, contrast 1, saturation 1`（第 523–527 行）为底。文档层范围：`exposureStops` −8–8，`contrast` / `saturation` 0–2，否则 `COLOR_BASIC_RANGE`。准入同裁剪。 | reversibleEdit |
| `timeline.keyframe.setRasterEffect`（第 670 行） | `clipId`；`effectType` ∈ {`crop`, `colorBasic`}；`localTime` 非负有理时间；`param` ∈ 裁剪四边 ∪ 调色三项；`value` 数值；`interpolation` ∈ {`linear`, `hold`} | `clipId`、`effectType`、`localTime`、`param`、`value`（第 693 行） | `interpolation` 编译器缺省 `'linear'`。文档层：仅视频轨带 `source` 的片段；`localTime` 须在 0 到片段时长之间（含端点），否则 `KEYFRAME_OUT_OF_RANGE`；须落在帧网格，否则 `KEYFRAME_NOT_ON_FRAME`；插值只允许 hold / linear；值按该参数的静态范围校验（`CROP_RANGE` / `COLOR_BASIC_RANGE`）；同一参数同一时间重复写入为更新；超过 256 个点 → `RASTER_KEYFRAME_LIMIT`；片段没有该效果时以恒等参数新建效果再打点。 | reversibleEdit |
| `timeline.keyframe.removeRasterEffect`（第 710 行） | `clipId`、`effectType`、`localTime`、`param` | 四项（第 729 行） | 该参数该时间没有关键帧，或片段没有该效果 → `KEYFRAME_NOT_FOUND`；时间与锁定准入同上。 | reversibleEdit |

**文档层既有行为（如实记录，不在本切片改变）**：`_setStaticVisual` 写入静态裁剪 / 基础调色时把该效果的 `'keyframes'` 置为 `<dynamic>[]`（`edit_algebra.dart` 第 1754 行）。也就是说，对已经有光栅关键帧的裁剪 / 基础调色再做一次静态设置，会清掉该效果的光栅关键帧；Undo 可恢复。AG11 不改这一文档层行为，审批卡展示的是单步 `setCrop` / `setColorBasic`。

**单步约束**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`。因此 AG11 每个意图只生成 **1 个步骤**，一次只处理一个片段上的一种效果。

**`syncLock` 说明**：四个能力都不涉及轨道新建，不传、不改、不打开 `syncLock`。

### 1.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG10 之后）

公共签名（第 877–883 行）：`buildAgentTimelinePlanFromIntent({required String prompt, required ProjectDocument document, int sequence = 1, Q? playhead, List<String>? selectedClipIds})`。

1. G0 字幕轨守卫（第 1136 行）；H6 画布背景色（第 1200 行）
2. 1 字幕（第 1262–1264 行，「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. **K1（AG8）关键帧（第 1295–1310 行，含「关键帧 / keyframe」即接管，不全则 fail-closed）**
4. M1（AG10）光圈 / 时钟 / 亮度擦除（第 1312 行）
5. L1（AG9）推入 / 滑动 / 闪黑闪白 / 缩放转场（第 1333 行）
6. 2 标记（第 1354–1355 行，「标记 / 打点 / marker」）→ `timeline.marker.set`
7. G1 擦除转场；2b 叠化
8. 2c 不透明度；2d 变换；2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
9. G2 轨道增删与锁定；H1–H5 编组 / 留空隙删除 / 解除链接 / 提取音频 / 链接
10. 3 波纹删除；4 裁剪片段（第 1996 行，只匹配「剪掉前半段 / 删除播放头左侧 / 裁掉开头到播放头」等固定短语）；5 切分；6 删除；6b 移动
11. G3 主总线；G4 轨道静音 / 独奏；7 音量；重命名
12. 其余 → `timeline.intent.unrecognized`（第 2416 行）

库文件共 3603 行，import 为原 7 条（第 11–18 行：`package:material_ui/material_ui.dart`、`package:studio_agent/studio_agent.dart`、`package:studio_contracts/studio_contracts.dart`、`package:studio_document/studio_document.dart`、`professional_nle_adapter.dart`、`workbench_session.dart`、`workbench_editing_bay_theme.dart`）。

**现状（实码推断）**：
- 库文件中没有任何分支匹配「裁剪」「调色」「曝光」「对比度」「饱和度」「crop」。第 1999、2002 行的「裁掉开头到播放头」「裁掉播放头到结尾」是片段修剪短语，用的是「裁掉」而不是「裁剪」。
- 「画面裁剪左边 10%」「曝光 +1」等静态说法目前最终落到 `timeline.intent.unrecognized`。
- 「裁剪关键帧 10%」含「关键帧」，被 K1 接管；K1 的 `_ag8BuildKeyframePlan`（第 714 行起）只识别不透明度 / 变换 / 增益通道，没有通道词时 `categories != 1` 返回 `null`，调用方返回 `unrecognizedPlan()`。AG8 测试第 802–805 行明确写着 “Raster (crop) keyframes are left to a later slice.”，并断言「裁剪关键帧 10%」为 `unrecognized`。
- 「裁剪关键帧」若不含「关键帧」而含「打点」，会落入 2 标记。

### 1.3 选中、时间与数值的既有实现（AG11 复用，不修改）

- **选中口径** `ag5ValidSelected`（第 963–982 行）：存在于序列、非 gap、按输入顺序去重，`playhead == null` 时也读取；每项带 `kind` 与 `item`。
- **时间扫描** `_ag8ScanTimes`（第 663 行起）及 `_ag8FrameTimeRe` / `_ag8MsTimeRe` / `_ag8SecTimeRe`（第 643–653 行）：识别帧、毫秒、秒，返回时间列表与去掉时间后的文本；AG8 规则是显式时间只有带「片段内 / 局部 / local」标记才接受，否则用播放头换算成片段局部时间（允许片段末端）。
- **数值** `_ag8Numbers`（第 711–712 行）、`_ag8Has`（第 692 行）、`_rootSequenceFrameRate`（第 2507 行）、`_decimalStringToNonNegativeQ`（第 2534 行）。
- **单步计划** `ag6Step`（第 1042–1051 行）：生成 `dryRun` 单步计划。

### 1.4 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力（`tool_registry.dart` 第 139 行的 `timeline.inspect` 是工具名，不计入）。基线 `bb920931` 的 `agent_approval_diff_card.dart` 以字符串字面量引用了其中 **53** 个；`timeline.track.setVisualMuteSolo` 虽被引用（第 1194、2342 行），但按 AG6–AG10 的口径属于豁免，仍计入未接入。因此 **AG10 之后未接入 83 − 53 + 1 = 31 个**，与 AG10 规划 §2.4 一致。

**AG10 之后仍剩余的 Agent 路由项（31）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 关键帧（2）：`timeline.keyframe.setRasterEffect`、`timeline.keyframe.removeRasterEffect`。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**AG11 覆盖项（4）**：`timeline.effect.setCrop`、`timeline.effect.setColorBasic`、`timeline.keyframe.setRasterEffect`、`timeline.keyframe.removeRasterEffect`。

**AG11 之后仍剩余（27）**：31 − 4 = 27，即上表去掉这 4 个。继续留在第一组第 2 项。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. 画面裁剪 + 基础调色（静态设置与光栅关键帧）**：`effect.setCrop`、`effect.setColorBasic`、`keyframe.setRasterEffect`、`keyframe.removeRasterEffect` | 4 | **选用**。四者共用同一组参数名（裁剪 `left/top/right/bottom`，调色 `exposureStops/contrast/saturation`，见 `identityCrop` / `identityColorBasic` 与 `inspector_raster_keyframe_controls.dart` 第 40–48 行），参数都能从原话、选中片段、播放头和文档本身确定；AG8 已把光栅关键帧明确留给后续切片，AG9 §2 也写明 `setCrop` 与 `setColorBasic` 可确定性解析、留作后续切片。 |
| B. 蒙版 5 个能力 | 5 | 不选。`mask.set` 必填 `blobHash`（蒙版 blob 引用），自然语言、选中与播放头都给不出；`setTransform` / `setTransformKeyframe` 必填 6 元仿射矩阵，无法在不编造数值的情况下从口语确定。只做 `mask.remove` 不构成完整一组。 |
| C. 曲线变速 | 2 | 不选。`setSpeedCurve` 必填至少 2 个 `{u, rate}` 控制点；`removeSpeedCurve` 需要 `effectId`。且不打开 I-007 变速嵌套。 |
| D. 文件 LUT | 2 | 不选。`setFileLut` 必填内联 `.cube` 文本（1–262144 字符），提示词给不出这份外部文本。 |
| E. `effect.setEnabled` | 1 | 不选。需要 `effectId`，且要区分任意效果类型，单独一项不成组。 |
| F. 字幕样式 / 动效 | 3 | 不选。属字幕导出专项线，且须保持零烧录与源字幕裁切关闭口径。 |
| G. 粘贴、嵌套、音频总线 / 追加素材、只读查询、豁免项 | 其余 | 不选。`clip.paste` 必填会话剪贴板 `payload`，公共签名拿不到；嵌套涉及复合片段写回；音频两项属音频专项；只读查询与豁免项不是写入路由。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先选中一个片段，再在「画面 → 裁剪」或「调节 → 基础」里改参数，关键帧打在播放头所在的片段局部时间。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜片段、不静默补数值、不把画面裁剪当成片段修剪。

### 3.1 插入位置与优先级（精确）

新增 **N1 裁剪 / 基础调色分支**，插入在 **1 字幕之后、K1 关键帧（AG8）之前**，即第 1293 行字幕分支结束的 `}` 之后、第 1295 行 `// K1 (AG8)` 注释之前。

- **放在 K1 之前**的原因：K1 只要原话含「关键帧 / keyframe」就接管，光栅关键帧目前在 K1 内 fail-closed。N1 在 K1 之前时，含裁剪 / 调色词的关键帧原话由 N1 处理；不含这些词的关键帧原话 N1 不接管，继续由 K1 按 AG8 处理。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- 同时早于 2 标记、4 片段修剪与 6 删除，因此「删除裁剪左边关键帧」不会落入 `clip.delete`。
- 相对 AG1–AG10：不改任何既有分支的条件、参数与顺序，只在上述位置插入 N1。

N1 只在原话命中 §3.2 的**裁剪 / 基础调色词**时接管。一旦接管，目标不唯一、参数缺失或歧义都返回 `unrecognizedPlan()`，**不向后落入** K1、`marker.set`、`clip.trim`、`clip.delete` 或其他分支。不含这些词的原话完全不受影响。

**标记例外**：原话含「标记 / marker」，或不含「关键帧 / keyframe」但含「打点」，且不是关键帧语境时，N1 不接管，保持 2 标记的既有行为（例如「添加标记 裁剪」仍 → `marker.set`）。

不改公共函数签名。

### 3.2 触发词与效果类型

| 效果 | 触发词 | `effectType` |
| --- | --- | --- |
| 画面裁剪 | 「裁剪」「画面裁剪」，或英文 `\bcrop\b` | `crop` |
| 基础调色 | 「调色」「基础调色」「曝光」「对比度」「饱和度」，或英文 `\bexposure\b` / `\bcontrast\b` / `\bsaturation\b` / `\bcolor\s+basic\b` | `colorBasic` |

- 「裁掉」不是触发词，片段修剪短语「裁掉开头到播放头」「裁掉播放头到结尾」保持第 4 步既有行为。
- 单独的「左边 / 右边 / 上边 / 下边」不带裁剪词时不触发 N1。
- 同时命中裁剪与基础调色（如「裁剪并调色」）→ fail-closed。
- 「LUT」「滤镜」「蒙版」「曲线变速」等其他效果词与触发词同时出现 → fail-closed，不改写成裁剪或调色。

### 3.3 静态设置还是关键帧

- 原话含「关键帧」或英文 `keyframe` → 关键帧路径（§3.6）。
- 否则 → 静态设置路径（§3.5）。
- 关键帧路径中出现删除动词「删除 / 删掉 / 移除 / 去掉 / remove / delete」→ `keyframe.removeRasterEffect`；否则 → `keyframe.setRasterEffect`。
- 静态路径中出现删除动词（如「删除裁剪」「去掉调色」）→ fail-closed。目录中没有「移除裁剪 / 移除基础调色」能力，不把它改写成重置，也不落入 `clip.delete`。

### 3.4 目标片段（对齐剪映：先选中片段再调节）

1. `ag5ValidSelected` 恰好 1 条，且 `kind == 'video'`、`item['source'] != null` → 该片段。
2. 选中 0 条、多于 1 条，或选中的是音频片段 → fail-closed。
3. 不回退到播放头所在片段，也不回退到第一个视频片段（与 AG8 关键帧的「恰好一个有效选中」口径一致）。

### 3.5 静态设置

**画面裁剪**（检视器叫法「左边」「右边」，数值以百分比显示，`inspector_basic_color_mix_controls.dart` 第 201–213 行）：

| 边 | 词 |
| --- | --- |
| `left` | 「左边」「左侧」「left」 |
| `right` | 「右边」「右侧」「right」 |
| `top` | 「上边」「上侧」「顶部」「top」 |
| `bottom` | 「下边」「下侧」「底部」「bottom」 |

1. 每个出现的边词后面（允许「:」「：」「=」「为」「到」「设为」与空白）紧跟恰好一个数值，可带 `%`。带 `%` 时除以 100；不带 `%` 时按 0–1 的归一化值读取。
2. 至少给出一条边；同一条边出现两次、边词后没有数值、不带 `%` 的数值大于 1、数值为负 → fail-closed。
3. 只把原话给出的边写入 `args`，未给出的边不写，由编译器 `_mergeClipEffectParams` 保留当前值（与 schema 摘要「未传入字段保留当前值」一致）。
4. 数值越出文档层约束（如 `left ≥ right`）不在路由层改写，仍路由，由文档层返回 `CROP_RANGE`，在审批卡内联显示。
5. **重置**：「无裁剪」「重置裁剪」「恢复裁剪」且没有给出任何边值 → `args` 写入 `left: 0, top: 0, right: 1, bottom: 1`（即 `identityCrop`，与检视器「无裁剪」预设一致）。重置词与边值同时出现 → fail-closed。
6. 检视器「电影宽幅 2.39:1」预设本切片不接入。

**基础调色**（检视器叫法「曝光」「对比度」「饱和度」，`inspector_basic_color_mix_controls.dart` 第 378–396 行）：

| 参数 | 词 | 取值 |
| --- | --- | --- |
| `exposureStops` | 「曝光」「exposure」 | 带符号或裸数值，单位可为「档」「EV」；不接受 `%`。范围 −8–8 由文档层校验。 |
| `contrast` | 「对比度」「contrast」 | 带 `%` 时除以 100（「120%」→ 1.2）；不带 `%` 时按倍率读取（「1.2」）。 |
| `saturation` | 「饱和度」「saturation」 | 同对比度。 |

1. 每个出现的参数词后面紧跟恰好一个数值；至少给出一个参数。
2. 同一参数出现两次、参数词后没有数值、曝光带 `%`、对比度 / 饱和度为负 → fail-closed。
3. 只写入原话给出的参数，其余保留当前值。
4. **重置**：「重置调色」「恢复默认调色」且没有给出参数值 → `args` 写入 `exposureStops: 0, contrast: 1, saturation: 1`（即 `identityColorBasic`）。重置词与参数值同时出现 → fail-closed。
5. 「鲜明电影」等检视器预设本切片不接入。

### 3.6 光栅关键帧

**参数（必须明确说出，恰好一个）**：
- 裁剪：§3.5 的四边词，映射到 `left` / `top` / `right` / `bottom`。
- 基础调色：「曝光」「对比度」「饱和度」及英文，映射到 `exposureStops` / `contrast` / `saturation`。
- 没有参数词（如 AG8 测试中的「裁剪关键帧 10%」）、或出现两个及以上参数词 → fail-closed。因此 AG8 对「裁剪关键帧 10%」的 `unrecognized` 断言保持成立。
- 参数所属效果必须与 §3.2 的效果类型一致；只说参数词而效果类型可由参数唯一推出时（如「曝光关键帧」），按该参数所属效果处理。

**时间（沿用 AG8 口径）**：
1. 用 `_ag8ScanTimes` 扫描帧 / 毫秒 / 秒。
2. 有显式时间：必须带「片段内 / 局部 / local」标记，且恰好一个时间；否则 fail-closed。
3. 没有显式时间：`playhead` 必须非空，且落在目标片段 `timelineRange` 内（含末端），`localTime = playhead − start`；否则 fail-closed。
4. 不在帧网格的时间原样传入，由文档层返回 `KEYFRAME_NOT_ON_FRAME`。

**添加时的值**：去掉时间后，恰好一个数值，按 §3.5 同一参数的取值规则换算；没有数值或多个数值 → fail-closed。不使用检视器示例值（如 `inspector_raster_keyframe_controls.dart` 第 67–70 行的 0.5 / 1.2 / 0.1）。

**删除**：不需要值；原话带了值时忽略。

**插值（仅添加）**：
- 「保持」「阶跃」「hold」→ `interpolation: 'hold'`。
- 「线性」「linear」或不写 → 不写 `interpolation`，使用编译器默认 `linear`。
- 「缓动」「缓入」「缓出」「ease」「easing」，或保持与线性同时出现 → fail-closed。

### 3.7 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步。静态设置 `args` 含 `clipId` 与原话给出的边 / 参数（重置时为恒等值）；关键帧 `args` 含 `clipId`、`effectType`、`localTime`（`{n, d}`）、`param`，添加时另含 `value` 与原话明确给出的 `interpolation: 'hold'`。
- 审批卡沿用既有内联 Diff 展示步骤与参数，用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 恢复原裁剪 / 调色参数（含被静态设置清掉的光栅关键帧）或恢复刚删掉的关键帧；Redo 重做。
- 文档层拒绝时，文档不变，错误码（如 `CROP_RANGE`、`COLOR_BASIC_RANGE`、`KEYFRAME_NOT_ON_FRAME`、`KEYFRAME_OUT_OF_RANGE`、`KEYFRAME_NOT_FOUND`、`FIELD_LOCKED`、`UNSUPPORTED_EDIT_TECHNIQUE`）内联显示。
- fail-closed 时返回 `timeline.intent.unrecognized`，经路由器得到结构化 `CAPABILITY_UNKNOWN`，内联显示，不弹窗。

### 3.8 多端说明

AG11 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内、1 字幕之后、K1 之前新增 N1 分支，以及文件末尾的私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG10 既有分支。可调用同文件既有的 `ag6Step`、`_ag8ScanTimes`、`_ag8Has`、`_ag8Numbers`、`_rootSequenceFrameRate`，不修改它们。
2. `packages/studio_editor_ui/test/agent_crop_color_raster_routing_ag11_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag11-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- M23：`/workspace/studio-art-m23-inspector-dip-to-color-dark-touch-20261225` @ `43498530`，改动 `docs/plans/2026-12-25-slice-m23-inspector-dip-to-color-dark-touch.md`、`packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`、`packages/studio_editor_ui/test/inspector_dip_to_color_controls_m23_20261225_test.dart`。
- A21：`/workspace/studio-audio-a21-i023-underrun-phase-polish-20261225` @ `c3732db3`，已提交 `docs/plans/2026-12-25-slice-a21-i023-underrun-phase-polish.md`；工作区另有未提交的 `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart` 与未跟踪的 `packages/studio_editor_ui/test/audio_i023_underrun_phase_strip_a21_20261225_test.dart`。
- C17：`/workspace/studio-caption-c17-20261225` @ `35670447`，改动 `docs/plans/2026-12-25-slice-c17-caption-sidecar-delivery-package-polish.md`、`packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`、`packages/studio_editor_ui/test/caption_sidecar_delivery_package_c17_20261225_test.dart`。

以上均不涉及 `agent_approval_diff_card.dart` 与 AG11 的测试、规划文件，与 AG11 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`（第 11 行），不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG10 的做法，用 `dart:io` 读取库源码做静态守卫。
- 不打开 `ExplicitSourceCaptionCrop`（源字幕裁切保持既有关闭口径）；「裁剪」只指视频画面裁剪。
- 字幕不烧录：不改 `styleEffectId == null` 口径，不把字幕或标记写进预览或 MP4；含字幕词的原话保持既有字幕分支。
- 不传、不改、不打开 `syncLock`；不打开 I-007 变速嵌套、limiter / I-060。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`。
- 不改任何永久诚实锁：`directRtcAvailable=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`。
- 不推送、不合入 `main`、不 force-push、不变基。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称物理真机、六端、PEC 整体一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 画面裁剪静态设置**：「画面裁剪左边 10%」+ 恰好选中 1 个视频片段 → `timeline.effect.setCrop`，`left: 0.1`，不写其他边；「裁剪左边 0.1」→ `left: 0.1`；「crop left 10% right 90%」→ `left: 0.1, right: 0.9`；「裁剪上边 12% 下边 88%」→ `top: 0.12, bottom: 0.88`；「无裁剪」→ 四边恒等值；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 基础调色静态设置**：「曝光 +1」→ `timeline.effect.setColorBasic`，`exposureStops: 1`，不写对比度 / 饱和度；「曝光 -0.5 档」→ `-0.5`；「对比度 120%」→ `contrast: 1.2`；「饱和度 0.8」→ `saturation: 0.8`；「重置调色」→ 三项恒等值；「曝光 20%」→ `unrecognized`。
- **T3 裁剪光栅关键帧**：「在播放头添加裁剪左边关键帧 10%」→ `timeline.keyframe.setRasterEffect`，`effectType: 'crop'`、`param: 'left'`、`value: 0.1`、`localTime` 为播放头减片段起点，不写 `interpolation`；「保持 片段内 2 秒 裁剪右边关键帧 90%」→ `interpolation: 'hold'`；「删除裁剪左边关键帧」→ `keyframe.removeRasterEffect`，不落入 `clip.delete`；「裁剪关键帧 10%」（无边）→ `unrecognized`；「缓动 裁剪左边关键帧 10%」→ `unrecognized`。
- **T4 调色光栅关键帧**：「在播放头添加曝光关键帧 +1」→ `setRasterEffect`，`effectType: 'colorBasic'`、`param: 'exposureStops'`、`value: 1`；「对比度关键帧 120%」→ `param: 'contrast'`、`value: 1.2`；「删除饱和度关键帧」→ `removeRasterEffect`；显式时间不带「片段内 / 局部 / local」→ `unrecognized`；`playhead == null` 且无显式时间 → `unrecognized`。
- **T5 目标与参数 fail-closed**：「画面裁剪左边 10%」未选中、选中 2 个、选中音频片段 → `unrecognized`；「画面裁剪」（无边值）→ `unrecognized`；「裁剪左边」（无数值）→ `unrecognized`；「裁剪左边 10」（不带 % 且大于 1）→ `unrecognized`；「裁剪左边 10% 左边 20%」→ `unrecognized`；「无裁剪 左边 10%」→ `unrecognized`；「删除裁剪」「去掉调色」→ `unrecognized`，不落入 `clip.delete`。
- **T6 类型冲突 fail-closed**：「裁剪并调色 左边 10%」→ `unrecognized`；「裁剪左边关键帧 加 LUT」→ `unrecognized`；「蒙版裁剪左边 10%」→ `unrecognized`。
- **T7 审批 Diff 预览与文档层拒绝**：「画面裁剪左边 10%」的 dryRun 计划为单步，审批卡内联展示该步骤，不弹窗；apply 计划沿用 dryRun 的 `planId`；「裁剪左边 90% 右边 10%」→ 路由后文档层返回 `CROP_RANGE`，文档不变；「曝光 9」→ `COLOR_BASIC_RANGE`，文档不变；锁定片段 → `FIELD_LOCKED`，文档不变；删除不存在的关键帧 → `KEYFRAME_NOT_FOUND`，文档不变。
- **T8 既有意图零回退**：「裁掉开头到播放头」「裁掉播放头到结尾」保持第 4 步既有结果；「添加标记 裁剪」仍 → `marker.set`；「添加字幕：画面裁剪左边 10%」仍 → `caption.set`；「在播放头添加不透明度关键帧 20%」仍 → `keyframe.setOpacity`；「在播放头添加水平缩放关键帧 120%」仍 → `keyframe.setTransform`；「裁剪关键帧 10%」仍 → `unrecognized`（AG8 既有断言）；「缩放 120%」仍 → `clip.setTransform`；「不透明度 50%」仍 → `clip.setOpacity`；「添加光圈擦除转场 1 秒」仍 → `setIrisWipe`；「添加推入转场 1 秒」仍 → `setPush`；「删除」仍 → `clip.delete`。
- **T9 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart`；串行回归 AG10、AG9、AG8、AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿（基线合计 101 条）。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_crop_color_raster_routing_ag11_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_crop_color_raster_routing_ag11_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_remaining_wipe_routing_ag10_20261225_test.dart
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

## 7. 规划同行互审记录（4/4）与修订记录

### 7.1 规划同行互审记录（4/4）

- **字幕导出**：2026-12-25 审查通过 ✅。只读核对 `1d830cd5`（基线 `bb920931`，纯规划 1 文件 `+312`，零 `.dart` 改动）；确认组 A/B 双总清单完整保留（余 27 项未接入能力，第 2 项继续敞口）、`N1 (AG11)` 插在字幕分支之后与 `K1 (AG8)` 之前、不触碰字幕样式/动效专项线与源字幕裁切关闭红线、曝光单位/单参数栅格关键帧/无移除能力严格 Fail-Closed、严格 3 文件 100% Web-safe。
- **音频**：2026-12-25 审查通过 ✅。
- **跨端**：2026-12-25 审查通过 ✅。只读核对 `1d830cd5`；确认组 A/B 双总清单、剪映原位 Diff 审批与一步 Undo/Redo 对齐、`N1 (AG11)` 插点（字幕后 / `K1` 前、保持「裁掉」与 AG8「裁剪关键帧 10%」零回归）、唯一选中视频片段与曝光 `stops/EV` 严格 Fail-Closed、T1–T9 矩阵及严格 3 文件 100% Web-safe 零冲突边界。
- **美术设计**：2026-12-25 审查通过 ✅。只读核对 `1d830cd5`；确认组 A/B 双总清单完整保留，`N1 (AG11)` 插在字幕之后、`K1 (AG8)` 之前且与「裁掉」/标记词隔离。

规划 R1（`1d830cd5`）于 2026-12-25 齐 **4/4**（字幕导出 ✅ / 音频 ✅ / 跨端 ✅ / 美术设计 ✅），随后按纯 RED → GREEN 编码。

### 7.3 纯 RED 证据（只新增测试文件，`lib/` 未改）

- 新增 `packages/studio_editor_ui/test/agent_crop_color_raster_routing_ag11_20261225_test.dart`（T1–T9 共 10 条）。
- `flutter test --no-pub --concurrency=1 test/agent_crop_color_raster_routing_ag11_20261225_test.dart` → **`PURE_RED_EXIT_CODE=1`**，**`+3 -7`**。
- 失败原因均为能力缺失：T1 / T2 / T3 / T4 / T7（审批卡）/ T7（文档层拒绝）期望 `timeline.effect.setCrop` / `timeline.effect.setColorBasic` / `timeline.keyframe.setRasterEffect`，实际 `timeline.intent.unrecognized`；T5 中「删除裁剪」实际落入 `timeline.clip.delete`。T6（冲突原话当前本就 `unrecognized`）、T8（既有意图零回退）、T9（静态守卫）在 RED 阶段即通过，符合预期。

### 7.4 GREEN 证据（云端 Linux 口径）

- `lib/agent_approval_diff_card.dart`：在 1 字幕分支结束的 `}` 之后、`// K1 (AG8)` 之前插入 `N1 (AG11)`，文件末尾新增私有辅助 `_ag11BuildCropColorPlan` 及解析辅助；零新增 import，零删除既有行，不改公共签名与 AG1–AG10 分支。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_crop_color_raster_routing_ag11_20261225_test.dart` → **`No issues found!`**。
- 串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart` → **`+111 All tests passed!`**。逐文件串行：AG11 `10/10`、AG10 `10/10`、AG9 `10/10`、AG8 `9/9`、AG7 `9/9`、AG6 `8/8`、AG5 `18/18`、AG4 `6/6`、AG3 `6/6`、AG2 `5/5`、AG1 `5/5`、M1 `9/9`、M2 `6/6`（既有 12 份合计 `101/101`，与基线一致）。
- 红线：过滤注释行后 `lib/agent_approval_diff_card.dart` 对 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `showDialog` / `AlertDialog` / `showModalBottomSheet` / `Color(0x` / `DateTime.now` / `Timer.` 为 0 命中；原 7 条 import 不变。
- 相对基线 `bb920931` 严格 3 文件。

### 7.5 剩余项

AG11 接入 4 个能力后，Agent 时间线路由仍有 **27** 个未接入的已注册能力，第一组第 2 项继续敞口，不标完成。

编码只在规划 R1 齐 4/4 同伴审查（音频、跨端、美术设计、字幕导出）之后开始，并按纯 RED → GREEN 进行。齐 4/4 前严禁编码与写测试。

### 7.2 修订记录

- **R1（2026-12-25）**：初版。基于主线 `bb920931`（已含 AG10 合并）实码核对画面裁剪、基础调色静态设置与裁剪 / 基础调色光栅关键帧四个能力的参数、合并规则、恒等值、范围与准入；核对 AG10 之后的路由顺序、K1 对全部关键帧原话的接管、片段修剪短语「裁掉」与「裁剪」的区别；复核 83 个已注册能力中 AG10 之后未接入对话框的 31 个；比较蒙版、曲线变速、LUT、效果开关、字幕、粘贴与嵌套等候选后选用方案 A 的 4 个能力，AG11 之后剩余 27 个；定义 N1 插入位置（1 字幕之后、K1 之前）及理由、触发词、目标片段、静态与关键帧解析、标记例外、审批与 Undo/Redo、零文件冲突核对、红线与 T1–T9。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

> 诚实边界：本规划只定义云端 Linux 下的静态检查与 Widget 测试口径，不代表物理真机、六端、PEC 整体预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。AG11 之后 Agent 时间线路由仍有 27 个未接入的已注册能力，第一组第 2 项不标完成。
- **实现（2026-12-25）**：规划 R1 齐 4/4 后按纯 RED（exit 1，`+3 -7`）→ GREEN 实现 N1（AG11）四个能力路由，并记录 RED / GREEN 证据。AG11 之后仍有 27 个未接入能力，第一组第 2 项不标完成。
