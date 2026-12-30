# 组 B 规划：专业工作台链接音视频对 Slip / Roll / Slide 对齐与 `slideSelected` 源入点修正（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前版基线**：R1 `docs/plans/group-b-linked-slip-roll-slide-20261230.md`（`cd348e8ce1509c51d137fba5e5ef5c7b703b4776`，126 行；美术设计已同意，音频、跨端、字幕导出共提 4 项必改与多项提醒）。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `cd348e8ce1509c51d137fba5e5ef5c7b703b4776`（产品代码同 `97f09b6fd0787eb6994e9cbd7d3e39148524bb5b`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`NLE` = `packages/studio_nle_ops/lib/src`，`NLETEST` = `packages/studio_nle_ops/test`，`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`TEST` = `packages/studio_editor_ui/test`。

### R1 → R2 修订对照（逐条闭环音频、跨端、字幕导出必改项与提醒）

1. **（音频必改 #1 + 跨端必改 #1）字段锁改为通配 `*` + 父子前缀路径匹配（§3.2）**：`_requireClipFieldsWritable` 对齐 `DOC/persistent_audio.dart:115-127` 与 `DOC/multi_move.dart:144-155`，对 `lockedFields` 中每一项 `k` 拦截 `k == '*' || k == f || k.startsWith('$f.') || f.startsWith('$k.')`，不再放行 `sourceRange.start`/`timelineRange.start` 子字段锁或 `*` 整片段锁，并在 T4 补子字段锁与 `*` 锁用例。
2. **（音频必改 #2 + 字幕导出/跨端提醒）Roll / Slide 写入前显式拒绝变速曲线与非线性 `timeMap`，并统一转场冲突检测（§3.2）**：对 Roll（`lefts + rights`）与 Slide（`lefts + rights`）所有被裁切成员（含链接音频）在写入前调用 `clipHasSpeedCurveEffect(d, clipId)`，存在则整组抛 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'speed-curve')`；`_rate(clip)` 对非 `linear` / `piecewise` `timeMap` 显式抛 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'non-linear timeMap')`（消除 `TypeError`）；Roll / Slide 写入后复核 `findTransitionConflictsInJson(d)`，若非空则抛 `const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL', ...)`。
3. **（字幕导出必改 #1）NLE Slip / Roll / Slide 同步维护源锚定与 `clipLocal` 字幕（§3.2）**：复用 `DOC/caption.dart` 已导出的 `snapshotSourceCaptionAbsolutes`、`applySourceCaptionAbsolutes` 与 `followClipLocalCaptions`（同 `DOC/persistent_audio.dart:64, 720-728`）——`_slipClip` 变更前拍快照、变更后调 `applySourceCaptionAbsolutes(d, sourceAbs)`（源窗口不再覆盖时拒绝 `ANCHOR_OUT_OF_RANGE`）；`_rollEdit` 与 `_slideClip` 变更前拍快照、变更后依次调 `applySourceCaptionAbsolutes(d, sourceAbs)` 与 `followClipLocalCaptions(d)`（`RestoreSlice` 已包含 `captions`，逆操作自动精确还原）。新增 T5 字幕锚点验收用例。
4. **（跨端必改 #2 + 音频/字幕导出提醒）修正拖拽入口方法名与测试对比口径**：将全文 `dragTrimSelectedEdge` 更正为 `commitProfessionalEdgeDrag`（`UI/professional_nle_adapter.dart:1485-1557`）；T1–T3 限定比较 `timelineRange`/`sourceRange`/`timeMap` 与字幕锚点（不比较文档层版本号递增）；T2 J/L `includeLinks: false` 用例显式配置 `syncPolicy: 'allowOutOfSync'`；T8 补 `professional_nle_adapter_test.dart` 与 `capability_d2_editorial_20261228_test.dart`；非目标明确说明桌面 `slideSelected`/`slipSelected` 不联动链接伙伴且暂不预检左侧片段尾余量。

---

## 一、现状核查（按 `cd348e8c` / `97f09b6f` 只读实测）

1. **Slip / Roll / Slide 字段级反转已在文档层完成（非本切片目标）**：ADR 0128（`docs/adr/0128-i006-sync-lock-and-slip-invert.md:13`）已在 `DOC/field_invert.dart:46, 150, 177` 落地并有 6 项单测。
2. **专业工作台 Slip / Roll / Slide 对链接音视频对存在 3 处正确性缺口**：
   - `UI/professional_nle_adapter.dart:1353-1374, 1419-1438, 1532-1555`（`stepProfessional` / `commitProfessionalEdgeDrag`）走 `NleEngine`（`NLE/editorial_apply.dart:82-171`），只改主轨单个/单轨片段：Slip 导致链接音频源起点不变而静默音画不同步；Roll / Slide 因音频未联动而报 `LINK_OFFSET_MISMATCH`。
   - 此外，NLE Slip / Roll / Slide 当前不调用 `applySourceCaptionAbsolutes` / `followClipLocalCaptions`，导致源锚定字幕静默错位、`clipLocal` 字幕报 `ANCHOR_INVALID`；且不检查 `clipHasSpeedCurveEffect` / `piecewise` `timeMap`。
3. **桌面壳 `slideSelected` 漏改右侧相邻片段 `sourceInUs`**：
   - `UI/workbench_session.dart:4388-4441` 在 `:4434-4435` 仅改右侧片段 `startUs`/`durationUs`，未推进 `sourceInUs`，重建 `nleDocument` 时 `_rangePreservingStored`（`UI/professional_nle_adapter.dart:21-38, 332-337`）按旧 `sourceInUs` 重算导致源入点回跳。

---

## 二、范围与非目标

### 本切片范围
1. 为 `NLE/ops.dart` 的 `RollEditOp`、`SlipClipOp`、`SlideClipOp` 增加向后兼容的可选 `this.includeLinks = true`。
2. 在 `NLE/editorial_apply.dart` 中让 `_slipClip`、`_rollEdit`、`_slideClip` 在 `includeLinks == true` 时联动链接组全部成员，对齐 `DOC/persistent_audio.dart:315-472, 582-588, 720-728`：
   - 保持各伙伴自身线性速率 `rate`；
   - 写入前全量校验轨道锁（`TRACK_LOCKED` / `SYNC_LOCK_VIOLATION`）、通配/子字段锁（`FIELD_LOCKED`）、变速曲线与非线性 `timeMap`（`UNSUPPORTED_EDIT_TECHNIQUE`），零半写；
   - Roll / Slide 复核 `findTransitionConflictsInJson(d)`（冲突报 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`）；
   - Slip / Roll / Slide 同步维护源锚定与 `clipLocal` 字幕（`applySourceCaptionAbsolutes` + `followClipLocalCaptions`，覆盖不足报 `ANCHOR_OUT_OF_RANGE`）。
3. 在 `UI/professional_nle_adapter.dart` 的 `stepProfessional`（`:1419-1438`）与 `commitProfessionalEdgeDrag`（`:1532-1555`）向 Slip/Roll/Slide 透传 `includeLinks: !allowDesyncForTrim`。
4. 修正 `UI/workbench_session.dart:4388-4441` 的 `slideSelected`：前置校验 `right.sourceInUs + (d * right.rate).round() >= 0` 并同步更新右侧片段 `sourceInUs`。

### 非目标
- 不修改文档层 `DOC/persistent_audio.dart`、`DOC/edit_algebra.dart`、`DOC/field_invert.dart` 或工程 schema。
- 不修改 `u3` 守卫白名单、不修改任何既有测试文件、不触碰诚实门常量。
- `UI/workbench_session.dart:4361-4441` 的非专业桌面 `slideSelected`/`slipSelected` 仍不联动链接伙伴，且正向 `slideSelected` 暂不预检左侧片段是否超出素材末尾；`WorkbenchClip.copyWith` 的既有 `assetId` 问题留作后续单独切片。

---

## 三、目标设计

### 3.1 `NLE/ops.dart` 可选 `includeLinks` 参数
- `RollEditOp({required this.leftId, required this.rightId, required this.delta, this.includeLinks = true})`
- `SlipClipOp({required this.clipId, required this.sourceDelta, this.includeLinks = true})`
- `SlideClipOp({required this.leftId, required this.clipId, required this.rightId, required this.delta, this.includeLinks = true})`

### 3.2 `NLE/editorial_apply.dart` 链接组联动、锁校验与字幕锚点维护

新增私有辅助方法：
- `_requireClipFieldsWritable(Map clip, List<String> fields)`：遍历 `clip['lockedFields']` 中每个字符串 `k` 与目标 `f`，若 `k == '*' || k == f || k.startsWith('$f.') || f.startsWith('$k.')`，抛 `const StudioException('FIELD_LOCKED', 'editorial')`（对齐 `persistent_audio.dart:115-127` 与 `multi_move.dart:144-155`）。
- `_requireLinearNoSpeedCurve(Map<String, dynamic> d, Map clip)`：检查 `clipHasSpeedCurveEffect(d, clip['id'] as String)`（存在则抛 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'speed-curve')`）并校验 `clip['timeMap']` 为 `kind == 'linear'` 且 `rate` 为合法有理数（否则抛 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'non-linear timeMap')`）；`_rate(clip)` 同步收紧非 `linear` 报错，消除 `TypeError`。

三项操作均按**前置快照字幕 → 全量校验 → 统一写入 → 网格/边界/转场/字幕维护**顺序执行（`NleEngine.apply` 失败即回滚整份深拷贝，且 `RestoreSlice` 包含 `sequences` + `captions`，精确逆操作自动成立）：

1. **`_slipClip(d, op)`**：
   - `primary = _locateMedia(d, op.clipId)`；`members = op.includeLinks ? _linkMembers(d, primary.clip) : [primary.clip]`；
   - 对 `members` 全量校验 `_requireWritable(loc.track, moving: false)` 与 `_requireClipFieldsWritable(c, const ['sourceRange'])`；
   - `op.sourceDelta == Q.of(0)` 直接返回；
   - `final sourceAbs = snapshotSourceCaptionAbsolutes(d);`
   - 对每个 `c` in `members` 更新 `c['sourceRange']['start']` 并执行 `_requireClipBounds(d, c)`；
   - 调用 `applySourceCaptionAbsolutes(d, sourceAbs)`（若源窗口不再覆盖源锚定字幕则抛 `ANCHOR_OUT_OF_RANGE`）。

2. **`_rollEdit(d, op)`**：
   - 校验主对 `leftLoc` / `rightLoc` 同轨且 `_end(left) == _start(right)`（否则抛 `CLIPS_NOT_ADJACENT`）；
   - `lefts` / `rights` 按 `op.includeLinks` 展开 `_linkMembers`；
   - 对 `[...lefts, ...rights]` 全量校验 `_requireWritable(loc.track, moving: false)`、`_requireClipFieldsWritable(c, const ['timelineRange', 'sourceRange', 'timeMap'])` 与 `_requireLinearNoSpeedCurve(d, c)`；
   - `op.delta == Q.of(0)` 直接返回；
   - 伙伴配对（同 `persistent_audio.dart:431-472`）：对每个 `a` in `lefts` 匹配同轨且 `_end(a) == _start(b)` 的 `b` in `rights`；任一未匹配或 `usedRights.length != rights.length` 抛 `CLIPS_NOT_ADJACENT`；
   - 全量校验每对 `newLeftDur > 0`、`newRightDur > 0`（否则抛 `CLIP_TOO_SHORT`）；
   - `final sourceAbs = snapshotSourceCaptionAbsolutes(d);`
   - 逐对写入 `timelineRange` / `sourceRange`，执行 `_requireGrid`、`_requireClipBounds(d, a)` / `_requireClipBounds(d, b)`、`_recomputeDuration(d)`；
   - 若 `findTransitionConflictsInJson(d).isNotEmpty` 抛 `const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL', 'roll')`；
   - 依次调用 `applySourceCaptionAbsolutes(d, sourceAbs)` 与 `followClipLocalCaptions(d)`。

3. **`_slideClip(d, op)`**：
   - 校验主三元组 `leftLoc` / `midLoc` / `rightLoc` 同轨且紧邻（否则抛 `CLIPS_NOT_ADJACENT`）；
   - `lefts` / `mids` / `rights` 按 `op.includeLinks` 展开 `_linkMembers`；
   - 对 `[...lefts, ...mids, ...rights]` 全量校验 `_requireWritable(loc.track, moving: true)` 与 `_requireClipFieldsWritable(c, const ['timelineRange', 'sourceRange', 'timeMap'])`；对被裁切的 `[...lefts, ...rights]` 校验 `_requireLinearNoSpeedCurve(d, c)`；
   - `op.delta == Q.of(0)` 直接返回；
   - 伙伴配对（同 `persistent_audio.dart:339-407`）：对每个 `m` in `mids` 匹配同轨紧邻的 `a` in `lefts` 与 `b` in `rights`；缺失或 `usedLefts.length != lefts.length || usedRights.length != rights.length` 抛 `CLIPS_NOT_ADJACENT`；
   - 全量校验每组 `newLeftDur > 0`、`newRightDur > 0`；
   - `final sourceAbs = snapshotSourceCaptionAbsolutes(d);`
   - 逐组写入 `timelineRange` / `sourceRange`，执行 6 点 `_requireGrid`、`_requireClipBounds(d, a)` / `_requireClipBounds(d, b)`、`_recomputeDuration(d)`；
   - 若 `findTransitionConflictsInJson(d).isNotEmpty` 抛 `const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL', 'slide')`；
   - 依次调用 `applySourceCaptionAbsolutes(d, sourceAbs)` 与 `followClipLocalCaptions(d)`。

4. **`syncPolicy == 'allowOutOfSync'` 策略**：
   - `includeLinks == true` 时按 `linkGroupId` 全员联动（Slip 保持相对源偏移；Roll/Slide 若 J/L 接缝未对齐则报 `CLIPS_NOT_ADJACENT`）；
   - `includeLinks == false`（对应工作台 `allowDesyncForTrim: true`）仅编辑主轨目标片段/接缝（`syncPolicy == 'allowOutOfSync'` 允许单轨脱同步，`syncPolicy == 'preserve'` 仍由 `ProjectDocument.fromJson` 报 `LINK_OFFSET_MISMATCH`）。

### 3.3 `UI/professional_nle_adapter.dart` 与 `UI/workbench_session.dart`
- `UI/professional_nle_adapter.dart`：`stepProfessional`（`:1419-1438`）与 `commitProfessionalEdgeDrag`（`:1532-1555`）对 `SlipClipOp`/`RollEditOp`/`SlideClipOp` 统一传 `includeLinks: !allowDesyncForTrim`。
- `UI/workbench_session.dart`（`slideSelected:4388-4441`）：在 `_pushUndo()` 前校验 `final rightSourceDeltaUs = (timelineDeltaUs * right.rate).round(); if (right.sourceInUs + rightSourceDeltaUs < 0)` 拒绝并返回；写入右侧片段时同步更新 `sourceInUs: c.sourceInUs + rightSourceDeltaUs`。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_nle_ops/lib/src/ops.dart`：`RollEditOp`、`SlipClipOp`、`SlideClipOp` 增补可选 `this.includeLinks = true`。
2. `packages/studio_nle_ops/lib/src/editorial_apply.dart`：`_slipClip`、`_rollEdit`、`_slideClip` 接入链接组联动、通配/子字段锁、变速曲线与非线性 `timeMap` 拒绝、转场冲突复核、源锚定与 `clipLocal` 字幕维护。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`stepProfessional` 与 `commitProfessionalEdgeDrag` 透传 `includeLinks: !allowDesyncForTrim`。
4. `packages/studio_editor_ui/lib/workbench_session.dart`：`slideSelected` 补右侧片段 `sourceInUs` 越界校验与同步更新。
5. 新增 `packages/studio_nle_ops/test/group_b_linked_slip_roll_slide_20261230_test.dart`（覆盖 T1–T5）。
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_linked_slip_roll_slide_ui_20261230_test.dart`（覆盖 T6–T7）。

既有测试文件一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（链接对 Slip 与文档层一致 + 精确逆操作）**：链接音视频对 `SlipClipOp(+0.5s)` 后视频与音频 `timelineRange`/`sourceRange`/`timeMap` 与文档层 `SlipClip` 逐值一致，且 `inverse` 精确还原；`includeLinks: false` 仅滑移主片段。
- **T2（链接对 Roll 与文档层一致 + 异速率 + J/L `allowOutOfSync`）**：相邻链接对 `RollEditOp(+0.5s)` 四段媒体字段按各自线性速率与文档层 `RollCut` 一致；显式 `syncPolicy: 'allowOutOfSync'` 的 J/L 切分在 `includeLinks: true` 报 `CLIPS_NOT_ADJACENT`，在 `includeLinks: false` 允许单轨滚动。
- **T3（链接对 Slide 与文档层一致 + 精确逆操作）**：三组相邻链接对 `SlideClipOp(+0.5s)` 六段媒体字段与文档层 `SlideClip` 逐值一致，且 `inverse` 精确还原。
- **T4（轨道锁、通配 `*` / 子字段锁、变速曲线与非线性 `timeMap` 原子拒绝）**：伙伴轨 `locked: true` 报 `TRACK_LOCKED`/`SYNC_LOCK_VIOLATION`；伙伴 `lockedFields` 含 `sourceRange.start`、`timelineRange.start` 或 `*` 报 `FIELD_LOCKED`；链接音频或视频挂 `studio.fx/speedCurve` 或 `piecewise` `timeMap` 做 Roll/Slide 报 `UNSUPPORTED_EDIT_TECHNIQUE`（无 `TypeError`）；全部失败路径输入工程零修改。
- **T5（源锚定与 `clipLocal` 字幕维护 + 非链接零回归）**：源锚定字幕在 Slip/Roll（含跨接缝改挂）后与文档层结果一致，源窗口不再覆盖时拒绝 `ANCHOR_OUT_OF_RANGE`；`clipLocal` 字幕在 Roll/Slide 后正确跟随（无 `ANCHOR_INVALID`），且 `inverse` 精确还原字幕；无 `linkGroupId` 片段零回归。
- **T6（专业工作台 `stepProfessional` 与 `commitProfessionalEdgeDrag` 链接对 Slip/Roll/Slide）**：验证链接音视频对同步更新、Undo 1 步还原、`allowDesyncForTrim` 切换透传 `includeLinks: false`。
- **T7（桌面壳 `slideSelected` 右侧片段 `sourceInUs` 修正）**：正向/负向调用 `slideSelected`（含非 1x `rate`），验证右侧 `sourceInUs` 按 `(d * right.rate).round()` 更新且重建 `nleDocument` 后 `sourceRange.start` 准确前进；`sourceInUs < 0` 拒绝且不压撤销栈。
- **T8（回归与静态检查）**：原样重跑 `packages/studio_nle_ops/test/`、`packages/studio_document/test/field_invert_slip_roll_slide_test.dart`、`packages/studio_editor_ui/test/workbench/professional_nle_adapter_test.dart`、`packages/studio_editor_ui/test/workbench/capability_d2_editorial_20261228_test.dart`、`packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）；`flutter analyze` 对全部 6 个修改/新增文件 0 问题；无 `dart:io` 新增。

---

## 六、流程守则

- 本稿为 R2，只读核查并修订规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
