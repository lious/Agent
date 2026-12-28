# 候选规划：D2 专业时间线修剪与结构编辑（P-005、P-006、P-007、P-008，R2）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R1 经四位审核均不通过，现修订为 **R2（待 4/4 复审）**
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-005（不含 `syncLock`，见下文分工）、P-006、P-007、P-008（不含 `markers` 结构修改）
- **双总清单归属**：组 A 第 1 项 Undo/Redo（每次专业修剪是一条可撤销命令，且演示规划不再污染历史）；组 B 第 1 项 PEC（修剪结果须进入节目预览与导出）；组 A 第 2 项 Agent 时间线路由（嵌套写回合同依赖本稿路径栈，但本稿不接线）。

## 一、现状（对照 `6c25c604` 源码）

### P-005 Ripple / Roll / Slip / Slide — 部分

- `studio_nle_ops` 有 `RippleTrimOp`（支持 `in`/`out`）、`RollEditOp`、`SlipClipOp`、`SlideClipOp`。
- 默认工具栏 `ProfessionalEditingToolbar` 提供模式选择和「−1帧」「+1帧」，调用 `stepProfessional`。Ripple 固定 `edge: 'out'`，没有入点波纹。步进量固定 `Q.of(direction, 30)`，即按 30fps 的一帧，不跟随序列帧率。
- 时间线片段边缘拖动 `_commit` 调用 `session.editClip`，不读取当前专业模式。选了 Ripple/Roll 后拖边缘仍是普通修剪。
- 适配器把会话轨道写成 `syncLock: true`。按 `docs/studio/closed-items-assignment-20261210.md` 第 37 行，`syncLock` 已分配给**跨端**，要求先补切换命令以及它和 link、允许不同步的矩阵，送审通过前不编码。
- `applyNle` 在发布前用核心 inverse 校验 canonical JSON，失败时「工程未改动」。

### P-006 J/L-cut、音画分离和重连 — 部分

- 工具栏有「音画分离」「音画重连」「J-cut」「L-cut」。
- `linkOrCut` 的 J/L 位移固定为 `Q.of(±1, 30)`，不能按拖动距离或输入帧数调整；需要同时选中一个视频片段和一个音频片段。

### P-007 Compound / Nest — 部分

- 工具栏「创建复合片段」调用 `CreateCompoundClipOp`，作用于当前选中片段，经 `applyNle` 写入会话历史。
- `enterClosedNestedReadonly` 只能「只读打开子时间线（不可持久化编辑）」。
- 文档核心 `packages/studio_document/lib/nest_edit.dart` 已有 `CommitNestedWriteback`、`NestPathStep(nestClipId, pinnedVersion)`、`NestLayerPolicy(nestClipId, lengthPolicy)` 与 `NestResolver(edges).validate` 循环检测。
- Phase 12「复合片段与嵌套时间线」的打包、步入、就地分解、循环检测基于 `_demoCompoundBase()` 的演示片段 `c1`/`c2`/`inst-demo`，且经 `commitProfessional` 写入撤销历史，实际不改当前时间线。

### P-008 多机位与多类标记 — 部分

- 工具栏「多机位音频对齐」`syncAudio` 使用所选片段已读取的真实 PCM 做互相关，锁定、负时间、碰撞时拒绝，成功后移动片段，可撤销。这是真实路径。
- Phase 12 多机位面板使用 `_demoMulticamAngles()` 的演示机位 `cam-a/b/c`；`flattenMulticamToTimeline` 消息为「已预览多机位展平（不改写时间线）」，但也会经 `commitProfessional` 写入撤销历史。
- 会话标记 `markers` 目前是 `List<int>`。

## 二、本规划范围

1. **P-005 拖动接入模式与边缘选定（已定）**：
   - 片段边缘拖动结束时，按当前专业模式生成对应 NLE 操作；选择模式保持现有 `editClip`。一次拖动合成一条可撤销命令。
   - **边缘决定规则（已定，不再二选一）**：边缘拖动时**按拖动的边缘决定 `edge`**（拖左边缘为 `'in'`，拖右边缘为 `'out'`）。工具栏「−1帧 / +1帧」按钮步进时，**沿用当前选中的边缘**；若当前未选中边缘，则**默认 `'out'`**，界面在按钮旁显示当前作用边缘（入点/出点）。
2. **P-005 帧步长**：步进量改为当前序列帧率的一帧（`Q.of(direction * fpsDen, fpsNum)`），不再写死 30fps。
3. **P-005 `syncLock` 移出本规划与跨端分工**：
   - 本规划**不包含** `syncLock` 轨道头开关与行为变更。按 `closed-items-assignment-20261210.md`，`syncLock` 归属跨端专项，须单独规划切换命令及 `syncLock` × `link` × 允许不同步矩阵，并单独送 4/4 审核后才编码。
   - 本规划期间适配器保持既有 `syncLock` 行为不变。
4. **P-006 可变 J/L**：J/L-cut 位移支持在页内输入帧数（整数帧，按序列帧率换算）或拖动视频/音频独立边缘决定，保留 ±1 帧按钮作为快捷方式。锁定轨、越界、无有效成对音画片段时整组拒绝、零半写。
5. **P-007 嵌套编辑与进入路径栈（结构与边界已定）**：
   - **进入路径栈数据结构**（对齐核心 `packages/studio_document/lib/nest_edit.dart`）：
     - 会话状态维护 `List<NestedEntryFrame> nestedEntryStack`（空列表表示位于根序列）。每帧字段：
       - `sequenceId: String`（进入的子序列 id）
       - `nestClipId: String`（父序列中指向该子序列的复合片段 id，对应 `NestPathStep.nestClipId`）
       - `pinnedVersion: String`（进入瞬间记录的源版本/修订标识，对应 `NestPathStep.pinnedVersion`）
       - `parentSequenceId: String`（所属父序列 id）
       - `defaultLengthPolicy: String?`（子序列时长未变时为 `null`；时长改变时由用户确认 `'clamp'` / `'extend'` / `'ripple'`，对应 `NestLayerPolicy.lengthPolicy`）
       - `enteredAtRevision: BigInt`（进入时的文档 revision，用于并发/过期校验）
   - **循环嵌套判定**：进入前构建序列引用有向图并调用核心 `NestResolver(edges).validate(root: rootSequenceId)`；同时检查目标 `sequenceId` 是否已出现在 `nestedEntryStack` 或等于 `rootSequenceId`，若成环直接拒绝（`NEST_CYCLE_DETECTED`），栈不压入。
   - **退出写回父序列命令边界**：在子时间线内的编辑先作用于子序列工作副本；用户点「退出并写回父序列」时，将 `nestedEntryStack` 转为 `List<NestPathStep>` 与 `List<NestLayerPolicy>`，通过**单条可撤销文档命令** `CommitNestedWriteback` 原子写回父序列并弹出栈顶；若用户点「放弃子序列改动退出」，则直接弹出栈顶且不写入文档历史。若期间 `pinnedVersion` 已失效则拒绝写回并提示原因。
6. **P-008 多机位与演示写入撤销历史的处理（已定）**：
   - Phase 12 多机位面板改为读取当前工程中用户指定的机位片段及其真实 PCM 或时间码；演示机位 `cam-a/b/c` 只保留在测试 fixture。展平结果先在页内列出将生成的片段列表，用户确认后经单条可撤销命令写入时间线。
   - **演示规划不再写入撤销历史（联动组 A 第 1 项）**：Phase 12 多机位演示同步/展平预览、复合片段演示打包/步入预览，均**不得再调用 `commitProfessional` 写入撤销历史**；纯预览状态只保存在控制器临时状态中，不污染 Undo/Redo 栈。
7. **P-008 标记结构（已定）**：本规划**不修改** `workbench_session.dart` 的 `markers` 结构（不改写为 `TimelineMarker`），保持现有整数时间点标记不变；多类区间标记另列后续规划单独送审。

## 三、平台差异（输入与手势交互）

| 平台 / 输入方式 | 边缘拖动、J/L 拖动与手势竞争规则 | 诚实边界 |
| --- | --- | --- |
| 桌面鼠标（云端 Linux 实测；macOS / Windows 代码共用） | 鼠标左键按住片段左/右边缘热区拖动，按拖动边缘决定 `edge`（左=`in`，右=`out`）；J/L 拖动按住已配对音画片段的独立边缘拖动。工具栏「−1帧/+1帧」与 J/L 帧数输入框作为键盘/精确替代。 | 本轮仅在云端 Linux 验证，不宣称 macOS / Windows 真机通过。 |
| 桌面触控板（macOS 等） | 双指捏合保留给时间线缩放（D8-r2）；单指按压/三指拖移片段边缘走桌面指针路径，与鼠标一致。 | 无 macOS 触控板真机证据，不写成已通过。 |
| 移动端触屏（iOS / Android 紧凑布局） | 片段左/右边缘热区宽度不小于 48×48dp；单指落点在边缘热区内且先产生横向位移时进入边缘修剪/J-L 拖动。**冲突回避**：长按（`TimelineTouchGestureCoordinator` 长按多选）与双指手势（捏合缩放/双指修剪，归属跨端专项）优先级高于单指边缘拖动——一旦检测到第二指按下或触发长按多选，立即取消当前单指边缘拖动预览，零提交。页内「−1帧/+1帧」与 J/L 帧数输入框在窄屏保持可用。 | 390×844 / 844×390 Widget 测试仅验证布局与模拟指针，不写成 iOS / Android 真机通过。 |
| Web（`apps/studio_web`） | 鼠标指针边缘拖动与工具栏步进/输入框行为与桌面一致；多机位音频对齐在无 PCM 加载器时保持既有拒绝文案。 | 不宣称浏览器真机验收通过。 |

## 四、明确不做

- 不在本次规划中实现 `syncLock`（归跨端单独规划送审）。
- 不在本次规划中修改 `workbench_session.dart` 的 `markers` 结构。
- 不接 Agent 的 `timeline.nest.commitWriteback` 路由（该能力合同见组 A-r2）。
- 不做自动波形同步的质量宣称；低置信度结果必须人工确认。
- 不宣称多机位播放同步或相机时钟漂移校正已验证。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`
4. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
5. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 12 多机位与复合片段区域）
6. 新增定向测试；本规划文档。

（注：已移除 `workbench_session.dart`，本轮不改标记结构。）

**重叠文件先后顺序**：
- `professional_workbench_panels.dart`、`professional_workbench_controller.dart`：须在 **色轮 R4 编码落地核对** 且 **D4-r2** 之后修改（见索引第三节）。
- `pro_timeline_editor.dart`：在 **D1-r2** 之后、**D8-r2** 之前修改。
- `phase6_workbench_panels.dart`：作为该文件第 1 顺位（在 D3-r2、D5-r2、D6-r2、D7-r2 之前）修改。

## 六、测试矩阵

- **T1**：Ripple 模式下拖右边缘产生出点波纹、拖左边缘产生入点波纹；工具栏按钮在未选边缘时默认出点、选中入点时作用于入点；撤销后 canonical JSON 与操作前一致。
- **T2**：Roll、Slip、Slide 模式下拖动边缘走对应操作；选择模式行为不变。
- **T3**：25fps 序列中一步等于 1/25 秒。
- **T4**：J/L-cut 可按输入 5 帧或边缘拖动位移；锁定轨拒绝且零半写。
- **T5**：进入复合片段压入 `nestedEntryStack`，编辑后经 `CommitNestedWriteback` 单条命令写回父序列并弹出；撤销恢复；循环嵌套拒绝 `NEST_CYCLE_DETECTED`；`pinnedVersion` 过期拒绝。
- **T6**：多机位面板不出现 `cam-a` 演示机位；展平写入时间线后可撤销；纯预览操作不增加撤销历史步数。
- **T7**：模拟单指边缘拖动中途出现第二指时取消拖动、零提交；锁定、越界、无素材元数据的参考片段继续按既有文案拒绝。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
