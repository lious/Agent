# 候选规划：D2 专业时间线修剪与结构编辑（P-005、P-006、P-007、P-008）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-005、P-006、P-007、P-008
- **双总清单归属**：组 A 第 1 项 Undo/Redo（每次专业修剪是一条可撤销命令）；组 B 第 1 项 PEC（修剪结果须进入节目预览与导出）；组 A 第 2 项 Agent 时间线路由（嵌套写回仍缺进入路径，不在本规划接线）。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-005 Ripple / Roll / Slip / Slide — 部分

- `studio_nle_ops` 有 `RippleTrimOp`（支持 `in`/`out`）、`RollEditOp`、`SlipClipOp`、`SlideClipOp`。
- 默认工具栏 `ProfessionalEditingToolbar` 提供模式选择和「−1帧」「+1帧」，调用 `stepProfessional`。Ripple 固定 `edge: 'out'`，没有入点波纹。步进量固定 `Q.of(direction, 30)`，即按 30fps 的一帧，不跟随序列帧率。
- 时间线片段边缘拖动 `_commit` 调用 `session.editClip`，不读取当前专业模式。选了 Ripple/Roll 后拖边缘仍是普通修剪。
- 适配器把会话轨道写成 `syncLock: true`，没有用户可切换的同步锁。
- `applyNle` 在发布前用核心 inverse 校验 canonical JSON，失败时「工程未改动」。

### P-006 J/L-cut、音画分离和重连 — 部分

- 工具栏有「音画分离」「音画重连」「J-cut」「L-cut」。
- `linkOrCut` 的 J/L 位移固定为 `Q.of(±1, 30)`，不能按拖动距离或输入帧数调整；需要同时选中一个视频片段和一个音频片段。

### P-007 Compound / Nest — 部分

- 工具栏「创建复合片段」调用 `CreateCompoundClipOp`，作用于当前选中片段，经 `applyNle` 写入会话历史。
- `enterClosedNestedReadonly` 只能「只读打开子时间线（不可持久化编辑）」。
- Phase 12「复合片段与嵌套时间线」的打包、步入、就地分解、循环检测都基于 `_demoCompoundBase()` 的演示片段 `c1`/`c2`/`inst-demo`，消息写「已预览」，不改当前时间线。
- 因此：创建可用，进入后编辑并写回父序列缺失。Agent 能力 `timeline.nest.commitWriteback` 仍缺进入路径，本规划不替它伪造。

### P-008 多机位与多类标记 — 部分

- 工具栏「多机位音频对齐」`syncAudio` 使用所选片段已读取的真实 PCM 做互相关，锁定、负时间、碰撞时拒绝，成功后移动片段，可撤销。这是真实路径。
- Phase 12 多机位面板使用 `_demoMulticamAngles()` 的演示机位 `cam-a/b/c`；`flattenMulticamToTimeline` 消息为「已预览多机位展平（不改写时间线）」。没有多画面监视器，也没有在播放头切角并写入时间线。
- 会话标记 `markers` 是 `List<int>`，只有时间点，没有名称、颜色、区间。`studio_document` 的 `TimelineMarker` 已有 label、duration、colorRGBA，但默认工作台标记没有使用它。

## 二、本规划范围

1. **P-005 拖动接入模式**：片段边缘拖动结束时，按当前专业模式生成对应 NLE 操作；选择模式保持现有 `editClip`。一次拖动一条命令。
2. **P-005 入点波纹**：提供入点/出点选择，或按拖动的边缘决定 `edge`。
3. **P-005 帧步长**：步进量改为序列帧率的一帧。
4. **P-005 同步锁**：在轨道头提供同步锁开关，写入适配器的 `syncLock`，不再固定 true；切换本身可撤销。
5. **P-006 可变 J/L**：J/L-cut 位移可由拖动或帧数输入决定，保留 ±1 帧按钮作为快捷方式。
6. **P-007 嵌套编辑**：进入复合片段后在子时间线内编辑，退出时把子序列改动作为一条可撤销命令写回父序列；循环嵌套拒绝。先写清进入路径栈的数据结构，再送审。
7. **P-008 多机位**：Phase 12 面板改为读取当前工程中用户指定的机位片段及其真实 PCM 或时间码；演示机位只保留在测试 fixture。展平结果经确认后写入时间线，成为一条可撤销命令。切角写入前显示将生成的片段列表。
8. **P-008 标记**：默认工作台标记支持名称、颜色和区间，复用 `TimelineMarker` 字段；旧的整数标记读取为无名称点标记。

## 三、明确不做

- 不接 Agent 的 `timeline.nest.commitWriteback` 路由。
- 不做自动波形同步的质量宣称；低置信度结果必须人工确认。
- 不宣称多机位播放同步或相机时钟漂移校正已验证。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`
4. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
5. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 12 多机位与复合片段区域）
6. `packages/studio_editor_ui/lib/workbench_session.dart`（标记结构，若审核同意）
7. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：Ripple 模式下拖出点和拖入点分别产生出点、入点波纹；撤销后 canonical JSON 与操作前一致。
- **T2**：Roll、Slip、Slide 模式下拖动边缘走对应操作；选择模式行为不变。
- **T3**：25fps 序列中一步等于 1/25 秒。
- **T4**：关闭某轨同步锁后，波纹不移动该轨；开关可撤销。
- **T5**：J/L-cut 可按 5 帧位移；锁定轨拒绝且零半写。
- **T6**：进入复合片段修改后退出，父序列反映修改；撤销恢复；循环嵌套被拒绝。
- **T7**：多机位面板不出现 `cam-a` 演示机位；展平写入时间线后可撤销。
- **T8**：标记可命名、改色、设区间；旧草稿整数标记可读取。
- **T9**：锁定、越界、无素材元数据的参考片段继续按既有文案拒绝。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
