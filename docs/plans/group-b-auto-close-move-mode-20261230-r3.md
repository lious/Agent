# 组 B 规划：显式 `auto-close` 移动模式（主轨磁吸闭合空隙，默认保持不自动闭合）（R3）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R3，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `320cf93ec3a6d71f2337ab9f6fddd6431b29bcd7`（父提交 `380d29176ac598a3a88844f49f7531c1a4b3e22a`，产品代码与 `eb0a6027ab62f0a3a88844f49f7531c1a4b3e22a` 完全一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`AGENT` = `packages/studio_agent/lib`。
- **需求来源**：`docs/studio/closed-items-assignment-20261210.md:38`：「auto-close 是显式模式，不默认塞进普通移动。」`DOC/ripple.dart:6-7`：「Insert-mode moves still vacate their source as a gap; closing that hole is this range command, not a new MoveClips mode.」本切片将「移动后闭合源空隙」做成**显式布尔开关**，默认关闭。

### R2 → R3 修订对照（逐项闭合字幕导出、跨端必改项及四方非阻塞校准）

1. **`_rewriteMediaTracks` 位置参数签名与未参与轨/字幕时长下界**（字幕导出 #1、跨端 #1）：改回实际位置参数签名 `_rewriteMediaTracks(s, tracks, P, version, newId, minimumDuration)`（`DOC/clipboard.dart:320-327`）；先完成字幕与标记重投影，再以「全部未参与轨（`!P.contains(t['id'])`）的所有条目末点」与「全部字幕末点」的最大值计算 `minimumDuration`，避免 `DOC/validator.dart:409-430` 的 `DURATION_MISMATCH`，并在 T1/T2 补充对应测试。
2. **8 种 `effects[]` 转场字段与类型名**（字幕导出 #2、跨端 #2、音频/美术设计提醒）：全文统一改为按 `entry['type']` 复用 `DOC/transition_conflicts.dart:14-24, 379-381` 的 `allEffectTransitionTypes`（`studio.fx/lumaWipe`、`studio.fx/pushTransition`、`studio.fx/slideTransition`、`studio.fx/wipeTransition`、`studio.fx/dipToColorTransition`、`studio.fx/irisWipeTransition`、`studio.fx/clockWipeTransition`、`studio.fx/zoomTransition`）。
3. **链接组按最终净位移标记 `allowOutOfSync`**（跨端 #3、字幕导出非阻塞）：不再仅在 `!operation.includeLinks` 时调用 `_markMovedLinksOutOfSync`；改为每次闭合后遍历 `d['linkGroups']`，凡同组成员的最终净位移 `netDelta[clipId]` 不全相同（包括 `includeLinks: true` 下下游片段随 `syncLock: true` 左移而其 `syncLock: false` 链接伙伴不动的情形），一律标记 `g['syncPolicy'] = 'allowOutOfSync'`，避免触发 `DOC/project_semantics.dart:387-389` 的 `LINK_OFFSET_MISMATCH`，并在 T2 补测。
4. **时间线 `_commit` 严格保留 `side == 'move'` 限定**（字幕导出 #3）：`UI/pro_timeline_editor.dart:1270-1297` 仅在 `side == 'move' && session.autoCloseMoveEnabled` 时走 `commitProfessionalAutoCloseMove`，`side == 'left'` 与 `side == 'right'` 左右裁切路径在开关开启时保持完全不变，并在 T5 补断言。
5. **既有辅助函数名与细节校准**（字幕导出、跨端非阻塞）：使用仓库真实函数 `applySourceCaptionAbsolutes` → `followClipLocalCaptions` → `applyClipLocalMarkerLocals` 与 `syncSpeedCurveRequiredFeature`（`DOC/multi_move.dart:248-252`）；适配器使用既有内联 ID 分配器、传 `baselineDocument: before` 给 `_publish`、捕获未加前缀的 `StudioException`（来自 `studio_contracts`）；T2 的 `includeLinks: false` 用例关闭音频轨 `syncLock`；对齐全部章节与 T1–T7 编号引用。

---

## 一、现状核查（只读，按 `320cf93e` / `eb0a6027`）

- **文档层 `MoveClips`**：`DOC/multi_move.dart:11-48` 仅有 `ids`、`delta`、`mode = 'reject'`、`includeLinks = true`、`rippleTrackIds`；`toJson` 固定 `'targetTrackId': null`（只支持同轨移动）。`_requireCollisionMode`（`DOC/overwrite.dart:3-8`）只接受 `reject`/`overwrite`/`insert`；`_validatedRippleTrackIds`（`DOC/insert.dart:22-30`）拒绝非 `insert` 模式携带 `rippleTrackIds`。
- **转场扫描与本地准入**：`DOC/transition_conflicts.dart:14-24, 379-428` 已汇总全部 10 种转场（`transitions[]` 中 `dissolve`、`audioEqualPower`；`effects[]` 中按 `entry['type']` 匹配 `allEffectTransitionTypes`：`studio.fx/lumaWipe`、`studio.fx/pushTransition`、`studio.fx/slideTransition`、`studio.fx/wipeTransition`、`studio.fx/dipToColorTransition`、`studio.fx/irisWipeTransition`、`studio.fx/clockWipeTransition`、`studio.fx/zoomTransition`）。`DOC/edit_algebra.dart:2399-2401` 在进入 `_moveClips` 前先调用 `requireLocalEditingWritable(before)`，`DOC/local_admission.dart:442-446` 对非 `dissolve` 的 `transitions[]` 抛 `TRANSITION_PROFILE_UNSUPPORTED`。
- **轨道重建与尾部空隙**：`DOC/clipboard.dart:320-394` 的 `_rewriteMediaTracks(Map s, List tracks, Set<String> affected, VersionAllocator version, IdAllocator newId, Q minimumDuration)` 仅遍历 `affected` 并用 `maximum` 覆盖 `s['duration']`，且第 371–375 行会保留原尾部空隙；`DOC/ripple.dart:229-241, 251-266` 通过先剔除参与轨旧空隙并传入未参与轨末点下界实现准确缩短。
- **UI 拖动与 `nleDocument`**：`UI/pro_timeline_editor.dart:1270-1297` 的 `_commit` 同时处理 `move`、`left`、`right`。默认会话 `_professional = {}`（`UI/workbench_session.dart:658`），`bindDraft`（第 5171 行）也会清空 `_professional`；`UI/professional_nle_adapter.dart:70-80` 的 `nleDocument` getter 在缺失 `data['nleDocument']` 时自动从当前轨道/片段投影。
- **`u3` 守卫**：`packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart:75` 白名单为 `'professional_nle_adapter.dart|_publish': 1`，适配器新提交入口复用 `_publish`（内部单次 `session.commitProfessional(...)`）即零新增违规。

---

## 二、目标设计

### 2.1 文档层 API：`MoveClips.closeSourceGap`

在 `DOC/multi_move.dart` 为 `MoveClips` 新增命名参数：

```dart
final class MoveClips extends EditOperation {
  MoveClips(
    Iterable<String> ids,
    this.delta, {
    String mode = 'reject',
    this.includeLinks = true,
    Iterable<String>? rippleTrackIds,
    this.closeSourceGap = false,
  }) ...
  final bool closeSourceGap;
}
```

- **构造校验与错误码优先级**：
  1. `mode = _requireCollisionMode(mode)` → 非法模式抛 `UNSUPPORTED_EDIT_MODE`（`'close'` 仍被拒绝）。
  2. `rippleTrackIds = _validatedRippleTrackIds(mode, rippleTrackIds)` → 非 `insert` 模式传 `rippleTrackIds` 抛 `RIPPLE_TRACKS_REQUIRE_INSERT`。
  3. `if (closeSourceGap && mode != 'reject') throw const StudioException('AUTO_CLOSE_REQUIRES_REJECT_MODE');`（禁止与 `overwrite`/`insert` 混用）。
  4. 既有选区校验：`EMPTY_SELECTION` → `SELECTION_LIMIT` → `requireId` → `DUPLICATE_SELECTION`。
- **序列化**：`toJson()` 仅在 `closeSourceGap == true` 时输出 `'closeSourceGap': true`，保持 `false` 时 JSON 与基线字节一致。
- **零破坏范围**：`closeSourceGap == false` 时走原 `_moveClips` 路径完全不变；`AGENT` 枚举保持 `reject`/`overwrite`/`insert` 不改。

### 2.2 精确几何语义与执行步骤（`_moveClips` 且 `operation.closeSourceGap == true`）

> 入口前提：`applyEdit` 第 2399–2401 行已对 `before` 完成 `requireLocalEditingWritable(before)`。

1. **展开选区与拍快照**：
   - `moved = expandedMoveClipIds(before, operation).toSet()`；设源轨集合 `S = { clips[id]['trackId'] | id ∈ moved }`。
   - 拍下 `markerLocals = snapshotClipLocalMarkerLocals(d)`、`sourceAbs = snapshotSourceCaptionAbsolutes(d)`，以及全工程每个媒体片段的初始起点 `start0[clipId] = start(c)`。
2. **前置校验（零修改）**：
   - 对每个 `id ∈ moved`，校验 `unlocked(c, 'timelineRange.start')`、`start0[id] + delta >= 0`（否则 `NEGATIVE_TIMELINE_START`）、视频帧网格（`NOT_ON_FRAME`）/ 音频 48kHz 采样网格（`NOT_ON_SAMPLE`）。
   - 若 `operation.delta == Q.of(0)`，直接返回 `before`（零版本变更、零新空隙 ID）。
3. **计算单轨源空隙集合 `H_T`（集合差法）**：
   - 对每条源轨 `T ∈ S`，记 `M_T = { c ∈ T | c.id ∈ moved }`：
     - `Old_T` = 将 `{ [start0[c], start0[c] + dur(c)) | c ∈ M_T }` 合并相邻/重叠后的有序不相交区间集合。
     - `New_T` = 将 `{ [start0[c] + delta, start0[c] + dur(c) + delta) | c ∈ M_T }` 合并相邻/重叠后的有序不相交区间集合。
     - `H_T = Old_T \ New_T`（精确集合差；例如 `[2,4)` 后移 `+1` 得 `[2,3)`，前移 `-1` 得 `[3,4)`，相邻 `[2,4)`+`[4,6)` 后移 `+1` 得 `[2,3)`）。
4. **目标放置与目标冲突检查（`reject` 语义）**：
   - 将每个 `id ∈ moved` 临时放置到 `start0[id] + delta`，并检查每条源轨 `T ∈ S` 上所有媒体片段（已移动 + 未移动）互不重叠；若有任何重叠，抛 `COLLISION`（不自动覆盖，不进入闭合）。
5. **确定参与闭合的轨道与跨轨空隙去重/冲突规则**：
   - 设 `syncTracks = { t.id | t.kind ∈ {'video', 'audio'} && t.syncLock == true }`，参与轨道集合 `P = S ∪ syncTracks`。
   - **情形 A（同步闭合）**：若所有 `T ∈ S` 具有完全相同的空隙集合 `H_T`（例如单源轨，或 V1/A1 链接同区间移动 `H_V1 == H_A1 == {[2,4)}`），去重合并为单一全局空隙列表 `H`（按起点从右到左降序排列），每条 `h ∈ H` 仅执行**一次**、同步作用于全部 `p ∈ P`。
   - **情形 B（源轨空隙不一致，如 J/L-cut `V1:[2,4)` 与 `A1:[1,4)` 或跨轨错位多选）**：
     - 若 `syncTracks` 非空（任意媒体轨开启 `syncLock`），抛 `AUTO_CLOSE_BLOCKED`（避免破坏音画同步或发明模糊裁切）。
     - 若 `syncTracks` 为空（用户已显式关闭全部轨道的 `syncLock`，此时 `P == S`），则每条源轨 `T ∈ S` 仅在自身轨道 `T` 上按 `H_T` 从右到左独立闭合，互不影响其他轨道。
6. **闭合前锁定、网格与阻挡校验（零修改）**：
   - 对每个待闭合区间 `h = [a, b)`（时长 `L = b - a > 0`）及其作用的每条轨道 `p`：
     - **网格校验**：若 `p.kind == 'video'` 且 `L` 不在帧网格上，抛 `NOT_ON_FRAME`；若 `p.kind == 'audio'` 且 `L` 不在 48kHz 采样网格上，抛 `NOT_ON_SAMPLE`。
     - **受影响片段**：找出 `p` 上满足 `end(c) > a` 的全部媒体片段（包含跨越 `(a, b)` 与下游 `start(c) >= b`）。若为空，跳过该轨。
     - **锁定优先级**（对齐 `DOC/ripple.dart:91-99`）：若 `p['locked'] == true && p['syncLock'] == true && !S.contains(p['id'])`，优先抛 `SYNC_LOCKED`。
     - **跨空隙阻挡检查**：若存在任意片段 `c` 满足 `start(c) < b && end(c) > a`（即与待闭合空隙 `(a, b)` 真相交，例如同步锁轨上跨越该空隙的背景音乐），抛 `AUTO_CLOSE_BLOCKED`（绝不静默切断或删除）。
     - **下游字段锁检查**：对每个下游片段 `start(c) >= b`，校验 `unlocked(c, 'timelineRange.start')`（锁定抛 `FIELD_LOCKED`）。
7. **执行从右到左闭合、版本递增与链接失步标记**：
   - 按 `h = [a, b)` 起点降序依次将作用轨道 `p` 上所有 `start(c) >= b` 的媒体片段左移 `L = b - a`。
   - 对每个媒体片段计算最终净位移 `netDelta[id] = finalStart[id] - start0[id]`；对所有 `netDelta[id] != Q.of(0)` 的片段递增 `c['version'] = version(c['id'] as String)`。
   - 遍历 `d['linkGroups']`：对每组 `g`，若其成员集合 `{ netDelta[m['clipId']] ?? Q.of(0) | m ∈ g['members'] }` 含有超过 1 种不同净位移值，一律置 `g['syncPolicy'] = 'allowOutOfSync'`（不限 `includeLinks` 值，覆盖 `includeLinks: true` 下下游片段随 `syncLock: true` 左移而其 `syncLock: false` 链接伙伴不动的情形，避免 `LINK_OFFSET_MISMATCH`）。
8. **全部 10 种转场的净位移校验与 `cut` 同步（必须在 `ProjectDocument.fromJson` 之前）**：
   - 统一扫描原始候选 JSON `d` 中的全部 10 种转场：
     - `d['transitions']`（2 种：`dissolve`、`audioEqualPower`；`leftClipId`/`rightClipId`/`cut` 在顶层）；
     - `d['effects']` 中满足 `allEffectTransitionTypes.contains(entry['type'])` 的全部 8 种视频转场效果（`DOC/transition_conflicts.dart:14-24, 379-381`：`studio.fx/lumaWipe`、`studio.fx/pushTransition`、`studio.fx/slideTransition`、`studio.fx/wipeTransition`、`studio.fx/dipToColorTransition`、`studio.fx/irisWipeTransition`、`studio.fx/clockWipeTransition`、`studio.fx/zoomTransition`；`leftClipId`/`rightClipId`/`cut` 在 `parameters` 内）。
   - 对每条转场 `tr`（左片段 `L`、右片段 `R`、原切点 `oldCut`）：
     - 取 `dL = netDelta[L] ?? Q.of(0)`、`dR = netDelta[R] ?? Q.of(0)`。
     - 若 `clips[L] == null || clips[R] == null || dL != dR || end(clips[L]) != start(clips[R]) || end(clips[L]) != oldCut + dL`，**立即抛 `StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL')`**（绝不静默删除，且早于 `fromJson` 执行，不会被 `TRANSITION_NOT_ADJACENT` 覆盖）。
     - 若 `dL == dR && dL != Q.of(0)`：校验 `unlocked(clips[L], 'transitions')` 与 `unlocked(clips[R], 'transitions')`，写回新切点 `oldCut + dL`（分别写入 `tr['cut']` 或 `tr['parameters']['cut']`），并递增 `tr['version'] = version(tr['id'] as String)`。
9. **字幕/标记重投影、计算序列时长下界与重建参与轨道**：
   - 先按 `DOC/multi_move.dart:248-252` 的既有顺序完成重投影：
     1. `applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: version)`（`source` 锚定字幕随宿主重投影，源窗失效抛 `ANCHOR_OUT_OF_RANGE`）；
     2. `followClipLocalCaptions(d, nextVersion: version)`（`clipLocal` 字幕随宿主平移，绝对字幕不动）；
     3. `applyClipLocalMarkerLocals(d, markerLocals)`（`clipLocal` 标记随宿主平移，绝对标记不动）。
   - 计算 `minimumDuration` 下界（参照 `DOC/ripple.dart:251-266` 与 `DOC/validator.dart:409-430`）：
     - 初始化 `minimumDuration = Q.of(0)`；
     - 遍历全部**未参与闭合**的轨道 `t`（`!P.contains(t['id'])`），对 `t['items']` 中所有条目（含片段与空隙）取 `_end(item)` 最大值更新 `minimumDuration`；
     - 遍历 `d['captions']` 中全部重投影后的字幕条目，取 `start(cue) + duration(cue)` 最大值更新 `minimumDuration`。
   - 对每条参与闭合的轨道 `p ∈ P`，参照 `DOC/ripple.dart:229-241` 先剔除 `p['items']` 中原有空隙项（`c['source'] == null`），避免 `_rewriteMediaTracks`（`DOC/clipboard.dart:371-375`）保留旧尾部空隙导致时长不缩短。
   - 调用位置参数 `_rewriteMediaTracks(s, tracks, P, version, newId, minimumDuration)`（更新参与轨并写入 `s['duration']` 与递增 `s['version']`）。
   - 调用 `syncSpeedCurveRequiredFeature(d)`。
10. **最终文档构造与准入校验**：
    - `final next = ProjectDocument.fromJson(d);`
    - `requireLocalEditingWritable(next);`
    - 返回 `next`。

### 2.3 工作台状态与 UI 适配（零新增 `u3` 违规、零额外深拷贝）

1. **会话状态（`UI/workbench_session.dart`）**：
   - 新增会话内非持久化布尔状态 `bool _autoCloseMoveEnabled = false`，提供只读 getter `bool get autoCloseMoveEnabled => _autoCloseMoveEnabled` 与 `void setAutoCloseMoveEnabled(bool value)`（仅修改内存布尔值并 `notifyListeners()`，**不入撤销栈**）。
   - 在 `bindDraft` 与非撤销路径的 `restoreProjectJson` 中重置 `_autoCloseMoveEnabled = false`（`undo()` / `redo()` 内部恢复不重置用户当前工具栏开关）。
2. **适配器入口（`UI/professional_nle_adapter.dart`）**：
   - 新增公开方法 `bool commitProfessionalAutoCloseMove(String clipId, int targetStartUs)`：
     - 通过既有 `final before = nleDocument;` 获取基准文档（自动兼容默认会话 `_professional = {}` 及 `bindDraft` 后无存储 `nleDocument` 的场景，不直接对 `data['nleDocument']` 调用 `_deepCopyJsonMap`）。
     - 在 `before` 中定位 `clipId` 的精确文档起点 `docStart`、所属轨道 `kind` 与序列帧率 `fps`；将 `Q.of(targetStartUs, 1000000)` 量化到视频帧网格（`fps.quantize(..., Rounding.tiesToEven)`）或音频 48kHz 采样网格得 `targetQ`，计算 `delta = targetQ - docStart`。
     - 若 `delta == Q.of(0)`，直接返回 `true` 且**不调用 `_publish`**（零写入、零撤销步、不刷新空隙 ID）。
     - 调用 `doc.applyEdit(before, doc.MoveClips([clipId], delta, mode: 'reject', includeLinks: true, closeSourceGap: true), nextVersion: _makeVersionAllocator(before), newId: () => 'gap-auto-close-${++seq}')`（沿用适配器既有内联 ID 分配写法）。
     - 成功时复用适配器既有 `_publish(after, '已移动并闭合源空隙（可撤销）', operation: 'MoveClips:autoClose', baselineDocument: before)`（单次 `session.commitProfessional(...)`、单次 `_pushUndo()`、**零新增 `u3` 违规**），返回 `true`。
     - 捕获 `StudioException`（来自 `studio_contracts`，未加 `doc.` 前缀）：零写入、零撤销步，经只读状态提示返回包含错误码（如 `COLLISION`、`AUTO_CLOSE_BLOCKED`、`SYNC_LOCKED`、`FIELD_LOCKED`、`TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`、`TRANSITION_PROFILE_UNSUPPORTED`）的「工程未改动」消息，返回 `false`，**绝不回退到 `editClip`**。
   - **性能守卫**：开关关闭或空闲浏览时，时间线不调用 `nleDocument` 或本方法，仅读 `session.professionalPanelPreview`，`debugProfessionalJsonRoundTrips` 增量为 `0`。
3. **时间线工具栏开关与拖动接线（`UI/pro_timeline_editor.dart`）**：
   - 在专业时间线工具栏新增显式开关按钮，固定 `ValueKey('pro-timeline-auto-close-move')`，触控区域 ≥ 48×48dp，默认 OFF，显示清晰状态（「磁吸闭合：关/开」），**不包装成 `MoveClips` 的第四种碰撞模式**。
   - 在 `_commit`（`pro_timeline_editor.dart:1270-1297`）仅针对 **`side == 'move'`** 分支接线：
     - `side == 'move' && session.autoCloseMoveEnabled` → 调用 `adapter.commitProfessionalAutoCloseMove(clip.id, targetStartUs)`；
     - `side == 'move' && !session.autoCloseMoveEnabled` → 保持既有 `session.editClip(...)` 不变；
     - `side == 'left'` 与 `side == 'right'`（左右裁切）→ **无论开关开或关，均完全保持既有逻辑不变**。

### 2.4 关于 `selection_drag_display.dart` 的四方共识

- 四方审核已一致确认：本切片以独立布尔开关 `MoveClips.closeSourceGap`（默认 `false`）实现，`MoveClips.mode` 枚举不变且 `mode: 'close'` 依然抛 `UNSUPPORTED_EDIT_MODE`。
- 因此本切片**保持 `DOC/selection_drag_display.dart`、`AUTO_CLOSE_NOT_INVENTED`、`AutoCloseHonestyTile`、`MoveModeHonestyPanel` 及 `nle/selection_drag_display_test.dart` 全部不变**。

---

## 三、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/multi_move.dart`：`MoveClips.closeSourceGap` 参数与构造校验、`_moveClips` 显式闭合源空隙、多轨去重/阻挡、按净位移标记 `allowOutOfSync`、10 种转场净位移校验与 `cut` 同步、重投影后计算 `minimumDuration` 下界并剔除参与轨旧空隙调用 `_rewriteMediaTracks`。
2. `packages/studio_editor_ui/lib/workbench_session.dart`：`_autoCloseMoveEnabled` 会话态开关及在 `bindDraft` / 非撤销 `restoreProjectJson` 时重置。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`commitProfessionalAutoCloseMove`（`nleDocument` 投影基准、帧/采样网格量化、`delta == 0` 跳过发布、复用 `_publish(..., baselineDocument: before)` 单步撤销）。
4. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：工具栏 `pro-timeline-auto-close-move` 开关（≥48×48dp）及 `_commit` 中仅限 `side == 'move'` 的分支接线。
5. 新增定向测试：
   - `packages/studio_document/test/group_b_auto_close_move_mode_20261230_test.dart`
   - `packages/studio_editor_ui/test/workbench/group_b_auto_close_move_mode_20261230_test.dart`

全部修改文件不含 `dart:io`，不引入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`，保持 Web/跨端兼容。

---

## 四、测试与验收矩阵（T1–T7）

- **T1（单轨核心几何与时长缩短）**：
  - 前段移至末尾后源空隙闭合、下游左移、序列 `duration` 缩短（含参与轨原存在尾部空隙的场景）；
  - 未参与轨（`syncLock: false` 更长音频轨）或固定字幕延伸超出参与轨末点时，序列 `duration` 准确保持该下界并通过 `ProjectDocument.fromJson`（不抛 `DURATION_MISMATCH`）；
  - 局部后移（`0 < delta < duration`）、局部前移（`-duration < delta < 0`）、相邻多片段整体移动（`Old \ New` 集合差）；
  - `delta == 0` 返回原文档不变；目标重叠抛 `COLLISION`；越界抛 `NEGATIVE_TIMELINE_START`；离帧/离采样抛 `NOT_ON_FRAME`/`NOT_ON_SAMPLE`；`closeSourceGap: true` 混用 `overwrite`/`insert` 抛 `AUTO_CLOSE_REQUIRES_REJECT_MODE`；非法模式与 `rippleTrackIds` 错误码优先级符合 §2.1；移动/左移片段与序列 `version` 正确递增。
- **T2（多轨、`syncLock` 与 AV 链接去重/错位/失步）**：
  - V1 + A1 链接同区间 `[2,4)` 移动（`includeLinks: true`、`syncLock: true`）：空隙只闭合**一次**（绝不二次左移或误抛 `AUTO_CLOSE_BLOCKED`）；
  - 另一 `syncLock: true` 轨下游片段同步左移；`syncLock: false` 轨不动；
  - `syncLock: true` 轨上有跨越源空隙的背景音乐 → 抛 `AUTO_CLOSE_BLOCKED`（零写入）；
  - 锁定 `syncLock: true` 轨 → 优先抛 `SYNC_LOCKED`；目标片段/下游片段字段锁 → 抛 `FIELD_LOCKED`；
  - `includeLinks: true` 下，V1（`syncLock: true`）有 A `[0,1)`、B `[1,2)` 且 B 链接到 `A1`（`syncLock: false`）：移动 A 后 B 左移而 A1 不动，该链接组自动标记 `allowOutOfSync` 并通过 `ProjectDocument.fromJson`（不抛 `LINK_OFFSET_MISMATCH`）；
  - J/L-cut 链接（V1 `[2,4)` 链接 A1 `[1,4)`）：存在 `syncLock: true` 轨时抛 `AUTO_CLOSE_BLOCKED`；全关 `syncLock` 时 V1/A1 各自独立闭合本轨空隙；
  - `includeLinks: false`（伙伴音频轨 `syncLock: false`）仅移动显式片段并标记 `allowOutOfSync`。
- **T3（全部 10 种转场与字幕/标记）**：
  - **9 种本地可写视频转场**（`transitions[]` 的 `dissolve` + `effects[]` 按 `entry['type']` 匹配的 `allEffectTransitionTypes` 8 种：`studio.fx/lumaWipe`、`studio.fx/pushTransition`、`studio.fx/slideTransition`、`studio.fx/wipeTransition`、`studio.fx/dipToColorTransition`、`studio.fx/irisWipeTransition`、`studio.fx/clockWipeTransition`、`studio.fx/zoomTransition`）：每种均覆盖 (a) 两侧随行移动保留且 `cut` 平移 + `version` 递增、(b) 下游两侧同等左移保留且 `cut` 平移 + `version` 递增、(c) 破坏相邻时抛 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（而非 `TRANSITION_NOT_ADJACENT`）且零写入、不删除；
  - **第 10 种 `audioEqualPower`**：验证 `applyEdit` 按既有本地准入（`edit_algebra.dart:2400` / `local_admission.dart:442-446`）抛 `TRANSITION_PROFILE_UNSUPPORTED`，零写入且不被删除；
  - `clipLocal` 字幕/标记随宿主平移，`source` 锚定字幕随宿主重投影并在源窗失效时抛 `ANCHOR_OUT_OF_RANGE`，绝对字幕/标记不动。
- **T4（默认关闭零破坏与既有回归）**：
  - `closeSourceGap` 缺省或 `false` 时 `reject`/`overwrite`/`insert` 行为与 JSON 序列化完全不变；
  - 重跑 `multi_move_test.dart`、`insert_test.dart`、`overwrite_test.dart`、`ripple_close_test.dart`、`ignore_links_move_test.dart`、`s3_opened_matrix_test.dart`、`nle/selection_drag_display_test.dart`。
- **T5（UI 开关、默认空 `_professional` 兼容、帧网格量化与左右裁切不变）**：
  - 工具栏开关 `pro-timeline-auto-close-move` 默认 OFF、尺寸 ≥ 48×48dp；切换开关不入撤销；`bindDraft` 与非撤销 `restoreProjectJson` 重置为 OFF，`undo`/`redo` 不重置；
  - 默认会话（`_professional = {}`）开启开关拖动（`side == 'move'`）不崩溃，自动经 `nleDocument` 投影并闭合源空隙，单步撤销，undo 精确恢复、redo 重现；
  - 开启开关时，左右边裁切（`side == 'left'` / `side == 'right'`）行为与基线完全一致，不误走 `commitProfessionalAutoCloseMove`；
  - 30fps 非整微秒像素拖动（如 33333µs → 66667µs）自动量化到帧网格成功提交；量化后 `delta == 0` 跳过 `_publish` 不产生多余撤销步；
  - 开关 OFF 时拖动行为与撤销步数与基线一致，`debugProfessionalJsonRoundTrips` 增量为 0。
- **T6（UI 拒绝路径）**：
  - 开关 ON 时目标重叠、锁定轨、`syncLock` 阻挡、转场被破坏均显示含错误码的「工程未改动」提示，零写入、零撤销，绝不回退到 `editClip`。
- **T7（守卫、回归与静态检查）**：
  - `u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规；
  - `art_reachability/closed_items_entry_shell_test.dart` 通过；
  - 专业时间线与 Retime/转场定向回归通过；
  - 修改文件不含 `dart:io`；`flutter analyze` 0 错误 0 警告。

---

## 五、诚实边界与流程守则

- 本稿为 R3，只读核查并撰写规划；产品代码未修改，未推送代码。
- 须经字幕导出、音频、跨端、美术设计 4/4 复审同意后方可编码。
- 不合入 `main`。
- `selection_drag_display.dart` 的 `AUTO_CLOSE_NOT_INVENTED` 按四方共识保持不变。
