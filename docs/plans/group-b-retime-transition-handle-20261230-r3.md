# 组 B 规划：Retime / 转场源余量不足默认拒绝（除非用户显式移除转场）（R3）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R3，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **相对 R2 的修订摘要**（R2 为远端 `4920260d1bb7d306d8003afde2fc9b769bd1cbfd`；音频与美术设计已同意 R2，字幕导出与跨端共同指出 2 处必须修改及若干细节校准，本 R3 全部闭合）：
  1. **统一显式移除并应用的提交路径经适配器 `_publish` → `commitProfessional`（闭合字幕导出 #1、跨端 #1、音频非阻塞提醒）**：恒定速率与变速曲线两类显式「移除冲突转场并应用」统一经 `professional_nle_adapter.dart` 既有 `_publish`（新增可选 `List<WorkbenchClip>? clips` 透传参数，内部仍为唯一 1 处 `commitProfessional` 调用，完全复用 `u3` 守卫第 75 行白名单 `'professional_nle_adapter.dart|_publish': 1`，无需改 `u3` 测试文件、零新增违规），同步完整保留 `commitProfessional`（`workbench_session.dart:732-777`）的 1 步 `_pushUndo()`、`preRenderSegments` 同步、面板会话内不发提交通知、`_editVersion++`、`editMessage`、`_notifyDomainsForCommitDiff` 与 `notifyListeners()`；统一 §2.4 #3、§2.5、§2.7 #2 表述。
  2. **校准 `removeTransitionsById` 签名与实际 `applyEdit` 契约（闭合跨端 #2 与字幕导出非阻塞建议）**：删除不存在的 `EditRequest`/`expectedVersion` 描述，改为匹配 `DOC/edit_algebra.dart:2391-2396` 实际签名：`removeTransitionsById(ProjectDocument document, Set<String> transitionIds, {required VersionAllocator nextVersion, required IdAllocator newId})`，逐个转场基于上一步返回的最新 `ProjectDocument` 调用 `applyEdit(current, op, nextVersion: nextVersion, newId: newId)`，由 `nextVersion`/`newId` 回调连续推进版本与清理 `requiredFeatures`。
  3. **细节校准**：统一文档层新增文件名为 `DOC/transition_conflicts.dart`（由 `edit_algebra.dart` / `studio_document.dart` 导出）；校准「10 种转场（9 种视频转场 + 音频 `audioEqualPower`）」表述；注明 T1「合法状态返回空」仅针对 9 种视频转场；明确 `_runSpeedCurveEdit` 冲突分类仅作用于 `applyInspectorSpeedCurve`（不影响 `removeInspectorSpeedCurve`），且任何未生成新待确认请求的拒绝均清除旧待确认请求；T2 明确音频 `1.5x` 提示含 `OFF_SAMPLE_GRID`；T5 上游/他轨用例注明采用帧对齐速率（如 `2.0x`/`0.5x`）；§2.8 明确迁移叠化 3 处调用（`2637`/`2645`/`2652`）至 `_dissolveRefusalText`。
- **相对 R1 的修订摘要**（R1 为远端 `5189a76dbe68bd0942ce17ad459df081fb0d923f`；四方全部指出具体缺口，本 R2 逐项闭合）：
  1. **直接扫描深拷贝后的候选原始 JSON 并覆盖全部 10 种转场（含音频 `audioEqualPower`）（闭合美术设计 #2a、跨端 #1、字幕导出 #1/#3、音频 #3）**：文档层新增 `findTransitionConflictsInJson(Map<String, Object?> projectJson)`（`findTransitionConflicts(ProjectDocument)` 作为其薄封装），直接对深拷贝后的候选原始 JSON 逐项独立扫描全部 **10** 种转场（`transitions[]` 中的 `dissolve` 与 `audioEqualPower`，以及 `effects[]` 中的 8 种视频转场），不依赖 `ProjectDocument.fromJson` 构造成功，也不被 `issues.first` 的其他错误（如 `KEYFRAME_OUT_OF_RANGE`、`OFF_FRAME_GRID`、`OFF_SAMPLE_GRID`）掩盖，一次收集全部冲突转场 id、原因与 `removable` 标志（`audioEqualPower` 因 `local_admission.dart:442-445` 不可经既有 remove 合同删除，标记 `removable: false`）。
  2. **彻底拆开非转场错误（`OFF_FRAME_GRID` / `OFF_SAMPLE_GRID` / `KEYFRAME_OUT_OF_RANGE` 等）与可移除转场冲突，并在展示按钮前预检移除后合法性（闭合美术设计 #2b、跨端 #1/#3、字幕导出 #2/#3、音频 #1/#2/#3）**：含任意转场（含 `audioEqualPower`）的工程在拉伸预检中，若出现转场冲突或 `fromJson`/`requireLocalEditingWritable` 抛出任何 `StudioException`（含 `OFF_FRAME_GRID`、`OFF_SAMPLE_GRID`、`KEYFRAME_OUT_OF_RANGE` 等），一律默认整组拒绝（零写入、零撤销）。**仅当** `conflicts.isNotEmpty`、全部冲突项 `removable == true`、且对深拷贝文档模拟「`removeTransitionsById` + 拉伸」后能通过 `ProjectDocument.fromJson` + `findTransitionConflictsInJson == empty` + `requireLocalEditingWritable` 时，才记录待确认请求并展示「移除冲突转场并变速」按钮；对 `1.5x` 离帧/离采样网格、`audioEqualPower`、轨道锁定等移除转场也无法合法提交的情形，只诚实报错、不展示误导性按钮。显式确认路径同样在提交前强制经 `ProjectDocument.fromJson` + 冲突扫描 + `requireLocalEditingWritable` 兜底，任一步抛 `StudioException` 则整体失败、零写入、零撤销。
  3. **变速曲线先校验点列合法性再判转场冲突（闭合跨端 #2）**：`applyInspectorSpeedCurve` 捕获 `UNSUPPORTED_EDIT_TECHNIQUE` 时先单独以 `SpeedCurveMap.fromPoints(...)` 校验点列合法性；点列本身不合法直接保持既有报错且不生成待确认请求；仅当点列合法且目标片段参与可移除转场（且移除后可合法提交）时才给出转场冲突专用文案与显式按钮。
  4. **无转场工程快路径零 `debugProfessionalJsonRoundTrips` 增量（闭合美术设计 #1、跨端 #4、字幕导出非阻塞建议）**：`rateStretchSelected` 在 `workbench_session.dart` 内先只读检查 `_professional['nleDocument']`（不走 `session.professionalData`、不走 `professional.nleDocument`），若为空或不含 10 种转场，直接走原路径，`debugProfessionalJsonRoundTrips` 增量为 0；仅在确实含转场时才深拷贝构造候选 JSON 并预检。
  5. **细节与测试校准**：§2.8 为叠化新增独立 `_dissolveRefusalText`（保留 `_irisWipeRefusalText` 原默认文案，仅补 `'TRANSITION_HANDLE_MISSING'`）；多转场依次移除由 `nextVersion`/`newId` 连续推进并捕获 `FIELD_LOCKED`；显式提交复用适配器既有写入路径（避免触发 `u3` 守卫新增未登记写点）；恒定速率与变速曲线待确认请求共用单一槽位互相覆盖；校准 §1.1/§1.3 与 T1/T2/T3/T5/T8。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `46a691195259d431f74f50d819f054e7ca31ecd3`（`docs(plans): update HANDOFF after Group A background tasks hardening`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按 `46a69119` 核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`，`AGENT` = `packages/studio_agent/lib`。
- **需求来源**：
  - `docs/studio/closed-items-assignment-20261210.md:38`（美术设计分配项）：「Retime 之后若转场所需源柄不够，默认整组拒绝；只有用户显式选择移除该转场才继续。」
  - `docs/studio/spec/s3.md:39`：`Retime{clipId,timeMap,lengthPolicy:ripple|fit,transitionPolicy}`；「资源不足默认 reject」。`s3.md:30` 普通 trim 的 `transitionPolicy:reject|remove`。`s3.md:46`：`TRANSITION_HANDLE_SHORT` 等「命令无写」。
  - `docs/studio/spec/s4.md:7`：「源 in=0 处头 handle 不足默认拒绝。freeze 必须用户确认并写入 Transition policy。」
  - `docs/adr/0024-video-dissolve-handles-cpu-consumer.md:14`、`docs/implementation/REVIEW.md:852`：「带转场时 Split/Trim/Move/Roll/Slide 显式要求先移除转场……不偷偷改窗口」「不静默丢 transition」。
  - I-005 剩余验收项「Retime/转场」：`docs/adr/0371-s10-i005-nle-edit-algebra-ops.md:30`、`docs/implementation/task-status.json:729`。
  - 前序切片把它列为不混入项：`docs/plans/group-b-keyframe-rows-registered-fields-20261229-r2.md:151,174`「Retime/转场源余量冲突」。
  - 能力编号：P-011「Speed Ramp 与音频」（`docs/plans/capability-planning-index-20261228-r3.md:48`，归 D3-r2）；P-005 Ripple/Roll/Slip/Slide（同文件 `:42`，归 D2-r2）。本切片不改这两项的能力口径，只处理 Retime 与转场的冲突。

---

## 一、现状核查（对照 `46a69119`）

### 1.1 转场的存储与源余量校验（10 种全部列出，含音频 `audioEqualPower`）

| 转场 | 存储位置 | 设置时的速率/曲线前置拒绝 | 设置时的源余量拒绝 | 文档校验是否复查源余量 |
| --- | --- | --- | --- | --- |
| 交叉叠化 dissolve | `transitions[]`（`kind:'dissolve'`，`missingHandlePolicy:'reject'`，`DOC/edit_algebra.dart:1632-1648`） | 非 linear、`rate != 1` 或挂 speedCurve → `TRANSITION_PROFILE_UNSUPPORTED`（`edit_algebra.dart:1605-1615`） | `ProjectDocument.fromJson` 语义校验：`available < need * rate` → `TRANSITION_HANDLE_MISSING`（`DOC/project_semantics.dart:338-363`） | 是（每次 `fromJson`，`DOC/studio_document.dart:191-194`） |
| 亮度擦除 lumaWipe | 序列拥有的 `effects[]` | `rate != 1` 或 speedCurve → `UNSUPPORTED_EDIT_TECHNIQUE`（`DOC/luma_wipe.dart:332-334`） | `lumaHandlesAvailable` 为假 → `HANDLE_UNAVAILABLE`（`luma_wipe.dart:355-356`） | 否。`reportLumaWipeSemantics` 只查参数、引用、相邻与区间（`luma_wipe.dart:362-405`） |
| 音频等功率交叉淡化 `audioEqualPower` | `transitions[]`（`kind:'audioEqualPower'`，`schemas/project.schema.json:1833-1837`，音频轨） | `project_semantics.dart:322-325` 限定音频轨；本地准入 `local_admission.dart:442-445` 仅放行 `dissolve`，直接抛 `TRANSITION_PROFILE_UNSUPPORTED` | `project_semantics.dart:338-363` → `TRANSITION_HANDLE_MISSING` | 是（`fromJson`）；但既有 `RemoveDissolve` 因先检 `before` 准入无法移除它 |
| 推镜 push | 序列 `effects[]` | `push_transition.dart:187-201` | `push_transition.dart:203-204`（含源余量校验） | 否。`requirePushTransitionProfile`（`push_transition.dart:95-180`）本身只检参数/区间，源余量由 `push_transition.dart:203-204` 在设转场时校验 |
| 滑入覆盖 slide | 序列 `effects[]` | `slide_transition.dart:173-183` | `slide_transition.dart:186-187` | 否 |
| 硬边擦除 wipe | 序列 `effects[]` | `wipe_transition.dart:177-187` | `wipe_transition.dart:190-191` | 否 |
| 纯色过渡 dipToColor | 序列 `effects[]` | `dip_to_color_transition.dart:240-250` | `dip_to_color_transition.dart:253-254` | 否 |
| 圆形虹膜 irisWipe | 序列 `effects[]` | `iris_wipe_transition.dart:255-265` | `iris_wipe_transition.dart:268-269` | 否 |
| 时钟擦除 clockWipe | 序列 `effects[]` | `clock_wipe_transition.dart:264-274` | `clock_wipe_transition.dart:277-278` | 否 |
| 缩放 zoom | 序列 `effects[]` | `zoom_transition.dart:356-366` | `zoom_transition.dart:369-370` | 否 |

- 源余量公式统一为 `lumaHandlesAvailable`（`DOC/luma_wipe.dart:129-158`）：左片段需要出点之后 `after × rate` 的尾部余量，右片段需要入点之前 `before` 对应的头部余量；源不是 asset 或 `timeMap` 非 linear 时视为不可用。
- 结论：**所有 9 种转场都只允许挂在 linear、`rate == 1`、且没有 speedCurve 的左右片段上**。因此任何把参与转场的片段改成非 1 倍速率或挂上变速曲线的 Retime，结果都不可能保留该转场。
- 本地编辑准入 `requireLocalEditingWritable` 会调用 `requireDissolveProfile` 及 8 个序列转场 profile（`DOC/local_admission.dart:85,148-155`），`applyEdit` 在非复合批次开始前也先准入 `before`（`edit_algebra.dart:2397-2399`）。

### 1.2 变速曲线（fit 型 Retime）遇到转场：已默认拒绝，但没有「显式移除转场后继续」

- `SetSpeedCurve` 保持片段时间线时长不变，改写 `timeMap.rate` 为平均速率并改写 `sourceRange.duration`（`edit_algebra.dart:1443-1450`）。
- 若该片段是 `transitions[]` 中任一转场的左或右片段，抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`edit_algebra.dart:1377-1382`）；若是 lumaWipe、push、slide、wipe、dipToColor、irisWipe、clockWipe、zoom 任一序列转场的左或右片段，同样抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`edit_algebra.dart:1383-1400`）。9 种都覆盖，文档不变。
- 适配器 `_runSpeedCurveEdit` 捕获后只写状态「变速曲线点列不合法，或与叠化 / 亮度擦除 / 推镜转场冲突：UNSUPPORTED_EDIT_TECHNIQUE；工程未改动」（`UI/professional_nle_adapter.dart:1616-1617,1664-1668`），不发布、不入撤销。文案只点名 3 种转场，且把「点列不合法」与「转场冲突」混在一起。
- 检查器 `InspectorSpeedCurveEditor` 的「应用」、预设写入都走 `applyInspectorSpeedCurve`（`UI/inspector_speed_curve_editor.dart:228,276`）。拒绝后**没有任何**「移除冲突转场并应用」入口。

### 1.3 恒定速率拉伸（ripple 型 Retime）遇到转场：没有拒绝，会写入并弄坏文档（实测）

- 唯一的恒定速率入口是时间线工具栏的 `0.5x / 1.0x / 1.5x / 2.0x` 按钮（`UI/pro_timeline_editor.dart:310-314`），调用 `DesktopWorkbenchSession.rateStretchSelected(rate)`（`UI/workbench_session.dart:4111-4137`）。
- 该方法只检查锁定轨（`4112-4115`，且只写提示、不返回）和速率白名单（`4116`），然后直接 `_pushUndo()`（`4120`），把每个选中片段改为 `rate`、时长改为 `duration × oldRate / rate`，并把同轨其后的片段整体平移（`4121-4135`）。**完全不看转场。**
- `nleDocument` getter 用会话片段覆盖已存文档的 `timelineRange`、`sourceRange`、`timeMap`（`UI/professional_nle_adapter.dart:326-341`），但已存的 `transitions[]` 与序列转场 `effects[]` 原样保留，`cut` 不随之更新。
- 在 `/workspace/gb2-audit`（`46a69119` 的 `git archive` 副本，未触碰 `/tmp/agent-repo`）用三段各 1 秒、30fps 的夹具实测：
  1. `clip-0`→`clip-1` 叠化（前后各 6 帧）后，选中左片段 `clip-0` 点 `2.0x`：会话片段已改、`undoDepth` 由 2 增至 3，随后读取 `nleDocument` 抛 **`TRANSITION_NOT_ADJACENT at /transitions`**；点 `0.5x` 同样抛 `TRANSITION_NOT_ADJACENT`；点 `1.5x` 抛 **`OFF_FRAME_GRID at /sequences/0/tracks/items`**。撤销后文档恢复可读。
  2. 同一叠化，选中右片段 `clip-1` 点 `2.0x`，或选中 `clip-2` 点 `0.5x`：`nleDocument` 可读，但 `requireLocalEditingWritable` 抛 **`TRANSITION_PROFILE_UNSUPPORTED`**（右片段 `rate != 1`）。此后任何经 `applyEdit` 的编辑都会在 `edit_algebra.dart:2397-2399` 被同一错误拒绝。
  3. `clip-0`→`clip-1` 推镜后，选中 `clip-0` 点 `2.0x`：`nleDocument` 可读，准入抛 **`UNSUPPORTED_EDIT_TECHNIQUE`**。
  4. 在检查器「动效」页渲染上述第 1 种状态：`InspectorSpeedCurveEditor`、`InspectorPushTransitionControls`、`InspectorSlideTransitionControls`、`InspectorWipeTransitionControls`、`InspectorDipToColorTransitionControls`、`InspectorIrisWipeTransitionControls`、`InspectorRemainingTransitionsControls` 等在构建时抛出 `StudioException TRANSITION_NOT_ADJACENT`，一次渲染记录到 76 个异常。
- 结论：恒定速率拉伸在片段参与转场、或拉伸引起的平移使下游转场切点错位时，**不是默认拒绝**，而是写入一步撤销并产生不可读或不可准入的工程；界面随后报错。这是本切片要修的主要缺口。

### 1.4 添加或修改转场时源余量不足：文档层已拒绝，界面文案有一处不诚实

- 9 种转场的设置入口：检查器 push/slide/wipe（`UI/inspector_file_lut_push_controls.dart:493,701,910`）、dipToColor（`UI/inspector_dip_to_color_controls.dart:129`）、irisWipe（`UI/inspector_iris_wipe_controls.dart:102`）、dissolve/lumaWipe/clockWipe/zoom（`UI/inspector_remaining_transitions_controls.dart:98,192,268,345`），以及转场预设缩略图网格（固定前后各 6 帧，`UI/preset_thumbnail_preview_grid.dart:710-778`）。都经 `_runInspectorEdit`（`professional_nle_adapter.dart:2068-2095`），异常时不发布，返回「……；工程未改动」（`2195-2199`）。未发现静默夹取、静默缩短或吞掉错误。
- 实测：左片段尾部余量为 0 时，推镜返回 `HANDLE_UNAVAILABLE`「源素材余量不足，无法覆盖所选转场时长」；叠化返回 **`TRANSITION_HANDLE_MISSING`**，而叠化复用 `_irisWipeRefusalText`（`professional_nle_adapter.dart:2637`），该表没有 `TRANSITION_HANDLE_MISSING` 分支，落到默认「圆形虹膜擦除转场被拒绝」（`1830-1839`）。拒绝本身正确（零写入、零撤销），只是文案错误。
- 对已经恒定变速（`rate != 1`）的片段添加转场：叠化返回 `TRANSITION_PROFILE_UNSUPPORTED`，推镜返回 `UNSUPPORTED_EDIT_TECHNIQUE`，均零写入（实测）。

### 1.5 Agent 路由

- `timeline.effect.setSpeedCurve` 直接编译为 `SetSpeedCurve`（`AGENT/timeline_a3_capabilities.dart:869-904`），由文档层按 1.2 拒绝，已有测试覆盖带叠化片段返回 `UNSUPPORTED_EDIT_TECHNIQUE`（`packages/studio_editor_ui/test/agent_speed_curve_set_routing_ag17_20261226_test.dart:738-753`）。
- Agent 没有恒定速率拉伸能力；9 种转场的 set/remove 能力遇到余量不足时由文档层返回错误码并在审批卡显示（`docs/plans/2026-12-25-slice-ag9-agent-timeline-routing.md:165,259`）。
- 边界：Agent 调用一律保持默认拒绝，不提供自动移除转场；本切片不改 `AGENT/`。

### 1.6 既有测试

- 文档层：`packages/studio_document/test/dissolve_test.dart`、`luma_wipe_test.dart`、`preview_export_consistency/{speed_curve,slide_transition,wipe_transition,dip_to_color_transition,iris_wipe_transition,clock_wipe_transition,zoom_transition}_admit_edit_*.dart`、`admitted_keyframe_transition_edit_coverage_test.dart`。
- 界面层：`packages/studio_editor_ui/test/workbench/inspector_speed_curve_editor_20261217_test.dart`、`dissolve_ui_test.dart`、`luma_wipe_ui_test.dart`、各 inspector 转场控件测试、`agent_speed_curve_set_routing_ag17_20261226_test.dart`。
- `rateStretchSelected` 的既有测试（如 `test/preview_export_consistency/task13_product_path_clone_session_test.dart:213-247`）只断言速率写入 `nleDocument`，没有转场场景。

---

## 二、设计方案

### 2.1 文档层（`DOC/edit_algebra.dart` 或独立 Web 安全文件 `DOC/transition_conflicts.dart`，不改既有命令语义）

1. 新增公开只读函数（直接接受原始 JSON，不依赖 `ProjectDocument.fromJson` 构造成功）：
   - `List<TransitionConflict> findTransitionConflictsInJson(Map<String, Object?> projectJson)`
   - `List<TransitionConflict> findTransitionConflicts(ProjectDocument document) => findTransitionConflictsInJson(document.toJson())`
   逐项独立扫描全部 **10** 种转场：`transitions[]` 中的每一项（`dissolve` 与 `audioEqualPower`），以及 `effects[]` 中 `lumaWipe`、`push`、`slide`、`wipe`、`dipToColor`、`irisWipe`、`clockWipe`、`zoom` 的每一项。**逐个转场独立收集，绝不因前一个错误或 `issues.first` 提前中止**。对每一项检查以下冲突原因集合：
   - `notAdjacent`：左片段出点或右片段入点不等于转场 `cut`，或左右片段不在同一轨，或片段缺失；
   - `profile`：左或右片段 `timeMap.kind != 'linear'`、`rate != 1`，或挂有启用的 speedCurve；或 `transitions[]` 中 `kind == 'audioEqualPower'`（本地准入不支持）；
   - `range`：`before`/`after` 为负、同时为 0，或超出左右片段时长；
   - `offGrid`：转场的 `cut`/`before`/`after` 不在序列帧网格上（`TRANSITION_NOT_ON_FRAME` 语义）；
   - `handleShort`：源余量不足（复用各转场既有公式：`available < need * rate` / `lumaHandlesAvailable(...)` 为假）。
   每条 `TransitionConflict` 包含：`kind`、`transitionId`、`leftClipId`、`rightClipId`、`trackId`、`reasons` 以及 **`bool removable`**（9 种视频转场为 `true`，`audioEqualPower` 为 `false`，严禁绕过本地准入直接改 JSON 删除 `audioEqualPower`）。
2. 新增 `ProjectDocument removeTransitionsById(ProjectDocument document, Set<String> transitionIds, {required VersionAllocator nextVersion, required IdAllocator newId})`：按种类调用既有 9 个 Remove 操作（`RemoveDissolve` / `RemoveLumaWipe` / `RemovePushTransition` / `RemoveSlideTransition` / `RemoveWipeTransition` / `RemoveDipToColorTransition` / `RemoveIrisWipeTransition` / `RemoveClockWipeTransition` / `RemoveZoomTransition`），**每次基于上一步返回的最新 `ProjectDocument` 调用 `applyEdit(current, op, nextVersion: nextVersion, newId: newId)`（匹配 `DOC/edit_algebra.dart:2391-2396` 实际签名）**，沿用既有锁定检查（`FIELD_LOCKED`）、`requiredFeatures` 清理与版本推进。遇到 `audioEqualPower` 或任一步 `applyEdit` 失败（含 `FIELD_LOCKED`、`TRANSITION_PROFILE_UNSUPPORTED`）则整体抛出，绝不静默跳过或绕过准入改 JSON。
3. **保持既有合同不变**：`SetSpeedCurve` 对转场参与片段继续抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`edit_algebra.dart:1377-1400`）；9 种转场设置时的 `HANDLE_UNAVAILABLE` / `TRANSITION_HANDLE_MISSING` / `TRANSITION_PROFILE_UNSUPPORTED` 不变；Split/Trim/Move/Roll/Slide 的 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（`edit_algebra.dart:2520-2531`）不变。不新增 `transitionPolicy` 参数，不改 schema。
4. `RemoveSpeedCurve` 不在本切片改变。

### 2.2 恒定速率拉伸默认拒绝（`UI/workbench_session.dart`）

1. `rateStretchSelected(rate)` 在 `_pushUndo()`（`4120`）**之前**完成全部判定：
   - 保留现有锁定轨与速率白名单判断，顺序不变。
   - 若所有目标片段当前 `rate` 已等于请求 `rate`，保持现有行为，不做转场判定。
   - **无转场零拷贝快路径**：在 `workbench_session.dart` 内直接只读检查 `_professional['nleDocument']`（**不读 `session.professionalData`，不读 `professional.nleDocument`**，`debugProfessionalJsonRoundTrips` 增量为 0）。若 `_professional['nleDocument']` 为空，或其 `transitions[]` 为空且 `effects[]` 不含 8 种转场类型，直接走现有逻辑返回，零深拷贝、零 `ProjectDocument` 构造，行为与改动前逐字节一致。
   - **含转场工程预检（深拷贝隔离，不污染 `_professional`）**：若存在任一转场（全部 10 种，含 `audioEqualPower`）：
     1. 先确认当前已存文档可读（若历史文档本身已损坏不可读，保持既有行为不新增崩溃）；
     2. 对已存文档 JSON 做**完整深拷贝**（避免 `nleDocument` getter 浅拷贝原地改写 `assets`/`streams` 污染线上 `_professional`），在内存中按 `4121-4135` 同一算法算出拉伸后的候选会话片段并覆盖生成候选原始 JSON；
     3. **独立全量转场扫描**：先直接对候选原始 JSON 调用 `findTransitionConflictsInJson(candidateJson)`，一次收集全部冲突转场 id 与 `removable` 标志（即使 `fromJson` 会因其他错误提前抛出也绝不漏扫）；
     4. **候选文档完整校验**：再对候选 JSON 执行 `ProjectDocument.fromJson(candidateJson)` 与 `requireLocalEditingWritable`；
     5. 若 `conflicts.isEmpty` 且 `fromJson` + `requireLocalEditingWritable` 全部通过，则按现有逻辑执行提交。
2. **默认整组拒绝与显式移除入口准入（彻底拆开非转场错误）**：只要 `conflicts.isNotEmpty` 或第 4 步抛出任意 `StudioException`（包括视频 `OFF_FRAME_GRID`、音频 `OFF_SAMPLE_GRID`、`KEYFRAME_OUT_OF_RANGE`、`SOURCE_OUT_OF_RANGE`、`TIME_MAP_MISMATCH`、`TRANSITION_PROFILE_UNSUPPORTED` 等），一律**整组拒绝**（不调 `_pushUndo()`、不改 `_clips`、不改 `_professional`、`undoDepth` 不变、不发提交差异通知）：
   - **何时展示「移除冲突转场并变速」按钮（记录待确认请求）**：仅当同时满足 ① `conflicts.isNotEmpty`；② 全部冲突项 `removable == true`（`audioEqualPower` 为 `false`，不展示误导性按钮）；③ **移除后预检通过**——在深拷贝的当前文档上模拟 `removeTransitionsById(doc, conflictIds)` + 应用本次拉伸后，候选最终 JSON 能通过 `ProjectDocument.fromJson`、`findTransitionConflictsInJson == empty` 且 `requireLocalEditingWritable` 无错。满足时记录待确认请求并写 `editMessage`：「变速已拒绝：转场在变速后不再有效（<原因码列表>）；工程未改动。可选择『移除冲突转场并变速』。」
   - **不可通过移除转场解决的拒绝**（例如 `1.5x` 引起的视频 `OFF_FRAME_GRID` / 音频 `OFF_SAMPLE_GRID`、含 `audioEqualPower`、锁定轨 `FIELD_LOCKED`、`KEYFRAME_OUT_OF_RANGE` 等）：**清除/不记录待确认请求，不展示移除按钮**，在 `editMessage` 诚实提示具体原因码与「工程未改动」（如「变速已拒绝：变速后时长不在帧/采样网格上（OFF_FRAME_GRID）；工程未改动。」）。
3. 「整组」含义：多选时只要任一目标导致任一转场冲突或校验失败，全部目标都不变速。

### 2.3 变速曲线默认拒绝与显式入口（`UI/professional_nle_adapter.dart`、`UI/inspector_speed_curve_editor.dart`）

1. `applyInspectorSpeedCurve`（仅限应用变速曲线，不影响 `removeInspectorSpeedCurve` 复用的 `_runSpeedCurveEdit`）保持默认拒绝，且**先校验点列合法性再区分转场冲突**（任何未生成新待确认请求的拒绝均清除旧待确认请求）：
   - 捕获 `UNSUPPORTED_EDIT_TECHNIQUE` 时，先单独调用 `SpeedCurveMap.fromPoints(...)` 校验入参点列是否合法；若点列本身不合法（抛异常），保持既有报错文案，**绝不**误判为转场冲突，**不**记录待确认请求。
   - 仅当点列合法，且目标片段参与至少一个转场时，收集该片段作为左或右片段的全部转场：
     - 若全部为可移除视频转场且预检移除后 `SetSpeedCurve` + `ProjectDocument.fromJson` + `requireLocalEditingWritable` 可通过，则记录待确认请求并提示：「变速曲线已拒绝：该片段参与转场，变速曲线与转场不能共存；工程未改动。可选择『移除冲突转场并应用变速曲线』。」
     - 否则（如锁定轨 `FIELD_LOCKED` 或含不可移除转场）仅诚实拒绝并提示原因码，不展示移除按钮。
   - 零写入、零撤销不变。
2. 待确认请求与恒定速率共用同一会话槽位（互斥覆盖：新的拒绝替换旧的待确认请求，避免两处按钮同时残留过期请求）。
3. Agent 路径不经过此适配器入口，行为不变。

### 2.4 用户显式「移除冲突转场并应用」

1. 新增会话/控制器方法 `applyPendingRetimeRemovingConflictingTransitions()`，只在存在待确认请求时可用。
2. 执行前复核：`_editVersion` 必须等于记录值，且目标片段仍存在、速率未变；否则清除待确认请求并提示「工程已变化，请重新执行变速」，零写入。切换工程、关闭草稿、非撤销 `restoreProjectJson` 时清除待确认请求。
3. 步骤（全程在深拷贝上试算，任何 `StudioException` 均整体失败、零写入、零撤销）：
   - 以当前文档（深拷贝基线）调用 `removeTransitionsById(..., nextVersion: ..., newId: ...)` 移除记录的冲突转场（逐个转场基于上一步返回文档调用 `applyEdit`；若因 `FIELD_LOCKED` / `TRANSITION_PROFILE_UNSUPPORTED` 等抛出 `StudioException`，立即中止并提示原因码，零写入）；
   - 恒定速率：在移除后的文档上按 2.2 的算法应用拉伸，生成最终候选 JSON 与会话片段，并**强制先经 `ProjectDocument.fromJson(finalJson)` 构造校验**（捕获 `OFF_FRAME_GRID`、`OFF_SAMPLE_GRID`、`KEYFRAME_OUT_OF_RANGE` 等任意 `StudioException`）；变速曲线：对移除后的文档执行 `SetSpeedCurve` 并确认返回文档可读；
   - 对最终文档再次调用 `findTransitionConflicts`（须为空）并执行 `requireLocalEditingWritable`；仍有冲突或抛出任意 `StudioException` 则整体失败、零写入、零撤销，诚实提示原因码；
   - 全部校验通过后，**恒定速率与变速曲线统一经适配器 `professional_nle_adapter.dart` 的既有 `_publish` 提交**（为 `_publish` 增补可选 `List<WorkbenchClip>? clips` 参数透传给其内部唯一 1 处 `session.commitProfessional(...)` 调用，完全复用 `u3` 守卫第 75 行白名单 `'professional_nle_adapter.dart|_publish': 1`，零新增未登记写点、无需修改 `u3` 测试文件），完整保留 `commitProfessional`（`workbench_session.dart:732-777`）的单次 `_pushUndo()`、`preRenderSegments` 同步、面板会话内不发提交通知、`_editVersion++`、`editMessage`、`_notifyDomainsForCommitDiff` 与 `notifyListeners()`。
4. 只移除记录的冲突转场；其他仍然有效的转场保留。
5. 界面：
   - 时间线工具栏在有恒定速率待确认请求时显示按钮 `pro-timeline-retime-remove-transitions`，文字「移除冲突转场并变速」，尺寸不小于 48×48dp；
   - 检查器变速曲线区在有曲线待确认请求时显示按钮 `inspector-speed-curve-remove-transitions-apply`，文字「移除冲突转场并应用变速曲线」，尺寸不小于 48×48dp；
   - 两个按钮都不弹窗，点击即执行；执行后清除待确认请求并显示结果，例如「已移除 N 个冲突转场并完成变速（可撤销）」；
   - 不自动移除，不在拒绝时替用户决定。

### 2.5 撤销 / 重做

- 默认拒绝：撤销栈 0 步增加，重做栈不变。
- 显式移除并应用：恰好 1 步撤销。一次 `undo()` 同时恢复变速前的片段速率、时长、位置，以及被移除的全部转场；一次 `redo()` 同时恢复变速结果与转场已移除状态。
- 恒定速率与变速曲线显式移除路径均统一经适配器 `_publish` 调唯一一次 `commitProfessional`（透传可选 `clips`）原子落盘，保证恰好 1 步撤销且不新增 `u3` 守卫白名单外写点。

### 2.6 性能与热路径

- 转场判定只在用户点击变速按钮或应用变速曲线时执行，不进入时间线绘制、播放或预览热路径。
- **无转场工程快路径**：`rateStretchSelected` 直接在 `workbench_session.dart` 只读检查 `_professional['nleDocument']` 中的 `transitions[]` 与 `effects[]`，**不读 `session.professionalData`、不读 `professional.nleDocument`**，`debugProfessionalJsonRoundTrips` 增量严格为 **0**（与改动前一致）。
- **含转场工程预检**：仅在点击变速且工程确实含转场时，对 `_professional['nleDocument']` 做深拷贝试算（绝不原地改写 `_professional`），被拒绝的变速不调用 `commitProfessional`、不触发 `_pushUndo`。

### 2.7 后台任务与失效

- 被拒绝的变速不改文档、不递增 `_editVersion`（`_pushUndo` 在 `5338` 递增），因此不产生新的失效或后台任务。
- 显式移除并应用经 `commitProfessional`，沿用其现有 `_notifyDomainsForCommitDiff`（`workbench_session.dart:766-775`），与一次普通提交相同，不新增失效域。

### 2.8 添加转场时的文案修正（小范围）

- 保留 `_irisWipeRefusalText` 原默认文案（不改坏虹膜/亮度/时钟/缩放的既有提示），仅为其补充 `'TRANSITION_HANDLE_MISSING' => '源素材余量不足，无法覆盖所选转场时长'`；同时为叠化拆出独立 `_dissolveRefusalText`（含 `TRANSITION_HANDLE_MISSING` → 「源素材余量不足，无法覆盖所选转场时长」及叠化专属默认文案），并将 `professional_nle_adapter.dart:2637/2645/2652` 三处叠化调用迁移至此函数。只改文案，不改错误码与拒绝行为。

---

## 三、跨端与 Web 兼容边界

- 新增文档层判定为纯 Dart，放在 `DOC/transition_conflicts.dart`（由 `DOC/edit_algebra.dart` / `DOC/studio_document.dart` 导出），不引入 `dart:io`。
- `workbench_session.dart`（文件头注明 Web 安全，`workbench_session.dart:3`）、`professional_nle_adapter.dart`、`pro_timeline_editor.dart`、`inspector_speed_curve_editor.dart`（`inspector_speed_curve_editor.dart:4`）不得新增 `dart:io`，不得导入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart` barrel。
- 不宣称六端真机验收；以 Linux widget 测试为准。

---

## 四、文件边界

### 计划修改的产品文件
1. `packages/studio_document/lib/transition_conflicts.dart`（新增，并由 `packages/studio_document/lib/edit_algebra.dart` 与 `packages/studio_document/lib/studio_document.dart` 导出）：`findTransitionConflictsInJson`、`findTransitionConflicts`、`removeTransitionsById` 及 `TransitionConflict`。
2. `packages/studio_editor_ui/lib/workbench_session.dart`：`rateStretchSelected` 前置判定、待确认请求、显式移除并变速。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：变速曲线转场冲突专用文案与待确认请求；2.8 文案。
4. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：显式按钮。
5. `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`：显式按钮。

### 新增测试
- `packages/studio_document/test/group_b_retime_transition_handle_20261230_test.dart`
- `packages/studio_editor_ui/test/workbench/group_b_retime_transition_handle_20261230_test.dart`

### 明确不改
- `packages/studio_agent/`（Agent 保持默认拒绝）。
- 9 个转场文件的设置/移除语义、`project_semantics.dart`、`local_admission.dart`、schema。
- I-007 变速嵌套、复合嵌套、`auto-close` 移动模式、`timeline.audio.appendAsset`、Slip/Roll/Slide 字段级 invert、C18/C19 `sourceCaptionCropClosed=true`、Phase 14 演示变速规划器（`professional_workbench_controller.dart:8276-8349`，不写时间线）。
- `rateStretchSelected` 锁定轨只提示不返回的既有问题（`workbench_session.dart:4112-4115`），不在本切片处理。
- `apps/studio_demo/analysis_options.yaml` 本地排除项不推送。

---

## 五、定向测试矩阵 T1–T8

- **T1（文档层原始 JSON 冲突判定覆盖全部 10 种转场）**：用原始候选 JSON 调用 `findTransitionConflictsInJson` 分别覆盖 `dissolve`、`audioEqualPower` 与 8 种 `effects[]` 转场（含 `fromJson` 会直接抛错的错位/源余量不足 JSON 以及多转场同时冲突 JSON）。断言 9 种视频转场合规状态返回空；速率改 2 返回 `profile`；切点错位返回 `notAdjacent`；源余量不足返回 `handleShort`；`audioEqualPower` 返回 `removable == false`；多转场一次返回全部冲突 id。`removeTransitionsById` 依次移除多个视频转场后（版本递增）文档可准入且 `requiredFeatures` 清理；遇到锁定或 `audioEqualPower` 时整体抛出。
- **T2（恒定速率拉伸默认拒绝与非转场错误分流）**：
  - ① 叠化左片段 `2.0x`/`0.5x`、叠化右片段 `2.0x`、推镜左片段 `2.0x`、以及拉伸导致同轨下游转场切点错位：断言整组默认拒绝、`undoDepth` 不变、`_professional` 未被预检浅拷贝污染、`nleDocument` 可读且可准入、`editMessage` 含「工程未改动」，且展示 `pro-timeline-retime-remove-transitions` 按钮。
  - ② 视频 `1.5x`（`OFF_FRAME_GRID`）、含 `audioEqualPower` 音频左片段 `1.5x`（提示含 `OFF_SAMPLE_GRID`）与 `2.0x`（不可移除转场）、右片段末端含关键帧 `2.0x`（`KEYFRAME_OUT_OF_RANGE`）：断言一律默认拒绝、零写入、零撤销、`editMessage` 含对应原因码与「工程未改动」，且**不展示**「移除冲突转场并变速」按钮。
- **T3（恒定速率显式移除并变速为 1 步撤销 + 兜底失败）**：在 T2 ① 的合法可移除拒绝（如叠化左片段 `2.0x` / `0.5x`）后点击 `pro-timeline-retime-remove-transitions`，断言变速生效、仅冲突转场被移除（无关轨/上游有效转场保留）、`undoDepth` 只增加 1；一次撤销后速率与转场同时恢复；一次重做后再次生效。另测：① 工程变化后点击旧请求被拒绝且零写入；② 显式移除阶段若目标轨被锁定（`FIELD_LOCKED`）或最终 `fromJson` 失败，整体拒绝、零写入、零撤销。
- **T4（变速曲线默认拒绝、点列校验前置与显式移除）**：① 对含叠化片段传入不合法的 1 点点列，断言保持既有不合法点列文案、**不**误判为转场冲突、**不**展示移除按钮；② 对 9 种视频转场的左、右片段分别应用合法变速曲线，断言默认拒绝、零写入、零撤销、专用中文文案；③ 点击 `inspector-speed-curve-remove-transitions-apply` 后曲线写入、冲突转场移除、`undoDepth` 只增加 1，撤销同时恢复曲线前状态与转场；④ 恒定速率与变速曲线待确认请求互斥覆盖。
- **T5（无冲突路径不变）**：无转场工程的 `rateStretchSelected` 与变速曲线结果、撤销步数与改动前一致（且 `debugProfessionalJsonRoundTrips` 增量为 0）；转场位于**其他轨**或位于**变速片段之前（上游，切点未移动）**且使用帧对齐速率（如 `2.0x`/`0.5x`）时不误拒绝；请求速率等于当前速率时不做转场判定。
- **T6（多选整组拒绝）**：多选中只有一个片段参与转场，断言全部目标都不变速、零撤销。
- **T7（添加转场余量不足仍默认拒绝 + 文案）**：叠化与推镜在余量不足时分别返回 `TRANSITION_HANDLE_MISSING`、`HANDLE_UNAVAILABLE`，零写入、零撤销；叠化提示含「源素材余量不足」，不含「圆形虹膜擦除」。
- **T8（回归、性能与静态检查）**：重跑 1.6 所列速度曲线、转场、Agent AG17 测试与 `task13_product_path_clone_session_test.dart`；断言无转场拉伸的 `debugProfessionalJsonRoundTrips` 增量不变；修改文件不含 `dart:io` 与 barrel 导入；`flutter analyze` 相关文件 0 错误 0 警告。

---

## 六、诚实边界与流程守则

- 本稿为 R3，只读核查并修订规划；`/tmp/agent-repo` 未修改。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 规划文稿推送到远端 `feat/studio-foundation-20261125` 的 `docs/plans/` 供四方复审；不合入 `main`。
- 不宣称 I-005「Retime/转场」整体验收完成；freeze 型缺失源策略（`s4.md:7`）不在本切片实现。
