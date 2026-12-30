# 组 B 规划：桌面壳 Slip / Slide 链接音视频伙伴对齐与锁定轨混合选区提示校准（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 feat/studio-foundation-20261125 顶端 83dd6dd8903bc58fe9feafc6fd168330bd93ac19（组 B I-007 Step 6 完成记录）。main 仍为 5b753f0df4f8fa6b2f4fc940017defd486822ab0。下文行号均按该基线核对。
- **路径缩写**：UI = packages/studio_editor_ui/lib，TEST = packages/studio_editor_ui/test，NLE = packages/studio_nle_ops/lib/src，SDKTEST = packages/studio_sdk/test。
- **环境说明**：本切片为纯 Dart 会话状态编辑与 UI 测试，不依赖 libstudio_media.so；SDK 持久化 invertCommand 测试依赖 sqlite 与 libstudio_media.so，本机当前缺失后者，列为条件验收项。

---

## 一、现状核查（按 83dd6dd8 只读实测，探针在 /workspace 副本中运行，未改 /tmp/agent-repo）

1. **桌面 slipSelected 不联动链接伙伴，造成静默音画源错位**：UI/workbench_session.dart:4361-4383 只改选中且未锁定片段的 sourceInUs。实测载入三组链接音视频对（同 TEST/workbench/group_b_linked_slip_roll_slide_ui_20261230_test.dart 的 linkedThree()），单选视频 v0 执行 slipSelected(sourceDeltaUs: 100000) 后，视频源起点变为 1/10，链接音频 gap-1 仍为 0，提示仍为成功文案；1 步 Undo 可还原。
2. **桌面 slideSelected 不联动链接伙伴，直接破坏工程可读性**：UI/workbench_session.dart:4388-4451 只移动所选轨道的左/中/右三段。实测单选 vb 执行 slideSelected(timelineDeltaUs: 100000) 后，视频左段时长 1100000、中段起点 1100000，链接音频三段完全不动；随后读取 professional.nleDocument 抛 LINK_OFFSET_MISMATCH at /linkGroups/members（packages/studio_document/lib/project_semantics.dart:389），专业步进 slip 返回「NLE 约束：LINK_OFFSET_MISMATCH …；工程未改动」，Undo 后恢复可读。右侧 sourceInUs 修正已生效：vc 的 sourceInUs 由 2000000 变为 2100000，本切片不重复修该点。
3. **链接关系可读且不依赖会抛错的 getter**：绑定工程后 session.professionalPanelPreview['nleDocument'] 保留各片段 linkGroupId 与顶层 linkGroups（实测 slip 后仍为 3 组），即使 slide 后 getter 抛错也可读取。
4. **锁定轨混合选区提示误导**：slipSelected 在选区同时含锁定轨与未锁定轨片段时只改未锁定片段，却提示成功（实测 B 源入点 0→100000，锁定 A1 上 AU 不变）；全部选中片段位于锁定轨时提示「滑移拒绝：无可用选中片段或源入点越界」，未说明锁定。slideSelected 在唯一未锁定选中片段之外还选中锁定轨片段时同样提示成功。
5. **SDK 持久化 invertCommand 覆盖缺口**：SDKTEST 中没有 field_invert_slip_roll_slide 对应文件；文档层 packages/studio_document/test/field_invert_slip_roll_slide_test.dart（6 项）与 SDKTEST/i005_random_undo_slip_roll_slide_test.dart（经 undo 回到起始哈希）已覆盖文档语义与撤销，但没有 SDK 归档往返后 invertCommand 的 Slip/Roll/Slide 用例。
6. **其余候选**：D7 重启后成片同名覆盖（HANDOFF 已知遗留缺口，输出路径 UI/professional_workbench_controller.dart:4872、5017 形如 root/g代际-任务ID-outputName，代际仅在内存）属真实缺口，但涉及输出目录扫描与持久化策略，且 mix.f32 目录 :4934、:5083 同样按代际分层，边界更大；I-007 剩余项（嵌套音频变速曲线/分段/倒放、嵌套片段调色/蒙版、切变）当前均为显式拒绝码（NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED、NEST_CLIP_EFFECT_UNSUPPORTED、NEST_TRANSFORM_SHEAR），属能力扩展而非错误结果。故本切片选桌面链接对齐。

---

## 二、范围与非目标

### 本切片范围
1. slipSelected / slideSelected 在默认链接语义下同步链接伙伴，对齐 NLE _linkMembers（NLE/editorial_apply.dart:1517-1533）与 _slideClip（:221-328）的伙伴三元组规则。
2. 伙伴相关失败一律原子拒绝：不写 _clips、不压撤销栈、给出中文原因。
3. 锁定轨混合选区与全锁定选区的提示校准（只改文案，不改哪些片段被编辑）。
4. 新增桌面 UI 测试；条件允许时新增 SDK 持久化 invertCommand 测试。

### 非目标
- 不修改 NLE、文档层、professional_nle_adapter.dart、desktop_workbench_shell.dart、schema、u3 白名单与任何既有测试文件。
- 不新增桌面 Roll（workbench_session.dart 无 rollSelected）。
- 不处理正向 slide 左侧片段超出素材末尾、slip 超出素材末尾（实测 slipSelected(sourceDeltaUs: 100000000) 仍成功）、WorkbenchClip.copyWith 的 assetId 问题、桌面路径的字幕锚点维护（现状桌面 Slip/Slide 不维护字幕，保持不变）。
- 不引入 allowDesyncForTrim 桌面开关；桌面始终按链接联动。
- 不处理 D7 重启同名覆盖与 mix.f32 残留，不翻转诚实门。

---

## 三、目标设计

### 3.1 链接伙伴解析（只读）
- 新增私有只读辅助 _desktopLinkPartners()：读取 professionalPanelPreview['nleDocument']；不是 Map、无 linkGroups 或结构异常时返回空映射（等价于无链接，保持旧行为）。返回 clipId → 同组全部成员 clipId。
- 只接纳成员全部存在于当前 session.clips 的链接组；成员缺失时该组视为不可联动，若本次编辑触及该组则原子拒绝「滑移拒绝：链接伙伴缺失」/「滑动拒绝：链接伙伴缺失」。

### 3.2 slipSelected（:4361-4383）
- 先按现有规则得到目标集合 targets（未锁定且 sourceInUs + sourceDeltaUs >= 0）。
- 将 targets 中每个片段的链接伙伴并入扩展集合；伙伴已在 targets 中则不重复计算。
- 写入前逐一校验每个新增伙伴：所在轨道未锁定，否则「滑移拒绝：链接伙伴所在轨道已锁定」；伙伴 sourceInUs + sourceDeltaUs >= 0，否则「滑移拒绝：链接伙伴源入点越界」。任一失败整次拒绝。
- 通过后一次 _pushUndo()，对扩展集合统一写 sourceInUs + sourceDeltaUs；成功文案保持不变。

### 3.3 slideSelected（:4388-4451）
- 保留现有单选、相邻、紧邻、左右时长与右侧源入点校验及原提示。
- 对 left / mid / right 分别取链接成员，按 _slideClip 规则在每个伙伴轨道上配对同轨且首尾相接的左、中、右伙伴，形成三元组；伙伴数量无法一一配对、或伙伴轨道上不相邻/不紧邻时，原子拒绝「滑动拒绝：链接伙伴左右片段必须与其紧邻」。
- 每个三元组按同一 timelineDeltaUs 校验：正向时右伙伴 durationUs > d，负向时左伙伴 durationUs > -d，右伙伴 sourceInUs + (d * 右伙伴.rate).round() >= 0，三元组任一成员所在轨道未锁定。失败分别提示「滑动拒绝：链接伙伴右侧/左侧片段不足以让出时间」「滑动拒绝：链接伙伴右侧源入点不足」「滑动拒绝：链接伙伴所在轨道已锁定」。
- 通过后一次 _pushUndo()，每个三元组按现有公式写入：左段 durationUs + d；中段 startUs + d；右段 startUs + d、durationUs - d、sourceInUs + (d * rate).round()。同一片段只写一次。
- 成功后 professional.nleDocument 必须可读取且不抛 LINK_OFFSET_MISMATCH。

### 3.4 锁定轨提示校准
- slipSelected：targets 为空且选中片段全部位于锁定轨时，提示「滑移拒绝：选中片段所在轨道已锁定」；targets 非空但选中片段中存在锁定轨片段时，成功文案末尾追加「（已跳过锁定轨道上的片段）」。
- slideSelected：selected 非空且 unlocked 为空时，提示「滑动拒绝：选中片段所在轨道已锁定」；成功且 selected 中存在锁定轨片段时，成功文案末尾追加同一括号说明。
- 既有测试只断言 contains('滑移拒绝')、contains('单选')、contains('滑动 Slide')、contains('滑移 Slip')，追加与新文案不破坏这些断言；编码后须原样重跑确认。

### 3.5 Undo / Redo 与守卫
- 伙伴与主片段在同一次 _pushUndo() 中写入，Undo 1 步整体还原，Redo 1 步整体重做；_Snapshot 已包含 clips 与 professional。
- 所有 _clips = 写入保留在 slipSelected / slideSelected 方法体内，u3 计数不新增写入点；辅助方法只读。
- workbench_session.dart 不引入 dart:io。

---

## 四、修改文件清单（仅编码阶段修改）

1. packages/studio_editor_ui/lib/workbench_session.dart：slipSelected、slideSelected、只读链接解析辅助与锁定提示。
2. 新增 packages/studio_editor_ui/test/workbench/group_b_desktop_linked_slip_slide_20261230_test.dart（T1–T4，无 dart:io）。
3. 条件新增 packages/studio_sdk/test/field_invert_slip_roll_slide_persisted_test.dart（T5；需 sqlite 与 libstudio_media.so）。

---

## 五、测试与验收矩阵（T1–T6）

- **T1（桌面 Slip 链接对齐）**：linkedThree() 单选 v0 执行 slipSelected(±100000)，v0 与 gap-1 源入点同步变化，其他组不变；同时选中 v0 与 gap-1 结果相同且不重复偏移；非 1x 伙伴保持同一源偏移；Undo 1 步还原、Redo 1 步重做。
- **T2（桌面 Slide 链接对齐）**：单选 vb 正向/负向 slide，音频左/中/右三段与视频同步移动、右伙伴 sourceInUs 按自身 rate 更新；之后 professional.nleDocument 可读取且无 LINK_OFFSET_MISMATCH，专业 slip 步进可执行；Undo/Redo 1 步往返。
- **T3（原子拒绝）**：伙伴轨道锁定、伙伴源入点越界、伙伴左右不紧邻（含 J/L 错位）、伙伴时长不足、伙伴缺失，均提示对应中文原因，session 片段与 toProjectJson 不变，不压撤销栈。
- **T4（锁定提示与无链接零回归）**：混合锁定 slip/slide 成功并追加跳过说明，编辑结果与现状一致；全锁定提示锁定原因；无链接工程的 Slip/Slide 行为与文案逐字不变；空选区、多选 slide 原拒绝文案不变。
- **T5（SDK 持久化 invertCommand，条件项）**：SlipClip / RollCut / SlideClip 后 saveArchive + restoreArchive，再 invertCommand 对应命令，验证还原并 Undo/Redo；后续冲突编辑后 invert 报 UNDO_CONFLICT。环境缺 libstudio_media.so 时如实记录未运行，不以文档层测试替代宣称通过。
- **T6（回归与静态检查）**：原样重跑 TEST/workbench/group_b_linked_slip_roll_slide_ui_20261230_test.dart、TEST/commercial/commercial_shell_slip_slide_ui_test.dart、commercial_distinct_refuse_state_paths_test.dart、commercial_distinct_edit_ops_linux_test.dart、commercial_distinct_session_ops4_linux_test.dart、commercial_cold_reopen_process_harness_test.dart、TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart（0 新增违规）；flutter analyze 修改与新增文件 0 问题；产品 UI 零 dart:io；诚实门不变。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；产品代码未修改，/tmp/agent-repo 保持干净。
- 不宣称 D7 重启覆盖、I-007 剩余能力或六端验收完成。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 main。
