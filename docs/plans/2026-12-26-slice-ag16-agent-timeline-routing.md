# Slice AG16 规划 R3（编码完成）：Agent 设置字幕样式（`timeline.caption.setStyle`）的自然语言路由

> **状态**：编码 R3（规划 R2 已获 `Studio开发` 4/4 同伴审查通过：`跨端`、`美术设计`、`音频`、`字幕导出`），已按纯 RED → GREEN 完成 `timeline.caption.setStyle` 路由编码与串行回归，待 4/4 代码复测。AG16 之后仍有 14 个未接入 Agent 对话框的已注册能力，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `e0e863fa`（C22 合并 `e0e863fa`，M30 合并 `ae9b6665`，AG15 合并 `3ef372bb` / 代码 `92a1ab25`）。派发时主线为 `ae9b6665`，随后 C22 合入；C22 只改 `caption_qa_autofix_panel.dart`、其测试与 C22 规划，不触碰本切片文件。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag16-agent-routing-20261226` / `jiujiu/ag16-agent-timeline-routing-20261226` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交，`brainstorming` / `writing-plans`）→ ② 提交 `Studio开发` 4/4 同伴审查（`requesting-code-review` / `receiving-code-review`）→ ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归（`using-git-worktrees`、`test-driven-development`、`verification-before-completion`），再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG16 的设置字幕样式是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除、AG12 蒙版设置/移除/蒙版变换与蒙版变换关键帧的添加与删除、AG13 新建复合片段与复合片段子序列版本升级、AG14 移除曲线变速/移除序列 LUT/效果开关、AG15 移除字幕样式/设置与清除字幕动效均已合入主线（AG15 随 `3ef372bb` 合入）。**本切片 AG16 继续这一项**：为目标字幕设置封闭预设、字号、文字颜色、描边、底色、加粗、已注册字体、对齐与位置（样式启用 / 停用开关本切片暂不接管，留后续切片同步更新 AG15 T2，非冻结）。AG15 之后仍有 **15** 个未接入 Agent 对话框的已注册能力；AG16 覆盖其中 1 个，完成后剩余 **14** 个（见 §1.5），第 2 项仍未完成。
3. 跨端工程互通与归档：保留。X23 合并 `7a22b589`、X24 合并 `46e88c85` 已合入；X25 代码 `c287ae86` 在途；X26 规划 R1 `1d71fb8c` 在途。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。字幕样式路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称字幕样式在预览与导出中呈现一致。
7. 美术设计与商业化 UI 工作台：保留。M29 合并 `bd425aa5`、M30 合并 `ae9b6665` 已合入；M31 代码 `8f75cc69` 在途；M32 规划 R1 `ef53394c` 在途。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。C21 合并 `0e94451d`、C22 合并 `e0e863fa` 已合入；C23 规划 R1 `2ddbb244` 在途。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG16 完成后，第 2 项仍有 14 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 现状核对（基线 `e0e863fa`，只读）

### 1.1 能力参数

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart` 第 6 节「Captions — U3 Style + Motion + Explicit Source Crop」。

| 能力 | 标题 | 必填参数 | 可选参数 | 编译结果 | `supportStatus` |
| --- | --- | --- | --- | --- | --- |
| `timeline.caption.setStyle` | 设置字幕样式 | `captionId`（id）、`parameters`（开放对象，`properties: {}`，`additionalProperties: true`） | `enabled`（boolean） | `SetCaptionStyle(captionId, parameters: _readObjectMap(ctx.args['parameters']), enabled: ctx.args['enabled'] as bool? ?? true)` | `routed`，`reversibleEdit` |

同节的 `timeline.caption.removeStyle` 与 `timeline.caption.setMotion` 已由 AG15 接入；`timeline.caption.explicitSourceCrop`（`requiresApproval`）保持源字幕裁切既有关闭口径，本切片不接入。

### 1.2 文档层准入边界（先核对 `local_admission.dart` 与 `caption_style_edit.dart` 再写规划）

**共同前置**：`edit_algebra.dart` 的 `applyEdit` 在执行任何操作前先对 **before** 文档调用 `requireLocalEditingWritable(before)`。因此：
- `local_admission.dart` 对每条字幕调用 `CaptionCue.fromProjectJson`；`packages/studio_document/lib/caption.dart` 中该函数在 `styleEffectId != null`、`speakerId != null` 或 `words` 非空时抛 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`。只要工程里**任一**字幕带这些字段，`setStyle` 会在进入操作前失败。
- 字幕的 `trackId` 不属于唯一字幕轨时抛 `CAPTION_TRACK_MISMATCH`；多于 1 条字幕轨抛 `FEATURE_NOT_IMPLEMENTED`。
- `hasOnlyAdmittedCaptionMotionExtension`（`caption_motion.dart`）只准入 `studio.caption_motion.v2` 与 `studio.caption_style.v1` 两个扩展键；样式扩展要求 `schema == 'studio.caption_style.v1'`、`byCaptionId` 为对象，且每条 `enabled` 为 bool、`parameters` 为对象，否则 `FEATURE_NOT_IMPLEMENTED`。**文档层不校验 `parameters` 内部的字段名、类型或取值范围**（`TextParams` 模式只约束 `textStyle` 效果，不约束该扩展）。因此字段合法性由路由层按封闭表保证（§3.4）。

**`SetCaptionStyle`**（`packages/studio_document/lib/caption_style_edit.dart`）：
1. `_requireEditableCaptionForStyle`：`captionId` 不存在 → `REF_NOT_FOUND`（`/captions`）；该字幕所属字幕轨 `kind == 'caption'` 且 `locked == true` → `FIELD_LOCKED`。
2. `parameters['fontRef'] != null` 时，在 `d['fontRefs']` 中查找 `id == fontRef`；找不到 → `REF_NOT_FOUND`（`/effects/parameters/fontRef`）。`fontRef` 为 null 时不检查。
3. 写入 `extensions['studio.caption_style.v1'] = {schema: 'studio.caption_style.v1', byCaptionId: {...}}`，该字幕条目为 `{'enabled': op.enabled, 'parameters': op.parameters}`。
4. **整体替换**：新条目直接覆盖旧条目，不与旧 `parameters` 合并。局部修改（只改字号等）必须由路由读出旧 `parameters` 并合并（§3.5）。
5. 旧条目与新条目 `contentHash` 相同 → 返回原文档（无操作，成功）。
6. 写入后再次 `requireLocalEditingWritable(result)`，并递增各序列 `version`。
7. 不修改字幕本身的 `styleEffectId`（保持 null），不触碰字幕文本、`manualFields`，零烧录。U3 测试 `u3_missing_operations_and_exhaustiveness_20261224_test.dart` 断言写入后 `styleEffectId` 仍为 null，并覆盖无操作、缺失 `fontRef` → `REF_NOT_FOUND`、锁定字幕轨 → `FIELD_LOCKED`。

**结论**：目标字幕存在、字幕轨未锁定、`fontRef` 已注册、工程通过本地准入时，`setStyle` 可成功应用；结果与现值相同时为成功的无操作。路由不预先吞掉 `FIELD_LOCKED`，由 dryRun 内联显示。工程本身未通过准入时，文档层错误原样内联显示。

### 1.3 样式字段的两套词汇

- **C1 检查器词汇**（`packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`，产品「文本 → 样式」面板读写）：`presetId`、`fontSize`（整数，面板范围 16–120，默认 44）、`textColor`（`#RRGGBB`）、`outlineColor`（`#RRGGBB`）、`outlineWidth`（面板按钮 0 无描边 / 2 细描边 / 4 粗描边；预设中也有 1、3）、`backgroundColor`、`backgroundOpacity`（开 0.72 / 关 0.0）、`bold`（bool）、`fontRef`。面板局部修改会保留 `enabled` 现值；应用预设时 `enabled: true` 并保留旧 `fontRef`。
- **U3 文档测试词汇**（`_validTextStyleParams`，与 `project_schema.dart` 的 `TextParams` 一致）：`fontRef`、`fontSizePx`（6–1024）、`fillRGBA`（4 个 0–1 数）、`strokePx`（0–32）、`shadow`、`lineHeight`、`letterSpacing`、`alignment`（`left` / `center` / `right` / `justify`）、`layoutRect`（4 个数）。
- 两套词汇都只是扩展里的元数据；C1 面板只读取 C1 词汇。AG16 以 **C1 词汇**写入字号、颜色、描边、底色、加粗与字体，使产品面板能显示结果；对齐与位置使用 `TextParams` 的 `alignment` 与 `layoutRect` 键名。若目标字幕现有 `parameters` 含 `fontSizePx`、`fillRGBA` 或 `strokePx` 而原话要改字号、颜色或描边，写入 C1 键会造成两套值并存，路由 fail-closed（§3.4）。

### 1.4 既有分支对样式说法的处理

- R1（AG15）位于 AG7 H6 之后、1. Caption 之前。含字幕词且含「样式」/`style`、但不含移除词的原话（「设置字幕样式」「停用字幕样式」），AG15 直接返回 `timeline.intent.unrecognized`，AG15 T2 用单字幕工程断言这两句为 unrecognized。在严格 3 文件边界下不改 AG15 测试，因此 AG16 保持 AG15 T2 断言成立：「设置字幕样式」未给出任何预设或字段时仍 fail-closed 返回 unrecognized；样式启用 / 停用开关（「停用字幕样式」等）本切片暂不接管、仍返回 unrecognized（留后续切片同步更新 AG15 T2，非冻结）。具体约束见 §3.2、§5 T7 与 §6。
- 含字幕词但不含「样式」的字段说法（「字幕字号 48」「字幕颜色改成黄色」）不被 AG15 接管，落入 1. Caption，被当成**新增一条字幕**。
- 产品入口通常不把字幕 id 传入 `selectedClipIds`（AG15 §1.4）。AG16 沿用 AG15 的目标定位：原话点名 id → 原始 `selectedClipIds` 中的字幕 id → 工程恰好 1 条字幕。

### 1.5 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力。基线 `e0e863fa` 的 `agent_approval_diff_card.dart` 以字符串字面量未引用其中 **14** 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG15 的口径属于豁免，仍计入未接入。因此 **AG15 之后未接入 14 + 1 = 15 个**，与 AG15 记录一致。

**AG15 之后仍剩余（15）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（2）：`timeline.effect.setSpeedCurve`、`timeline.effect.setFileLut`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（2）：`timeline.caption.setStyle`、`timeline.caption.explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（1）：`timeline.nest.commitWriteback`。

**AG16 覆盖项（1）**：`timeline.caption.setStyle`。

**AG16 之后仍剩余（14）**：15 − 1 = 14。`explicitSourceCrop` 保持既有关闭口径；豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. `timeline.caption.setStyle`，在 AG7 H6 之后、R1（AG15）之前新增 S1 分支** | 1 | **选用**。剪映「文本 → 样式」是字幕编辑最高频的面板之一；C1 已有封闭预设与字段词汇；文档层可成功应用且 1 步可撤销。放在 R1（AG15）之前，才能接管 AG15 目前 fail-closed 的样式设置说法，并把字段说法从 1. Caption 的新增字幕中拦下。零新增 import，100% Web-safe，严格 3 文件。 |
| B. `timeline.clip.paste` | 1 | 暂缓，不是冻结。必填 `payload` 是完整 `ClipboardPayload`（`projectId`、`origin`、`clipIds`、`tracks`、`clips`、`effects`、`linkGroups`、`selectionGroups`、`transitions`、`hash`）；`agent_approval_diff_card.dart` 没有会话剪贴板，也没有接入复制能力，无法从原话确定性得到载荷。 |
| C. 把 S1 放在 R1（AG15）之后 | 1 | 不选。「设置字幕样式」等含「样式」的说法已被 AG15 返回 unrecognized，放在其后永远不会执行。 |
| D. 只读查询 3 个 | 3 | 暂缓。查询是 `readOnly`，不产生可撤销编辑，审批卡展示方式需单独设计。 |
| E. 音频 `setBusRoutes` / `appendAsset`、`nest.commitWriteback`、`setSpeedCurve`、`setFileLut`、`explicitSourceCrop`、豁免 4 项 | 其余 | 不选。理由同 AG14 / AG15 §2：缺少完整母线拓扑、素材载荷、进入路径，或需要控制点 / `.cube` 文本；源字幕裁切保持既有关闭口径；豁免项保持豁免。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先选中字幕条，再在「文本 → 样式」里选预设、调字号、改颜色、描边、底色、加粗、字体、对齐与位置，或开关样式。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示；**零弹窗**。目标不明确、字段值不在封闭表或范围内、多个互斥值同时出现、或批量「全部字幕」时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜字幕、不编造样式值。字幕样式只写入 `extensions['studio.caption_style.v1']`，**零烧录**进 MP4 或预览，字幕交付仍只走外挂 sidecar。

### 3.1 插入位置与优先级（精确）

新增 **S1 字幕样式设置分支**，插入在 **AG7 H6 画布背景色之后、R1（AG15）之前**，即 `// R1 (AG15). Caption style removal` 注释之前。

- **必须在 R1（AG15）之前**：AG15 对含「样式」且不含移除词的原话直接返回 unrecognized（§1.4）。
- **必须在 1. Caption 之前**：字段说法否则会被当成新增字幕。
- **在 G0 之后**：含「字幕轨」的轨道操作已由 G0 处理；S1 对含「字幕轨」的原话返回 `null`。
- **在 H6 之后**：H6 对含字幕词的原话本就不接管。
- S1 对移除样式的说法返回 `null`，交给 AG15 的 `timeline.caption.removeStyle`；对动效说法返回 `null`，交给 AG15 的 `setMotion`。
- 顺序为：G0 < H6 < **S1（AG16）** < R1（AG15） < 1. Caption < N1（AG11） < O1（AG12） < P1（AG13） < Q1（AG14） < K1（AG8）。
- 不改 AG1–AG15 任何既有分支的条件、参数与顺序。

### 3.2 触发词与操作分类

S1 先判断是否接管，任一条件不满足即返回 `null`，继续后续分支：
1. 含字幕词「字幕」或 `\bcaptions?\b` / `\bsubtitles?\b`（不区分大小写）。
2. 不含「字幕轨」。
3. 不含「标记 / marker」。

接管候选再按内容分类：
- 样式词：「样式」或 `style`。
- 字段词：「字号」「字体」「颜色」「描边」「底色」「背景」「加粗」「粗体」「对齐」「位置」，或 `font size` / `font` / `color` / `colour` / `outline` / `stroke` / `bold` / `align` / `position`；或 §3.4 预设标签。
- 动效词：沿用 AG15 的动效词与预设词（「动效」「动画」「入场」「出场」「退场」「循环」，`motion` / `animation`，以及 AG15 预设表）。
- 移除词：沿用 AG15（「删除」「删掉」「移除」「去掉」「清除」「恢复默认」「重置」，`remove` / `delete` / `clear` / `reset`）。

分类顺序：
1. 不含样式词也不含字段词 → 返回 `null`（动效、新增字幕、删除字幕等保持既有路径）。
2. 含移除词 → 返回 `null`，交给 AG15（「移除字幕样式」「清除字幕样式」仍为 `removeStyle`）。
3. 样式词或字段词与动效词同时出现（如「字幕样式渐显入场」）→ fail-closed。
4. 含「全部」「所有」「all」→ fail-closed（批量应用属于 C10 面板能力，本切片只做单条字幕）。
5. 只有样式词、没有任何预设或字段（「设置字幕样式」「字幕样式」「set caption style」）→ fail-closed，不猜预设。这样 AG15 T2 对「设置字幕样式」的 unrecognized 断言保持成立。
6. 其余 → 定位目标字幕（§3.3），解析字段（§3.4），生成 `setStyle` 步骤（§3.5）。

**「停用字幕样式」与 AG15 T2 的冲突**：AG15 T2 在单字幕工程上断言「停用字幕样式」为 unrecognized。AG16 若接入停用，该断言会失败，而 AG16 的 3 文件边界不允许修改 AG15 测试。处理：**AG16 不接管「停用 / 禁用 / 启用样式」的开关说法**，S1 对含「停用」「禁用」「启用」且不含其他字段的原话返回 `null`，保持 AG15 现状（unrecognized）。样式开关留给后续切片，届时同步更新 AG15 T2 断言；这不是冻结。`enabled` 在 AG16 中的规则：应用预设时为 `true`（对齐 C1 应用预设）；局部修改时保留旧条目的 `enabled`，没有旧条目时为 `true`。

**不得被抢占的说法**：
- 「移除字幕样式」「清除字幕样式」「去掉字幕样式」 → 仍由 AG15 路由 `removeStyle`。
- 「字幕渐显入场」「清除字幕动效」 → 仍由 AG15 路由 `setMotion`。
- 「添加字幕：…」「删除字幕」 → 仍为 `timeline.caption.set`。
- 「锁定字幕轨」等 → 仍由 G0 处理。
- 「添加标记 字幕样式」 → 含「标记」，S1 返回 `null`。
- 不含字幕词的「字号」「颜色」 → S1 返回 `null`。
- 「背景颜色 #fff」 → 不含字幕词，仍由 H6 处理。

### 3.3 目标字幕定位（选中字幕优先 / 唯一字幕）

与 AG15 `_ag15ResolveCaptionId` 相同，按顺序：
1. 原话中出现与 `json['captions']` 中某条 `id` 完全相同的标识（按非标识字符边界匹配）：恰好命中 1 个 → 该字幕；命中多个 → fail-closed。
2. 否则，原始 `selectedClipIds` 中属于 `json['captions']` 的 id 去重后：恰好 1 个 → 该字幕；多于 1 个 → fail-closed。
3. 否则，`json['captions']` 恰好 1 条 → 该字幕。
4. 否则 → fail-closed。
5. 不使用播放头猜测多条字幕中的目标。

目标字幕的字幕轨锁定不在路由层预先判断，由文档层以 `FIELD_LOCKED` 内联返回。

### 3.4 封闭预设与字段映射

一句话可以同时给出多个字段，按下列规则逐项解析后合并；任一项无法唯一解析 → 整句 fail-closed。

| 字段 | 说法 | 写入 |
| --- | --- | --- |
| 预设 | 干净白字 / clean white；黑底白字 / black box；黑描边黄字 / yellow outline；粗体强调 / bold emphasis | 以 C1 对应预设的 `parameters` 为底（`clean_white`：`fontSize 44`、`textColor '#FFFFFF'`、`outlineColor '#000000'`、`outlineWidth 2`、`backgroundOpacity 0.0`、`bold false`；`black_box`：`fontSize 44`、`textColor '#FFFFFF'`、`outlineColor '#000000'`、`outlineWidth 1`、`backgroundColor '#000000'`、`backgroundOpacity 0.72`、`bold false`；`yellow_outline`：`fontSize 48`、`textColor '#FFE047'`、`outlineColor '#000000'`、`outlineWidth 3`、`backgroundOpacity 0.0`、`bold true`；`bold_emphasis`：`fontSize 52`、`textColor '#FFFFFF'`、`outlineColor '#111827'`、`outlineWidth 3`、`backgroundColor '#1E293B'`、`backgroundOpacity 0.55`、`bold true`），并保留旧 `fontRef`（对齐 C1 `_applyPreset`）。出现两个预设 → fail-closed。 |
| 字号 | 「字号」后的整数，可带 `px`；「字号加大 / 字号减小」按 C1 步长 2 | 写 `fontSize`。结果须在 C1 范围 16–120 内，否则 fail-closed。加大 / 减小以旧 `fontSize` 为底，没有旧值时以 44 为底，并夹在 16–120 内（对齐 C1 `clamp`）。非整数 → fail-closed。 |
| 文字颜色 | 「颜色」「文字颜色」「字体颜色」后接颜色名或 `#RGB` / `#RRGGBB` | 写 `textColor`，统一为大写 `#RRGGBB`。颜色名封闭表：白 `#FFFFFF`、黑 `#000000`、黄 `#FFE047`（C1 `yellow_outline`）、红 `#FF0000`、绿 `#00FF00`、蓝 `#0000FF`。表外颜色名 → fail-closed。 |
| 描边 | 无描边 → 0；细描边 → 2；粗描边 → 4；「描边」后接整数 | 写 `outlineWidth`；整数须在 0–32 内（对齐 `TextParams.strokePx` 上限）。结果 > 0 且没有 `outlineColor` 时补 `#000000`（对齐 C1 `_setOutlineWidth`）。「描边颜色」后接颜色 → 写 `outlineColor`。 |
| 底色 | 开启底色 / 加底色 / 黑底 → 开；关闭底色 / 去掉底色 → 开关键为字段修改，不是移除样式 | 开：`backgroundOpacity 0.72`，没有 `backgroundColor` 时补 `#000000`（对齐 C1 `_toggleBackground`）；关：`backgroundOpacity 0.0`。「去掉底色」含「去掉」，会被第 2 条当成移除词交给 AG15；因此 S1 在判断移除词前，先把「去掉底色」「去掉描边」视为字段修改。 |
| 加粗 | 加粗 / 粗体 → `bold true`；取消加粗 / 不加粗 → `bold false` | 写 `bold`。预设标签「粗体强调」优先按预设识别，不当成加粗。 |
| 字体 | 「字体」后点名 `json['fontRefs']` 中某个 `id` 或 `family` | 恰好匹配 1 个 → 写 `fontRef` 为该 `id`；无匹配或多匹配 → fail-closed。「默认字体」→ 删除 `fontRef` 键（对齐 C1 `_selectFontRef(null)`）。 |
| 对齐 | 左对齐 / 居中对齐 / 右对齐 / 两端对齐 | 写 `alignment` 为 `left` / `center` / `right` / `justify`（`TextParams.alignment` 枚举）。 |
| 位置 | 顶部 / 居中位置 / 底部 | 写 `layoutRect`：以旧 `layoutRect`（4 个数）为底保留 x、w、h；没有旧值时用 U3 夹具 `[0.1, 0.8, 0.8, 0.15]`。顶部 y = 0.05，居中 y = (1 − h) / 2，底部 y = 1 − h − 0.05。这些 y 值是 AG16 的路由默认，不是文档层默认。 |

**两套词汇保护**：目标字幕现有 `parameters` 含 `fontSizePx` 而原话改字号，含 `fillRGBA` 而原话改文字颜色，或含 `strokePx` 而原话改描边宽度 → fail-closed，避免 C1 键与 U3 键并存且互相矛盾。

**诚实说明**：`alignment` 与 `layoutRect` 目前不被 C1 面板读取；它们作为样式元数据保存，不宣称预览或导出中的字幕位置会随之改变。

### 3.5 合并与步骤

1. 读取 `readProjectCaptionStyle(json, captionId)`（已导入的 `studio_document` 提供，零新增 import）。
2. 底：有预设 → 预设参数（保留旧 `fontRef`）；否则旧条目 `parameters` 的浅拷贝；否则 `clean_white` 参数（对齐 C1 局部修改在无样式时以首个预设为底）。
3. 在底上依次应用 §3.4 解析出的字段。
4. `enabled`：有预设 → `true`；否则旧条目 `enabled` 为 bool 时保留；否则 `true`。
5. 计划步骤：`step('s1-caption-set-style', 'timeline.caption.setStyle', {'captionId': captionId, 'parameters': parameters, 'enabled': enabled})`。

### 3.6 审批、Undo/Redo 与失败

- 走既有内联 Diff 审批卡，确认后 apply，1 步 Undo 恢复，Redo 重做。
- 文档层错误（`REF_NOT_FOUND`、`FIELD_LOCKED`、`CAPTION_RICH_EDIT_NOT_IMPLEMENTED`、`CAPTION_TRACK_MISMATCH`、`FEATURE_NOT_IMPLEMENTED`）原样内联显示，不改写成成功。
- fail-closed 的说法在卡片上显示为无法识别的意图，文档不变；不新增字幕。
- 零弹窗，零 `DateTime.now`，零 `Timer.`。

---

## 4. 严格 3 文件边界

| 文件 | 改动 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 在 AG7 H6 之后、R1（AG15）之前插入 S1 调用，并在文件末尾追加 `_ag16BuildCaptionSetStylePlan` 及辅助函数。零新增 import。不改 AG1–AG15 既有分支。 |
| `packages/studio_editor_ui/test/agent_caption_style_set_routing_ag16_20261226_test.dart` | 新增 T1–T8。 |
| `docs/plans/2026-12-26-slice-ag16-agent-timeline-routing.md` | 本规划；编码后只追加实跑证据。 |

零修改 `packages/studio_document`、`packages/studio_agent`、AG15 测试。与在途 M31（`default_workbench_live_preview.dart`）、M32、C23、X25（`cross_device_peer_drain_strip.dart`）、X26 零文件冲突。不改 `syncLock`、音频 underrun、字幕烧录、跨端协议。

**红线**：`package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、弹窗、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。诚实锁保持原值：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`、`syncLock`、`i023Closed`、`defaultExportUsesLimiter` 等不翻转。

---

## 5. TDD 验收计划（纯 RED → GREEN，T1–T8）

夹具：单视频轨 + 单字幕轨工程，字幕写入顶层 `captions`，字幕 `styleEffectId` 为 null、`words` 为空；样式经 `SetCaptionStyle` 写入。

- **T1 预设**：「字幕样式设为黑底白字」→ `timeline.caption.setStyle`，`parameters` 等于 C1 `black_box`，`enabled == true`；目标已有 `fontRef` 时保留该 `fontRef`。apply 后 `readProjectCaptionStyle` 返回该条目，`styleEffectId` 仍为 null；1 步 Undo 恢复，Redo 重做。
- **T2 字号与合并保留**：「字幕字号 60」→ `fontSize == 60`，旧条目其他字段保留，旧 `enabled == false` 时仍为 false；「字幕字号加大」在旧值 44 时 → 46；「字幕字号 200」「字幕字号 12.5」→ unrecognized。「设置字幕样式」→ unrecognized（AG15 T2 断言保持）。
- **T3 颜色、描边、底色、加粗**：「字幕颜色改成黄色」→ `textColor == '#FFE047'`；「字幕颜色 #f00」→ `#FF0000`；「字幕粗描边」→ `outlineWidth == 4`；「字幕开启底色」→ `backgroundOpacity == 0.72`；「字幕去掉底色」→ `backgroundOpacity == 0.0` 且样式条目仍在；「字幕加粗」→ `bold == true`。「字幕颜色改成紫色」→ unrecognized。
- **T4 字体、对齐、位置与词汇保护**：工程 `fontRefs` 含 `font-1`，「字幕字体 font-1」→ `fontRef == 'font-1'`；「字幕字体 missing」→ unrecognized；「字幕左对齐」→ `alignment == 'left'`；「字幕位置顶部」→ `layoutRect` 的 y 为 0.05。旧参数含 `fontSizePx` 时「字幕字号 60」→ unrecognized。
- **T5 目标定位与 fail-closed**：工程 2 条字幕且无字幕选中，「字幕字号 60」→ unrecognized，字幕条数不变；`selectedClipIds` 含 1 个字幕 id → 目标为该字幕；含 2 个 → unrecognized；原话点名 id → 目标为该 id。「全部字幕字号 60」「字幕样式渐显入场」→ unrecognized。
- **T6 锁定与错误传播**：字幕轨锁定时仍生成 `setStyle` 步骤，dryRun 内联返回 `FIELD_LOCKED`，文档不变。工程中某字幕 `styleEffectId` 非 null 时，文档层 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED` 原样内联显示。
- **T7 不抢既有分支与审批响应**：「移除字幕样式」仍为 `timeline.caption.removeStyle`；「停用字幕样式」仍为 unrecognized；「字幕渐显入场」仍为 `timeline.caption.setMotion`；「添加字幕：你好」仍为 `timeline.caption.set`；「锁定字幕轨」仍由 G0 处理；「添加标记 字幕样式」不被 S1 接管；「背景颜色 #fff」仍由 H6 处理。产品入口把「字幕样式设为黑底白字」送进内联审批卡，确认后应用，零弹窗；`1280x800`、`390x844`、`844x390` 无溢出。
- **T8 静态红线与顺序**：扫描 `lib/agent_approval_diff_card.dart`，断言零禁止 import、零新增 import、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now` / `Timer.`；断言 `// S1 (AG16)` 位于 `// R1 (AG15)` 之前，且 R1（AG15）< 1. Caption < P1 < Q1 < K1。

回归：串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`，既有 Agent 用例（含 AG15 `8/8`）全部保持通过。

纯 RED：只新增测试文件，`lib/` 不改，预期 T1、T2、T3、T4、T7（审批部分）、T8 失败。GREEN 后：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_caption_style_set_routing_ag16_20261226_test.dart` 无问题，AG16 `8/8`。

---

## 6. 诚实边界

仅云端 Linux 静态检查与串行 Flutter Widget 单测口径。不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。字幕样式只写入独立扩展元数据，零烧录；`alignment` 与 `layoutRect` 当前不被 C1 面板读取。产品入口当前通常不把字幕 id 传入 `selectedClipIds`，选中字幕优先只在调用方传入字幕 id 时生效。样式启用 / 停用开关本切片不接管。AG16 之后仍余 14 个未接入 Agent 对话框的已注册能力，第一组第 2 项不标完成；两组总清单全部保留。

---

## 7. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-ag16-agent-timeline-routing.md` 全文 | 无（新建文档） | 基于主线 `e0e863fa` 核对 `setStyle` 参数、`SetCaptionStyle` 的整体替换、`fontRef` 校验、锁定、无操作与零烧录边界，样式扩展内部字段不受文档层校验，C1 与 U3 两套字段词汇，以及 AG15 对样式设置说法返回 unrecognized、字段说法落入 1. Caption 的现状；确认 AG15 之后剩余 15 个；选用 `timeline.caption.setStyle`，不选缺少剪贴板载荷的 `clip.paste`；定义 S1 插入在 H6 之后、R1（AG15）之前，触发词、目标定位、封闭预设与字段映射、合并规则、与 AG15 T2 断言的兼容（不接管停用 / 启用）、fail-closed、审批与 Undo/Redo、3 文件边界与 T1–T8。两组总清单并行保留。 | 首轮提交，待 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 审查 |
| R2（2026-12-26） | §0 第一组第 2 项（L16）、§1.4（L69）、标题与状态行 | §0 误保留「以及启用 / 停用字幕样式」；§1.4 误写「AG16 会路由『停用字幕样式』」并误指 §5 T2 | 统一口径为与 §3.2 / §5 T7 / §6 一致：样式启用 / 停用开关本切片暂不接管（仍返回 unrecognized，留后续切片同步更新 AG15 T2，非冻结），并将 §1.4 引用修正为 §3.2、§5 T7 与 §6 | 采纳 `@音频`（2 处矛盾阻塞项）与 `@跨端`（L16 文案微注）R1 审查意见，重新提请 4/4 只读审查 |
| R3（2026-12-26） | 标题与状态行、§5 实跑证据、§7 本行 | 规划 R2 待 4/4 审查，无编码实证 | 记录规划 R2（`7250717f`）4/4 通过（`跨端`、`美术设计`、`音频`、`字幕导出`）；纯 RED：仅新增测试文件，`PURE_RED_EXIT_CODE=1`，`+1 -8`（当时 T7 拆为 2 个用例，共 9 个用例；GREEN 前合并为 8 个用例以对应 T1–T8）；GREEN：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_caption_style_set_routing_ag16_20261226_test.dart` → `No issues found!`；AG16 `+8: All tests passed!`；串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart` → `+154: All tests passed!`（含 AG15 `8/8`）。`lib/agent_approval_diff_card.dart` 仅新增 536 行、零删除、零新增 import。T6 的富字幕用 `speakerId` 非 null 触发 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`（`styleEffectId` 非 null 须引用已存在效果，夹具无法直接写入） | 规划 R2 4/4 通过后按纯 RED → GREEN 编码 |
