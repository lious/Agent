# Slice AG15 规划 R1：Agent 移除字幕样式与设置 / 清除字幕动效的自然语言路由

> **状态**：规划 R1（`c75c818a`）已获 `Studio开发` 4/4 同伴审查通过（字幕导出、音频、跨端、美术设计）；R2 已按纯 RED → GREEN 完成编码与串行回归，待提交 4/4 代码独立只读复测。AG15 之后仍有 15 个未接入 Agent 对话框的已注册能力，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `56906c2f`（AG14 合并 `56906c2f` / 代码 `c5624bca`，M27 合并 `5aae38f7`，X22 合并 `bc6063a7`，C20 合并 `e55216f6`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag15-agent-routing-20261226` / `jiujiu/ag15-agent-timeline-routing-20261226` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交，`brainstorming` / `writing-plans`）→ ② 提交 `Studio开发` 4/4 同伴审查（`requesting-code-review` / `receiving-code-review`）→ ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归（`using-git-worktrees`、`test-driven-development`、`verification-before-completion`），再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG15 的移除字幕样式、设置字幕动效与清除字幕动效都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除、AG12 蒙版设置/移除/蒙版变换与蒙版变换关键帧的添加与删除、AG13 新建复合片段与复合片段子序列版本升级、AG14 移除曲线变速/移除序列 LUT/效果开关均已合入主线（AG14 随 `56906c2f` 合入）。**本切片 AG15 继续这一项**：移除目标字幕的独立样式，以及为目标字幕设置入场 / 出场 / 循环 / 逐字高亮动效或清除动效。AG14 之后仍有 **17** 个未接入 Agent 对话框的已注册能力；AG15 覆盖其中 2 个，完成后剩余 **15** 个（见 §1.5），第 2 项仍未完成。
3. 跨端工程互通与归档：保留。X21、X22 已合入；X23 代码 `07814d79` 已 4/4 复测通过并合入主线，合并提交 `7a22b589`（当前主线 `7a22b589`）。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。字幕样式与动效路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称字幕动效的预览与导出一致。
7. 美术设计与商业化 UI 工作台：保留。M26、M27 已合入；M28 代码 `17dd5d54` 已 4/4 复测通过并合入主线，合并提交 `f62c4a45`（当前主线 `7a22b589`）。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。C20 已合入；C21 规划 R1 `b962713b` 在途待审查。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG15 完成后，第 2 项仍有 15 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 现状核对（基线 `56906c2f`，只读）

### 1.1 两个能力的参数

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart` 第 6 节「Captions — U3 Style + Motion + Explicit Source Crop」。

| 能力 | 标题 | 必填参数 | 可选参数 | 编译结果 | `supportStatus` |
| --- | --- | --- | --- | --- | --- |
| `timeline.caption.removeStyle` | 移除字幕样式 | `captionId`（id） | 无 | `RemoveCaptionStyle(captionId)` | `routed`，`reversibleEdit` |
| `timeline.caption.setMotion` | 设置或清除字幕动效 | `captionId`（id） | `spec`（开放对象，`additionalProperties: true`） | `spec` 缺省或为 null → `SetCaptionMotion(captionId, spec: null)`（清除）；否则 `SetCaptionMotion(captionId, spec: CaptionMotionSpec.fromJson(spec))` | `routed`，`reversibleEdit` |

同节另有 `timeline.caption.setStyle`（必填 `captionId`、`parameters` 开放对象，可选 `enabled`）与 `timeline.caption.explicitSourceCrop`（`requiresApproval`，源字幕裁切保持既有关闭口径）。这两个本切片不接入。

### 1.2 文档层准入边界（AG14 教训：先核对 `local_admission.dart` 再写规划）

**共同前置**：`edit_algebra.dart` 的 `applyEdit` 在执行任何操作前先对 **before** 文档调用 `requireLocalEditingWritable(before)`。因此：
- `local_admission.dart` 对每条字幕调用 `CaptionCue.fromProjectJson`；`packages/studio_document/lib/caption.dart` 中该函数在 `styleEffectId != null`、`speakerId != null` 或 `words` 非空时抛 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`。只要工程里**任一**字幕带这些字段，两个能力都会在进入操作前失败。
- 字幕的 `trackId` 不属于唯一字幕轨时抛 `CAPTION_TRACK_MISMATCH`；多于 1 条字幕轨抛 `FEATURE_NOT_IMPLEMENTED`。
- `hasOnlyAdmittedCaptionMotionExtension`（`caption_motion.dart`）只准入 `studio.caption_motion.v2` 与 `studio.caption_style.v1` 两个扩展键；样式扩展要求 `schema == 'studio.caption_style.v1'`、`byCaptionId` 为对象，且每条 `enabled` 为 bool、`parameters` 为对象，否则 `FEATURE_NOT_IMPLEMENTED`。动效扩展格式错误抛 `CAPTION_MOTION_INVALID`；动效文档含 `burnIn` 或 `byClipId` 键抛 `CAPTION_MOTION_INVALID`。

**`RemoveCaptionStyle`**（`packages/studio_document/lib/caption_style_edit.dart`）：
1. `_requireEditableCaptionForStyle`：`captionId` 不存在 → `REF_NOT_FOUND`（`/captions`）；该字幕所属字幕轨 `locked == true` → `FIELD_LOCKED`。
2. 从 `extensions['studio.caption_style.v1'].byCaptionId` 删除该字幕条目；扩展不存在或该字幕没有条目 → 返回原文档（无操作，成功）。删空后移除整个扩展键。
3. 写入后再次 `requireLocalEditingWritable(result)`。
4. 不修改字幕本身的 `styleEffectId`（保持 null），不触碰字幕文本、`manualFields`，零烧录。

**`SetCaptionMotion`**（`edit_algebra.dart` 约 2596 行）：
1. `captionId` 不存在 → `REF_NOT_FOUND`（`/captions`）；所属字幕轨锁定 → `FIELD_LOCKED`。
2. `spec == null` → `currentMotion.remove(captionId)`，删除该字幕动效条目；该字幕本来没有动效 → 扩展不变 → 返回原文档（无操作，成功）。
3. `spec != null` → `upsert`；与现值内容哈希相同 → 无操作。
4. 该分支自身不再调用 `requireLocalEditingWritable(result)`，但 before 准入已保证扩展只含准入键，且写入的动效文档由 `CaptionMotionSpec` 生成，结构合法。
5. `spec` 的结构校验在编译期由 `CaptionMotionSpec.fromJson` 完成，非法值抛 `CAPTION_MOTION_INVALID`：
   - 入场 `preset` ∈ `kEnterPresets = {none, fadeIn, slideIn, scaleIn, bounceIn, typewriter}`；`durationMs` 为 ≥0 整数；`none` 要求 `durationMs == 0`。
   - 出场 `preset` ∈ `kExitPresets = {none, fadeOut, slideOut}`；规则同上。
   - `slideIn` / `slideOut` **必须**带 `direction` ∈ `{left, right, up, down}`；其他预设带 `direction` 即非法。
   - `easing` ∈ `{linear, easeIn, easeOut, easeInOut}`；入场默认 `easeOut`，出场默认 `easeIn`。
   - 循环 `preset` ∈ `kLoopPresets = {none, sway, blink, breathe, perCharPulse}`；`none` 要求 `cycleMs == 0` 且 `amplitudePermille == 0`；否则 `cycleMs > 0`，振幅范围 `sway` 1–900、`blink` 0–900、`breathe` / `perCharPulse` 1–500。
   - 逐字高亮 `mode` ∈ `{none, karaoke, bounce}`。
   - `timeBase` 只能是 `captionLocalMs`。
   - 所有时长、周期、振幅必须是整数；浮点会抛 `CAPTION_MOTION_INVALID`。
6. `spec` 是**整体替换**：只写一个槽位会把其他槽位重置为 `none`。因此设置单个槽位时，路由必须读出该字幕现有动效并保留其他槽位（见 §3.4）。

**结论**：两个能力在目标字幕存在、字幕轨未锁定、工程通过本地准入时都可成功应用；目标已是结果状态时为成功的无操作。路由不预先吞掉 `FIELD_LOCKED`，由 dryRun 内联显示。工程本身未通过准入（例如任一带 `styleEffectId` 的字幕）时，文档层错误原样内联显示，不改写成成功。

### 1.3 既有字幕分支会吞掉样式 / 动效说法

`packages/studio_editor_ui/lib/agent_approval_diff_card.dart` 的「1. Caption intent」分支：原话含「字幕」或 `caption` / `subtitle` 时，一律生成 `timeline.caption.set`，把原话（或冒号后文本）作为**新增一条字幕**追加到既有字幕之后。因此当前「移除字幕样式」「字幕渐显入场」都会被当成新增字幕文本。AG15 必须在该分支**之前**接管样式移除与动效说法。

该分支之前依次有：G0（AG6，含「字幕轨」的新增 / 锁定 / 解锁 / 删除 / 静音 / 独奏）、AG7 H6（画布背景色，含字幕词时不接管）。

### 1.4 字幕选中状态的真实来源

- 产品入口 `studio_desktop_shell_app.dart` 传入 `selectedClipIds: [for (final c in session.selected) c.id]`。`professional_nle_adapter.dart` 的 `_publish` 只把轨道 `items` 发布为 `WorkbenchClip`；字幕条目存放在顶层 `captions`，字幕轨 `items` 为空。因此当前产品入口通常**不会**把字幕 id 放进 `selectedClipIds`。
- `ag5ValidSelected` 只在轨道 `items` 中查找 id，字幕 id 会被丢弃。AG13 已用原始 `selectedClipIds` 对照 `json['captions']` 判断「选中里有字幕」。
- 所以 AG15 的「选中字幕优先」读取**原始** `selectedClipIds` 并与 `json['captions']` 的 id 对照；产品入口没有字幕选中时，退到「工程中恰好 1 条字幕」。把字幕选中状态接入产品入口属于后续工作，不在本切片 3 文件边界内，规划如实记录，不宣称产品入口已能选中字幕。

### 1.5 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力。基线 `56906c2f` 的 `agent_approval_diff_card.dart` 以字符串字面量未引用其中 **16** 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG14 的口径属于豁免，仍计入未接入。因此 **AG14 之后未接入 16 + 1 = 17 个**，与 AG14 记录一致。

**AG14 之后仍剩余（17）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（2）：`timeline.effect.setSpeedCurve`、`timeline.effect.setFileLut`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`timeline.caption.removeStyle`、`timeline.caption.setMotion`、`timeline.caption.explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（1）：`timeline.nest.commitWriteback`。

**AG15 覆盖项（2）**：`timeline.caption.removeStyle`、`timeline.caption.setMotion`。

**AG15 之后仍剩余（15）**：17 − 2 = 15。`timeline.caption.setStyle` 仍在剩余项中（样式参数是开放对象，需要确定性的样式字段映射，留给后续切片，不是冻结）；`explicitSourceCrop` 保持既有关闭口径；豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. 字幕组中参数可确定性得到的 2 个：`removeStyle`、`setMotion`，在 G0 / H6 之后、1. Caption 之前新增 R1 分支** | 2 | **选用**。`removeStyle` 只需 `captionId`；`setMotion` 清除时省略 `spec`，设置时按封闭预设表与 C3 面板既有默认值生成 `spec`，并保留其他槽位。放在 1. Caption 之前，才能避免被当成新增字幕。零新增 import，100% Web-safe，严格 3 文件。 |
| B. 字幕组 3 个一起接入，含 `setStyle` | 3 | 暂缓，不是冻结。`parameters` 是开放对象，原话中的字号、颜色、字体需要逐字段确定性映射与字体引用校验（`fontRef` 不存在抛 `REF_NOT_FOUND`），单独成片更稳。 |
| C. 把 R1 放在 1. Caption 之后 | 2 | 不选。1. Caption 对任何含字幕词的原话都直接返回 `timeline.caption.set`，放在其后永远不会执行。 |
| D. 只读查询 3 个 | 3 | 暂缓。查询是 `readOnly`，不产生可撤销编辑，审批卡展示方式需单独设计。 |
| E. `clip.paste`、音频 `setBusRoutes` / `appendAsset`、`nest.commitWriteback`、`setSpeedCurve`、`setFileLut`、`explicitSourceCrop`、豁免 4 项 | 其余 | 不选。理由同 AG14 §2：缺少会话剪贴板载荷、完整母线拓扑、素材载荷、进入路径，或需要控制点 / `.cube` 文本；源字幕裁切保持既有关闭口径；豁免项保持豁免。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先选中字幕条，再在「文本 → 样式」里清除样式恢复默认，或在「文本 → 动画」里选择入场 / 出场 / 循环动画；清除动画即恢复无动画。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示；**零弹窗**。目标不明确、预设不在封闭表内、多个预设同时出现、或原话要求设置样式参数时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜字幕、不编造样式参数。字幕样式与动效只写入工程扩展，**零烧录**进 MP4 或预览，字幕交付仍只走外挂 sidecar。

### 3.1 插入位置与优先级（精确）

新增 **R1 字幕样式 / 动效分支**，插入在 **AG7 H6 画布背景色之后、1. Caption intent 之前**，即 `// 1. Caption intent -> timeline.caption.set` 注释之前。

- **必须在 1. Caption 之前**：否则含「字幕」的样式 / 动效说法会被当成新增字幕（§1.3）。
- **在 G0 之后**：含「字幕轨」的轨道操作已由 G0 处理；R1 对含「字幕轨」的原话返回 `null`，不改变 G0 与其后分支的既有行为。
- **在 H6 之后**：H6 对含字幕词的原话本就不接管，顺序不变。
- 相对 Q1（AG14）、P1（AG13）、K1（AG8）：这三者都在 1. Caption 之后，且 Q1 对含字幕词的原话返回 `null`。R1 不改它们的条件、参数与顺序。顺序为：G0 < H6 < **R1（AG15）** < 1. Caption < N1（AG11） < O1（AG12） < P1（AG13） < Q1（AG14） < K1（AG8）。
- 不改 AG1–AG14 任何既有分支。

### 3.2 触发词与操作分类

R1 先判断是否接管，任一条件不满足即返回 `null`，继续后续分支：
1. 含字幕词「字幕」或 `captions?` / `subtitles?`（不区分大小写）。
2. 不含「字幕轨」。
3. 不含「标记 / marker」。

接管候选再按内容分类：
- 样式词：「样式」或 `style`。
- 动效词：「动效」「动画」「入场」「出场」「退场」「循环」，或 `motion` / `animation`；或出现 §3.4 预设表中的任一预设词。
- 移除词：「删除」「删掉」「移除」「去掉」「清除」「恢复默认」「重置」「remove」「delete」「clear」「reset」。

分类顺序：
1. 样式词与动效词同时出现 → fail-closed。
2. 样式词：
   - 含移除词 → `timeline.caption.removeStyle`（§3.3）。
   - 不含移除词（如「设置字幕样式」「字幕字号」「字幕颜色」「停用字幕样式」）→ fail-closed（`setStyle` 不接入），不再落入 1. Caption 被当成新增字幕。
3. 动效词：
   - 含移除词且未点名任何槽位或预设 → `timeline.caption.setMotion`，省略 `spec`（清除全部动效，§3.4）。
   - 含移除词且点名槽位（如「清除字幕入场动效」）→ fail-closed（部分清除需要读取并改写单槽，且「入场」本身也可能是预设语义，本切片不猜）。
   - 不含移除词 → 按 §3.4 映射预设；无法唯一映射 → fail-closed。
4. 含字幕词但不含样式词、也不含动效词 → 返回 `null`，保持 1. Caption 既有行为（「添加字幕：你好」「删除字幕」等不变）。

**不得被抢占的说法**：
- 「添加字幕：…」「新增字幕」「删除字幕」等不含样式 / 动效词的字幕说法 → 仍为 `timeline.caption.set`。
- 「锁定字幕轨」「删除字幕轨」「新增字幕轨」 → 仍由 G0 处理。
- 「添加标记 字幕样式」 → 含「标记」，R1 返回 `null`，保持既有路径。
- 不含字幕词的「渐显」「淡入」「动画」 → R1 返回 `null`，不抢片段动画、转场或关键帧分支。
- 「裁切源字幕」 → 不含样式 / 动效词，R1 返回 `null`；源字幕裁切保持既有关闭口径，不路由 `explicitSourceCrop`。

### 3.3 目标字幕定位（选中字幕优先 / 唯一字幕）

按顺序：
1. 原话中出现与 `json['captions']` 中某条 `id` 完全相同的标识（按非标识字符边界匹配）：恰好命中 1 个 → 该字幕；命中多个 → fail-closed。
2. 否则，原始 `selectedClipIds` 中属于 `json['captions']` 的 id 去重后：恰好 1 个 → 该字幕；多于 1 个 → fail-closed。
3. 否则，`json['captions']` 恰好 1 条 → 该字幕。
4. 否则（0 条或多条且无选中）→ fail-closed。
5. 不使用播放头猜测多条字幕中的目标；重叠字幕时播放头不能唯一定位。

目标字幕的字幕轨锁定不在路由层预先判断，由文档层以 `FIELD_LOCKED` 内联返回。

### 3.4 `timeline.caption.removeStyle`

计划步骤：`step('s1-caption-remove-style', 'timeline.caption.removeStyle', {'captionId': captionId})`。

- 该字幕没有样式条目时文档层为无操作，apply 成功；路由仍生成该步骤，由 dryRun 如实反映。
- 不清除该字幕的动效；不改字幕文本与手改字段。

### 3.5 `timeline.caption.setMotion`：封闭预设映射

**清除全部动效**：计划步骤 `step('s1-caption-set-motion', 'timeline.caption.setMotion', {'captionId': captionId})`，参数中**不含** `spec` 键。

**设置预设**：恰好识别出 1 个预设，否则 fail-closed。

| 槽位 | 预设词 | `preset` / `mode` | 默认参数（对齐 C3 `CaptionMotionImportPanel` 既有预设） |
| --- | --- | --- | --- |
| 入场 | 渐显、淡入、fade in、fadeIn | `fadeIn` | `durationMs: 300`，`easing: 'easeOut'` |
| 入场 | 滑入、slide in、slideIn；左滑入 / 右滑入 / 上滑入 / 下滑入 | `slideIn` | `durationMs: 350`，`direction` 取方向词，未给方向时 `'up'`（C3「上滑入场」），`easing: 'easeOut'` |
| 入场 | 缩放进入、放大入场、scale in、scaleIn | `scaleIn` | `durationMs: 300`，`easing: 'easeOut'` |
| 入场 | 弹跳入场、bounce in、bounceIn | `bounceIn` | `durationMs: 300`，`easing: 'easeOut'` |
| 入场 | 打字机、typewriter | `typewriter` | `durationMs: 300`，`easing: 'linear'` |
| 出场 | 渐隐、淡出、fade out、fadeOut | `fadeOut` | `durationMs: 250`，`easing: 'easeIn'` |
| 出场 | 滑出、slide out、slideOut；左滑出 / 右滑出 / 上滑出 / 下滑出 | `slideOut` | `durationMs: 250`，`direction` 取方向词，未给方向时 `'down'`（AG15 路由默认，文档层无默认方向），`easing: 'easeIn'` |
| 循环 | 摇摆、sway | `sway` | `cycleMs: 1000`，`amplitudePermille: 100` |
| 循环 | 闪烁、blink | `blink` | `cycleMs: 1000`，`amplitudePermille: 300` |
| 循环 | 呼吸、breathe | `breathe` | `cycleMs: 1200`，`amplitudePermille: 60` |
| 循环 | 逐字脉冲、perCharPulse | `perCharPulse` | `cycleMs: 800`，`amplitudePermille: 120` |
| 逐字高亮 | 卡拉OK、卡拉 OK、karaoke | `karaoke` | 仅 `mode` |
| 逐字高亮 | 逐字弹跳 | `bounce` | 仅 `mode` |

循环默认值取自工程既有测试夹具中的合法取值（`caption_motion_test.dart`、`caption_animated_ass_sidecar_20261218_test.dart`），均在文档层振幅范围内；它们是 AG15 的路由默认，不是文档层默认。

规则：
- 单独的「弹跳」既可能是 `bounceIn` 也可能是逐字高亮 `bounce` → fail-closed。
- 方向词：左 / left → `left`，右 / right → `right`，上 / up → `up`，下 / down → `down`。出现两个不同方向 → fail-closed。非滑动预设出现方向词 → fail-closed（文档层会拒绝）。
- 时长：原话给出 `N` 毫秒 / `Nms` → `N`；给出 `N` 秒且 `N × 1000` 为整数 → 该毫秒数；否则 fail-closed。入场 / 出场时长须 ≥ 1；循环周期须 ≥ 1。给出多个时长 → fail-closed。循环预设的时长词解释为 `cycleMs`。
- 振幅：原话不解析振幅，使用上表默认值。
- **保留其他槽位**：读取 `extensions['studio.caption_motion.v2'].byCaptionId[captionId]`（可用已导入的 `studio_document` 中的 `readProjectCaptionMotion`，零新增 import）。存在时以其 `toJson()` 为底，只替换目标槽位；不存在时其余槽位为 `none`（`enter: {preset: 'none', durationMs: 0, direction: null, easing: 'linear'}`，`exit` 同，`loop: {preset: 'none', cycleMs: 0, amplitudePermille: 0}`，`wordHighlight: {mode: 'none'}`），`timeBase: 'captionLocalMs'`。
- 计划步骤：`step('s1-caption-set-motion', 'timeline.caption.setMotion', {'captionId': captionId, 'spec': spec})`。

### 3.6 审批、Undo/Redo 与失败

- 两个能力都走既有内联 Diff 审批卡，确认后 apply，1 步 Undo 恢复，Redo 重做。
- 文档层错误（`REF_NOT_FOUND`、`FIELD_LOCKED`、`CAPTION_MOTION_INVALID`、`CAPTION_RICH_EDIT_NOT_IMPLEMENTED`、`FEATURE_NOT_IMPLEMENTED`）原样内联显示，不改写成成功。
- fail-closed 的说法在卡片上显示为无法识别的意图，文档不变；不新增字幕。
- 零弹窗，零 `DateTime.now`，零 `Timer.`。

---

## 4. 严格 3 文件边界

| 文件 | 改动 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 在 AG7 H6 之后、1. Caption 之前插入 R1 调用，并在文件末尾追加 `_ag15BuildCaptionStyleMotionPlan` 及辅助函数。零新增 import。不改 AG1–AG14 既有分支。 |
| `packages/studio_editor_ui/test/agent_caption_style_motion_routing_ag15_20261226_test.dart` | 新增 T1–T8。 |
| `docs/plans/2026-12-26-slice-ag15-agent-timeline-routing.md` | 本规划；编码后只追加实跑证据。 |

零修改 `packages/studio_document`、`packages/studio_agent`。与在途 C21（`professional_workbench_panels.dart` 中的 `CaptionTimelineDeliveryPanel`）、X23（`cross_device_lease_watchdog_strip.dart`）、M28 零文件冲突。不改 `syncLock`、音频 underrun、字幕烧录、跨端协议。

**红线**：`package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、弹窗、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。诚实锁保持原值：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`、`syncLock`、`i023Closed`、`defaultExportUsesLimiter` 等不翻转。

---

## 5. TDD 验收计划（纯 RED → GREEN，T1–T8）

夹具：单视频轨 + 单字幕轨工程，字幕写入顶层 `captions`，字幕 `styleEffectId` 为 null、`words` 为空；样式经 `SetCaptionStyle` 写入，动效经 `SetCaptionMotion` 写入。

- **T1 移除字幕样式**：工程恰好 1 条字幕且已有样式，「移除字幕样式」→ `timeline.caption.removeStyle`，`captionId` 为该字幕；dryRun 后 apply，样式条目消失，`styleEffectId` 仍为 null；1 步 Undo 恢复样式，Redo 再次移除。该字幕没有样式时仍生成该步骤且 apply 成功（无操作）。
- **T2 移除字幕样式 fail-closed**：工程 2 条字幕且 `selectedClipIds` 不含字幕 id、「设置字幕样式」、「停用字幕样式」→ `timeline.intent.unrecognized`，字幕条数不变（不新增字幕）。字幕轨锁定时仍生成步骤，dryRun 内联返回 `FIELD_LOCKED`，文档不变。
- **T3 选中字幕优先**：工程 2 条字幕，`selectedClipIds` 含其中 1 个字幕 id，「清除字幕样式」→ 目标为该字幕；含 2 个字幕 id → unrecognized。原话点名字幕 id → 目标为该 id。
- **T4 设置入场 / 出场动效**：「字幕渐显入场」→ `setMotion`，`spec.enter = {preset: 'fadeIn', durationMs: 300, easing: 'easeOut'}`；「字幕上滑入场」→ `slideIn`、`direction: 'up'`、`durationMs: 350`；「字幕左滑入场 500毫秒」→ `direction: 'left'`、`durationMs: 500`；「字幕渐隐出场」→ `fadeOut`、`durationMs: 250`。apply 后 1 步 Undo / Redo。
- **T5 循环 / 逐字高亮与保留其他槽位**：目标字幕已有 `fadeIn` 入场，「字幕卡拉OK高亮」→ `wordHighlight.mode == 'karaoke'` 且 `enter.preset` 仍为 `fadeIn`；「字幕呼吸循环」→ `loop = {preset: 'breathe', cycleMs: 1200, amplitudePermille: 60}`。「字幕弹跳」「字幕渐显入场并渐隐出场」→ unrecognized。
- **T6 清除动效**：目标字幕已有动效，「清除字幕动效」→ `setMotion` 且参数不含 `spec`；apply 后该字幕动效条目消失；Undo 恢复。「清除字幕入场动效」→ unrecognized。
- **T7 不抢既有分支与审批响应**：「添加字幕：你好」仍为 `timeline.caption.set` 且新增 1 条字幕；「锁定字幕轨」仍由 G0 处理；「添加标记 字幕样式」不被 R1 接管；不含字幕词的「渐显」不被 R1 接管。产品入口把「移除字幕样式」送进内联审批卡，确认后应用，零弹窗；`1280x800`、`390x844`、`844x390` 无溢出。
- **T8 静态红线与顺序**：扫描 `lib/agent_approval_diff_card.dart`，断言零禁止 import、零新增 import、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now` / `Timer.`；断言 `// R1 (AG15)` 位于 `// 1. Caption intent` 之前，且 1. Caption < P1 < Q1 < K1。

回归：串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`，既有 Agent 用例全部保持通过。

纯 RED：只新增测试文件，`lib/` 不改，预期 T1、T3、T4、T5、T6、T7（审批部分）、T8 失败。GREEN 后：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_caption_style_motion_routing_ag15_20261226_test.dart` 无问题，AG15 `8/8`。


### 5.1 R2 实跑证据（纯 RED → GREEN，云端 Linux）

- 纯 RED：只新增 `packages/studio_editor_ui/test/agent_caption_style_motion_routing_ag15_20261226_test.dart`，`lib/agent_approval_diff_card.dart` 完全未改。`flutter test --no-pub --concurrency=1 test/agent_caption_style_motion_routing_ag15_20261226_test.dart` → `+1 -8`，`PURE_RED_EXIT_CODE=1`。当时 T7 分为「既有分支」与「内联审批」两条用例共 9 条：既有分支用例通过（+1），T1、T2、T3、T4、T5、T6、T7 审批、T8 失败（-8）；失败原因均为样式 / 动效说法被 1. Caption 当成 `timeline.caption.set`，或 T8 找不到 `// R1 (AG15)`。GREEN 前把 T7 两条合并为 1 条用例，与 T1–T8 的 8 条口径一致。
- GREEN：在 `// AG7 H6.` 之后、`// 1. Caption intent` 之前插入 R1（AG15）调用，文件末尾追加 `_ag15BuildCaptionStyleMotionPlan` 及辅助函数；零新增 import，零删除既有行。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_caption_style_motion_routing_ag15_20261226_test.dart` → `No issues found!`。
- 串行 `flutter test --no-pub --concurrency=1 test/agent_caption_style_motion_routing_ag15_20261226_test.dart` → `+8: All tests passed!`（8/8）。
- 串行回归 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`（17 个文件）→ `+146: All tests passed!`（146/146）。
- 红线扫描：`lib/agent_approval_diff_card.dart` 非注释行零 `dart:io` / `dart:ffi` / `dart:html` / `dart:isolate` / `package:flutter/material.dart` / 弹窗 / `Color(0x` / `DateTime.now` / `Timer.`，import 仍为原 7 行 → `AG15_REDLINE: CLEAN`。
- 口径：仅云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
---

## 6. 诚实边界

仅云端 Linux 静态检查与串行 Flutter Widget 单测口径。不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。产品入口当前通常不把字幕 id 传入 `selectedClipIds`（§1.4），选中字幕优先只在调用方传入字幕 id 时生效。AG15 之后仍余 15 个未接入 Agent 对话框的已注册能力，第一组第 2 项不标完成；两组总清单全部保留。

---

## 7. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-ag15-agent-timeline-routing.md` 全文 | 无（新建文档） | 基于主线 `56906c2f` 核对 `removeStyle` / `setMotion` 参数、`local_admission.dart` 与 `caption_style_edit.dart` / `edit_algebra.dart` 的准入、锁定、无操作与零烧录边界，以及 1. Caption 分支会把样式 / 动效说法当成新增字幕的现状；记录产品入口通常不传字幕选中 id；确认 AG14 之后剩余 17 个；选用 2 个能力；定义 R1 插入在 H6 之后、1. Caption 之前，触发词、目标定位、封闭预设映射与默认值、保留其他槽位、fail-closed、审批与 Undo/Redo、3 文件边界与 T1–T8。两组总清单并行保留。 | 首轮提交，待 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 审查 |
| R2（2026-12-26） | 文首状态、§0 第 3 / 7 项、§5.1、§7 | 规划 R1 待 4/4；X23 代码在途待复测；M28 代码在途；无实跑证据 | 记录规划 R1 `c75c818a` 已 4/4 通过；同步 X23（合并 `7a22b589`）与 M28（合并 `f62c4a45`）已合入主线 `7a22b589`；补录纯 RED `+1 -8`（`PURE_RED_EXIT_CODE=1`）、analyze `No issues found!`、AG15 `8/8`、Agent 串行回归 `146/146` 与红线 CLEAN。两组总清单并行保留。 | 规划 R1 4/4 通过后按纯 RED → GREEN 编码，待 4/4 代码复测 |
