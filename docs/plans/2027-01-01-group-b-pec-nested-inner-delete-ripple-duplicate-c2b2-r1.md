# 组 B #1（PEC）切片 ②-c2-b2：复合片段内层多轨时间线的删除、波纹删除与复制副本 — 纯规划 R1

> **For agentic workers:** 规划使用 superpowers:brainstorming、superpowers:writing-plans；审核使用 superpowers:requesting-code-review、superpowers:receiving-code-review；编码使用 superpowers:using-git-worktrees、superpowers:test-driven-development、superpowers:subagent-driven-development（无子代理时用 superpowers:executing-plans）；测试使用 superpowers:verification-before-completion、superpowers:systematic-debugging。按下方复选框执行。本 R1 只提交规划，齐 4/4 审核前不改任何 `.dart`。

- 日期：2027-01-01（Asia/Shanghai，UTC+8）
- 认领：啾啾；独立工作区 `/workspace/studio-jiujiu-pec-c2b2-20270101`；分支 `jiujiu/pec-c2b2-20270101`
- 基线：`origin/feat/studio-foundation-20261125` @ `9ac0f08d6713c0f5e7508ec185e5ad16ca374f79`（含 ②-c2-b1 合入 `83214bd4` 与 M66 R2 合入 `16d5d18e`）。本文行号均指该基线。
- 上位规划：`docs/plans/2027-01-01-group-b-pec-nested-editing-ui-c2b-r1.md` §2 第 70 行定义 ②-c2-b2。
- 状态：纯规划 R1 27f4dbf0 已通过 4/4 审核；R3 为实现代码，待 4/4 代码审查，未合入。本次不改共享 `docs/plans/HANDOFF.md`，由合并方下次更新台账时登记。

**Goal:** 用户进入多层复合片段后，可在内层多轨时间线上删除所选片段（原位留空隙）、波纹删除所选片段（同轨后续片段左移闭合空隙）以及复制所选片段（副本紧接源片段或落到同轨下一个可容纳的空隙）；每次操作都是外层工程统一历史中的一条，可单步撤销、重做。

**Architecture:** 在 ②-c2-b1 的 `NestedStructuralEdit` / `CommitNestedWriteback` 上新增三种结构编辑类型。控制器在子序列副本上完成删除、左移或插入副本并重建空隙，文档层在同一事务中清理或深拷贝被删/被复制片段拥有的顶层效果，并同步选择组；写回后由控制器按操作类型校验结果边界，再经现有 `_publish` 写入同一工程与统一历史。

**Tech Stack:** Flutter / Dart、`package:material_ui/material_ui.dart`、studio_document 有理数 `Q`、`WorkbenchLocaleScope`、`EditingBayPalette`。

## Global Constraints

- 遵守 `docs/studio/DEVELOPMENT-PROCESS.md`，顺序为规划设计 → 审核优化 → 编码 → 测试。实现中发现规划缺口时，先补规划、记录修改并重新送审。
- 新 UI 只使用 `package:material_ui/material_ui.dart`。零弹窗：不使用 `showDialog`、`showModalBottomSheet`、`Dialog`、`AlertDialog`。不引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`。
- 新增按钮在所有平台均为 ≥48×48 dp。颜色全部来自 `EditingBayPalette.of(context)`，不写硬编码 `Color(0x...)`。
- 文案提供 zhHans、en、ja、es、ar，读取 `WorkbenchLocaleScope.maybeOf(context)`；缺少作用域时为简体中文。零 `runtimeType.toString()`，用户界面不出现内部术语「剪映式」。不用 `DateTime.now`、`Timer.`，不烧录字幕或标记。
- 不改 schema v10、跨端/RTC 协议、`SetAudioTrackState`、syncLock、音频 prepare/poll/dispatch、limiter。不合入 main，不 force-push。
- 嵌套深度最多 8；时间区间左闭右开。测试逐文件串行运行（`--concurrency=1 --timeout=30s`）。
- 保持容器总时长：三种操作都不改变当前子序列及路径上各层的时长；时长变化策略属于 ②-c2-b5。

## 1. 现状：已完成与真实缺口

### 1.1 ②-c2-b1 已进入代码（不再列为待做）

`git diff --name-status 83214bd4^1 83214bd4` 共 9 个文件：规划文档、`packages/studio_document/lib/nest_edit.dart`、`packages/studio_document/test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart`、`packages/studio_editor_ui/lib/nested_compound_editor_controller.dart`、`nested_compound_editor_view.dart`、`nested_inner_timeline_i18n.dart`、`nested_inner_timeline_view.dart`、`workbench_session.dart`，以及 `packages/studio_editor_ui/test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart`。

| 能力 | 位置（基线 `9ac0f08d`） |
|---|---|
| 结构编辑类型只有 `move`、`split`、`trimIn`、`trimOut` | `packages/studio_document/lib/nest_edit.dart:674`，`NestedStructuralEdit` 在 `:678`，字段 `clipId`、`kind`、`rightClipId` |
| 写回时按结构编辑同步顶层效果；要求目标片段在写回前后都存在 | `packages/studio_document/lib/nest_edit.dart:1089-1094` 调用 `_syncNestedStructuralEffects`（`:1217`），`oldLoc == null || newLoc == null` 时抛 `REF_NOT_FOUND`（`:1254`） |
| 路径回写时若工程存在转场或亮度擦除效果则失败关闭 | `packages/studio_document/lib/nest_edit.dart:1133-1135` |
| 控制器统一入口 `editNestedEditorStructure`，含 dryRun 预览、路径锁、转场、字幕轨、链接、锚点、变速、专业数据、历史版本、字段锁检查 | `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:1579` 起 |
| 分割、移动、修剪的公开方法 | 同文件 `:1494`、`:1550`、`:1561` |
| 空隙重建 `_rebuildInnerTrackGaps` | 同文件 `:2093` |
| 结果边界校验 `_structuralResultIsBounded`：要求序列数量与各序列时长不变、片段数量只允许因分割 +1、其他片段时间与源区间不变、非路径共享实例保持固定版本 | 同文件 `:2157` |
| 内层工具条已有分割、吸附、前后微调、缩小、放大 | `packages/studio_editor_ui/lib/nested_inner_timeline_view.dart:821-940`（`nested-inner-toolbar`、`nested-inner-split` 等） |
| 内层 5 语文案目录与错误码映射 | `packages/studio_editor_ui/lib/nested_inner_timeline_i18n.dart:7-43`、`errorKeyForCode` |
| 内层激活时 split 快捷键已接入；`deleteSelection`、`extractSelection`、`duplicateSelection` 仍提示返回主时间线 | `packages/studio_editor_ui/lib/workbench_session.dart:5073-5106`（`:5094-5096`） |

### 1.2 真实缺口

1. 在基线代码中检索 `delete`、`ripple`、`duplicate`、`删除`、`复制`、`副本`，内层控制器、内层画布和内层文案目录中没有任何删除、波纹删除或复制实现（仅有 `errDuplicateId` 与 `DUPLICATE_ID` 等重名校验）。
2. `_syncNestedStructuralEffects` 要求目标片段写回后仍存在，删除后会抛 `REF_NOT_FOUND`；也没有为副本深拷贝效果的分支。
3. `_structuralResultIsBounded` 要求片段数量不减少、其他片段不移动，会把合法的删除和波纹删除判为 `errDurationSideEffect`。
4. 删除片段后，`effects` 中 `owner.kind == 'clip'` 且 `owner.id` 为该片段的效果会触发 `REF_NOT_FOUND`（`packages/studio_document/lib/project_semantics.dart:454-456`）；`selectionGroups[].memberClipIds` 引用被删片段也会触发 `REF_NOT_FOUND`（同文件 `:404-406`）。
5. 根时间线已有删除（`deleteSelected`，`workbench_session.dart:5521`，留空隙）、提取/波纹删除（`extractSelected`，`:5605`，同轨后续片段左移）和复制（`duplicateSelected`，`:5563`，副本放在源片段末尾并把同轨后续片段右移）。内层不能照搬根复制的右移：右移可能越过固定的容器末端，属于 ②-c2-b5 的时长变化。

## 2. 方案对比

| 方案 | 优点 | 问题 | 结论 |
|---|---|---|---|
| A：内层直接调用根时间线的 `DeleteClip`、`RippleDeleteClips`、`PasteClips` | 复用已有代数 | 这些命令作用于根序列，且 `RippleDeleteClips` 读取 `d['sequences'][0]`（`packages/studio_document/lib/ripple.dart`）；无法沿进入路径写回，也无法同步效果与固定版本 | 不采用 |
| B：扩展 `NestedStructuralEditKind`，在 `CommitNestedWriteback` 同一事务内完成效果清理/深拷贝与选择组同步 | 沿用 ②-c2-b1 的路径、固定版本、单步历史；旧调用不传新类型时行为不变 | 需要扩展结果边界校验 | 采用 |
| C：先写回子序列，再单独提交一次效果清理 | 文档层改动少 | 两次写入产生两条历史，撤销一次会留下悬空效果引用 | 不采用 |
| D：复制采用根时间线的右移插入 | 与根时间线一致 | 可能越过容器末端或改变容器时长 | 不采用，改为紧接其后或下一个可容纳空隙 |

## 3. 与剪映、Adobe Premiere Pro 的交互对齐

| 操作 | 剪映复合片段 | Adobe Premiere Pro 嵌套序列 | 本切片行为 |
|---|---|---|---|
| 删除 | 选中内部片段后按 Delete 或点删除，片段移除，原位置留下空隙，其他片段不动 | Lift（`;`）移除片段并留下空隙 | 工具条「删除」和 Delete / Backspace：移除所选内层片段，原位变为空隙，同轨及其他轨片段不动 |
| 波纹删除 | 选中内部片段后波纹删除，后续片段前移闭合空隙 | Extract（`'`）移除并闭合空隙；Ripple Delete 同理 | 工具条「波纹删除」和 Shift+Delete / Shift+Backspace：移除所选片段，同一内层轨道上起点不早于被删片段末端的片段整体左移被删片段的时长，片段之间原有空隙保持不变 |
| 复制 | 选中片段复制，副本出现在其后可用位置 | Ctrl/⌘+C 再粘贴到播放头，可能覆盖 | 工具条「复制」和 Ctrl/⌘+D：副本优先紧接源片段末端；该处空间不足时，从源片段末端向右找同轨第一个能容纳副本时长的空隙；都不满足时内联提示且不修改工程。不覆盖、不右移其他片段 |
| 撤销重做 | 一次删除或复制对应一次撤销 | 每次编辑由工程历史管理 | 每次完成的删除、波纹删除或复制写入外层工程统一历史一条；撤销、重做自动回到发生编辑的层级（沿用 ②-c2-a/b1） |

与根时间线的差异需在实现记录中写明：根复制会右移后续片段，内层复制不右移，以保持容器总时长。

## 4. 编辑规则

### 4.1 目标选择

- 三种操作都作用于 `nestedEditorState.selectedClipId`。没有选中片段时内联提示 `errNoSelection`，不修改工程。
- 快捷键只在 `professional.isNestedEditorActive` 时走内层分支，不改变根时间线选区。

### 4.2 删除（留空隙）

1. 从目标轨道 `items` 中移除该片段，调用 `_rebuildInnerTrackGaps` 以原序列时长重建空隙。
2. 文档层删除 `effects` 中所有 `owner.kind == 'clip' && owner.id == clipId` 的效果。
3. 文档层从 `selectionGroups[].memberClipIds` 中移除该片段；成员清空的选择组整组移除。
4. 被删片段若是内层复合片段，其引用的子序列定义保留在 `sequences` 中，不删除，以便撤销和历史固定版本继续可解析。
5. 成功后清空内层选中。

### 4.3 波纹删除（同轨闭合）

1. 记录被删片段的末端 `e` 与时长 `d`，移除片段。
2. 同一轨道上 `start >= e` 的片段整体左移 `d`；`start < e` 的片段不动。由于后续片段起点不早于 `e`，左移后起点不早于被删片段起点，不会出现负时间。
3. 只影响目标轨道，其他内层轨道不动；链接音视频同步属于 ②-c2-e。
4. 左移的片段若带字幕或标记锚点、链接关系，或 `timelineRange` 被字段锁定，整体拒绝并内联提示，避免字幕、标记与画面错位。
5. 效果清理与选择组同步同 §4.2；左移片段自身的效果不变（效果关键帧相对片段本地时间）。
6. 重建空隙，序列时长不变，末端空隙相应变长。

### 4.4 复制副本

1. 副本为源片段的深拷贝，新 ID 由 `_collectAllJsonIds` 保证全局唯一（前缀 `nested-dup-`），版本号由版本分配器生成；名称、源区间、`timeMap`、启用状态与源片段一致。
2. 放置位置：若 `[e, e + d)` 在同轨内没有任何片段且 `e + d <= 序列时长`，放在此处；否则从 `e` 向右扫描同轨空隙（含末端空隙），取第一个长度 `>= d` 且末端不超过序列时长的空隙，副本左对齐放入；找不到则内联提示 `errNoRoomForDuplicate`。
3. 文档层为副本深拷贝源片段拥有的全部效果（含静态效果与任意类型关键帧，复制不裁剪关键帧），分配新效果 ID、新关键帧 ID，`owner.id` 改为副本 ID，并写入副本的 `effectIds`。
4. 副本不加入源片段的选择组或链接组。
5. 成功后选中副本。

### 4.5 支持范围与失败关闭

| 条件 | 删除 | 波纹删除 | 复制 |
|---|---|---|---|
| 未选中片段 | 拒绝 `errNoSelection` | 同左 | 同左 |
| 只读工程、过期路径、活动面板会话或事务 | 沿用 b1 拒绝 | 同左 | 同左 |
| 路径上复合容器 `source` / `source.version` 字段锁 | 拒绝 | 拒绝 | 拒绝 |
| 目标轨道锁定 | 拒绝 | 拒绝 | 拒绝 |
| 工程存在转场或亮度擦除效果 | 沿用 b1 拒绝 | 同左 | 同左 |
| 字幕轨道上的片段 | 拒绝 `errCaption` | 同左 | 同左 |
| `linkGroupId` 非空或在 `linkGroups` 中 | 拒绝 `errLinked`，留到 ②-c2-e | 同左 | 同左 |
| 字幕或标记锚定在目标片段 | 拒绝 `errAnchored`；字幕/标记绑定迁移仍属 ②-c2-b2 后续，不在本刀 | 同左 | 同左 |
| `professionalData['clips'][id]` 为非空 Map（专业数据、调节层、蒙版等） | 拒绝 `errProfessional`；专业数据的清理与深拷贝需与 `_publish` 同一撤销步写入，留到 ②-c2-b2 后续 | 同左 | 同左 |
| 目标片段带变速、速度曲线、倒放、定格 | 允许（整体移除） | 允许 | 允许（深拷贝 `timeMap`） |
| 目标片段是指向历史版本的内层复合片段 | 允许，保留子序列定义 | 允许 | 允许，副本保持同一固定版本 |
| 目标带 motionMask 或其他关键帧效果 | 允许，随片段一并删除其拥有的效果 | 允许 | 允许，深拷贝 |
| 同轨后续片段被锚定、链接或 `timelineRange` 锁定 | 不适用 | 拒绝 | 不适用 |
| 同轨没有可容纳副本的位置 | 不适用 | 不适用 | 拒绝 `errNoRoomForDuplicate` |

所有拒绝都不修改工程 JSON、`professionalData` 和 `undoDepth`，只显示内联提示，不弹窗。

## 5. 数据写入与撤销语义

### 5.1 文档层

在 `packages/studio_document/lib/nest_edit.dart` 中：

- `NestedStructuralEditKind`（`:674`）新增 `delete`、`rippleDelete`、`duplicate`。
- `NestedStructuralEdit`（`:678`）新增可选字段 `duplicateClipId`，仅 `duplicate` 使用；`toJson()` 仅在非空时输出，旧的四种类型序列化结果不变。
- `_syncNestedStructuralEffects`（`:1217`）在现有「前后都必须存在」检查之前分流：
  - `delete` / `rippleDelete`：要求目标在写回前存在、写回后不存在，且 `rightClipId`、`duplicateClipId` 为空；删除该片段拥有的全部效果；同步选择组。`rippleDelete` 另校验同轨后续片段只发生相同的左移量。
  - `duplicate`：要求源片段前后都存在且时间、源区间不变；`duplicateClipId` 非空、写回前不存在、写回后与源片段同轨；按 §4.4 深拷贝效果。
  - 其余类型保持 ②-c2-b1 逻辑。
- 不传 `structuralEdit` 的旧写回结果保持不变。

### 5.2 控制器

在 `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart` 中：

- 新增 `deleteNestedEditorClip({bool ripple = false})` 与 `duplicateNestedEditorClip()`，内部复用 `editNestedEditorStructure` 的准备、校验、写回和发布流程；`NestedInnerEditRequest.time` 对这三种类型不使用，传 `doc.Q.of(0)`。
- 按 §4.5 做支持范围检查；波纹删除额外检查后续片段。
- 写回后调用按类型扩展的 `_structuralResultIsBounded`：
  - 删除：当前子序列片段数 −1，目标不存在，其余片段时间与源区间不变；
  - 波纹删除：片段数 −1，目标不存在，同轨 `start >= e` 的片段恰好左移 `d`，其他片段不变；
  - 复制：片段数 +1，新增片段为 `duplicateClipId`，其余片段不变；
  - 所有序列数量与时长不变，非路径共享实例保持固定版本（沿用 b1）。
- 成功后经 `_publish(afterDoc, '已更新复合片段内容', operation: 'CommitNestedWriteback')` 写入，并调用 `session.attachNestedEditContextToLastUndo`，`operationKind` 为 `delete`、`rippleDelete` 或 `duplicate`，保证单步跨层撤销、重做。

### 5.3 界面与快捷键

- `packages/studio_editor_ui/lib/nested_inner_timeline_view.dart` 工具条 `nested-inner-toolbar` 在 `nested-inner-split` 之后新增 `nested-inner-delete`、`nested-inner-ripple-delete`、`nested-inner-duplicate` 三个 `OutlinedButton`，未选中时禁用，样式沿用现有按钮并取色于 `EditingBayPalette.of(context)`，最小尺寸 `_minTouch`。
- `packages/studio_editor_ui/lib/workbench_session.dart:5094-5096`：内层激活时 `deleteSelection` 调用 `deleteNestedEditorClip()`，`extractSelection` 调用 `deleteNestedEditorClip(ripple: true)`，`duplicateSelection` 调用 `duplicateNestedEditorClip()`；其余仍提示返回主时间线的快捷键不变。按键映射位于 `desktop_interaction.dart`，本切片不改。

## 6. 严格文件范围（R3 起 9 个）

| # | 文件 | 变更 |
|---|---|---|
| 1 | `docs/plans/2027-01-01-group-b-pec-nested-inner-delete-ripple-duplicate-c2b2-r1.md` | 本文档；实施后追加实测和修改记录 |
| 2 | `packages/studio_document/lib/nest_edit.dart` | 修改：新增三种结构编辑类型、`duplicateClipId`、效果清理/深拷贝与选择组同步 |
| 3 | `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart` | 修改：删除、波纹删除、复制入口与校验，扩展结果边界校验 |
| 4 | `packages/studio_editor_ui/lib/nested_inner_timeline_view.dart` | 修改：工具条三个按钮 |
| 5 | `packages/studio_editor_ui/lib/nested_inner_timeline_i18n.dart` | 修改：新增按钮与错误文案的 5 语目录及错误码映射 |
| 6 | `packages/studio_editor_ui/lib/workbench_session.dart` | 修改：仅内层激活分支的三个快捷键 |
| 7 | `packages/studio_editor_ui/test/group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart` | 新增：T1–T12 |
| 8 | `packages/studio_document/test/nle/compound/nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart` | 新增：D1–D5 |
| 9 | `packages/studio_editor_ui/test/group_b_pec_nested_editing_ui_20270101_test.dart` | R3 修改：仅同步既有 ②-c2-a T8 断言 |

不改 `nested_compound_editor_view.dart`、`desktop_interaction.dart`、`professional_keymaps.dart`、共享 barrel `studio_editor_ui.dart` 和 `analysis_options.yaml`；除 R3 纳入的上述第 9 个文件中的 T8 外，不改任何既有测试。

### 6.1 并发避让（零重叠核对）

2027-01-01 开工前已 `git fetch`，远端 `origin/feat/studio-foundation-20261125` 为 `9ac0f08d`，并核对 `docs/plans/HANDOFF.md` 08:45 在途登记及各在途工作区的最新规划版本。

| 在途切片 | 已核对版本 | 涉及文件 | 与本切片交集 |
|---|---|---|---|
| 美术设计 M67 | R2 `1d04e213` | `studio_desktop_shell_app.dart`、`inspector_speed_curve_editor.dart`、`ai_workbench_actions.dart`、`default_workbench_live_preview.dart`、新增 i18n 文件与测试 | 空 |
| 跨端 X54 | R3 `d01bc4e8`（待 R4） | `agent_multistep_composer.dart`、`creation_drafts.dart`、`device_pairing_panel.dart`、`desktop_interaction.dart`、新增 i18n 文件与测试 | 空 |
| 字幕导出 C51 | R3 `81fad2ec` | `caption_batch_diagnostics_panel.dart`、`pro_timeline_editor.dart`、新增 i18n 文件与测试 | 空 |
| 音频 A52 | R4 `812e0a3f` | `media_bin_panel.dart`、`professional_keymaps.dart`、`program_compositor_monitor.dart`、新增 i18n 文件与测试 | 空 |
| 啾啾 PEC ②-c3-b3 | R1 `3ab07d1b` | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`group_b_pec_compound_clip_color_grade_20261231_test.dart`、`group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart` | 空 |
| 另一 bot 账号 | HANDOFF.md 双账号分工表 | `preview_transform_handle_overlay.dart`、`caption_bilingual_sidecar_audit_strip.dart`、`offline_media_relink_panel.dart`、`audio_v024_parity_diagnostics_strip.dart`、`desktop_interaction.dart`、`professional_keymaps.dart` 等 | 空 |

X54、C51、A52 规划正文提到 `workbench_session.dart`，均是声明不改该文件或说明调用关系，不是修改目标。编码前与合入前再次 fetch 并核对。

## 7. 多语言、RTL 与动态皮肤

- 在 `NestedInnerTimelineTextKey` 新增 `delete`、`rippleDelete`、`duplicate`、`errNoSelection`、`errNoRoomForDuplicate`，五张表都补齐，键和占位符一致。
- 阿拉伯语下工具条按 RTL 排列；时间轴、时间和数值保持 LTR；用户片段名称不翻译。
- 新按钮的前景、边框、禁用态颜色全部来自 `EditingBayPalette.of(context)`，在 `darkPro`、`lightStudio`、`highContrastDark`、`highContrastLight` 与 4 个强调色下可读。

## 8. 实施步骤（纯 RED → GREEN）

### Task 1：纯 RED 界面测试

**Files:** 新增文件 7。

- [x] 从 `packages/studio_editor_ui/test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart` 复制夹具与辅助函数（含 F1：B 内 clip-v1 为 [1,3)，clip-v2 为 [5,7)，序列时长 8 秒），不修改该既有测试。
- [x] 按 §9 写 T1–T12，先运行 `timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart`，预期因找不到三个新按钮而失败，记录 RED 输出。

### Task 2：文档层

**Files:** 修改文件 2；新增文件 8。

- [x] 先写 D1–D5 并运行 `timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart`，预期失败。
- [x] 按 §5.1 实现，重跑至通过；再跑 `test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart` 与 `test/nle/compound/nested_writeback_test.dart` 确认旧行为不变。

### Task 3：控制器

**Files:** 修改文件 3。

- [x] 按 §4、§5.2 实现删除、波纹删除、复制与边界校验。

### Task 4：界面、文案与快捷键

**Files:** 修改文件 4、5、6。

- [x] 按 §5.3、§7 实现三个按钮、5 语文案与三个内层快捷键分支。
- [x] 重跑文件 7 至 T1–T12 全部通过。

### Task 5：静态分析、串行回归与记录

- [x] 执行 §10 命令，记录结果，在本文档追加实测与修改记录，提交后送 4/4 代码审查。

## 9. TDD 验收矩阵

除特别说明外，先进入 B 内层并选中 clip-v1。

| 用例 | 真实交互 | 基线 RED | GREEN 通过条件 |
|---|---|---|---|
| T1 删除留空隙 | 点 `nested-inner-delete` | 找不到按钮 | clip-v1 消失，[1,3) 变为空隙，clip-v2 仍为 [5,7)，序列时长 8 秒，`undoDepth +1`，选中清空 |
| T2 删除快捷键 | 撤销后按 Delete，再撤销后按 Backspace | 快捷键提示返回主时间线 | 两次都删除 clip-v1，各增加一条历史；根时间线选区不变 |
| T3 波纹删除 | 点 `nested-inner-ripple-delete`；另用 Shift+Delete | 找不到按钮 | clip-v2 左移到 [3,5)，[0,1) 空隙不变，末端空隙变长，序列时长不变 |
| T4 复制紧接其后 | 点 `nested-inner-duplicate`；另用 Ctrl/⌘+D | 找不到按钮 | 副本位于 [3,5)，源区间与名称同 clip-v1，新 ID，副本被选中，clip-v2 不动 |
| T5 复制到下一个空隙 | 先把 clip-v2 左移到 [3,5)，再选 clip-v1 复制 | 找不到按钮 | [3,5) 被占用，副本落到 [5,8) 内的 [5,7)；再构造无空隙场景，提示 `errNoRoomForDuplicate` 且工程不变 |
| T6 效果 | 给 clip-v1 加静态效果与 opacity 关键帧，分别删除和复制 | 找不到按钮 | 删除后该片段拥有的效果被移除，文档可解析；复制后副本效果与关键帧 ID 独立、数值相同；撤销恢复 |
| T7 失败关闭 | 分别构造未选中、锁定轨、字段锁、链接片段、字幕锚点、标记锚点、非空专业数据、字幕轨片段、转场；波纹删除时后续片段带标记锚点 | 找不到按钮 | 各自显示内联提示；工程 JSON、`professionalData`、`undoDepth` 不变；无 Dialog |
| T8 单步跨层撤销重做 | 在更深层删除，返回上层复制，回到主时间线后连续撤销、重做，撤销后做新编辑 | 找不到按钮 | 每次操作一条历史；自动回到对应层级；片段、空隙、效果、选择组和祖先版本一起恢复；重做恢复相同 ID；新编辑清空重做 |
| T9 特殊片段 | 删除带变速的片段；复制指向历史版本的内层复合片段；删除内层复合片段 | 找不到按钮 | 均成功；副本保持同一固定版本；被删复合片段的子序列定义仍保留 |
| T10 iOS 与 Android | iOS 390×844；Android 390×844 与 844×390，点三个新按钮 | 找不到按钮 | 三个按钮均 ≥48×48 dp，无溢出，纵向滑动不触发编辑 |
| T11 五语种与 RTL | 无 `WorkbenchLocaleScope` 进入，再切换 zhHans、en、ja、es、ar | 找不到按钮 | 默认简体中文；五语显示对应按钮与错误文案；阿拉伯语工具条 RTL，时间轴保持 LTR |
| T12 皮肤与红线 | 切换 4 皮肤 × 4 强调色后执行三种操作 | 找不到按钮 | 按钮颜色等于当前 `EditingBayPalette`；选中与层级保留；静态扫描无旧 Material 导入、弹窗、硬编码颜色、`runtimeType.toString()` 和用户可见「剪映式」 |

| 文档用例 | 操作 | 通过条件 |
|---|---|---|
| D1 | `delete` 带效果且属于选择组的片段 | 片段、其拥有的效果和选择组成员一并移除；空选择组移除；文档通过校验 |
| D2 | `rippleDelete` | 同轨后续片段左移被删时长，其他轨不动，无负时间 |
| D3 | `duplicate` 带静态与关键帧效果 | 副本效果、关键帧 ID 独立，`owner.id` 为副本 |
| D4 | 非法输入：删除后目标仍存在、副本 ID 已存在、非 duplicate 携带 `duplicateClipId` | 分别抛 `INVALID_RANGE`，原文档不变 |
| D5 | 不传 `structuralEdit`，以及 b1 四种类型 | 序列化与结果和基线一致 |

## 10. 静态分析与串行回归

```bash
cd /workspace/studio-jiujiu-pec-c2b2-20270101/packages/studio_editor_ui
timeout 120 flutter analyze --no-pub \
  lib/nested_compound_editor_controller.dart \
  lib/nested_inner_timeline_view.dart \
  lib/nested_inner_timeline_i18n.dart \
  lib/workbench_session.dart \
  test/group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart

for f in \
  test/group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart \
  test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart \
  test/group_b_pec_nested_editing_ui_20270101_test.dart \
  test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart; do
  timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s "$f" || break
done

cd /workspace/studio-jiujiu-pec-c2b2-20270101/packages/studio_document
timeout 120 dart analyze lib/nest_edit.dart test/nle/compound/nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart
timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart
timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart
timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_writeback_test.dart
```

已知既有基线失败：`group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart` T4、`u9_playhead_preservation_lp10_lp11_20261225_test.dart` T5、`i18n_main_workbench_wiring_20261231_test.dart` T6、`group_a_step1_undo_panel_20261228_test.dart` T8。如补充运行，须单独记录并与基线比对，不得计为通过。

## 11. 总清单完整保留

以下三份总清单和 PEC 队列同时保留，任何一份都不能替代另一份。

### 11.1 组 A（五项）

1. Undo/Redo（含面板会话与剪映交互对齐；本切片接入跨层撤销）。
2. Agent 时间线路由。
3. 跨端工程互通与归档。
4. 后台任务中心。
5. 全量测试。

### 11.2 组 B（四项）

1. 时间线预览与导出一致（PEC），含 PEC 遮罩对齐。
2. 美术设计与商业化 UI 工作台。
3. 音频 / 字幕 / 跨端三条专项线收口。
4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实可视化交互用例。先完成跨平台用例设计目录，再按同一目录多平台落地执行。Web 降低优先级，不删除、不标为通过。

### 11.3 2026-12-31 商业化新增两项

1. 全站多语言接入：将 studio_i18n_a11y 5 语种与 RTL 逐步接入主工作台及各面板，替代硬编码文案。
2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

### 11.4 PEC 队列

| 项 | 状态与内容 |
|---|---|
| ① | 已合入 |
| ②-a | 已合入：多叶子复合片段调色与离屏组透明度 |
| ②-b | 已合入：复合片段内部上轨调节层 |
| ②-c1 | 已合入：递归复合片段调色 |
| ②-c2-a | 已合入：多层复合片段进入/返回、时间游标、重命名、启用/停用 |
| **②-c2-b** | ②-c2-b1 已合入（`83214bd4`）；**②-c2-b2 R3 已实现（删除、波纹删除、复制），②-c2-a T8 回归已修正，待 4/4 代码审查**；②-c2-b2 后续仍保留：字幕/标记绑定迁移、专业数据与调节层的删除清理和复制深拷贝、蒙版等其他关键帧的分割同步；②-c2-b3 内层新建与分解复合片段、②-c2-b4 接入完整 ProTimelineEditor、②-c2-b5 时长变化策略均待处理 |
| ②-c2-c | 待处理：内层新增/删除轨道、跨轨移动、从素材库添加素材、轨道锁定 |
| ②-c2-d | 待处理：内层调色、动画、蒙版检查器，独立旁通调节层，内层单独预览 |
| ②-c2-e | 待处理：共享复合实例、独立副本、链接音视频同步编辑、历史快照升级 |
| ②-c2-f | 待处理：Agent 时间线路由和旧 Phase 6 面板迁移，撤销历史面板跨层跳转 |
| ②-c2-g | 待处理：变速、倒放、定格及转场嵌套路径的 UI 时间换算 |
| ②-c3-a | 已合入：递归复合容器 transform2d |
| ②-c3-b1 | 已合入 |
| ②-c3-b2 | 已合入：带蒙版的调节层与调节层 transform2d |
| ②-c3-b3 | 纯规划 R1 `3ab07d1b` 审核中：无调色复合片段与深度 2 透明单叶快速路径蒙版 |
| ②-c3-c | 待处理：嵌套内部线性叠化 dissolve |
| ②-c3-d | 待处理：其余嵌套转场、根序列参与转场的复合片段、复合片段上方根调节层转场 |
| ②-c3-e | 待处理：历史 snapshot pin |
| ②-c3-f | 待处理：组合错切及变换路径统一核对 |
| ②-c3-g | 待处理：嵌套 0 号底轨调节层、I-007 嵌套变速 |
| ③-a | 已合入：原生 sm_export 解码器复用与 rasterEffectsFrames |
| ③-b | 已合入：Web 转场窗口逐帧 rasterEffectsFrames |
| ④ | 待处理：真机 / 真实产物验证 |
| ⑤ | 暂停：全量测试，等待其他功能和 UI 完成后继续 |

## 12. 诚实口径声明

本 R1 提交只新增规划文档，没有生产代码，没有运行本切片的实现测试。后续验证限于云端 Linux 静态分析和串行 Flutter/Dart 测试。不宣称物理真机验收、真实桌面 `libstudio_media.so` / `studio_media.wasm` 最终链接产物像素 0-LSB、付费接口、模型权重下载、商店发行或六端全量测试通过，不宣称 PEC 整体完成或 I-023 关闭。本切片完成后也只代表 ②-c2-b2 的删除、波纹删除与复制部分完成，不代表 ②-c2-b2 全部完成或 ②-c2-b 全部完成。

## 13. R1 修改记录

| 日期 | 版本 | 作者 | 修改内容 |
|---|---|---|---|
| 2027-01-01 | R1 | 啾啾 | 新建纯规划；对照已合入的 ②-c2-b1 区分已完成与缺口；确定删除、波纹删除、复制的交互规则、支持范围、文档层效果与选择组同步、单步撤销和 8 文件范围；将字幕/标记绑定迁移、专业数据清理与深拷贝、其他关键帧分割同步保留为 ②-c2-b2 后续；核对与 M67、X54、C51、A52、PEC ②-c3-b3 及另一 bot 账号零文件重叠。待 4/4 审核。 |
| 2027-01-01 | R2 | 啾啾 | 基于已通过 4/4 审核的 R1 27f4dbf0 完成纯 RED → GREEN 实现；新增 D1–D5 与 T1–T12、3 个内层工具条按钮、5 语文案和 3 个内层快捷键；记录实际静态分析、串行测试结果及 ②-c2-a T8 回归。保持严格 8 文件范围，未改既有测试。 |
| 2027-01-01 | R3 | 啾啾 | 扩为 9 文件，更新既有 ②-c2-a T8：未选中时断言内层 errNoSelection 提示且文档不变，选中后断言仅删除内层片段并撤销恢复；保留根片段保护、Escape 返回和草稿切换断言。记录 R3 实测结果。 |

## 14. R2 实现与实测记录

### 14.1 纯 RED

在修改任何生产代码之前，两次串行运行均失败：

- studio_document D1–D5：exitCode=1，00:00 +0 -1，测试加载失败。NestedStructuralEditKind 没有 delete、rippleDelete、duplicate，NestedStructuralEdit 没有 duplicateClipId；5 条用例未进入执行。
- studio_editor_ui T1–T12：exitCode=1，00:45 +0 -12。T1 输出为 Found 0 widgets with key nested-inner-delete；T2 中快捷键未删除内层片段。

### 14.2 GREEN 与静态分析

| 检查 | 结果 |
|---|---|
| studio_editor_ui 5 个涉及文件 flutter analyze --no-pub | No issues found! |
| studio_document 2 个涉及文件 dart analyze | No issues found! |
| group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart T1–T12 | +12 -0 |
| group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart ②-c2-b1 | +14 -0 |
| group_b_pec_nested_editing_ui_20270101_test.dart ②-c2-a | **+12 -1**，T8 |
| workbench_final_4tokens_skin_closure_m62_20270101_test.dart M62 | +5 -0 |
| nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart D1–D5 | +5 -0 |
| nested_inner_structural_edit_c2b1_20270101_test.dart 文档层 ②-c2-b1 | +4 -0 |
| nested_writeback_test.dart（从仓库根目录运行） | +5 -0 |

合计 56 条通过、1 条失败。所有测试逐文件串行执行。

### 14.3 已知回归与测试边界

- **阻塞回归**：既有 group_b_pec_nested_editing_ui_20270101_test.dart T8（第 1002–1006 行）在内层未选中片段时发送 deleteSelection，期望出现 nested-editor-notice。该键只显示旧提示 shortcutReturnMainNotice（返回主时间线）。本切片按 §4.1 显示内层提示 errNoSelection，根片段仍未被删除，但旧断言失败。R1 规定不改任何既有测试，因此本提交保留该既有测试。建议审核方同意把该既有测试作为第 9 个文件，仅将第 1006 行改为断言 nested-inner-error，并保留根片段数量不变的断言。合入前须解决此回归。
- 与根时间线的差异：根时间线复制会把同轨后续片段右移；内层复制只放入源片段之后第一个可容纳的空隙，不右移其他片段，容器总时长不变。
- T7 覆盖未选中、锁定轨、字段锁、链接片段、字幕锚点、标记锚点、专业数据、字幕轨、转场，以及波纹删除后续片段的标记锚点。文档校验层不允许字幕轨包含 items（CAPTION_TRACK_ITEMS），因此字幕轨用例验证该校验，并验证选中字幕 ID 时三种操作均被拒绝。内层转场由既有本地编辑准入以 TRANSITION_PROFILE_UNSUPPORTED 拒绝；内层后续片段带标记时，波纹删除由既有本地编辑准入以 MARKER_IDS_MISMATCH 拒绝。这些情况均未修改工程。
- T9 验证了变速片段删除、内层复合片段复制后保持相同固定版本，以及删除内层复合片段后子序列定义仍保留；该用例复制的复合片段指向当前版本，未单独构造指向历史版本的复合片段。

R2 验证仍限于云端 Linux 静态分析和串行 Flutter/Dart 测试，§11 三张总清单与 §12 的诚实口径声明保持不变。

## 15. R3 既有 T8 回归修正与实测记录

- 修改前：既有 ②-c2-a T8 在内层未选中片段时删除，期望出现旧提示 `nested-editor-notice`（返回主时间线）。
- 修改后：该用例断言未选中时显示 `nested-inner-error` 和「请先在内层时间线选中一个片段。」，文档及撤销深度不变；随后进入第三层选中叶子片段并删除，断言仅该内层片段消失、产生一条撤销记录，点击内层撤销后文档完整恢复。根片段数量与内容保持不变，原有 Escape 逐层返回和草稿切换清除导航的断言均保留。
- 范围依据：字幕导出、音频、美术设计三位独立审核方均同意扩大范围。编写 R3 时尚未看到跨端的投票；R3 须取得 4/4 代码审查后才能合入，不合入 R2。
- 相对 R2 `aac25d8d` 仅修改既有 T8 测试和本文档，生产代码未改。

| 检查 | R3 结果 |
|---|---|
| studio_editor_ui 6 个涉及文件 flutter analyze --no-pub | No issues found! |
| studio_document 2 个涉及文件 dart analyze | No issues found! |
| group_b_pec_nested_editing_ui_20270101_test.dart ②-c2-a | +13 -0（含 T8） |
| group_b_pec_nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart T1–T12 | +12 -0 |
| group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart ②-c2-b1 | +14 -0 |
| nested_inner_delete_ripple_duplicate_c2b2_20270101_test.dart D1–D5 | +5 -0 |

逐文件串行共 44/44 通过；另先单独运行更新后的 T8，1/1 通过（不重复计入 44）。§14.3 记录的是 R2 当时的阻塞回归，已由本节修正。验证仍限于云端 Linux，§11 三张总清单与 §12 的诚实口径声明保持不变。
