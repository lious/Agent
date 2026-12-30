# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 1（R3）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R3，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前版基线**：
  - R1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230.md`（`cd097161c28f2193e3d1f5c40507cd2229175c8f`，166 行）
  - R2：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r2.md`（`5757cdc7b287c1a4d01d57c86bda11ac9352c8d5`，226 行，音频/美术设计已同意，字幕导出/跨端提出 4 项修订）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `5757cdc7b287c1a4d01d57c86bda11ac9352c8d5`（产品代码同 `c6fcb11bf84845e91d0c7469b54a55021d6d74d5`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`UI` = `packages/studio_editor_ui/lib`，`DOC` = `packages/studio_document/lib`，`TEST` = `packages/studio_editor_ui/test`，`DOCTEST` = `packages/studio_document/test`。
- **需求来源**：`docs/studio/closed-items-assignment-20261210.md:38` 规定「I-007 和复合嵌套一起做，避免两队各做一半」；`docs/studio/spec/s16.md:41` 将「I-007 变速重映射与Compound/Nest」列为 planned；ADR 0123 / 0126 / 0129 / 0130 记录 I-007 仍为 partial。

### R2 → R3 修订对照（逐条闭环字幕导出与跨端审核意见）

1. **（字幕导出必改 #1 + 跨端必改 #3）§3.2 子序列 `SetSpeedCurve` / `RemoveSpeedCurve` 改为沿嵌套 DAG 就地同步升级在线父级引脚，不再制造无字节 `retainedSources`**：
   - 因 `SetSpeedCurve` / `RemoveSpeedCurve` **永不改变**所属子序列的 `duration`，推进子序列 `seq['version']`（`oldVer → newVer`）后，在 `d['sequences']` 中查找所有指向 `(kind: 'sequence', id: seq['id'], version: oldVer)` 的在线父级嵌套片段：检查其所在轨未锁定（锁定则报 `FIELD_LOCKED`），就地将 `source.version` 更新为 `newVer`、推进该嵌套片段与宿主序列版本，并沿 DAG 向上迭代直至根序列（带已访问集合防环；已有历史引脚版本 `!= oldVer` 的片段不受影响）。
   - **收益**：不产生任何无快照字节的孤立 `retainedSources` 条目，无需改动 `studio_sdk.dart` 快照落盘逻辑，`openNested` 与 `definition_fingerprint` 永不因曲线编辑触发 `RESOURCE_BYTES_MISSING`；多层嵌套（A → B → C）与共享子序列（多父级引用）一次到位，也不必受限于 `UpgradeNest` 非根宿主 `FEATURE_NOT_IMPLEMENTED`。
2. **（字幕导出必改 #2 + 跨端必改 #1）消除 §3.2 制造历史引脚导致 §3.3 裁短嵌套片段误判的冲突**：
   - 采用 #1 的就地同步升级后，对子序列做曲线编辑不会把父级打成历史引脚；父级嵌套片段（含裁短引用 `[0, 1)` 且速率 `0.5x` 的嵌套片段）始终保持在线引脚，`CommitNestedWriteback` 直接从 `beforeSeqDurations[pointedSequenceId]` 取得准确旧序列时长，原样写回传 `policy: null` 稳定通过，不再误报 `UPGRADE_POLICY_UNSUPPORTED`。
   - 仅对**既有历史叶引脚**（此前由共享子序列 `CommitNestedWriteback` 遗留、内存中无快照字节可读）明确说明其边界：回落使用 `oldSource`。
3. **（跨端必改 #2）明确 §3.4 `UpgradeNest` 的范围与同长判定边界**：
   - 明确 `UpgradeNest` 非根宿主保持既有 `FEATURE_NOT_IMPLEMENTED`（`DOC/nest_edit.dart:413-415`）。
   - 明确 `UpgradeNest` 作用于 `ProjectDocument`（无历史快照字节），无法从文档内存还原历史版本序列时长：对无曲线嵌套片段，`oldStart == 0 && childDuration == oldSource` 时仅升级版本不改长度/速率，否则按保留线性速率的 `fit`/`trim`/`ripple` 处理；对挂曲线嵌套片段，仅在 `oldStart == 0 && childDuration == oldSource`（全长同长升级）时保留曲线直接升级，其余（含无法无字节核验的裁短或异长升级）一律报 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，与 T5 表述完全一致。
4. **（跨端必改 #4）修复 `_manualExtendWriteback` 静默将非 1x 常速重置为 1x 的缺口（含通用 `catch` 分支）**：
   - `_manualExtendWriteback`（`UI/professional_nle_adapter.dart:2153-2199`）不再硬编码速率 1：前置拒绝挂曲线与非线性 `timeMap` 嵌套片段，保留原有线性速率 `r` 并按 `nextTimeline = childDuration / r`、`sourceRange = [0, childDuration)` 写回，校验同轨后续片段不重叠，并在返回前经 `ProjectDocument.fromJson` 与 `doc.requireLocalEditingWritable` 双重校验。
   - `evaluateNestedWriteback`（`2070-2143`）在 `StudioException` 分支显式排除 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED` / `OFF_FRAME_GRID` / `OFF_SAMPLE_GRID`，且通用 `catch` 分支同样受 `_manualExtendWriteback` 速率保留与准入校验约束，绝不静默改回 1x 或写出坏工程。
5. **（跨端非阻塞）§3.3 #8 措辞校准**：明确离帧网格 / 采样网格在 `ProjectDocument.fromJson`（`DOC/validator.dart:399-416`）阶段即会原子拦截报 `OFF_FRAME_GRID` / `OFF_SAMPLE_GRID`（随后再经 `requireLocalEditingWritable`）。

---

## 一、现状核查（只读，按 `5757cdc7` / `c6fcb11b`）

### 1.1 已实现的复合 / 嵌套能力

| 能力 | 位置 | 现状 |
| --- | --- | --- |
| `MakeCompound` | `DOC/nest_edit.dart:8-19`，实现 `21-312` | 新建子序列，把选中片段按包围区间起点重定位后移入子序列，父区间替换为 `source.kind=sequence` 的固定版本嵌套片段，嵌套片段 `timeMap` 为线性速率 1（`208`）。外部 AV 链接报 `COMPOUND_EXTERNAL_LINK`（`89-91`），锁定轨 `FIELD_LOCKED`，区间内未选片段 `COLLISION`，工程含转场时报 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（`125-127`），环与深度 > 8 由 `NestResolver` 拒绝。**不调用** `requireLocalEditingWritable`（`311` 直接 `fromJson`）。 |
| 工作台「创建复合片段」 | `UI/professional_workbench_panels.dart:221-224` → `UI/professional_nle_adapter.dart:2201-2211` | 走 `studio_nle_ops` 的 `CreateCompoundClipOp`（`packages/studio_nle_ops/lib/src/editorial_apply.dart:317-486`），语义与 `MakeCompound` 基本一致，经 `applyNle`（`1350-1384`）校验逆操作后 `_publish` 一步撤销。 |
| `UpgradeNest` | `DOC/nest_edit.dart:323-370`，实现 `372-610` | 把选中嵌套片段从 `fromVersion` 改指向在线子序列 `toVersion`；按 `fit` / `trim` / `ripple` 处理（`497-526`）。非根宿主报 `FEATURE_NOT_IMPLEMENTED`（`413-415`）。 |
| `openNested` | `DOC/open_nested.dart:32-121` | 只读解析固定版本的子时间线；历史版本需 `retainedSources` 与快照字节。不是编辑入口。旧壳只读入口见 `UI/closed_items_entry_shell.dart:98-120, 159-167`。 |
| `CommitNestedWriteback` | `DOC/nest_edit.dart:644-716`，实现 `896-1099` | 沿 `entryPath` 写回子序列编辑，保留各层旧定义到 `retainedSources`，逐层按 `NestLayerPolicy` 处理时长（`_applyNestLengthPolicy` `795-841`），最后 `requireLocalEditingWritable`（`1097`）。 |
| 工作台可编辑进入与写回 | `enterNestedEditable` `UI/professional_nle_adapter.dart:1627-1667`；`trimNestedChildClip` `1693-1747`；`editNestedChildDurationUs` `1749-1769`；局部撤销 `1771-1801`；`discardNestedExit` `1803-1822`；`evaluateNestedWriteback` `1976-2144`；`_manualExtendWriteback` `2153-2199`；`commitNestedExit` `2146-2151` | 子序列编辑只改内存工作副本 `nestedChildWorkingCopy`（`UI/professional_workbench_controller.dart:2418-2420`），写回时一次 `CommitNestedWriteback` 并 `_publish` 一步撤销。面板按钮在 `UI/phase6_workbench_panels.dart:841-921`。Agent `timeline.nest.commitWriteback` 复用同一评估函数（`UI/agent_approval_diff_card.dart:1183-1191, 1261, 1337`）。 |
| Phase 12「打包 / 步入 / 分解 / 循环检测」 | `UI/professional_workbench_controller.dart:7649-7770` | 仅对内存演示数据 `_demoCompoundBase()` 做预览，注释写明「Preview only: do not write undo history」，不作用于工程。 |

### 1.2 变速与嵌套相遇时的实测缺陷（G1–G8 + 版本/回退缺口）

| # | 场景 | 现状问题 | 根因 |
| --- | --- | --- | --- |
| G1 | 把带变速曲线的片段创建为复合片段 | `MakeCompound` / `compound()` 成功，但 `requireLocalEditingWritable` 与工作台原样写回均报 `REF_NOT_FOUND`，用户被卡在子时间线里。 | `requireSpeedCurveProfile` 只在 `DOC/speed_curve.dart:330` 的 `sequences[0]` 中查找曲线所属片段。 |
| G2 | 对子序列内片段设置 / 移除变速曲线 | `SetSpeedCurve` 报 `CLIP_NOT_FOUND`；若仅放开定位并推进子序列 `seq['version']` 而不同步父级在线引脚，会报 `SOURCE_VERSION_MISSING`（`DOC/project_semantics.dart:82-95`）；工作台 `_speedCurveNextVersion` 只查 `sequences.first` 会返回 `'1'` 导致版本不推进。 | `_speedCurveEdit` 只扫描 `sequences[0]`（`DOC/edit_algebra.dart:1298`）且未同步父级引脚；`_speedCurveNextVersion`（`UI/professional_nle_adapter.dart:2294-2313`）只扫描 `sequences.first`。 |
| G3 | 复合片段自身为常速 2x，原样写回 | 报 `UPGRADE_POLICY_UNSUPPORTED`，无法退出写回。 | `_applyNestLengthPolicy` 用 `childDuration != oldTimeline`（`DOC/nest_edit.dart:802`）判断时长变化，常速非 1 时二者天然不等；工作台仅在子序列时长改变时传策略（`1998-2006`）。 |
| G4 | 复合片段自身为 2x / 0.5x，子序列时长改变后写回 / 升级 / `extend` | `trim` / `ripple` 与 `_manualExtendWriteback` 静默把嵌套片段速率重置为 `1`。 | `_applyNestLengthPolicy`（`DOC/nest_edit.dart:831, 838`）、`UpgradeNest`（`516, 523`）与 `_manualExtendWriteback`（`UI/professional_nle_adapter.dart:2180-2183`）固定写 `rate: 1`。 |
| G5 | 复合片段自身挂变速曲线，子序列时长改变后写回 | 文档层报不透明的 `TIME_MAP_MISMATCH`；工作台选 `extend` 时落入 `_manualExtendWriteback`（`UI/professional_nle_adapter.dart:2070-2107, 2153-2199`）把速率改回 1 且不跑 `requireLocalEditingWritable`，写出带 `TIME_MAP_MISMATCH` 的不可准入工程。 | 缺少显式拒绝码 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，且 `extend` 回退白名单未排除该错误码、`_manualExtendWriteback` 未校验准入。 |
| G6 | 子序列内常速 2x 片段点「子片段 ±1 帧」 | `sourceRange.duration` 被直接写成新时间线时长（未乘速率），写回 `clamp` 报 `TIME_MAP_MISMATCH`。 | `trimNestedChildClip`（`UI/professional_nle_adapter.dart:1728-1730`）未按 `timeMap.rate` 换算源时长。 |
| G7 | 子序列内挂曲线片段点「子片段 ±1 帧」 | 破坏曲线不变量且写回失败。 | 同 G1、G6，缺少曲线片段前置拒绝。 |
| G8 | 复合片段的预览 / 导出 | `TimelineVideoGraph` 对含复合片段的工程报 `REF_NOT_FOUND`。 | `DOC/timeline_graph.dart:117-118` 只查 `assets`。属 Step 2 嵌套运行时渲染范围。 |

### 1.3 必须保持不动的诚实门

- `DOC/speed_mapping_display.dart:16` `speedNestRuntimeClosed = 'SPEED_NEST_RUNTIME_CLOSED'`，`51` `nestRuntimeOpened => false`，`52` `inChildPersistOpened => false`，`151-153` `refuseNestRuntime()`。
- `DOC/track_edit_availability_display.dart:57` `nestRuntimeOpened => false`。
- 断言这些值的测试：`DOCTEST/nle/retime/speed_mapping_display_test.dart:13, 111, 118`、`DOCTEST/nle/track_edit_availability_display_test.dart:17, 113`、`tools/tests/test_s4_speed_mapping_display.py:46`。
- 本步不实现嵌套片段的预览与导出渲染（G8），因此**不翻转**上述标志，也不改只读嵌套提示。

---

## 二、Step 1 范围

### 2.1 本步交付

1. **子序列内变速曲线可准入**（修 G1）：`requireSpeedCurveProfile` 跨全部序列索引所属片段。
2. **子序列内片段可设置 / 移除变速曲线且同步维护在线父级引脚**（修 G2）：跨全部序列定位目标片段，推进所属序列版本后沿嵌套 DAG 就地同步在线父级嵌套片段的 `source.version` 与宿主版本（不产生无字节 `retainedSources`）；工作台版本分配器扫描全部序列与 `retainedSources`。
3. **已变速复合片段（含裁短引用）的写回、升级与 `extend` 保留自身速率**（修 G3、G4）：`CommitNestedWriteback` 按「新序列时长 vs 在线旧序列时长」判定是否改长；`trim` / `ripple` 与 `_manualExtendWriteback` 保留嵌套片段原有线性常速。
4. **复合片段自身挂曲线且子序列时长变化时明确拒绝，封堵 `extend` 绕过**（修 G5）：新增错误码 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，排除出 `_manualExtendWriteback` 回退，并要求 `_manualExtendWriteback` 发布前通过 `ProjectDocument.fromJson` 与 `requireLocalEditingWritable`。
5. **子片段 ±1 帧按常速换算源时长，曲线与非线性片段前置拒绝**（修 G6、G7）：从完整工程文档 JSON 检测曲线，拒绝时不写入局部撤销。
6. 以上写回仍是一次 `_publish`、一步撤销；拒绝时工程、撤销栈与嵌套栈均不变。

### 2.2 留给 Step 2 及以后

- 嵌套片段的预览 / 导出渲染（G8，多序列合成），以及据此重新审定 `nestRuntimeOpened` / `SPEED_NEST_RUNTIME_CLOSED`。
- 在子时间线工作副本内直接编辑子片段的常速或变速曲线（目前子序列内只有 ±1 帧按钮）。
- `enterNestedEditable` 读取在线子序列（`UI/professional_nle_adapter.dart:1641-1643`）而非 `openNested` 历史固定版本的进入语义。
- `DecomposeCompoundClipOp` 与 Phase 12 演示预览的工程化；P2 反向 / 冻结 / 平滑曲线；V-003 播放资格。
- 其他只读 `sequences[0]` 的编辑（裁切、变换、转场等）在子序列内的可用性。

---

## 三、目标设计

### 3.1 变速曲线所属片段跨序列定位（`DOC/speed_curve.dart:326-400`）

- `requireSpeedCurveProfile` 建立片段索引时遍历 `d['sequences']` 的全部序列（替换 `330` 的 `sequences[0]`），其余校验（准入形状、重复所属、线性 `timeMap`、时长 / 源时长 / 平均速率一致、与转场互斥）逐字不变。
- 所有曲线都在 `sequences[0]` 的既有工程索引与原来完全一致。
- `MakeCompound` 不新增准入调用；修复后，含曲线片段的复合结果可通过 `requireLocalEditingWritable`。

### 3.2 `SetSpeedCurve` / `RemoveSpeedCurve` 跨序列定位与在线父级引脚同步（`DOC/edit_algebra.dart:1292-1474`）

- `1298` 改为遍历 `d['sequences']` 全部序列定位目标片段及其所属序列 `seq`；找不到仍报 `CLIP_NOT_FOUND`（设置）或保持移除路径原行为。
- 轨道锁定、`lockedFields`、`TIME_MAP_MISMATCH`、转场互斥、相同曲线直接返回 `before` 等判断不变。
- **在线父级引脚沿 DAG 就地同步升级（零新增 `retainedSources`）**：
  - 记录 `oldSeqVersion = seq['version'] as String`，第 `1470` 行推进 `newSeqVersion = version(seq['id'])`，写入 `seq['version'] = newSeqVersion`。
  - 维护队列 `queue = [(seq['id'] as String, oldSeqVersion, newSeqVersion)]` 与已处理集合 `visited = <String>{seq['id'] as String}`，循环弹出 `(targetId, oldVer, newVer)`：
    - 扫描 `d['sequences']` 中所有其他序列 `host` 及其轨道 `track` 与片段 `item`：
      - 若 `item['source'] is Map && item['source']['kind'] == 'sequence' && item['source']['id'] == targetId && item['source']['version'] == oldVer`：
        - 若 `track['locked'] == true`，抛 `const StudioException('FIELD_LOCKED')`（原子失败）；
        - 就地更新 `item['source']['version'] = newVer`、`item['version'] = version(item['id'] as String)`（不改 `sourceRange` / `timelineRange` / `timeMap`，因 `SetSpeedCurve` / `RemoveSpeedCurve` 不改变序列 `duration`）。
    - 若某 `host` 至少有 1 个片段被同步且 `visited.add(host['id'] as String)` 为真，记录 `oldHostVer = host['version'] as String`，推进 `newHostVer = version(host['id'] as String)`，写入 `host['version'] = newHostVer`，并将 `(host['id'] as String, oldHostVer, newHostVer)` 入队继续向上同步。
  - **效果与边界**：
    - 不新增 `retainedSources` 条目，不产生无字节快照引用，`openNested`（打开在线子序列）与 `definition_fingerprint` 零 `RESOURCE_BYTES_MISSING`；
    - 既有指向更早历史版本（`source.version != oldVer`）的片段不受影响；
    - 共享子序列（多父级）与多层嵌套（A → B → C）一次闭合，所有父级仍保持在线引脚；
    - 目标在根序列时队列无匹配父级，行为与现状完全一致。
- 移除曲线时，从所属片段 `effectIds` 中删除并推进该片段版本的逻辑同样遍历全部序列。

### 3.3 写回时长策略与变化判定（`DOC/nest_edit.dart:795-841, 933-1077`）

在 `DOC/nest_edit.dart` 新增导出常量 `const nestSpeedCurveLengthChangeUnsupported = 'NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED';`。

在 `_commitNestedWriteback` 替换 `d['sequences']`（`984`）之前，记录原始各序列时长与版本：
- `beforeSeqDurations[seqId] = Q.fromJson(seq['duration'])`
- `beforeSeqVersions[seqId] = seq['version'] as String`

逐层（叶 → 根）处理当前层的嵌套片段 `nest`（原时间线时长 `oldTimeline`、原源时长 `oldSource = Q.fromJson(nest['sourceRange']['duration'])`、本层新指向序列时长 `pointedDuration`）：

1. **是否改长（保护裁短嵌套片段与变速嵌套片段）**：
   - 计算 `oldPointedDuration`：若 `nest['source']['version'] == beforeSeqVersions[pointedSequenceId]`（在线引脚，覆盖常规写回、全部外层宿主以及 §3.2 曲线编辑后的全部父级），取 `beforeSeqDurations[pointedSequenceId]!`；仅当叶节点指向既有历史保留版本（由历史写回遗留、`ProjectDocument` 内存中无快照字节）时，回落为 `oldSource`。
   - `durationChanged = pointedDuration != oldPointedDuration`。
   - 结果：
     - 2x 常速嵌套片段在子序列未改长时 `durationChanged == false`，`policy == null` 成功且保留 2x；
     - 裁短嵌套片段（子序列 `2s`、引用 `[0, 1)` 且速率 `0.5x`，无论子序列是否刚做过曲线编辑）在子序列仍为 `2s` 时 `durationChanged == false`，`policy == null` 直接成功，不误报 `UPGRADE_POLICY_UNSUPPORTED`；
     - 速率 1 且未裁短的既有嵌套片段与原行为完全一致。
2. **未改长**：保持 `803-808` 行为：带策略报 `UPGRADE_POLICY_UNSUPPORTED`（`unchanged`），不带策略不改 `sourceRange` / `timelineRange` / `timeMap`。
3. **嵌套片段自身挂变速曲线且已改长**：将顶层文档 `required Map<String, dynamic> d` 与 `required bool durationChanged` 传入 `_applyNestLengthPolicy`（`795-801`）。在改写长度前，若 `speedCurveMapForClip(d, nest) != null`，直接抛 `StudioException(nestSpeedCurveLengthChangeUnsupported, nest['id'] as String)`。
4. **`fit`**：保持 `813-824`：时间线时长不变，源时长 = `pointedDuration`，`sourceRange.start` 归零，速率 = `pointedDuration / oldTimeline`。
5. **`trim`**：要求 `nest['timeMap']` 为线性（非 `'linear'` 或 `rate <= 0` 统一报 `UPGRADE_POLICY_UNSUPPORTED`）。保留原线性速率 `r`：`used = min(pointedDuration, oldSource)`，`sourceRange.start = 0`，`sourceRange.duration = used`，`timelineRange.duration = used / r`。`r = 1` 时与 `825-833` 现状一致。
6. **`ripple`**：同样要求 `nest['timeMap']` 为线性（非 `'linear'` 或 `rate <= 0` 统一报 `UPGRADE_POLICY_UNSUPPORTED`）。保留原线性速率 `r`：`sourceRange.start = 0`，`sourceRange.duration = pointedDuration`，`timelineRange.duration = pointedDuration / r`。`r = 1` 时与 `834-840` 现状一致。
7. **补空隙与推移条件**：`1033` 的 ripple 条件与 `1056` 的 trim 补空隙条件均由 `pointedDuration != oldTimeline` 改为 `durationOf(nest) != oldTimeline`。速率为 1 时与现状等价。
8. **帧与音频采样网格**：`used / r` 或 `pointedDuration / r` 不在帧网格 / 48kHz 采样网格上时，在 `ProjectDocument.fromJson`（`DOC/validator.dart:399-416`）阶段即原子拦截报 `OFF_FRAME_GRID` / `OFF_SAMPLE_GRID`（其后再经 `requireLocalEditingWritable`），整次写回零写入，不自行取整。
9. `sourceRange.start != 0` 的嵌套片段在发生改长策略时，本步保持既有归零写法。

### 3.4 `UpgradeNest` 同步规则与边界（`DOC/nest_edit.dart:494-528`）

注：`UpgradeNest` 作用于内存 `ProjectDocument`（无历史快照字节），仅支持根序列宿主（非根宿主保持既有 `FEATURE_NOT_IMPLEMENTED`，`DOC/nest_edit.dart:413-415`）。

对每个目标嵌套片段 `nest`（原源起点 `oldStart = Q.fromJson(nest['sourceRange']['start'])`、原源时长 `oldSource = Q.fromJson(nest['sourceRange']['duration'])`）：

- 若 `speedCurveMapForClip(d, nest) != null`：
  - 若 `oldStart == Q.of(0) && childDuration == oldSource`（全长同长升级），只更新 `nest['source']['version'] = operation.toVersion` 并推进 `nest['version']`，保留曲线、`sourceRange`、`timelineRange` 与 `timeMap`；
  - 否则（异长升级，或因无快照字节而无法核验原序列时长的裁短引用）拒绝，抛 `StudioException(nestSpeedCurveLengthChangeUnsupported, nest['id'] as String)`。
- 无曲线嵌套片段：
  - 若 `oldStart == Q.of(0) && childDuration == oldSource`，只改指向版本与推进 `nest['version']`，不改 `sourceRange` / `timelineRange` / `timeMap`；
  - 否则按 3.3 第 4–6 条处理：`fit` 不变；`trim` / `ripple` 要求线性 `timeMap`（非线性报 `UPGRADE_POLICY_UNSUPPORTED`）并保留原速率 `r`。
- 链接、锁定、版本缺失等既有拒绝不变。

### 3.5 子片段 ±1 帧（`UI/professional_nle_adapter.dart:1693-1747`）

1. **完整工程文档 JSON 检测曲线，且前置在局部撤销之前**：
   - 获取只读完整工程文档 JSON：优先读取 `session.professionalPanelPreview['nleDocument']`（若为 `Map<String, dynamic>` 且含 `effects`，避免额外深拷贝计数），缺失时回落 `nleDocument.toJson()`。绝不传入单序列 `copy`。
   - 若 `doc.speedCurveMapForClip(projectJson, target) != null`，在写入 `frame.localUndo` / 清空 `frame.localRedo` **之前**直接返回，不改工作副本、不写局部撤销，状态提示包含 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`。
2. **非线性 `piecewise` `timeMap` 显式拒绝**：
   - 若 `target['timeMap'] is Map && target['timeMap']['kind'] != 'linear'`，同样在写入 `frame.localUndo` 之前直接拒绝，不改工作副本、不写局部撤销，状态提示包含 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`。
3. **常速片段换算源时长**：
   - 新时间线时长 `next` 的计算与 `next <= 0` 拒绝不变。
   - 读取线性 `r = timeMap['rate']`（缺失时按 `1`；`r <= 0` 时在写局部撤销前拒绝）。
   - `sourceRange.duration = next * r`。`r = 1` 时与 `1728-1730` 现状逐值一致。
4. 延长后超出素材可用源长度时，仍由写回时的文档校验拒绝并保持工程不变；局部撤销 / 重做保持每次一步。

### 3.6 工作台写回、`extend` 速率保留与安全封堵、全序列版本分配（`UI/professional_nle_adapter.dart:445-481, 1976-2199, 2294-2328`）

1. **`changed` 与错误透传**：`changed` 仍按 `1998-1999` 比较子序列时长。
2. **`evaluateNestedWriteback` 与 `_manualExtendWriteback` 安全闭环**：
   - `evaluateNestedWriteback` 的 `StudioException` 分支（`2070-2076`）新增排除项：`e.code != doc.nestSpeedCurveLengthChangeUnsupported && e.code != 'OFF_FRAME_GRID' && e.code != 'OFF_SAMPLE_GRID'`，确保带曲线嵌套片段选 `extend`（或非网格时长）直接返回 `NestedWritebackOutcome(ok: false, code: e.code, ...)`，不进 `_manualExtendWriteback`、不弹栈、不写撤销。
   - `_manualExtendWriteback`（`2153-2199`，同时被 `2077` 与通用 `catch` 分支 `2111` 调用）不再硬编码速率 1：
     1. 若目标嵌套片段挂曲线（`doc.speedCurveMapForClip(json, item) != null`）或 `timeMap['kind'] != 'linear'` 或 `rate <= 0`，直接返回 `null`（拒绝）；
     2. 保留原有线性速率 `r`，计算 `nextTimeline = childDuration / r`，写 `timelineRange.duration = nextTimeline`、`sourceRange = {start: 0, duration: childDuration}`、`timeMap = {kind: 'linear', rate: r}`；
     3. 校验该嵌套片段在同轨上不与后续片段重叠（重叠则返回 `null` → 报 `NEST_EXTEND_OVERLAP`）；
     4. 构造 `candidate = doc.ProjectDocument.fromJson(json)`（触发 `validator.dart` 帧/采样网格校验）后必须调用 `doc.requireLocalEditingWritable(candidate)`，全部通过才返回 `candidate`，绝不静默把非 1x 改回 1x 或写出不可准入文档。
3. **全序列版本分配**：
   - 扩展 `_makeVersionAllocator`（`445-481`）顺带扫描 `raw['retainedSources']`（取 live 与 retained 的最大版本号 + 1）。
   - 将 `evaluateNestedWriteback`（`2036`）与 `_runSpeedCurveEdit`（`2325`）的 `nextVersion` 由 `_speedCurveNextVersion(before, id)` 改为 `_makeVersionAllocator(before)`，确保子序列与子片段版本严格推进，存盘时不触发 `IMMUTABLE_VERSION_CONFLICT`。

### 3.7 不变量

- 不新增 `EditOperation` 类型，不改 schema 与 `user_version`，不改 `u3` 白名单。
- 不新增 `_publish` / `commitProfessional` 调用点；`debugProfessionalJsonRoundTrips` 在一次成功写回前后的增量与现状相同。
- 修改文件不新增 `dart:io`，不引入 `studio_editor_ui.dart` / `studio_sdk.dart` barrel，Web 可编译。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 与只读嵌套提示不变。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/speed_curve.dart`：`requireSpeedCurveProfile` 跨序列索引所属片段。
2. `packages/studio_document/lib/edit_algebra.dart`：`_speedCurveEdit` 跨序列定位、推进所属序列版本并沿嵌套 DAG 就地同步在线父级引脚与宿主版本（锁轨报 `FIELD_LOCKED`，零新增 `retainedSources`）。
3. `packages/studio_document/lib/nest_edit.dart`：导出 `nestSpeedCurveLengthChangeUnsupported`；`_commitNestedWriteback` 记录旧序列时长/版本、`durationChanged` 判定与 trim/ripple 补空隙条件；`_applyNestLengthPolicy` 接收顶层 `d` 与 `durationChanged`、曲线拒绝、线性速率保留、非线性拒绝；`UpgradeNest` 同步曲线与速率规则。
4. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：`trimNestedChildClip` 传完整工程 JSON 检测曲线（在局部撤销前）、拒绝非线性 `timeMap`、按常速换算源时长；`evaluateNestedWriteback` 将 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED` / `OFF_FRAME_GRID` / `OFF_SAMPLE_GRID` 排除出 `_manualExtendWriteback`；`_manualExtendWriteback` 拒绝曲线/非线性、保留原线性速率、校验不重叠与 `requireLocalEditingWritable`；`_makeVersionAllocator` 补充扫描 `retainedSources` 并替换 `2036` / `2325` 的 `_speedCurveNextVersion`。
5. 新增 `packages/studio_document/test/nle/compound/group_b_i007_speed_nesting_step1_20261230_test.dart`。
6. 新增 `packages/studio_editor_ui/test/workbench/group_b_i007_speed_nesting_step1_20261230_test.dart`。

既有测试一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（子序列内曲线准入，文档层）**：对带曲线的片段执行 `MakeCompound`，结果 `requireLocalEditingWritable` 正常返回；原样写回 `CommitNestedWriteback` 成功，曲线效果、所属片段 `effectIds` 与 `studio.craft.speed-curve.v1` 保留；曲线所属片段确实不存在时仍报 `REF_NOT_FOUND`。
- **T2（子序列内曲线编辑与父级引脚同步，文档层）**：
  - 对嵌套子序列内片段执行 `SetSpeedCurve` 成功：子序列版本推进、父级嵌套片段 `source.version` 同步到新版本、不新增 `retainedSources`、`requireLocalEditingWritable` 与 `openNested` 均通过（无 `RESOURCE_BYTES_MISSING`）；
  - 共享子序列（两个父级嵌套片段指向同一子序列）与多层嵌套（A → B → C）下对叶序列片段 `SetSpeedCurve` / `RemoveSpeedCurve` 均同步全部在线祖先并保持准入通过；
  - 父级嵌套片段所在轨锁定时报 `FIELD_LOCKED` 且零写入；
  - `RemoveSpeedCurve` 同步移除并推进版本、`requiredFeatures` 同步、子序列锁定轨道仍报 `FIELD_LOCKED`。
- **T3（已变速与裁短嵌套片段原样写回，文档层）**：
  - 嵌套片段速率 2（时间线时长为源时长一半）时，子序列未改的写回（`policy: null`）成功，速率、源时长、时间线时长逐值不变；
  - 裁短嵌套片段（子序列 `2s`、嵌套片段引用 `[0, 1)` 且速率 `0.5x`、时间线 `2s`）在子序列仍为 `2s` 时（含先对子序列片段执行 `SetSpeedCurve` 后）无策略写回均成功，不误报 `UPGRADE_POLICY_UNSUPPORTED`，`[0, 1)` 与 `0.5x` 逐值保留；
  - 速率为 1 的既有写回结果不变。
- **T4（已变速嵌套片段时长变化与帧网格，文档层）**：
  - 30fps 下子序列由 `2s` 缩至 `1s`、嵌套片段原速率 `2`：`trim` 后源时长 `1s`、时间线时长 `1/2s`（15 帧）、速率仍为 `2`，后续片段不动；`ripple` 后源时长 `1s`、时间线时长 `1/2s`、速率仍为 `2`，后续片段前移 `1/2s`；`fit` 后时间线时长不变（`1s`）、速率重算为 `1`；
  - 非帧网格拒绝：30fps 下子序列由 `2s` 缩至 `3/2s`、嵌套片段原速率 `2`（时间线 `3/4s` = 22.5 帧），`trim` / `ripple` 均报 `OFF_FRAME_GRID` 且输入文档零写入；
  - 非线性 `timeMap` 在 `trim` / `ripple` 时报 `UPGRADE_POLICY_UNSUPPORTED`；
  - `UpgradeNest` 覆盖「全长同长不改速率」与三种策略，非根宿主仍报 `FEATURE_NOT_IMPLEMENTED`。
- **T5（嵌套片段挂曲线，文档层）**：子序列时长不变时写回保留曲线；时长变化时 `fit` / `trim` / `ripple` 均报 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`，输入文档内容哈希不变；`UpgradeNest` 全长同长升级保留曲线，异长或裁短曲线升级报 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`。
- **T6（工作台子片段 ±1 帧）**：
  - 子序列内普通速率 1 片段 ±1 帧正常通过（验证未因 `copy` 无 `effects` 崩溃）；
  - 子序列内常速 2x 片段 −1 帧后，源时长 = 新时间线时长 × 2，`clamp` 写回成功；
  - 子序列内挂曲线片段与非线性 `piecewise` 片段 ±1 帧不改工作副本、不增加 `localUndo`、不清空 `localRedo`，状态含 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`。
- **T7（工作台写回、`extend` 速率保留与封堵、版本推进、撤销与诚实门）**：
  - 含曲线片段的复合片段进入后原样写回成功并弹出嵌套栈；2x 复合片段原样写回成功；
  - **带曲线嵌套片段子片段 −1 帧后选 `extend` 写回**：直接返回 `NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED`（不落入 `_manualExtendWriteback`），`undoDepth` 与文档不变、嵌套栈保留；
  - **0.5x 常速嵌套片段子序列改长后选 `extend` 写回**：保留 `0.5x` 速率（绝不静默重置为 1x）且通过 `requireLocalEditingWritable`；
  - 子序列写回及子序列片段 `SetSpeedCurve` 后，子序列与子片段版本号严格递增（不再停在 `'1'`）；
  - 成功写回 `undoDepth` 恰加 1，一次撤销恢复写回前文档；`debugProfessionalJsonRoundTrips` 增量与修改前一致；
  - `SpeedMappingDisplay().present().nestRuntimeOpened == false`，`refuseNestRuntime()` 仍抛 `SPEED_NEST_RUNTIME_CLOSED`。
- **T8（回归、守卫与静态检查）**：
  - 文档层原样重跑 `DOCTEST/nle/compound/` 全部 4 个文件、`DOCTEST/nle/retime/` 2 个文件、`DOCTEST/nle/track_edit_availability_display_test.dart`、`DOCTEST/preview_export_consistency/speed_curve_admit_edit_20261217_test.dart`、`DOCTEST/preview_export_consistency/speed_curve_math_20261217_test.dart`、`DOCTEST/undo_redo/u3_missing_operations_and_exhaustiveness_20261224_test.dart`；
  - 工作台原样重跑 `TEST/capability_d2_editorial_20261228_test.dart`、`TEST/group_a_step1_undo_panel_20261228_test.dart`、`TEST/agent_nest_routing_ag13_20261225_test.dart`、`TEST/workbench/inspector_speed_curve_editor_20261217_test.dart`、`TEST/agent_speed_curve_set_routing_ag17_20261226_test.dart`、`TEST/art_reachability/closed_items_entry_shell_test.dart`、`TEST/workbench/group_b_honesty_strips_alignment_20261230_test.dart`；
  - 存储与 SDK 原样重跑 `packages/studio_store/test/nested_writeback_persist_undo_test.dart`、`packages/studio_sdk/test/nested_writeback_sdk_persist_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`；
  - `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规；
  - `flutter analyze` 对修改与新增文件 0 新增问题；新增测试不导入 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R3，只读核查并修订规划；产品代码未修改，未推送，`/tmp/agent-repo` 保持干净。
- Step 1 不实现嵌套片段的预览 / 导出渲染，不宣称 I-007 完成，不宣称 V-003、六端验收通过。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
