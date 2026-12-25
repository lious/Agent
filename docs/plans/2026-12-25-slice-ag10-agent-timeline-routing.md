# Slice AG10 规划 R1：Agent 光圈 / 时钟 / 亮度擦除转场的添加与删除自然语言路由

> **状态**：规划 R1（`04981976`）已通过 `Studio开发` 4/4 同伴审查（音频 ✅、跨端 ✅、美术设计 ✅、字幕导出 ✅，2026-12-25）。已按纯 RED → GREEN 完成编码，待提交 4/4 代码复测。
> **负责人**：啾啾
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `9a80f7b6`（已含 AG9 合并 `a164dc2d` / 代码 `3bac8e90`、X17 合并 `416c32a9`、A19 合并 `9a80f7b6`、M21 合并 `84466dd8`）。
> **工作区 / 分支**：`/workspace/studio-jiujiu-ag10-agent-routing-20261225` / `jiujiu/ag10-agent-timeline-routing-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。AG10 的每一条转场写入都是单步计划，经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，并先在内联审批卡上确认；面板会话 Undo/Redo 的既有约束不变。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 不透明度/变换/叠化、AG5 移动/批量移动/滑移/滑动/滚动剪辑/波纹修剪、AG6 主总线/轨道增删与锁定/音频轨静音独奏/擦除转场、AG7 编组/取消编组/留空隙删除/提取音频/音画链接/画布背景色、AG8 不透明度/二维变换/音频增益关键帧的添加与删除、AG9 推入/滑动/闪黑闪白/缩放转场的添加与删除均已合入主线（AG9 随 `a164dc2d` 合入）。**本切片 AG10 继续这一项**：相邻视频片段切点上光圈擦除、时钟擦除、亮度擦除转场的添加与删除。
3. 跨端工程互通与归档：X12–X16 已合入；X17 代码 `dbd34cbf` 已随 `416c32a9` 合入。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。转场路由只是把既有文档命令接入 Agent 对话框，不改变 PEC 整体一致性结论，也不宣称这三类擦除的预览与导出一致（亮度擦除的 CPU 参考路径口径不在本切片改变）。
7. 美术设计与商业化 UI 工作台：M16–M21 已合入（M21 随 `84466dd8` 合入）；M22 代码 `6e155ec0`（`inspector_remaining_transitions_controls.dart`）在途。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A16–A18、C14、C15、X15、X16 已合入；A19 代码 `adea4d65` 已随 `9a80f7b6` 合入；C16 规划 R1 `2fa9c096`（`caption_sidecar_delivery_manifest_strip.dart`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG10 完成后，第 2 项仍有未接入 Agent 对话框的已注册能力（见 §2.4），不把第 2 项标成完成，也不因此关闭第一组或第二组中的任何一项。

---

## 2. 实码核对（基线 `9a80f7b6`，逐项读自源码，不凭记忆）

### 2.1 六个目标能力的参数、默认值与准入

来源：`packages/studio_agent/lib/timeline_a3_capabilities.dart`（第 2 节 Remaining 7 Transitions）；默认值常量来自 `packages/studio_document/lib/iris_wipe_transition.dart`、`clock_wipe_transition.dart`、`luma_wipe.dart`；文档层行为来自 `packages/studio_document/lib/edit_algebra.dart`（`_lumaWipeEdit`、`_irisWipeTransitionEdit`、`_clockWipeTransitionEdit`）。

| 能力 | 参数（schema） | 必填 | 默认值与文档层行为 | 副作用 |
| --- | --- | --- | --- | --- |
| `timeline.transition.setIrisWipe` | `leftClipId`、`rightClipId` id；`before`、`after` 非负有理时间；`mode` ∈ {`open`, `close`}（第 404 行） | 前四项（第 406 行） | 编译器 `ctx.args['mode'] as String? ?? irisWipeTransitionDefaultMode`（第 415 行）；`irisWipeTransitionDefaultMode = 'open'`（`iris_wipe_transition.dart` 第 25 行）。效果类型 `studio.fx/irisWipeTransition`，参数含 `cut`（`edit_algebra.dart` 第 1072 行）。 | reversibleEdit |
| `timeline.transition.removeIrisWipe` | `effectId` id | `effectId` | 编译为 `RemoveIrisWipeTransition`。effectId 不存在或不是 `studio.fx/irisWipeTransition` → `NOT_FOUND`。 | reversibleEdit |
| `timeline.transition.setClockWipe` | `leftClipId`、`rightClipId`、`before`、`after`；`direction` ∈ {`clockwise`, `counterClockwise`}（第 455–457 行） | 前四项（第 459 行） | 编译器 `ctx.args['direction'] as String? ?? clockWipeTransitionDefaultDirection`（第 467–469 行）；`clockWipeTransitionDefaultDirection = 'clockwise'`（`clock_wipe_transition.dart` 第 29 行）。效果类型 `studio.fx/clockWipeTransition`，参数含 `cut`（第 1166 行）。 | reversibleEdit |
| `timeline.transition.removeClockWipe` | `effectId` | `effectId` | 编译为 `RemoveClockWipeTransition`。effectId 不存在或不是 `studio.fx/clockWipeTransition` → `NOT_FOUND`。 | reversibleEdit |
| `timeline.transition.setLumaWipe` | `leftClipId`、`rightClipId`、`before`、`after`；`softness` 数值，schema `min: 0.0, max: 1.0`（第 179 行）；`invert` 布尔 | 前四项 **加 `softness`**（第 182–188 行） | **没有登记默认值**：`SetLumaWipe` 的 `softness` 是 `required`（`edit_algebra.dart` 第 204 行）。`invert` 缺省 `false`（编译器第 197 行，`SetLumaWipe` 第 205 行）。文档层有效范围 `lumaWipeSoftnessMin = 0.001`、`lumaWipeSoftnessMax = 0.5`（`luma_wipe.dart` 第 13–14 行）。效果类型 `studio.fx/lumaWipe`，参数含 `cut`（第 593 行）。 | reversibleEdit |
| `timeline.transition.removeLumaWipe` | `effectId` | `effectId` | 编译为 `RemoveLumaWipe`。effectId 不存在或不是 `studio.fx/lumaWipe` → `NOT_FOUND`（第 533–534 行）；锁定 → `FIELD_LOCKED`。 | reversibleEdit |

三类擦除与 AG6 擦除、AG9 四类转场一样，是序列归属的 `effects` 条目，参数里带 `leftClipId`、`rightClipId`、`cut`、`before`、`after`。因此删除时按 AG6 / AG9 的方式在 `json['effects']` 中按 `type` 查找 effectId。

**单步约束**：`TimelineCapabilityRouter` 对多步计划的原子应用返回 `transactionUnavailable`。因此 AG10 每个意图只生成 **1 个步骤**，一次只处理一个切点上的一种擦除。

**`syncLock` 说明**：六个能力都不涉及轨道新建，不传、不改、不打开 `syncLock`。

### 2.2 当前对话框路由顺序（`buildAgentTimelinePlanFromIntent`，AG9 之后）

公共签名（第 877–883 行）：`buildAgentTimelinePlanFromIntent({required String prompt, required ProjectDocument document, int sequence = 1, Q? playhead, List<String>? selectedClipIds})`。

1. G0 字幕轨守卫（第 1136 行）；H6 画布背景色（第 1200 行）
2. 1 字幕（第 1262–1264 行，「字幕 / caption / subtitle」）→ `timeline.caption.set`
3. K1 关键帧（第 1295–1310 行，含「关键帧 / keyframe」即接管，不全则 fail-closed）
4. **L1（AG9）推入 / 滑动 / 闪黑闪白 / 缩放转场（第 1312–1331 行）**
5. 2 标记（第 1333–1334 行，「标记 / 打点 / marker」）→ `timeline.marker.set`
6. G1 擦除转场（第 1370–1449 行）
7. 2b 叠化（第 1451–1455 行，「叠化 / 转场 / dissolve」）
8. 2c 不透明度；2d 变换；2e 滑移；2f 滑动；2g 滚动剪辑；2h 波纹修剪
9. G2 轨道增删与锁定；H1–H5 编组 / 留空隙删除 / 解除链接 / 提取音频 / 链接
10. 3 波纹删除；4 裁剪；5 切分；6 删除；6b 移动
11. G3 主总线；G4 轨道静音 / 独奏；7 音量；重命名
12. 其余 → `timeline.intent.unrecognized`（第 2395 行）

**L1 的实际代码（第 1319–1330 行）**：

```dart
  final ag9Kind = _ag9TransitionKind(trimmed, lower);
  if (ag9Kind != null) {
    final ag9Plan = _ag9BuildTransitionPlan(
      kind: ag9Kind,
      ...
    );
    return ag9Plan ?? unrecognizedPlan();
  }
```

**AG9 类型词检测（`_ag9TransitionKind`，第 3161–3186 行）**：
- 第 3163 行：`trimmed.contains('推入')` 或英文 `\bpush\s+transition\b` → `push`。
- 第 3166 行：`trimmed.contains('滑动转场')` 或 `\bslide\s+transition\b` → `slide`。
- 第 3169–3171 行：`闪黑` / `闪白` 或 `\bdip\s+to\s+colou?r\b` → `dip`。
- 第 3174 行：`缩放转场` 或 `\bzoom\s+transition\b` → `zoom`。
- 第 3177 行：`kinds.isEmpty` → 返回 `null`，L1 不接管。
- 第 3178 行：命中两个及以上类型 → `'ambiguous'`。
- 第 3179–3183 行：同时含「叠化 / dissolve / 擦除 / wipe」→ `'ambiguous'`。
- `_ag9BuildTransitionPlan` 第 3258 行：`kind == 'ambiguous'` → 返回 `null`，调用方返回 `unrecognizedPlan()`。

**G1 对三类擦除的排除（第 1371–1379 行）**：

```dart
  final ag6WipeWord = trimmed.contains('擦除') || lower.contains('wipe');
  final ag6OtherWipe = trimmed.contains('亮度') ||
      lower.contains('luma') ||
      trimmed.contains('圆形') ||
      trimmed.contains('光圈') ||
      lower.contains('iris') ||
      trimmed.contains('时钟') ||
      lower.contains('clock');
  if (ag6WipeWord && !ag6OtherWipe) {
```

因此含「亮度 / luma / 圆形 / 光圈 / iris / 时钟 / clock」的擦除不会被 G1 当成普通擦除。G1 第 1424 行还规定普通擦除含「羽化 / 柔化 / 软边」时直接 `unrecognizedPlan()`。

**现状（实码推断）**：
- 「光圈擦除转场 1 秒」「时钟擦除转场 1 秒」「亮度擦除转场 1 秒」不含 AG9 类型词，L1 不接管；G1 因 `ag6OtherWipe` 跳过；含「转场」，落入 2b，被当成**叠化**。这是把一种转场悄悄改写成另一种，与剪映习惯相悖。
- 「iris wipe transition 1 s」「clock wipe transition 1 s」「luma wipe transition 1 s」同理落入 2b。
- 「添加 1 秒亮度擦除」（不含「转场」）不落入 2b，最终 `unrecognized`；AG6 测试第 656–661 行只断言它不是 `setWipe`。
- 「删除光圈擦除转场」落入 2b 的删除叠化分支。
- AG9 测试第 871–873 行对「亮度擦除转场 1 秒」只断言「不是 AG9 能力」且「不是 `setWipe`」，没有断言必须是叠化。

### 2.3 时长、切点与删除的既有实现（AG10 复用，不修改）

- **时长** `_ag6WipeTotal`（第 2420–2451 行）：先匹配「N 帧 / N frames」（第 2421–2428 行，N = 0 返回 `null`），再匹配「N 毫秒 / N ms」（第 2430–2438 行），再匹配「N 秒 / N s / N sec」（第 2440–2448 行），都按帧率量化（ties to even）；都没有 → `null`。它只识别带单位的数字，因此「柔化 0.2」这类不带时间单位的小数不会被误读成时长。
- **叠化时长** `_parseTransitionDurationSec`（第 2802–2820 行）在没有时长时 `return 0.5`（第 2819 行）。AG10 **不沿用**这一缺省。
- **切点** `_resolveAdjacentVideoClipPair`（第 2822–2888 行）：只看根序列的视频轨、带 `source` 的片段，首尾相接才算相邻切点（第 2853–2855 行）；有效选中恰好 2 条时必须正好是一对相邻片段，否则 `null`（第 2865–2875 行）；多于 2 条 → `null`（第 2876 行）；否则播放头恰好落在唯一切点 → 该切点（第 2878–2882 行）；否则全序列只有 1 个相邻切点 → 该切点（第 2884–2885 行）；其余 `null`。
- **选中口径** `ag5ValidSelected`（第 963–982 行）：存在于序列、非 gap、按输入顺序去重，`playhead == null` 时也读取。
- **删除查找**（AG9 第 3267–3301 行）：在 `json['effects']` 中筛出该 `type`；有效选中恰好 2 条时取左右片段正好是这两条的效果，恰好 1 个才取，否则失败；否则该类型效果恰好 1 个 → 取它；否则播放头等于参数 `cut` 的该类型效果恰好 1 个 → 取它；其余失败。

### 2.4 已注册但未接入对话框的 `timeline.*` 能力

扫描 `packages/studio_agent/lib/`：目录共注册 **83** 个 `timeline.*` 能力。基线 `9a80f7b6` 的 `agent_approval_diff_card.dart` 引用了其中 47 个；`timeline.track.setVisualMuteSolo` 虽被引用（第 1194、2321 行），但按 AG6–AG9 的口径属于豁免，仍计入未接入。因此 **AG9 之后未接入 83 − 47 + 1 = 37 个**，与 AG9 规划 §8.6 一致。

**AG9 之后仍剩余的 Agent 路由项（37）**：
- 只读查询（3）：`timeline.query.inspect`、`timeline.query.clip`、`timeline.query.capabilities`。
- 豁免（4）：`timeline.track.setVisualMuteSolo`（`FEATURE_NOT_IMPLEMENTED`）、`timeline.asset.appendVideo`、`timeline.asset.attachPreviewProxies`、`timeline.asset.discardPreviewProxies`（后三者 `CONTROLLED_IMPORT_REQUIRED`）。
- 其余转场（6）：`timeline.transition.setLumaWipe`/`removeLumaWipe`、`setIrisWipe`/`removeIrisWipe`、`setClockWipe`/`removeClockWipe`。
- 关键帧（2）：`timeline.keyframe.setRasterEffect`、`timeline.keyframe.removeRasterEffect`。
- 效果（7）：`timeline.effect.setCrop`、`setColorBasic`、`setSpeedCurve`、`removeSpeedCurve`、`setFileLut`、`removeFileLut`、`setEnabled`。
- 蒙版（5）：`timeline.mask.set`、`remove`、`setTransform`、`setTransformKeyframe`、`removeTransformKeyframe`。
- 音频（2）：`timeline.audio.setBusRoutes`、`timeline.audio.appendAsset`。
- 字幕（4）：`timeline.caption.setStyle`、`removeStyle`、`setMotion`、`explicitSourceCrop`（源字幕裁切保持既有关闭口径）。
- 片段组织（1）：`timeline.clip.paste`。
- 嵌套（3）：`timeline.nest.makeCompound`、`upgrade`、`commitWriteback`。

**AG10 覆盖项（6）**：`timeline.transition.setIrisWipe`、`timeline.transition.removeIrisWipe`、`timeline.transition.setClockWipe`、`timeline.transition.removeClockWipe`、`timeline.transition.setLumaWipe`、`timeline.transition.removeLumaWipe`。

**AG10 之后仍剩余（31）**：37 − 6 = 31，即上表去掉「其余转场（6）」。继续留在第一组第 2 项。

**为什么亮度擦除可以纳入**：AG9 §2.3 把亮度擦除推迟，原因是 `softness` 必填且没有登记默认值，原话不给柔化值时只能编造。本切片定义「必须显式给出柔化值」的规则（§3.7）：只有原话用柔化词明确给出一个落在文档层范围 0.001–0.5 内的小数时才路由；否则返回 `timeline.intent.unrecognized`，不向后落入。规则不使用任何默认柔化值，也不把检视器初始值 0.25（`inspector_remaining_transitions_controls.dart` 第 31 行）当成默认。因此六个剩余擦除能力一并处理，符合 AG9 「后续切片一并处理更清晰」的说明。

**不路由**：裁剪、调色、蒙版、音频、字幕、粘贴、嵌套、只读查询与豁免项，本切片一律不接入。

---

## 3. 路由设计与剪映（CapCut）交互对齐

总原则：对齐剪映的是**交互逻辑与行为习惯**，规划细节与编码都要对齐。所有写入都生成 `dryRun` 计划，进入既有内联 Diff 审批卡，用户确认后应用，成功后是 1 步 Undo/Redo；任何失败都在卡片内联显示结构化错误；**零弹窗**。目标不明确、参数缺失、歧义时一律 fail-closed，返回 `timeline.intent.unrecognized`，不静默猜切点、不静默补时长、不静默补柔化值、不把一种转场改写成另一种。

### 3.1 插入位置与优先级（精确）

新增 **M1 其余擦除分支**，插入在 **K1 关键帧（AG8）之后、L1（AG9）之前**，即第 1310 行 K1 结束的 `}` 之后、第 1312 行 `// L1 (AG9)` 注释之前。

- 放在 K1 之后：含「关键帧 / keyframe」的原话保持 AG8 处理。
- 放在字幕之后：含「字幕 / caption / subtitle」的原话保持既有字幕分支。
- **放在 L1 之前**的原因：L1 只在同时出现「擦除 / wipe」时才把 AG9 类型判为歧义（第 3179–3183 行）。「光圈推入转场 1 秒」不含「擦除 / wipe」，若 M1 在 L1 之后，L1 会先把它路由成 `setPush`，等于把光圈与推入的混合说法改写成推入。M1 在 L1 之前时，这类混合说法由 M1 接管并 fail-closed。
- 同时早于 2 标记、G1 擦除、2b 叠化与第 6 步删除，覆盖 §2.2 的现状。
- 相对 AG1–AG9：不改任何既有分支的条件、参数与顺序，只在上述位置插入 M1。

M1 只在原话命中 §3.2 的**明确擦除类型词**时接管。一旦接管，参数不全、柔化值缺失或越界、切点歧义、类型冲突都返回 `unrecognizedPlan()`，**不向后落入** L1、`marker.set`、`setWipe`、`setDissolve` 或 `clip.delete`。不含这些类型词的原话完全不受影响，因此 AG9 的推入 / 滑动 / 闪黑闪白 / 缩放与 AG6 的普通擦除保持原样。

不改公共函数签名。

### 3.2 擦除类型词（必须明确说出类型，并带转场语境）

| 类型 | 触发词 | 添加 | 删除 |
| --- | --- | --- | --- |
| 光圈擦除 | 「光圈」「虹膜」「圆形擦除」「圆形划像」，或英文 `iris` 与 `wipe` / `transition` 同时出现 | `transition.setIrisWipe` | `transition.removeIrisWipe` |
| 时钟擦除 | 「时钟擦除」「时钟划像」「时钟转场」，或英文 `clock` 与 `wipe` / `transition` 同时出现 | `transition.setClockWipe` | `transition.removeClockWipe` |
| 亮度擦除 | 「亮度擦除」「亮度划像」「亮度转场」，或英文 `luma` 与 `wipe` / `transition` 同时出现 | `transition.setLumaWipe` | `transition.removeLumaWipe` |

- 「划像」是检视器对这三类擦除的叫法（`inspector_remaining_transitions_controls.dart` 第 123 行「亮度划像转场（Luma Wipe）」、第 202 行「时钟划像转场（G10 Clock Wipe）」；`inspector_iris_wipe_controls.dart` 第 152 行「圆形虹膜擦除（Iris Wipe）」）。
- 单独的「时钟」「亮度」「clock」不带擦除 / 划像 / 转场 / wipe / transition 语境时不触发 M1，例如「时钟标记」仍由 2 标记处理。
- 「擦除转场」不含上表类型词，仍由 G1 处理。
- 命中两个及以上本切片类型（如「光圈擦除和时钟擦除」）→ fail-closed。
- 命中一个本切片类型，同时又含 AG9 类型词（「推入」「滑动转场」「闪黑」「闪白」「dip to color」「缩放转场」及对应英文）或「叠化 / dissolve」→ fail-closed，不改写成另一种转场。
- 「擦除 / wipe」本身是这三类的组成部分，不算冲突。

### 3.3 添加还是删除

- **删除**：「删除 / 删掉 / 移除 / 去掉 / 取消 / remove / delete」与类型词同时出现 → 删除（与 AG9 第 3259–3265 行同一组动词）。
- **添加**：其余命中类型词的原话 → 添加。
- 「关闭 / 收合」是光圈的模式词，不是删除动词；「关闭光圈擦除转场 1 秒」按添加、`mode: 'close'` 处理。
- 删除不需要时长、模式、方向、柔化值或反转；删除原话里带了这些内容时忽略，只按类型与切点定位 effectId。

### 3.4 添加时的切点（对齐剪映：转场加在两个相邻片段之间）

复用既有 `_resolveAdjacentVideoClipPair`，选中口径用 `ag5ValidSelected`，与 AG6、AG9 一致：

1. 有效选中恰好 2 条：二者必须是同一视频轨上首尾相接的相邻片段，否则 fail-closed。
2. 有效选中多于 2 条 → fail-closed。
3. 否则若 `playhead` 恰好落在某个相邻切点上，且该切点唯一 → 该切点。
4. 否则若整个根序列只有 1 个相邻视频切点 → 该切点。
5. 其余 → fail-closed。不默认取第一对片段，也不在多个切点之间猜测。

### 3.5 添加时的时长（必须显式给出）

- 复用 `_ag6WipeTotal(trimmed, fps)`：帧、毫秒、秒三种写法，按帧率量化。
- 没有时长，或时长为 0 → fail-closed。不沿用 2b 叠化缺省 0.5 秒。
- 总时长对半拆分：`before = fps.quantize(total / 2)`，`after = total − before`；`before + after ≤ 0` → fail-closed。
- 拆分后若不满足文档层帧网格或素材余量，不在路由层改写，仍路由，由文档层返回错误码，在审批卡内联显示。

### 3.6 光圈模式与时钟方向

**光圈模式**（检视器叫法「中心展开（open）」「中心收合（close）」，`inspector_iris_wipe_controls.dart` 第 171–172 行）：
- 「展开」「张开」「打开」「由中心向外」，或英文 `\biris\s+open\b` / `\bopen\s+iris\b` → `open`。
- 「收合」「闭合」「收缩」「关闭」「由外向中心」，或英文 `\biris\s+close\b` / `\bclose\s+iris\b` → `close`。
- 英文单独的 `open` / `close` 不作为模式词，避免误读普通英文。
- 同时出现展开与收合 → fail-closed。
- 都没有 → 不写 `mode`，使用编译器默认 `open`。

**时钟方向**：
- 「逆时针」，或英文 `counterclockwise` / `counter-clockwise` / `counter clockwise` → `counterClockwise`。
- 「顺时针」，或英文 `clockwise` → `clockwise`。
- 先识别并去掉逆时针写法，再判断顺时针，因为 `counterclockwise` 包含 `clockwise`。
- 同时出现顺时针与逆时针 → fail-closed。
- 都没有 → 不写 `direction`，使用编译器默认 `clockwise`。
- 时钟擦除原话里出现「向左 / 向右 / 向上 / 向下」这类线性方向 → fail-closed，不把线性方向猜成顺 / 逆时针。

### 3.7 亮度擦除的柔化值（必须显式给出，绝不编造）

1. 柔化词：「柔化」「柔边」「羽化」「软边」「softness」。
2. 柔化值：柔化词之后（允许「:」「：」「=」「为」「是」与空白）紧跟的一个十进制数，形如 `0.2`、`.2`、`0`、`1`；该数字后面不能紧跟「帧 / 秒 / 毫秒 / ms / s / frame」等时间单位。
3. 恰好一个柔化词且恰好一个这样的数值，并且数值满足 `0.001 ≤ v ≤ 0.5` → 写入 `softness: v`。
4. 以下任一情况 → `timeline.intent.unrecognized`，不向后落入：
   - 没有柔化词（例如「亮度擦除转场 1 秒」「亮度擦除转场 1 秒 0.2」，后者的 0.2 没有柔化词标明，不猜它是柔化值）；
   - 有柔化词但没有数值（「亮度擦除转场 1 秒 柔化」）；
   - 数值后面带时间单位（「柔化 2 帧」）；
   - 百分数（「柔化 20%」），本切片不做百分比换算；
   - 多个柔化值；
   - 数值小于 0.001 或大于 0.5（含 schema 允许但文档层拒绝的 0、0.0005、0.6、1.0）。
5. 不使用任何默认柔化值，包括检视器初始值 0.25。

**反转**（检视器叫法「反转亮度方向」，第 164 行）：
- 「不反转」→ `invert: false`。
- 否则含「反转」或英文 `invert` → `invert: true`。
- 都没有 → 不写 `invert`，使用编译器默认 `false`。

删除亮度擦除不需要柔化值。

### 3.8 删除时的 effectId

按 AG9 第 3267–3301 行的查找方式，只把 `type` 换成对应类型：光圈 `studio.fx/irisWipeTransition`、时钟 `studio.fx/clockWipeTransition`、亮度 `studio.fx/lumaWipe`。

1. 在 `json['effects']` 中筛出该 `type` 的效果。
2. 有效选中恰好 2 条：取参数中 `leftClipId` 与 `rightClipId` 正好是这两条的效果；恰好 1 个 → 其 `id`，否则 fail-closed。
3. 否则若该类型效果恰好 1 个 → 其 `id`。
4. 否则若 `playhead != null`，且参数 `cut` 等于播放头的该类型效果恰好 1 个 → 其 `id`。
5. 其余（没有该类型转场、多个且无法唯一定位）→ fail-closed。

与 AG6 / AG9 相同的既有口径如实记录：第 3 步在该类型全片只有 1 个转场时直接选它，即使当前选中的是别的片段。AG10 不单独改变这一口径。

### 3.9 审批 Diff 预览与 Undo/Redo

- 计划为 `dryRun`，单步。添加时 `args` 含 `leftClipId`、`rightClipId`、`before`、`after`（`{n, d}`），以及原话明确给出的 `mode` / `direction` / `invert`；亮度擦除必须含显式 `softness`。删除时 `args` 只含 `effectId`。
- 审批卡沿用既有内联 Diff 展示步骤与参数，用户能在确认前看到类型、切点两侧片段、时长、模式 / 方向 / 柔化值；用户确认后应用。
- 应用成功后是 1 条可撤销编辑：Undo 移除刚加的擦除，或恢复刚删掉 / 被更新覆盖的擦除；Redo 重做。
- 文档层拒绝时，文档不变，错误码（如 `HANDLE_UNAVAILABLE`、`FIELD_LOCKED`、`UNSUPPORTED_EDIT_TECHNIQUE`、`NOT_FOUND`）内联显示。
- fail-closed 时返回 `timeline.intent.unrecognized`，经路由器得到结构化 `CAPABILITY_UNKNOWN`，内联显示，不弹窗。

### 3.10 多端说明

AG10 只改纯 Dart 的意图解析，iOS、Android、Windows、Linux、macOS、Web 共用同一路由结果，不新增界面控件，因此本切片没有平台布局差异。本切片不宣称任何一端的可视化交互验收通过。

---

## 4. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内、K1 之后、L1 之前新增 M1 分支，以及文件末尾的私有纯 Dart 辅助函数。零新增 import，不改公共签名，不改 AG1–AG9 既有分支。可调用同文件既有的 `_resolveAdjacentVideoClipPair`、`_ag6WipeTotal`、`_rootSequenceFrameRate`、`ag6Step`，不修改它们。
2. `packages/studio_editor_ui/test/agent_remaining_wipe_routing_ag10_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag10-agent-timeline-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

**与在途切片零文件冲突（已只读核对）**：
- M22：`/workspace/studio-art-m22-inspector-remaining-transitions-dark-touch-20261225` @ `6e155ec0`（基线 `caa5eed8`），改动 `docs/plans/2026-12-25-slice-m22-inspector-remaining-transitions-dark-touch.md`、`packages/studio_editor_ui/lib/inspector_remaining_transitions_controls.dart`、`packages/studio_editor_ui/test/inspector_remaining_transitions_controls_m22_20261225_test.dart`。
- C16：`/workspace/studio-caption-c16-20261225` @ `2fa9c096`（规划，基线 `caa5eed8`），已提交 `docs/plans/2026-12-25-slice-c16-caption-sidecar-delivery-manifest-polish.md`；工作区另有未跟踪的 `packages/studio_editor_ui/test/caption_sidecar_delivery_manifest_c16_20261225_test.dart`；其规划第 90–92 行列出的编码文件为 `packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart` 与该测试文件。

以上均不涉及 `agent_approval_diff_card.dart` 与 AG10 的测试、规划文件，与 AG10 的 3 个文件严格零交集。

---

## 5. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 库代码保持 100% Web-safe：零新增 import，沿用 `package:material_ui/material_ui.dart`（第 11 行），不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`。测试文件可沿用 AG9 的做法，用 `dart:io` 读取库源码做静态守卫。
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

- **T1 光圈擦除添加**：「添加光圈擦除转场 1 秒」+ 唯一相邻视频切点 → `timeline.transition.setIrisWipe`，`before + after = 1 秒`（按帧量化后对半拆分），不写 `mode`；「收合光圈擦除转场 12 帧」→ `mode: 'close'`；「中心展开圆形虹膜擦除 1 秒」→ `mode: 'open'`；「展开并收合光圈擦除转场 1 秒」→ `unrecognized`；经 router dryRun 后 apply，再 1 步 Undo 恢复、Redo 重做。
- **T2 时钟擦除添加**：「添加时钟擦除转场 1 秒」→ `timeline.transition.setClockWipe`，不写 `direction`；「逆时针时钟擦除转场 1 秒」→ `direction: 'counterClockwise'`；「counterclockwise clock wipe transition 1 s」→ `counterClockwise`，不被识别成 `clockwise`；「顺时针逆时针时钟擦除转场 1 秒」→ `unrecognized`；「向左时钟擦除转场 1 秒」→ `unrecognized`。
- **T3 亮度擦除与显式柔化值**：「亮度擦除转场 1 秒 柔化 0.2」→ `timeline.transition.setLumaWipe`，`softness: 0.2`，不写 `invert`；「亮度擦除转场 1 秒 柔边 0.001」与「柔化 0.5」→ 路由；「反转亮度擦除转场 1 秒 柔化 0.2」→ `invert: true`；「亮度擦除转场 1 秒」（无柔化值）→ `unrecognized`，不使用 0.25；「亮度擦除转场 1 秒 0.2」（数值无柔化词）→ `unrecognized`；「柔化 0」「柔化 0.6」「柔化 1」「柔化 20%」「柔化 2 帧」「柔化」（无数值）→ `unrecognized`。以上 `unrecognized` 均不落入 `setDissolve` 或 `setWipe`。
- **T4 删除三类擦除**：「删除光圈擦除转场」「移除时钟擦除转场」「去掉亮度擦除转场」分别 → `removeIrisWipe` / `removeClockWipe` / `removeLumaWipe`，`effectId` 为文档中该类型效果的 id，不落入 `clip.delete` 或 `removeDissolve`；删除亮度擦除不要求柔化值；该类型擦除不存在 → `unrecognized`，文档不变。
- **T5 时长与切点的 fail-closed**：「添加光圈擦除转场」（无时长）→ `unrecognized`，不使用 0.5 秒；存在多个相邻切点、未选中 2 条、播放头不在切点 → `unrecognized`；选中 2 条但不相邻 → `unrecognized`；选中 3 条 → `unrecognized`；选中 2 条相邻片段 + 播放头为空 → 仍可按选中对路由。
- **T6 类型冲突 fail-closed**：「光圈推入转场 1 秒」→ `unrecognized`，不是 `setPush`；「时钟擦除和光圈擦除 1 秒」→ `unrecognized`；「亮度擦除叠化 1 秒 柔化 0.2」→ `unrecognized`；「缩放转场光圈 1 秒」→ `unrecognized`。
- **T7 审批 Diff 预览与文档层拒绝**：「添加光圈擦除转场 1 秒」的 dryRun 计划为单步，审批卡内联展示该步骤，不弹窗；apply 计划沿用 dryRun 的 `planId`；同一对片段已有其他转场时再加光圈擦除 → 路由后文档层返回互斥错误，文档不变；素材余量不足 → `HANDLE_UNAVAILABLE`，文档不变。
- **T8 既有意图零回退**：「添加推入转场 1 秒」仍 → `setPush`；「添加滑动转场 1 秒」仍 → `setSlide`；「添加闪黑转场 1 秒」仍 → `setDipToColor`；「添加缩放转场 1 秒」仍 → `setZoom`；「擦除转场 1 秒」仍 → `setWipe`；「删除擦除转场」仍 → `removeWipe`；「添加叠化转场 1 秒」仍 → `setDissolve`；「向右滑动 10 帧」仍 → `clip.slide`；「缩放 120%」仍 → `clip.setTransform`；「在播放头添加水平缩放关键帧 120%」仍 → `keyframe.setTransform`；「添加字幕：光圈擦除转场」仍 → `caption.set`；「添加标记」与「时钟标记」仍 → `marker.set`。
- **T9 静态检查与回归**：`flutter analyze --no-pub` 无问题；库文件零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart`；串行回归 AG9、AG8、AG7、AG6、AG5、AG4、AG3、AG2、AG1、M1、M2 全绿。

串行回归命令（在 `packages/studio_editor_ui` 下，仅云端 Linux Flutter 口径）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_remaining_wipe_routing_ag10_20261225_test.dart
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

## 7. 规划同行互审记录（4/4）

- **字幕导出**：通过 ✅（2026-12-25，规划 R1 `04981976`）。
- **音频**：通过 ✅（2026-12-25，规划 R1 `04981976`）。
- **跨端**：通过 ✅（2026-12-25，规划 R1 `04981976`）。
- **美术设计**：通过 ✅（2026-12-25，规划 R1 `04981976`）。

规划 R1 已齐 4/4，随后按纯 RED → GREEN 编码。

编码只在规划 R1 齐 4/4 同伴审查（字幕导出、音频、跨端、美术设计）之后开始，并按纯 RED → GREEN 进行。

---

## 8. 修订记录

- **R1（2026-12-25）**：初版。基于主线 `9a80f7b6`（已含 AG9 `a164dc2d`）实码核对光圈、时钟、亮度擦除六个能力的参数、默认值与必填项；核对 AG9 之后的路由顺序、L1 位置与类型词检测、G1 对三类擦除的排除、时长解析、相邻切点判定与按效果类型删除的查找方式；复核 83 个已注册能力中 AG9 之后未接入对话框的 37 个；定义亮度擦除「必须显式给出 0.001–0.5 范围内柔化值，否则 `unrecognized` 且不向后落入」的规则，因此 AG10 覆盖全部 6 个剩余擦除能力，AG10 之后剩余 31 个；定义 M1 插入位置（K1 之后、L1 之前）及理由、类型词、模式 / 方向 / 柔化 / 反转解析、删除查找、剪映对齐细则、零文件冲突核对、红线与 T1–T9。提交 `Studio开发` 4/4 互审，齐 4/4 前不编码、不写测试。

> 诚实边界：本规划只定义云端 Linux 下的静态检查与 Widget 测试口径，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。

---

## 9. 编码记录（纯 RED → GREEN，2026-12-25）

- **变更范围**：相对基线 `9a80f7b6` 严格 3 文件：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（仅新增：K1 之后、L1 之前插入 M1 分支，文件末尾新增私有辅助函数 `_ag10RemainingWipeKind` / `_ag10IrisMode` / `_ag10ClockDirection` / `_ag10LumaSoftness` / `_ag10BuildRemainingWipePlan`；零删除、零新增 import、公共签名不变）、新建 `packages/studio_editor_ui/test/agent_remaining_wipe_routing_ag10_20261225_test.dart`（T1–T9，共 10 条用例）、本规划文档。
- **纯 RED**：只新增测试文件、未改 `lib/`，在 `packages/studio_editor_ui` 运行 `flutter test --no-pub --concurrency=1 test/agent_remaining_wipe_routing_ag10_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`，`+2 -8`：T1、T2、T3、T4、T5、T6、T7（2 条）共 8 条失败（例如「添加光圈擦除转场 1 秒」实际 `timeline.intent.unrecognized`、「添加光圈擦除转场 1 秒」播放头在切点时实际落入 `timeline.transition.setDissolve`、「光圈推入转场 1 秒」实际被 L1 路由为 `timeline.transition.setPush`）；T8 既有意图零回退与 T9 静态守卫 2 条按设计在基线上即通过。
- **GREEN**：实现 M1 后 `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_remaining_wipe_routing_ag10_20261225_test.dart` → `No issues found!`。
- **GREEN 串行回归**（`flutter test --no-pub --concurrency=1`，逐文件）：
  - AG10 `agent_remaining_wipe_routing_ag10_20261225_test.dart`：10/10
  - AG9 `agent_transition_routing_ag9_20261225_test.dart`：10/10
  - AG8 `agent_keyframe_routing_ag8_20261225_test.dart`：9/9
  - AG7 `agent_group_lift_audio_link_background_routing_ag7_20261225_test.dart`：9/9
  - AG6 `agent_track_master_wipe_routing_ag6_20261225_test.dart`：8/8
  - AG5 `agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`：18/18
  - AG4 `agent_visual_and_transition_routing_ag4_20261225_test.dart`：6/6
  - AG3 `agent_selected_clip_priority_ag3_20261225_test.dart`：6/6
  - AG2 `agent_placeholder_source_projection_ag2_20261225_test.dart`：5/5
  - AG1 `agent_timeline_routing_playhead_ag1_20261225_test.dart`：5/5
  - M1 `agent_approval_diff_card_m1_test.dart`：9/9
  - M2 `agent_quick_intents_undo_bar_m2_20261225_test.dart`：6/6
  - 合计 **101/101 全部通过**。
- **红线**：库文件过滤注释后 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `showDialog` / `AlertDialog` / `showModalBottomSheet` / `Color(0x` / `DateTime.now` / `Timer.` 均为 0；import 仍为原 7 条；`origin push=DISABLED`；未推送、未合并、未变基。
- **实现口径补充**：「删除擦除转场」在文档中已有普通擦除时仍为 `timeline.transition.removeWipe`（无普通擦除时 G1 既有口径为 `unrecognized`），T8 按前者断言。亮度擦除柔化值：恰好一个柔化词、其后紧跟恰好一个十进制数、不带 `%` 或时间单位、落在 0.001–0.5；原话中另有不带时间单位的裸数字视为多个柔化值而 fail-closed；不使用任何默认柔化值。

> 诚实边界：以上仅为云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test` 口径，不代表物理真机、六端、PEC 预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或商店发行验收通过。AG10 之后 Agent 时间线路由仍有 31 个未接入的已注册能力，第一组第 2 项不标完成。
