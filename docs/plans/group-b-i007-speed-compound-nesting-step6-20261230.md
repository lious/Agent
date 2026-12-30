# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 6 — 选中复合片段真实可撤销就地分解（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1–5：`3e2c4038`、`97f09b6f`、`4d03e307`、`eea4d3e9`、`954f06b7`
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `954f06b77054e431f82946c842898d9ceffba91d`。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`NLE` = `packages/studio_nle_ops/lib/src`，`UI` = `packages/studio_editor_ui/lib`，`DOC` = `packages/studio_document/lib`。
- **环境说明**：本切片为纯文档模型与工作台状态编辑（不依赖 `libstudio_media.so`），可在当前环境全量实测。

---

## 一、现状核查（按 `954f06b7` 只读审计）

1. **工作台只有创建复合片段、缺少真实可撤销的就地分解**：
   - `UI/professional_nle_adapter.dart:2305-2317` 已提供 `compound()`（按钮 `pro-compound`，「创建复合片段」，`UI/professional_workbench_panels.dart:222-226`），走 `applyNle(CreateCompoundClipOp(...))` 写实文档并入 1 步 Undo/Redo。
   - 但 `UI/phase6_workbench_panels.dart:858-862` 的「就地分解」（`p12-compound-decompose` → `decomposeCompoundClipPreview`，`UI/professional_workbench_controller.dart:7712-7735`）只操作演示模型 `inst-demo`，不写实文档、不入 Undo 历史。
2. **既有 `DecomposeCompoundClipOp` 的局限与兼容约束**：
   - `NLE/editorial_apply.dart:645-751` 现行 `_decomposeCompound` 会把同一父序列中指向同一子序列的**全部**实例一起展开，且不检查裁切、变速、外层效果、历史引脚、`lockedFields`、外层转场、共享子序列 `DUPLICATE_ID` 及多轨同类型扩展。
   - 既有测试约束（均**不修改**）：
     - `packages/studio_nle_ops/test/phase5b_editorial_ops_test.dart:587-678` 依赖 `DecomposeCompoundClipOp(clipId: ...)` 默认行为；
     - `packages/studio_editor_ui/test/phase12_workbench_assembly_test.dart:164-193`、`commercial_ui_interactive_0612_3_linux_test.dart:134-144`、`capability_d2_editorial_20261228_test.dart:165-182` 依赖原 `p12-compound-decompose` 演示按钮行为；
     - `packages/studio_editor_ui/test/agent_nest_routing_ag13_20261225_test.dart:615-622` 断言 Agent「解除复合片段 / 拆开复合片段」仍为未识别；
     - `u3` 守卫（`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`）限制写路径，经 `applyNle` 发布可保持 **0 新增白名单**。

---

## 二、范围与非目标

### 本切片范围（Step 6：单实例真实可撤销复合片段分解）
1. **NLE 层新增单实例安全分解模式（向后兼容）**：
   - `DecomposeCompoundClipOp({required this.clipId, this.onlySelected = false})`（`NLE/ops.dart:302-308`）：`onlySelected == false` 保持原 `_decomposeCompound` 零改动；`onlySelected == true` 进入新实现 `_decomposeSelectedCompound`。
   - **实例范围**：展开选中嵌套片段 `clipId`；若其属于一个 2 成员链接组（一视频一音频、同父序列、同子序列 `id` 与 `version`、同 `timelineRange` 与 `sourceRange`），则将这对音视频外层嵌套作为同一复合实例一并展开，其余独立实例（即便引用同一子序列）保持不动。
   - **严格原子前置拒绝（违反任一条不改动任何文档数据）**：
     - 缺失片段 / 非 `sequence` 源 / 子序列缺失 → `COMPOUND_NOT_FOUND`；
     - 历史引脚（`source['version'] != childSeq['version']`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`historical-pin`）；
     - 裁切过（`sourceRange.start != 0`、`sourceRange.duration != childDur` 或 `timelineRange.duration != childDur`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`trimmed`）；
     - 变速过（`timeMap.kind != 'linear'`、`rate != 1` 或挂载 `studio.fx/speedCurve`）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`retimed`）；
     - 外层嵌套挂有任何效果（含禁用效果或 `ownerId == nestClipId`）或 `enabled == false` → `COMPOUND_DECOMPOSE_UNSUPPORTED`（`outer-effects-or-disabled`）；
     - 外层嵌套有非规范链接组（非上述 2 成员同实例音视频对）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`outer-link-group`）；
     - 源/目标轨或子轨锁定 → `TRACK_LOCKED`；外层嵌套 `lockedFields` 非空 → `FIELD_LOCKED`；
     - 外层嵌套被任意转场（含禁用或效果型转场参数）引用、被字幕/标记直接锚定、或属于 `selectionGroups` → `COMPOUND_DECOMPOSE_UNSUPPORTED`（保证 `RestoreSlice` 覆盖全部改动集合，Undo/Redo 逐字节可逆）；
     - 子序列存在序列级效果（`ownerKind == 'sequence'`）、画布/帧率/色彩与父序列不同、不透明且不同于父序列的 `backgroundRGBA`（透明或与父序列相同则放行，保证「创建后立即分解」必成功）；
     - 轨类型不匹配：子序列含某类非空媒体轨（如音频轨或字幕轨）但本实例无对应外层嵌套轨（防止静默丢音频/字幕或凭空多出原本未播放的声音）→ `COMPOUND_DECOMPOSE_UNSUPPORTED`（`unmatched-child-track-kind`）；
     - 目标轨区间重叠：展开后任一片段与父目标轨其他媒体片段半开区间重叠 → `OVERLAPPING_CLIPS`（绝不波纹推挤或静默覆盖）。
   - **单层展开、多轨映射与共享子序列 ID 重映射**：
     - 仅展开一层，内部嵌套复合片段保持嵌套；
     - 每类轨的首条子轨（按 `order`）落回对应外层嵌套所在父轨，同类型多余子轨按相对顺序在紧邻上方新建父轨（克隆子轨设置）；
     - 恢复后片段 `timelineRange.start = nestStart + innerStart`，`duration` 不变，仅 `_repack` 受影响轨道；
     - 移除外层链接组；若全文档无其他片段再引用该子序列，保留内部原 ID 迁入父序列（同步平移内部转场 `cut`、字幕与标记时间并更新 `trackId`）并删除子序列；若子序列仍被其他实例引用，保留子序列并对展开内容做确定性新 ID 深拷贝重映射（片段、效果/关键帧、`ownerId`、内部链接组、转场、字幕/锚点与标记），避免 `DUPLICATE_ID`。
2. **专业工作台接线与 1 步 Undo/Redo**：
   - `UI/professional_nle_adapter.dart` 新增 `decomposeSelectedCompound()`：校验当前选区为单个复合片段或成对链接音视频复合实例（否则给明确中文状态提示且不入 Undo），调用 `applyNle(DecomposeCompoundClipOp(clipId: primaryId, onlySelected: true))`；
   - `UI/professional_workbench_panels.dart` 在 `pro-compound`（「创建复合片段」）旁新增按钮 `Key('pro-decompose-compound')`（「分解复合片段」），绑定 `controller.decomposeSelectedCompound`。

### 非目标（留给后续切片）
- 不支持已裁切、已变速、带外层效果或历史引脚的复合片段分解（显式原子拒绝）。
- 不修改既有 `p12-compound-decompose` 演示按钮与 `decomposeCompoundClipPreview`。
- 不修改 Agent 路由（`agent_approval_diff_card.dart` 保持既有测试通过）。
- 不修改 `u3` 白名单、schema 或任何既有测试文件；不翻转诚实门。

---

## 三、目标设计

### 3.1 `NLE/ops.dart` & `NLE/editorial_apply.dart`
1. `DecomposeCompoundClipOp`（`NLE/ops.dart:302-308`）增加可选具名参数 `this.onlySelected = false`。
2. `NLE/editorial_apply.dart`：
   - `_decomposeCompound` 首行判断 `if (op.onlySelected) return _decomposeSelectedCompound(d, op, ids);`，原路径一字不改；
   - `_decomposeSelectedCompound` 依次执行：实例定位与链接对解析 → 全部前置校验（锁/引脚/裁切/变速/效果/转场/锚点/`selectionGroups`/子序列元数据/轨类型匹配） → 目标轨映射与新建多轨 → 目标轨半开区间重叠预检 → 迁入或深拷贝重映射（片段、效果、内部链接组、内部转场、字幕、标记） → 移除外层嵌套与外层链接组 → 按剩余引用计数决定删除或保留子序列 → `_repack` 受影响轨道；
   - 全流程运行于 `NLE/engine.dart` 的独立克隆上，经 `_validateNests`、`_recomputeDuration` 与 `ProjectDocument.fromJson` 校验后生成 `RestoreSlice`，确保 1 步 Undo/Redo 逐字节无损往返。

### 3.2 `UI/professional_nle_adapter.dart` & `UI/professional_workbench_panels.dart`
1. `decomposeSelectedCompound()`：
   - 仅允许根序列非嵌套编辑态；
   - 选中 0 个、非复合片段或无关多选 → 设中文提示并返回（不写文档、不入 Undo）；
   - 选中 1 个复合片段，或恰好选中 2 个同属一链接组的音视频复合片段对 → 取主 `clipId` 调 `applyNle(DecomposeCompoundClipOp(clipId: primaryId, onlySelected: true))`；失败时由 `applyNle` 捕获 `StudioException` 显示状态提示且文档零变动。
2. `UI/professional_workbench_panels.dart:222-226`：在 `pro-compound` 右侧增加 `Key('pro-decompose-compound')`（「分解复合片段」）。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_nle_ops/lib/src/ops.dart`
2. `packages/studio_nle_ops/lib/src/editorial_apply.dart`
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`
4. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
5. 新增 `packages/studio_nle_ops/test/group_b_i007_step6_decompose_selected_20261230_test.dart`（覆盖 T1–T5）
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_i007_step6_decompose_selected_ui_20261230_test.dart`（覆盖 T6–T7）

既有测试文件与 `u3` 白名单一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（创建→分解→Undo→Redo 逐字节往返）**：单轨视频与音视频成对复合片段经 `CreateCompoundClipOp` 创建后，用 `DecomposeCompoundClipOp(clipId: ..., onlySelected: true)` 分解：验证内部片段、效果/关键帧、内部链接组与位置全部还原、子序列已删除，且 1 步 Undo 逐字节恢复分解前复合态、Redo 逐字节恢复分解态。
- **T2（共享子序列单实例分解 + 深拷贝 ID 重映射）**：同一子序列在父序列有 2 个独立实例 `N1`、`N2`，仅对 `N1` 执行 `onlySelected: true`：验证 `N2` 与子序列完整保留，`N1` 展开内容使用不冲突新 ID（含效果 `ownerId`、内部链接组、转场、字幕锚点、标记），零 `DUPLICATE_ID`，Undo/Redo 逐字节可逆。
- **T3（多轨同类型展开 + 内部嵌套保留一层）**：子序列含 2 条视频轨 + 1 条音频轨，展开时第 1 条视频轨落回原轨、第 2 条视频轨在上方新建父轨且保持相对顺序；子序列内部若含二层嵌套，分解后保持为嵌套片段不被穿透展开。
- **T4（全量原子拒绝条件）**：逐一覆盖历史引脚、裁切、变速（2× / `speedCurve`）、外层效果（含禁用）、外层禁用、轨锁（`TRACK_LOCKED`）、`lockedFields`（`FIELD_LOCKED`）、外层转场、外层锚定字幕/标记、`selectionGroups`、子序列轨类型不匹配、目标轨重叠（`OVERLAPPING_CLIPS`）——全部报错且文档哈希零变化。
- **T5（向后兼容）**：`DecomposeCompoundClipOp(clipId: ...)` 默认 `onlySelected: false` 仍保持原行为。
- **T6（UI 按钮 `pro-decompose-compound` 与 1 步 Undo/Redo）**：在工作台选中复合片段点击 `pro-decompose-compound` 真实分解并入 1 步 Undo/Redo；选中成对链接音视频复合实例一键分解；选中空选区、普通片段或无关多选给出中文提示且不写文档/不入 Undo。
- **T7（既有演示按钮与 Agent 路由零回归）**：原样重跑 `phase12_workbench_assembly_test.dart`、`capability_d2_editorial_20261228_test.dart`、`professional_nle_adapter_test.dart`、`agent_nest_routing_ag13_20261225_test.dart`。
- **T8（全量回归与静态检查）**：原样重跑 `packages/studio_nle_ops/test/` 全套、`u3` 守卫（0 新增违规）；`flutter analyze` 对全部 6 文件 0 问题；产品 UI 零 `dart:io`；诚实门保持不变。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读审计并起草规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
