# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 6 — 选中复合片段真实可撤销就地分解（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2（已闭合四方 R1 全部必改项与非阻塞校准），待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1–5：`3e2c4038`、`97f09b6f`、`4d03e307`、`eea4d3e9`、`954f06b7`
  - Step 6 R1：`docs/plans/group-b-i007-speed-compound-nesting-step6-20261230.md`（`ddc1204c`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `ddc1204c7d4ad35e389d03af6ffc4c0d043cee83`（产品代码与 `954f06b77054e431f82946c842898d9ceffba91d` 一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`NLE` = `packages/studio_nle_ops/lib/src`，`UI` = `packages/studio_editor_ui/lib`，`DOC` = `packages/studio_document/lib`。
- **环境说明**：本切片为纯文档模型与工作台状态编辑（不依赖 `libstudio_media.so`），可在当前环境全量实测。

---

## 一、R1 四方意见闭合对照表

1. **修复 `CreateCompoundClipOp` 音视频链接写入顺序（字幕导出 #1）**：`NLE/editorial_apply.dart:623-632` 原先在 `_repack`（`Map.from` 浅拷贝替换片段对象）之后才写外层嵌套的 `linkGroupId`，导致音视频一起创建复合片段必报 `LINK_MEMBERSHIP_MISMATCH`。本切片顺手将其移至 `_repack` 之前，确保真实「音视频成对创建 → 分解 → Undo → Redo」端到端闭环。
2. **补全子轨道级效果与全部序列级效果拒绝（美术设计 #1、跨端 #3、音频提醒）**：原子前置拒绝新增「子轨 `effectIds` 非空或 `d['effects']` 中存在 `owner.kind == 'track'` 指向子轨、或 `owner.kind == 'sequence'` 指向子序列（含禁用效果）」→ `COMPOUND_DECOMPOSE_UNSUPPORTED`，防止删子序列时悬空 `REF_NOT_FOUND` 或污染父轨其他片段。
3. **补全子序列内部 `selectionGroups` 拒绝（美术设计 #2、音频 #4、跨端 #1、字幕导出 #2）**：同时检查外层嵌套与子序列内部全部片段，凡 `selectionGroupId != null` 或出现在 `d['selectionGroups'][*]['memberClipIds']` 中一律原子拒绝（`COMPOUND_DECOMPOSE_UNSUPPORTED`），绝不触碰 `RestoreSlice` 之外的 `selectionGroups`，保证 `applyNle` 逆操作校验 100% 逐字节可逆。
4. **子轨 `muted`/`solo`/`busId` 听感与路由保真（音频 #1）**：原子前置拒绝任何 `solo == true` 的子轨，及 `muted` 或 `busId` 与对应外层父轨不一致的子轨（`COMPOUND_DECOMPOSE_UNSUPPORTED`）；多余子轨克隆新建父轨时显式继承外层父轨的 `muted`/`busId`、`solo: false` 与 `sequenceId = parent['id']`。
5. **字幕轨非空判定改为扫描 `d['captions']` 且明确双方向轨匹配（音频 #2、跨端 #2、字幕导出提醒）**：不依赖恒空的字幕轨 `items`，直接扫描顶层 `d['captions']`；若子序列任一轨道挂有字幕，或存在「子序列含某类非空媒体轨但外层无对应嵌套」/「外层有某类嵌套但子序列无该类非空媒体轨」的双向不匹配，均原子拒绝（`COMPOUND_DECOMPOSE_UNSUPPORTED`）。
6. **内部转场、标记与轨道重排完整迁入/克隆（美术设计提醒、音频 #2/#5、跨端提醒、字幕导出 #3）**：
   - 内部 `d['transitions']` 除平移 `cut` 与更新 `trackId` 外，同步改写 `sequenceId = parent['id']`（共享克隆时生成新转场 ID）；
   - 内部 `d['markers']` 除平移时间外，同步改写 `sequenceId = parent['id']` 并将标记 ID 写入 `parent['markerIds']`（共享克隆时生成新标记 ID）；
   - 目标轨半开区间重叠预检显式排除即将移除的外层嵌套片段本身（音频 #3）；
   - 新建父轨（紧邻外层父轨上方，按更高 `order` 方向插入）后对父序列全部轨道按 `0, 1, 2, ...` 重新连续编号 `order`，杜绝 `DUPLICATE_ORDER` / `PARENT_MISMATCH`。
7. **其余校准（音频/跨端/字幕导出提醒）**：补充 `sampleRate` 一致性检查；任何非全透明（`alpha > 0`，含半透明）且与父序列不同的子序列 `backgroundRGBA` 均拒绝；写明分解后工作台选区默认选中新还原片段（`_publish:1096`）、会话级外层片段静音随外层 ID 移除自然清理；对齐 §4/§5 测试编号与 `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0612_3_linux_test.dart` 路径。

---

## 二、范围与非目标

### 本切片范围（Step 6：单实例真实可撤销复合片段分解 + `CreateCompoundClipOp` 链接序修复）
1. **修复 `CreateCompoundClipOp` 链接写入顺序（`NLE/editorial_apply.dart:623-632`）**：将外层音视频嵌套的 `linkGroupId` 赋值移到 `_repack` 之前，使音视频成对复合片段可通过 `CreateCompoundClipOp` 正常创建。
2. **NLE 层单实例安全分解模式（向后兼容）**：
   - `DecomposeCompoundClipOp({required this.clipId, this.onlySelected = false})`（`NLE/ops.dart:302-308`）：`onlySelected == false` 保持原 `_decomposeCompound` 零改动；`onlySelected == true` 进入 `_decomposeSelectedCompound`。
   - **实例范围**：展开选中嵌套片段 `clipId`；若其属于一个 2 成员链接组（一视频一音频、同父序列、同子序列 `id` 与 `version`、同 `timelineRange` 与 `sourceRange`），则将这对音视频外层嵌套作为同一复合实例一并展开，其余独立实例（即便引用同一子序列）保持不动。
   - **严格原子前置拒绝（违反任一条不改动任何文档数据）**：
     - 缺失片段 / 非 `sequence` 源 / 子序列缺失 → `COMPOUND_NOT_FOUND`；
     - 历史引脚（`source['version'] != childSeq['version']`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`historical-pin`）；
     - 裁切过（`sourceRange.start != 0`、`sourceRange.duration != childDur` 或 `timelineRange.duration != childDur`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`trimmed`）；
     - 变速过（`timeMap.kind != 'linear'`、`rate != 1` 或挂载 `studio.fx/speedCurve`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`retimed`）；
     - 外层嵌套挂有任何效果（含禁用效果或 `ownerId == nestClipId`）或 `enabled == false` → `COMPOUND_DECOMPOSE_UNSUPPORTED`（`outer-effects-or-disabled`）；
     - 外层嵌套有非规范链接组（非上述 2 成员同实例音视频对）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`outer-link-group`）；
     - 源/目标父轨或子轨锁定 → `TRACK_LOCKED`；外层嵌套 `lockedFields` 非空 → `FIELD_LOCKED`；
     - 外层嵌套被任意转场（含禁用或效果型转场参数）引用、被字幕/标记直接锚定 → `COMPOUND_DECOMPOSE_UNSUPPORTED`；
     - 外层嵌套或子序列任一内部片段带 `selectionGroupId` 或出现在 `d['selectionGroups'][*]['memberClipIds']` → `COMPOUND_DECOMPOSE_UNSUPPORTED`（`selection-group`）；
     - 子序列存在序列级效果（`owner.kind == 'sequence'`，含禁用）或子轨级效果（`owner.kind == 'track'` 或 `childTrack['effectIds']` 非空，含禁用）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`；
     - 子序列画布/帧率/`sampleRate`/色彩与父序列不同，或 `backgroundRGBA` 非全透明（`alpha > 0`）且与父序列不同 → `COMPOUND_DECOMPOSE_UNSUPPORTED`；
     - 子轨 `solo == true`，或子轨 `muted`/`busId` 与对应外层父轨不一致 → `COMPOUND_DECOMPOSE_UNSUPPORTED`（`child-track-routing-mismatch`）；
     - 顶层 `d['captions']` 存在指向子序列轨道的字幕，或子序列非空媒体轨类型集合与外层嵌套轨类型集合不完全一致（双向校验）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`；
     - 目标轨半开区间重叠（**显式排除即将移除的外层嵌套片段本身**）→ `OVERLAPPING_CLIPS`（绝不波纹推挤或静默覆盖）。
   - **单层展开、多轨映射、完整迁入/深拷贝与唯一重排**：
     - 仅展开一层，内部嵌套复合片段保持嵌套；
     - 每类轨的首条非空子轨（按 `order`）落回对应外层嵌套所在父轨；同类型多余非空子轨按相对顺序在紧邻上方（更高 `order` 方向）新建父轨（设置 `sequenceId = parent['id']`、`muted`/`busId` 继承外层父轨、`solo: false`），并重排父序列全部轨道 `order` 为 `0, 1, 2, ...`；
     - 恢复后片段 `timelineRange.start = nestStart + innerStart`，`duration` 不变，仅 `_repack` 受影响轨道；
     - 移除外层链接组；若全文档无其他片段再引用该子序列，保留内部原 ID 迁入父序列（同步平移内部转场 `cut` 并更新 `sequenceId` + `trackId`；同步平移内部标记时间、更新 `sequenceId` 并写入 `parent['markerIds']`）后删除子序列；若子序列仍被其他实例引用，保留子序列并对展开内容做确定性新 ID 深拷贝重映射（片段、效果/关键帧/`ownerId`、内部链接组、内部转场含 `sequenceId`/`trackId`、内部标记含 `sequenceId`/`parent['markerIds']`），零 `DUPLICATE_ID`。
3. **专业工作台接线与 1 步 Undo/Redo**：
   - `UI/professional_nle_adapter.dart` 新增 `decomposeSelectedCompound()`：仅在根序列非嵌套编辑态执行；校验当前选区为单个复合片段或成对链接音视频复合实例（否则给中文状态提示且不写文档/不入 Undo），调用 `applyNle(DecomposeCompoundClipOp(clipId: primaryId, onlySelected: true))`；分解后按 `_publish:1096` 默认选中新还原片段，原外层嵌套的会话级静音状态随外层 ID 移除自然失效；
   - `UI/professional_workbench_panels.dart` 在 `pro-compound`（「创建复合片段」）旁新增按钮 `Key('pro-decompose-compound')`（「分解复合片段」）。

### 非目标（留给后续切片）
- 不支持已裁切、已变速、带外层效果、带子轨/序列级效果、带字幕或历史引脚的复合片段分解（显式原子拒绝）。
- 不修改既有 `p12-compound-decompose` 演示按钮与 `decomposeCompoundClipPreview`。
- 不修改 Agent 路由（`agent_approval_diff_card.dart` 保持既有测试通过）。
- 不修改 `u3` 白名单、schema 或任何既有测试文件；不翻转诚实门。

---

## 三、修改文件清单（仅编码阶段修改）

1. `packages/studio_nle_ops/lib/src/ops.dart`
2. `packages/studio_nle_ops/lib/src/editorial_apply.dart`
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`
4. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
5. 新增 `packages/studio_nle_ops/test/group_b_i007_step6_decompose_selected_20261230_test.dart`（覆盖 T1–T5）
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_i007_step6_decompose_selected_ui_20261230_test.dart`（覆盖 T6–T7）

既有测试文件与 `u3` 白名单一律不改，既有测试原样重跑。

---

## 四、测试与验收矩阵（T1–T8）

- **T1（单轨与音视频成对创建→分解→Undo→Redo 逐字节往返）**：分别对单视频与音视频成对片段经 `CreateCompoundClipOp` 创建（同步验证链接写入顺序修复）再以 `DecomposeCompoundClipOp(clipId: ..., onlySelected: true)` 分解：验证内部片段、效果/关键帧、内部链接组、内部转场（`sequenceId`/`trackId`/`cut`）与内部标记（`sequenceId`/`parent['markerIds']`）完整还原、子序列已删除，且 1 步 Undo/Redo 逐字节往返无损。
- **T2（共享子序列单实例分解 + 深拷贝 ID 重映射）**：同一子序列在父序列有 2 个独立实例 `N1`、`N2`，仅对 `N1` 执行 `onlySelected: true`：验证 `N2` 与子序列完整保留，`N1` 展开内容使用不冲突新 ID（片段、效果 `ownerId`、内部链接组、内部转场 `sequenceId`/`trackId`、内部标记 `sequenceId`/`parent['markerIds']`），零 `DUPLICATE_ID`，Undo/Redo 逐字节可逆。
- **T3（多轨同类型展开 + 轨道 `order` 重排 + 路由一致 + 内部嵌套保留一层）**：子序列含 2 条视频轨 + 1 条音频轨，展开时第 1 条视频轨落回原轨、第 2 条视频轨在上方新建父轨且继承外层 `muted`/`busId`、父序列全部轨道 `order` 严格连续无重号；二层嵌套保持嵌套不被穿透展开。
- **T4（全量原子拒绝条件）**：逐一覆盖历史引脚、裁切、变速（2× / `speedCurve`）、外层效果（含禁用）、外层禁用、轨锁（`TRACK_LOCKED`）、`lockedFields`（`FIELD_LOCKED`）、外层转场、外层锚定字幕/标记、外层及子序列内部 `selectionGroups`、子序列级效果（含禁用）、子轨道级效果（含禁用）、子轨 `solo == true` 与 `muted`/`busId` 不一致、子序列挂顶层 `d['captions']`、双向轨类型不匹配、非全透明异色 `backgroundRGBA` / `sampleRate` 不一致、目标轨真实重叠（`OVERLAPPING_CLIPS`）——全部报错且文档哈希零变化。
- **T5（向后兼容）**：`DecomposeCompoundClipOp(clipId: ...)` 默认 `onlySelected: false` 保持原行为。
- **T6（UI 按钮 `pro-decompose-compound` 与 1 步 Undo/Redo）**：选中单视频或成对链接音视频复合片段点击 `pro-decompose-compound` 真实分解、默认选中新还原片段并入 1 步 Undo/Redo；选中空选区、普通片段或无关多选给出中文提示且不写文档/不入 Undo。
- **T7（既有演示按钮与 Agent 路由零回归）**：原样重跑 `packages/studio_editor_ui/test/phase12_workbench_assembly_test.dart`、`packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0612_3_linux_test.dart`、`packages/studio_editor_ui/test/capability_d2_editorial_20261228_test.dart`、`packages/studio_editor_ui/test/professional/professional_nle_adapter_test.dart`、`packages/studio_editor_ui/test/agent_nest_routing_ag13_20261225_test.dart`。
- **T8（全量回归与静态检查）**：原样重跑 `packages/studio_nle_ops/test/` 全套、`u3` 守卫（0 新增违规）；`flutter analyze` 6 文件 0 问题；产品 UI 零 `dart:io`；诚实门保持不变。

---

## 五、诚实边界与流程守则

- 本稿为 R2，只读修订规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
