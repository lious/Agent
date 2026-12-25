# Slice AG3 规划 R1：Agent 时间线路由「选中片段优先」，并修正快捷芯片「切分首个片段」文案（2026-12-25 Asia/Shanghai）

- 对应需求：Group A 第 2 项「Agent 时间线路由」；承接 Slice AG1 §3 备选 C（从 shell 传入选中片段 id，选中优先）与备选 D（快捷芯片文案「切分首个片段」与新行为不一致）。功能规划细节与编码都对齐剪映交互逻辑与行为习惯（用户 2026-12-24 要求）。
- 基线：`feat/studio-foundation-20261125` @ `8de911ef`（AG2 `2532b619` → `c70da757`、M12 `f66e70a2` → `8de911ef` 已合入并推送）
- 工作区 / 分支：`/workspace/studio-jiujiu-agent-ag3-selected-clip-20261225` · `jiujiu/agent-ag3-selected-clip-20261225` · `origin push=DISABLED`
- 性质：**纯规划 R1**。本次提交只新增本文 1 个文件，零源码改动；4/4 同伴审查通过前不编码。
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试），规划阶段使用 `brainstorming`、`writing-plans`；编码阶段严格 RED→GREEN TDD。

---

## 1. 实码现状核对（基线 `8de911ef`）

### 1.1 已经做到的部分（不再列为缺口）

| 位置 | 现状 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart:642-646` | `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead})`，`playhead` 为可选 `Q?` |
| 同文件 `:660-666` | `firstClipOfKind(kind)`：第一个对应类型轨道的第一个非空隙条目（仅 `playhead == null` 的兼容路径使用） |
| 同文件 `:668-691` | `resolveClipAtPlayhead(kind, pos)`：按轨道顺序取满足 `start <= pos < end` 的非空隙条目，空隙记为 `gapId` |
| 同文件 波纹删除 / 切分 / 删除 | `playhead != null` 时目标 = 播放头命中的视频片段；未命中时用空隙 id 或 `'agent-playhead-no-target'`，由路由器 `REF_NOT_FOUND` fail-closed，不回退第一个片段 |
| 同文件 修剪 | 「剪掉前半段」→ `trim edge=in`，「剪掉后半段」→ `trim edge=out`；方向不明、播放头未命中或 `playhead == null` → `timeline.intent.unrecognized` |
| 同文件 增益 | 播放头命中的音频片段；未命中回退第一个音频片段；解析 `±N dB`，默认 `-6.0` |
| AG1（`24464f44`） | 播放头定位已合入 |
| AG2（`c70da757`） | 无 `projectPort` 宿主（含 Web）默认片段的诚实占位源投影与准入已合入，切分 / 删除 / 修剪 / 增益不再因缺 `source` 返回 `REF_NOT_FOUND` |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:1076-1085` | `StudioDesktopRoute.agent` 的 `planBuilder` 调用 `buildAgentTimelinePlanFromIntent`，传入 `agentHarness.timelineRouter!.port.current` 与 `Q(session.playheadUs, 1000000)`，**没有传任何选中态** |
| `packages/studio_editor_ui/lib/art_reachability_surfaces.dart:413-419` | 快捷芯片优先走 shell 传入的 `planBuilder`（带播放头）；只有 `planBuilder == null` 的兜底调用不传播放头 |

### 1.2 选中态到底在哪里（先核对再下结论）

- `packages/studio_editor_ui/lib/workbench_session.dart:1684`：`Iterable<WorkbenchClip> get selected => _clips.where((c) => c.selected);`。**会话上有选中态**，只是名字不是 `selectedClipId` / `selectedClip`，所以按名字快速搜索会漏掉。
- 同文件 `:1966-1983`：`selectClip(id, {additive})`、`selectAll()`、`clearSelection()`；`:59` `WorkbenchClip.selected` 默认 `false`，`:297-318` 默认片段 `clip-v1` / `clip-v2` / `clip-a1` 均未选中。因此新会话是「无选中」。
- 多选是真实存在的：`selectAll()` 由 Ctrl/Cmd+A 触发（`:1785-1786`），Esc 清空（`:1788-1789`）；`selectClip` 支持 `additive: true`。
- 产品时间线点击选中走会话：`pro_timeline_editor.dart:546`、`:743` 与 `desktop_workbench_shell.dart:774` 调用 `session.selectClip(c.id)`（单击替换选中）。
- `studio_workbench_models.dart:493` 的 `StudioWorkbenchController.selectedClipId` 是**另一套**模型，且 `:387-389` 构造时默认选中第一条轨道的第一个片段。**AG3 不读取它**：若读取，默认「选中第一个片段」会让选中优先退化回「总是第一个片段」。
- shell 持有 `session`（`studio_desktop_shell_app.dart:280`、`:424`），Agent 路由与工作台共用同一个 `DesktopWorkbenchSession`，切换到 Agent 页不会重建会话，选中态保留。

**结论：选中片段 id 可以从 Agent 路由取到，只需在 `studio_desktop_shell_app.dart:1078-1085` 的 `planBuilder` 里多传一个参数，约 1–3 行，不是大改 shell。** AG1 当时推迟 C 的原因是 X8 正在改该文件；X8 已合入 `a0a75513`，该冲突已不存在。

### 1.3 宿主差异（必须诚实处理）

- 无 `projectPort` 的宿主（`studio_desktop_shell_app.dart:468-470`，含 `apps/studio_web`）走 `WorkbenchTimelineEditPort(session)`，Agent 编辑的文档就是 `session.professional.nleDocument`，选中 id 与文档条目 id 同源。
- `apps/studio_demo` 传入 `projectPort: workspacePort`（`apps/studio_demo/lib/main.dart:283`），Agent 走 `CommandPortTimelineEditPort`，编辑的是 `workspace.current`；同文件 `:382` 注释写明启动时的 `workspace.current`（demo）「不是工作台工程」。因此 demo 宿主上 `session.selected` 的 id **可能不在** Agent 文档里。
- 处理：解析层只承认「在当前 Agent 文档第一个序列中存在、且不是 `pro-gap-*` 空隙」的选中 id；不存在的 id 视为无效选中并忽略。若全部选中 id 都无效，按「无选中」走 AG1 播放头规则。这样不会把另一个工程的选中套到当前文档上，也不会因为 demo 宿主而误报。

### 1.4 真实缺口

| 缺口 | 用户可感知问题 |
| --- | --- |
| Agent 路由不读 `session.selected` | 用户在时间线上选中了 `clip-v1`，播放头停在 `clip-v2`，说「删除当前片段」会删掉 `clip-v2`，与剪映「有选中时操作选中片段」不一致 |
| 快捷芯片 `art_reachability_surfaces.dart:399`：`label: '切分首个片段'`、`prompt: '切分首个视频片段'` | 文案说「首个」，实际 AG1 之后按播放头（AG3 之后按选中优先、否则播放头）定位，误导用户 |

### 1.5 工作台自身已有的选中语义（作为剪映对齐的本地参照）

- `workbench_session.dart:1986-2002` `splitAtPlayhead()`：无选中时切播放头下的未锁定片段；**有选中时只切「被选中且播放头位于其内部」的片段**，选中片段不含播放头则不切。
- `:2050-2066` `deleteSelected()`：删除选中片段，与播放头位置无关；没有选中则不删。
- `:2950-2960` `trimSelectionToPlayhead`：只处理选中片段，且播放头必须在片段内部，否则忽略。
- 锁定：上述操作遇到锁定轨道会提示「轨道已锁定」并跳过锁定片段。

---

## 2. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **A（采用）**：给 `buildAgentTimelinePlanFromIntent` 增加可选命名参数 `List<String>? selectedClipIds`；shell 传入 `session.selected.map((c) => c.id).toList()`；按意图区分「选中优先」规则；同时改芯片文案 | 调用方向后兼容（不传时行为与 AG1 完全一致）；shell 只加一行；不改 `workbench_session.dart`；多选可以如实表达 | 编码阶段 5 个文件 | 采用 |
| B：读取 `StudioWorkbenchController.selectedClipId` | 名字直观 | 属于另一套模型，默认选中第一个片段，会把播放头路由退化成「第一个片段」 | 拒绝 |
| C：选中片段无条件优先，包括切分时选中片段不含播放头也去切它 | 实现简单 | 切分点是播放头，选中片段不含播放头时只能报 `SPLIT_BOUNDARY` 或改切别处，违背剪映与工作台 `splitAtPlayhead` 的「选中且在播放头下」语义 | 拒绝 |
| D：多选时对所有选中片段生成复合计划 | 更接近剪映多选删除 | 需要多步 `CompoundEditOperation` 组合、逐条审批展示与一步撤销核对，范围明显扩大 | 不在 AG3；多选时 fail-closed，列为后续项 |
| E：只改芯片文案，不做选中优先 | 文件少 | 不解决 AG1 备选 C 的真实缺口 | 拒绝 |

---

## 3. 目标行为（剪映对齐）

### 3.1 参数与有效选中集合

```dart
TimelineEditPlan buildAgentTimelinePlanFromIntent({
  required String prompt,
  required ProjectDocument document,
  int sequence = 1,
  Q? playhead,
  List<String>? selectedClipIds,
})
```

1. `selectedClipIds == null` 或为空，或 `playhead == null`：**完全保持 AG1 行为**（`playhead == null` 的兜底调用继续走第一个片段兼容路径，即使传了选中 id 也不使用）。
2. 有效选中集合 `S`：`selectedClipIds` 中在文档第一个序列里存在、且 id 不以 `pro-gap-` 开头的条目，去重并保持传入顺序。
3. `S` 为空：等同无选中，走 AG1 播放头规则。
4. 轨道类型由条目所在轨道的 `kind` 决定（`video` / `audio`）。
5. 时间比较继续使用 `Q` 精确比较。

### 3.2 各意图规则（仅当 `playhead != null` 且 `S` 非空时启用选中优先）

| 意图 | 规则 | 剪映 / 工作台依据 |
| --- | --- | --- |
| 切分 | 候选 = `S` 中的视频片段里满足 `start <= playhead < end` 的片段。候选 1 个 → 切它，`at = playhead`；候选 0 个（选中片段不在播放头下）→ **不回退**到播放头下未选中的片段，生成 `timeline.clip.split`，`clipId = 'agent-selection-not-at-playhead'`，路由器 `REF_NOT_FOUND`，零写入；候选 ≥2 个 → `timeline.intent.unrecognized`，零写入 | 剪映分割发生在播放头；工作台 `splitAtPlayhead` 有选中时只切选中且在播放头下的片段 |
| 删除 | `S` 恰好 1 个片段（视频或音频）→ 删除它，**与播放头位置无关**；`S` ≥2 个 → `timeline.intent.unrecognized`，零写入 | 剪映删除作用于选中片段；工作台 `deleteSelected` 与播放头无关 |
| 波纹删除 | 同删除，能力为 `timeline.clip.rippleDelete`，`clipIds: [<选中片段 id>]` | 同上 |
| 修剪（剪掉前半段 / 后半段） | `S` 中恰好 1 个视频片段，且 `start < playhead < end` → 对该片段按 AG1 公式计算 `delta`；该片段不在播放头内部，或 `S` 中没有视频片段，或视频片段 ≥2 个 → `timeline.intent.unrecognized`，零写入 | 剪映 Q / W 向左 / 向右裁剪到播放头，作用于选中片段且播放头须在片段内；工作台 `trimSelectionToPlayhead` 同样要求 |
| 音频增益 | `S` 中恰好 1 个音频片段 → 调整它，与播放头位置无关；`S` 中音频片段 ≥2 个 → `timeline.intent.unrecognized`；`S` 非空但没有音频片段（只选了视频）→ 保持 AG1 增益规则（播放头音频片段，否则第一个音频片段），因为增益非破坏性且目标会显示在差异卡片中 | 剪映音量面板作用于选中的音频片段 |
| 字幕、标记、重命名、未识别 | 不变，忽略选中态 | 与选中片段无关 |

补充说明：

- **无选中**：全部保持 AG1 播放头行为（切分 / 删除未命中 fail-closed；增益可回退第一个音频片段）。
- **选中片段不在播放头下**：删除、波纹删除、增益仍作用于选中片段；切分、修剪 fail-closed，不偷偷改切播放头下的其他片段。
- **多选**：本切片不猜测其中某一个，也不做多片段复合；除「多个选中里只有一个满足切分的播放头条件」这种候选唯一的情况外，一律 `timeline.intent.unrecognized` → 既有 `CAPABILITY_UNKNOWN` 内联提示，零写入。多选复合操作列为后续项。
- **锁定轨道**：选中片段位于锁定轨道时，仍生成指向该片段的步骤，由既有代数 `FIELD_LOCKED`（`edit_algebra.dart:1354-1355` 等）拒绝，dryRun 失败、零写入、卡片内联展示；不跳过它去操作别的片段，也不自动解锁。
- **不新增错误码**：切分候选为空时复用既有 `REF_NOT_FOUND`；多选与修剪不满足条件时复用既有 `timeline.intent.unrecognized`。更友好的中文提示（例如「选中的片段不在播放头下」）需要改 `studio_agent` 或卡片文案，列为后续项。
- 事务不变：仍只生成 `mode: dryRun` 计划，`expectedRevision = document.revision`；审批 → 应用 → 一步撤销沿用 M1/M2 路径。

### 3.3 shell 接线（最小改动）

`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` 的 Agent 路由 `planBuilder` 增加一行：

```dart
selectedClipIds: [for (final c in session.selected) c.id],
```

不改路由结构、不改 `agentHarness` 创建、不改其他页面。`planBuilder` 在每次提交意图时调用，因此读取的是提交当时的选中态。

### 3.4 快捷芯片文案

`packages/studio_editor_ui/lib/art_reachability_surfaces.dart:399`：

- `label: '切分首个片段'` → `label: '播放头切分'`
- `prompt: '切分首个视频片段'` → `prompt: '在播放头切分'`

`keyId: 'split'` 与 `Key('agent-quick-intent-split')` 不变；新 prompt 仍含「切分」，继续命中切分分支。有选中时按 §3.2 选中优先，切分点仍是播放头，所以「播放头切分」不会误导。其余四个芯片文案不变。

---

## 4. 编码阶段文件（严格 5 文件，100% Web-safe）

| 文件 | 动作 |
| --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 修改：新增可选参数 `selectedClipIds` 与私有的有效选中解析；只在 §3.2 列出的分支读取选中态 |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 修改：Agent 路由 `planBuilder` 增加 `selectedClipIds` 一行 |
| `packages/studio_editor_ui/lib/art_reachability_surfaces.dart` | 修改：芯片 `:399` 的 label 与 prompt 文案 |
| `packages/studio_editor_ui/test/agent_selected_clip_priority_ag3_20261225_test.dart` | 新建：T1–T6 |
| `docs/plans/2026-12-25-slice-ag3-agent-selected-clip-priority.md` | 本规划（编码后补记审查与实跑记录） |

不改 `workbench_session.dart`、`studio_workbench_models.dart`、`professional_nle_adapter.dart`、`local_admission.dart`、`studio_agent/`、`studio_document/`、`apps/`。

### 在途冲突核对

- X10 `/workspace/studio-x10-evidence-json-summary-20261225` @ `998b22a2`：规划阶段只有 `docs/plans/2026-12-25-slice-x10-cross-device-dispatch-evidence-json-summary.md`；其编码阶段计划触及 `cross_device_dispatch_diagnostics_dock.dart` 与 `cross_device_dispatch_evidence_json_x10_20261225_test.dart`。与 AG3 **零文件冲突**。
- 其余 `/workspace/*20261225*`：M12、A12、C9、C6、AG2、U8e 的文件均已合入或与 AG3 文件集不相交（`locale_accessibility_panel.dart`、`apps/studio_web/`、`caption_delivery_diagnostics_dock.dart`、`caption_qa_autofix_panel.dart`、`professional_nle_adapter.dart`、`local_admission.dart`、`studio_document` / `studio_store`）。
- `studio_desktop_shell_app.dart` 是多条线都可能接线的宿主文件；当前没有在途切片声明修改它。若编码前出现新的 shell 接线切片，先对齐再编码。

---

## 5. RED 测试计划（严格 RED→GREEN）

测试文件：`packages/studio_editor_ui/test/agent_selected_clip_priority_ag3_20261225_test.dart`。夹具沿用 AG1：带 `source` 的合法 `ProjectDocument`，视频 `clip-v1`（0–4 s）、`clip-v2`（5–8 s），4–5 s 为空隙；音频轨至少两个片段（例如 `clip-a1`、`clip-a2`）。shell 级用例使用默认 `DesktopWorkbenchSession` 与 `StudioDesktopShellApp`，经 `StudioDesktopRoute.agent` 进入 Agent 页。

| 编号 | 操作 | 期望 |
| --- | --- | --- |
| T1 删除选中优先 | 播放头 6 s，`selectedClipIds: ['clip-v1']`，「删除当前片段」；同样条件下「波纹删除当前片段」；dryRun → 审批 → 应用 → 一步撤销 | 目标均为 `clip-v1`（不是播放头下的 `clip-v2`）；后者 `clipIds == ['clip-v1']`；一次撤销完整还原 |
| T2 切分与选中位置 | 播放头 6 s，选中 `clip-v2`，切分；播放头 2 s，选中 `clip-v2`（不在播放头下），切分；播放头 6 s，选中 `clip-v1` 与 `clip-v2`，切分 | `clip-v2 @ 6 s`；`clipId == 'agent-selection-not-at-playhead'`，dryRun `REF_NOT_FOUND`，前后文档哈希不变；`CAPABILITY_UNKNOWN` 且零写入 |
| T3 无选中、无效选中、兼容 | 播放头 6 s，`selectedClipIds` 不传 / `[]`，「删除当前片段」；`selectedClipIds: ['not-in-document']`；`playhead == null` 且 `selectedClipIds: ['clip-v2']`，「切分首个视频片段」 | 前两者均为 `clip-v2`（AG1）；第三者保持 `clip-v1` 中点 2 s（旧兼容路径） |
| T4 多选、修剪、增益、锁定 | 选中 `clip-v1` 与 `clip-v2` 删除；播放头 2 s，选中 `clip-v1`，「剪掉前半段」；播放头 6 s，选中 `clip-v1`，「剪掉前半段」；选中 `clip-a2`，播放头不在 `clip-a2` 上，「降低音频增益 -3dB」；选中位于锁定轨道的片段并删除 | `CAPABILITY_UNKNOWN` 零写入；`trim edge=in clip-v1 delta=2 s`；`CAPABILITY_UNKNOWN` 零写入；`clipId == 'clip-a2'`、`gainDb == -3.0`；`FIELD_LOCKED` 且零写入 |
| T5 shell 接线与芯片文案 | 默认会话中 `session.selectClip('clip-v1')`，播放头移到 6 s，进入 Agent 页点 `agent-quick-intent-split` 以外的删除入口不可用时，直接输入「删除当前片段」提交；检查芯片 | 差异卡片目标为 `clip-v1`；`find.text('播放头切分')` 存在，`find.text('切分首个片段')` 不存在；点击切分芯片后输入内容为「在播放头切分」 |
| T6 静态守卫与回归 | 三个改动的 lib 文件无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `showDialog(` / `AlertDialog(` / `Color(0x` / `DateTime.now` / `Timer.`；字幕、标记、重命名结果与基线一致 | 全部通过 |

RED 判定：先只新增测试文件运行，预期非零退出（`selectedClipIds` 命名参数不存在导致编译失败，或断言失败）。

编码后回归命令（`packages/studio_editor_ui`）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart lib/studio_desktop_shell_app.dart lib/art_reachability_surfaces.dart test/agent_selected_clip_priority_ag3_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/agent_selected_clip_priority_ag3_20261225_test.dart \
  test/agent_timeline_routing_playhead_ag1_20261225_test.dart \
  test/agent_placeholder_source_projection_ag2_20261225_test.dart \
  test/agent_approval_diff_card_m1_test.dart \
  test/agent_quick_intents_undo_bar_m2_20261225_test.dart
```

---

## 6. 剪映交互对齐表（规划细节，不只编码）

| 剪映习惯 | AG3 规划 |
| --- | --- |
| 有选中片段时，删除作用于选中片段 | 单个有效选中片段 → 删除 / 波纹删除它，与播放头无关 |
| 没有选中时，操作落在播放头位置 | 无选中或选中 id 无效 → 保持 AG1 播放头规则 |
| 分割发生在播放头处；选中用于限定被分割的片段 | 切分只切「选中且播放头在其区间内」的片段，切分点为播放头；选中片段不在播放头下则不切，也不改切别的片段 |
| Q / W 把选中片段向左 / 向右裁到播放头 | 修剪要求单个选中视频片段且播放头在其内部，否则不猜测 |
| 多选时对所有选中片段执行 | 本切片不支持多选复合，明确 fail-closed 并记录为后续项，不假装已支持 |
| 锁定轨道上的片段不能编辑 | 不绕过，既有 `FIELD_LOCKED` 内联展示 |
| 按钮文案与实际行为一致 | 芯片改为「播放头切分」/「在播放头切分」 |
| 可撤销，一次操作一步撤销 | 保持 dryRun → 审批 → 应用 → 一步撤销 |
| 全程无弹窗 | 零新增控件、零弹窗 |

---

## 7. 红线与诚实口径

- 不修改 `remainingAcceptance`、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL、`u4_undo_redo_benchmark_20261224.dart`。
- `studio_editor_ui` 100% Web-safe；零弹窗；不新增控件。
- 不发明能力 id 或错误码；字幕零烧录，`automatic: true` 手改保护不变；不触碰音频静音 / solo 准入与 `syncLock`。
- 永久诚实锁保持 `false`（如 `previewExportConsistent`）；验证口径仅为云端 Linux Flutter Widget 测试，不宣称六端真机、付费接口或商店发行验收通过。
- 不推送、不合 `main`；4/4 同伴审查通过前不编码。

---

## 8. 明确不在本切片

- 多选片段的复合删除 / 切分（一步撤销的多步计划）。
- 新增「选中片段不在播放头下」「请只选中一个片段」等专门错误码或提示文案。
- `apps/studio_demo` 中 `workspace.current` 与工作台会话选中态的同步（本切片只忽略不在 Agent 文档中的选中 id）。
- `professional_nle_adapter.dart:382` 对新建条目 `previous?.selected ?? item['source'] != null` 的默认选中：AG2 之后占位片段带 `source`，切分产生的新右半段 id 在会话中没有旧记录，发布后可能被置为选中。AG3 只读取会话当前选中态，不改这一默认值；是否符合剪映「分割后保留选中」需另行核对，列为后续观察项。
- `StudioWorkbenchController.selectedClipId` 那套模型的选中态。
- 链接音视频（linked A/V）随选中一起编辑。

---

## 9. 两组总清单（完整保留，互不顶替）

Group A（2026-12-18 五项）：

1. Undo/Redo
2. Agent 时间线路由（AG1 播放头定位已合入 `24464f44`；AG2 占位源投影已合入 `c70da757`；**本切片 AG3：选中片段优先与快捷芯片文案**；后续：多选复合、专门提示文案、分割后选中态核对）
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

Group B（另一组剩余规划）：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 10. 审核修改记录

| 日期 | 版本 | 提出方 | 内容 |
| --- | --- | --- | --- |
| 2026-12-25 | R1 初稿 | 啾啾 | 基于 `8de911ef` 核对：会话选中态为 `workbench_session.dart:1684` 的 `selected`，shell 可一行传入；`StudioWorkbenchController.selectedClipId` 默认选中第一个片段，不采用。确定按意图区分的选中优先规则、多选 fail-closed、锁定交给 `FIELD_LOCKED`、demo `projectPort` 宿主忽略无效选中 id、芯片文案改为「播放头切分」。严格 5 文件，与 X10 零文件冲突。提请 4/4 同伴审查 |

## 11. 编码与 TDD 实跑记录（2026-12-25 Asia/Shanghai）

- 审查：规划 R1 `634248a4` 已由字幕导出、音频、跨端、美术设计 4/4 通过后开始编码。
- RED：只新增 `packages/studio_editor_ui/test/agent_selected_clip_priority_ag3_20261225_test.dart` 后运行 `flutter test --no-pub --concurrency=1`，退出码 `1`，加载失败；编译错误均为 `No named parameter with the name 'selectedClipIds'`（日志中 48 处匹配，含上下文重复行），原因是功能尚未实现，不是测试笔误。此前两次失败分别是测试文件自身缺少夹具闭合 `}` 与辅助函数返回类型 `TimelineRouteResult` 不存在，已先修正测试再记录纯 RED。
- GREEN：实现可选参数 `selectedClipIds`、有效选中集合、按意图区分的选中优先规则；shell `planBuilder` 传入 `selectedClipIds: [for (final c in session.selected) c.id]`；芯片文案改为「播放头切分」/「在播放头切分」，`keyId: 'split'` 不变。
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart lib/studio_desktop_shell_app.dart lib/art_reachability_surfaces.dart test/agent_selected_clip_priority_ag3_20261225_test.dart` → `No issues found!`
- 串行回归 `flutter test --no-pub --concurrency=1`：AG3 `6/6` + AG1 `5/5` + AG2 `5/5` + M1 `9/9` + M2 `6/6` = `31/31 All tests passed!`
- 与规划的差异：
  1. T6 静态守卫不能按字面检查三个文件都不含 `dart:io` 与 `DateTime.now`：shell 与可达性文件的注释里本来就写着「no dart:io」，且这两个文件在 AG3 之前已有 `DateTime.now`。守卫改为检查 `import 'dart:io'`，`DateTime.now` 只对 `agent_approval_diff_card.dart` 断言，与 M2 既有守卫口径一致。
  2. T6 不能断言 shell 不含 `selectedClipId`，因为新参数名 `selectedClipIds` 包含该子串。改为断言不含 `StudioWorkbenchController`，且不存在后面不是 `s` 的 `selectedClipId`。
  3. 修剪在有效选中超过 1 个时一律 fail-closed（包括 1 个视频 + 1 个音频），按「多选除切分候选唯一外一律 fail-closed」执行。
- 口径：仅云端 Linux Flutter Widget 测试，不宣称六端真机、付费接口或商店发行验收通过。未推送，`origin push=DISABLED`。

| 日期 | 版本 | 提出方 | 内容 |
| --- | --- | --- | --- |
| 2026-12-25 | 编码 | 啾啾 | 4/4 通过后按 RED→GREEN 实现 AG3，补记 §11 实跑证据与三处守卫/修剪口径说明 |
