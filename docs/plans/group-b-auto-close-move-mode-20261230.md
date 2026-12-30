# 组 B 规划：显式 `auto-close` 移动模式（主轨磁吸闭合空隙，默认保持不自动闭合）（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `eb0a6027ab62f0a3a87893b91388f5c06b51da16`（`docs(plans): update HANDOFF after Group B Retime/transition conflict slice`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按 `eb0a6027` 核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`AGENT` = `packages/studio_agent/lib`。
- **需求来源**：`docs/studio/closed-items-assignment-20261210.md:38`：「auto-close 是显式模式，不默认塞进普通移动。」`DOC/ripple.dart:6-7`：「Insert-mode moves still vacate their source as a gap; closing that hole is this range command, not a new MoveClips mode.」本切片把「闭合源空隙」做成**显式开关**，默认关闭。

---

## 一、现状核查（只读，按 `eb0a6027`）

### 1.1 文档层 `MoveClips` 现有模式

| 项 | 位置 | 现状 |
| --- | --- | --- |
| `MoveClips` 定义 | `DOC/multi_move.dart:11-48` | 参数 `ids`、`delta`、`mode = 'reject'`、`includeLinks = true`、`rippleTrackIds`；`toJson` 固定 `'targetTrackId': null`（第 45 行），即**只支持同轨移动**，没有跨轨移动。 |
| 模式校验 | `DOC/overwrite.dart:3-8` `_requireCollisionMode` | 只接受 `reject` / `overwrite` / `insert`，其余抛 `UNSUPPORTED_EDIT_MODE`。 |
| `rippleTrackIds` 校验 | `DOC/insert.dart:22-30` | 非 `insert` 模式携带 `rippleTrackIds` 抛 `RIPPLE_TRACKS_REQUIRE_INSERT`。 |
| 分派 | `DOC/edit_algebra.dart:2429-2431` → `DOC/multi_move.dart:105-116` | `overwrite` → `_overwriteMoveClips`（`overwrite.dart:321-428`）；`insert` → `_insertMoveClips`（`insert.dart:474-591`）；其余为 `reject` 路径（`multi_move.dart:117-258`）。 |
| `reject` 源位置 | `multi_move.dart:185-241` | 移动后按轨道重建空隙项，源位置留下空隙；`duration` 只增不减（第 187-189 行注释「Move is not implicit ripple/shorten」）。 |
| `insert` 源位置 | `DOC/multi_move.dart:7-9`、`insert.dart:528-544` | 先从轨道移除被移动片段，再在目标处开洞并右移后续内容；**源位置空出为空隙，不做波纹闭合**。 |
| 单片段 `MoveClip` | `DOC/edit_algebra.dart:2313-2323`、`3133-3140` | 旧单轨路径；工程含 `transitions[]` 或亮度擦除效果时，`MoveClip` 直接抛 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（`edit_algebra.dart:2522-2533`）。 |
| 闭合空隙的既有命令 | `DOC/ripple.dart:9-40` `RippleDeleteClips` | 可按显式 `range` 闭合一个连续区间；是独立命令，不是移动模式。 |

### 1.2 `selection_drag_display.dart` 与 `AUTO_CLOSE_NOT_INVENTED`

- `DOC/selection_drag_display.dart:19` 定义 `autoCloseNotInvented = 'AUTO_CLOSE_NOT_INVENTED'`；第 57 行 `autoCloseInvented => false`；第 135-139 行 `technique('autoClose')` 为 `refused` 且原因码 `AUTO_CLOSE_NOT_INVENTED`；第 172-174 行 `refuseAutoClose()` 抛该码。该文件由 `DOC/studio_document.dart:125` 导出。
- 规格 `docs/studio/spec/s3-selection-drag-display-v1.md:74-75`：「`AUTO_CLOSE_NOT_INVENTED` — auto-close is invented or presented as a MoveClips mode」。
- UI 诚实提示：`UI/closed_items_entry_shell.dart:524-542` `AutoCloseHonestyTile`（禁用态 ListTile，显示原因码），由 `UI/clipboard_controls.dart:36-38` 放在基础编辑器碰撞模式选择器旁；同文件 `547-608` `MoveModeHonestyPanel` 同样显示 auto-close 不可用，并在第 601 行写「普通移动仍是 reject / overwrite / insert；不把 auto-close 塞进普通移动」。`MoveModeHonestyPanel` 只经 `ClosedItemsEntryShell`（`629-693`）在测试中挂载，产品代码没有挂载点。

**引用 `AUTO_CLOSE_NOT_INVENTED` / `autoClose` 的既有测试与断言：**

| 测试 | 断言 | 本切片处理 |
| --- | --- | --- |
| `packages/studio_document/test/nle/selection_drag_display_test.dart:17,100,102,105` | `autoCloseInvented` 为 false；`technique('autoClose').presentedAsAvailable` 为 false；`refuseAutoClose` 抛 `AUTO_CLOSE_NOT_INVENTED` | **不改**。显示层 API 保持原样（见 2.6）。 |
| `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart:101-127` | `closed-move-mode-auto-close-code` 存在，`find.text(autoCloseNotInvented)` 恰好 1 个；点 insert 后模式为 insert | **不改**。 |
| `packages/studio_document/test/s3_opened_matrix_test.dart:624-641` | insert 移动后源位置留空隙；`MoveClips([a], f(30), mode: 'close')` 抛 `StudioException` | **不改**；`'close'` 与 `'autoClose'` 继续非法。 |
| `packages/studio_document/test/overwrite_test.dart:36-39` | `mode: 'bogus'` 抛 `UNSUPPORTED_EDIT_MODE` | **不改**。 |
| `packages/studio_document/test/overwrite_test.dart:40-48`、`insert_test.dart:58` | 非 insert 带 `rippleTrackIds` 抛 `RIPPLE_TRACKS_REQUIRE_INSERT` | **不改**。 |
| `packages/studio_command_clamp_probe/test/timeline/commands/i005_command_clamp_test.dart:96`、`packages/studio_conflict_replan_probe/test/timeline/commands/i005_conflict_replan_test.dart:90` | 探针自身字段 `admission.autoCloseInvented` 为 false | **不改**，与显示层无关。 |

### 1.3 移动时链接、同步锁、锁定、字幕、转场、音频轨的现有行为

- **链接**：`includeLinks = true`（默认）经 `expandedMoveClipIds`（`multi_move.dart:51-54`）展开 AV 链接与选择组闭包；`false` 只移动显式 id（`58-90`），部分移动的链接组标记 `syncPolicy = 'allowOutOfSync'`，不改存储偏移（`94-103`、`251`）。
- **同步锁**：`_defaultSyncMediaTrackIds`（`insert.dart:42-49`）取 `syncLock == true` 的视频/音频轨；schema 默认 `syncLock: true`（`schemas/project.schema.json:1068-1070`）。`_resolveRippleTrackIds`（`insert.dart:51-85`）把目标轨与默认同步轨合并，字幕轨抛 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED`。闭合写入检查 `_requireRippleCloseWritable`（`ripple.dart:64-105`）：锁定且同步锁开启的非目标轨抛 `SYNC_LOCKED`；受影响片段锁定抛 `FIELD_LOCKED`。
- **锁定**：移动片段所在轨锁定或 `lockedFields` 含 `timelineRange.start` 等抛 `FIELD_LOCKED`（`multi_move.dart:132-143`）。
- **字幕与标记**：`reject` 移动后 `applySourceCaptionAbsolutes`、`followClipLocalCaptions`、`applyClipLocalMarkerLocals`（`multi_move.dart:248-250`）：绝对字幕不动，`clipLocal` 跟随宿主，源锚定字幕在源窗口不再覆盖时整条拒绝。`insert` / 波纹删除另调 `applyCaptionIntervalEdit` 对区间做裁切与平移（`insert.dart:569-576`、`ripple.dart:268-275`）。
- **转场**：`reject` 与 `insert` 在只移动转场一侧时抛 `TRANSITION_MOVE_REQUIRES_BOTH`（`multi_move.dart:162-174`、`insert.dart:503-521`）；两侧一起移动时 `cut` 随 `delta` 平移（`multi_move.dart:181-184`）。`overwrite` 会删除受影响转场（`overwrite.dart:306-319`）。`insert` 的 `_repairInsertTransitions`（`insert.dart:299-354`）与波纹删除的 `_repairRippleDeleteTransitions`（`ripple.dart:107-152`）会**静默丢弃**不再相邻的转场。共 10 种：`transitions[]` 中 `dissolve`、`audioEqualPower`，`effects[]` 中 8 种视频转场（`DOC/transition_conflicts.dart:3-7,15-24`）。
- **音频轨**：起点须落在 48 kHz 采样网格，否则 `NOT_ON_SAMPLE`；视频轨落帧网格，否则 `NOT_ON_FRAME`（`multi_move.dart:151-159`、`insert.dart:32-40`）。
- **最终校验**：各路径末尾 `ProjectDocument.fromJson` + `requireLocalEditingWritable`（`multi_move.dart:253-256`）。

### 1.4 专业工作台的移动入口

- 专业时间线片段主体水平拖动：`UI/pro_timeline_editor.dart:1114-1142`，松手调用 `_commit(c, pps, 'move')`（`1270-1304`）。`side == 'move'` 时 `commitProfessionalEdgeDrag` 直接返回 false（`UI/professional_nle_adapter.dart:1487`），随后走 `s.editClip(c.id, startUs: bounded, trimLeft: false)`（`pro_timeline_editor.dart:1291-1296`）。
- `editClip`（`UI/workbench_session.dart:5028-5071`）：只移动被拖片段本身；锁定轨、越界、同轨重叠时拒绝；成功时 `_pushUndo()` 后直接改 `_clips`（`u3` 白名单 `workbench_session.dart|editClip`: 1，测试第 220 行）。它**不经过** `MoveClips`，不移动链接伙伴，不处理转场 `cut`，源位置留空隙。
- 专业时间线工具栏（`pro_timeline_editor.dart:260-355`）已有「磁吸 ON/OFF」（`327-330`，这是吸附开关 `toggleSnapping`，不是空隙闭合），没有移动模式或 auto-close 控件。
- 基础编辑器（`FoundationApp`）通过 `UI/pointer_timeline.dart:236-415`、`multi_move_controls.dart:29-33,150-155`、`clipboard_controls.dart:17-33` 暴露 `reject` / `overwrite` / `insert` 与 `includeLinks`。
- 适配器 `_publish`（`professional_nle_adapter.dart:1045-1052`）接受 `overrideClips`，内部唯一 1 处 `session.commitProfessional`（`u3` 白名单 `'professional_nle_adapter.dart|_publish': 1`，测试第 75 行）。`commitProfessional`（`workbench_session.dart:765-811`）一次 `_pushUndo()`，同步 `preRenderSegments`、`_editVersion++`、`editMessage`、差异通知与 `notifyListeners()`。
- `nleDocument` getter（`professional_nle_adapter.dart:70-403`）由会话片段投影文档，并在占位素材分支向嵌套 `assets` 追加（`175-176`），是浅拷贝；`_buildCandidateNleJsonForClips`（`509` 起）对深拷贝基底投影候选片段。

### 1.5 Agent

- `AGENT/timeline_a2_capabilities.dart:118-141` `timeline.clip.move` 编译为 `MoveClip`，无模式参数。
- 同文件 `143-177` `timeline.clip.moveMany` 的 `mode` 枚举为 `['reject', 'overwrite', 'insert']`（`159-161`），默认 `'reject'`。

### 1.6 Schema

- `schemas/project.schema.json` 描述工程文档，不描述编辑操作；`MoveClips.toJson` 只用于操作记录。新增可选布尔参数不触碰工程 schema。

---

## 二、设计方案

### 2.1 表示方式：`MoveClips.closeSourceGap`，不新增 `mode` 值

```dart
MoveClips(
  Iterable<String> ids,
  Q delta, {
  String mode = 'reject',
  bool includeLinks = true,
  Iterable<String>? rippleTrackIds,
  bool closeSourceGap = false,
})
```

- `closeSourceGap` 默认 `false`。为 `false` 时三条既有路径逐字节不变。
- `closeSourceGap == true` 且 `mode != 'reject'` 时，构造即抛 `AUTO_CLOSE_REQUIRES_REJECT_MODE`（auto-close 的目标位置沿用 reject 的「不覆盖、不插入」规则）。
- `closeSourceGap == true` 且 `rippleTrackIds != null` 时，沿用 `RIPPLE_TRACKS_REQUIRE_INSERT`（此时 `mode` 必为 reject）。
- `toJson` 仅在 `closeSourceGap == true` 时追加 `'closeSourceGap': true`，默认输出不变。
- 不采用 `mode: 'autoClose'`：会改变 `_requireCollisionMode` 的合法集合，并与 `s3_opened_matrix_test.dart:637-640`、规格「presented as a MoveClips mode」的边界冲突；布尔开关让 `mode` 枚举、Agent 枚举与既有测试全部不变。
- `mode: 'close'`、`'autoClose'` 继续抛 `UNSUPPORTED_EDIT_MODE`。

### 2.2 精确几何（`closeSourceGap == true`）

记 `M` = `expandedMoveClipIds(before, op)`。所有坐标为有理数 `Q`。

1. **前置校验**（与 `reject` 相同，全部在任何修改前完成）：`M` 中每个片段检查锁定（`FIELD_LOCKED`）、`next = start + delta >= 0`（`NEGATIVE_TIMELINE_START`）、视频帧网格（`NOT_ON_FRAME`）、音频采样网格（`NOT_ON_SAMPLE`）；`transitions[]` 中只移动一侧抛 `TRANSITION_MOVE_REQUIRES_BOTH`，两侧都移动时检查 `transitions` 锁定。`delta == 0` 直接返回 `before`。
2. **放置**：把 `M` 中每个片段的起点改为 `start + delta`（轨道不变）。
3. **源空隙**：对每条含 `M` 片段的源轨道 `T`，取 `M` 在 `T` 上的原始区间并合并相邻/重叠区间，得到原始占用 `O_T`；放置后 `M` 在 `T` 上的新区间合并为 `N_T`；源空隙 `H_T = O_T \ N_T`（区间差，可能为 0 段、1 段或多段）。
   - 向后移动或向前移动超过自身时长：`H_T` 为完整原区间。
   - 同轨小幅前移（`0 < delta < 时长`）：`H_T` 只剩原区间开头未被重新占用的一段。
   - 多选不连续：每个合并后的占用块各自产生空隙。
4. **参与闭合的轨道** `P` = 所有源轨道 ∪ 所有 `syncLock == true` 的视频/音频轨（与 `_resolveRippleTrackIds` 默认一致）。字幕轨不参与。
5. **闭合顺序**：把所有 `(T, h ∈ H_T)` 按空隙起点**从右到左**处理，起点相同按轨道 id 排序，保证左侧坐标不被右侧闭合改变。对每个空隙 `h = [a, b)`，长度 `L = b - a`：
   - 在每条 `p ∈ P` 上，所有**当前**起点 `>= b` 的媒体片段（含已放置的 `M` 片段）左移 `L`。
   - 若 `p` 上存在起点 `< b` 且终点 `> a` 的非移动片段（横跨或落在空隙内，只可能出现在同步轨），该空隙在 `p` 上无法闭合：抛 `AUTO_CLOSE_BLOCKED`。
   - 左移后若 `p` 上起点 `< a` 的片段终点 `> a`，同样抛 `AUTO_CLOSE_BLOCKED`。
6. **重建与时长**：对 `P` 与所有源轨道调用 `_rewriteMediaTracks`（`clipboard.dart:320`），重叠抛 `COLLISION`；`minimumDuration` 取「所有轨道上媒体片段的最大终点」与「未参与轨道的原终点」的较大值，末尾片段被闭合左移时序列时长随之缩短（与 `RippleDeleteClips` 一致，`ripple.dart:251-266`）。
7. **字幕与标记**：与 `reject` 移动相同：`applySourceCaptionAbsolutes` → `followClipLocalCaptions` → `applyClipLocalMarkerLocals`。绝对字幕与绝对标记留在原时间；`clipLocal` 字幕/标记跟随宿主（宿主被移动或被闭合左移都跟随）；源锚定字幕源窗口不再覆盖时整条拒绝。**不**调用 `applyCaptionIntervalEdit`，不裁切、不删除绝对字幕。
8. **链接标记**：`_markMovedLinksOutOfSync(d, M)`，与既有一致。
9. **最终校验**：`ProjectDocument.fromJson` + `requireLocalEditingWritable`，再做 2.3 的转场保留检查。

**示例**（A[0,2) B[2,4) C[4,6) D[6,8)，单位秒）：移动 B，`delta = +4s` 时放置后 B[6,8) 与 D 重叠，抛 `COLLISION` 拒绝。移动 B，`delta = +6s`：放置 B[8,10)，`H = [2,4)`，C、D、B 起点 ≥ 4 左移 2，结果 A[0,2) C[2,4) D[4,6) B[6,8)。移动 B，`delta = -2s` 且 A 之前没有空隙时与 A 重叠，拒绝；若 B 前方本身是空隙则可落入，源空隙再闭合。

### 2.3 拒绝规则（全部默认拒绝：零写入、零撤销）

| 情形 | 错误码 |
| --- | --- |
| 锁定轨或锁定字段（移动片段、被左移片段） | `FIELD_LOCKED` |
| 锁定且同步锁开启的非源参与轨上有片段需左移 | `SYNC_LOCKED` |
| 放置后与未移动片段重叠，或重建时重叠 | `COLLISION` |
| 同步轨上有片段阻挡源空隙闭合 | `AUTO_CLOSE_BLOCKED`（新增） |
| 起点为负 / 视频离帧 / 音频离采样 | `NEGATIVE_TIMELINE_START` / `NOT_ON_FRAME` / `NOT_ON_SAMPLE` |
| 只移动 `transitions[]` 转场一侧 | `TRANSITION_MOVE_REQUIRES_BOTH` |
| 任一 10 种转场未被完整保留（见下） | `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL` |
| `closeSourceGap` 与非 reject 模式组合 | `AUTO_CLOSE_REQUIRES_REJECT_MODE`（新增） |
| 跨轨 | 不支持：`MoveClips` 无目标轨参数，专业拖动不换轨，本切片不新增跨轨移动。 |
| 最终 `fromJson` / 准入抛出任何 `StudioException` | 原样返回该错误码 |

**转场保留检查（不静默丢弃、不静默改接）**：auto-close 不调用 `_repairInsertTransitions` / `_repairRippleDeleteTransitions`。记录操作前全部 10 种转场的 `(id, kind, leftClipId, rightClipId)`；候选结果中必须存在同一 id、同一 kind、同一左右片段的转场，且 `cut` 等于原 `cut` 加上其左片段的实际位移（右片段位移须相同）。任一不满足即抛 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`。因此：两侧一起移动的转场随行保留；位于移动片段上游、未被闭合触及的转场保留；下游转场若两侧被同等左移则保留；源空隙两侧原本不相邻片段在闭合后相邻，不会自动生成转场。`audioEqualPower` 同样计入保留检查。

### 2.4 专业工作台 UI 入口与提交路径

1. **开关**：专业时间线工具栏（`pro_timeline_editor.dart:260-355`）在「磁吸」按钮旁新增 `TextButton`，Key `pro-timeline-auto-close-move`，`minimumSize: Size(48, 48)`，外包 `Semantics(button: true, toggled: …)`，文案「自动闭合空隙 OFF」/「自动闭合空隙 ON」。默认 **OFF**，仅会话内状态，不写入工程、不入撤销；切换工程或重新载入草稿后回到 OFF。它与「磁吸」（吸附）是两个独立开关。
2. **拖动提交**：`_commit` 在 `side == 'move'` 且开关为 ON 时调用适配器公开方法 `commitProfessionalAutoCloseMove(clipId: c.id, targetStartUs: bounded)`；返回后照常清空拖动状态。开关 OFF 时完全走原 `editClip` 路径，不读取 `nleDocument`，行为与撤销步数不变。
3. **适配器计算**：
   - 基底：`_deepCopyJsonMap` 深拷贝存储的 `_professional['nleDocument']`（经不增加热路径计数的只读视图取得），再用 `_buildCandidateNleJsonForClips(base, session.clips)` 投影当前会话片段位置，避免污染线上存储。
   - `ProjectDocument.fromJson(base)` 失败时，提示「当前工程无法用于自动闭合移动：<错误码>；工程未改动」，零写入。
   - `delta = Q.of(targetStartUs - clip.startUs, 1000000)`；调用 `applyEdit(baseDoc, MoveClips([clipId], delta, includeLinks: true, closeSourceGap: true), nextVersion: _makeVersionAllocator(baseDoc), newId: …)`。专业拖动只拖一个片段，链接伙伴按默认 `includeLinks: true` 一起移动并一起闭合各自源空隙。
   - 成功后 `_publish(result, '已移动并闭合源空隙（可撤销）', operation: 'MoveClipsAutoClose', baselineDocument: baseDoc)`，由 `_publish` 重建会话片段，**一次** `commitProfessional`，1 步撤销。
   - 捕获 `StudioException`：写 `editMessage`「自动闭合移动被拒绝：<错误码>；工程未改动」，不调用 `_publish`，不回退到 `editClip`。
4. **撤销/重做**：1 步原子撤销；`undo()` 恢复移动前的位置、源空隙、链接伙伴、同步锁跟随片段、转场 `cut` 与字幕/标记；被拒绝的移动 0 步撤销。
5. **后台任务与失效**：拒绝时不提交、不触发差异通知；成功时沿用 `_publish` → `commitProfessional` 的标准提交差异通知。

### 2.5 默认行为不变

- 开关 OFF：专业拖动仍为 `editClip`，留空隙、拒绝重叠。
- `MoveClips` 不传 `closeSourceGap` 或传 `false`：`reject` / `overwrite` / `insert` 结果不变，insert 仍在源位置留空隙。
- 基础编辑器碰撞模式选择器不新增可选项。

### 2.6 `selection_drag_display.dart` 的处理

- **保持不变**：`autoCloseInvented => false`、`technique('autoClose')` 仍为 refused / `AUTO_CLOSE_NOT_INVENTED`、`refuseAutoClose()` 仍抛该码。理由：该显示 API 描述的是 Increment 3.94 的拖动显示契约，其规格把「auto-close presented as a MoveClips mode」定义为该错误；本切片不新增 `MoveClips` 模式值，auto-close 是默认关闭的独立布尔开关。
- `AutoCloseHonestyTile` 与 `MoveModeHonestyPanel` 保持不变，继续说明普通移动不含 auto-close；因此 1.2 所列测试全部不改。
- 诚实边界：显示层仍标注 `AUTO_CLOSE_NOT_INVENTED`，而专业时间线已提供显式开关。若审核方认为这构成不一致，R2 再决定是否把显示层改为「显式开关可用、默认关闭」，并把 1.2 的两个测试文件纳入边界。

### 2.7 Agent 边界

- `studio_agent` 不改。`timeline.clip.move` 使用 `MoveClip`，`timeline.clip.moveMany` 的 `mode` 枚举不含 auto-close，且不传 `closeSourceGap`，因此 Agent 路径保持默认不闭合。Agent 显式 auto-close 留待后续单独规划。

---

## 三、跨端与 Web 兼容边界

- 文档层新增逻辑为纯 Dart，放在 `DOC/multi_move.dart`（`edit_algebra.dart` 的 part），不引入 `dart:io`。
- UI 改动复用适配器既有导入；不新增 `package:studio_document/studio_document.dart` 以外的 barrel 导入，不新增 `dart:io`。
- 不依赖平台文件、进程或原生插件；桌面与 Web 行为一致。

---

## 四、文件边界

**修改：**
1. `DOC/multi_move.dart`：`MoveClips.closeSourceGap` 参数、组合校验、`toJson` 条件字段、`_moveClips` 分派到 auto-close 实现。
2. `DOC/multi_move.dart`：新增私有 `_autoCloseMoveClips` 及区间差辅助函数（不改既有 insert 行为）。
3. `UI/professional_nle_adapter.dart`：新增公开 `commitProfessionalAutoCloseMove`，经 `_publish` 提交。
4. `UI/pro_timeline_editor.dart`：工具栏开关与 `_commit` 的 move 分支。
5. `UI/workbench_session.dart`：仅新增会话内开关字段与切换方法（不新增 `_clips` / `_professional` 直接赋值，不新增 `commitProfessional(` 调用）。

**新增测试：**
6. `packages/studio_document/test/group_b_auto_close_move_mode_20261230_test.dart`
7. `packages/studio_editor_ui/test/group_b_auto_close_move_mode_20261230_test.dart`

**明确不改：** `DOC/selection_drag_display.dart`、`UI/closed_items_entry_shell.dart`、`UI/clipboard_controls.dart`、`DOC/overwrite.dart`、`packages/studio_agent/**`、`schemas/**`、`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`、1.2 所列既有测试、`main` 分支。

**不在本切片：** 跨轨移动、auto-close 与 overwrite/insert 组合、基础编辑器 auto-close 入口、Agent 显式 auto-close、自动生成转场、`RippleDeleteClips` 行为变更。

---

## 五、定向测试矩阵 T1–T8

- **T1（文档层几何）**：单片段同轨后移到末尾空隙、前移到前方空隙、向后移动；源空隙被下游片段左移闭合；末尾闭合后序列时长缩短；多选不连续产生多段空隙从右到左闭合；同轨小幅前移只闭合未重新占用的开头段。
- **T2（链接与同步锁）**：`includeLinks: true` 时链接音频伙伴一起移动，两条源轨道各自闭合；`false` 时只移动显式片段并标记 `allowOutOfSync`；`syncLock == true` 的他轨下游片段同步左移；`syncLock == false` 的他轨不动；同步轨阻挡空隙抛 `AUTO_CLOSE_BLOCKED`。
- **T3（拒绝与零写入）**：锁定轨 `FIELD_LOCKED`、锁定同步轨 `SYNC_LOCKED`、目标重叠 `COLLISION`、`NEGATIVE_TIMELINE_START`、`NOT_ON_FRAME`、音频 `NOT_ON_SAMPLE`、`closeSourceGap` 搭配 overwrite/insert 抛 `AUTO_CLOSE_REQUIRES_REJECT_MODE`、`mode: 'close'`/`'autoClose'` 仍 `UNSUPPORTED_EDIT_MODE`；每个拒绝后文档哈希不变。
- **T4（转场与字幕）**：10 种转场各至少一例：两侧随行保留；下游两侧同等左移保留；闭合会破坏相邻关系时 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL` 且转场不被删除；`clipLocal` 字幕/标记跟随宿主，绝对字幕与标记不动。
- **T5（默认不变）**：`closeSourceGap` 缺省或 false 时 reject/overwrite/insert 结果与基线一致；insert 源位置仍留空隙；重跑 `multi_move_test.dart`、`insert_test.dart`、`overwrite_test.dart`、`ripple_close_test.dart`、`ignore_links_move_test.dart`、`s3_opened_matrix_test.dart`、`nle/selection_drag_display_test.dart`。
- **T6（UI 开关与拖动）**：开关默认 OFF，尺寸 ≥ 48×48，Key 存在；OFF 时拖动结果、空隙与撤销步数与基线一致；ON 时拖动一次后源空隙闭合，1 步撤销，undo 精确恢复，redo 重现；切换开关本身不入撤销。
- **T7（UI 拒绝）**：ON 时目标重叠、锁定轨、转场被破坏分别显示含错误码的「工程未改动」提示，零写入、零撤销，不回退到 `editClip`；链接伙伴随动。
- **T8（回归、守卫与静态检查）**：`u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规；`art_reachability/closed_items_entry_shell_test.dart` 通过；专业时间线拖动相关回归通过；修改文件不含 `dart:io`；`flutter analyze` 0 错误 0 警告。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；`/tmp/agent-repo` 未修改，未推送。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
- 不宣称 I-005 整体验收完成；`selection_drag_display` 的 `AUTO_CLOSE_NOT_INVENTED` 标注按 2.6 保留。
- 2.2 第 5 步「同步轨阻挡」与 2.3 转场保留检查是本规划的设计选择，编码前以四方审核意见为准。
