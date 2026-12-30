# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 1（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `c6fcb11bf84845e91d0c7469b54a55021d6d74d5`（父提交 `ceec55864634d1beb3231012ac541422e2356db6`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按 `c6fcb11b` 核对。
- **路径缩写**：`UI` = `packages/studio_editor_ui/lib`，`DOC` = `packages/studio_document/lib`，`TEST` = `packages/studio_editor_ui/test`，`DOCTEST` = `packages/studio_document/test`。
- **需求来源**：`docs/studio/closed-items-assignment-20261210.md:38` 规定「I-007 和复合嵌套一起做，避免两队各做一半」；`docs/studio/spec/s16.md:41` 将「I-007 变速重映射与Compound/Nest」列为 planned；ADR 0123 / 0126 / 0129 / 0130 记录 I-007 仍为 partial；字幕连续输入撤销 R1（`docs/plans/group-b-caption-text-undo-grouping-20261230.md:45`）盘点其为多切片工程。
- **实测方式**：把 `c6fcb11b` 用 `git archive` 导出到 `/workspace/i007-audit/repo`，只在该副本中加入临时探针测试并运行；`/tmp/agent-repo` 保持干净（`git status --short` 为空）。

---

## 一、现状核查（只读，按 `c6fcb11b`）

### 1.1 已实现的复合 / 嵌套能力

| 能力 | 位置 | 现状 |
| --- | --- | --- |
| `MakeCompound` | `DOC/nest_edit.dart:8-19`，实现 `21-312` | 新建子序列，把选中片段按包围区间起点重定位后移入子序列，父区间替换为 `source.kind=sequence` 的固定版本嵌套片段，嵌套片段 `timeMap` 为线性速率 1（`208`）。外部 AV 链接报 `COMPOUND_EXTERNAL_LINK`（`89-91`），锁定轨 `FIELD_LOCKED`，区间内未选片段 `COLLISION`，工程含转场时报 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（`125-127`），环与深度 > 8 由 `NestResolver` 拒绝。**不调用** `requireLocalEditingWritable`（`311` 直接 `fromJson`）。 |
| 工作台「创建复合片段」 | `UI/professional_workbench_panels.dart:221-224` → `UI/professional_nle_adapter.dart:2201-2211` | 走 `studio_nle_ops` 的 `CreateCompoundClipOp`（`packages/studio_nle_ops/lib/src/editorial_apply.dart:317-486`），语义与 `MakeCompound` 基本一致，经 `applyNle`（`1350-1384`）校验逆操作后 `_publish` 一步撤销。 |
| `UpgradeNest` | `DOC/nest_edit.dart:323-370`，实现 `372-610` | 把选中嵌套片段从 `fromVersion` 改指向在线子序列 `toVersion`；时长变化时按 `fit` / `trim` / `ripple` 处理（`497-526`）。非根宿主报 `FEATURE_NOT_IMPLEMENTED`（`413-415`）。 |
| `openNested` | `DOC/open_nested.dart:32-121` | 只读解析固定版本的子时间线；历史版本需 `retainedSources` 与快照字节。不是编辑入口。旧壳只读入口见 `UI/closed_items_entry_shell.dart:98-120, 159-167`。 |
| `CommitNestedWriteback` | `DOC/nest_edit.dart:644-716`，实现 `896-1099` | 沿 `entryPath` 写回子序列编辑，保留各层旧定义到 `retainedSources`，逐层按 `NestLayerPolicy` 处理时长（`_applyNestLengthPolicy` `795-841`），最后 `requireLocalEditingWritable`（`1097`）。 |
| 工作台可编辑进入与写回 | `enterNestedEditable` `UI/professional_nle_adapter.dart:1627-1667`；`trimNestedChildClip` `1693-1747`；`editNestedChildDurationUs` `1749-1769`；局部撤销 `1771-1801`；`discardNestedExit` `1803-1822`；`evaluateNestedWriteback` `1976-2144`；`commitNestedExit` `2146-2150` | 子序列编辑只改内存工作副本 `nestedChildWorkingCopy`（`UI/professional_workbench_controller.dart:2418-2420`），写回时一次 `CommitNestedWriteback` 并 `_publish` 一步撤销。面板按钮在 `UI/phase6_workbench_panels.dart:841-921`。Agent `timeline.nest.commitWriteback` 复用同一评估函数（`UI/agent_approval_diff_card.dart:1183-1191, 1261, 1337`）。 |
| Phase 12「打包 / 步入 / 分解 / 循环检测」 | `UI/professional_workbench_controller.dart:7649-7770` | 仅对内存演示数据 `_demoCompoundBase()` 做预览，注释写明「Preview only: do not write undo history」，不作用于工程。 |

### 1.2 变速与嵌套相遇时的实测结果

| # | 场景 | 实测结果（副本探针） | 根因 |
| --- | --- | --- | --- |
| G1 | 把带变速曲线的片段创建为复合片段 | 文档层 `MakeCompound` 与工作台 `compound()` 都成功，曲线随片段进入子序列；但该文档 `requireLocalEditingWritable` 报 `REF_NOT_FOUND`。工作台进入子序列后**原样写回**（子序列未改）也报 `REF_NOT_FOUND`，工程不变、嵌套栈不弹出，用户被卡在子时间线里。之后对其他片段做变速等编辑仍可成功，曲线效果保留在存储文档中。 | `requireSpeedCurveProfile` 只在 `DOC/speed_curve.dart:330` 的 `sequences[0]` 中查找曲线所属片段；子序列中的所属片段找不到即 `REF_NOT_FOUND`（`343-345`）。 |
| G2 | 对子序列内的片段设置 / 移除变速曲线 | `SetSpeedCurve(子序列内片段)` 报 `CLIP_NOT_FOUND`；工作台 `applyInspectorSpeedCurve` 同样提示「找不到所选片段：CLIP_NOT_FOUND」。 | `_speedCurveEdit` 只扫描 `DOC/edit_algebra.dart:1298` 的 `sequences[0]`（查找 `1341-1351`，移除时 `1302-1310`、`1320-1328`）。 |
| G3 | 复合片段自身为常速 2x（时间线工具栏 `0.5x/1x/1.5x/2x` → `rateStretchSelected`，`UI/workbench_session.dart:4315-4354`，按钮 `UI/pro_timeline_editor.dart:310-313`） | 变速成功：嵌套片段时间线时长 2s、源时长 4s、速率 2。进入子序列后**不改子序列直接写回**，报 `UPGRADE_POLICY_UNSUPPORTED`，无法退出写回。 | `_applyNestLengthPolicy` 用「子序列时长 != 嵌套片段**时间线**时长」判断时长是否变化（`DOC/nest_edit.dart:802`）；速率不为 1 时二者天然不等，于是要求策略；而工作台只在子序列时长变化时才传策略（`UI/professional_nle_adapter.dart:1998-2006, 2028-2031`），传入 `null` 即被拒（`805-807`）。 |
| G4 | 复合片段自身为 2x，子序列时长改变后写回 | `clamp`（映射为 `trim`）与 `ripple` 都成功，但嵌套片段速率被改回 1，源时长被改成新子序列时长，用户设置的 2x 被静默丢弃；`extend` 报 `NEST_EXTEND_OVERLAP`。 | `trim` / `ripple` 分支固定写 `rate: 1`（`DOC/nest_edit.dart:831, 838`）；`fit` 重算速率（`821-823`）。`UpgradeNest` 的 `trim` / `ripple` 同样固定速率 1（`516, 523`）。 |
| G5 | 复合片段自身挂变速曲线，子序列时长改变后写回 | `fit` / `trim` / `ripple` 均报 `TIME_MAP_MISMATCH`，工程不变（拒绝是安全的，但错误码不能说明原因）。子序列时长不变时写回成功并保留曲线。 | 时长策略改写嵌套片段的 `sourceRange` / `timeMap`，与曲线的时长、源时长、平均速率不再一致，`requireSpeedCurveProfile` 报 `TIME_MAP_MISMATCH`（`DOC/speed_curve.dart:358-365`）。 |
| G6 | 子序列内片段为常速 2x，点「子片段 −1帧」 | 工作副本中该片段时间线时长变为 59/30 s，源时长也被写成 59/30 s，但 `timeMap.rate` 仍为 2；写回 `clamp` 报 `TIME_MAP_MISMATCH`。 | `trimNestedChildClip` 把 `sourceRange.duration` 直接设为新的时间线时长（`UI/professional_nle_adapter.dart:1728-1730`），没有乘以速率。 |
| G7 | 子序列内片段挂变速曲线，点「子片段 −1帧」后写回 | 报 `REF_NOT_FOUND`（与 G1 同因），并且源时长被改成时间线时长，曲线不变量被破坏。 | 同 G1、G6。 |
| G8 | 复合片段的预览 / 导出 | `TimelineVideoGraph` 对含复合片段的工程报 `REF_NOT_FOUND`（普通工程正常）。 | `DOC/timeline_graph.dart:117-118` 用 `source.id` 查 `assets`，序列来源不在其中。这是「嵌套运行时」未打开的实际表现。 |

补充：`UpgradeNest` 在子序列时长未变时也会按策略改写嵌套片段（`497-526` 没有「未变化」分支）；对速率为 1 的嵌套片段结果与原值一致，对已变速的嵌套片段 `trim` / `ripple` 会把速率改回 1。

### 1.3 必须保持不动的诚实门

- `DOC/speed_mapping_display.dart:16` `speedNestRuntimeClosed = 'SPEED_NEST_RUNTIME_CLOSED'`，`51` `nestRuntimeOpened => false`，`52` `inChildPersistOpened => false`，`151-153` `refuseNestRuntime()`。
- `DOC/track_edit_availability_display.dart:57` `nestRuntimeOpened => false`。
- 断言这些值的测试：`DOCTEST/nle/retime/speed_mapping_display_test.dart:13, 111, 118`、`DOCTEST/nle/track_edit_availability_display_test.dart:17, 113`、`tools/tests/test_s4_speed_mapping_display.py:46`。
- `docs/studio/spec/s4-speed-mapping-display-v1.md:75` 定义 `SPEED_NEST_RUNTIME_CLOSED` 为「要求启动嵌套运行时或子时间线内持久化编辑」。本步只修正文档层准入、曲线编辑定位与写回 / 升级的时长策略，不实现嵌套片段的预览与导出渲染（G8），因此**不翻转**上述标志，也不改只读嵌套提示。

---

## 二、Step 1 范围

### 2.1 本步交付

1. **子序列内变速曲线可准入**（修 G1）：曲线所属片段在任一序列中都能被找到并校验。
2. **子序列内片段可设置 / 移除变速曲线**（修 G2）：文档层定位扩展到全部序列，并推进所属序列版本。
3. **已变速复合片段的写回与升级保留自身速率**（修 G3、G4）：以嵌套片段 `sourceRange.duration` 作为「它引用的子序列时长」，`trim` / `ripple` 保留嵌套片段原有常速。
4. **复合片段自身挂曲线且子序列时长变化时明确拒绝**（修 G5）：新增错误码 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，不静默改写曲线。
5. **子片段 ±1 帧按常速换算源时长，曲线片段明确拒绝**（修 G6、G7）。
6. 以上写回仍是一次 `_publish`，一步撤销；拒绝时工程与撤销栈不变。

### 2.2 留给 Step 2 及以后

- 嵌套片段的预览 / 导出渲染（G8，多序列合成），以及据此重新审定 `nestRuntimeOpened` / `SPEED_NEST_RUNTIME_CLOSED`。
- 在子时间线工作副本内直接编辑子片段的常速或变速曲线（目前子序列内只有 ±1 帧按钮）。
- `enterNestedEditable` 读取在线子序列（`UI/professional_nle_adapter.dart:1641-1643`）而非 `openNested` 的固定版本；历史固定版本的进入语义另行审定。
- `extend` 在已变速嵌套片段上的适配器手工路径（`UI/professional_nle_adapter.dart:2180-2183` 固定速率 1）；本步只保证它不会写出违反 `rate * 时间线时长 = 源时长` 的结果（由文档校验拒绝），不改其语义。
- `DecomposeCompoundClipOp` 与 Phase 12 演示预览的工程化；P2 反向 / 冻结 / 平滑曲线；V-003 播放资格。
- 其他只读 `sequences[0]` 的编辑（裁切、变换、转场等）在子序列内的可用性。

---

## 三、目标设计

### 3.1 变速曲线所属片段跨序列定位（`DOC/speed_curve.dart:326-400`）

- `requireSpeedCurveProfile` 建立片段索引时遍历 `d['sequences']` 的全部序列（替换 `330` 的 `sequences[0]`），其余校验（准入形状、重复所属、线性 `timeMap`、时长 / 源时长 / 平均速率一致、与转场互斥）逐字不变。
- 对所有曲线都位于 `sequences[0]` 的工程，索引内容与原来完全相同，因此既有工程的准入结果不变。
- `MakeCompound` 不新增准入调用；修复后，含曲线片段的复合结果可以通过准入。

### 3.2 `SetSpeedCurve` / `RemoveSpeedCurve` 跨序列定位（`DOC/edit_algebra.dart:1292-1482`）

- `1298` 改为在全部序列中定位目标片段及其所属序列 `seq`；找不到仍报 `CLIP_NOT_FOUND`（设置）或保持移除路径原行为。
- 轨道锁定、`lockedFields`、`TIME_MAP_MISMATCH`、转场互斥、相同曲线直接返回 `before` 等判断不变。
- `1476` `seq['version'] = version(seq['id'])` 推进的是所属片段所在序列；目标在根序列时与现状一致。
- 移除曲线时，从所属片段 `effectIds` 中删除并推进该片段版本的逻辑同样遍历全部序列。

### 3.3 写回时长策略保留嵌套片段速率（`DOC/nest_edit.dart:795-841, 1015-1058`）

记嵌套片段原有源时长 `oldSource = nest.sourceRange.duration`，原时间线时长 `oldTimeline`，本层指向的序列时长 `pointedDuration`。

1. **是否变化**：`durationChanged = pointedDuration != oldSource`（替换 `802` 的 `pointedDuration != oldTimeline`）。对速率为 1 且 `sourceRange.duration == timelineRange.duration` 的既有嵌套片段，判断结果与原来相同。
2. **未变化**：保持 `803-808` 行为：带策略报 `UPGRADE_POLICY_UNSUPPORTED`（`unchanged`），不带策略不改长度。已变速嵌套片段原样写回因此成功，速率、源时长、时间线时长都不变。
3. **嵌套片段自身挂变速曲线且已变化**：在改写前抛 `StudioException('NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED', nestClipId)`。判定使用 `speedCurveMapForClip`（`DOC/speed_curve.dart:306`）。
4. **`fit`**：保持 `813-824`：时间线时长不变，源时长 = `pointedDuration`，`sourceRange.start` 归零，速率 = `pointedDuration / oldTimeline`。`fit` 的定义就是让新子序列完整放入原时间槽，因此会覆盖原速率，文案与测试按此说明。
5. **`trim`**：保留原速率 `r`（线性 `timeMap.rate`；非线性 `timeMap` 报 `UPGRADE_POLICY_UNSUPPORTED`）。`used = min(pointedDuration, oldSource)`，`sourceRange.duration = used`，`timelineRange.duration = used / r`。`r = 1` 时与 `825-833` 现状一致。
6. **`ripple`**：保留原速率 `r`，`sourceRange.duration = pointedDuration`，`timelineRange.duration = pointedDuration / r`。`r = 1` 时与 `834-840` 现状一致。
7. `1056` 的 trim 后补空隙条件由 `pointedDuration != oldTimeline` 改为「该嵌套片段时间线时长确实改变」；`1040` 的 ripple 条件同理按时间线时长是否改变判断。速率为 1 时等价。
8. 计算结果不在帧 / 采样网格上时，由既有准入报 `OFF_FRAME_GRID` / `OFF_SAMPLE_GRID`，整次写回失败，不自行取整。
9. `sourceRange.start` 不为 0 的嵌套片段：本步保持各策略现有的归零写法，不新增语义。

### 3.4 `UpgradeNest` 同步规则（`DOC/nest_edit.dart:497-526`）

- 若在线子序列时长等于嵌套片段 `sourceRange.duration`，只改指向版本，不改 `sourceRange` / `timelineRange` / `timeMap`。
- 否则按 3.3 第 3–6 条处理：挂曲线则拒绝 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`；`fit` 不变；`trim` / `ripple` 保留原速率。
- 非根宿主 `FEATURE_NOT_IMPLEMENTED`、链接、锁定、版本缺失等既有拒绝不变。

### 3.5 子片段 ±1 帧（`UI/professional_nle_adapter.dart:1693-1747`）

1. 目标片段挂变速曲线（`doc.speedCurveMapForClip(copy, target)` 非空）时，不改工作副本、不写局部撤销，状态提示包含 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`。
2. 常速片段：新时间线时长 `next` 的计算与 `next <= 0` 拒绝不变；`sourceRange.duration = next * r`，其中 `r` 为该片段线性 `timeMap.rate`（缺失时按 1）。`r = 1` 时与 `1728-1730` 现状逐值一致。
3. 延长后超出素材可用源长度时，本步不新增判断，仍由写回时的文档校验拒绝并保持工程不变。
4. 仍只改工作副本，局部撤销 / 重做保持每次一步。

### 3.6 工作台写回与提示（`UI/professional_nle_adapter.dart:1976-2144`）

- `changed` 仍按子序列时长字符串比较（`1998-1999`），不改。
- 文档层抛出的 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED` 经现有 `StudioException` 分支（`2070-2107`）返回，消息沿用「嵌套写回失败：<code>；工程未改动」，不弹栈、不写撤销。
- `extend` 分支不变；若其结果违反速率与时长关系，由文档校验拒绝。

### 3.7 不变量

- 不新增 `EditOperation` 类型，不改 schema 与 `user_version`，不改 `u3` 白名单。
- 不新增 `_publish` / `commitProfessional` 调用点；`debugProfessionalJsonRoundTrips` 在一次成功写回前后的增量与现状相同。
- 修改文件不新增 `dart:io`，不引入 `studio_editor_ui.dart` / `studio_sdk.dart` barrel，Web 可编译。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 与只读嵌套提示不变。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/speed_curve.dart`：`requireSpeedCurveProfile` 跨序列索引所属片段。
2. `packages/studio_document/lib/edit_algebra.dart`：`_speedCurveEdit` 跨序列定位与所属序列版本推进。
3. `packages/studio_document/lib/nest_edit.dart`：`_applyNestLengthPolicy` 与 `UpgradeNest` 的变化判定、速率保留、曲线拒绝；trim / ripple 后补空隙条件。
4. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`trimNestedChildClip` 按常速换算源时长、曲线片段拒绝。
5. 新增 `packages/studio_document/test/nle/compound/group_b_i007_speed_nesting_step1_20261230_test.dart`。
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_i007_speed_nesting_step1_20261230_test.dart`。

既有测试一律不改：`DOCTEST/nle/compound/i007_make_compound_test.dart`、`i007_upgrade_nest_test.dart`、`i007_open_nested_test.dart`、`nested_writeback_test.dart`、`DOCTEST/nle/retime/i007_retime_nest_test.dart`、`speed_mapping_display_test.dart`、`DOCTEST/nle/track_edit_availability_display_test.dart`、`DOCTEST/speed_curve_admit_edit_20261217_test.dart`、`TEST/capability_d2_editorial_20261228_test.dart`、`TEST/group_a_step1_undo_panel_20261228_test.dart`、`TEST/agent_nest_routing_ag13_20261225_test.dart`、`packages/studio_store/test/nested_writeback_persist_undo_test.dart`、`packages/studio_sdk/test/nested_writeback_sdk_persist_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart` 只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（子序列内曲线准入，文档层）**：对带曲线的片段执行 `MakeCompound`，结果 `requireLocalEditingWritable` 正常返回；原样写回 `CommitNestedWriteback` 成功，曲线效果、所属片段 `effectIds` 与 `studio.craft.speed-curve.v1` 保留；曲线所属片段确实不存在时仍报 `REF_NOT_FOUND`。
- **T2（子序列内曲线编辑，文档层）**：`SetSpeedCurve` 作用于子序列内片段成功，所属子序列版本推进、根序列版本不变；`RemoveSpeedCurve` 同步移除并推进该片段版本；`requiredFeatures` 随之同步；锁定轨道仍报 `FIELD_LOCKED`。
- **T3（已变速嵌套片段原样写回）**：嵌套片段速率 2（时间线时长为源时长一半）时，子序列未改的写回成功，速率、源时长、时间线时长逐值不变；速率为 1 的既有写回结果不变。
- **T4（已变速嵌套片段时长变化）**：子序列由 2 缩短到 3/2，嵌套片段原速率 2：`trim` 后源时长 3/2、时间线时长 3/4、速率仍为 2，后续片段不动；`ripple` 后源时长 3/2、时间线时长 3/4、速率仍为 2，后续片段按时间线差值前移；`fit` 后时间线时长不变、速率 = 新源时长 / 原时间线时长。`UpgradeNest` 同样覆盖「子序列时长未变时不改长度」与三种策略。
- **T5（嵌套片段挂曲线）**：子序列时长不变时写回保留曲线；时长变化时三种策略均报 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，输入文档内容哈希不变；`UpgradeNest` 同样拒绝。
- **T6（工作台子片段 ±1 帧）**：子序列内常速 2x 片段 −1 帧后，源时长 = 新时间线时长 × 2，`clamp` 写回成功；曲线片段 ±1 帧不改工作副本、不增加局部撤销，状态含 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`；速率 1 片段的 ±1 帧结果与现状一致。
- **T7（工作台写回、撤销与诚实门）**：含曲线片段的复合片段进入后原样写回成功并弹出嵌套栈；2x 复合片段原样写回成功；成功写回 `undoDepth` 恰加 1，一次撤销恢复写回前文档；失败写回 `undoDepth` 与文档不变、嵌套栈保留；一次成功写回前后 `debugProfessionalJsonRoundTrips` 增量与修改前一致；`SpeedMappingDisplay().present().nestRuntimeOpened` 为 `false`，`refuseNestRuntime` 仍抛 `SPEED_NEST_RUNTIME_CLOSED`。
- **T8（回归、守卫与静态检查）**：
  - 文档层原样重跑 `DOCTEST/nle/compound/` 全部 4 个文件、`DOCTEST/nle/retime/` 2 个文件、`DOCTEST/nle/track_edit_availability_display_test.dart`、`DOCTEST/speed_curve_admit_edit_20261217_test.dart`、`DOCTEST/speed_curve_math_20261217_test.dart`、`DOCTEST/undo_redo/u3_missing_operations_and_exhaustiveness_20261224_test.dart`；
  - 工作台原样重跑 `TEST/capability_d2_editorial_20261228_test.dart`、`TEST/group_a_step1_undo_panel_20261228_test.dart`、`TEST/agent_nest_routing_ag13_20261225_test.dart`、`TEST/inspector_speed_curve_editor_20261217_test.dart`、`TEST/agent_speed_curve_set_routing_ag17_20261226_test.dart`、`TEST/art_reachability/closed_items_entry_shell_test.dart`、`TEST/group_b_honesty_strips_alignment_20261230_test.dart`；
  - 存储与 SDK 原样重跑 `packages/studio_store/test/nested_writeback_persist_undo_test.dart`、`packages/studio_sdk/test/nested_writeback_sdk_persist_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`；
  - `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规；
  - `flutter analyze` 对修改与新增文件 0 新增问题；新增测试不导入 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；产品代码未修改，未推送，未在 `/tmp/agent-repo` 运行测试（探针只在 `/workspace/i007-audit/repo` 副本运行）。
- Step 1 不实现嵌套片段的预览 / 导出渲染，不宣称 I-007 完成，不宣称 V-003、六端验收通过。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
