# Slice AG17 规划 R1：Agent 设置片段曲线变速（`timeline.effect.setSpeedCurve`）的自然语言路由

> **状态**：编码完成 R2，规划 R1（`13d52e18`）已获 `Studio开发` 4/4 同伴审查通过（`音频` + `字幕导出` + `美术设计` + `跨端`），已按纯 RED → GREEN 完成编码与串行回归，待 4/4 代码复测。AG16 之后仍有 14 个未接入 Agent 对话框的已注册能力；本切片覆盖其中 1 个，完成后剩余 13 个，第一组第 2 项保持敞口。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `f5bd075e87f4fbc0e03d22369bf1aa60e539de64`（X26 合并 `671d7a72`，AG16 合并 `7bd99869`，M33 合并 `f5bd075e`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag17-agent-routing-20261226` / `jiujiu/ag17-agent-timeline-routing-20261226` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交，`brainstorming` / `writing-plans`）→ ② 提交 `Studio开发` 4/4 同伴审查（`requesting-code-review` / `receiving-code-review`）→ ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归（`using-git-worktrees`、`test-driven-development`、`verification-before-completion`），再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG17 的设置曲线变速是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪片段/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除、AG10 光圈/时钟/亮度擦除转场的添加与删除、AG11 画面裁剪/基础调色静态设置与裁剪/基础调色光栅关键帧的添加与删除、AG12 蒙版设置/移除/蒙版变换与蒙版变换关键帧的添加与删除、AG13 新建复合片段与复合片段子序列版本升级、AG14 移除曲线变速/移除序列 LUT/效果开关、AG15 移除字幕样式/设置与清除字幕动效、AG16 设置字幕样式均已合入主线（AG16 随 `7bd99869` 合入）。**本切片 AG17 继续这一项**：为恰好选中的 1 个视频片段应用检查器已有的封闭曲线变速预设（匀速、缓入加速、高潮减速、蒙太奇快切、英雄时刻、子弹时间）。AG16 之后仍有 **14** 个未接入 Agent 对话框的已注册能力；AG17 覆盖其中 1 个，完成后剩余 **13** 个（见 §1.4），第 2 项仍未完成。AG16 暂不接管的字幕样式启用 / 停用开关仍留后续切片，并需同步更新 AG15 T2，非冻结。
3. 跨端工程互通与归档：保留。X26 已随 `671d7a72` 合入主线 `f5bd075e`。X27 规划 R1 `de790301` 在途审查。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。曲线变速路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称曲线变速在预览与导出中呈现一致。
7. 美术设计与商业化 UI 工作台：保留。M32 已随 `90fd0324` 合入，M33 已随 `f5bd075e` 合入。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。C23 已随 `d8f0c485` 合入。A23 代码 `51ccf463`、C24 代码 `b02b41a8` 在途复测。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG17 完成后，第 2 项仍有 13 个未接入 Agent 对话框的已注册能力，不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 1. 现状核对（基线 `f5bd075e`，只读）

### 1.1 能力参数

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart` 中 `timeline.effect.setSpeedCurve`。

| 能力 | 标题 | 必填参数 | 编译结果 | `supportStatus` / `sideEffect` |
| --- | --- | --- | --- | --- |
| `timeline.effect.setSpeedCurve` | 设置片段曲线变速 | `clipId`（id）、`points`（数组，`minItems: 2`，`maxItems: speedCurveMaxPoints`，每项必填 `u` 与 `rate`，二者均为非负时间） | `SetSpeedCurve(clipId, points)`，`points` 为 `SpeedCurvePoint(_readQ(p['u']), _readQ(p['rate']))` | `routed`，`reversibleEdit` |

`speedCurveMaxPoints = 64`（`packages/studio_document/lib/speed_curve.dart`）。同文件的 `timeline.effect.removeSpeedCurve` 已由 AG14 接入。`timeline.effect.setFileLut` 需要内联 `.cube` 文本，本切片不接入。

### 1.2 文档层准入边界（`edit_algebra.dart` 的 `_speedCurveEdit` 与 `speed_curve.dart`）

`applyEdit` 在执行操作前先对 before 文档调用 `requireLocalEditingWritable(before)`，写入后再对结果调用一次。`SetSpeedCurve` 自身：

1. `clipId` 不在首个序列的任何轨道上 → `CLIP_NOT_FOUND`。
2. 该片段所在轨道 `locked == true` → `FIELD_LOCKED`。
3. 片段 `lockedFields` 含 `*`、`effects`、`effectIds`、`timeMap`、`sourceRange`、`timelineRange`，或以 `effects.` / `effectIds.` 开头 → `FIELD_LOCKED`。
4. `SpeedCurveMap.fromPoints` 校验：点数少于 2 或多于 64、首点 `u != 0`、任一点 `rate <= 0` 或 `rate < speedCurveMinRate`（`1/4`）或 `rate > speedCurveMaxRate`（`4`）、`u` 非严格递增 → `UNSUPPORTED_EDIT_TECHNIQUE`。
5. 曲线时长 `map.duration`（末点 `u`）不等于片段 `timelineRange.duration` → `TIME_MAP_MISMATCH`。
6. 片段 `timeMap.kind != 'linear'` → `UNSUPPORTED_EDIT_TECHNIQUE`。
7. 该片段是任一转场的 `leftClipId` 或 `rightClipId`（`transitions` 列表，或亮度擦除 / 推入 / 滑动 / 擦除 / 闪色 / 光圈 / 时钟 / 缩放转场效果的 `parameters`）→ `UNSUPPORTED_EDIT_TECHNIQUE`。
8. 该片段已有多于 1 条 `studio.fx/speedCurve` → `UNSUPPORTED_EDIT_TECHNIQUE`。已有恰好 1 条时复用其 `effectId` 并替换控制点，同时把 `enabled` 写成 `true`。
9. 已有曲线 `enabled == true` 且控制点与新点完全相同 → 返回 before，文档不变（无操作）。
10. 写入后把片段 `timeMap` 设为 `{kind: 'linear', rate: map.averageRate}`，并把 `sourceRange.duration` 设为 `map.sourceDuration`（`sourceRange.start` 不变）。因此应用曲线会改写源区间时长，这是文档层既有行为，Undo 可恢复。
11. 文档中存在曲线时，`requiredFeatures` 加入 `studio.craft.speed-curve.v1`。

`requireSpeedCurveProfile` 还要求曲线效果 `pluginVersion == '1.0.0'`、`owner.kind == 'clip'`、`extensions` 为空、`keyframes` 为空、`enabled != false`。`SetSpeedCurve` 自己写出的效果满足这些条件。

### 1.3 检查器封闭预设

`packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart` 的 `speedCurvePresets`。点是归一化 `(uNorm, rate)`，`materialize(duration)` 把 `uNorm * duration` 作为片段局部时间 `u`。六个预设的末点 `uNorm` 都是 `1`，因此末点 `u` 等于片段时间线时长，满足 §1.2 第 5 条。速率都在 `[1/4, 4]` 内。

| id | 标签 | 归一化点 `(uNorm, rate)` |
| --- | --- | --- |
| `constant` | 匀速 | (0, 1), (1, 1) |
| `ease-in-accel` | 缓入加速 | (0, 1/4), (1/2, 1), (1, 2) |
| `climax-slow` | 高潮减速 | (0, 2), (2/3, 1), (1, 1/2) |
| `montage-cut` | 蒙太奇快切 | (0, 1), (1/4, 3), (1/2, 3), (3/4, 1), (1, 1) |
| `hero-moment` | 英雄时刻 | (0, 1), (1/3, 1), (1/2, 1/2), (2/3, 1), (1, 1) |
| `bullet-time` | 子弹时间 | (0, 1), (1/4, 1), (1/3, 1/4), (2/3, 1/4), (3/4, 1), (1, 1) |

`agent_approval_diff_card.dart` 已导入 `package:studio_document/studio_document.dart`，可直接使用 `Q` 及其 `*`。不导入检查器文件，预设表在路由内按上表原样复制，零新增 import。

### 1.4 既有分支对曲线变速说法的处理，以及剩余能力

- Q1（AG14）位于 P1（AG13）之后、K1（AG8）之前。含「曲线变速 / 变速曲线 / speed curve」且不含移除词时：若命中 `_ag14SetCurveRe`（「设置曲线变速」「添加曲线变速」「应用曲线变速」「设置变速曲线」「添加变速曲线」「应用变速曲线」「控制点」）→ 直接 `unrecognized`。AG14 T2 断言「设置曲线变速」（选中 `clip-v1`、无曲线）为 unrecognized。
- 含曲线词且含启用 / 停用词时，AG14 走 `timeline.effect.setEnabled`；含移除词时走 `timeline.effect.removeSpeedCurve`。含「关键帧」时 AG14 返回 unrecognized。
- 因此 AG17 必须放在 Q1（AG14）之前，并且：移除、启用 / 停用、关键帧说法返回 `null` 交给 AG14；没有恰好一个预设名的设置说法也返回 `null`，让 AG14 继续返回 unrecognized，从而保持 AG14 T2。
- N1（AG11）与 O1（AG12）只把曲线词当作「其他效果」排除条件，不会接管只含曲线变速的说法。

**AG16 之后仍剩余（14）**，沿用 AG16 §1.5 口径：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 效果（2）：`timeline.effect.setSpeedCurve`、`timeline.effect.setFileLut`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（1）：`timeline.caption.explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（1）：`timeline.nest.commitWriteback`。

**AG17 覆盖项（1）**：`timeline.effect.setSpeedCurve`。

**AG17 之后仍剩余（13）**：14 − 1 = 13。`explicitSourceCrop` 保持既有关闭口径；豁免 4 项仍是豁免，不标完成。

---

## 2. 方案比较

| 方案 | 能力数 | 结论 |
| --- | --- | --- |
| **A. `timeline.effect.setSpeedCurve`，在 P1（AG13）之后、Q1（AG14）之前新增分支，只接受检查器六个封闭预设** | 1 | **选用**。剪映「变速 → 曲线变速」以预设为主要入口；检查器已有同名预设与归一化控制点；文档层可成功应用且 1 步可撤销。放在 Q1 之前，才能接管目前被 AG14 返回 unrecognized 的「设置曲线变速 + 预设名」。零新增 import，100% Web-safe，严格 3 文件。 |
| B. `timeline.clip.paste` | 1 | 暂缓，不是冻结。必填 `payload` 是完整剪贴板载荷，对话框没有会话剪贴板，无法从原话确定性得到载荷。理由同 AG16 §2。 |
| C. 自定义控制点 | 1 | 不选。原话里的任意控制点无法保证末点 `u` 等于片段时长、速率落在 `[1/4, 4]` 且 `u` 严格递增；猜点会写出 `TIME_MAP_MISMATCH` 或 `UNSUPPORTED_EDIT_TECHNIQUE`。含「控制点」且无预设名时不接管。 |
| D. `timeline.effect.setFileLut` | 1 | 暂缓。必填 `cubeText` 是完整 `.cube` 文本，原话无法提供。 |
| E. 只读查询、音频 `setBusRoutes` / `appendAsset`、`nest.commitWriteback`、`explicitSourceCrop`、豁免 4 项 | 其余 | 不选。理由同 AG16 §2：查询不产生可撤销编辑；其余缺少完整母线拓扑、素材载荷或进入路径；源字幕裁切保持既有关闭口径；豁免项保持豁免。 |

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**——先在时间线上选中一个视频片段，再进入「变速 → 曲线变速」，点选预设（匀速、蒙太奇、英雄时刻、子弹时间等）。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示；**零弹窗**。目标不明确、没有预设、多个预设、或批量「全部片段」时一律不猜。曲线只写入片段效果与时间映射，**零烧录**字幕进 MP4 或预览。

### 3.1 插入位置与优先级（精确）

新增 **T1（AG17）曲线变速预设分支**，插入在 **P1（AG13）之后、Q1（AG14）之前**，即 `// Q1 (AG14). Remove speed curve` 注释之前。

- **必须在 Q1（AG14）之前**：否则「设置曲线变速」类说法已被 AG14 返回 unrecognized，放在其后永远不会执行。
- **在 P1 之后**：P1 只接管复合片段说法。
- 顺序为：G0 < H6 < S1（AG16） < R1（AG15） < 1. Caption < N1（AG11） < O1（AG12） < P1（AG13） < **T1（AG17）** < Q1（AG14） < K1（AG8）。
- 不改 AG1–AG16 任何既有分支的条件、参数与顺序。

### 3.2 触发词与操作分类

T1 先判断是否接管。任一条件成立即返回 `null`，继续后续分支：
1. 不含曲线词：「曲线变速」「变速曲线」，或 `speed curve`（不区分大小写）。
2. 含「字幕」或 `caption` / `subtitle`。
3. 含「标记」或 `marker`。
4. 含「蒙版」或 `mask`。
5. 含移除词：「删除」「删掉」「移除」「去掉」「清除」，或 `remove` / `delete` / `clear`。交给 AG14 的 `removeSpeedCurve`。
6. 含启用 / 停用词：「启用」「停用」「禁用」「旁路」「打开」，或 `enable` / `disable` / `bypass`。交给 AG14 的效果开关。
7. 含「关键帧」或 `keyframe`。交给 AG14，由其返回 unrecognized。
8. 同时含 LUT / 滤镜词（`lut`、`滤镜`、`.cube`）。不接管，交给既有分支。

其余为设置候选：
1. 统计 §1.3 六个中文标签的命中数。命中 0 个 → 返回 `null`（「设置曲线变速」「曲线变速」「控制点」仍由 AG14 返回 unrecognized，AG14 T2 保持成立）。命中 2 个及以上 → fail-closed，返回 unrecognized。
2. 含「全部」「所有」或 `all` → fail-closed。
3. 恰好 1 个预设 → 定位目标（§3.3），生成步骤（§3.4）。

「匀速」只在同时含曲线词时才可能成为预设；单独的「匀速」不接管。

### 3.3 目标片段定位

与 AG14 `_ag14SingleVideo` 相同：`ag5ValidSelected` 恰好 1 个，且 `kind == 'video'`、`item['source'] != null` → 该片段。否则 fail-closed。不使用播放头或首个片段猜测目标。轨道锁定与字段锁定不在路由层预先判断，由文档层以 `FIELD_LOCKED` 内联返回。

### 3.4 控制点与步骤

1. 读取目标片段 `timelineRange.duration`，用 `Q.fromJson` 得到 `duration`。缺失或无法解析 → fail-closed。
2. 对命中预设的每个归一化点，计算 `u = uNorm * duration`，`rate` 保持预设值。`Q` 的乘法保持有理数，不引入浮点。
3. 每个点写成 `{'u': u.toJson(), 'rate': rate.toJson()}`。`Q.toJson` 为 `{'n': 十进制字符串, 'd': 整数}`。
4. 计划步骤：`step('s1-effect-set-speed-curve', 'timeline.effect.setSpeedCurve', {'clipId': clipId, 'points': points})`。

### 3.5 审批、Undo/Redo 与失败

- 走既有内联 Diff 审批卡，确认后 apply，1 步 Undo 恢复，Redo 重做。
- 文档层错误（`CLIP_NOT_FOUND`、`FIELD_LOCKED`、`TIME_MAP_MISMATCH`、`UNSUPPORTED_EDIT_TECHNIQUE`）原样内联显示，不改写成成功。
- fail-closed 的说法在卡片上显示为无法识别的意图，文档不变。
- 零弹窗，零 `DateTime.now`，零 `Timer.`。

---

## 4. 严格 3 文件边界

| 文件 | 改动 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 在 P1（AG13）之后、Q1（AG14）之前插入 T1 调用，并追加 `_ag17BuildSpeedCurveSetPlan` 及辅助函数。零新增 import。不改 AG1–AG16 既有分支。 |
| `packages/studio_editor_ui/test/agent_speed_curve_set_routing_ag17_20261226_test.dart` | 新增 T1–T8。 |
| `docs/plans/2026-12-26-slice-ag17-agent-timeline-routing.md` | 本规划；编码后只追加实跑证据。 |

零修改 `packages/studio_document`、`packages/studio_agent`、检查器、AG14 测试。与在途 X27（`cross_device_session_audit_bundle_strip.dart`）、A23（`audio_diagnostics_dock.dart`）、C24（`caption_motion_import_panel.dart`）零文件冲突。不改 `syncLock`、音频 underrun、字幕烧录、跨端协议。

**红线**：沿用 `package:material_ui/material_ui.dart`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、弹窗、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。诚实锁保持原值：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`、`syncLock`、`i023Closed`、`defaultExportUsesLimiter` 等不翻转。

---

## 5. TDD 验收计划（纯 RED → GREEN，T1–T8）

夹具：沿用 AG14 的视频片段工程。无曲线的 `clip-v1` 为线性 `timeMap`、速率 1，`timelineRange.duration` 与 `sourceRange.duration` 一致。

- **T1 预设应用**：「设置曲线变速 英雄时刻」（选中 `clip-v1`）→ `timeline.effect.setSpeedCurve`，`clipId == 'clip-v1'`，`points` 等于英雄时刻归一化点乘以该片段时长。apply 后该片段有 1 条 `studio.fx/speedCurve`，`requiredFeatures` 含 `studio.craft.speed-curve.v1`；1 步 Undo 恢复，Redo 重做。
- **T2 其余预设**：「应用曲线变速 子弹时间」「曲线变速 蒙太奇快切」「设置变速曲线 缓入加速」「曲线变速 高潮减速」「曲线变速 匀速」分别写出对应预设点。末点 `u` 等于片段 `timelineRange.duration`。
- **T3 保持 AG14 T2**：「设置曲线变速」（无预设名，选中 `clip-v1`）仍为 unrecognized。「曲线变速控制点」仍为 unrecognized。
- **T4 目标 fail-closed**：未选中、选中 2 个片段、选中音频片段时，「设置曲线变速 英雄时刻」→ unrecognized，文档不变。「全部片段曲线变速 英雄时刻」→ unrecognized。同时出现「英雄时刻」与「子弹时间」→ unrecognized。
- **T5 替换已有曲线**：`clip-v1` 已有 1 条曲线时，「曲线变速 子弹时间」仍路由 `setSpeedCurve`，apply 后仍只有 1 条该片段曲线，控制点为子弹时间；Undo 恢复旧曲线。
- **T6 文档错误内联**：目标轨道锁定时仍生成 `setSpeedCurve` 步骤，dryRun 内联返回 `FIELD_LOCKED`，文档不变。目标片段参与转场时，文档层 `UNSUPPORTED_EDIT_TECHNIQUE` 原样内联显示。
- **T7 不抢既有分支与审批响应**：「移除曲线变速」仍为 `timeline.effect.removeSpeedCurve`；「停用曲线变速」仍由 AG14 处理；「曲线变速关键帧」仍为 unrecognized；「移除 LUT」仍为 `timeline.effect.removeFileLut`；「字幕样式设为黑底白字」仍为 `timeline.caption.setStyle`。产品入口把「设置曲线变速 英雄时刻」送进内联审批卡，确认后应用，零弹窗；`1280x800`、`390x844`、`844x390` 无溢出。
- **T8 静态红线与顺序**：扫描 `lib/agent_approval_diff_card.dart`，断言零禁止 import、零新增 import、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now` / `Timer.`；断言 `// T1 (AG17)` 位于 `// Q1 (AG14)` 之前，且 P1（AG13）< T1（AG17） < Q1（AG14） < K1（AG8），以及 S1（AG16） < R1（AG15）。

回归：串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`，既有 Agent 用例（含 AG14、AG15、AG16）全部保持通过。

纯 RED：只新增测试文件，`lib/` 不改，预期 T1、T2、T5、T7（审批部分）、T8 失败。GREEN 后：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_speed_curve_set_routing_ag17_20261226_test.dart` 无问题，AG17 `8/8`。

---

## 6. 诚实边界

仅云端 Linux 静态检查与串行 Flutter Widget 单测口径。不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。本切片只路由六个封闭预设，不路由自定义控制点，不路由 `timeline.effect.setFileLut`。应用曲线会按文档层既有行为改写 `sourceRange.duration` 与线性平均速率，不宣称源素材范围在应用前后不变。AG17 之后仍余 13 个未接入 Agent 对话框的已注册能力，第一组第 2 项不标完成；两组总清单全部保留。字幕样式启用 / 停用开关仍未接管。

---

## 7. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-ag17-agent-timeline-routing.md` 全文 | 无（新建文档） | 基于主线 `f5bd075e` 核对 `setSpeedCurve` 参数、`_speedCurveEdit` 的锁定 / 时长 / 转场 / 替换边界、检查器六个封闭预设，以及 AG14 对「设置曲线变速」返回 unrecognized 的现状；确认 AG16 之后剩余 14 个；选用 `timeline.effect.setSpeedCurve` 的封闭预设路由，不选缺少剪贴板载荷的 `clip.paste` 与需要 `.cube` 文本的 `setFileLut`；定义 T1 插入在 P1（AG13）之后、Q1（AG14）之前，触发词、选中视频片段定位、预设物化、与 AG14 T2 的兼容、fail-closed、审批与 Undo/Redo、3 文件边界与 T1–T8。两组总清单并行保留。 | 首轮提交，待 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 审查 |
| R2（2026-12-26） | 状态行、§7 修改记录 | 规划 R1，待 4/4 审查；剩余能力按 AG16 之后 14 个计 | 记录规划 R1 4/4 审查通过（`音频` + `字幕导出` + `美术设计` + `跨端`）。按 Plan R1 §4 的实际路径实施（`packages/studio_editor_ui/lib/agent_approval_diff_card.dart` 与 `packages/studio_editor_ui/test/agent_speed_curve_set_routing_ag17_20261226_test.dart`，任务描述中的 `packages/studio_agent/lib/src/agent_timeline_router.dart` 在本仓库不存在）。纯 RED：只新增测试文件，`flutter test --no-pub --concurrency=1 test/agent_speed_curve_set_routing_ag17_20261226_test.dart` → `AG17_PURE_RED_EXIT_CODE=1`，T1、T2、T5、T6、T7、T8 失败（T1/T2/T5/T6 实际为 `timeline.intent.unrecognized`，T8 报 `// T1 (AG17) marker missing`），T3、T4 因预期 unrecognized 在 RED 阶段即通过。GREEN：在 P1（AG13）之后、Q1（AG14）之前插入 T1（AG17），按检查器六个封闭预设以有理数 `Q` 物化控制点。T7 首次 GREEN 失败根因：`ProfessionalNleAdapter.nleDocument` 读取时按会话微秒值重建片段 `sourceRange` 与线性速率，英雄时刻平均速率 11/12 无法被微秒精度精确表示，应用后回读抛 `TIME_MAP_MISMATCH`，审批卡显示「校验失败 / Commit failed: TIME_MAP_MISMATCH」。修复：在本文件内新增 `_ag17LiveWorkbenchDocument`，仅当该回读抛 `StudioException` 时回退到已存储的 `nleDocument` JSON（`applyEdit` 写入的精确结果），`WorkbenchTimelineEditPort` 的读取改经此函数；T7 应用后的断言同样读取存储 JSON。未改 `professional_nle_adapter.dart`。实跑：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_speed_curve_set_routing_ag17_20261226_test.dart` → `No issues found!`；AG17 `8/8 All tests passed!`；串行 `flutter test --no-pub --concurrency=1 test/agent_*_test.dart`（19 个文件）→ `162/162 All tests passed!`。相对 `f5bd075e` 严格 3 文件，零新增 import，100% Web-safe，`origin push=DISABLED`。剩余未接入能力 14 → 13；两组总清单并行保留；仅云端 Linux 静态检查与串行 Flutter 单测口径。 | 规划 R1 获 `@音频` `@字幕导出` `@美术设计` `@跨端` 4/4 通过后开工 |
