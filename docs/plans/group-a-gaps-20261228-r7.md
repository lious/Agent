# 规划草案：组 A 补缺（撤销重做、Agent 时间线路由、跨端保存归档、后台任务）

- **日期**：2026-12-28（Asia/Shanghai，UTC+8）
- **起草**：啾啾
- **状态**：**R7 草案，未批准**。R6 已把视频轨、字幕轨的静音和独奏补进画面失效，但没有把字幕轨单独写成字幕叠加预览过期。跨端要求字幕轨静音和独奏使字幕叠加预览过期。R7 拆开这两类轨道。须经字幕导出、音频、跨端、美术设计对 R7 **4/4** 审核同意后才能编码。对更早版本的同意不计入 R7。
- **流程**：规划设计 → 审核优化 → 编码 → 测试。本稿只处于规划设计阶段。
- **基线**：\`/tmp/agent-repo\`，分支 \`feat/studio-foundation-20261125\`，\`c52d1831\`（D8 已落地）。
- **与已审核合同的关系**：本稿补充 \`capability-group-a-remaining-20261228-r2.md\`（下称「组 A R2」）。组 A R2 已批准的范围保持有效；本稿若要改变其中某项（尤其是三项 Agent 能力的接线与载荷），须以本稿获得 4/4 为准，不能把本稿视为已批准。
- **复核对象**：\`group-a-verification-20261228.md\`（下称「前次核验」）。
- **编号**：使用描述性名称「组 A 补缺·第一步」等，不使用 C31、M40、X34。
- **证据口径**：本次只做静态源码阅读，未运行测试或基准。下文行号均为 \`c52d1831\`。标为 **【静态推断】** 的结论由阅读代码得出，尚未运行复现。性能数字若无特别说明，均为历史报告。

路径缩写：\`UI/\` = \`packages/studio_editor_ui/lib/\`；\`WS\` = \`UI/workbench_session.dart\`。

## 〇、现状与用户要求对照

| 用户要求 | 当前行为（\`c52d1831\`） | 结论 |
| --- | --- | --- |
| 1. Undo/Redo，含耗时与成本；移动面板多步合成一步；所有时间线数据变更可撤销重做 | 已有面板会话、滑杆与拖动合并、Agent 复合操作。面板会话仍需手动点「面板编辑」；字幕旁路文件、字体引用、入出点不能正确撤销；D7 恢复自动保存会清空历史；默认工作台内存撤销栈无实测耗时 | 部分满足 |
| 2. 时间线编辑能力路由，支持 Agent 时间线功能 | 52 个 A3 能力已注册。对话入口仍未接粘贴、追加音频、嵌套写回；3 项只读查询未接对话；4 项豁免；1 项关闭 | 部分满足 |
| 3. 跨端工程互通，保存相对路径；核对保存、自动保存、归档的性能与正确性 | 有工程根时保存相对路径；外部素材导入不复制进工程；Web 无工程根；自动保存仍可能写入未应用预览；D7 的恢复记录只在内存 | 部分满足 |
| 4. 后台任务：接入功能、叠加顺序、互斥、优先级、改动前序效果是否重跑、进度与管理界面 | 调度机制和任务中心界面已有。真实功能大多未接入同一调度器。D7 修正了预渲染的虚假缓存和部分指纹 | 部分满足 |
| 5. 全量测试 | **暂停**，等功能与 UI 收口 | 保持暂停 |

### 前次核验中因 D5–D8 而变化的结论

| 前次核验 | 当前代码 |
| --- | --- |
| 硬件编码器规划、Round-Trip 审计、崩溃恢复演示等写入撤销历史 | D5–D7 已去掉部分演示写入：硬件编码器规划、工程快照对比、侧链闪避规划、响度合规规划、崩溃恢复演示、Round-Trip 审计。仍有残留，见 1.1 |
| 预渲染区段指纹不含 \`professional\` 和序列 LUT | D7 已让预渲染区段指纹包含部分 \`professional\` 视觉配置和序列 LUT（\`WS:1066-1147, 1167-1185\`）。\`commitProfessional\` 会同步预渲染区段（\`WS:409-411\`）。但 \`backgroundContentFingerprint()\`（\`WS:586-606\`）仍不含 \`professional\`、媒体、轨道和字幕旁路，且 \`commitProfessional\` 仍不调用 \`notifyProjectChanged\` |
| 预渲染不可用时标为 \`valid\`，空区段填演示数据 | 已修正：不可用时保持 \`stale\`，空区段显示空态（\`WS:1327-1384\`）。预渲染仍在统一调度器之外执行 |
| 崩溃恢复演示写死 \`snap-ok\` | D7 改为读取真实自动保存记录；这些记录只存在内存，最多 20 条（\`WS:431-465\`） |
| Agent 三项未接线；外部素材未复制；波形使用独立调度器 | 均未变化 |

## 一、Undo / Redo

### 1.1 当前行为

- 默认工作台使用内存快照栈 \`_undo\` / \`_redo\`（\`WS:423-424\`）。\`undo()\`、\`redo()\` 在面板会话期间不执行（\`WS:3162-3187\`）。撤销时保留当前播放头，只在时间线变短时裁剪（\`WS:3468-3471\`）。
- 面板会话：\`beginPanelSession\` 记录打开前快照；\`cancelPanelSession\` 恢复该快照且不改撤销/重做栈；\`applyPanelSession\` 有净变化时只压入一步（\`WS:1784-1824\`）。
- 移动端：检查器仍显示「面板编辑」按钮，点了才开始会话（\`UI/professional_workbench_panels.dart:2128-2137\`）。未点时，每次修改各自成为一步。系统返回在活动会话中等于取消。
- 移动抽屉的关闭按钮、再次点击同一分类、打开导出或设置，都会直接关闭抽屉，不结束活动会话（\`UI/compact_workbench_drawer.dart:339-393\`）。\`openExportRail\` 等函数调用 \`selectInspector('')\` 后，即使切换被未应用修改阻止，仍继续切换右侧栏（\`WS:3348-3378\`）。**【静态推断】** 这些路径可能让面板会话留在后台，或让用户离开后无法看到取消/应用栏。
- 滑杆手势在无面板会话时自成一步，有面板会话时并入面板（\`UI/professional_workbench_controller.dart:583-595\`）。时间线拖动松手才写入，\`editClip\` 只记录一步（\`WS:3047-3090\`）。
- Agent 多步计划经 \`CompoundEditOperation\` 一次提交，不降级为逐步提交（\`packages/studio_agent/lib/timeline_capability_router.dart:340-380\`）。

本次复核发现的撤销缺口：

1. **字幕旁路文件与字体引用**：\`putCaptionSidecar\`、\`putFontRefUri\` 会压入撤销记录（\`WS:696-713\`），这两个字段也会保存进工程（\`WS:2546-2560\`）。但 \`_Snapshot\`、\`_snap()\`、\`_restore()\` 都不包含它们（\`WS:243-272, 3426-3478\`）。因此撤销会消耗一步历史，内容却不变；面板取消也无法恢复它们。
2. **入点和出点**：快捷键 \`markIn\` / \`markOut\` 直接赋值（\`WS:1890-1893\`），不记录撤销。两者会保存进工程。
3. **全部片段分割**：\`splitAllAtPlayhead()\` 重建上一条撤销快照时漏掉 \`inPointUs\`、\`outPointUs\`（\`WS:3126-3160\`）。若在面板会话中调用，\`splitAtPlayhead()\` 不向 \`_undo\` 新增记录，但随后仍会改写 \`_undo\` 中原有的最后一条。**【静态推断】** 这会破坏面板打开前的历史。
4. **恢复自动保存**：D7 的 \`restoreAutosaveRecord\` 调用 \`restoreProjectJson\`（\`UI/professional_workbench_controller.dart:6439-6456\`），后者清空撤销和重做栈（\`WS:2938-2940\`）。D7 原计划是「按正常工程加载流程切换」；本稿提出改为可撤销的一步，需要审核方确认这一变更。跨端交接面板应用解包工程也会清空历史（\`UI/cross_device_project_handoff_panel.dart:203\`）。
5. **嵌套子序列**：\`trimNestedChildClip\`、\`editNestedChildDurationUs\` 修改工作副本时没有逐步撤销；只有写回父序列才成为一步（\`UI/professional_nle_adapter.dart:909-990, 1115-1198\`）。
6. **空操作**：\`commitProfessional\` 和 \`setTrack\` 等不先判断内容是否变化就记录撤销，并清空重做栈（\`WS:394-414, 2986-3009\`）。面板差异指纹只去掉播放头，仍包含片段的 \`selected\`（\`WS:1774-1781\`）。**【静态推断】** 面板内只改变选择，也可能在应用时产生一步撤销。
7. **残留演示写入**：响度合规质检演示（\`UI/professional_workbench_controller.dart:5586\`）、母线混音预览（\`:5551\`）、成片质检探针演示（\`:7990\`）仍调用 \`commitProfessional\`。同一文件还有 60 行同时包含 \`commitProfessional\` 和「未运行 FFmpeg」的写入。
8. **D5–D8 的正常编辑**：D5 确认节拍候选、D6 字幕文本、逐词时间、确认覆盖人工词、确认译文，均经 \`commitProfessional\` 或 \`setMany\` 写入；未确认的候选只在内存中。保留这些行为。本次没有穷举控制器的全部写入路径。

### 1.2 耗时与成本

历史报告 \`docs/studio/undo-redo/benchmark-u8e-20261225.md\`（2026-12-25，云端 Linux，SDK/SQLite 路径）：

| 指标 | p95 | 门槛 |
| --- | ---: | ---: |
| B-1 undo / redo | 8.750 / 9.049 ms | 50 ms |
| B-2 undo / redo（500 关键帧） | 14.655 / 17.857 ms | 50 ms |
| B-3 面板合并 Apply（50 步） | 77.537 ms（max 80.243 ms） | 80 ms |
| B-4 Cancel | 417.811 ms | 10 ms，未达标 |

该报告说明 B-4 的计时区间包含 50 次独立完整 \`applyEdit\`。这些数字不能代表默认工作台的内存快照栈。默认工作台每次 \`_snap()\` 都会对 \`professional\` 做 JSON 深拷贝，\`_restore()\` 再做一次；撤销栈没有看到数量上限。面板控件每次构建还会计算 \`activePanelSessionHasChanges\`，即序列化整个工程（\`UI/professional_workbench_panels.dart:2149\`）。**【静态推断】** 大工程或内嵌 LUT 文本较多时，内存和构建成本会明显上升。

### 1.3 提议改动

1. **补全快照**：\`_Snapshot\` 增加 \`captionSidecars\` 和 \`fontRefUris\`，\`_snap\`、\`_restore\` 一并处理。新增统一的快照复制方法，\`splitAllAtPlayhead\` 改用它；面板会话中调用时不改动已有撤销栈。
2. **入点和出点**：设置入点、出点时记录撤销。吸附 \`snapping\` 目前不单独记录撤销，但会随其他快照恢复；本稿把它归为编辑偏好，撤销其他编辑时保留当前吸附值，避免撤销片段编辑时意外改变吸附。此项请审核方确认。
3. **统一事务入口**：在 \`WS\` 增加同步批量事务 \`runEditTransaction(label, action)\`。开始前取快照，期间所有写入合并；成功且有净变化才登记一步；抛错则整体回滚，撤销栈和重做栈保持原样。异步操作先完成耗时工作，再在同步事务内提交结果。
4. **移动面板自动开始**：紧凑布局的移动抽屉打开时，由控制器在事件回调中自动开始会话，不在 \`build()\` 中启动。覆盖「基础、动效、调色、混音、动态字幕、品牌」以及抽屉内可编辑的工具。整个移动抽屉是一个外层会话，抽屉内切换子页签仍属于同一次会话。桌面常驻检查器保留每次操作各一步，并保留手动「面板编辑」；桌面若启用面板编辑，使用同一套提交规则。
5. **统一离开入口**：关闭按钮、再次点击分类、切换到导出/设置、切换工程、返回首页，都先经过同一个离开检查。无修改时结束会话并离开；有修改时留在面板内，显示「应用并离开」和「取消并离开」。点「✓ 应用」提交并关闭移动面板；点「✕ 取消」或系统返回，恢复到打开前并关闭。不新增弹窗。
6. **面板内逐步撤销**：为面板会话和嵌套工作副本增加局部撤销/重做。局部撤销只影响当前预览；最终应用仍只向全局历史登记一步。滑杆一次拖动在局部历史中也只算一步。局部历史达到内存预算前先实测，不预设丢弃全局历史。
7. **恢复快照可撤销**：用户在同一工程内恢复某条自动保存记录时，先校验目标，再把恢复前状态压入撤销栈，作为一步。打开另一个工程仍是生命周期切换，清空历史，不与前一工程混用。应用解包归档时，优先作为新草稿打开；若在当前工程内替换，则同样登记为可撤销的一步，并保留恢复前后的资源根映射。
8. **演示写入**：逐项检查残留演示和规划写入。纯演示、诊断、未执行的规划结果改存控制器内存，界面标明「演示」或「仅规划，未执行」。若某条记录实际影响时间线、预览或导出，则保留为真实编辑并可撤销。旧工程中已保存的演示字段读取时不报错，也不主动删除。
9. **性能**：面板差异判断改为比较编辑内容，忽略播放头、选择和纯运行时离线状态。缓存面板是否有修改的结果，只在编辑版本变化时重算。先测量，再决定是否对未变化的 \`professional\` 子树做结构共享；不改变撤销语义。

### 1.4 撤销规则

1. 任何改变持久化时间线数据的用户操作、Agent 操作或经用户确认的后台写回，都必须能撤销和重做。范围包括片段、轨道、标记、关键帧、转场、效果、调色、蒙版、变速、音频参数、字幕、字幕旁路文件、字体引用、媒体登记与重连、入出点、嵌套写回。
2. 一次普通操作 = 一步。一次滑杆拖动、一次时间线拖动、一次批量操作、一个 Agent 多步计划、一次移动面板应用，各自 = 一步。
3. 面板应用：有净变化时登记一步，撤销后回到打开面板之前。面板取消：直接恢复打开前状态，撤销栈和原有重做栈都不变。
4. 无净变化、校验失败或被锁定拒绝的操作，不登记历史，也不清空重做栈。新的有效编辑会清空重做栈。
5. 面板会话期间，Agent 写入和后台结果写回一律拒绝或延后，不能混入用户的面板预览。面板内的时间线外部编辑也须先结束面板会话。
6. 嵌套：每层子序列有自己的局部历史。写回父序列时，该层成为全局一步；若外层移动面板仍打开，则并入该面板。放弃退出丢弃该层工作副本。多层嵌套时保存并恢复上一层的工作副本，不从已保存文档重新读取而丢失上层未写回内容。
7. 播放头移动、选择、缩放、滚动、布局切换不进入撤销历史。撤销时保留当前播放头，必要时裁剪到恢复后的时间线范围。
8. 纯演示、诊断、缓存生成、离线检测不进入撤销历史。后台任务生成的代理若只是可再生缓存，不单独登记；若改变用户可见且持久化的媒体绑定，则登记一步。
9. 撤销和重做只恢复数据引用，不删除磁盘上的媒体文件。仍被当前工程、撤销栈、重做栈或恢复记录引用的文件不得清理。
10. 撤销/重做后触发一次已提交变更通知，用于自动保存和后台任务失效。
11. 撤销历史默认只在当前打开的工程会话内有效；本稿不承诺关闭工程后恢复完整撤销栈。

### 1.5 文件边界

- \`UI/workbench_session.dart\`：快照、事务、面板会话、入出点、全部片段分割、可撤销恢复。
- \`UI/professional_workbench_controller.dart\`：面板生命周期、局部历史、演示写入、恢复自动保存。
- \`UI/professional_nle_adapter.dart\`：嵌套工作副本局部历史。
- \`UI/professional_workbench_panels.dart\`、\`UI/compact_workbench_drawer.dart\`、\`UI/desktop_workbench_shell.dart\`、\`UI/studio_desktop_shell_app.dart\`：移动面板自动开始与离开入口。
- \`UI/motion_fx_inspector_panel.dart\`、\`UI/audio_mixer_keyframes_strip.dart\`、\`UI/phase6_workbench_panels.dart\`：仅在这些面板需要接入同一会话或显示临时演示状态时修改。
- 不改 \`UI/professional_keymaps.dart\`。不把默认工作台迁移到 SDK 的 SQLite 历史。

## 二、Agent 时间线编辑能力路由

### 2.1 当前行为

- 产品入口 \`UI/studio_desktop_shell_app.dart:1111-1120\` 调用 \`buildAgentTimelinePlanFromIntent\`，传入提示词、文档、序号、播放头和选中片段。
- 执行前有试运行和审批差异；提交时检查版本（\`UI/agent_approval_diff_card.dart:575-597\`）。Agent 的撤销/重做在面板会话中会拒绝，但 Agent 提交本身没有同样的面板检查。
- 目录中的 \`routed\` 只表示能力已注册，不表示对话入口已经接通。

剩余 11 项的当前状态：

| 类别 | 能力 | 当前状态与本稿处理 |
| --- | --- | --- |
| 只读查询（3） | \`timeline.query.inspect\`、\`timeline.query.clip\`、\`timeline.query.capabilities\` | 目录已有读取处理（\`packages/studio_agent/lib/timeline_capability_catalog.dart:204-272\`）。本稿提议接入对话，页内显示结果，不写撤销历史 |
| 原豁免，本轮接线 | \`timeline.track.setVisualMuteSolo\` | 产品侧已经支持。\`SetVisualTrackMuteSolo\` 会写入视频轨和字幕轨的 muted/solo，工作台 \`setTrackMuteSolo\` 对视频轨、字幕轨走这条命令，混音条也走同一条命令。Agent 目录仍把它标成豁免，并在执行前以 \`FEATURE_NOT_IMPLEMENTED\` 拒绝；对话参数目前只有 \`trackId\`。这是目录残留，不是产品未实现。本轮把该能力接到现有 \`setTrackMuteSolo\`：参数为 \`trackId\`，以及可选的 \`muted\`、\`solo\`，二者至少给一个。目标是音频轨时拒绝 \`VISUAL_TRACK_REQUIRED\`，锁定轨拒绝 \`FIELD_LOCKED\`，成功写入记一步撤销。不再用「返回未实现」作为保持拒绝的理由。执行条件如下：
   - 在 \`packages/studio_agent/lib/timeline_capability_catalog.dart\` 去掉 \`timeline.track.setVisualMuteSolo\` 的豁免，改为可执行能力，不再在执行前返回 \`FEATURE_NOT_IMPLEMENTED\`。
   - 参数 schema 增加可选布尔值 \`muted\`、\`solo\`，并规定二者至少给一个。当前 schema 只有 \`trackId\`，额外字段会被拒绝。
   - 对话解析的两处（\`agent_approval_diff_card.dart\` 约 1219 行和 2507 行）目前只生成 \`trackId\`。改为按音频轨静音独奏的同一套说法解析：静音、取消静音、独奏、取消独奏，并写入 \`muted\`、\`solo\`。无法判断目标状态时拒绝，不猜测。
   - 调用 \`setTrackMuteSolo\` 之前先确认目标是视频轨或字幕轨。该函数遇到音频轨会走 \`SetAudioTrackState\`，不会自行返回 \`VISUAL_TRACK_REQUIRED\`。音频轨在调用前拒绝 \`VISUAL_TRACK_REQUIRED\`，避免这条视觉能力改到音频轨。锁定轨拒绝 \`FIELD_LOCKED\`。成功写入只记一步撤销 |
| 豁免（其余 3） | \`timeline.asset.appendVideo\`、\`timeline.asset.attachPreviewProxies\`、\`timeline.asset.discardPreviewProxies\` | 保持拒绝：视频和代理须走受控导入。对话中明确说明原因 |
| 已关闭（1） | \`timeline.caption.explicitSourceCrop\` | 保持关闭 |
| 缺载荷或进入路径（3） | \`timeline.clip.paste\`、\`timeline.audio.appendAsset\`、\`timeline.nest.commitWriteback\` | 见下表 |

### 2.2 组 A R2 载荷合同与当前代码的差异

组 A R2 中的三份合同有多处不能直接通过当前核心校验。以下以当前代码为准提出修正。

| 项目 | 组 A R2 | 当前代码 |
| --- | --- | --- |
| 时间格式 | \`{num: int, den: int}\` | \`Q\` 与 Agent 路由要求 \`{n: String, d: int}\`，且为约分形式（\`packages/studio_document/lib/time.dart:27-58\`，\`packages/studio_agent/lib/timeline_route_types.dart:318-340\`） |
| 粘贴模式 | \`reject\` / \`overwrite\` / \`insert\` | 核心 \`PasteClips\` 接受这三个值（\`packages/studio_document/lib/overwrite.dart:3-8\`）；但能力目录写的是 \`reject\` / \`overwrite\` / \`ripple\`（\`packages/studio_agent/lib/timeline_a3_capabilities.dart:114-150\`）。目录需修正为 \`insert\` |
| 音频载荷 | \`asset\` 为 id、kind、durationUs、sampleRate、channels；\`blob\` 无 \`role\`；\`rights\` 为 license、attributionRequired、commercialAllowed | \`AppendAudioAsset\` 要求 \`asset.streams\` 中恰有一条音频流且无视频流（\`packages/studio_document/lib/persistent_audio.dart:770-790\`）。\`schemas/project.schema.json\` 要求 asset 含 version、name、originalBlobHash、streams、rightsId 等；blob 必填 \`role\`，\`bytes\` 为字符串；rights 必填 id、kind、assetIds、holder、statement、allowedUses 等 |
| 音频片段 id | \`clipId\` 必填 | 能力目录参数名为可选的 \`newClipId\`，缺省时由路由分配 |
| 嵌套策略 | 时长变化时为 \`clamp\` / \`extend\` / \`ripple\` | 核心只接受 \`null\`、\`fit\`、\`trim\`、\`ripple\`（\`packages/studio_document/lib/nest_edit.dart:640-690\`）。工作台界面的 \`clamp\` 映射为 \`trim\`；\`extend\` 需要适配器额外处理 |
| 嵌套版本 | 示例 \`rev-14-seq-child-1\` | 核心要求 \`pinnedVersion\` 为无符号整数字符串 |

### 2.3 三项能力的处理决定

| 能力 | 决定 | 理由 |
| --- | --- | --- |
| \`timeline.clip.paste\` | **条件接线**：先新增默认工作台的应用内剪贴板和复制入口，完成并通过定向测试后，才接 Agent | 载荷格式可由现有 \`buildClipboard\` 完整生成，但默认工作台目前没有保存剪贴板的地方 |
| \`timeline.audio.appendAsset\` | **保持不接线** | 默认素材箱的 \`MediaBinEntry\` 只有素材 id、名称、类型、uri、哈希、时长、采样率、声道等（\`packages/studio_media_cache/lib/proxy_relink.dart:43-100\`），没有 blob 字节数、MIME 和版权记录。工作台投影出的媒体资产 \`originalBlobHash\` 为 \`null\`，版权记录也声明未准入媒体字节和商业版权（\`UI/professional_nle_adapter.dart:205-235\`）。无法从现有数据诚实地生成完整载荷 |
| \`timeline.nest.commitWriteback\` | **条件接线**：只写回用户已在工作台进入的嵌套子序列 | D2 已提供真实的 \`nestedEntryStack\` 和工作副本；Agent 入口目前没有拿到这些数据 |

#### 粘贴载荷

- 新增默认工作台会话内剪贴板，保存 \`buildClipboard(professional.nleDocument, selectedClipIds)\` 的结果、所属草稿 id 和递增的复制序号。复制本身不改时间线，不进撤销历史。
- 剪贴板不持久化；关闭工程、切换工程时清空。不读取系统剪贴板。
- Agent 只能请求「粘贴当前剪贴板」。路由宿主构造以下参数：
  - \`payload\`：宿主保存的 \`ClipboardPayload.toJson()\`，字段为 \`projectId\`、\`origin\`、\`clipIds\`、\`tracks\`、\`clips\`、\`effects\`、\`linkGroups\`、\`selectionGroups\`、\`transitions\`、\`hash\`。不接受模型自行提供的片段内容。
  - \`at\`：播放头或用户指定时间，格式 \`{n, d}\`。
  - \`targetTrackMap\`：可选，源轨道到同类型目标轨道。
  - \`mode\`：默认 \`reject\`；\`overwrite\` 和 \`insert\` 必须在审批差异中显示。\`insert\` 时可带 \`rippleTrackIds\`。
  - 计划版本使用现有计划的 \`expectedRevision\`。审批时再核对草稿 id、复制序号和剪贴板 \`hash\`；剪贴板已变化则拒绝。
- 拒绝情形：剪贴板为空、跨工程、目标轨道不存在或类型不同、轨道锁定、版本冲突。核心粘贴只支持视频/音频轨上的素材片段（\`packages/studio_document/lib/clipboard.dart:612-660\`）；复合片段、字幕等不支持的内容原样返回不支持。
- \`_publish\` 对新片段使用 \`assetId: previous?.assetId\`（\`UI/professional_nle_adapter.dart:400-414\`）。**【静态推断】** 粘贴产生的新片段可能丢失工作台媒体绑定。接线前须补上从文档素材到工作台媒体的映射，并保留原片段的增益、静音等工作台属性；映射与粘贴登记为同一步撤销。

#### 追加音频：保持不接线

- 对话中请求追加音频时，返回「尚未接入 Agent」，并引导用户使用媒体库导入后添加到时间线。
- 不生成默认版权，不把 \`user-owned\` 当作默认值，不用占位哈希或占位字节数。
- \`AppendAudioAsset\` 是导入新资产的操作，资产 id 已存在时会报 \`DUPLICATE_ID\`。因此也不能简单地把文档中已有资产再传给它。
- 后续若要接入，须另立规划：在受控导入时持久化真实 blob（哈希、字节数、MIME、相对路径、role）和用户确认的版权记录，并定义从素材箱到文档资产的映射。本稿不把这部分列为可直接编码。

#### 嵌套写回载荷与进入路径

- 进入路径只能来自用户在工作台通过 \`enterNestedEditable\` 建立的 \`nestedEntryStack\`。Agent 不自行进入，也不使用 \`_findNestClipId\` 在未指定时回落到第一个复合片段的行为。
- 宿主从当前栈逐层生成：
  - \`entryPath[i] = {nestClipId: frame.nestClipId, pinnedVersion: frame.pinnedVersion}\`
  - \`editedChildSequence\` = 当前 \`nestedChildWorkingCopy\` 的深拷贝
  - \`layerPolicies[i] = {nestClipId, lengthPolicy}\`：子序列时长未变时为 \`null\`；变化时取用户已选择的策略。界面 \`clamp\` → 核心 \`trim\`；\`ripple\` → \`ripple\`；\`extend\` 必须复用现有适配器的 \`extend\` 处理，不能直接传给核心。
  - \`rippleTrackIds\`：仅在存在 \`ripple\` 策略时提供。
- 执行时复用从 \`commitNestedExit\` 抽出的同一写回函数，保证界面和 Agent 的校验、时长策略和栈更新一致。试运行只计算差异，不改变栈。
- 审批时核对草稿 id、完整进入路径、各层版本和工作副本内容；任一变化则拒绝。未进入、未选择时长策略、版本失效、循环嵌套均拒绝。
- 成功后与手动写回一样登记一步撤销，并更新嵌套栈。

### 2.4 其他路由改动

- 给 \`buildAgentTimelinePlanFromIntent\` 增加可选的只读宿主上下文，由 \`studio_desktop_shell_app.dart\` 和 \`art_reachability_surfaces.dart\` 两个调用点按需传入。上下文不由提示词构造。
- 接入三项只读查询。能力查询结果区分「已接对话」「仅目录注册」「豁免」「关闭」，避免把目录注册显示成可用。
- Agent 提交时若有活动面板会话，返回 \`PANEL_SESSION_ACTIVE\`，不写入。
- D5–D8 新增的工作台功能（如逐词字幕时间、混音）不自动宣称已有 Agent 路由。本稿只为已注册能力补齐上述路由；若要新增 D5–D8 的 Agent 能力，另行列出能力 id 和载荷再送审。
- 保留现有试运行、审批、版本检查和复合操作原子提交。

### 2.5 文件边界

- \`UI/agent_approval_diff_card.dart\`：意图解析、只读查询、条件接线、面板会话检查。
- \`UI/studio_desktop_shell_app.dart\`、\`UI/art_reachability_surfaces.dart\`：传入宿主上下文。
- \`UI/workbench_session.dart\`、\`UI/pro_timeline_editor.dart\`：工作台剪贴板及页内复制、粘贴按钮。不改自定义快捷键文件；快捷键接入如有需要另行送审。
- \`UI/professional_nle_adapter.dart\`：新片段媒体映射、抽取共用嵌套写回函数。
- \`packages/studio_agent/lib/timeline_a3_capabilities.dart\`：仅修正粘贴模式枚举。
- \`packages/studio_agent/lib/timeline_capability_catalog.dart\`：去掉 \`timeline.track.setVisualMuteSolo\` 的豁免，并在参数 schema 中加入 \`muted\`、\`solo\`。
- 不改 \`AppendAudioAsset\` 的准入规则，不改 \`schemas/project.schema.json\`。

## 三、跨端工程互通、保存、自动保存与归档

### 3.1 当前行为

- 有 \`projectRoot\` 时，媒体、代理、字幕旁路文件、字体保存为相对路径（\`WS:743-770, 2541-2560\`）。桌面宿主注入 \`projectRootForDraft\`（\`apps/studio_demo/lib/main.dart:302\`）。Web 宿主仍未注入，因此保存运行时 uri。
- 工程根之外的路径会保存成回退相对路径，例如 \`originals/<sourceHash>\`，但保存不复制文件。媒体库导入和重连仍直接写入探测结果（\`UI/media_bin_panel.dart:370-388\`）。\`importMediaEntry\` 已存在（\`packages/studio_media_cache/lib/studio_media_cache_io.dart:1698\`），生产代码未调用。
- 归档界面把 \`session.toProjectJson()\` 传给打包（\`UI/streaming_archive_panel.dart:235-240\`）。**【静态推断】** 外部素材此时已变成不存在的回退路径，完整原件归档会报 \`ARCHIVE_MISSING_SOURCE\`。
- 导入复制实现：已有目标文件长度相同时直接复用，不校验哈希；复制过程也没有核对源内容是否等于登记的 \`sourceHash\`（\`studio_media_cache_io.dart:1758-1783\`）。
- 加载时迁移旧绝对路径，找不到则标离线（\`WS:2624-2947\`）。
- 绝对路径扫描不检查 \`media[].source.uri\` 和 \`professional\` 内部（\`packages/studio_document/lib/project_asset_resolver.dart:254-318\`）。归档在媒体同时有顶层 \`uri\` 和嵌套 \`source.uri\` 时只改写顶层（\`packages/studio_store/lib/streaming_project_archive.dart:764-790\`）。当前正常保存的媒体条目使用顶层 \`uri\`。序列 LUT 以 \`cubeText\` 内嵌保存，不需要另拷文件。
- 自动保存：空闲 1 秒、最长 10 秒；播放头和选择变化不触发写盘（\`UI/draft_save_scheduler.dart\`）。跳过未提交编辑只看 \`hasUncommittedEditSession\` 和触控修剪预览（\`UI/studio_desktop_shell_app.dart:338-342\`），不看 \`hasActivePanelSession\`。**【静态推断】** 面板预览仍可能被自动保存。
- 调度器在 \`snapshotDocument()\` 返回空时已把 \`_dirty\` 设为 false（\`draft_save_scheduler.dart:112-126\`）。若只是简单跳过面板预览，面板打开前尚未写入的已提交修改也可能被漏掉。**【静态推断】**
- D7 在构建保存快照时记录自动保存记录（\`studio_desktop_shell_app.dart:344-352\`），早于指纹去重和实际写盘。记录只在内存，最多 20 条。**【静态推断】** 写盘失败或内容未变时也会留下恢复记录，应用重启后这些记录消失。
- 存储为空或被阻止时，\`writeEncoded\` 直接返回（\`studio_desktop_shell_app.dart:543-545\`），调度器随后可能显示已保存。**【静态推断】**
- 切换草稿时 \`openWorkbench\` 不等待上一次保存完成就切换会话（\`studio_desktop_shell_app.dart:723-732\`）。当前 \`flush()\` 在第一个 await 之前同步取得快照，因此通常会先取到旧草稿；若已有写入正在进行，行为更复杂。**【静态推断】** 需要定向测试确认。
- 归档按内容哈希去重并流式打包，支持取消和进度。打包先计算哈希，再读取源文件写入 zip；两次读取之间源文件若变化，发布前没有再次核对。**【静态推断】**

历史性能（\`docs/studio/portability/p4-save-autosave-archive-benchmark-report-20261224.md\`，2026-12-24，云端 Linux）：200 片段、约 50 KB 草稿，原子保存 P50/P95 约 2.9–3.8 / 3.8–5.2 ms；自动保存约 1008 ms，含 1 秒去抖。≥ 1 GiB 归档 AOT 打包 13444 ms，解包约 12.1 s，打包峰值内存 85.5 MiB。本次未重跑。\`AtomicDraftFileStore.write\` 仍是同步 IO（\`packages/studio_store/lib/atomic_draft_storage.dart:113-138\`）。

### 3.2 提议改动

1. **导入即收纳**：通过宿主注入的 Web 安全端口，把媒体库导入、单个重连、批量重连接到 \`importMediaEntry\`。复制完成并校验后，才登记媒体。批量重连合并为一步撤销。复制失败、取消或期间切换了工程，不登记，并清理临时文件。
2. **复制校验**：复制时同步计算 SHA-256；与登记哈希不一致则失败。已有目标文件须校验哈希后才能复用。拒绝符号链接逃出工程根。
3. **旧工程外部素材**：提供页内「收纳工程素材」操作，把仍可读取的外部素材复制进工程，并在同一步中更新媒体引用。找不到的素材标为离线，保留 Relink 入口。
4. **保存规则**：持久化的资源路径统一为工程内 POSIX 相对路径，使用 \`originals/\`、\`proxies/\`、\`captions/\`、\`fonts/\`、\`assets/\`。运行时再拼接到当前设备的工程根，以适应用户更换设备或移动端沙盒容器路径变化。保存函数本身不做大文件复制。遇到尚未收纳的外部素材，保存仍可写入，但页内显示「有素材未收纳」，并保留本机私有的重连信息；不把绝对路径写进可交换工程。若无法保留任何可恢复引用，则明确报错，不显示为完整可迁移。
5. **无工程根与 Web**：
   - 原生宿主在打开草稿时必须提供应用沙盒内的工程根。未提供时显示「当前草稿不可跨端迁移」。
   - Web 保存同样写相对逻辑路径。新增独立的 Web 媒体字节存储端口，使用 IndexedDB 按草稿和哈希保存媒体、字幕和字体字节；加载时恢复为运行时 blob URL。D7 的渲染队列继续使用 localStorage，不改动。
   - 浏览器清理数据或配额不足时，显示离线并要求重新选择文件。不宣称 Web 与原生端具有相同的持久性。
6. **统一路径清单**：在 \`project_asset_resolver.dart\` 定义已知资源字段清单，保存、加载、扫描和归档共用。包括顶层媒体、\`media[].source.uri\`、代理、字幕旁路、字体，以及 \`professional.nleDocument.blobs[].packagePath\`。对 \`professional\` 中其他疑似绝对路径的字段先报告；只改写已确认的资源字段，不改写字幕文本、片段名称等普通文本。
7. **自动保存只写已提交状态**：面板会话期间，自动保存写入打开面板前的已提交快照；若该快照与上次保存相同则跳过。应用或取消后再保存最终状态。跳过时保留未完成的脏标记。
8. **恢复记录**：只有实际写盘成功后才登记恢复记录，内容未变不重复登记。恢复记录不进入撤销历史。两端分别规定：
   - 原生端（桌面与移动端的应用沙盒）：每个草稿最近 20 条恢复记录写入该草稿工程根下的恢复目录，应用重启后可读。
   - Web 端选定持久化：每个草稿最近 20 条恢复记录写入 IndexedDB，按草稿区分，浏览器刷新或重新打开后可读。浏览器清理站点数据或配额不足导致记录丢失时，页内提示恢复记录不可用，不显示为仍可恢复。不把 Web 的刷新后可读写成与原生重启后可读相同的持久性保证。
9. **保存失败与切换**：存储不可用时保持「仅保存在内存」或错误状态，不显示已保存。切换草稿前等待当前草稿的已提交状态写入；失败时留在当前草稿并页内提示。
10. **归档**：
    - 归档使用已提交快照，并附带仅运行时使用的源文件映射，使尚未收纳但仍可读取的外部素材也能被打包。该映射不写入归档。
    - 面板有未应用修改时，页内要求先应用或取消，再开始归档。
    - 按统一路径清单改写全部资源引用。发布前确认写入内容与清单哈希一致；优先在写入 zip 的同一遍流中计算哈希，避免额外整包读取。
    - 归档不改动当前时间线，不登记撤销。解包到新目录后校验每个文件的哈希和路径，再加载工程。
    - 链接模式和代理模式继续列出未打包资源，不显示为完整归档。
11. **性能**：保留 1 秒 / 10 秒去抖和流式归档。写盘执行方式按端分开写，不把桌面原生的后台写盘写成六端通过。
   - 原生端：把原子写盘移到串行后台执行，保持临时文件、刷新、重命名和备份顺序。写盘失败时按第 9 条保持「仅保存在内存」或错误状态，不显示已保存。切换草稿前等待当前草稿这次串行写入结束；失败则留在当前草稿并页内提示。
   - Web 端：草稿和恢复记录的 IndexedDB 写入仍在浏览器主线程发起，使用异步事务，不移到后台 isolate，也不宣称离开主线程。事务未完成或失败时，不显示已保存。切换草稿前等待当前草稿的 IndexedDB 事务完成；失败则留在当前草稿并页内提示，与第 9 条一致。配额不足时按第 5 条显示离线或错误，不显示已保存。
   - 每次保存仍序列化全部草稿；记录草稿数量和字节数，若多草稿场景超标，再提出按草稿拆分存储，本稿不直接改变存储格式。性能数字按实际测量的平台分别记录。

### 3.3 文件边界

- \`UI/workbench_session.dart\`：已提交快照序列化、收纳后的媒体更新。
- \`UI/media_bin_panel.dart\`：导入、重连、批量重连入口。
- \`UI/studio_desktop_shell_app.dart\`、\`UI/draft_save_scheduler.dart\`、\`UI/draft_save_status_pill.dart\`：自动保存、失败状态、切换草稿。
- \`UI/professional_workbench_controller.dart\`：仅恢复记录相关部分。
- \`packages/studio_document/lib/project_asset_resolver.dart\`：统一路径清单与扫描。
- \`packages/studio_media_cache/lib/studio_media_cache_io.dart\`：复制校验。
- \`packages/studio_store/lib/streaming_project_archive.dart\`、\`packages/studio_store/lib/atomic_draft_storage.dart\`：归档与原子保存。
- \`UI/streaming_archive_panel.dart\`、\`UI/cross_device_project_handoff_panel.dart\`、\`apps/studio_demo/lib/native_workbench_archive_port.dart\`、\`apps/studio_demo/lib/main.dart\`：归档输入与桌面端口注入。
- \`apps/studio_web/lib/main.dart\`、\`apps/studio_web/lib/export_media_snapshot_web.dart\`，以及新增的 Web 媒体存储文件：Web 相对路径与字节存储。
- \`UI/\` 和 \`packages/studio_document\` 不引入 \`dart:io\`。

## 四、后台任务

### 4.1 当前行为

- 调度器支持依赖、资源槽、写入锁、并发和磁盘预算（\`packages/studio_media_cache/lib/src/scheduler/background_scheduler.dart:880-950\`）。排序依次为：优先级层级、任务类型权重、离播放头距离、入队顺序、任务 id（\`background_job.dart:508-545\`）。
- 工作台创建了 \`BackgroundTaskCoordinator\`，但生产代码仍没有调用 \`registerRunner\`。
- 三个演示作业目前由预渲染栏的「示例作业」按钮加入（\`UI/proxy_prerender_workbench_bar.dart:400-404\`）；前次核验写成启动时放入，这里更正。该按钮会写入固定的电量、温度和 8 GiB 磁盘预算。
- D1 波形分段仍使用提取器自己的调度器（\`packages/studio_media_cache/lib/studio_media_cache_io.dart:337\`）。缩略图和波形共享 \`DerivedMediaLimiter\`：缩略图 2、波形 2、合计 4。
- 预渲染在调度器外执行。完成后直接写回整组区段（\`WS:1386-1432\`）。**【静态推断】** 渲染期间时间线若变化，旧结果可能覆盖新状态。
- D7 导出队列可持久化，重开后未完成任务标为中断，由用户重试或清除。导出队列仍独立运行。
- \`notifyProjectChanged\` 仍只在字幕旁路、媒体、批量重连、分割、修剪、片段增益和预制效果中调用。
- 界面已有：导出侧任务栏可打开任务中心和管线详情；任务中心支持暂停全部/恢复全部、清理已完成、重跑、重试、取消（\`UI/export_rail_taskbar.dart:721-728\`，\`UI/background_task_center_panel.dart:477-495, 674-703\`）。

### 4.2 提议的接入范围与依赖顺序

以每个工作台会话的 \`session.backgroundScheduler\` 和现有 \`BackgroundTaskCoordinator\` 作为统一入口。

| 功能 | 提议接入方式 | 依赖 |
| --- | --- | --- |
| 素材导入收纳、源探测 | 注册真实执行器 | 无 |
| 缩略图 | 注册真实执行器，保留 D1 采样规则 | 源探测或已有有效源 |
| 波形 | 改为注入工作台调度器；未注入时保留独立实例供单独测试 | 源探测或已有有效源 |
| 代理 | 注册真实执行器 | 源探测 |
| 智能预渲染 | 每个脏区段登记任务 | 对应源；若选择使用代理，则等待该代理或明确改用原件 |
| 字幕交付 | 登记为用户发起的任务 | 已提交的字幕和所需字体 |
| 导出 | 保留 D7 \`RenderQueueManager\` 为导出的唯一执行者；任务中心镜像其状态，并把暂停、恢复、取消、重试转发给它 | 导出快照所需资源 |
| 归档 | 登记为用户发起的任务，转发进度和取消 | 已提交快照 |
| ASR、翻译、AI 分轨、抠像等 | 只显示不可用及原因，不创建虚假任务 | 需要模型或执行器，本稿不接入 |

效果叠加顺序采用以下**提议顺序**，作为调度依赖的依据；编码前须与现有合成器核对。若现有合成顺序不同，以现有合成顺序为准并提交审核，不在本规划中改变画面效果：

1. 源媒体解码与片段裁剪、变速。
2. 片段基础变换、裁切、蒙版。
3. 片段调色与片段效果，按片段内 \`effectIds\` 顺序。
4. 轨道叠加与转场。
5. 序列 LUT。
6. 字幕叠加预览。字幕烧录目前 \`captionBurnExecutionWired = false\`（\`WS:1753\`），导出仍标明不支持烧录。

音频单独一条链：源音频 → 片段增益与关键帧 → 轨道混音 → 与视频一起导出。D5 中尚未接入节目声音导出的混音功能，继续标明未接入。

### 4.3 优先级与互斥

- **谁先运行**：依赖未完成的任务不能运行。可运行任务中，前台编辑和播放优先。用户主动发起的导出优先于后台派生任务：提议给用户发起的导出单独的调度提升，因为当前导出类型权重为 40，且默认优先级虽在第一层，仍会与其他任务竞争。其余按现有顺序：源探测 → 播放头附近预渲染 → 缩略图和波形 → 代理 → 其他后台任务。同级先做离播放头近的，再按入队顺序。
- 归档是用户主动操作，提议提升到与用户导出相近的层级，但不同时运行两个归档写入。
- 等待过久的低优先级任务逐步提升，避免一直得不到执行；提升规则在定向测试中固定。
- **资源互斥**：沿用默认资源池，CPU 编解码 2、导出期间 1、GPU/神经网络 1、磁盘 IO 2、导出独占 1。缩略图和波形同时受 D1 限制器约束；统一调度时只获取一次许可，避免双重占用或死锁。
- **写入互斥**：同一缓存键只允许一个写入者；相同指纹的活动任务合并。同一工程的草稿保存串行。归档读取固定快照，期间允许用户继续编辑，但归档内容不随之改变。
- 导出运行时暂停低优先级后台任务。播放时降低后台并发。
- 不同片段、无依赖且资源足够的缩略图和波形可以并行。

### 4.4 修改后是否重跑

| 变更 | 需要失效的任务 | 不需要重跑 |
| --- | --- | --- |
| 替换或重连源媒体 | 该素材的探测、缩略图、波形、代理、相关预渲染；导出和字幕交付按实际依赖标过期 | 其他素材 |
| 裁剪、移动、分割、变速 | 受影响区段的预渲染；按片段区间取样的缩略图；导出标过期 | 按源文件生成的原始波形和代理 |
| 修改前序画面效果（变换、蒙版、调色、LUT） | 从该效果起的后续画面缓存和预渲染 | 源缩略图（若为原始帧）、波形、源代理 |
| 修改后序效果 | 只重跑该效果及其后序 | 该效果之前的缓存 |
| 音频增益、混音 | 含音频的预渲染和导出 | 原始波形数据，界面绘制时反映增益 |
| 片段静音 | 含音频的预渲染和导出过期。片段静音只跳过声音，不跳过画面 | 画面预渲染、画面缓存、原始波形数据 |
| 音频轨的静音和独奏 | 含音频的预渲染和导出过期 | 画面预渲染、画面缓存、原始波形数据 |
| 视频轨的静音和独奏 | 画面预渲染和相关画面缓存过期；含音频的预渲染和导出也过期。节目声音里的独奏可以跨轨影响可听音频。画面可见性只在视频轨内生效：`visibleVideoTrackIds` 在视频轨 muted 时隐藏该轨，任一视频轨 solo 时只显示 solo 的视频轨 | 原始波形数据不重跑；高分代理不过期，因为它只转码源媒体 |
| 字幕轨的静音和独奏 | 字幕叠加预览过期；含音频的预渲染和导出也过期。字幕是否画出由 `isCaptionTrackVisible` 决定。字幕轨独奏只在字幕轨内生效，不连带隐藏视频轨或音频轨 | 原始波形数据不重跑；高分代理不过期 |
| 字幕文本或样式 | 字幕交付、字幕叠加预览；若将来支持烧录，再影响导出 | 当前不烧录字幕时的视频预渲染、波形、代理 |
| 播放头、选择、缩放 | 无 | 全部 |

- 面板预览期间只更新实时预览，不排队大量后台任务。应用后按最终净变化统一失效一次；取消后不产生新的持久任务。
- 轻量任务自动取消并重新排队；中等成本任务标为过期，由用户一键重跑；导出只标过期，绝不自动重跑。保留现有 \`InvalidationPolicy\` 的这一共识。
- **高分代理最终规则**：视频效果变化时，高分代理不过期。依据是当前代理生成只读取源媒体，视频滤镜只有按档位缩放（`studio_media_cache_io.dart` 的 `scale=trunc(iw/$divisor/2)*2:...`），不应用时间线上的变换、蒙版、调色或 LUT。因此修改前序画面效果只让后续画面缓存和预渲染失效，不让高分代理失效。替换或重连源媒体时，该素材的高分代理仍过期。现有 `invalidation.dart` 在 `ChangeDomain.videoEffect` 时会让 `highResProxy` 过期，编码时按本条改正。
- 每个任务记录开始时的工程 id、任务代次和输入指纹。完成时只把结果写入对应指纹的缓存；若已不是当前内容，不更新当前界面状态。
- 撤销/重做后重新计算指纹，命中缓存则复用。把 \`backgroundContentFingerprint()\` 改为按任务类型计算，包含该任务实际依赖的数据；关键帧要包含具体值，而不只是数量。含音频的预渲染和导出指纹还要包含片段静音、各轨静音和独奏，以及会进入该音频结果的混音参数。画面预渲染和相关画面缓存的指纹还要包含视频轨的静音和独奏。字幕叠加预览的指纹还要包含字幕轨的静音和独奏。不把片段静音算进画面失效。不要把混音页 \`data['mixer']\` 的推子、声像、均衡、压缩、门限写成已经进入节目声音导出。时间线离线混音仍是未进入节目预览与导出。\`toggleMuteSelected\` 和轨道静音独奏目前不调用 \`notifyProjectChanged\`，编码时要让这些变更触发上述失效。
- 上游任务失败或取消时，下游显示阻塞原因，不自动伪造成功。上游重跑产生新任务时，下游依赖改指向新任务。

### 4.5 界面

- 复用现有任务中心和管线面板，不新增弹窗。移动端从同一任务栏进入，触控目标不小于 48 dp。
- 显示真实进度；无法得知百分比时显示不确定进度。显示等待原因：等待依赖、等待资源、播放中暂停、磁盘不足、执行器不可用。
- 支持单个任务取消、失败重试、过期重跑、暂停全部和恢复全部。导出任务的操作转发到 D7 队列。
- 默认列表只显示真实任务。演示作业仅在明确的演示模式中出现，并标注「示例」。
- 切换工程时取消或隔离旧工程任务，旧任务结果不得写入新工程。

### 4.6 文件边界

- \`packages/studio_media_cache/lib/src/scheduler/\`：\`background_scheduler.dart\`、\`task_coordinator.dart\`、\`project_invalidation_bridge.dart\`、\`invalidation.dart\`，限依赖重连、优先级和失效修正。
- \`packages/studio_media_cache/lib/studio_media_cache_io.dart\`、\`packages/studio_media_cache/lib/studio_media_cache.dart\`：波形和缩略图接入共享调度器。
- \`UI/workbench_session.dart\`、\`UI/professional_workbench_controller.dart\`：统一提交后通知、指纹、注册执行器、预渲染接入。
- \`UI/media_bin_panel.dart\`：代理任务登记。
- \`UI/background_task_center_panel.dart\`、\`UI/background_task_pipeline_panel.dart\`、\`UI/export_rail_taskbar.dart\`、\`UI/proxy_prerender_workbench_bar.dart\`：任务显示与管理。
- \`UI/streaming_archive_panel.dart\`、\`apps/studio_demo/lib/main.dart\`：归档任务登记和原生执行器注入。
- Web 端未提供的执行器继续显示不可用。

## 五、实施顺序

审核 4/4 通过后按以下顺序串行修改重叠文件：

1. **组 A 补缺·第一步**：撤销快照补全、统一事务、移动面板自动会话。
2. **组 A 补缺·第二步**：资源收纳、相对路径、保存与归档。
3. **组 A 补缺·第三步**：统一后台任务和失效。
4. **组 A 补缺·第四步**：Agent 只读查询，\`timeline.track.setVisualMuteSolo\` 按第 2.1 节的执行条件接线，以及满足前置条件后的粘贴和嵌套写回。追加音频保持不接线。

每一步先写定向测试并确认失败，再编码，再运行该步定向测试。\`WS\`、\`professional_workbench_controller.dart\`、\`studio_desktop_shell_app.dart\` 被多步修改，不并行。若开始编码时分支已超过 \`c52d1831\`，先复核相关差异。

## 六、定向测试（审核通过并编码后执行）

以下均为计划中的测试，本次未编写、未运行。

| 编号 | 测试 | 通过标准 |
| --- | --- | --- |
| T1 | 时间线写入逐项撤销/重做：片段、轨道、标记、关键帧、D5 音频、D6 字幕、字幕旁路、字体、入出点、媒体导入与重连 | 每项撤销后等于操作前，重做后等于操作后；比较完整持久化内容 |
| T2 | 移动面板：打开后执行 5 种修改并应用；另一轮执行后取消 | 应用只增加 1 步，撤销回到打开前；取消完全恢复，原重做栈保留 |
| T3 | 移动面板各种离开方式：关闭、切换分类、系统返回、导出、设置、切换工程 | 无修改直接离开；有修改时页内选择；不留下不可见的活动会话 |
| T4 | 空操作与失败事务；面板内外的全部片段分割 | 不增加历史、不清空重做；入出点完整恢复；不改写旧历史 |
| T5 | 嵌套两层：局部撤销、写回、放弃 | 局部撤销正确；写回为一步；放弃不改父序列 |
| T6 | 恢复自动保存记录后撤销/重做 | 恢复前内容可找回 |
| T7 | 演示与诊断操作 | 不写工程数据，不增加撤销历史 |
| T8 | 默认工作台撤销性能：20 / 200 / 1000 片段，500 关键帧，内嵌 LUT；预热 5 次、采样 50 次 | 分别记录编辑、undo、redo、50 步面板 Apply、Cancel 的 p50/p95/max，以及快照数量和内存。目标沿用 undo/redo ≤ 50 ms、Apply ≤ 80 ms、工作台 Cancel ≤ 10 ms。SDK B-4 单独复测并分列计时，不改官方基准口径 |
| T9 | Agent 只读查询、豁免项、关闭项，以及视频/字幕轨静音独奏 | 查询不改数据；仍豁免的 3 项和关闭项返回明确原因。视频轨、字幕轨静音或独奏成功写入，并且只记一步撤销。音频轨在调用 \`setTrackMuteSolo\` 前拒绝 \`VISUAL_TRACK_REQUIRED\`，锁定轨拒绝 \`FIELD_LOCKED\`，\`muted\` 和 \`solo\` 都缺省或无法判断目标状态时拒绝。上述拒绝都不改变工程 |
| T10 | 粘贴：复制、审批、粘贴、撤销；空剪贴板、切换工程、剪贴板变化、跨类型轨道 | 成功时媒体绑定正确且只一步；失败时工程不变 |
| T11 | 嵌套写回：已进入、未进入、版本变化、审批前工作副本变化、三种时长策略 | 只使用真实进入路径；成功一步；失败不改文档和栈 |
| T12 | 追加音频 | 仍返回未接入，不生成载荷 |
| T13 | 相对路径往返：导入外部素材 → 保存 → 把工程目录移到另一路径 → 加载 | 保存内容无绝对路径；素材全部在线；片段与素材对应关系不变 |
| T14 | 旧绝对路径、缺失素材、路径穿越、符号链接、同长度不同内容的复制目标 | 可迁移的迁移；其余标离线或拒绝；不覆盖错误文件 |
| T15 | Web 保存与重新加载，存储配额不足 | 保存相对路径；字节存在可恢复，不存在标离线 |
| T16 | 面板预览中自动保存、应用切到后台、取消、应用 | 磁盘上只有已提交状态；面板前未保存的已提交修改不丢失 |
| T17 | 保存失败、存储不可用、连续通知、切换草稿 | 不误报已保存；草稿之间不串数据；恢复记录只来自成功写入。原生端：应用重启后可读该草稿最近 20 条。Web 端：刷新或重新打开后，从 IndexedDB 可读该草稿最近 20 条；清理站点数据后提示恢复记录不可用。两端结果分开断言，不写成同一结果。Web 写入失败或切换草稿时，按第 9 条和第 11 条断言仍留在当前草稿且不显示已保存 |
| T18 | 归档：重复素材、嵌套 \`source.uri\`、字幕、字体、外部素材、缺失素材、取消、打包中源文件变化 | 解包后路径和哈希一致；失败或取消不发布成品；当前时间线不变 |
| T19 | 保存与归档性能：沿用 P4 的 200 片段负载，另加 20 个草稿；归档用 32 MiB 定向样本 | 记录快照、编码、写盘、事件循环停顿、归档耗时和峰值内存。200 片段保存 P95 目标 ≤ 16 ms；自动保存去抖符合 1 秒 / 10 秒。≥ 1 GiB 归档测试留到后续，不在当前运行 |
| T20 | 后台依赖与优先级 | 下游不早于上游；用户导出优先；同级顺序确定 |
| T21 | 后台互斥与去重 | 并发不超过资源上限；同一缓存键无并发写；重复请求合并 |
| T22 | 失效与重跑 | 按 4.4 表逐项验证；撤销后复用缓存；过期任务结果不覆盖当前状态；导出不自动重跑 |
| T23 | 任务中心 Widget 测试，桌面与紧凑宽度 | 显示真实进度和等待原因；取消、重试、暂停可用；不可用功能标明原因 |

## 七、全量测试

**暂停。** 组 A 第 5 项全量测试，以及组 B 第 4 项六端全量可视化交互测试，继续等到功能与 UI 收口后再启动。本稿不安排现在编写或运行这些测试，也不将其记为完成。

## 八、不在本稿范围

- \`timeline.audio.appendAsset\` 的实际接线；在缺少真实 blob 和版权数据时补造载荷。
- 跨工程粘贴、读取系统剪贴板、复合片段和字幕片段的粘贴扩展。
- 开放已关闭的 \`timeline.caption.explicitSourceCrop\`，以及仍保持拒绝的 3 项豁免：\`timeline.asset.appendVideo\`、\`timeline.asset.attachPreviewProxies\`、\`timeline.asset.discardPreviewProxies\`。\`timeline.track.setVisualMuteSolo\` 按第 2.1 节接到现有 \`setTrackMuteSolo\`，不在本条排除范围内。
- ASR、翻译、AI 模型下载与接入；字幕烧录；硬件编解码。
- 预览与导出完全一致（PEC）、HDR 实屏。
- 关闭工程后持久化完整撤销历史；把默认工作台迁移到 SDK/SQLite。
- 云同步、云渲染、剪映专有草稿格式的直接读写。
- 修改自定义快捷键、合入 \`main\`。本稿不提交、不推送。

## 九、仍未解决的事项

1. 追加音频的 Agent 路由仍不可用，直到受控导入保存真实 blob 和版权数据。
2. 粘贴和嵌套写回只有在本稿获批且前置改动完成后才能接线。
3. 默认工作台撤销、当前版本保存和归档都没有本次实测数据；SDK 路径的 B-4 Cancel 历史结果仍未达标。
4. Web 媒体持久化依赖浏览器存储，可能被清理；移动端和各桌面系统的真实沙盒行为需要真机验证。
5. 效果叠加顺序是提议，需在编码审核中与现有合成器确认。

## 诚实边界

对齐剪映/CapCut 的交互方式，只指移动面板底部的取消与应用、一次操作整体撤销、导入素材收纳进草稿、导出与后台处理显示进度等已有或本稿提议的行为。未实现的功能保持标明未实现。本次仅在云端 Linux 阅读源码，不宣称任何平台真机验收通过。
