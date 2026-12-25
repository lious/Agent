# Slice AG12 规划 R1：Agent 片段蒙版的设置、移除、蒙版变换与蒙版变换关键帧添加、删除自然语言路由

> **状态**：规划 R1 已于 2026-12-25 获 `Studio开发` 4/4 同伴审查通过（字幕导出、音频、美术设计、跨端）；已按纯 RED → GREEN 完成编码，待 4/4 代码复测。AG12 之后仍有 22 个未接入 Agent 对话框的已注册能力，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `f1cf8789`（已含 AG11 合并 `f1cf8789` / 代码 `ee5c18e4`、A22 合并 `8e34a5ce`、X19 合并 `34f58f9d`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag12-agent-routing-20261225` / `jiujiu/ag12-agent-timeline-routing-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG12 的每一条蒙版写入都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除均已合入主线（AG11 随 `f1cf8789` 合入）。**本切片 AG12 继续这一项**：选中视频片段的蒙版设置与移除，以及蒙版变换的静态设置和蒙版变换关键帧的添加与删除。AG11 之后仍有 **27** 个未接入 Agent 对话框的已注册能力；AG12 覆盖其中 5 个，完成后剩余 **22** 个（见 §1.4），第 2 项仍未完成。
3. 跨端工程互通与归档：X12–X18 已合入；X19 代码 `bd59b6a0` 已随 `34f58f9d` 合入。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。蒙版路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称蒙版的预览与导出一致。
7. 美术设计与商业化 UI 工作台：M16–M23 已合入；M24 代码 `24ea792e`（`project_inspector.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16–A21、C14–C17、X15–X19 已合入；A22 代码 `0a6d1fea` 已随 `8e34a5ce` 合入；C18 规划 R1 `6af6c28e`（`caption_bilingual_sidecar_audit_strip.dart`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG12 完成后，第 2 项仍有 22 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 背景与实码核对（基线 `f1cf8789`，逐项读自源码，不凭记忆）

### 1.1 五个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`（第 1002–1140 行）；文档层行为来自 `packages/studio_document/lib/clip_mask_edit.dart`；矩阵语义来自 `packages/studio_document/lib/s5_clip_mask_transform.dart`；参数 schema 校验来自 `packages/studio_agent/lib/timeline_route_types.dart`；项目 schema 来自 `packages/studio_document/lib/src/project_schema.dart`。

| 能力 | 参数（schema） | 必填 | 默认值与文档层行为 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.mask.set`（第 1002 行） | `clipId` id；`blobHash` 字符串，`minLength: 1, maxLength: 128`；`blob` 对象，`properties: {}` 且 `additionalProperties: true`（不校验内部字段）；`invert` 布尔；`enabled` 布尔 | `clipId`、`blobHash`（第 1020 行） | 编译器：`invert` 缺省 `false`，`enabled` 缺省 `true`，`blob` 缺省 `null`（第 1022–1031 行）。文档层 `_setClipMask`：`blobHash` 已在 `blobs` 中且 `role == 'mask'` 时直接引用；不存在且未给 `blob`，或给了 `blob` 但 `blob['hash'] != blobHash` → `REF_NOT_FOUND`；已存在或新给的 blob `role != 'mask'` → `RESOURCE_ROLE_MISMATCH`。更新已有蒙版时**保留**原 `transform` 与 `keyframes`；新建时 `transform` 为恒等 `[1, 0, 0, 1, 0, 0]`、`keyframes` 为空。`blobHash`、`invert`、`enabled` 三者与现状完全相同 → 返回原文档（无变化）。替换 blob 后，不再被引用的旧 `role: 'mask'` blob 会被清理。 | reversibleEdit |
| `timeline.mask.remove`（第 1038 行） | `clipId` id | `clipId` | 文档层 `_removeClipMask`：片段没有蒙版 → 返回原文档（无变化，不报错）；否则删除该蒙版效果，并清理不再被引用的 `role: 'mask'` blob。 | reversibleEdit |
| `timeline.mask.setTransform`（第 1057 行） | `clipId` id；`transform` 数值数组，`minItems: 6, maxItems: 6`，元素为有限数值（schema 不设上下限） | `clipId`、`transform` | 文档层 `_validateMaskTransformMatrix`：长度必须为 6；每个分量有限且在 −1e12–1e12；行列式 `a*d − b*c` 的绝对值必须大于 1e-12（可逆）；否则 `UNSUPPORTED_EDIT_TECHNIQUE`。片段没有蒙版 → `REF_NOT_FOUND`。与当前矩阵相同 → 返回原文档。 | reversibleEdit |
| `timeline.mask.setTransformKeyframe`（第 1086 行） | `clipId` id；`localTime` 非负有理时间 `{n: String, d: int}`；`transform` 6 元数值数组；`interpolation` ∈ {`linear`, `hold`} | `clipId`、`localTime`、`transform` | 编译器：`interpolation` 缺省 `'linear'`。文档层：`localTime` 须在 0 到片段时长之间（含端点），否则 `KEYFRAME_OUT_OF_RANGE`；须落在序列帧网格（`tiesToEven` 量化后不变），否则 `KEYFRAME_NOT_ON_FRAME`；片段没有蒙版 → `REF_NOT_FOUND`；插值只允许 hold / linear；矩阵校验同 `setTransform`；同一时间已有 `param: 'transform'` 关键帧 → 原地更新（保留 id）；新增时关键帧总数 ≥ 256 → `UNSUPPORTED_EDIT_TECHNIQUE`；写入后按时间排序，`easing` 恒为 `null`。 | reversibleEdit |
| `timeline.mask.removeTransformKeyframe`（第 1121 行） | `clipId` id；`localTime` 非负有理时间 | `clipId`、`localTime` | 文档层：时间范围与帧网格准入同上；片段没有蒙版 → `REF_NOT_FOUND`；该时间没有 `param: 'transform'` 关键帧 → 返回原文档（无变化，**不报** `KEYFRAME_NOT_FOUND`，与 AG11 的光栅关键帧删除不同）。 | reversibleEdit |

**矩阵语义（实码）**：`s5_clip_mask_transform.dart` 第 11–13 行写明，`transform` 是 Canvas/SVG 约定的 `[a, b, c, d, e, f]` **像素**仿射矩阵，把蒙版像素坐标映射到源画面像素坐标：`x' = a*x + c*y + e`，`y' = b*x + d*y + f`。能力摘要里写作 `[a, b, c, d, tx, ty]`，即 `e`/`f` 就是平移量，单位是像素，不是 0–1 归一化值。

**共同准入（`_requireEditableVideoClipForMask`）**：
- `clipId` 不存在：若它是字幕 id → `UNSUPPORTED_EDIT_TECHNIQUE`，否则 `CLIP_NOT_FOUND`。
- 不在视频轨，或片段没有 `source` → `UNSUPPORTED_EDIT_TECHNIQUE`。
- 轨道 `locked`，或片段 `lockedFields` 含 `*`、`effects`、`effectIds` 或以 `effects.` / `effectIds.` 开头的字段 → `FIELD_LOCKED`。
- 同一片段挂了多于 1 个 `mask` 效果 → `UNSUPPORTED_EDIT_TECHNIQUE`。

**形状枚举核对（重要）**：五个能力的 schema 中**没有任何形状字段或形状枚举**。片段蒙版的形状由 `blobHash` 指向的 `role: 'mask'` PNG blob 决定。`packages/studio_motion_fx/lib/src/masks.dart` 第 7 行的 `enum MaskShape { linear, rectangle, circle, ellipse, star, polygon }` 属于动效矢量蒙版，不是这五个 `timeline.mask.*` 能力的参数；`professional_workbench_panels.dart` 第 589 行的「形状蒙版」选项也走这条动效路径。因此 AG12 不把「圆形 / 矩形 / 线性 / 星形」等形状词映射成任何 `blobHash`。

**blob 元数据（项目 schema `Blob`）**：必填 `hash`、`bytes`、`mime`、`packagePath`、`role`；`hash` 须匹配 `^sha256:[0-9a-f]{64}$`。检视器 `InspectorClipMaskControls`（`professional_workbench_panels.dart` 第 1642–1648 行）在项目没有任何蒙版 blob 时使用占位元数据 `sha256:aaaa…aaaa`（64 个 `a`）、`bytes: '256'`、`mime: 'image/png'`、`packagePath: 'assets/mask-a.png'`、`role: 'mask'`，注释写明“Metadata only; no mask raster is claimed to be rendered here”。A3 路由测试 `timeline_capability_router_a3_test.dart` 第 12–21 行使用同一份占位元数据。

**时间编码**：`Q.fromJson` 要求 `n` 为规范十进制字符串、`d` 为 1–1e9 的整数，且约分后不变；否则 `TIME_ENCODING` / `TIME_NON_CANONICAL`。

**Undo/Redo**：五个操作都经 `applyEdit` 落入仓库命令，Undo/Redo 使用快照 `before_ref` / `after_ref`（`edit_algebra.dart` 第 2227 行注释），一次成功应用对应 1 步撤销。

**单步约束**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`（第 359 行）。因此 AG12 每个意图只生成 **1 个步骤**，一次只处理一个片段上的一项蒙版操作。

**`syncLock` 说明**：五个能力都不涉及轨道新建，不传、不改、不打开 `syncLock`。

### 1.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG11 之后）

公共签名（第 877–883 行）：`buildAgentTimelinePlanFromIntent({required String prompt, required ProjectDocument document, int sequence = 1, Q? playhead, List<String>? selectedClipIds})`。

1. G0 字幕轨守卫（第 1136 行）；H6 画布背景色
2. 1 字幕（第 1264 行，「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. **N1（AG11）裁剪 / 基础调色（第 1295–1310 行）**
4. **K1（AG8）关键帧（第 1313–1328 行，含「关键帧 / keyframe」即接管，不全则 fail-closed）**
5. M1（AG10）光圈 / 时钟 / 亮度擦除；L1（AG9）推入 / 滑动 / 闪黑闪白 / 缩放转场
6. 2 标记（第 1372–1373 行，「标记 / 打点 / marker」）→ `timeline.marker.set`
7. G1 擦除转场；2b 叠化；2c 不透明度；2d 变换；2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
8. G2 轨道增删与锁定；H1–H5 编组 / 留空隙删除 / 解除链接 / 提取音频 / 链接
9. 3 波纹删除；4 裁剪片段（第 2014 行）；5 切分；6 删除（第 2168–2171 行，含「删除 / 删掉 / delete / remove」）；6b 移动
10. G3 主总线；G4 轨道静音 / 独奏；7 音量；重命名
11. 其余 → `timeline.intent.unrecognized`

库文件共 3892 行，import 为原 7 条（第 11–18 行：`package:material_ui/material_ui.dart`、`package:studio_agent/studio_agent.dart`、`package:studio_contracts/studio_contracts.dart`、`package:studio_document/studio_document.dart`、`professional_nle_adapter.dart`、`workbench_session.dart`、`workbench_editing_bay_theme.dart`）。

**现状（实码推断）**：
- 库文件中唯一出现「蒙版 / mask」的位置是 N1 的 `_ag11OtherEffectRe`（第 3638 行：`\blut\b|滤镜|蒙版|\bmask\b|曲线变速|变速曲线|speed\s*curve`），它只在裁剪 / 调色词同时出现时让 N1 fail-closed。没有任何分支把蒙版路由到 `timeline.mask.*`。
- 「删除蒙版」「删掉蒙版」「delete mask」「remove mask」含删除动词，且不含关键帧，会穿过前面所有分支，落入第 6 步 `timeline.clip.delete`，把“删蒙版”误当成“删片段”。这是当前最危险的误路由。
- 「移除蒙版」「去掉蒙版」不含第 6 步的删除动词，最终落到 `timeline.intent.unrecognized`。
- 「添加蒙版」「反转蒙版」等静态说法目前落到 `unrecognized`。
- 「蒙版位置关键帧」「删除蒙版缩放关键帧」含「关键帧」，被 K1 接管；K1 的 `_ag8BuildKeyframePlan` 只识别不透明度 / 变换 / 增益通道，蒙版词不构成通道，返回 `null` 后调用方返回 `unrecognizedPlan()`。
- 「蒙版关键帧打点」若不含「关键帧」而含「打点」，会落入 2 标记。

### 1.3 选中、时间与数值的既有实现（AG12 复用，不修改）

- **选中口径** `ag5ValidSelected`：存在于序列、非 gap、按输入顺序去重，`playhead == null` 时也读取；每项带 `kind` 与 `item`。
- **时间扫描** `_ag8ScanTimes`（第 663 行起）：识别帧、毫秒、秒，返回时间列表与去掉时间后的文本；AG8 规则是显式时间只有带「片段内 / 局部 / local」标记才接受，否则用播放头换算成片段局部时间。
- **数值** `_ag8Numbers`、`_ag8Has`（第 692 行）、`_rootSequenceFrameRate`。
- **单步计划** `ag6Step`：生成 `dryRun` 单步计划。

### 1.4 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力（`tool_registry.dart` 的 `timeline.inspect` 是工具名，不计入）。基线 `f1cf8789` 的 `agent_approval_diff_card.dart` 以字符串字面量引用了其中 **57** 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG11 的口径属于豁免，仍计入未接入。字面量未引用的有 26 个，加被引用但豁免的 1 个。因此 **AG11 之后未接入 26 + 1 = 27 个**，与 AG11 规划 §7.5 一致。

**AG11 之后仍剩余的 Agent 路由项（27）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（5）：`timeline.effect.setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**AG12 覆盖项（5）**：`timeline.mask.set`、`timeline.mask.remove`、`timeline.mask.setTransform`、`timeline.mask.setTransformKeyframe`、`timeline.mask.removeTransformKeyframe`。

**AG12 之后仍剩余（22）**：27 − 5 = 22，即上表去掉这 5 个。继续留在第一组第 2 项。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. 蒙版 5 个能力，原位新增 O1 分支**：在 `lib/agent_approval_diff_card.dart` 的 N1 之后、K1 之前插入 O1，零新增 import，100% Web-safe，编码阶段严格 3 文件 | 5 | **选用**。AG11 规划 §2 方案 B 曾因 `blobHash` 与 6 元矩阵“无法从口语确定”而暂缓蒙版；本规划不靠猜，而是规定：`blobHash` 只能来自原话中的显式 `sha256:` 哈希、片段当前蒙版，或项目中唯一的 `role: 'mask'` blob，三者都没有时 fail-closed；矩阵只能来自原话显式给出的 6 个分量或文档化的恒等矩阵；更新蒙版时显式回填当前 `invert` / `enabled`，避免编译器默认值覆盖现状。这样五个能力都能确定性解析，且「删除蒙版」不再误入 `clip.delete`。 |
| B. 只接 `mask.remove` | 1 | 不选。不构成完整一组，且 `mask.set` 的反转 / 启用仍无法经对话框完成。 |
| C. 新增蒙版选择弹窗或形状选择器，让用户挑 blob 或形状 | 5 | 不选。违反零弹窗；形状枚举不属于这五个能力；新增界面控件会扩大文件范围。 |
| D. 「添加蒙版」在没有可用 blob 时静默使用检视器占位 `sha256:aaaa…aaaa` | 5 | 不选。占位元数据只声明元数据、不声明渲染出蒙版图，静默写入会让审批卡看起来像加了一个真实形状；本规划要求此时 fail-closed，或由用户在原话中显式给出哈希。 |
| E. 曲线变速、LUT、效果开关、字幕样式 / 动效、粘贴、嵌套、音频总线 / 追加素材 | 其余 | 不选。曲线变速需要控制点且不打开 I-007；LUT 需要内联 `.cube` 文本；`setEnabled` 需要 `effectId`；字幕属字幕专项且须保持零烧录；`clip.paste` 需要会话剪贴板；嵌套涉及复合片段写回；音频两项属音频专项。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先选中一个视频片段，再在「画面 → 蒙版」里添加、反转、删除蒙版，或调整蒙版的位置、大小、旋转，并在播放头所在的片段局部时间给蒙版变换打关键帧。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、蒙版资源不明确、矩阵分量不全、形状或参数有歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜片段、不静默补 blob、不静默补矩阵分量、不把形状词当成蒙版资源。

### 3.1 插入位置与优先级（精确）

新增 **O1 蒙版分支**，插入在 **N1（AG11）之后、K1（AG8）之前**，即第 1310 行 `if (ag11Plan != null) return ag11Plan;` 之后、第 1312 行空行与第 1313 行 `// K1 (AG8)` 注释之前。

- **放在 N1 之后**：N1 已把「蒙版裁剪左边 10%」这类裁剪 + 蒙版混合原话 fail-closed（AG11 测试第 799 行断言 `unrecognized`）。O1 在 N1 之后，这条既有断言不受影响。
- **放在 K1 之前**：K1 只要原话含「关键帧 / keyframe」就接管，蒙版关键帧目前在 K1 内 fail-closed。O1 在 K1 之前时，「蒙版位置关键帧」「删除蒙版缩放关键帧」等含蒙版词的关键帧原话由 O1 处理；不含蒙版词的关键帧原话 O1 不接管，继续由 K1 按 AG8 处理。
- 同时早于 2 标记、4 片段修剪与 6 删除，因此「删除蒙版」「删掉蒙版」「delete mask」「remove mask」不会落入 `timeline.clip.delete`，「蒙版打点」不会落入 `marker.set`。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- 相对 AG1–AG11：不改任何既有分支的条件、参数与顺序，只在上述位置插入 O1。

O1 只在原话命中 §3.2 的**蒙版词**时接管。一旦接管，目标不唯一、资源不明确、参数缺失或歧义都返回 `unrecognizedPlan()`，**不向后落入** K1、`marker.set`、`clip.trim`、`clip.delete` 或其他分支。不含蒙版词的原话完全不受影响。

**标记例外**：原话含「标记 / marker」，或不含「关键帧 / keyframe」但含「打点」，且不是关键帧语境时，O1 不接管，保持 2 标记的既有行为（例如「添加标记 蒙版」仍 → `marker.set`）。

不改公共函数签名。

### 3.2 触发词与操作分类

**蒙版词**：「蒙版」，或英文 `\bmasks?\b`。

同时出现其他效果词（「裁剪」「调色」「曝光」「对比度」「饱和度」「LUT」「滤镜」「曲线变速」「变速曲线」，或英文 `crop` / `lut` / `speed curve`）→ fail-closed。

操作分类（按顺序判断）：
1. 含「关键帧」或英文 `keyframe` → 关键帧路径（§3.6）。其中含删除动词「删除 / 删掉 / 移除 / 去掉 / remove / delete」→ `timeline.mask.removeTransformKeyframe`；否则 → `timeline.mask.setTransformKeyframe`。
2. 否则，含删除动词且不含变换词（§3.5）→ `timeline.mask.remove`。
3. 否则，含变换词，或原话给出 6 元矩阵 → `timeline.mask.setTransform`。
4. 否则，含删除动词且含变换词（如「删除蒙版变换」）→ fail-closed。目录中没有“移除蒙版变换”能力，不改写成重置为恒等矩阵，也不落入 `clip.delete`。
5. 其余 → `timeline.mask.set`（§3.4）。

### 3.3 目标片段（对齐剪映：先选中片段再加蒙版）

1. `ag5ValidSelected` 恰好 1 条，且 `kind == 'video'`、`item['source'] != null` → 该片段。
2. 选中 0 条、多于 1 条，或选中的是音频片段 → fail-closed。
3. 不回退到播放头所在片段，也不回退到第一个视频片段（与 AG8 / AG11 的「恰好一个有效选中」口径一致）。

### 3.4 `timeline.mask.set`：设置、反转、启用与停用

**`blobHash` 的确定性来源（按优先级）**：
1. 原话中出现恰好一个匹配 `sha256:[0-9a-f]{64}` 的哈希 → 该哈希。出现两个及以上不同哈希 → fail-closed。出现 `sha256:` 但不满足该格式（如大写十六进制、长度不对）→ fail-closed。
2. 否则，目标片段当前已有且仅有一个 `mask` 效果 → 沿用该效果 `parameters.blobHash`（对应检视器“已添加”时的反转 / 启用切换）。
3. 否则，项目 `blobs` 中 `role == 'mask'` 的 blob 恰好 1 个 → 该 blob 的 `hash`（对应检视器 `_existingMaskBlobHash` 的复用思路，但只在唯一时使用）。
4. 否则（0 个或多个蒙版 blob，且片段没有蒙版、原话没有哈希）→ fail-closed。**不使用**检视器占位 `sha256:aaaa…aaaa`。

不写 `blob` 参数：路由不生成 blob 元数据。若显式哈希在项目中不存在，仍路由，由文档层返回 `REF_NOT_FOUND`，在审批卡内联显示。

**`invert` 与 `enabled`（必须显式回填，防止默认值覆盖）**：编译器在缺省时写 `invert: false`、`enabled: true`。因此：
- 「反转蒙版」「蒙版反转」「invert mask」，且不含「取消」「关闭反转」「不反转」→ `invert: true`。
- 「取消反转」「不反转」「关闭反转」→ `invert: false`。
- 「停用蒙版」「禁用蒙版」「disable mask」→ `enabled: false`。
- 「启用蒙版」「enable mask」→ `enabled: true`。
- 原话没有提到的那一项：片段已有蒙版时写入**当前值**（`parameters.invert`、`enabled != false`）；片段没有蒙版时不写，使用编译器默认值（`invert: false`、`enabled: true`）。
- 「反转」与「取消反转」同时出现，或「启用」与「停用」同时出现 → fail-closed。
- 「关闭蒙版」「打开蒙版」有“停用 / 移除”或“启用 / 添加”的歧义 → fail-closed。

**形状与羽化**：出现「圆形」「矩形」「方形」「线性」「镜面」「椭圆」「星形」「心形」「多边形」，或英文 `circle` / `rectangle` / `linear` / `ellipse` / `star` / `polygon`，或「羽化」「feather」→ fail-closed。这些词不属于五个能力的参数，不能映射为 blob，也不能静默忽略。

**示例**：
- 「添加蒙版」+ 选中无蒙版的视频片段 + 项目恰有 1 个蒙版 blob → `mask.set`，`blobHash` 为该 blob，不写 `invert` / `enabled`。
- 「反转蒙版」+ 选中已有蒙版（当前 `invert: false`、`enabled: false`）→ `invert: true`、`enabled: false`（保留停用状态）。
- 「添加蒙版」+ 项目没有蒙版 blob + 原话无哈希 → `unrecognized`。

### 3.5 `timeline.mask.setTransform`：蒙版变换

**变换词**：「蒙版变换」「蒙版矩阵」「蒙版位置」「蒙版平移」「蒙版缩放」「蒙版旋转」「蒙版大小」，或英文 `mask transform` / `mask matrix`。

1. 去掉时间文本后，原话中的数值按出现顺序读取，必须**恰好 6 个**，依次对应 `[a, b, c, d, e, f]`。少于或多于 6 个 → fail-closed。
2. 任一带 `%` 的数值 → fail-closed（矩阵分量与平移是像素 / 系数，不是百分比）。
3. **重置**：「重置蒙版变换」「恢复蒙版变换」「蒙版变换复位」且没有给出数值 → `transform: [1, 0, 0, 1, 0, 0]`（文档恒等矩阵）。重置词与数值同时出现 → fail-closed。
4. 只说「蒙版位置」「蒙版缩放」「蒙版旋转」并给出部分数值（如「蒙版缩放 120%」「蒙版位置 10 20」）→ fail-closed。把位置 / 缩放 / 旋转合成为 6 元矩阵需要约定旋转方向、缩放中心与当前矩阵的复合顺序，源码没有给出这样的口语约定，不编造。
5. 分量越界、非有限或矩阵不可逆不在路由层改写，仍路由，由文档层返回 `UNSUPPORTED_EDIT_TECHNIQUE`；片段没有蒙版 → 文档层 `REF_NOT_FOUND`。

### 3.6 蒙版变换关键帧

**路径判定**：含「关键帧 / keyframe」且含蒙版词。

**矩阵（仅添加）**：与 §3.5 相同，必须显式给出恰好 6 个数值，或使用重置词写入恒等矩阵。没有矩阵或分量不全 → fail-closed。

**时间（沿用 AG8 口径）**：
1. 用 `_ag8ScanTimes` 扫描帧 / 毫秒 / 秒。
2. 有显式时间：必须带「片段内 / 局部 / local」标记，且恰好一个时间；否则 fail-closed。
3. 没有显式时间：`playhead` 必须非空，且落在目标片段 `timelineRange` 内（含末端），`localTime = playhead − start`；否则 fail-closed。
4. 不在帧网格的时间原样传入，由文档层返回 `KEYFRAME_NOT_ON_FRAME`。
5. 时间数值先被 `_ag8ScanTimes` 去掉，不计入 6 个矩阵分量。

**删除**：不需要矩阵；原话带了矩阵数值时忽略。

**插值（仅添加）**：
- 「保持」「阶跃」「hold」→ `interpolation: 'hold'`。
- 「线性」「linear」或不写 → 不写 `interpolation`，使用编译器默认 `linear`。注意：「线性」在这里是插值词，不是线性蒙版形状；但若同时出现形状词表中的其他形状词仍按 §3.4 fail-closed。
- 「缓动」「缓入」「缓出」「ease」「easing」，或保持与线性同时出现 → fail-closed。

### 3.7 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步。`mask.set` 的 `args` 含 `clipId`、`blobHash`，以及按 §3.4 确定的 `invert` / `enabled`；`mask.remove` 只含 `clipId`；`mask.setTransform` 含 `clipId` 与 6 元 `transform`；关键帧含 `clipId`、`localTime`（`{n, d}`），添加时另含 `transform` 与原话明确给出的 `interpolation: 'hold'`。
- 审批卡沿用既有内联 Diff 展示步骤与参数，用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 恢复原蒙版（含其变换与关键帧）或恢复刚删掉的关键帧；Redo 重做。
- 文档层拒绝时，文档不变，错误码（如 `REF_NOT_FOUND`、`RESOURCE_ROLE_MISMATCH`、`CLIP_NOT_FOUND`、`FIELD_LOCKED`、`UNSUPPORTED_EDIT_TECHNIQUE`、`KEYFRAME_OUT_OF_RANGE`、`KEYFRAME_NOT_ON_FRAME`）内联显示。
- 文档层无变化（如移除本就没有的蒙版、删除该时间不存在的关键帧）时，文档保持不变，不伪造成功差异。
- fail-closed 时返回 `timeline.intent.unrecognized`，经路由器得到结构化 `CAPABILITY_UNKNOWN`，内联显示，不弹窗。

### 3.8 多端说明

AG12 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过，也不宣称蒙版图在任何一端被渲染。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内、N1（AG11）之后、K1（AG8）之前新增 O1 分支，以及文件末尾的私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG11 既有分支。可调用同文件既有的 `ag6Step`、`_ag8ScanTimes`、`_ag8Has`、`_ag8Numbers`、`_rootSequenceFrameRate`，不修改它们。
2. `packages/studio_editor_ui/test/agent_mask_routing_ag12_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag12-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- C18：`/workspace/studio-caption-c18-20261225` @ `6af6c28e`，已提交 `docs/plans/2026-12-25-slice-c18-caption-bilingual-sidecar-audit-polish.md`；工作区另有未提交的 `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart` 与未跟踪的 `packages/studio_editor_ui/test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`。
- M24：`/workspace/studio-art-m24-project-inspector-dark-touch-20261225` @ `24ea792e`，改动 `docs/plans/2026-12-25-slice-m24-project-inspector-dark-touch.md`、`packages/studio_editor_ui/lib/project_inspector.dart`、`packages/studio_editor_ui/test/project_inspector_m24_20261225_test.dart`。

以上均不涉及 `agent_approval_diff_card.dart` 与 AG12 的测试、规划文件，与 AG12 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`（第 11 行），不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG11 的做法，用 `dart:io` 读取库源码做静态守卫。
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

- **T1 设置蒙版**：「添加蒙版」+ 恰好选中 1 个无蒙版视频片段 + 项目恰有 1 个 `role: 'mask'` blob → `timeline.mask.set`，`blobHash` 为该 blob，不写 `blob`；「添加蒙版 sha256:<64 位小写十六进制>」→ 使用该哈希；「反转蒙版」+ 已有蒙版 → `invert: true`，`blobHash` 沿用当前蒙版，`enabled` 回填当前值；「停用蒙版」→ `enabled: false`，`invert` 回填当前值；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 移除蒙版**：「删除蒙版」「删掉蒙版」「移除蒙版」「去掉蒙版」「delete mask」「remove mask」→ `timeline.mask.remove`，`args` 只含 `clipId`，**不落入** `timeline.clip.delete`；对没有蒙版的片段 apply 后文档不变。
- **T3 蒙版变换**：「蒙版变换 1 0 0 1 10 -5」→ `timeline.mask.setTransform`，`transform: [1, 0, 0, 1, 10, -5]`；「重置蒙版变换」→ `[1, 0, 0, 1, 0, 0]`；「蒙版变换 1 0 0 1 10」→ `unrecognized`；「蒙版缩放 120%」→ `unrecognized`；「蒙版位置 10 20」→ `unrecognized`。
- **T4 蒙版变换关键帧**：「在播放头添加蒙版变换关键帧 1 0 0 1 10 0」→ `timeline.mask.setTransformKeyframe`，`localTime` 为播放头减片段起点，不写 `interpolation`；「保持 片段内 2 秒 蒙版变换关键帧 …6 个数…」→ `interpolation: 'hold'`；「删除蒙版变换关键帧」「删除蒙版缩放关键帧」+ 可确定时间 → `timeline.mask.removeTransformKeyframe`，不落入 K1 或 `clip.delete`；「缓动 蒙版变换关键帧 …」→ `unrecognized`；显式时间不带「片段内 / 局部 / local」→ `unrecognized`；`playhead == null` 且无显式时间 → `unrecognized`。
- **T5 目标与资源 fail-closed**：「添加蒙版」未选中、选中 2 个、选中音频片段 → `unrecognized`；「添加蒙版」+ 片段无蒙版 + 项目 0 个或多个蒙版 blob + 无哈希 → `unrecognized`，不使用占位哈希；两个不同哈希 → `unrecognized`；「sha256:AAAA…」大写 → `unrecognized`。
- **T6 歧义与冲突 fail-closed**：「圆形蒙版」「矩形蒙版」「线性蒙版」「蒙版羽化 0.2」→ `unrecognized`；「关闭蒙版」「打开蒙版」→ `unrecognized`；「删除蒙版变换」→ `unrecognized`，不落入 `clip.delete`；「蒙版裁剪左边 10%」→ 仍 `unrecognized`（N1 既有断言）；「反转并取消反转蒙版」→ `unrecognized`。
- **T7 审批 Diff 预览与文档层拒绝**：「添加蒙版」的 dryRun 计划为单步，审批卡内联展示该步骤，不弹窗；apply 计划沿用 dryRun 的 `planId`；显式哈希不在项目中且未提供 blob → 文档层 `REF_NOT_FOUND`，文档不变；「蒙版变换 1 0 0 0 0 0」（不可逆）→ `UNSUPPORTED_EDIT_TECHNIQUE`，文档不变；对没有蒙版的片段「蒙版变换 1 0 0 1 5 5」→ `REF_NOT_FOUND`；锁定片段 → `FIELD_LOCKED`；关键帧时间不在帧网格 → `KEYFRAME_NOT_ON_FRAME`；删除该时间不存在的关键帧 → 文档不变。
- **T8 既有意图零回退**：「删除」仍 → `clip.delete`；「添加标记 蒙版」仍 → `marker.set`；「添加字幕：删除蒙版」仍 → `caption.set`；「在播放头添加不透明度关键帧 20%」仍 → `keyframe.setOpacity`；「在播放头添加水平缩放关键帧 120%」仍 → `keyframe.setTransform`；「画面裁剪左边 10%」仍 → `effect.setCrop`；「在播放头添加裁剪左边关键帧 10%」仍 → `keyframe.setRasterEffect`；「裁剪关键帧 10%」仍 → `unrecognized`；「缩放 120%」仍 → `clip.setTransform`；「添加光圈擦除转场 1 秒」仍 → `setIrisWipe`；「裁掉开头到播放头」保持第 4 步既有结果。
- **T9 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart`；串行回归 AG11、AG10、AG9、AG8、AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿（基线合计 111 条）。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_mask_routing_ag12_20261225_test.dart
flutter test --no-pub --concurrency=1 test/agent_mask_routing_ag12_20261225_test.dart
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

| 同伴 | 结论 | 说明 |
| --- | --- | --- |
| 字幕导出 | 通过 ✅（2026-12-25） | 只读核对 `4e437206`：纯规划 1 文件 `+322`，零 `.dart` 改动；组 A/B 双总清单完整保留，支持齐 4/4 后按纯 RED → GREEN 开工。 |
| 音频 | 通过 ✅（2026-12-25） | 规划 R1 `4e437206` 只读审查通过，零触碰音频 / I-023 / V-024 / Limiter / `syncLock`。 |
| 跨端 | 通过 ✅（2026-12-25） | 只读核对 `4e437206`：O1 位于 N1 之后、K1 之前；形状 / 羽化、部分矩阵、开闭歧义与缺 blob 均 Fail-Closed；零触碰跨端协议与直接 RTC 策略。 |
| 美术设计 | 通过 ✅（2026-12-25） | 只读核对 `4e437206`：剪映「先选中片段再加蒙版」与内联审批卡、零弹窗对齐；严格 3 文件 100% Web-safe。 |

### 7.3 纯 RED → GREEN 证据（云端 Linux 口径）

- **纯 RED**：只新增 `packages/studio_editor_ui/test/agent_mask_routing_ag12_20261225_test.dart`，`lib/agent_approval_diff_card.dart` 相对 `f1cf8789` 未改动。`flutter pub get --offline` 曾改写 `apps/studio_demo/analysis_options.yaml`，已用 `git checkout --` 还原。串行 `flutter test --no-pub --concurrency=1 test/agent_mask_routing_ag12_20261225_test.dart` → **`PURE_RED_EXIT_CODE=1`**，**`+2 -9: Some tests failed.`**。失败原因均为路由尚未接入：T1「添加蒙版」/「反转蒙版」期望 `timeline.mask.set`，实际 `timeline.intent.unrecognized`；T2「删除蒙版」等期望 `timeline.mask.remove`，实际 `timeline.clip.delete`；T3 期望 `timeline.mask.setTransform`，实际 `unrecognized`；T4 期望 `timeline.mask.setTransformKeyframe`，实际 `unrecognized`；T5 选中音频片段的「删除蒙版」期望 `unrecognized`，实际 `timeline.clip.delete`；T6「删除蒙版变换」期望 `unrecognized`，实际 `timeline.clip.delete`；T7 审批卡与文档层拒绝用例期望 `timeline.mask.set`，实际 `unrecognized`。T8 既有意图与 T9 静态守卫在 RED 阶段已通过（`+2`）。
- **测试夹具说明**：未引用的 `role: 'mask'` blob 会被准入拒绝（`PROXY_RESOURCE_UNREFERENCED`），因此测试通过 `timeline.mask.set` 携带 blob 元数据把蒙版挂到其他片段（如 `clip-v2` / `clip-pip1`）上，使项目中的蒙版 blob 处于被引用状态；路由本身仍不写 `blob` 参数，也不使用检视器占位哈希。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_mask_routing_ag12_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1 test/agent_*_test.dart` → **`+122: All tests passed!`**（AG12 11 + 既有 AG1–AG11 / M1 / M2 共 111，零回归）。逐文件：AG12 `11/11`、AG11 `10/10`、AG10 `10/10`、AG9 `10/10`、AG8 `9/9`、AG7 `9/9`、AG6 `8/8`、AG5 `18/18`、AG4 `6/6`、AG3 `6/6`、AG2 `5/5`、AG1 `5/5`、M1 `9/9`、M2 `6/6`。
- **红线**：库文件过滤注释后 `dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material.dart|showDialog|AlertDialog|showModalBottomSheet|Color(0x|DateTime.now|Timer.` 命中 **0**；import 仍为原 7 条；`git diff -U0 f1cf8789 -- packages/studio_editor_ui/lib/agent_approval_diff_card.dart` 删除行 **0**。O1 插在 N1（AG11）之后、`// K1 (AG8)` 之前，辅助函数追加在文件末尾。
- **实现备注**：§3.2 第 4 条「含删除动词且含变换词 → fail-closed」在文字顺序上位于第 3 条之后，按 T6「删除蒙版变换」→ `unrecognized` 的要求，实现为在静态删除判定之前先拦截「删除动词 + 变换词」。

### 7.2 修订记录

- **R1（2026-12-25）**：初版。基于主线 `f1cf8789`（已含 AG11 合并）实码核对五个蒙版能力的参数、默认值、矩阵语义、blob 准入、关键帧时间与帧网格规则、无变化返回与错误码；确认五个能力没有形状字段，`MaskShape` 属动效矢量蒙版；核对 AG11 之后的路由顺序，确认「删除蒙版」当前会落入 `timeline.clip.delete`、蒙版关键帧当前在 K1 内 fail-closed；复核 80 个已注册能力中 AG11 之后未接入对话框的 27 个；比较只接移除、新增弹窗、静默占位 blob 等方案后选用方案 A 的 5 个能力，AG12 之后剩余 22 个；定义 O1 插入位置（N1 之后、K1 之前）及理由、触发词、操作分类、目标片段、`blobHash` 确定性来源、`invert` / `enabled` 显式回填、矩阵与关键帧解析、标记例外、审批与 Undo/Redo、零文件冲突核对、红线与 T1–T9。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。
- **R2（2026-12-25）**：规划 R1 `4e437206` 获字幕导出、音频、美术设计、跨端 4/4 通过后，按纯 RED → GREEN 实现 O1（AG12）与文件末尾私有辅助函数，新增 `test/agent_mask_routing_ag12_20261225_test.dart`（T1–T9，11 条）。纯 RED `PURE_RED_EXIT_CODE=1`（`+2 -9`）；GREEN analyze `No issues found!`，串行 `test/agent_*_test.dart` `+122` 全绿。AG12 之后仍有 22 个未接入能力，第一组第 2 项不标完成。

> 诚实边界：本规划只定义云端 Linux 下的静态检查与 Widget 测试口径，不代表物理真机、六端、PEC 整体预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。AG12 之后 Agent 时间线路由仍有 22 个未接入的已注册能力，第一组第 2 项不标完成。
