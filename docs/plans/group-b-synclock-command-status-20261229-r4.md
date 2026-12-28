# 组 B 规划：`syncLock` 命令与状态（R4）

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **负责助手**：啾啾起草（R4，待字幕导出、音频、跨端、美术设计 4/4 审核；按 `docs/studio/closed-items-assignment-20261210.md:37`，`syncLock` 归属跨端专项线）
- **基线**：`origin/feat/studio-foundation-20261125` = `f93853211d96a3c45f10c59a47bb61fcdab960c3`（R3 规划提交；产品代码仍与 `0c713755ddca37f0ba267e03c94b19d4c3a4d6c5` 一致；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`）
- **状态**：**R4，待四方审核**。只写规划，未修改产品代码。齐 4/4 同意之前不编码。
- **前置依据**：`docs/plans/HANDOFF.md`（组 B 实施顺序第 7 项）、`docs/plans/capability-planning-index-20261228-r3.md:42`（P-005 中 `syncLock` 移出 D2 由跨端单独规划）、`docs/plans/capability-d2-editorial-20261228-r2.md:18,45-47`、`docs/studio/closed-items-assignment-20261210.md:37`、`docs/adr/0128-i006-sync-lock-and-slip-invert.md`、`docs/adr/0290-s3-track-edit-availability-display.md`、`docs/studio/DEVELOPMENT-PROCESS.md`。
- **产品目标**：在产品工作台（桌面与 Web 共用的 `DesktopWorkbenchShell` / `ProTimelineEditor`）打通每条轨道的 `syncLock` 状态持久存储、可撤销切换命令与轨道头可见控件，补齐 `syncLock` 与音画链接（`linkGroupId`）、显式「允许不同步」（`includeLinks: false`）的完整行为矩阵与清晰拒绝文案，坚持「不静默破同步、零半写」合同。

---

## 一、现状核对（对照远端 `0c713755ddca37f0ba267e03c94b19d4c3a4d6c5` 源码）

### 1.1 Schema、文档核心与 NLE 引擎已具备底层合同

- **工程 Schema**：`schemas/project.schema.json:1027, 1066-1069` 已把 `syncLock` 列为轨道必填字段，类型为 `boolean`，默认 `true`。
- **文档核心（`studio_document`）**：
  - `packages/studio_document/lib/track_state.dart:10-56` 已实现 `SetTrackState(trackId, {this.locked, this.syncLock})`：至少需传一个字段（否则抛 `INVALID_TRACK_STATE`），轨道不存在抛 `TRACK_NOT_FOUND`；**轨道自身 `locked == true` 不阻挡 `SetTrackState`**（ADR 0128），锁定轨仍可被解锁或关闭 `syncLock`。
  - `packages/studio_document/lib/ripple.dart:91-95` 与 `packages/studio_document/lib/insert.dart:55-120` 约定：未传显式 `rippleTrackIds` 时，默认波纹集包含所有 `syncLock == true` 的音视频轨；若某条需平移/裁剪的非目标轨同时满足 `locked == true && syncLock == true`，整组拒绝 `SYNC_LOCKED`、零半写；若传入显式 `rippleTrackIds`，不自动扩展到其他 `syncLock` 轨；字幕轨遇到同步波纹编辑仍拒绝 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED`。
- **NLE 引擎（`studio_nle_ops`）**：
  - `packages/studio_nle_ops/lib/src/engine.dart:645-669` 的 `_rippleIds` 在 `explicit == null` 时将所有 `syncLock == true` 的 `video`/`audio` 轨纳入默认波纹集；`_requireWritable` 在 `locked == true && moving && syncLock == true` 时抛 `SYNC_LOCK_VIOLATION`（`packages/studio_nle_ops/lib/src/codes.dart:3`）。
  - `packages/studio_nle_ops/lib/src/ops.dart:172-183` 与 `packages/studio_nle_ops/lib/src/editorial_apply.dart:15-82` 中 `RippleTrimOp` 已支持 `includeLinks`（默认 `true`）与 `rippleTrackIds`；`RateStretch` 在 `!op.includeLinks && members.length > 1` 时硬性抛 `SYNC_LOCK_VIOLATION`（`engine.dart:343-345`）。
- **旧开发壳与 Agent 目录现状**：
  - 仅旧开发界面 `packages/studio_editor_ui/lib/studio_editor_ui.dart:3576-3588` 有 `CheckboxListTile` 直接发 `SetTrackState(id, syncLock: ...)`；产品主壳 `StudioDesktopShellApp` -> `DesktopWorkbenchShell`（`desktop_workbench_shell.dart:1781`）使用的是 `ProTimelineEditor`，不经过该页面。
  - `packages/studio_agent/lib/timeline_a2_capabilities.dart:420-440` 已注册结构化能力 `timeline.track.setState`（可传 `locked` 与 `syncLock`），`packages/studio_agent/lib/timeline_capability_catalog.dart:519` 只读查询也已导出 `t['syncLock']`；`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:2268-2273, 2302, 3055` 按 AG6 合同对自然语言提及「同步锁 / sync lock」保持 fail-closed。

### 1.2 产品工作台的六处实际断层

1. **`WorkbenchTrack` 缺失 `syncLock` 字段**：`packages/studio_editor_ui/lib/workbench_session.dart:181-212` 仅定义 `id`、`muted`、`locked`、`solo`、`visible`、`gainDb`，没有 `syncLock`。
2. **会话对比、序列化与恢复丢失 `syncLock`**：
   - `_tracksContentEqual`（`workbench_session.dart:621-636`）未比较 `syncLock`。
   - `toProjectJson`（`workbench_session.dart:3947-3957`）未写出 `'syncLock'`；`restoreProjectJson`（`workbench_session.dart:4018-4028`）未读取 `'syncLock'`。
   - `setTrack`（`workbench_session.dart:4376-4406`）不接受 `syncLock`。
3. **适配器硬编码 `'syncLock': true` 且 `_publish` 丢弃 `syncLock`**：
   - `packages/studio_editor_ui/lib/professional_nle_adapter.dart:359` 构造 `nleDocument` 时把所有轨道写死为 `'syncLock': true`。即便结构化能力或文档操作改写过 `syncLock`，下一次读取 `nleDocument` 会立刻被覆盖回 `true`。
   - `_publish`（`professional_nle_adapter.dart:491-505`）回写 `WorkbenchTrack` 时只读 `locked`、`muted`、`solo`，完全丢弃 `t['syncLock']`。
4. **产品控制器缺失 `syncLock` 切换命令与明确拒绝文案**：
   - `professional_nle_adapter.dart:591-662` 有 `setTrackMuteSolo`，但没有对应的 `setTrackSyncLock`（经 `doc.SetTrackState` 执行并发布）。
   - `applyNle`（`professional_nle_adapter.dart:663-687`）捕获 `StudioException` 时只输出通用文案 `NLE 约束：$e；工程未改动（无素材元数据的参考片段不可编辑）`，遇到 `SYNC_LOCK_VIOLATION` / `SYNC_LOCKED` 时无法告知用户可关闭对应轨的 `syncLock` 或解锁。
5. **产品时间线轨道头与工具栏缺失状态与显式入口**：
   - `packages/studio_editor_ui/lib/pro_timeline_editor.dart:362-409` 轨道头仅有 `M`、`S`、`L`、`Eye` 四个按钮，无法查看或切换 `syncLock`。
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:44-168`（`ProfessionalEditingToolbar`）与 `professional_nle_adapter.dart:707, 813` 的 `RippleTrimOp` 固定使用默认 `includeLinks: true`，缺少用户可显式切换的「允许不同步」开关及行为矩阵约束。
6. **纯 `syncLock` 提交的失效域过度触发风险**：
   - `workbench_session.dart:691-756` 的 `_notifyDomainsForCommitDiff` 会对去除 `captions`/`mixer`/`gainDb` 后的整个 `_professional` 做全量对比；因为 `_publish` 把 `nleDocument` 写入 `_professional`，仅改 `syncLock` 会触发 `ChangeDomain.videoEffect`（`731-745` 行），导致画面预览/代理/导出缓存无谓失效，而 `syncLock` 本身不影响任何渲染输出。

---

## 二、方案设计

### 2.1 `WorkbenchTrack` 与会话持久化（`workbench_session.dart`）

1. `WorkbenchTrack`（`181-212` 行）新增 `this.syncLock = true`、`final bool syncLock;` 并在 `copyWith` 中新增 `bool? syncLock`，与 `schemas/project.schema.json:1068-1070` 默认值 `true` 对齐。
2. `_tracksContentEqual`（`621-636` 行）增加 `x.syncLock != y.syncLock` 比较。
3. `toProjectJson`（`3947-3957` 行）每条轨增加 `'syncLock': t.syncLock`；`restoreProjectJson`（`4018-4028` 行）增加 `syncLock: t['syncLock'] as bool? ?? true`，保证旧工程 JSON 缺少该字段时无损回退为 `true`。
4. `setTrack`（`4376-4406` 行）补充可选参数 `bool? syncLock` 及无变化早退判断，保持底层会话 API 字段完整（产品轨道头 UI 统一走 `professional.setTrackSyncLock` 经文档层 `SetTrackState` 写入，见 §2.2）。
5. `bindDraft`（`4578-4625` 行）在 `boundDraftId != draftId` 切工程分支中，除既有重置外，调用 `professional.resetTransientSyncEditOptions()` 将临时编辑开关 `allowDesyncForTrim` 复位为 `false`（不跨工程残留）。
6. `_notifyDomainsForCommitDiff`（`691-756` 行）：不要用 `lastNleOp == 'SetTrackState'` 判断。`_publish` 只在传入 `operation` 时写入 `lastNleOp`（`professional_nle_adapter.dart:488`），后续没有传入 `operation` 的提交会把上一次的 `lastNleOp` 留在 `_professional` 里，单看这个字段会把后来的画面变更误判成纯 `syncLock` 变更。只忽略 `lastNleOp` 和轨道 `syncLock` 也不够：`SetTrackState` 在 `syncLock` 实际变化时会执行 `s['version'] = version(...)`（`packages/studio_document/lib/track_state.dart:52`），`_publish` 把这份文档写入 `_professional['nleDocument']`，所以序列 `version` 仍会让新旧副本不相等。改为在比较画面用的 professional 副本时，去掉 `lastNleOp`，去掉 `nleDocument` 各序列轨道上的 `syncLock`，并去掉各序列自身的 `version`，以及 `nleDocument` 顶层的 `revision`（若存在）。不要去掉复合片段定义或其它嵌套对象上的 `revision`，也不要去掉片段或效果上的 `version`。若去掉这些之后新旧副本相同，且 `clipsChanged == false`，且各轨 `muted`/`solo`/`gainDb` 未变，则不发射 `ChangeDomain.videoEffect`。片段、效果、字幕或其他真实画面字段仍有差异时，照旧发射。新会话的 `_professional` 初始为空（`workbench_session.dart:551`）。读取 `nleDocument` 时若没有已存文档，会现场合成一份（`professional_nle_adapter.dart:69-77`），但不会先存回去。第一次 `setTrackSyncLock` 发布时，存储里会新增整份 `nleDocument` 和 `trackKinds`（`professional_nle_adapter.dart:484-487`）。因此若提交前 `_professional` 没有 `nleDocument`，旧侧不能改用空 map，也不能用合成文档替换整份旧 professional。检查器 `set` / `setMany`（`professional_workbench_controller.dart:2290-2342`）可以把 `clips` 写入 professional，且不写入 `nleDocument`；提交前还可能已有 colorWheels、motion、masks 等画面配置。`importTimeline`（`professional_workbench_controller.dart:4550-4551`）也会只删掉 `nleDocument`，并可能留下其它 professional 字段。旧侧基线是提交前的 professional 副本，只在缺少 `nleDocument` 时补上编辑前 getter 合成的 `nleDocument`。同一情况下，旧侧基线的 `trackKinds` 使用与这份编辑前 getter 合成文档一致的值，即使旧 professional 里已经有不同的 `trackKinds` 也要换成这个值。`importTimeline` 只删 `nleDocument`，留下的旧 `trackKinds` 可能含有已不在当前轨道中的 id，而 `_publish` 会按本次文档的当前轨道重写 `trackKinds`（`professional_nle_adapter.dart:485-487`）。这个补全只用于本次会写入 `nleDocument` 的发布比较，不在没有写入 `nleDocument` 的其他提交上凭空补出文档差异。仅替换旧侧 `trackKinds` 不够。没有已存 `nleDocument` 时，getter 判断字幕轨只看合成空文档里的轨道 kind（`professional_nle_adapter.dart:106-109`），不看 `professional['trackKinds']`，也不看轨道 id 是否以 `C` 开头，字幕轨会被合成成 `video`。`_publish` 再按这份结果重写 `trackKinds`。因此在没有已存 `nleDocument` 时，getter 合成轨道 kind 的规则改为：若 `professional['trackKinds']` 对该轨有 `caption`、`audio` 或 `video`，用该值；否则 id 以 `C` 开头为 `caption`，以 `A` 开头为 `audio`，其余为 `video`。这样发布后的字幕轨 kind 不会被改成 `video`。旧侧基线的 `trackKinds` 取这份保留字幕轨 kind 之后的合成结果。字幕轨 kind 若仍被改写，仍算画面变更，照旧发射 `ChangeDomain.videoEffect`。不要丢掉旧侧已有的 `clips` 和其他画面键。轨道头的 `setTrackSyncLock`，以及结构化能力 `timeline.track.setState` 只改 `syncLock` 的发布，都在 `applyEdit` 之前读取该合成文档，用于补全这份旧侧基线。不要把存储里新出现的 `nleDocument` 和与该基线一致的 `trackKinds` 本身当成画面变更。补全后的旧侧与新侧，在去掉上述忽略项之后仍有差异时，照旧发射 `ChangeDomain.videoEffect`。

### 2.2 `syncLock` 切换命令与适配器贯通（`professional_nle_adapter.dart`）

1. **贯通 `nleDocument` 与 `_publish`**：
   - `professional_nle_adapter.dart:359` 将 `'syncLock': true` 改为 `'syncLock': t.syncLock`。
   - `_publish`（`491-505` 行）构造 `WorkbenchTrack` 时增加 `syncLock: t['syncLock'] as bool? ?? true`。这样无论是由轨道头按钮还是由结构化 Agent 能力 `timeline.track.setState`（经 `1994` 行 `doc.applyEdit` -> `2064` 行 `_publish`）修改 `syncLock`，都会一致回写到 `session.tracks` 与工程 JSON。
2. **新增 `setTrackSyncLock(String trackId, {required bool syncLock})`**：
   - 与 `setTrackMuteSolo`（`591-662` 行）对称，但遵循 **ADR 0128**：**不检查 `track.locked` 阻断**——已锁定轨道仍允许切换 `syncLock`。
   - 若 `session.tracks` 中找不到 `trackId`，输出 `status('TRACK_NOT_FOUND')` 且不改动工程；若 `track.syncLock == syncLock`，直接返回（无操作、不压入 Undo 栈）。
   - 构造 `doc.SetTrackState(trackId, syncLock: syncLock)`，经 `doc.applyEdit(before, op, nextVersion: ..., newId: ...)` 生成新文档后调用 `_publish(after, syncLock ? '已开启轨道同步锁（可撤销）' : '已关闭轨道同步锁（可撤销）', operation: 'SetTrackState')`。
   - 捕获 `StudioException` 时按错误码透传状态，零半写。
3. **新增临时编辑开关 `allowDesyncForTrim`（默认 `false`）**：
   - 实例字段放在 `packages/studio_editor_ui/lib/professional_workbench_controller.dart` 的 `class ProfessionalWorkbenchController` 上：`bool allowDesyncForTrim = false;`。`professional_nle_adapter.dart` 是 `extension ProfessionalNleAdapter on ProfessionalWorkbenchController`，不能声明实例字段。
   - 扩展上提供 `void setAllowDesyncForTrim(bool value)` 与 `void resetTransientSyncEditOptions()`，读写上述实例字段。该开关不写入工程 JSON，不进入 Undo。`bindDraft` 在草稿 ID 变化时调用 `professional.resetTransientSyncEditOptions()` 复位为 `false`。
   - `stepProfessional`（`707` 行）与 `commitProfessionalEdgeDrag`（`813` 行）构造 `nle.RippleTrimOp` 时显式传入 `includeLinks: !allowDesyncForTrim`。
4. **明确 `applyNle` 同步锁拒绝文案**：
   - 在 `applyNle`（`663-687` 行）中针对 `StudioException` 细分：`code == nle.syncLockViolation || code == 'SYNC_LOCKED'` 时输出 `'同步锁冲突（${e.code}）：联动或链接轨道受保护；可关闭该轨同步锁（SL）、解锁或先音画分离后重试；工程未改动'`；`code == nle.trackLocked || code == 'FIELD_LOCKED'` 时输出 `'轨道已锁定（${e.code}）；工程未改动'`；其余保留既有文案。

### 2.3 `syncLock` × `link`（链接音画）× `允许不同步` 行为矩阵

本矩阵对齐 ADR 0128、s3 与 `studio_nle_ops` / `studio_document` 既有核心合同，**不发明新代数、不静默破同步**：

| 场景 | 目标片段有 `linkGroupId` | 其他音视频轨 `syncLock` | 其他轨 `locked` | 允许不同步（`allowDesyncForTrim`） | 实际行为与错误码 |
| --- | --- | --- | --- | --- | --- |
| M1 默认波纹修剪（未锁） | 是（如 V1+A1 链接） | 开启（`true`） | 否 | 关闭（`includeLinks: true`） | 链接成员同步修剪，所有 `syncLock == true` 的音视频轨同步平移，音画保持同步 |
| M2 默认波纹修剪（他轨关同步锁） | 否（或已分离） | 关闭（`false`） | 否 | 关闭（`includeLinks: true`） | 仅目标轨发生波纹平移，`syncLock == false` 的其他轨不动 |
| M3 默认波纹修剪（联动轨已锁且开同步锁） | 任意 | 开启（`true`）且将被平移 | **是** | 关闭（`includeLinks: true`） | **整组拒绝 `SYNC_LOCK_VIOLATION`（核心文档层为 `SYNC_LOCKED`），零半写，不静默破同步** |
| M4 关闭锁定轨 `syncLock` 后再波纹修剪 | 否（或目标与锁定轨无链接） | **关闭（`false`）** | **是** | 关闭（`includeLinks: true`） | 允许先对锁定轨执行 `SetTrackState(syncLock: false)`（无需解锁）；随后波纹修剪成功，该锁定轨不动 |
| M5 显式「允许不同步」波纹修剪 | 是（V1+A1 链接） | 他轨 `false` | 否 | **开启（`includeLinks: false`）** | 仅修剪目标片段本身，不拉动其链接伙伴（产生显式允许的音画偏移）；`syncLock == false` 他轨不动 |
| M6 显式「允许不同步」但存在已锁且开同步锁的他轨 | 是 | 开启（`true`）且将被平移 | **是** | **开启（`includeLinks: false`）** | `includeLinks: false` 只忽略 `linkGroupId`，**不绕过 `syncLock`**；仍整组拒绝 `SYNC_LOCK_VIOLATION`，零半写 |
| M7 `RateStretch` 遇链接片段 | 是 | 任意 | 否 | 开启（`includeLinks: false`） | 按 `studio_nle_ops/lib/src/engine.dart:343-345` 既有合同仍拒绝 `SYNC_LOCK_VIOLATION`，须先执行「音画分离」 |
| M8 字幕轨（`caption`） | 不适用 | 可读取/切换 `syncLock` | 任意 | 任意 | `SetTrackState` 允许读写字幕轨 `syncLock`（与 schema 一致）；默认音视频波纹集不自动纳入字幕轨，显式同步编辑字幕轨仍拒绝 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED` |
| M9 显式 `rippleTrackIds`（如嵌套写回/插入） | 任意 | 其他轨为 `true` | 任意 | 不适用 | 按 ADR 0128 与 s3，显式 `rippleTrackIds` 不自动扩展到未列出的其他 `syncLock` 轨 |

### 2.4 产品时间线轨道头与专业工具栏 UI（不新增弹窗，页内完成）

- **轨道头 `SL` 按钮（`packages/studio_editor_ui/lib/pro_timeline_editor.dart:362-409`）**：
  - 在水平 `ListView` 的 `L`（锁定）与 `Eye`（显示）之间新增 `_flag('SL', track.syncLock, () => s.professional.setTrackSyncLock(track.id, syncLock: !track.syncLock), keyName: 'workbench-track-synclock-${track.id}', enabled: true)`。
  - 最小触控区域遵循现有 `_flag` 的 `kStudioMinTouchTargetSize`（48）；即使 `track.locked == true` 仍保持可点击（与 `M`/`S` 遇锁报 `FIELD_LOCKED` 明确区分）。
  - 选中态沿用现有 `_flag`：`syncLock == true` 时文字加粗，`syncLock == false` 时为常规字重（`pro_timeline_editor.dart:665-667`），不另做颜色高亮。给 `SL` 外包一层 `Tooltip`，文案为「同步锁」，避免和 `S`、`L` 混淆。不改变轨道行高度（78px）与既有按钮 key。轨道头 `headerWidth` 固定 220，五个最小宽度 48 的按钮会超出，多出的按钮走现有横向滚动。
- **工具栏「允许不同步」显式开关（`packages/studio_editor_ui/lib/professional_workbench_panels.dart:44-168`）**：
  - 在 `ProfessionalEditingToolbar` 的「入点 / 出点」之后、分隔线之前新增 `FilterChip`（key：`Key('pro-allow-desync-toggle')`，标签 `'允许不同步'`，最小触控尺寸 `EditingBayTokens.minTouch`），绑定 `selected: controller.allowDesyncForTrim`，切换时调用 `controller.setAllowDesyncForTrim(v)` 并在状态栏提示当前为「允许不同步（波纹修剪忽略音画链接）」或「已恢复同步链接（默认）」。
  - 不新增弹窗，不改变默认关闭状态。开启后沿用 `FilterChip` 的选中外观，让「允许不同步」保持可见，避免忘记开关仍开着。开关保持会话态，只在草稿 ID 变化时复位。

---

## 三、撤销 / 重做（Undo / Redo）与工程数据边界

- **纳入 Undo / Redo 且落盘工程 JSON**：`setTrackSyncLock` 经 `doc.SetTrackState` -> `_publish` -> `session.commitProfessional` 压入统一 Undo 栈；Undo / Redo 同步还原 `WorkbenchTrack.syncLock` 与 `_professional['nleDocument']` 中的 `syncLock`；`toProjectJson` / `restoreProjectJson` 完整往返每条轨的 `syncLock`，旧工程缺省字段回退 `true`。
- **不纳入 Undo / Redo 且不落盘工程 JSON**：`allowDesyncForTrim` 属于临时编辑模式开关（与 `ProfessionalEditMode`、`selectedTrimEdge` 同级），不写入工程 JSON，不压入撤销栈，切换工程时在 `bindDraft` 中复位为 `false`。
- **不触发无谓失效**：仅由 `SetTrackState` 修改 `syncLock`（未改 clips 与音频/画面/字幕内容）不发射 `ChangeDomain.videoEffect`，不清空已有预览帧或导出/代理缓存。伴随的序列 `version` 递增、文档顶层 `revision`，以及首次发布时写入的合成 `nleDocument` 与 `trackKinds`，都不算画面变更。
- **不改动既有 `InversePatch` 代数**：文档层继续沿用 `SetTrackState` 既有字段级撤销与 `restoreSnapshot` 合同（ADR 0128 / ADR 0290）。

---

## 四、平台差异（按端分别列明）

- **桌面端（macOS / Windows / Linux）**：运行 `StudioDesktopShellApp` -> `DesktopWorkbenchShell` -> `ProTimelineEditor`，全部逻辑为纯 Dart/Flutter，无 `dart:io` 新增依赖；工程保存/重开经 `toProjectJson` / `restoreProjectJson` 持久化 `syncLock`。
- **Web 端**：与桌面共用 `ProTimelineEditor`、`DesktopWorkbenchSession` 与 `ProfessionalWorkbenchController`，无 `dart:io` 依赖；草稿 JSON 持久化路径同样通过 `toProjectJson` / `restoreProjectJson` 往返 `syncLock`。
- **移动端（iOS / Android）**：共享 `ProTimelineEditor` 与 `ProfessionalEditingToolbar` 控件，新增的 `SL` 轨道头按钮与「允许不同步」开关均满足 48 的最小触控尺寸并位于可横向滚动容器中，不引发窄屏溢出；`TouchTrimPreviewOverlay`（`touch_trim_preview_overlay.dart:4`）保持只读预览合同，不篡改 `syncLock`。
- **诚实声明**：本规划若进入编码与验证，仅在云端 Linux 环境运行定向单测与 Widget 测试，不宣称 macOS、Windows、iOS、Android 真机或真实浏览器实测通过。

---

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（5 个文件：全部为修改，串行落地）

1. `packages/studio_editor_ui/lib/workbench_session.dart`：`WorkbenchTrack` 增加 `syncLock`（默认 `true`）与 `copyWith`；更新 `_tracksContentEqual`、`toProjectJson`、`restoreProjectJson`（缺省回退 `true`）、`setTrack`、`bindDraft` 复位临时开关，以及 `_notifyDomainsForCommitDiff`：比较时忽略 `lastNleOp`、轨道 `syncLock` 和序列自身的 `version`，以及文档顶层 `revision`，仅这些变化时不发 `videoEffect`。提交前还没有已存 `nleDocument` 时，旧侧基线仍是提交前的 professional 副本，只补上编辑前 getter 合成的 `nleDocument`，并把 `trackKinds` 换成与该合成文档一致的值，即使旧 map 已有不同的 `trackKinds`。不替换整份旧 professional。这个补全只用于本次会写入 `nleDocument` 的发布比较。
2. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：没有已存 `nleDocument` 时，getter 合成轨道 kind 时保留 `professional['trackKinds']` 或 `C` 前缀表示的字幕轨；`nleDocument`（`359` 行）改为 `'syncLock': t.syncLock`；`_publish`（`493-504` 行）回写 `syncLock`；新增 `setTrackSyncLock`，以及读写控制器实例字段的 `setAllowDesyncForTrim` / `resetTransientSyncEditOptions`；`stepProfessional` 与 `commitProfessionalEdgeDrag` 的 `RippleTrimOp` 传入 `includeLinks: !allowDesyncForTrim`；`applyNle` 补充 `SYNC_LOCK_VIOLATION` / `SYNC_LOCKED` / `TRACK_LOCKED` 清晰拒绝文案。
3. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：轨道头水平 `ListView` 新增 `SL` 切换按钮（`workbench-track-synclock-${track.id}`），锁定轨仍可点击。
4. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：`ProfessionalEditingToolbar` 新增默认关闭的「允许不同步」显式开关（`pro-allow-desync-toggle`）。
5. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：在 `ProfessionalWorkbenchController` 上增加实例字段 `allowDesyncForTrim`，默认 `false`。扩展不能持有实例字段，所以这个字段不能只写在 `professional_nle_adapter.dart`。

### 定向测试（1 个文件：新增）

6. `packages/studio_editor_ui/test/workbench/group_b_synclock_command_status_20261229_test.dart`（新增，覆盖 T1–T9）。

### 明确不改的文件

- 不改 `packages/studio_document/**` 与 `packages/studio_nle_ops/**`（核心 `SetTrackState`、`SYNC_LOCKED`、`SYNC_LOCK_VIOLATION`、`includeLinks`、`rippleTrackIds` 已在基线实现并有既有测试覆盖，不放宽引擎合同）。
- 不改 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（维持 AG6 自然语言对 `syncLock` 的 fail-closed 合同）。
- 不改 `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`packages/studio_editor_ui/lib/studio_workbench_models.dart`、`packages/studio_editor_ui/lib/studio_workbench_timeline.dart`、`packages/studio_editor_ui/lib/touch_trim_preview_overlay.dart`。
- 不改 `apps/studio_demo/analysis_options.yaml`。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（默认状态与切换往返）**：新会话轨道默认 `syncLock == true`；调用 `setTrackSyncLock('A1', syncLock: false)` 后，`session.tracks` 与 `professional.nleDocument` 中 `A1.syncLock` 均为 `false`，其他轨仍为 `true`；重复设置相同值无操作、不增加撤销步数；无效 `trackId` 报 `TRACK_NOT_FOUND` 且工程未改动。
- **T2（锁定轨仍可切换 `syncLock` — ADR 0128）**：将 `A1` 设为 `locked: true` 后，点击 `workbench-track-synclock-A1` 仍可将 `syncLock` 在 `true`/`false` 间切换，不报 `FIELD_LOCKED`；同时 `M`/`S` 按钮仍按既有规则报 `FIELD_LOCKED`。
- **T3（Undo / Redo 与工程 JSON 往返兼容）**：切换 `syncLock` 后 `undo()` 恢复原值、`redo()` 再次生效；`toProjectJson` 写出 `syncLock`、`restoreProjectJson` 完整还原；恢复缺少 `syncLock` 字段的旧工程 JSON 时默认回退 `true`。
- **T4（矩阵 M3/M4：波纹修剪与锁定同步锁）**：
  - M3：`A1` 为 `locked: true, syncLock: true` 且有后续片段时，在 `V1` 执行波纹修剪整组拒绝 `SYNC_LOCK_VIOLATION`、零半写、状态栏输出明确同步锁冲突提示。
  - M4：不解锁 `A1`，仅关闭 `A1` 的 `syncLock: false` 后，再在 `V1` 执行波纹修剪成功，`V1` 后续片段平移而 `A1` 保持不动。
- **T5（矩阵 M5/M6：显式「允许不同步」与 `linkGroupId`）**：
  - 默认关闭 `allowDesyncForTrim` 时，对已链接的 `V1` 片段执行波纹修剪，链接伙伴 `A1` 一起修剪。
  - 显式开启 `pro-allow-desync-toggle`（`allowDesyncForTrim = true`）且他轨 `syncLock == false` 时，仅修剪 `V1` 片段，不拉动 `A1` 链接伙伴。
  - 开启 `allowDesyncForTrim = true` 但存在 `locked: true, syncLock: true` 且将被平移的轨道时，仍整组拒绝 `SYNC_LOCK_VIOLATION`，零半写。
- **T6（切工程复位临时开关）**：开启 `allowDesyncForTrim = true` 后调用 `bindDraft` 切换到另一草稿，`allowDesyncForTrim` 自动复位为 `false`。
- **T7（结构化 `SetTrackState` 持久化不再被覆盖）**：通过 `doc.applyEdit(..., SetTrackState('A1', syncLock: false))` 并经 `_publish` 发布后，再次读取 `professional.nleDocument` 时 `A1.syncLock` 保持 `false`（不再被硬编码 `true` 冲掉）。
- **T8（纯 `syncLock` 变更不误触发 `ChangeDomain.videoEffect`）**：仅切换 `syncLock` 时，监听 `projectChanged` 断言不发射 `ChangeDomain.videoEffect`。覆盖两种起点：此前 `_professional` 尚未写入 `nleDocument`，以及已经写入 `nleDocument`。尚未写入的起点要同时覆盖空的 `_professional`，以及没有 `nleDocument` 但仍有 `clips` 或其他画面字段的 professional map，包括 `importTimeline` 删掉 `nleDocument` 之后的情况。其中要包含字幕轨：导入后留下的 `trackKinds` 将该轨记为 `caption` 时，纯 `syncLock` 切换后该轨仍为 `caption`，且不发射 `ChangeDomain.videoEffect`。另做对照：真实改了画面内容的提交仍发射 `ChangeDomain.videoEffect`。
- **T9（轨道头与工具栏 Widget 交互与触控尺寸）**：渲染 `ProTimelineEditor` 与 `ProfessionalEditingToolbar`，断言 `workbench-track-synclock-V1` / `A1` 与 `pro-allow-desync-toggle` 存在、尺寸 ≥ 48、点击后状态与视觉选中态同步更新。

---

## 七、明确不做与共同约束

- 中立时间线导入 `importTimeline`（`professional_workbench_controller.dart:4553-4555`）重建轨道时只带 `id` 和 `locked`。`syncLock` 加入后该路径保持默认 `true`。现有导入本来也会丢掉 `muted`/`solo`。本轮不改这条导入路径。

- 不打开自然语言 Agent 自动改写 `syncLock`（维持 AG6 fail-closed 规则；若审稿方认为应在本轮开放自然语言路由，请在 R4 审核中提出）。
- 不放宽 `studio_nle_ops` 中 `RateStretch` 的 `!includeLinks` 拒绝合同，不自动扩展显式 `rippleTrackIds`，不开放字幕轨自动波纹同步（维持 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED`）。
- 不接线 `timeline.audio.appendAsset`（以及 `timeline.clip.paste`、`timeline.nest.commitWriteback`）。
- 不新增弹窗；所有控件在轨道头与现有专业编辑工具栏页内完成。
- 不启动已暂停的组 A 第 5 项全量测试和组 B 第 4 项六端全量可视化交互测试。
- 不提交、不推送 `apps/studio_demo/analysis_options.yaml`。
- 不合入 `main`；4/4 审核通过并实现验证后仅推到 `feat/studio-foundation-20261125`。

---

## 八、诚实边界

- 本文件仅基于远端 `origin/feat/studio-foundation-20261125`（`0c713755ddca37f0ba267e03c94b19d4c3a4d6c5`）的静态源码核对起草，属于待审规划，不是已实现能力。
- 编码完成后仅在云端 Linux 环境运行定向单测、Widget 测试与静态分析；macOS / Windows / iOS / Android 真机与真实浏览器均无实测证据，不宣称真机验收通过。
- 待审确认点（供四方 R4 审核）：① 轨道头按钮标签使用 `SL` 是否符合美术设计与窄屏可读性；② 工具栏「允许不同步」开关在每次波纹修剪后是否需要自动复位为关闭（本稿暂定保持会话态、仅切工程复位）；③ `ProTimelineEditor` 轨道头 `L`（锁定）按钮当前走 `s.setTrack(locked: ...)` 而非 `doc.SetTrackState`，本稿保持 `L` 按钮不动以避免扩大变更面，仅新加的 `SL` 走 `professional.setTrackSyncLock`（`doc.SetTrackState`）。
