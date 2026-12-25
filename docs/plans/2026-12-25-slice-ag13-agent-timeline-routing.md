# Slice AG13 规划 R1：Agent 新建复合片段与复合片段子序列版本升级的自然语言路由

> **状态**：规划 R1（2026-12-25），**待 `Studio开发` 4/4 同伴审查**（字幕导出、音频、跨端、美术设计）。齐 4/4 前不编码、不写测试。AG12 之后仍有 22 个未接入 Agent 对话框的已注册能力，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `8c2b41e2`（已含 AG12 合并 `8c2b41e2` / 代码 `52965379`、X20 合并 `c815006f`、M25 合并 `4be839b0`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag13-agent-routing-20261225` / `jiujiu/ag13-agent-timeline-routing-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG13 的新建复合片段与复合片段版本升级都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除、AG12 蒙版设置/移除/蒙版变换与蒙版变换关键帧的添加与删除均已合入主线（AG12 随 `8c2b41e2` 合入）。**本切片 AG13 继续这一项**：把选中的片段新建为复合片段，以及把选中的复合片段升级到子序列当前版本。AG12 之后仍有 **22** 个未接入 Agent 对话框的已注册能力；AG13 覆盖其中 2 个，完成后剩余 **20** 个（见 §1.4），第 2 项仍未完成。
3. 跨端工程互通与归档：X12–X20 已合入（X20 代码 `4ec75af2` 随 `c815006f` 合入）；X21 规划 R1 `606e66bc` 在途。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。复合片段路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称复合片段的预览与导出一致。
7. 美术设计与商业化 UI 工作台：M16–M25 已合入（M25 代码 `ba20624e` 随 `4be839b0` 合入）；M26 规划 R1 `cec95f18` 在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16–A22、C14–C18、X15–X20 已合入；C19 代码 `d5381388`（`caption_sidecar_import_merge_strip.dart`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG13 完成后，第 2 项仍有 20 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 背景与实码核对（基线 `8c2b41e2`，逐项读自源码，不凭记忆）

### 1.1 嵌套三个能力的参数与文档层行为

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart` 第 1429–1560 行；文档层行为来自 `packages/studio_document/lib/nest_edit.dart`。

| 能力 | 参数（schema） | 必填 | 文档层行为 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.nest.makeCompound`（第 1429 行） | `clipIds` id 数组，`minItems: 1`；`newSequenceId` id；`name` 字符串，`minLength: 1, maxLength: 256` | `clipIds`、`name` | 编译器：`newSequenceId` 缺省时由 `ctx.allocateId()` 分配，并通过 `outputs.newSequenceId` 返回。文档层 `_makeCompound`：`clipIds` 为空或含 gap → `CLIP_NOT_FOUND`；重复 → `DUPLICATE_ID`；`newSequenceId` 已存在 → `DUPLICATE_ID`；片段所在轨道 `locked` → `FIELD_LOCKED`；所选片段不在同一序列 → `COMPOUND_CROSS_SEQUENCE`；所选片段的音画链接组有成员未被选中 → `COMPOUND_EXTERNAL_LINK`（不静默断开同步）；参与轨道上、所选片段包围区间内有未选中的非 gap 片段 → `COLLISION`；工程中存在任何转场或亮度擦除效果 → `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`。成功时新建子序列，把所选片段移入子序列（时间归零到包围区间起点），并在每条参与轨道的原位置放一个 `source.kind == 'sequence'` 的复合片段；若同时生成视频与音频复合片段且来自完整链接，父层两个复合片段会重新建立链接组。最后用 `NestResolver` 拒绝环与深度大于 8。 | reversibleEdit |
| `timeline.nest.upgrade`（第 1464 行） | `clipIds` id 数组，`minItems: 1`；`fromVersion`、`toVersion` 字符串，`minLength: 1, maxLength: 32`，须匹配 `^(0\|[1-9][0-9]{0,18})$`；`lengthPolicy` ∈ {`fit`, `trim`, `ripple`}；`rippleTrackIds` id 数组 | `clipIds`、`fromVersion`、`toVersion`、`lengthPolicy` | 文档层 `_upgradeNest`：目标不是 `source.kind == 'sequence'` 的复合片段 → `CLIP_NOT_FOUND`；轨道锁定 → `FIELD_LOCKED`；跨序列或指向不同子序列 → `COMPOUND_CROSS_SEQUENCE`；宿主序列不是 `rootSequenceId` → `FEATURE_NOT_IMPLEMENTED`（`upgradeNest.host`）；子序列当前 `version` 不等于 `toVersion`，或复合片段钉住的版本不等于 `fromVersion` → `SOURCE_VERSION_MISSING`；外部链接不完整 → `COMPOUND_EXTERNAL_LINK`；存在转场 → `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`；`lengthPolicy != 'ripple'` 却给了 `rippleTrackIds` → `RIPPLE_TRACKS_REQUIRE_RIPPLE`。`fit` 保持时间线时长并改速率；`trim` 按较短者截断；`ripple` 改为子序列时长并推动后续内容。其他仍钉住 `fromVersion` 的复合片段不会自动跟随。 | reversibleEdit |
| `timeline.nest.commitWriteback`（第 1510 行） | `entryPath` 数组（每项 `nestClipId` + `pinnedVersion`）；`editedChildSequence` 完整子序列对象；`layerPolicies` 数组；`rippleTrackIds` | `entryPath`、`editedChildSequence`、`layerPolicies` | 把嵌套子序列内的编辑沿进入路径原子写回父序列。需要“进入子序列时记录的路径”和“在子序列内编辑后的完整子序列对象”。 | reversibleEdit |

**`buildAgentTimelinePlanFromIntent` 的入参**（第 877–883 行）：`prompt`、`document`、`sequence`、`playhead`、`selectedClipIds`。没有“当前进入的嵌套路径”，也没有“子序列内编辑副本”。因此 `commitWriteback` 所需的 `entryPath` 与 `editedChildSequence` 无法从入参确定性得到；用当前子序列原样充当 `editedChildSequence` 只是伪造一次写回，不接入。

**单步约束**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`。因此 AG13 每个意图只生成 **1 个步骤**。

**Undo/Redo**：两个操作都经 `applyEdit` 落入仓库命令，一次成功应用对应 1 步撤销。

**`syncLock` 说明**：`makeCompound` 不涉及轨道新建；`upgrade` 的 `ripple` 策略由文档层 `_requireRippleWritable` 自行检查锁定轨道。AG13 不传、不改、不打开 `syncLock`。

### 1.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG12 之后）

1. G0 字幕轨守卫（第 1136 行）；H6 画布背景色
2. 1 字幕（第 1264 行，「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. N1（AG11）裁剪 / 基础调色（第 1295–1311 行）
4. **O1（AG12）蒙版（第 1313–1330 行）**
5. K1（AG8）关键帧（第 1332 行起，含「关键帧 / keyframe」即接管，不全则 fail-closed）
6. M1（AG10）光圈 / 时钟 / 亮度擦除；L1（AG9）推入 / 滑动 / 闪黑闪白 / 缩放转场
7. 2 标记（第 1391 行）→ `timeline.marker.set`
8. G1 擦除转场；2b 叠化；2c 不透明度；2d 变换；2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
9. G2 轨道增删与锁定
10. **AG7 H1 编组（第 1848 行起）**：`ag7Compound`（第 1891–1893 行）= 含「复合片段」「嵌套」或 `compound`；编组条件为 `ag7GroupWord && !ag7Compound`。AG7 规划明确写「含『复合片段 / 嵌套 / compound』→ 不接管（`timeline.nest.makeCompound` 留给后续切片）」，AG7 测试第 578–580 行只断言「创建复合片段」`isNot('timeline.clip.group')`。
11. H2 留空隙删除；H3 解除链接；H4 提取音频；H5 链接
12. 3 波纹删除；4 裁剪片段；5 切分；6 删除（第 2187 行起，含「删除 / 删掉 / delete / remove」）；6b 移动
13. G3 主总线；G4 轨道静音 / 独奏；7 音量；重命名（第 2435 行）
14. 其余 → `timeline.intent.unrecognized`

库文件共 4160 行，import 为原 7 条（`package:material_ui/material_ui.dart`、`package:studio_agent/studio_agent.dart`、`package:studio_contracts/studio_contracts.dart`、`package:studio_document/studio_document.dart`、`professional_nle_adapter.dart`、`workbench_session.dart`、`workbench_editing_bay_theme.dart`）。

**现状（实码推断）**：
- 库文件中没有任何分支把复合片段路由到 `timeline.nest.*`。「创建复合片段」「新建复合片段」「把选中片段合成复合片段」目前最终落到 `timeline.intent.unrecognized`。
- 「删除复合片段」「删掉嵌套」含删除动词，会落入第 6 步 `timeline.clip.delete`。删除选中的复合片段本身是合法的删除意图，但「删除复合片段里的某个片段」之类说法有歧义。
- 「复合片段关键帧」含「关键帧」，被 K1 接管并 fail-closed。
- 「重命名复合片段为：片头」含「重命名」，会落入重命名分支 → `timeline.project.rename`，把复合片段名称误当成工程标题。

### 1.3 选中口径（AG13 复用，不修改）

- `ag5ValidSelected`（第 963–980 行）：在 `sequences.first`（准入保证 `sequences[0].id == rootSequenceId`，见 `local_admission.dart` 第 109 行）的轨道中查找，存在、非 gap、按输入顺序去重，`playhead == null` 时也读取；每项带 `kind`（轨道类型：`video` / `audio` 等）与 `item`。
- `ag7SelectionHasCaption`（第 1852 行起）：`selectedClipIds` 中出现字幕 id 时为真。
- 单步计划 `ag6Step`（第 1042 行）。

### 1.4 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力。基线 `8c2b41e2` 的 `agent_approval_diff_card.dart` 以字符串字面量引用了其中 **62** 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG12 的口径属于豁免，仍计入未接入。字面量未引用的有 21 个，加被引用但豁免的 1 个。因此 **AG12 之后未接入 21 + 1 = 22 个**，与 AG12 规划 §1.4 一致。

**AG12 之后仍剩余的 Agent 路由项（22）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（5）：`timeline.effect.setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**AG13 覆盖项（2）**：`timeline.nest.makeCompound`、`timeline.nest.upgrade`。

**AG13 之后仍剩余（20）**：22 − 2 = 20，即上表去掉这 2 个；`timeline.nest.commitWriteback` 仍在剩余项中，不标完成。豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. 嵌套中的 `makeCompound` + `upgrade`，原位新增 P1 分支**：在 O1（AG12）之后、K1（AG8）之前插入 P1，零新增 import，100% Web-safe，编码阶段严格 3 文件 | 2 | **选用**。两者参数都能从选中片段与文档确定性得到：`clipIds` 来自有效选中，`name` 来自原话显式名称或文档化默认名「复合片段」，`fromVersion` 来自复合片段钉住的版本，`toVersion` 来自子序列当前版本，`lengthPolicy` 只接受原话明确说出的策略。AG7 已把复合片段留给后续切片。`commitWriteback` 缺少进入路径与编辑后的子序列，留在剩余项。 |
| B. 嵌套 3 个能力全部接入 | 3 | 不选。`commitWriteback` 的 `entryPath`、`editedChildSequence` 不在路由入参中，接入只能伪造。 |
| C. 效果组：`removeSpeedCurve`、`removeFileLut`、`setEnabled` | 3 | 暂缓，不是冻结。`removeSpeedCurve` 可按选中片段找到唯一曲线变速效果；`removeFileLut` 可不传 `effectId` 移除主序列 LUT；`setEnabled` 可按选中对象与效果类型词定位 `effectId`。但 `setSpeedCurve` 需要至少 2 个 `{u, rate}` 控制点且末点 `u` 须等于片段时长，`setFileLut` 需要内联 `.cube` 文本，且 `setEnabled` 与 AG12「停用蒙版」（走 `mask.set`）存在词面重叠。可作为后续切片，本切片不接入。 |
| D. 字幕样式 / 动效：`caption.setStyle`、`removeStyle`、`setMotion` | 3 | 暂缓，不是冻结。当前第 1 步字幕分支会接管所有含「字幕」的原话并新增一条字幕，「字幕样式」「字幕动效」目前会被误当成新增字幕；但样式参数是开放对象，动效预设（入场 / 出场 / 循环 / 逐字高亮）需要逐项映射，且必须保持零烧录。留给字幕对齐的后续切片；`explicitSourceCrop` 保持既有关闭口径，不路由。 |
| E. 只读查询 3 个 | 3 | 暂缓。查询是 `readOnly`，不产生可撤销编辑；审批卡与应用流程按编辑差异设计，查询结果如何在内联卡片展示需要单独设计。 |
| F. `clip.paste`、音频 `setBusRoutes` / `appendAsset`、豁免 4 项 | 其余 | 不选。`clip.paste` 必填会话剪贴板 `payload`（含 hash），公共签名拿不到；`setBusRoutes` 需要完整母线拓扑；`appendAsset` 需要 asset / blob / rights 载荷；豁免项保持豁免。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先在时间线上选中一个或多个片段，再通过「新建复合片段」把它们打包成一个复合片段；对已有的复合片段，在子序列更新后把它升级到新版本，并选择时长处理方式。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。选中不明确、名称歧义、升级策略未说明或有歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜片段、不静默替用户选择时长策略。

### 3.1 插入位置与优先级（精确）

新增 **P1 复合片段分支**，插入在 **O1（AG12）之后、K1（AG8）之前**，即第 1330 行 `if (ag12Plan != null) return ag12Plan;` 之后、第 1332 行 `// K1 (AG8)` 注释之前。

- **放在 O1 之后**：N1、O1 只接管裁剪 / 调色 / 蒙版词，复合片段原话不会被它们接管；放在其后不改变 AG11、AG12 的既有断言。
- **放在 K1 之前**：「复合片段关键帧」这类含关键帧的原话由 P1 接管并 fail-closed，不会落入 K1 后被解释成其他关键帧。
- 早于 2 标记、AG7 编组、6 删除与重命名：含复合片段词的原话不会落入 `marker.set`、`clip.group`、`clip.delete` 或 `project.rename`。AG7 对「创建复合片段」的断言是 `isNot('timeline.clip.group')`，P1 返回 `makeCompound` 或 `unrecognized` 都满足。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- 相对 AG1–AG12：不改任何既有分支的条件、参数与顺序，只在上述位置插入 P1。

### 3.2 触发词与操作分类

**复合片段词**：「复合片段」「嵌套」，或英文 `\bcompound\b` / `\bnest(ed)?\b`。不含这些词时 P1 返回 `null`，继续后续分支。

接管后按顺序判断：
1. 含「写回」「提交嵌套」「writeback」→ fail-closed（`commitWriteback` 不接入）。
2. 含「关键帧 / keyframe」→ fail-closed。
3. 含「解除复合」「取消复合」「拆开复合」「解散复合」「分离复合」「释放复合」「uncompound」「decompose」→ fail-closed。目录中没有“解除复合片段”能力，不改写成删除或取消编组。
4. 含「重命名」「改名」「rename」→ fail-closed，不落入 `project.rename`。
5. 含升级词「升级」「更新版本」「同步版本」「upgrade」→ `timeline.nest.upgrade`（§3.4）。
6. 含删除动词「删除 / 删掉 / 移除 / 去掉 / remove / delete」且不含新建词 → fail-closed。不把“删除复合片段”在 P1 内改写成 `clip.delete`，也不落入后续删除分支；用户要删除复合片段时直接说「删除」。
7. 含新建词「新建」「创建」「生成」「合成」「打包」「合并为」「做成」「make」「create」，或不含上述动词的「复合片段」单独说法 → `timeline.nest.makeCompound`（§3.3）。
8. 其余含复合片段词但无法分类的说法 → fail-closed。

同时出现「编组」「组合」「group」与新建词以外的编组意图（如「编组为复合片段」）按第 7 条处理为新建复合片段；若同时含「取消编组」→ fail-closed。

### 3.3 `timeline.nest.makeCompound`：新建复合片段

**目标片段（对齐剪映：先选中片段再新建复合片段）**：
1. `ag5ValidSelected` 至少 1 条（schema `minItems: 1`，单个片段也可新建复合片段）。
2. `ag5ValidSelected` 为空，或 `ag7SelectionHasCaption()` 为真，或 `selectedClipIds` 中有 id 未被 `ag5ValidSelected` 收录（不存在、是 gap 或不在主序列）→ fail-closed。
3. 不回退到播放头所在片段，也不回退到第一个视频片段。
4. `clipIds` 按 `ag5ValidSelected` 的顺序传入。

**名称**：
1. 原话中出现「命名为」「名为」「名称」「叫做」「叫」，或英文 `named` / `called`，其后（可有「：」「:」）的文本作为名称；或原话中出现一对「」/“”/"" 引号，取引号内文本。
2. 取到的名称去掉首尾空白后为空，或超过 256 个字符 → fail-closed。
3. 同时出现两种名称来源且内容不同 → fail-closed。
4. 没有给出名称 → `name: '复合片段'`（对齐剪映新建复合片段的默认名称；schema 要求 `name` 必填且非空）。

**不写 `newSequenceId`**：由编译器分配。

**示例**：
- 「新建复合片段」+ 选中 `clip-v1`、`clip-v2` → `makeCompound`，`clipIds: ['clip-v1', 'clip-v2']`，`name: '复合片段'`。
- 「创建复合片段，命名为：片头」→ `name: '片头'`。
- 「新建复合片段」+ 未选中 → `unrecognized`。

### 3.4 `timeline.nest.upgrade`：升级复合片段版本

**目标片段**：
1. `ag5ValidSelected` 至少 1 条，且每一条的 `item['source']` 是 Map 且 `source['kind'] == 'sequence'`；否则 fail-closed。
2. 字幕选中或有未收录的选中 id → fail-closed（同 §3.3）。

**版本**：
1. `fromVersion`：所有目标复合片段的 `source['version']` 必须相同且为字符串，取该值；不同 → fail-closed。
2. `toVersion`：所有目标指向的 `source['id']` 必须相同；在 `json['sequences']` 中找到该子序列，取其 `version`。找不到或不唯一 → fail-closed。
3. `fromVersion == toVersion`（已是当前版本）→ fail-closed，不生成无意义的升级计划。
4. 原话中若显式写出目标版本号，且与子序列当前版本不同 → fail-closed（文档层只接受子序列当前版本）。

**时长策略（必须由原话明确给出，不设默认）**：
- 「适配」「适应时长」「保持时间线时长」「fit」→ `fit`。
- 「裁剪时长」「截断」「trim」→ `trim`。
- 「波纹」「推移后续」「ripple」→ `ripple`。
- 没有策略词，或出现两种及以上策略 → fail-closed。
- `rippleTrackIds` 不写，由文档层按既有规则决定；原话点名具体轨道 → fail-closed。

### 3.5 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步。`makeCompound` 的 `args` 含 `clipIds` 与 `name`；`upgrade` 的 `args` 含 `clipIds`、`fromVersion`、`toVersion` 与 `lengthPolicy`。
- 审批卡沿用既有内联 Diff 展示步骤与参数，用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 解散刚新建的复合片段并恢复原片段位置，或恢复升级前的版本与时长；Redo 重做。
- 文档层拒绝时，文档不变，错误码（如 `FIELD_LOCKED`、`COMPOUND_EXTERNAL_LINK`、`COLLISION`、`TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`、`SOURCE_VERSION_MISSING`、`FEATURE_NOT_IMPLEMENTED`）内联显示。
- fail-closed 时返回 `timeline.intent.unrecognized`，经路由器得到结构化 `CAPABILITY_UNKNOWN`，内联显示，不弹窗。

### 3.6 多端说明

AG13 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内、O1（AG12）之后、K1（AG8）之前新增 P1 分支，以及文件末尾的私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG12 既有分支，零删除既有代码行。可调用同文件既有的 `ag6Step`、`ag5ValidSelected` 口径与 `ag7SelectionHasCaption`，不修改它们。
2. `packages/studio_editor_ui/test/agent_nest_routing_ag13_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag13-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- M26：`/workspace/studio-art-m26-project-asset-lifecycle-dark-touch-20261225` @ `cec95f18`，仅 `docs/plans/2026-12-25-slice-m26-project-asset-lifecycle-dark-touch.md`。
- C19：`/workspace/studio-caption-c19-20261225` @ `d5381388`，涉及 `caption_sidecar_import_merge_strip.dart`、其测试与 C19 规划文档。
- X21：`/workspace/studio-x21-chunk-assembly-polish-20261225` @ `606e66bc`，仅 `docs/plans/2026-12-25-slice-x21-chunk-assembly-polish.md`。

以上均不涉及 `agent_approval_diff_card.dart` 与 AG13 的测试、规划文件，与 AG13 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`，不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG12 的做法，用 `dart:io` 读取库源码做静态守卫。
- 不打开 `ExplicitSourceCaptionCrop`（源字幕裁切保持既有关闭口径）。
- 字幕不烧录：不改 `styleEffectId == null` 口径，不把字幕或标记写进预览或 MP4；含字幕词的原话保持既有字幕分支。
- 不传、不改、不打开 `syncLock`；不打开 I-007 变速嵌套、limiter / I-060。
- 视频轨与字幕轨的静音 / solo 继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音 / solo 只走 `timeline.track.setAudioState`。
- 不改任何永久诚实锁：`directRtcAvailable=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`。
- 不推送、不合入 `main`、不 force-push、不变基。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称物理真机、六端、PEC 整体一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。

---

## 6. TDD 验收矩阵（先纯 RED，再 GREEN）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败（RED），记录 exitCode 与失败条数；再改库文件使其通过（GREEN）。

- **T1 新建复合片段**：「新建复合片段」「创建复合片段」「把选中片段合成复合片段」+ 选中 2 个视频片段 → `timeline.nest.makeCompound`，`clipIds` 为选中 id，`name: '复合片段'`，不写 `newSequenceId`；选中 1 个片段也 → `makeCompound`；「创建复合片段，命名为：片头」→ `name: '片头'`；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 新建 fail-closed**：未选中 → `unrecognized`；选中含字幕 → `unrecognized`；「新建复合片段，命名为：」空名称 → `unrecognized`；「解除复合片段」「拆开复合片段」→ `unrecognized`；「重命名复合片段为：片头」→ `unrecognized`，不落入 `project.rename`；「删除复合片段」→ `unrecognized`，不落入 `clip.delete`；「写回嵌套子序列」→ `unrecognized`，不路由 `commitWriteback`。
- **T3 升级复合片段**：选中钉住旧版本的复合片段 +「升级复合片段，适配」→ `timeline.nest.upgrade`，`fromVersion` 为钉住版本，`toVersion` 为子序列当前版本，`lengthPolicy: 'fit'`；「升级复合片段 trim」→ `'trim'`；「升级复合片段，波纹」→ `'ripple'`，不写 `rippleTrackIds`；apply 后 1 步 Undo/Redo。
- **T4 升级 fail-closed**：未说策略 → `unrecognized`；同时说「适配」与「波纹」→ `unrecognized`；选中的不是复合片段 → `unrecognized`；已是当前版本 → `unrecognized`；多个复合片段钉住不同版本 → `unrecognized`。
- **T5 文档层拒绝**：「新建复合片段」而工程存在转场 → `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`，文档不变；所选片段的链接伙伴未选中 → `COMPOUND_EXTERNAL_LINK`；锁定轨道 → `FIELD_LOCKED`；以上错误均内联显示，不弹窗。
- **T6 审批 Diff 预览**：「新建复合片段」的 dryRun 计划为单步，审批卡内联展示该步骤；apply 计划沿用 dryRun 的 `planId`。
- **T7 既有意图零回退**：「编组选中片段」仍 → `clip.group`；「创建复合片段」仍满足 `isNot('timeline.clip.group')`；「删除」仍 → `clip.delete`；「粘贴」仍不是 `clip.paste`；「添加字幕：新建复合片段」仍 → `caption.set`；「添加蒙版」保持 AG12 结果；「删除蒙版」仍 → `mask.remove`；「画面裁剪左边 10%」仍 → `effect.setCrop`；「在播放头添加不透明度关键帧 20%」仍 → `keyframe.setOpacity`；「添加标记 复合片段」仍 → `marker.set`；「重命名项目为：新标题」仍 → `project.rename`。
- **T8 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart`；`git diff -U0 8c2b41e2` 删除行 0；串行回归 AG12、AG11、AG10、AG9、AG8、AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿（基线合计 122 条）。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_nest_routing_ag13_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_nest_routing_ag13_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_*_test.dart
```

---

## 7. 规划同行互审记录（4/4）与修订记录

### 7.1 规划同行互审记录（4/4）

| 同伴 | 结论 | 说明 |
| --- | --- | --- |
| 字幕导出 | 待审 | 规划 R1 待只读审查。 |
| 音频 | 待审 | 规划 R1 待只读审查。 |
| 跨端 | 待审 | 规划 R1 待只读审查。 |
| 美术设计 | 待审 | 规划 R1 待只读审查。 |


### 7.3 编码记录（R2）

- 规划 R1 `828dcec9` 已由字幕导出、音频、跨端、美术设计审查通过，齐 4/4 后编码。
- 纯 RED：仅新增 `packages/studio_editor_ui/test/agent_nest_routing_ag13_20261225_test.dart`，`lib/` 未改。`PURE_RED_EXIT_CODE=1`。T1、T2、T3、T5、T6、T7 失败；T4 在实现前因升级尚未接管而落到 `unrecognized`，T8 静态守卫在尚无 P1 注释时不强制位置。
- GREEN：在 O1（AG12）之后、K1（AG8）之前插入 P1，并在文件末尾追加私有辅助 `_ag13BuildNestPlan`。零删除既有代码行，零新增 import。
- 标记例外：含「标记」或 `marker` 的复合片段原话，P1 返回 `null`，以保持 T7「添加标记 复合片段」仍 → `timeline.marker.set`。这与 §3.1「含复合片段词的原话不会落入 marker.set」的字面冲突，按 T7 与 AG12 蒙版分支的既有标记例外处理。
- T7「添加蒙版」：本夹具没有已登记的蒙版 blob，AG12 既有结果是 `timeline.intent.unrecognized`，不是 `timeline.mask.set`。用例按该既有结果断言，未改 AG12。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_nest_routing_ag13_20261225_test.dart` → `No issues found!`
- 串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart` → `130/130 All tests passed!`（基线 122 + AG13 8）。
- 仅云端 Linux 口径。不宣称物理真机、六端、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。AG13 之后仍余 20 个未接入能力，含 `timeline.nest.commitWriteback`。

### 7.2 修订记录

- **R1（2026-12-25）**：初版。基于主线 `8c2b41e2`（已含 AG12 合并）实码核对嵌套三个能力的参数与文档层准入；确认 `commitWriteback` 所需的进入路径与编辑后子序列不在路由入参中；核对 AG12 之后的路由顺序，确认 AG7 把复合片段留给后续切片、「重命名复合片段」会落入 `project.rename`、「删除复合片段」会落入 `clip.delete`；复核 83 个已注册能力中 AG12 之后未接入对话框的 22 个；比较效果组、字幕样式 / 动效、只读查询、粘贴、音频与豁免项后选用方案 A 的 2 个能力，AG13 之后剩余 20 个；定义 P1 插入位置（O1 之后、K1 之前）、触发词、操作分类、目标片段、名称、版本与时长策略、审批与 Undo/Redo、零文件冲突核对、红线与 T1–T8。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

> 诚实边界：本规划只定义云端 Linux 下的静态检查与 Widget 测试口径，不代表物理真机、六端、PEC 整体预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。AG13 之后 Agent 时间线路由仍有 20 个未接入的已注册能力（含 `timeline.nest.commitWriteback` 与 4 个豁免项），第一组第 2 项不标完成。
