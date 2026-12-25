# Slice AG1 规划 R1：Agent 意图按播放头定位目标片段，并扩展切分 / 删除 / 波纹删除 / 修剪 / 增益路由（2026-12-25 Asia/Shanghai）

- 对应需求：Group A 第 2 项「Agent 时间线路由」（用户 2026-12-18 五项之一）；所有功能实现与规划细节均对齐剪映交互逻辑与行为习惯（用户 2026-12-24 要求）
- 基线：`feat/studio-foundation-20261125` @ `322df4ad`（Slice X7 合入后）
- 工作区 / 分支：`/workspace/studio-jiujiu-agent-routing-r1-20261225` · `jiujiu/agent-routing-r1-20261225` · `origin push=DISABLED`
- 性质：**纯规划 R1**，本次提交只新增本文 1 个文件，零源码改动；4/4 同伴审查通过前不编码
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试），编码阶段严格 RED→GREEN TDD
- 上位规划：`docs/studio/agent/timeline-edit-capability-routing-plan-20261224.md`（A1–A4 已合入）；UI 承接 `docs/plans/2026-12-25-slice-m1-agent-approval-diff-card.md`、`docs/plans/2026-12-25-slice-m2-agent-quick-intents-undo-bar.md`

---

## 1. 实码缺口核对（基线 `322df4ad`）

### 1.1 已做到的部分（不再列为缺口）

| 位置 | 现状 |
| --- | --- |
| `packages/studio_agent/lib/timeline_capability_router.dart` | A1–A4 路由器已合入：参数校验、`expectedRevision` 守卫、dryRun 与 apply 分离、多步 `CompoundEditOperation` 一步 undo、结构化错误 |
| `packages/studio_agent/lib/timeline_a2_capabilities.dart:28` | `timeline.clip.split` → `SplitClip(clipId, at, rightClipId)`，参数 `clipId` / `at` / `rightClipId` |
| 同文件 `:62` | `timeline.clip.trim` → `TrimClip(clipId, edge, delta, ripple)`，`edge ∈ {in, out}`，`delta` 可正可负 |
| 同文件 `:91` | `timeline.clip.rippleTrim` → `RippleTrimClip` |
| 同文件 `:181` | `timeline.clip.delete` → `DeleteClip(clipId, ripple: false)`，可选 `ripple` 布尔，破坏性操作需审批 |
| 同文件 `:206` | `timeline.clip.rippleDelete` → `RippleDeleteClips(clipIds, range, rippleTrackIds)`，需审批 |
| 同文件 `:826` | `timeline.audio.setClipGain` → `SetClipGain(clipId, gainDb)`，`gainDb` 为 number |
| `packages/studio_document/lib/edit_algebra.dart:2323` | `DeleteClip(this.clipId, {this.ripple = false})`：波纹删除既可用 `ripple: true`，也有独立的 `RippleDeleteClips` |
| `packages/studio_document/lib/edit_algebra.dart:3112-3113` | 分割点不在片段内部（`left <= 0` 或 `left >= duration`）抛 `SPLIT_BOUNDARY` |
| `packages/studio_document/lib/edit_algebra.dart:1354-1355` | 目标片段所在轨道 `locked == true` 抛 `FIELD_LOCKED` |
| `packages/studio_document/lib/edit_algebra.dart:3157-3177` | `TrimClip`：`edge == 'in'` 时 `duration -= delta`（正 delta 从头部剪掉）；`edge == 'out'` 时 `duration += delta`（负 delta 从尾部剪掉） |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | M1 内联审批差异卡片、结构化错误、`REVISION_CONFLICT` 重预览、应用后一步撤销 |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:1071-1078` | 产品入口 `StudioDesktopRoute.agent` 已把 `session.playheadUs` 以精确 `Q(playheadUs, 1000000)` 传入 `buildAgentTimelinePlanFromIntent` |

### 1.2 真实缺口（本切片 AG1）

意图解析函数 `buildAgentTimelinePlanFromIntent`（`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:642-849`）虽然收到了 `playhead`（`:646`，`:648` 记为 `anchor`），但只有字幕（`:670`）和标记（`:702`）使用它：

| 位置 | 现状 | 用户可感知问题 |
| --- | --- | --- |
| `:659-666` `firstClipOfKind` | 返回指定类型轨道的**第一个**条目 | 目标与播放头、用户当前所在位置无关 |
| `:737-767` 切分 | `clip = firstClipOfKind('video')`（`:743`），切分点 `mid` 为该片段**中点**（`:748`） | 播放头停在第二个片段上说「在播放头切分」，仍去切第一个片段的中点，与剪映「在播放头处分割」不一致 |
| `:769-790` 删除 | `clip = firstClipOfKind('video')`（`:774`），固定 `timeline.clip.delete` | 「删除当前片段」删的是第一个片段；「波纹删除」含「删除」二字，被当作普通删除，留下空隙 |
| 修剪 | 无识别分支。「把片段修剪到播放头」实测落到 `:836-848` 的 `timeline.intent.unrecognized` → `CAPABILITY_UNKNOWN` | 常用剪辑意图不可用 |
| `:792-814` 增益 | `clip = firstClipOfKind('audio')`（`:798`），`gainDb` 固定 `-6.0`（`:809`） | 无法指定「-3dB」「+2.5 dB」，也无法作用于播放头所在的音频片段 |

云端 Linux 只读探针（默认 `DesktopWorkbenchSession`，播放头 6 s 位于 `clip-v2`，区间 5–8 s）：「切分首个视频片段」「在播放头切分」生成的步骤均为 `clipId: clip-v1, at: 2 s`；「删除当前片段」生成 `clipId: clip-v1`；「波纹删除当前片段」同样生成 `timeline.clip.delete clip-v1`；「把片段修剪到播放头」生成 `timeline.intent.unrecognized`。

### 1.3 另一个真实缺口：留给下一刀 Slice AG2（不塞进 AG1）

- 不传 `projectPort` 的宿主（`studio_desktop_shell_app.dart:462-465` 走 `WorkbenchTimelineEditPort`，`apps/studio_web` 即如此）读取的 `professional.nleDocument` 中，默认工作台片段 `clip-v1` / `clip-v2` / `clip-a1` 只有 `id` / `timelineRange` / `trackId`，**没有 `source`**（`professional_nle_adapter.dart:85-93`：`sourceFor(c) == null` 时写出无 `source` 的条目）。
- 路由器实体索引只把带 `source` 的条目计入片段（`timeline_capability_router.dart:601-604`）；文档代数对增益同样跳过 `source == null` 的条目（`clip_gain_edit.dart:63`）。
- 实测：在该路径上，切分 / 删除 / 增益的 dryRun 全部返回 `REF_NOT_FOUND`；直接 `applyDocumentEditOperation(SplitClip / DeleteClip)` 返回 `CLIP_NOT_FOUND`。
- `apps/studio_demo` 传入 `projectPort`（`apps/studio_demo/lib/main.dart:269`），走 `CommandPortTimelineEditPort`；该路径文档是否带 `source` 尚未核实，AG2 规划时再核对。
- 处理：AG1 **不修**此问题，只在 AG1 测试中使用带 `source` 的合法文档夹具验证目标解析；AG2 单独规划，避免 AG1 触碰 `studio_agent`、`professional_nle_adapter.dart` 或宿主文件。空隙条目 `pro-gap-*`（`professional_nle_adapter.dart:203`）同样无 `source`，AG2 需区分「无源占位片段」与「空隙」，不能把空隙当成可编辑片段。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe）

### 2.1 文件边界

| 文件 | 动作 | 说明 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 修改 | 仅改 `buildAgentTimelinePlanFromIntent`（`:642-849`）及其私有辅助函数（`:851-873`），新增私有的播放头命中解析与 dB 解析辅助函数；不改 `AgentTimelinePlanApprovalCard`、`WorkbenchTimelineEditPort`、`AgentAppliedHistoryStrip` 的公开签名与 Key |
| `packages/studio_editor_ui/test/agent_timeline_routing_playhead_ag1_20261225_test.dart` | 新建 | T1–T5，严格 RED→GREEN |
| `docs/plans/2026-12-25-slice-ag1-agent-timeline-routing.md` | 本次新增 | 本规划 |

**零冲突声明**：不触碰 `workbench_session.dart`（啾啾 U9 编码中）、`professional_workbench_panels.dart`（美术设计 M10 编码中）、`apps/studio_demo/`（音频 A10 编码中）、`caption_bilingual_export_panel.dart`（字幕导出 C7 在审）、`device_pairing_panel.dart`（X7 已合入）、`studio_desktop_shell_app.dart` 与 `shell_panel_host.dart`（跨端 X8 规划 `664da110`）、`art_reachability_surfaces.dart`、`studio_agent/`、`studio_document/`。函数签名 `buildAgentTimelinePlanFromIntent({prompt, document, sequence, playhead})` 不变，调用方无需改动。

### 2.2 播放头命中规则（切分 / 删除 / 波纹删除 / 修剪 / 增益共用）

1. `playhead == null`（调用方未传播放头，例如 `art_reachability_surfaces.dart:415-419` 的兜底调用）：**保持现有行为**（第一个对应类型轨道的第一个条目；切分取中点；增益取第一个音频条目、`-6.0 dB`），保证向后兼容。
2. `playhead != null`：在 `document.toJson()` 第一个序列的轨道中，按轨道顺序查找 `kind` 匹配（视频或音频）的轨道，取满足 `start <= playhead < start + duration` 的条目。多条视频轨同时命中时取轨道顺序最靠前的一条（本切片不读取选中态，选中片段优先留待后续切片评估）。
3. 命中条目若是空隙（`id` 以 `pro-gap-` 开头）：视为未命中可编辑片段。
4. 时间比较全部使用 `Q` 精确比较（`packages/studio_document/lib/time.dart:50-53`），不转 double。

### 2.3 各意图规则

**切分**（关键词沿用 `:738-742`：切分 / 分割 / 剪开 / split / cut）
- `playhead != null` 且命中片段，且 `start < playhead < end`：生成 `timeline.clip.split`，`clipId` = 命中片段，`at` = `playhead`，`rightClipId` = `'<clipId>-r<sequence>'`（沿用 `:761` 的确定性命名）。
- 命中片段但播放头正好落在片段起点或终点：仍生成 `timeline.clip.split`，`at` = `playhead`，由既有代数返回 `SPLIT_BOUNDARY`，dryRun 失败、零写入，卡片内联展示错误（剪映在片段边缘分割同样不产生新片段）。
- 未命中任何视频片段（落在空隙或末尾之后）：**不回退到第一个片段**，生成 `timeline.clip.split`，`clipId` = 播放头所在空隙条目 id；若无空隙条目则用确定性占位 id `'agent-playhead-no-target'`。路由器返回既有 `REF_NOT_FOUND`，零写入。本切片不新增错误码（新增需改 `studio_agent`），错误提示沿用路由器既有 `message` / `hint`；更友好的「播放头下没有可分割片段」文案随 AG2 一并评估。

**删除 / 波纹删除**
- 先判断波纹删除：文本含「波纹删除」「波纹删掉」或 `ripple delete` → `timeline.clip.rippleDelete`，`args: {'clipIds': [<命中片段 id>]}`（对应 `RippleDeleteClips`，`timeline_a2_capabilities.dart:206-241`）。必须在普通删除判断（`:770-773`）**之前**匹配。
- 普通删除（删除 / 删掉 / delete / remove）→ `timeline.clip.delete`，`args: {'clipId': <命中片段 id>}`，不带 `ripple`。
- `playhead != null` 时目标为命中片段（区间 `[start, end)`）；未命中时与切分相同，使用空隙 id 或 `'agent-playhead-no-target'`，由路由器 `REF_NOT_FOUND` fail-closed，不回退第一个片段。
- 两类删除都保持既有审批：dryRun 只出差异卡片，用户点确认才应用，应用后一步撤销。

**修剪**（新增识别）
- 「剪掉前半段」「删除播放头左侧」「裁掉开头到播放头」→ `timeline.clip.trim`，`edge: 'in'`，`delta = playhead - start`，`ripple: false`（`edit_algebra.dart:3157-3159`：头部剪掉量为正 delta）。
- 「剪掉后半段」「删除播放头右侧」「裁掉播放头到结尾」→ `timeline.clip.trim`，`edge: 'out'`，`delta = playhead - end`（负值；`edit_algebra.dart:3177`：`duration += delta`）。
- 只说「修剪」「裁切到播放头」而未说明前半段还是后半段：方向有歧义，不猜测，生成 `timeline.intent.unrecognized`，由既有 `CAPABILITY_UNKNOWN` 内联提示用户补充「前半段 / 后半段」。
- 播放头未命中片段，或 `playhead == null`：同样走 `timeline.intent.unrecognized` fail-closed（修剪是新增意图，没有需要兼容的旧行为）。
- 播放头落在片段边缘导致 `delta` 为 0 或剪掉整段时，交给既有代数校验拒绝，不在解析层改写数值。

**音频增益**
- `playhead != null`：目标为播放头命中的音频片段；未命中时**安全回退**到第一个音频轨的第一个非空隙条目（与剪映中未选中时仍可对默认音频做整体调整的宽松习惯一致；增益不是破坏性操作，且 dryRun 会在差异卡片中显示目标片段）。没有任何音频条目时保持现状：继续向后匹配，最终 `timeline.intent.unrecognized`。
- dB 解析：匹配 `([+-]?\d+(?:\.\d+)?)\s*(dB|db|DB|分贝)`。
  - 「降低 / 压低 / 减小 / 调低」且数值未带符号 → 取负；「提高 / 增大 / 调高」且数值未带符号 → 取正；带符号以符号为准。
  - 未出现 dB 数值 → 默认 `-6.0`（保持 `:809` 现状）。
- 防呆上下限：解析值必须是有限数且在 `[-60, +20]` 内。超出范围时不静默钳制，仍生成 `timeline.audio.setClipGain`，但 `gainDb` 写为原始文本字符串，由既有参数 Schema（`timeline_a2_capabilities.dart:836`，number）返回 `TOOL_SCHEMA_INVALID`，零写入。
- 只设置静态片段增益，不触碰 `SetAudioTrackState`、静音 / solo 准入与 `syncLock`。

**匹配顺序**：字幕 → 标记 → 波纹删除 → 修剪 → 切分 → 删除 → 增益 → 重命名 → 未识别。字幕、标记、重命名分支逻辑不变。

### 2.4 事务与撤销

所有意图仍只生成 `mode: dryRun` 的单步 `TimelineEditPlan`，`expectedRevision = document.revision`；应用经既有审批卡片，一步 undo / redo 沿用 A2/A4 与 M1/M2 路径，不新增写入通道。

---

## 3. 备选方案对比

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **A（采用）**：只改 `agent_approval_diff_card.dart` 的意图解析，按播放头定位并扩展波纹删除 / 修剪 / dB 解析；缺 `source` 问题留作 AG2 | 严格 3 文件，与 U9 / M10 / A10 / C7 / X8 零文件冲突；签名不变，调用方零改动；用户可直接感知 | 在无 `projectPort` 宿主上，切分 / 删除 / 增益仍会因缺 `source` 返回 `REF_NOT_FOUND`，需 AG2 收口 | 采用 |
| B：AG1 同时修缺 `source` 的 `REF_NOT_FOUND` | 一次打通无 `projectPort` 宿主 | 需改 `studio_agent` 实体索引或 `professional_nle_adapter.dart` 投影，且要区分空隙与占位片段，范围扩大、回归面大 | 拒绝，列为 AG2 |
| C：从 shell 传入选中片段 id，选中优先 | 更接近剪映「选中片段优先」 | 需改 `studio_desktop_shell_app.dart:1071`，与在途 X8 冲突 | 拒绝，待 X8 合入后再评估 |
| D：改快捷芯片文案「切分首个片段」 | 文案与新行为一致 | 需改 `art_reachability_surfaces.dart`，超出 3 文件 | 不在 AG1，记录为后续 UI 小项 |
| E：未命中时回退第一个片段 | 总能生成可执行计划 | 会剪到 / 删掉用户没有指向的片段，违背剪映「在播放头处操作」 | 拒绝（增益除外，增益非破坏性且回退目标在差异卡片可见） |

---

## 4. 剪映交互对齐表（规划细节，不只编码）

| 剪映行为 | AG1 规划 |
| --- | --- |
| 分割作用于播放头所在位置，切分点就是播放头 | 切分目标 = 播放头命中的视频片段，`at = playhead`，不再取第一个片段中点 |
| 播放头在片段边缘或空隙时分割不产生新片段 | 边缘 → 既有 `SPLIT_BOUNDARY`；空隙 → 既有 `REF_NOT_FOUND`；均零写入、内联提示 |
| 删除只移除片段并留下空隙；波纹删除会左移后续内容 | 普通删除 → `timeline.clip.delete`；「波纹删除」→ `timeline.clip.rippleDelete`（`RippleDeleteClips`） |
| 删除类操作可撤销，一次操作一步撤销 | 保持 dryRun → 审批 → 应用 → 一步撤销 |
| 向左 / 向右裁剪到播放头（剪映 Q / W） | 「剪掉前半段」→ `trim edge=in`；「剪掉后半段」→ `trim edge=out`；方向不明不猜测 |
| 音量调整可输入具体 dB，超出范围不接受 | 解析 `±N dB`，默认 `-6 dB`，超出 `[-60, +20]` fail-closed |
| 锁定轨道上的片段不可编辑 | 不绕过，既有 `FIELD_LOCKED` 内联展示 |
| 不覆盖用户刚做的修改 | 保持 `expectedRevision` 守卫与 `REVISION_CONFLICT` 重预览 |
| 全程无弹窗 | 只生成计划，展示仍由既有内联卡片完成，零弹窗、零新增控件 |

---

## 5. 红线与仅云端 Linux 验证口径

- 不修改 `remainingAcceptance`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`u4_undo_redo_benchmark_20261224.dart`。
- `studio_editor_ui` 改动 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`；零 `DateTime.now` / `Timer.`。
- 零弹窗；不新增控件，既有卡片控件 `>= 48×48dp` 不回退；仅用 `EditingBayTokens`，零硬编码色。
- 不发明 `EditOperation` 或能力 id：只使用已登记的 `timeline.clip.split` / `timeline.clip.delete` / `timeline.clip.rippleDelete` / `timeline.clip.trim` / `timeline.audio.setClipGain` 与既有 `timeline.intent.unrecognized`。
- 字幕零烧录，`automatic: true` 手改保护不变；不触碰音频静音 / solo 准入与 `syncLock`。
- 验证口径仅为云端 Linux Flutter Widget / Dart 测试，不宣称六端真机、付费接口或商店发行验收通过；不推送、不合 `main`。

---

## 6. T1–T5 验收标准与回归命令

测试夹具：使用带 `source` 的合法 `ProjectDocument`（参照 `test/agent_approval_diff_card_m1_test.dart:40-110`），视频轨含 `clip-v1`（0–4 s）、`clip-v2`（5–8 s），中间 4–5 s 为空隙；音频轨含至少两个音频片段。

| 编号 | 验收 | 期望 |
| --- | --- | --- |
| T1 | 播放头 6 s「在播放头切分」；播放头 2.5 s 切分；播放头 4.5 s（空隙）切分；播放头 5 s（`clip-v2` 起点）切分；`playhead == null` 切分 | `clip-v2 @ 6 s`；`clip-v1 @ 2.5 s`；`REF_NOT_FOUND` 且 dryRun 前后文档哈希不变；`SPLIT_BOUNDARY` 且零写入；保持 `clip-v1` 中点 2 s |
| T2 | 播放头 6 s「删除当前片段」；播放头 6 s「波纹删除当前片段」；两者 dryRun → 审批 → 应用 → 一步撤销 | 目标均为 `clip-v2`；前者 `timeline.clip.delete`，后者 `timeline.clip.rippleDelete` 且 `clipIds == ['clip-v2']`；应用后一次撤销完整还原文档内容 |
| T3 | 「剪掉前半段」@ 6 s；「剪掉后半段」@ 6 s；「修剪到播放头」@ 6 s | `trim edge=in, delta=1 s`；`trim edge=out, delta=-2 s`；`CAPABILITY_UNKNOWN` 且零写入 |
| T4 | 「降低音频增益 -3dB」「音量 +2.5 dB」「降低音频增益」（均命中播放头音频片段）；「增益 -80dB」；播放头未命中音频时 | `gainDb == -3.0`；`+2.5`；`-6.0`；`TOOL_SCHEMA_INVALID` 且零写入；回退第一个音频片段 |
| T5 | 静态守卫与回归：改动文件无 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `showDialog(` / `AlertDialog(` / `Color(0x` / `DateTime.now` / `Timer.`；字幕、标记、重命名、未识别意图结果与基线一致 | 全部通过 |

编码阶段命令（在 `packages/studio_editor_ui` 下，先跑新测试确认 RED，再实现至 GREEN）：

```bash
flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_timeline_routing_playhead_ag1_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/agent_timeline_routing_playhead_ag1_20261225_test.dart \
  test/agent_approval_diff_card_m1_test.dart \
  test/agent_quick_intents_undo_bar_m2_20261225_test.dart
```

`studio_agent` 路由回归（在 `packages/studio_agent` 下，只读回归，不改该包）：

```bash
dart test test/timeline_capability_router_a2_test.dart test/timeline_capability_router_a4_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

2026-12-18 五项（Group A）：

1. Undo/Redo
2. Agent 时间线路由（本切片 AG1；下一刀 AG2：无 `projectPort` 宿主（含 Web）默认片段缺 `source` 导致 `REF_NOT_FOUND` / `CLIP_NOT_FOUND`；其后评估选中片段优先与快捷芯片文案）
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组剩余规划（Group B）：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 审核修改记录

| 日期 | 版本 | 提出方 | 内容 |
| --- | --- | --- | --- |
| 2026-12-25 | R1 初稿 | 啾啾 | 基于 `322df4ad` 只读核对意图解析（`agent_approval_diff_card.dart:642-849`）与能力目录真实名称（`timeline.clip.split` / `delete` / `rippleDelete` / `trim`、`timeline.audio.setClipGain`），确定 AG1 为播放头目标解析与常用剪辑意图扩展，严格 3 文件 |
| 2026-12-25 | R1 自审 | 啾啾 | 确认「波纹删除」须先于普通删除匹配；确认 `TrimClip` 的 delta 方向（in 为正、out 为负）；确认 `playhead == null` 保持旧行为以兼容兜底调用；确认未命中时切分 / 删除不回退第一个片段；将缺 `source` 导致的 `REF_NOT_FOUND` 显式记录为 AG2；确认不触碰 X8 的 `studio_desktop_shell_app.dart` / `shell_panel_host.dart` 及 U9 / M10 / A10 / C7 在途文件；两组总清单完整保留。提请字幕导出 / 音频 / 跨端 / 美术设计 4/4 审查 |
| 2026-12-25 | R1 过审与 TDD 编码 | 啾啾 | 音频 / 跨端 / 字幕导出 / 美术设计 4/4 全票通过规划 R1（`5f384f5b`）。严格按 RED→GREEN TDD 完成编码（严格 3 文件，零新增导入）：先运行 T1–T5 确认纯 RED（`PURE_RED_EXIT_CODE=1`，T1–T4 失败、T5 通过），再修改 `agent_approval_diff_card.dart` 的 `buildAgentTimelinePlanFromIntent` 并增补 `_parseGainDbArg`。实测确认 `TimelineCapabilityRouter` 将片段边缘分割错误映射为既有 `INVALID_SPLIT`（底层代数为 `SPLIT_BOUNDARY`），T1 断言按实码口径对齐为 `INVALID_SPLIT` 且零写入。云端 Linux 实跑：`flutter analyze` 0 问题，AG1 5/5 + M1 9/9 + M2 6/6 = 20/20 全绿，`studio_agent` A2+A4 路由回归全绿（仅云端 Linux 口径）。 |
