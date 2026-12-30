# 组 B 规划：专业工作台链接音视频对 Slip / Roll / Slide 对齐与 `slideSelected` 源入点修正（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `97f09b6fd0787eb6994e9cbd7d3e39148524bb5b`（I-007 Step 2 落地 + `HANDOFF.md`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`NLE` = `packages/studio_nle_ops/lib/src`，`NLETEST` = `packages/studio_nle_ops/test`，`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`TEST` = `packages/studio_editor_ui/test`。

---

## 一、现状核查（按 `97f09b6f` 只读实测）

1. **Slip / Roll / Slide 字段级反转已在文档层完成（非本切片目标）**：
   - ADR 0128（`docs/adr/0128-i006-sync-lock-and-slip-invert.md:13`）已在 `DOC/field_invert.dart:46, 150, 177` 落地 `SlipClip`、`RollCut`、`SlideClip` 字段级反转，并由 `packages/studio_document/test/field_invert_slip_roll_slide_test.dart:147-321`（6 项测试）覆盖。
2. **专业工作台 Slip / Roll / Slide 对链接音视频对存在 3 处正确性缺口**：
   - 专业工作台的步进与边缘拖拽（`UI/professional_nle_adapter.dart:1353-1374, 1419-1438, 1532-1555`）走 `NleEngine`（`NLE/editorial_apply.dart:82-171`），而非文档层 `DOC/persistent_audio.dart:315-472, 582-588`。
   - `NLE/editorial_apply.dart` 中 `_rippleTrim` 已通过 `op.includeLinks` 与 `_linkMembers(d, primary.clip)` 联动链接伙伴（`:15-17`），但 `_slipClip`（`:119-127`）、`_rollEdit`（`:82-117`）、`_slideClip`（`:129-171`）均只改传入的单个/单轨片段：
     - **Slip**：对视频片段做 `+0.5s` Slip 时，视频 `sourceRange.start` 变为 `1/2`，但链接音频仍停在 `0/1`，且因 `project_semantics.dart:387-390` 只校验时间线起点而不校验源起点，**无报错导致静默音画不同步**；
     - **Roll**：对链接对做 `+0.5s` Roll 时，只改视频轨、音频轨未联动，直接被 `ProjectDocument.fromJson` 以 **`LINK_OFFSET_MISMATCH`** 拒绝；
     - **Slide**：对链接对做 `+0.5s` Slide 时，只改视频轨、音频轨未联动，同样以 **`LINK_OFFSET_MISMATCH`** 失败。
3. **桌面壳 `slideSelected` 漏改右侧相邻片段 `sourceInUs`**：
   - `UI/workbench_session.dart:4388-4441` 的 `slideSelected` 在 `:4434-4435` 仅修改右侧相邻片段的 `startUs: c.startUs + d` 与 `durationUs: c.durationUs - d`，未同步推进 `sourceInUs`（应加 `(d * c.rate).round()` 且前置校验 `>= 0`）。重建 `nleDocument` 时，`_rangePreservingStored`（`UI/professional_nle_adapter.dart:21-38, 332-337`）因时长变化按旧 `sourceInUs` 重算 `sourceRange`，导致右侧片段源入点错误回跳。

---

## 二、范围与非目标

### 本切片范围
1. 为 `NLE/ops.dart` 的 `RollEditOp`、`SlipClipOp`、`SlideClipOp` 增加向后兼容的可选参数 `this.includeLinks = true`（对齐 `RippleTrimOp:173` 与 `RateStretch:118`）。
2. 在 `NLE/editorial_apply.dart` 中让 `_slipClip`、`_rollEdit`、`_slideClip` 在 `includeLinks == true` 时按链接组联动所有成员，语义对齐文档层 `DOC/persistent_audio.dart:315-472, 582-588`：
   - 每个伙伴保持各自线性速率 `rate`；
   - 任一伙伴轨道锁定（`track['locked'] == true`）或字段锁定（`clip['lockedFields']` 含受改字段）时，在任何写入前拒绝整组（`TRACK_LOCKED` / `SYNC_LOCK_VIOLATION` / `FIELD_LOCKED`），零半写；
   - 非相邻、无余量、变速曲线/非线性 `timeMap`、转场约束等既有拒绝全部保持不变。
3. 在 `UI/professional_nle_adapter.dart` 的 `stepProfessional`（`:1419-1438`）与 `dragTrimSelectedEdge`（`:1532-1555`）向 `SlipClipOp`、`RollEditOp`、`SlideClipOp` 传入 `includeLinks: !allowDesyncForTrim`（对齐 `RippleTrimOp`）。
4. 修正 `UI/workbench_session.dart:4388-4441` 的 `slideSelected`：前置校验右侧片段 `right.sourceInUs + (d * right.rate).round() >= 0`，写入时同步更新右侧片段 `sourceInUs`。

### 非目标
- 不修改文档层 `DOC/persistent_audio.dart`、`DOC/edit_algebra.dart`、`DOC/field_invert.dart` 或工程 schema。
- 不修改 `u3` 守卫白名单、不修改任何既有测试文件、不触碰诚实门常量。
- 不在本切片新增专业工作台命令 ID 或重写内存快照撤销架构。

---

## 三、目标设计

### 3.1 `NLE/ops.dart` 可选 `includeLinks` 参数
- `RollEditOp({required this.leftId, required this.rightId, required this.delta, this.includeLinks = true})`
- `SlipClipOp({required this.clipId, required this.sourceDelta, this.includeLinks = true})`
- `SlideClipOp({required this.leftId, required this.clipId, required this.rightId, required this.delta, this.includeLinks = true})`
- `const` 构造函数保持不变，既有调用方零破坏。

### 3.2 `NLE/editorial_apply.dart` 链接组联动规则

新增私有辅助方法：
- `_requireClipFieldsWritable(Map clip, List<String> fields)`：若 `clip['lockedFields']` 为 `List` 且包含 `fields` 中任一项，抛 `const StudioException('FIELD_LOCKED', 'editorial')`。

对三项操作统一遵循**先全量校验、再写入**（失败不产生半写，且 `NleEngine.apply` 的 `RestoreSlice` 自动保证精确逆操作）：

1. **`_slipClip(d, op)`**：
   - `primary = _locateMedia(d, op.clipId)`；
   - `members = op.includeLinks ? _linkMembers(d, primary.clip) : [primary.clip]`；
   - 对 `members` 中每个 `c`：定位 `loc`，校验 `_requireWritable(loc.track, moving: false)` 与 `_requireClipFieldsWritable(c, const ['sourceRange'])`；
   - `op.sourceDelta == Q.of(0)` 时在可写性校验后直接返回；
   - 对 `members` 中每个 `c`：更新 `c['sourceRange']['start'] = (_q(c['sourceRange']['start']) + op.sourceDelta).toJson()`，并执行 `_requireClipBounds(d, c)`（与 `DOC/persistent_audio.dart:582-588` 完全一致，保持音画源时间偏移同步）。

2. **`_rollEdit(d, op)`**：
   - 先按原规则校验主对 `leftLoc` / `rightLoc` 同轨且 `_end(leftLoc.clip) == _start(rightLoc.clip)`（否则抛 `CLIPS_NOT_ADJACENT`）；
   - `lefts = op.includeLinks ? _linkMembers(d, leftLoc.clip) : [leftLoc.clip]`，`rights = op.includeLinks ? _linkMembers(d, rightLoc.clip) : [rightLoc.clip]`；
   - 对 `[...lefts, ...rights]` 每个 `c`：定位 `loc`，校验 `_requireWritable(loc.track, moving: false)` 与 `_requireClipFieldsWritable(c, const ['timelineRange', 'sourceRange', 'timeMap'])`；
   - `op.delta == Q.of(0)` 时直接返回；
   - 伙伴配对（对齐 `DOC/persistent_audio.dart:431-472`）：对每个 `a` in `lefts`，在 `rights` 中查找同轨（`locB.track['id'] == locA.track['id']`）且 `_end(a) == _start(b)` 的 `b`，记录 `usedRights`；任一 `a` 找不到紧邻伙伴或 `usedRights.length != rights.length` 时抛 `const StudioException(clipsNotAdjacent, 'roll')`；
   - 先校验每对 `(a, b)` 的 `newLeftDur = _duration(a) + op.delta > 0`、`newRightDur = _duration(b) - op.delta > 0`（否则抛 `CLIP_TOO_SHORT`）以及各自线性速率 `_rate(a)` / `_rate(b)`；
   - 再逐对写入 `a` / `b` 的 `timelineRange` 与 `sourceRange`，并对每对执行 `_requireGrid`（视频帧网格 / 音频 48kHz 采样网格）与 `_requireClipBounds(d, a)` / `_requireClipBounds(d, b)`，最后 `_recomputeDuration(d)`。

3. **`_slideClip(d, op)`**：
   - 先按原规则校验主三元组 `leftLoc` / `midLoc` / `rightLoc` 同轨且 `_end(left) == _start(mid)`、`_end(mid) == _start(right)`（否则抛 `CLIPS_NOT_ADJACENT`）；
   - `lefts` / `mids` / `rights` 在 `op.includeLinks == true` 时分别取 `_linkMembers`，否则取单元素列表；
   - 对 `[...lefts, ...mids, ...rights]` 每个 `c`：定位 `loc`，校验 `_requireWritable(loc.track, moving: true)` 与 `_requireClipFieldsWritable(c, const ['timelineRange', 'sourceRange', 'timeMap'])`；
   - `op.delta == Q.of(0)` 时直接返回；
   - 伙伴配对（对齐 `DOC/persistent_audio.dart:339-407`）：对每个 `m` in `mids`，在 `lefts` 中找同轨且 `_end(a) == _start(m)` 的 `a`，在 `rights` 中找同轨且 `_end(m) == _start(b)` 的 `b`，记录 `usedLefts` / `usedRights`；任一缺失或 `usedLefts.length != lefts.length || usedRights.length != rights.length` 抛 `const StudioException(clipsNotAdjacent, 'slide')`；
   - 先校验每组 `(a, m, b)` 的 `newLeftDur > 0`、`newRightDur > 0` 与 `_rate(a)` / `_rate(b)`，再逐组写入 `timelineRange` 与 `sourceRange`，执行 6 点 `_requireGrid` 与 `_requireClipBounds(d, a)` / `_requireClipBounds(d, b)`，最后 `_recomputeDuration(d)`。

4. **`syncPolicy == 'allowOutOfSync'` 策略明确**：
   - `includeLinks == true` 时，与文档层 `DOC/persistent_audio.dart` 一致，仍按 `linkGroupId` 成员联动：Slip 同步平移源窗口保持既有相对偏移；Roll / Slide 若因 J/L 切分导致伙伴接缝不对齐，则在配对阶段诚实报 `CLIPS_NOT_ADJACENT`；
   - 当用户显式开启工作台 `allowDesyncForTrim`（即 `includeLinks: false`）时，仅编辑目标轨上的选中片段/接缝（若 `syncPolicy == 'allowOutOfSync'` 则允许脱同步编辑；若 `syncPolicy == 'preserve'` 则由 `ProjectDocument.fromJson` 照常以 `LINK_OFFSET_MISMATCH` 拦截时间线偏移破坏）。

### 3.3 `UI/professional_nle_adapter.dart` 与 `UI/workbench_session.dart`
- `UI/professional_nle_adapter.dart`：
  - `stepProfessional`（`:1419-1438`）与 `dragTrimSelectedEdge`（`:1532-1555`）构造 `SlipClipOp`、`RollEditOp`、`SlideClipOp` 时统一传入 `includeLinks: !allowDesyncForTrim`。
- `UI/workbench_session.dart`（`slideSelected:4388-4441`）：
  - 计算 `final rightSourceDeltaUs = (timelineDeltaUs * right.rate).round();`；
  - 在 `_pushUndo()` 之前校验 `if (right.sourceInUs + rightSourceDeltaUs < 0)`，不满足则设置 `editMessage = '滑动拒绝：右侧片段源入点不足'`、`notifyListeners()` 并 `return`（不压栈、不改工程）；
  - 更新 `right` 时写入 `c.copyWith(startUs: c.startUs + d, durationUs: c.durationUs - d, sourceInUs: c.sourceInUs + rightSourceDeltaUs)`。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_nle_ops/lib/src/ops.dart`：`RollEditOp`、`SlipClipOp`、`SlideClipOp` 增加可选 `this.includeLinks = true`。
2. `packages/studio_nle_ops/lib/src/editorial_apply.dart`：`_slipClip`、`_rollEdit`、`_slideClip` 接入链接组联动、伙伴配对、轨道与字段锁校验。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`stepProfessional` 与 `dragTrimSelectedEdge` 对 Slip/Roll/Slide 透传 `includeLinks: !allowDesyncForTrim`。
4. `packages/studio_editor_ui/lib/workbench_session.dart`：`slideSelected` 补右侧片段 `sourceInUs` 越界校验与同步更新。
5. 新增 `packages/studio_nle_ops/test/group_b_linked_slip_roll_slide_20261230_test.dart`（覆盖 T1–T5）。
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_linked_slip_roll_slide_ui_20261230_test.dart`（覆盖 T6–T7）。

既有测试文件一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（链接对 Slip 与文档层一致 + 精确逆操作）**：视频+提取音频链接对执行 `SlipClipOp(+0.5s)`，视频与音频 `sourceRange.start` 同步变为 `1/2`，与文档层 `SlipClip` 逐字段一致，且 `apply(result.document, result.inverse)` 精确还原；`includeLinks: false` 仅滑移主片段。
- **T2（链接对 Roll 与文档层一致 + 异速率保持）**：相邻两个链接对执行 `RollEditOp(+0.5s)` 不再报 `LINK_OFFSET_MISMATCH`，四段 `timelineRange`/`sourceRange` 按各自线性速率精确更新且与文档层 `RollCut` 一致；伙伴未紧邻（如 J/L 切分 `allowOutOfSync`）在 `includeLinks: true` 下报 `CLIPS_NOT_ADJACENT`，在 `includeLinks: false` 下允许单轨滚动。
- **T3（链接对 Slide 与文档层一致 + 精确逆操作）**：三个相邻链接对执行 `SlideClipOp(+0.5s)` 不再报 `LINK_OFFSET_MISMATCH`，六段 `timelineRange`/`sourceRange` 与文档层 `SlideClip` 逐字段一致，且 `inverse` 精确还原。
- **T4（伙伴轨道锁 / 字段锁原子拒绝）**：音频伙伴轨 `locked: true` 时，Slip/Roll/Slide 分别报 `TRACK_LOCKED` / `SYNC_LOCK_VIOLATION` 且输入工程零修改；伙伴 `lockedFields` 含 `sourceRange` 或 `timelineRange` 时报 `FIELD_LOCKED` 且零修改。
- **T5（非链接片段零回归）**：无 `linkGroupId` 的单轨 Slip / Roll / Slide 行为与现状逐值一致；越界/过短/非相邻仍按既有错误码拒绝。
- **T6（专业工作台工具栏与拖拽 Slip/Roll/Slide 链接对）**：通过 `ProfessionalNleAdapter.stepProfessional` / `dragTrimSelectedEdge` 对链接音视频对执行 Slip / Roll / Slide，验证视频与音频同步更新、Undo 1 步还原、`allowDesyncForTrim` 切换透传 `includeLinks: false`。
- **T7（桌面壳 `slideSelected` 右侧片段 `sourceInUs` 修正）**：正向/负向调用 `slideSelected`（含非 1x `rate`），验证右侧片段 `sourceInUs` 按 `(d * right.rate).round()` 同步变化，且重建 `nleDocument` 后右侧 `sourceRange.start` 准确前进；负向导致 `sourceInUs < 0` 时拒绝且不压撤销栈。
- **T8（回归与静态检查）**：原样重跑 `packages/studio_nle_ops/test/`、`packages/studio_document/test/field_invert_slip_roll_slide_test.dart`、`packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）；`flutter analyze` 对全部 6 个修改/新增文件 0 问题；无 `dart:io` 新增。

---

## 六、流程守则

- 本稿为 R1，只读核查并起草规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
