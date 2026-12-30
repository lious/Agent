# 组 B 规划：显式 `auto-close` 移动模式（主轨磁吸闭合空隙，默认保持不自动闭合）（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `380d29176ac598a3a88844f49f7531c1a4b3e22a`（父提交 `eb0a6027ab62f0a3a88844f49f7531c1a4b3e22a`，产品代码与 `eb0a6027` 完全一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`AGENT` = `packages/studio_agent/lib`。
- **需求来源**：`docs/studio/closed-items-assignment-20261210.md:38`：「auto-close 是显式模式，不默认塞进普通移动。」`DOC/ripple.dart:6-7`：「Insert-mode moves still vacate their source as a gap; closing that hole is this range command, not a new MoveClips mode.」本切片将「移动后闭合源空隙」做成**显式布尔开关**，默认关闭。

### R1 → R2 修订对照（逐项闭合四方审核意见）

1. **多源轨 / AV 链接空隙去重与错位（J/L-cut）规则**（美术设计 #1、音频 #1、字幕导出 #1、跨端 #1）：改用单轨集合差 `H_T = Old_T \ New_T` 计算源空隙，并明确多源轨一致区间去重只闭合一次、不一致区间在存在 `syncLock == true` 时抛 `AUTO_CLOSE_BLOCKED`、全关 `syncLock` 时各源轨独立闭合；同时修正 R1 第 3 步 `0 < delta < duration` 的方向措辞为「后移」。
2. **全部 10 种转场（`transitions[]` + `effects[]`）净位移同步与校验顺序**（美术设计 #2、音频 #2a/2b、字幕导出 #2、跨端 #2/#3）：记录每个片段初始起点，在 `ProjectDocument.fromJson(d)` **之前**对全部 10 种转场做净位移比对、锁定校验、`cut`（`transitions[].cut` 与 `effects[].parameters.cut`）同步平移与 `version` 递增；两侧净位移不同或破坏相邻即抛 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`，避免被 `fromJson` 的 `TRANSITION_NOT_ADJACENT` 抢先吞掉。
3. **`audioEqualPower` 与本地准入的真实预期**（音频 #2c、字幕导出 #3、跨端 #4）：`applyEdit` 入口第 2399–2401 行先执行 `requireLocalEditingWritable(before)`，而 `local_admission.dart:442-446` 对 `audioEqualPower` 直接抛 `TRANSITION_PROFILE_UNSUPPORTED`。T4 校准为：9 种本地可写视频转场验证两侧随行保留、下游同等左移保留及破坏时 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`；第 10 种 `audioEqualPower` 验证 `applyEdit` 按既有本地准入抛 `TRANSITION_PROFILE_UNSUPPORTED` 且零写入、不被删除（同时 `_moveClips` 内部扫描仍覆盖 `d['transitions']` 全部种类，永不静默丢弃）。
4. **序列时长缩短与 `_rewriteMediaTracks` 尾部空隙处理**（字幕导出 #4）：参照 `DOC/ripple.dart:229-241`，在调用 `_rewriteMediaTracks` 前先移除参与闭合轨道 `p ∈ P` 上原有的空隙项（`c['source'] == null`），避免 `DOC/clipboard.dart:371-375` 保留旧尾部空隙导致时长不缩短。
5. **默认会话缺少 `_professional['nleDocument']` 的处理**（字幕导出 #5、跨端非阻塞建议）：UI 适配器统一经 `final before = nleDocument;` 构建基准文档（`professional_nle_adapter.dart:70-80` 已自动从 `session.tracks`/`session.clips` 投影），不直接对 `data['nleDocument']` 做 `_deepCopyJsonMap`；空闲或开关关闭时只读 `professionalPanelPreview`，不增加 `debugProfessionalJsonRoundTrips`。
6. **UI 拖动目标按帧/采样网格量化与 `delta == 0` 跳过发布**（美术设计、音频、字幕导出 #6、跨端）：`commitProfessionalAutoCloseMove` 从 `before` 读取目标片段的精确 `Q` 起点 `docStart`，将 `Q.of(targetStartUs, 1000000)` 量化到视频帧网格（`fps.quantize(..., Rounding.tiesToEven)`）或音频 48kHz 采样网格后计算 `delta = targetQ - docStart`；若 `delta == Q.of(0)` 直接返回 `true` 且不调用 `_publish`（不产生空撤销步）。
7. **四方共识与非阻塞项闭合**：四方一致同意保留 `selection_drag_display.dart` 的 `AUTO_CLOSE_NOT_INVENTED` 与既有诚实面板/测试不动；补充源锚定字幕（`anchor.kind == 'source'`）的快照重投影与 `ANCHOR_OUT_OF_RANGE` 用例、锁定 `syncLock` 轨优先报 `SYNC_LOCKED`、构造器错误码优先级、版本递增清单，以及 `bindDraft` 与非撤销 `restoreProjectJson` 时重置开关为关闭。

---

## 一、现状核查（只读，按 `380d2917` / `eb0a6027`）

- **文档层 `MoveClips`**：`DOC/multi_move.dart:11-48` 仅有 `ids`、`delta`、`mode = 'reject'`、`includeLinks = true`、`rippleTrackIds`；`toJson` 固定 `'targetTrackId': null`（只支持同轨移动）。`_requireCollisionMode`（`DOC/overwrite.dart:3-8`）只接受 `reject`/`overwrite`/`insert`；`_validatedRippleTrackIds`（`DOC/insert.dart:22-30`）拒绝非 `insert` 模式携带 `rippleTrackIds`。
- **转场扫描与本地准入**：`DOC/transition_conflicts.dart:384-428` 已汇总全部 10 种转场（`transitions[]` 中 `dissolve`、`audioEqualPower`；`effects[]` 中 `lumaWipe`/`irisWipe`/`radialWipe`/`barWipe`/`barnDoorWipe`/`clockWipe`/`slideWipe`/`pushWipe`）。`DOC/edit_algebra.dart:2399-2401` 在进入 `_moveClips` 前先调用 `requireLocalEditingWritable(before)`，`DOC/local_admission.dart:442-446` 对非 `dissolve` 的 `transitions[]` 抛 `TRANSITION_PROFILE_UNSUPPORTED`。
- **轨道重建与尾部空隙**：`DOC/clipboard.dart:370-375` 的 `_rewriteMediaTracks` 会保留轨道原有的尾部空隙；`DOC/ripple.dart:229-241` 通过在重建前剔除参与轨道的全部旧空隙项实现时长缩短。
- **UI 拖动与 `nleDocument`**：`UI/pro_timeline_editor.dart:1276-1283` 拖动结束直接调 `session.editClip(clip.id, startUs: targetStartUs)`，不闭合源空隙。默认会话 `_professional = {}`（`UI/workbench_session.dart:658`），`bindDraft`（第 5171 行）也会清空 `_professional`；`UI/professional_nle_adapter.dart:70-80` 的 `nleDocument` getter 已在缺失 `data['nleDocument']` 时自动从当前轨道/片段投影。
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
     - `H_T = Old_T \ New_T`（精确集合差）。
       - 示例校验：单片段 `[2,4)` 右移 `+4` → `H = {[2,4)}`；单片段 `[2,4)` 后移 `+1`（`0 < delta < duration`）→ `H = {[2,3)}`；单片段 `[2,4)` 前移 `-1`（`-duration < delta < 0`）→ `H = {[3,4)}`；相邻双片段 `[2,4)` + `[4,6)` 后移 `+1` → `Old=[2,6), New=[3,7) → H={[2,3)}`。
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
7. **执行从右到左闭合与版本递增**：
   - 按 `h = [a, b)` 起点降序依次将作用轨道 `p` 上所有 `start(c) >= b` 的媒体片段左移 `L = b - a`（同时注意：同一移动操作中若被移动片段本身位于 `h` 右侧，它也会随下游左移 `L`，与剪映主轨磁吸直觉一致）。
   - 记录所有最终 `finalStart[id] != start0[id]` 的媒体片段集合 `shiftedClips`，对其中每个片段递增 `c['version'] = version(c['id'])`。
   - 若 `!operation.includeLinks`，对所有 `netDelta[id] != 0` 的片段集合调用 `_markMovedLinksOutOfSync(d, shiftedIds)`。
8. **全部 10 种转场的净位移校验与 `cut` 同步（必须在 `ProjectDocument.fromJson` 之前）**：
   - 对每个媒体片段计算净位移 `netDelta[id] = finalStart[id] - start0[id]`。
   - 统一扫描原始候选 JSON `d` 中的全部 10 种转场：
     - `d['transitions']`（2 种：`dissolve`、`audioEqualPower`；`leftClipId`/`rightClipId`/`cut` 在顶层）；
     - `d['effects']` 中 `kind` 属于 8 种视频转场效果（复用 `DOC/transition_conflicts.dart` 同一集合：`lumaWipe`、`irisWipe`、`radialWipe`、`barWipe`、`barnDoorWipe`、`clockWipe`、`slideWipe`、`pushWipe`；`leftClipId`/`rightClipId`/`cut` 在 `parameters` 内）。
   - 对每条转场 `tr`（左片段 `L`、右片段 `R`、原切点 `oldCut`）：
     - 取 `dL = netDelta[L] ?? Q.of(0)`、`dR = netDelta[R] ?? Q.of(0)`。
     - 若 `clips[L] == null || clips[R] == null || dL != dR || end(clips[L]) != start(clips[R]) || end(clips[L]) != oldCut + dL`，**立即抛 `StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL')`**（绝不静默删除，且因早于 `fromJson` 执行，不会被 `TRANSITION_NOT_ADJACENT` 覆盖）。
     - 若 `dL == dR && dL != Q.of(0)`：校验 `unlocked(clips[L], 'transitions')` 与 `unlocked(clips[R], 'transitions')`，写回新切点 `oldCut + dL`（分别写入 `tr['cut']` 或 `tr['parameters']['cut']`），并递增 `tr['version'] = version(tr['id'] as String)`。
9. **重建参与轨道、缩短序列时长与字幕/标记重投影**：
   - 对每条参与闭合的轨道 `p ∈ P`，参照 `DOC/ripple.dart:229-241` 先剔除 `p['items']` 中原有空隙项（`c['source'] == null`），避免 `_rewriteMediaTracks`（`DOC/clipboard.dart:371-375`）保留旧尾部空隙导致时长不缩短。
   - 调用 `_rewriteMediaTracks(d, P, version, newId, minimumDuration: Q.of(0))`（非参与轨保持原样且其自身最大末点决定序列下界；参与轨末尾左移后序列 `duration` 随之缩短，并递增 `s['version']`）。
   - 调用 `reprojectClipLocalMarkersAndCaptions(d, markerLocals, sourceAbs)`：
     - `clipLocal` 字幕与 `clipLocal` 标记随宿主片段同步平移；
     - `source` 锚定字幕随宿主片段同步重投影，若源窗口不再覆盖则按既有 `caption.dart` 规则抛 `ANCHOR_OUT_OF_RANGE`；
     - 绝对时间轴字幕与绝对标记保持不动。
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
     - 调用 `doc.applyEdit(before, doc.MoveClips([clipId], delta, mode: 'reject', includeLinks: true, closeSourceGap: true), nextVersion: _makeVersionAllocator(before), newId: _makeIdAllocator(before))`。
     - 成功时复用适配器既有 `_publish(after, '已移动并闭合源空隙（可撤销）', operation: 'MoveClips:autoClose')`（单次 `session.commitProfessional(...)`、单次 `_pushUndo()`、**零新增 `u3` 违规**），返回 `true`。
     - 捕获 `doc.StudioException`：零写入、零撤销步，经只读状态提示返回包含错误码（如 `COLLISION`、`AUTO_CLOSE_BLOCKED`、`SYNC_LOCKED`、`FIELD_LOCKED`、`TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`、`TRANSITION_PROFILE_UNSUPPORTED`）的「工程未改动」消息，返回 `false`，**绝不回退到 `editClip`**。
   - **性能守卫**：开关关闭或空闲浏览时，时间线不调用 `nleDocument` 或本方法，仅读 `session.professionalPanelPreview`，`debugProfessionalJsonRoundTrips` 增量为 `0`。
3. **时间线工具栏开关与拖动接线（`UI/pro_timeline_editor.dart`）**：
   - 在专业时间线工具栏新增显式开关按钮，固定 `ValueKey('pro-timeline-auto-close-move')`，触控区域 ≥ 48×48dp，默认 OFF，显示清晰状态（「磁吸闭合：关/开」），**不包装成 `MoveClips` 的第四种碰撞模式**。
   - 拖动落点处（`pro_timeline_editor.dart:1276-1283`）：
     - `session.autoCloseMoveEnabled == false`：保持既有 `session.editClip(...)` 完全不变。
     - `session.autoCloseMoveEnabled == true`：调用 `adapter.commitProfessionalAutoCloseMove(clip.id, targetStartUs)`。

### 2.4 关于 `selection_drag_display.dart` 的四方共识

- 四方审核已一致确认：本切片以独立布尔开关 `MoveClips.closeSourceGap`（默认 `false`）实现，`MoveClips.mode` 枚举不变且 `mode: 'close'` 依然抛 `UNSUPPORTED_EDIT_MODE`。
- 因此本切片**保持 `DOC/selection_drag_display.dart`、`AUTO_CLOSE_NOT_INVENTED`、`AutoCloseHonestyTile`、`MoveModeHonestyPanel` 及 `nle/selection_drag_display_test.dart` 全部不变**。

---

## 三、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/multi_move.dart`：`MoveClips.closeSourceGap` 参数与构造校验、`_moveClips` 显式闭合源空隙、多轨去重/阻挡、10 种转场净位移校验与 `cut` 同步、剔除参与轨旧空隙后重建与时长缩短。
2. `packages/studio_editor_ui/lib/workbench_session.dart`：`_autoCloseMoveEnabled` 会话态开关及在 `bindDraft` / 非撤销 `restoreProjectJson` 时重置。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`commitProfessionalAutoCloseMove`（`nleDocument` 投影基准、帧/采样网格量化、`delta == 0` 跳过发布、复用 `_publish` 单步撤销）。
4. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：工具栏 `pro-timeline-auto-close-move` 开关（≥48×48dp）及拖动落点分支接线。
5. 新增定向测试：
   - `packages/studio_document/test/group_b_auto_close_move_mode_20261230_test.dart`
   - `packages/studio_editor_ui/test/workbench/group_b_auto_close_move_mode_20261230_test.dart`

全部修改文件不含 `dart:io`，不引入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`，保持 Web/跨端兼容。

---

## 四、测试与验收矩阵（T1–T8）

- **T1（单轨核心几何与时长缩短）**：
  - 前段移至末尾后源空隙闭合、下游左移、序列 `duration` 缩短（含原轨道存在尾部空隙的场景）；
  - 局部后移（`0 < delta < duration`）、局部前移（`-duration < delta < 0`）、相邻多片段整体移动（`Old \ New` 集合差）；
  - `delta == 0` 返回原文档不变；目标重叠抛 `COLLISION`；越界抛 `NEGATIVE_TIMELINE_START`；离帧/离采样抛 `NOT_ON_FRAME`/`NOT_ON_SAMPLE`；`closeSourceGap: true` 混用 `overwrite`/`insert` 抛 `AUTO_CLOSE_REQUIRES_REJECT_MODE`；非法模式与 `rippleTrackIds` 错误码优先级符合 §2.1；移动/左移片段与序列 `version` 正确递增。
- **T2（多轨、`syncLock` 与 AV 链接去重/错位）**：
  - V1 + A1 链接同区间 `[2,4)` 移动（`includeLinks: true`、`syncLock: true`）：空隙只闭合**一次**（绝不二次左移或误抛 `AUTO_CLOSE_BLOCKED`）；
  - 另一 `syncLock: true` 轨下游片段同步左移；`syncLock: false` 轨不动；
  - `syncLock: true` 轨上有跨越源空隙的背景音乐 → 抛 `AUTO_CLOSE_BLOCKED`（零写入）；
  - 锁定 `syncLock: true` 轨 → 优先抛 `SYNC_LOCKED`；目标片段/下游片段字段锁 → 抛 `FIELD_LOCKED`；
  - J/L-cut 链接（V1 `[2,4)` 链接 A1 `[1,4)`）：存在 `syncLock: true` 轨时抛 `AUTO_CLOSE_BLOCKED`；全关 `syncLock` 时 V1/A1 各自独立闭合本轨空隙；
  - `includeLinks: false` 仅移动显式片段并标记 `allowOutOfSync`。
- **T3（全部 10 种转场与字幕/标记）**：
  - **9 种本地可写视频转场**（`dissolve` + `effects[]` 8 种：`lumaWipe`/`irisWipe`/`radialWipe`/`barWipe`/`barnDoorWipe`/`clockWipe`/`slideWipe`/`pushWipe`）：每种均覆盖 (a) 两侧随行移动保留且 `cut` 平移 + `version` 递增、(b) 下游两侧同等左移保留且 `cut` 平移 + `version` 递增、(c) 破坏相邻时抛 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（而非 `TRANSITION_NOT_ADJACENT`）且零写入、不删除；
  - **第 10 种 `audioEqualPower`**：验证 `applyEdit` 按既有本地准入（`edit_algebra.dart:2400` / `local_admission.dart:442-446`）抛 `TRANSITION_PROFILE_UNSUPPORTED`，零写入且不被删除；
  - `clipLocal` 字幕/标记随宿主平移，`source` 锚定字幕随宿主重投影并在源窗失效时抛 `ANCHOR_OUT_OF_RANGE`，绝对字幕/标记不动。
- **T4（默认关闭零破坏与既有回归）**：
  - `closeSourceGap` 缺省或 `false` 时 `reject`/`overwrite`/`insert` 行为与 JSON 序列化完全不变；
  - 重跑 `multi_move_test.dart`、`insert_test.dart`、`overwrite_test.dart`、`ripple_close_test.dart`、`ignore_links_move_test.dart`、`s3_opened_matrix_test.dart`、`nle/selection_drag_display_test.dart`。
- **T5（UI 开关、默认空 `_professional` 兼容与帧网格量化）**：
  - 工具栏开关 `pro-timeline-auto-close-move` 默认 OFF、尺寸 ≥ 48×48dp；切换开关不入撤销；`bindDraft` 与非撤销 `restoreProjectJson` 重置为 OFF，`undo`/`redo` 不重置；
  - 默认会话（`_professional = {}`）开启开关拖动不崩溃，自动经 `nleDocument` 投影并闭合源空隙，单步撤销，undo 精确恢复、redo 重现；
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

- 本稿为 R2，只读核查并撰写规划；产品代码未修改，未推送代码。
- 须经字幕导出、音频、跨端、美术设计 4/4 复审同意后方可编码。
- 不合入 `main`。
- `selection_drag_display.dart` 的 `AUTO_CLOSE_NOT_INVENTED` 按四方共识保持不变。
