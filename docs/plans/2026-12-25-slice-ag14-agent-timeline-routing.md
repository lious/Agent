# Slice AG14 规划 R1：Agent 移除曲线变速、移除序列 LUT 与效果开关的自然语言路由

> **状态**：规划 R1 `83ad5291` 已获 `Studio开发` 4/4 同伴审查通过（字幕导出、音频、跨端、美术设计）；R2（2026-12-26）记录纯 RED → GREEN 编码结果，提交 4/4 代码复测。AG13 之后仍有 20 个未接入 Agent 对话框的已注册能力，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `32845806`（已含 AG13 合并 `32845806` / 代码 `e75b01d1`、M26 合并 `e01126e7`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag14-agent-routing-20261225` / `jiujiu/ag14-agent-timeline-routing-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG14 的移除曲线变速、移除序列 LUT 与效果开关都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除、AG12 蒙版设置/移除/蒙版变换与蒙版变换关键帧的添加与删除、AG13 新建复合片段与复合片段子序列版本升级均已合入主线（AG13 随 `32845806` 合入）。**本切片 AG14 继续这一项**：移除选中片段上的曲线变速、移除当前主序列的文件 LUT，以及按选中对象与效果类型词开关已挂接效果。AG13 之后仍有 **20** 个未接入 Agent 对话框的已注册能力；AG14 覆盖其中 3 个，完成后剩余 **17** 个（见 §1.4），第 2 项仍未完成。
3. 跨端工程互通与归档：保留。X21 已合入；X22 规划 R1 `40050c68` 在途。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。效果路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称曲线变速或 LUT 的预览与导出一致。
7. 美术设计与商业化 UI 工作台：保留。M26 已合入；M27 规划 R1 `90b3954d` 在途。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。C20 代码 `aa492517` 在途，待 4/4 代码复测。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG14 完成后，第 2 项仍有 17 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 现状核对（基线 `32845806`）

### 1.1 三个能力的参数

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`。

| 能力 | 必填参数 | 可选参数 | 文档层行为 |
| --- | --- | --- | --- |
| `timeline.effect.removeSpeedCurve` | `effectId` | 无 | `RemoveSpeedCurve(effectId)`：按效果 id 找到 `studio.fx/speedCurve`，从所属片段的 `effectIds` 去掉并删除该效果；找不到或类型不符抛 `NOT_FOUND`；所属片段或轨道锁定抛 `FIELD_LOCKED`。 |
| `timeline.effect.removeFileLut` | 无 | `effectId` | `RemoveFileLut(effectId?)`：不传 `effectId` 时移除当前主序列上全部文件 LUT；传入时只移除该 id。主序列没有文件 LUT 抛 `NOT_FOUND`。 |
| `timeline.effect.setEnabled` | `effectId`、`enabled` | 无 | `SetEffectEnabled`：按 id 开关任意已挂接效果；已是目标状态时返回原文档（无操作）；所有者锁定抛 `FIELD_LOCKED`；找不到抛 `REF_NOT_FOUND`。 |

`timeline.effect.setSpeedCurve` 必填 `clipId` 与至少 2 个 `{u, rate}` 控制点，且末点 `u` 必须等于片段时长。`timeline.effect.setFileLut` 必填内联 `.cube` 文本。工程里没有已登记的曲线变速预设表，也没有可从原话确定性取出的 `.cube` 文本，因此这两个设置能力本切片不接入。

### 1.2 效果在文档中的定位

- 曲线变速：`d['effects']` 中 `type == 'studio.fx/speedCurve'` 且 `owner.kind == 'clip'`、`owner.id == clipId`。同一片段多于 1 条时文档层视为不支持，路由也 fail-closed。
- 文件 LUT：主序列 `sequences[0]` 上 `type` 为 `fileLut` / `lut` / `lut3d` 的序列效果。移除时不传 `effectId`，由文档层移除该序列上的文件 LUT。
- 效果开关：`effectId` 必须唯一。选中片段的 `effectIds` 指向的效果，加上所有者为该片段的效果，按类型词过滤后必须恰好 1 条。序列级 LUT 的开关在原话明确说 LUT / 滤镜且未要求选中片段时，按主序列上恰好 1 条文件 LUT 定位。

### 1.3 与既有分支的词面关系

- N1（AG11）只在出现裁剪或基础调色词时接管；一旦接管，若同时出现 `\blut\b`、滤镜、蒙版、曲线变速、变速曲线，则在 AG11 内 fail-closed，不会落到后面的分支。因此「调色并移除 LUT」这类混合原话保持 AG11 的既有 fail-closed，AG14 不改 AG11。
- O1（AG12）只在出现蒙版词时接管；「停用蒙版」「启用蒙版」继续走 `timeline.mask.set`。AG12 一旦接管，若同时出现 LUT、滤镜、曲线变速，则在 AG12 内 fail-closed。AG14 不接管含蒙版词的原话。
- P1（AG13）只在出现复合片段 / 嵌套词时接管。
- 字幕分支仍先处理含「字幕 / caption / subtitle」的原话。

### 1.4 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：`timeline_a2_capabilities.dart`、`timeline_a3_capabilities.dart`、`timeline_capability_catalog.dart` 共注册 **83** 个 `timeline.*` 能力。基线 `32845806` 的 `agent_approval_diff_card.dart` 以字符串字面量未引用其中 **19** 个；`timeline.track.setVisualMuteSolo` 虽被引用，但按 AG6–AG13 的口径属于豁免，仍计入未接入。因此 **AG13 之后未接入 19 + 1 = 20 个**。

**AG13 之后仍剩余的 Agent 路由项（20）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（5）：`timeline.effect.setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（1）：`timeline.nest.commitWriteback`。

**AG14 覆盖项（3）**：`timeline.effect.removeSpeedCurve`、`timeline.effect.removeFileLut`、`timeline.effect.setEnabled`。

**AG14 之后仍剩余（17）**：20 − 3 = 17，即上表去掉这 3 个。`setSpeedCurve`、`setFileLut`、`commitWriteback` 仍在剩余项中，不标完成。豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. 效果组中参数可从文档确定性得到的 3 个：`removeSpeedCurve`、`removeFileLut`、`setEnabled`，原位新增 Q1 分支**：在 P1（AG13）之后、K1（AG8）之前插入 Q1，零新增 import，100% Web-safe，编码阶段严格 3 文件 | 3 | **选用**。`removeSpeedCurve` 的 `effectId` 来自恰好选中 1 个片段上唯一的曲线变速效果；`removeFileLut` 可不传 `effectId`，移除主序列文件 LUT；`setEnabled` 的 `effectId` 按选中对象与效果类型词唯一定位，`enabled` 来自停用 / 启用词。AG13 规划已把这 3 个记为后续切片，不是冻结。 |
| B. 效果组 5 个全部接入 | 5 | 不选。`setSpeedCurve` 需要至少 2 个控制点且末点对齐片段时长，原话没有可核对的预设表；`setFileLut` 需要内联 `.cube` 文本。接入只能伪造控制点或 LUT 内容。 |
| C. 字幕样式 / 动效：`caption.setStyle`、`removeStyle`、`setMotion` | 3 | 暂缓，不是冻结。样式参数是开放对象，动效预设需要逐项映射，且必须保持零烧录。留给字幕对齐的后续切片；`explicitSourceCrop` 保持既有关闭口径，不路由。 |
| D. 只读查询 3 个 | 3 | 暂缓。查询是 `readOnly`，不产生可撤销编辑；审批卡与应用流程按编辑差异设计，查询结果如何在内联卡片展示需要单独设计。 |
| E. `clip.paste`、音频 `setBusRoutes` / `appendAsset`、`nest.commitWriteback`、豁免 4 项 | 其余 | 不选。`clip.paste` 必填会话剪贴板 `payload`；`setBusRoutes` 需要完整母线拓扑；`appendAsset` 需要 asset / blob / rights 载荷；`commitWriteback` 缺少进入路径与编辑后的子序列；豁免项保持豁免。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先在时间线上选中片段，再在变速里移除曲线变速、恢复匀速；LUT 是序列级调色，移除时去掉当前序列上的文件 LUT；效果开关是旁路或重新启用已挂接的效果，而不是删除效果。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。选中不明确、效果不唯一、停用与启用同时出现、或原话要求设置曲线 / 写入 LUT 时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜片段、不静默猜效果、不编造控制点或 `.cube` 文本。

### 3.1 插入位置与优先级（精确）

新增 **Q1 效果分支**，插入在 **P1（AG13）之后、K1（AG8）之前**，即 `if (ag13Plan != null) return ag13Plan;` 之后、`// K1 (AG8)` 注释之前。

- **放在 P1 之后**：N1、O1、P1 已经处理裁剪 / 调色 / 蒙版 / 复合片段。含这些词又含 LUT / 曲线变速的混合原话，若已被 N1 或 O1 接管，保持它们既有的 fail-closed；Q1 不回头改那些分支。
- **放在 K1 之前**：「曲线变速关键帧」「LUT 关键帧」这类含关键帧的原话由 Q1 接管并 fail-closed，不会落入 K1 后被解释成其他关键帧。
- 早于 2 标记、6 删除：含曲线变速或 LUT 词的删除原话由 Q1 处理为移除效果，不会落入 `clip.delete` 或 `marker.set`。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- 相对 AG1–AG13：不改任何既有分支的条件、参数与顺序，只在上述位置插入 Q1。

### 3.2 触发词与操作分类

**效果词**：
- 曲线变速词：「曲线变速」「变速曲线」，或英文 `speed curve`。
- LUT 词：「LUT」「文件LUT」「文件 LUT」，或英文 `\blut\b`。单独的「滤镜」也视为 LUT 词，但若同时出现裁剪 / 调色 / 曝光 / 对比度 / 饱和度，Q1 返回 `null`，不改变 AG11 既有路径。
- 效果开关词：在出现「效果」且出现「停用 / 禁用 / 旁路 / 启用 / 打开效果 / disable / enable / bypass」时接管。不含效果词、也不含曲线变速词、也不含 LUT 词时，Q1 返回 `null`。

不含上述词时 Q1 返回 `null`，继续后续分支。含「蒙版 / mask」时 Q1 返回 `null`，蒙版开关继续由 O1 处理。标记说法（含「标记 / marker」，或不含「关键帧 / keyframe」的「打点」）Q1 返回 `null`，留给 2 marker，因此「添加标记 曲线变速」仍走 `timeline.marker.set`。

接管后按顺序判断：
1. 含「关键帧 / keyframe」→ fail-closed。
2. 含设置曲线词且不含移除词：出现「设置曲线变速」「添加曲线变速」「应用曲线变速」或给出控制点 → fail-closed（`setSpeedCurve` 不接入）。
3. 含设置 LUT 词且不含移除词：出现「设置 LUT」「添加 LUT」「应用 LUT」「导入 LUT」或 `.cube` → fail-closed（`setFileLut` 不接入）。
4. 含移除词「删除 / 删掉 / 移除 / 去掉 / 清除 / remove / delete」：
   - 曲线变速词 → `timeline.effect.removeSpeedCurve`（§3.3）。
   - LUT 词 → `timeline.effect.removeFileLut`（§3.4）。
   - 两者同时出现 → fail-closed。
   - 只有「效果」而没有曲线变速词或 LUT 词 → fail-closed，不把“删除效果”猜成某一种效果。
5. 含停用词「停用 / 禁用 / 旁路 / disable / bypass」或启用词「启用 / enable」，或「打开」且含「效果」→ `timeline.effect.setEnabled`（§3.5）。停用与启用同时出现 → fail-closed。
6. 其余含效果词但无法分类的说法 → fail-closed。

### 3.3 `timeline.effect.removeSpeedCurve`：移除选中片段的曲线变速

**目标（对齐剪映：先选中片段，再移除曲线变速）**：
1. `ag5ValidSelected` 恰好 1 条，且该条是带 `source` 的视频片段。否则 fail-closed。
2. 在 `json['effects']` 中找 `type == 'studio.fx/speedCurve'`、`owner.kind == 'clip'`、`owner.id` 等于该片段 id 的效果。恰好 1 条时取其 `id` 作为 `effectId`；0 条或多于 1 条 → fail-closed。
3. 计划步骤：`step('s1-effect-remove-speed-curve', 'timeline.effect.removeSpeedCurve', {'effectId': effectId})`。
4. 不改片段的匀速 `timeMap` 以外的语义：恢复匀速由文档层完成。锁定由文档层在 dryRun 时以 `FIELD_LOCKED` 内联返回，路由不预先吞掉。

### 3.4 `timeline.effect.removeFileLut`：移除主序列文件 LUT

**目标（对齐剪映：LUT 作用在当前序列，移除时去掉该 LUT）**：
1. 不要求选中片段。若原话点名了片段但有效选中不是恰好 1 条，仍按序列 LUT 处理，因为 `removeFileLut` 的所有者是序列而不是片段。
2. 主序列上文件 LUT（`type` 为 `fileLut`、`lut` 或 `lut3d`，且 `owner.kind == 'sequence'`）至少 1 条；0 条 → fail-closed。
3. 不传 `effectId`，由文档层移除主序列上的文件 LUT。
4. 计划步骤：`step('s1-effect-remove-file-lut', 'timeline.effect.removeFileLut', {})`。

### 3.5 `timeline.effect.setEnabled`：开关已挂接效果

**`enabled`**：
- 停用 / 禁用 / 旁路 / disable / bypass → `false`。
- 启用 / enable → `true`。
- 两者都没有 → fail-closed。

**`effectId` 定位**：
1. 原话含曲线变速词：要求恰好选中 1 个视频片段，且该片段上恰好 1 条曲线变速效果。取其 id。
2. 原话含 LUT 词：主序列上恰好 1 条文件 LUT。取其 id。不要求选中片段。
3. 原话含「基础调色 / 调色」且不含 LUT 词：要求恰好选中 1 个视频片段，且该片段上恰好 1 条 `type == 'colorBasic'` 的效果。
4. 原话含「裁剪」且不含曲线变速 / LUT：要求恰好选中 1 个视频片段，且该片段上恰好 1 条 `type == 'crop'` 的效果。若该原话已被 N1 接管，则不会到达 Q1；到达 Q1 的只是 N1 未接管的开关说法。
5. 原话只说「效果」而没有类型词：要求恰好选中 1 个片段，且该片段拥有的效果恰好 1 条。多于 1 条 → fail-closed，不猜是哪一个效果。
6. 蒙版效果不在 Q1 开关：含蒙版词时 Q1 已返回 `null`。
7. 转场效果不按“效果开关”猜测：原话含「转场 / 叠化 / 擦除」时 fail-closed，转场的添加与删除仍走 AG4、AG6、AG9、AG10。

计划步骤：`step('s1-effect-set-enabled', 'timeline.effect.setEnabled', {'effectId': effectId, 'enabled': enabled})`。

已是目标状态时文档层返回原文档。路由仍生成该步骤，由 dryRun 如实反映无操作，不改写成 unrecognized。

### 3.6 审批、Undo/Redo 与失败

- 三个能力都走既有内联 Diff 审批卡，确认后 apply，1 步 Undo 恢复，Redo 重做。
- 文档层错误（`NOT_FOUND`、`FIELD_LOCKED`、`REF_NOT_FOUND`）原样内联显示，不改写成成功。
- 零弹窗，零 `DateTime.now`，零 `Timer.`。

---

## 4. 严格 3 文件边界

| 文件 | 改动 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 在 P1 之后、K1 之前插入 Q1，并在文件末尾追加 `_ag14BuildEffectPlan` 及辅助函数。零新增 import。不改 AG1–AG13 既有分支。 |
| `packages/studio_editor_ui/test/agent_effect_routing_ag14_20261225_test.dart` | 新增 T1–T8。 |
| `docs/plans/2026-12-25-slice-ag14-agent-timeline-routing.md` | 本规划；编码后只追加实跑证据。 |

与在途 C20（`caption_batch_diagnostics_panel.dart`）、X22（`cross_device_workload_partition_strip.dart`）、M27（`TouchTrimPreviewOverlay`）零文件冲突。不改 `syncLock`、音频 underrun、字幕烧录、跨端协议。

**红线**：`package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、弹窗、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。诚实锁保持原值：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`、`syncLock`、`i023Closed`、`defaultExportUsesLimiter` 等不翻转。

---

## 5. TDD 验收计划（纯 RED → GREEN，T1–T8）

- **T1 移除曲线变速**：恰好选中 1 个已挂曲线变速的视频片段，「移除曲线变速」→ `timeline.effect.removeSpeedCurve`，`effectId` 为该效果 id；dryRun 后 apply，1 步 Undo 恢复曲线变速，Redo 再次移除。
- **T2 移除曲线变速 fail-closed**：未选中、选中 2 个、选中片段没有曲线变速、「设置曲线变速」→ `timeline.intent.unrecognized`，文档不变。
- **T3 移除序列 LUT**：主序列已有文件 LUT，「移除 LUT」→ `timeline.effect.removeFileLut`，参数不含 `effectId`；apply 后 1 步 Undo / Redo。主序列没有文件 LUT → unrecognized。
- **T4 停用与启用曲线变速**：「停用曲线变速」→ `setEnabled` 且 `enabled: false`；「启用曲线变速」→ `enabled: true`。同时出现停用与启用 → unrecognized。
- **T5 停用序列 LUT 与唯一效果**：「停用 LUT」→ 主序列唯一文件 LUT 的 `setEnabled`，`enabled: false`。只说「停用效果」且选中片段恰好 1 条效果 → 该效果；该片段有 2 条效果 → unrecognized。
- **T6 不抢既有分支**：「停用蒙版」仍为 `timeline.mask.set`；「添加标记 曲线变速」仍为 `timeline.marker.set`；含「字幕」的原话保持字幕分支。「曲线变速关键帧」→ unrecognized。
- **T7 审批与响应**：产品入口把「移除曲线变速」送进内联审批卡，确认后应用，零弹窗；`1280x800`、`390x844`、`844x390` 无溢出。
- **T8 静态红线**：扫描 `lib/agent_approval_diff_card.dart`，断言零禁止 import、零新增 import、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now` / `Timer.`。

回归：串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`，既有 Agent 用例全部保持通过。

---

## 6. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-25） | `docs/plans/2026-12-25-slice-ag14-agent-timeline-routing.md` 全文 | 无（新建文档） | 基于主线 `32845806` 核对效果能力参数与 AG13 之后剩余的 20 个未接入能力；选用移除曲线变速、移除序列 LUT、效果开关 3 个；定义 Q1 插入位置、触发词、目标定位、fail-closed、审批与 Undo/Redo、3 文件边界与 T1–T8。两组总清单并行保留。 | 首轮提交，待 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 审查 |
| R2（2026-12-26） | 文首状态、§7 R2 编码记录 | 状态为规划 R1 待 4/4 审查；无编码记录 | 状态改为规划 R1 `83ad5291` 已 4/4 通过；新增 §7：4/4 审查记录、纯 RED `+2 -6` / `PURE_RED_EXIT_CODE=1`、GREEN analyze 无问题、AG14 `8/8`、Agent 回归 `138/138`；记录曲线变速夹具对齐 `SetSpeedCurve`；记录停用曲线变速与停用序列 LUT 被文档层准入拒绝、Q1 改为 fail-closed 的边界；记录 T8 标记定位修正 | 编码阶段实跑结果与文档层准入核对 |

---

## 7. R2 编码记录（2026-12-26）

### 7.1 规划 4/4 审查记录

| 同伴 | 结论 | 说明 |
| --- | --- | --- |
| 字幕导出 | 通过 | 规划 R1 `83ad5291` 只读审查通过。 |
| 音频 | 通过 | 规划 R1 `83ad5291` 只读审查通过。 |
| 跨端 | 通过 | 规划 R1 `83ad5291` 只读审查通过。 |
| 美术设计 | 通过 | 规划 R1 `83ad5291` 只读审查通过（群内同步）。 |

齐 4/4 后进入纯 RED → GREEN 编码。

### 7.2 纯 RED

- 仅新增 `packages/studio_editor_ui/test/agent_effect_routing_ag14_20261225_test.dart`，`lib/` 未改。
- 结果：`+2 -6`，`PURE_RED_EXIT_CODE=1`。T1、T3、T4、T5、T7 在路由断言处失败；T8 因尚无 `// Q1 (AG14)` 失败；T2、T6 按预期通过（fail-closed 与既有分支用例）。

### 7.3 GREEN

- 在 P1（AG13）之后、K1（AG8）之前插入 Q1，文件末尾追加 `_ag14BuildEffectPlan` 及辅助函数。零新增 import，零删除既有代码行。
- 曲线变速夹具对齐 `SetSpeedCurve` 的写入结果：控制点 `(0, ×1)` → `(4s, ×2)` 积分为 6s 源跨度，所属片段 `timeMap.rate = 3/2`、`sourceRange.duration = 6s`，`requiredFeatures` 含 `studio.craft.speed-curve.v1`。修正前夹具缺少该 requiredFeature，apply 时 `requireAdmittedRequiredFeatures` 抛 `UNSUPPORTED_EDIT_TECHNIQUE`，T1、T7 因此失败。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_effect_routing_ag14_20261225_test.dart` → `No issues found!`
- 串行 `flutter test --no-pub --concurrency=1 test/agent_effect_routing_ag14_20261225_test.dart` → `8/8 All tests passed!`
- 串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart` → `138/138 All tests passed!`

### 7.4 文档层准入边界（只读核对 `studio_document`，未修改）

- `packages/studio_document/lib/speed_curve.dart` 的 `isAdmittedClipSpeedCurve` 要求 `enabled != false`，`requireSpeedCurveProfile` 对停用的曲线变速抛 `UNSUPPORTED_EDIT_TECHNIQUE`。实测「停用曲线变速」「停用效果」（唯一效果为曲线变速）生成的 `setEnabled enabled:false` 在 apply 时失败，错误码 `UNSUPPORTED_EDIT_TECHNIQUE`。
- `packages/studio_document/lib/s2_file_lut.dart` 的 `isAdmittedSequenceFileLut` 要求 `enabled != false`；`local_admission.dart` 对未被消费且未准入的序列效果抛 `UNSUPPORTED_EDIT_TECHNIQUE`。实测「停用 LUT」生成的 `setEnabled enabled:false` 在 apply 时失败。
- `SetEffectEnabled` 本身不区分所有者类型，拒绝来自写入后的本地准入，而不是 `SetEffectEnabled` 的所有者判断。
- 因此 Q1 对「停用」曲线变速或主序列文件 LUT 的说法 fail-closed（`timeline.intent.unrecognized`），不生成注定失败的计划。「启用」仍路由到 `setEnabled enabled:true`；目标已启用时文档层为无操作，apply 成功。
- 片段挂接的 `crop`、`colorBasic` 可以停用并重新启用。实测 `crop` 经「停用效果」停用、Undo / Redo、再经「启用效果」启用均成功。含「裁剪」「调色」的开关说法在到达 Q1 之前已被 N1（AG11）接管并 fail-closed，因此 T5 用通用「停用效果 / 启用效果」验证已准入的片段效果开关。
- 与 §3.5、§5 T4 / T5 的差异：原规划写「停用曲线变速」「停用 LUT」路由到 `setEnabled enabled:false`；按文档层真实准入改为 fail-closed，并在 T4、T5 如实断言。

### 7.5 T8 标记定位

- P1（AG13）注释块内已有一处 `// K1 (AG8)` 字样，`indexOf('// K1 (AG8)')` 会命中该处。T8 改为从 Q1 之后查找 `// K1 (AG8). Keyframe`，断言 P1 < Q1 < K1。

### 7.6 诚实边界

仅云端 Linux 静态检查与串行 Flutter Widget 单测口径。不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。AG14 之后仍余 17 个未接入 Agent 对话框的已注册能力，第一组第 2 项不标完成；两组总清单全部保留。
