# 事务化 Undo / Redo 与工作台历史统一 工程规划（R1）

- 日期：2026-12-24（Asia/Shanghai）
- 作者：啾啾
- 基线：`feat/studio-foundation-20261125` @ `3637085e`
- 规划分支：`jiujiu/undo-redo-transaction-plan-20261224`（隔离克隆，push 禁用）
- 性质：**纯文档规划**，只新增本文件；不含任何生产代码、测试、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/` 改动。
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试）。本 R1 需字幕导出 / 音频 / 跨端 / 美术设计四方审核同意后，才进入各切片编码。
- 对应需求：用户 `[t619u]` 第 1 项。

---

## 1. 背景与目标

用户原话要点：

> undo、redo 的能力核验，除了效果还有耗时需要确认，同时需要支持多个操作可以一步回退，尤其是像移动端一个面板的操作，在退出界面时，取消、应用的操作都可能对应大量操作的应用（注册回退，undo 可以一步还原到打开面板前）或者取消（直接回到打开面板前），所有的会导致时间线数据变化的操作都需要可以 undo、redo。

据此拆成四个可验收目标：

| 编号 | 目标 | 验收口径 |
| --- | --- | --- |
| G-1 | **效果正确**：undo 后工程内容与操作前逐字段一致（忽略 revision / 版本时钟），redo 后与操作后一致；连续 undo/redo 往返不漂移 | 内容哈希比对（去掉 `revision` 与实体 `version`） |
| G-2 | **耗时可验证**：undo / redo / 面板合并提交在给定规模下有 P50 / P95 数据与回归阈值 | 云端 Linux CPU 基准（见 U4），不冒充六端真机 |
| G-3 | **多操作一步回退 + 面板会话**：打开面板 → 多次实时修改 → **取消**直接回到打开前，且不污染 undo/redo 栈；**应用**把整段变更登记为**一条**历史，一次 undo 回到打开前，一次 redo 重做整段 | 会话前后历史深度、`canRedo` 状态、内容哈希 |
| G-4 | **全量覆盖**：所有会改变时间线数据（含工作台草稿时间线）的操作都可 undo / redo，且新增入口不能绕过历史 | 覆盖审计清单 + 自动化守卫测试（见 U3） |
| G-5 | **对齐剪映 / Adobe**：剪映移动端面板「✓ 确认 / ✕ 取消」一次确认 = 一步撤销；桌面端（Premiere / After Effects 属性面板、剪映专业版）一次拖动 / 一次面板确认 = 一步撤销；多次确认之间可逐步撤销 | 交互语义对照表（U2） |

不在本规划范围：合入 `main`；把云端 Linux 结果标成真机 / 商店验收；重启六端全量可视化用例（按用户要求等功能与美术收口后）。Web 按 t581u 降低优先级，但底座保持纯 Dart Web-safe。

---

## 2. 主线 `3637085e` 实码现状核对

### 2.1 底层持久化命令历史（已具备，单命令粒度）

| 位置 | 符号 | 现状 |
| --- | --- | --- |
| `packages/studio_store/lib/command_history.dart:4` | `CommandHistoryCursor` | 从不可变 `commands` / `revisions` / `snapshots` 重建 undo/redo 游标与深度；读取时校验链完整性（`HISTORY_INTEGRITY`） |
| 同文件 `:102` | `undoCommand` | 写入 `kind: undo` 命令；只允许撤当前 undo 顶端，否则 `UNDO_CONFLICT` |
| 同文件 `:114` | `redoCommand` | 写入 `kind: redo`；redo 恢复 undo 的 before 镜像 |
| 同文件 `:181` | `invertCommand` | 非顶端命令的字段级逆向，冲突时整体 `UNDO_CONFLICT` |
| `packages/studio_store/lib/studio_store.dart:33-40` | `commands` 表 | `payload_json`、`before_ref`、`after_ref`、`inverse_ref`；**undo/redo 本质是快照恢复**，因此一条命令无论包含多少步，undo 都是一次快照恢复 |
| `packages/studio_store/lib/studio_store.dart:500-512` | `DocumentRepository.edit` | 以 `operation.toJson()` 作为 payload 提交单条 `EditOperation` |
| `packages/studio_store/lib/studio_store.dart:479` | `rename` | 重命名走同一 `_commit` |
| `packages/studio_store/lib/studio_store.dart:26` | `schema_migrations` | 版本记录在 `schema_migrations` 表，不在新表；本规划不新增表、不改迁移 |
| `packages/studio_sdk/lib/studio_sdk.dart:276-279` | `StudioWorkspace.canUndo/canRedo` | 读 `commandHistory` |
| `packages/studio_sdk/lib/studio_sdk.dart:297/342` | `StudioWorkspace.undo/redo` | 单条命令粒度 |
| `packages/studio_sdk/lib/studio_sdk.dart:373-411` | `StudioWorkspace.edit` / `_commitImportedEdit` | 每次调用 = 一条命令 = 一步 undo |

**结论**：底层历史可靠、可持久化、重启后仍在；但它只认识「一条命令一步」，没有事务 / 复合命令概念（全仓 `studio_sdk`/`studio_store`/`studio_document` 无 `EditTransaction` / `beginEditSession`）。

### 2.2 单手势合并（已具备，但只覆盖 10 类操作、单目标）

`packages/studio_sdk/lib/edit_gesture.dart`：

- `EditGesture`（`:5`）：绑定不可变 base、writer、目标；预览只是 ghost，不入仓库。
- `_gestureTarget`（`:23-44`）：只接受 10 类：`MoveClip`、`MoveClips`、`TrimClip`、`SlipClip`、`SetClipOpacity`、`SetOpacityKeyframe`、`SetClipTransform`、`SetTransformKeyframe`、`SetClipCrop`、`SetClipColorBasic`；且一次手势只能是**同一目标**（不同 clip、不同关键帧坐标会 `GESTURE_TARGET_MISMATCH`）。
- `commitGesture`（`:192`）：提交为**一条**普通命令，零位移不产生命令。
- `cancelGesture`（见同文件）：丢弃 ghost，仓库不变。
- UI 接入：`studio_editor_ui/lib/pointer_timeline.dart:281/385`、`edit_gesture_controls.dart`、`multi_move_controls.dart`。

**结论**：手势是「单操作、单目标、多次预览 = 一条命令」，可以作为面板会话的基础，但**不支持一个面板里混合多种操作、多个片段、多个属性**。

### 2.3 `EditOperation` 清单（实测 72 个）

`packages/studio_document/lib/edit_algebra.dart:25` 定义 `sealed class EditOperation`。全仓非测试代码中 `extends EditOperation` 共 **72** 处：

- 片段与时间线：`SplitClip`、`MoveClip`、`MoveClips`、`DeleteClip`、`TrimClip`、`SlipClip`、`RollCut`、`SlideClip`、`RippleDeleteClips`、`RippleTrimClip`、`LiftClips`、`PasteClips`、`GroupClips`、`UngroupClips`
- 轨道：`AddTrack`、`RemoveTrack`、`SetTrackState`、`SetVisualTrackMuteSolo`、`SetAudioTrackState`
- 画面属性与关键帧：`SetClipOpacity`、`SetOpacityKeyframe`、`RemoveOpacityKeyframe`、`SetClipTransform`、`SetTransformKeyframe`、`RemoveTransformKeyframe`、`SetClipCrop`、`SetClipColorBasic`、`SetRasterEffectKeyframe`、`RemoveRasterEffectKeyframe`（仅 crop / colorBasic）
- 转场：`SetDissolve`/`RemoveDissolve`、`SetLumaWipe`/`RemoveLumaWipe`、`SetPushTransition`/`RemovePushTransition`、`SetSlideTransition`/`RemoveSlideTransition`、`SetWipeTransition`/`RemoveWipeTransition`、`SetDipToColorTransition`/`RemoveDipToColorTransition`、`SetIrisWipeTransition`/`RemoveIrisWipeTransition`、`SetClockWipeTransition`/`RemoveClockWipeTransition`、`SetZoomTransition`/`RemoveZoomTransition`
- 变速 / LUT：`SetSpeedCurve`、`RemoveSpeedCurve`、`SetFileLut`、`RemoveFileLut`
- 音频：`SetClipGain`、`SetGainKeyframe`、`RemoveGainKeyframe`、`SetMasterAudio`、`SetAudioBusRoutes`、`ExtractAudioClip`、`LinkAudioVideo`、`UnlinkAudioVideo`、`AppendAudioAsset`
- 字幕 / 标记：`SetCaptions`、`SetCaptionMotion`、`ExplicitSourceCaptionCrop`、`SetMarkers`
- 素材 / 代理：`AppendVideoAsset`、`AppendAudioAsset`、`AttachPreviewProxies`、`DiscardPreviewProxies`
- 嵌套 / 其他：`MakeCompound`、`UpgradeNest`、`CommitNestedWriteback`、`SetSequenceBackgroundRgba`、`RenameProject`

（合计 72，按 `rg "extends EditOperation"` 统计，排除 `test/`。）

### 2.4 缺少 `EditOperation` 的时间线数据（精确清单）

| 编号 | 数据 | 证据 | 现状 |
| --- | --- | --- | --- |
| M-1 | **clip 自有遮罩 `mask` 效果**（`blobHash` / `invert` / `enabled` / 增删） | `studio_document/lib/s5_clip_mask.dart:15` `ClipMaskSpec`、`:26` 参数键 `{blobHash, transform, invert}`、`:59` `e['type'] == 'mask'` | 预览 / 导出已支持（PEC G26/G34/G36/G38），但 72 个操作中**没有任何**创建、替换、删除、反转、启停 mask 的操作；产品代码中也没有写入 mask 效果的入口 |
| M-2 | **遮罩自身静态 `transform`** | `s5_clip_mask_transform.dart` | 同上，无操作 |
| M-3 | **遮罩自身 `transform` 关键帧** | `s5_clip_mask_keyframes.dart:27-51` | 同上，无操作（`SetRasterEffectKeyframe` 只接受 crop / colorBasic） |
| M-4 | **字幕样式效果 `textStyle`**（`styleEffectId` 指向的 effect） | `project_semantics.dart:481`、`resource_closure.dart:78` | 无专门操作；只能随整份字幕替换（`SetCaptions`）间接变化，需在 U3 核实 `SetCaptions` 是否能完整表达样式增删改，不能则补 `SetCaptionStyle` |
| M-5 | **通用效果启停 `enabled` / 通用效果增删**（非已列类型） | `schemas/project.schema.json` `Effect.enabled` | 无通用操作；U3 逐类型核对哪些已准入类型缺编辑入口 |
| M-6 | **工作台会话片段字段 `gainDb` / `muted`** | `workbench_session.dart:1696` `setClipGain`、`:1189` `toggleMuteSelected`；`:1524-1525` 写入草稿 JSON | 只存在于工作台会话与草稿，未映射到文档 `gain` 效果；靠工作台快照栈撤销 |
| M-7 | **工作台轨道字段 `solo` / `visible` / `gainDb` / `muted` / `locked`** | `workbench_session.dart:1528-1536`、`setTrack`（`:1725`） | 同上 |
| M-8 | **工作台专业面板按片段配置 `professional.clips[clipId]`**（如 `mask`、`maskInvert`、`feather`、`lift`、`gamma`、`hue`、`inputLut`、`outputLut`、`creativeLut`、`adjustment`、`curve` 等） | `professional_workbench_controller.dart:1126-1134` `set()` → `session.commitProfessional` | 每次滑杆 `onChanged` 都直接提交并压一次撤销（`professional_workbench_panels.dart:364/375`），绕过 `EditOperation`；是否进入节目画面需 U3 逐键核对 |
| M-9 | **工作台混音 `setMixer` / `duck`** | `professional_workbench_controller.dart:1421-1431` | 同上，直接 `commitProfessional` |

> M-6～M-9 属于「工作台草稿时间线」：桌面工作台的节目画面与导出冻结采样的是 `session.professional.nleDocument`（`studio_desktop_shell_app.dart:343-345`），它由会话片段 + `professional.nleDocument` 合成（`professional_nle_adapter.dart:48-`），**不是** `StudioWorkspace` 的 SQLite 工程。因此这些数据的 undo/redo 必须纳入 G-4。

### 2.5 工作台与其他位置的独立撤销栈（精确清单）

| 编号 | 文件:行 | 栈 | 说明 |
| --- | --- | --- | --- |
| S-1 | `packages/studio_editor_ui/lib/workbench_session.dart:267-268` | `DesktopWorkbenchSession._undo/_redo`，元素 `_Snapshot`（`:154`） | **产品桌面工作台主栈**。`_pushUndo()`（`:2120`）被 20 余处调用：`commitProfessional`（`:250`）、`putMedia`（`:377`）、`relinkMedia`、`setProxyMode`（`:403`）、`setKeyframe`（`:756`）、`setPreviewStrength`（`:768`）、`splitAtPlayhead`、`deleteSelected`、`toggleMuteSelected`、`duplicateSelected`、`extractSelected`、`rateStretchSelected`、`slipSelected`、`slideSelected`、`trimSelected`、`insertClip`、`setCharacterPose`、`setClipGain`、`toggleMarker`、`setTrack`、`addTrack`、`editClip`、`trimSelectionToPlayhead`、`applyPrefab`、`removePrefab`。`undo/redo` 在 `:1902/:1908`。`restoreProjectJson`（`:1687`）与 `bindDraft`（`:1942`）会清空栈。**纯内存，不持久化；与 SQLite 命令历史无关** |
| S-2 | `packages/studio_editor_ui/lib/studio_workbench_models.dart:464-465` | `StudioWorkbenchController._undo/_redo`，`_push()`（`:1287`）共 14 处 | 另一套工作台外壳（`studio_workbench_shell.dart`），只快照轨道 / 选择 / 播放头帧 / 变换 |
| S-3 | `packages/studio_editor_ui/lib/ai_project_writeback.dart:46-47` | `MemoryProjectCommandPort._undo/_redo` | 用官方 `applyEdit` 代数，但内存快照；被 `DraftBoundProjectPort`（`draft_bound_project_port.dart:16`）用于创作草稿协同，草稿保存没有持久 undo |
| S-4 | `packages/studio_editor_ui/lib/bezier_curve_editor_card.dart:23` | 曲线编辑卡片本地 `_undo/_redo` | 卡片内部历史，外部 `track` 变化时清空 |
| S-5（局部，不一定属时间线） | `audio_loudness_limiter_panel.dart:24/50`（预设）、`preview_3d_panel.dart:25/78`（相机）、`qa_erase_workbench_panel.dart:50/148`（QA / 擦除） | 面板局部撤销 | U3 判定是否改时间线数据；改则接入统一历史，不改则保留局部并标注 |

其他相关事实：

- `professional_nle_adapter.dart:831` `_runInspectorEdit` 与另外 4 处直接 `doc.applyEdit` 在内存中计算新文档，再经 `_publish`（`:243`）→ `session.commitProfessional` → S-1 压栈。即检查器编辑虽然走了 `EditOperation` 代数，但**历史落在 S-1 内存栈**。`professional_workbench_controller.dart` 中 `commitProfessional(` 出现 130 次。
- 检查器控件（如 `inspector_basic_color_mix_controls.dart:95-128`）滑杆只改本地 state，「应用画面变换」等按钮每次点击提交一次 → 一个面板内多次「应用」= 多步 undo；面板本身**没有「取消 / 应用（整段）」会话语义**。
- 专业面板滑杆（`professional_workbench_panels.dart:364`）每次 `onChanged` 提交 → 一次拖动可产生几十步 undo。
- `AutosaveScheduler`（`studio_sdk/lib/autosave_scheduler.dart:6-34`）：2 秒空闲 / 30 秒最长 / 50 次提交触发 checkpoint；由 `_durableCommit()`（`studio_sdk.dart:136`）在每次持久提交后通知。工作台草稿保存由 `studio_desktop_shell_app.dart:272-277` 在会话变更时 `drafts.saveProject(id, session.toProjectJson())`。
- 全仓没有 undo/redo 耗时基准或阈值。

### 2.6 缺口小结

1. 没有多操作事务 / 面板会话（G-3 未做）。
2. 工作台历史与底层持久历史分裂为至少 4 套栈（S-1～S-4），草稿无持久 undo（G-1 / G-3 在工作台侧不统一）。
3. clip mask 等 M-1～M-9 未走 `EditOperation` 或未进统一历史（G-4 未做）。
4. 无耗时基准（G-2 未做）。

---

## 3. 分片规划

顺序：U1 底座事务层 → U3 覆盖审计与补齐（可与 U1 并行，依赖 U1 的事务接口做守卫）→ U2 工作台统一与面板接入 → U4 效果与耗时基准（依赖 U1–U3）。每个切片独立分支、独立 TDD、独立四方复测，4/4 后由啾啾核验合入 `feat/studio-foundation-20261125`。

### 3.1 Slice U1：底座事务层（`studio_document` + `studio_store` + `studio_sdk`）

#### 3.1.1 数据模型

- `studio_document`：新增纯数据 `CompoundEditOperation extends EditOperation`，`toJson()` 为 `{'kind': 'compoundEdit', 'transactionVersion': 1, 'label': <String>, 'steps': [<EditOperation.toJson>…]}`；`applyEdit` 对它按顺序在内存中依次应用各步，任一步拒绝则整体拒绝并返回该步错误码（不产生部分结果）。
- 不新增 SQLite 表、不改 `schema_migrations`、不改 SQLite `user_version = 9`、不改 `schemas/project.schema.json`：复合命令只是 `commands.payload_json` 里的一种新 payload。
- 历史游标兼容：`command_history.dart` 对非 `undo`/`redo` 的 payload 一律按「普通可撤销命令」入栈并清空 redo（`:82-85`），因此 `compoundEdit` **天然是一条 undo 记录**；undo/redo 仍按 `before_ref`/`after_ref` 快照恢复，一次 undo 即回到整段之前。U1 需补测试证明旧版本读取含 `compoundEdit` 的历史不会 `HISTORY_FORMAT_UNSUPPORTED`（payload 校验只要求 `kind is String`，`:54`）。
- `invertCommand` 对复合命令：按整段 before/after 字段差异做字段级逆向，或明确拒绝并返回 `UNDO_CONFLICT`；U1 二选一并写测试，默认**整段字段逆向**。

#### 3.1.2 SDK 会话接口（`studio_sdk`）

```dart
EditSession beginEditSession({required String label, required BigInt expectedRevision});
ProjectDocument previewEditSession(EditSession s, EditOperation op); // 只改内存预览文档
ProjectDocument previewEditSessionAll(EditSession s, List<EditOperation> ops);
ProjectDocument commitEditSession(EditSession s);   // 应用：一条 compoundEdit 命令
ProjectDocument cancelEditSession(EditSession s);   // 取消：丢弃预览，不写命令
ProjectDocument get editSessionPreview;             // 供预览渲染读取
bool get hasActiveEditSession;
```

语义：

| 场景 | 行为 |
| --- | --- |
| 打开面板 | `beginEditSession` 记录 base（revision + hash）与打开前的 redo 栈状态；不写库 |
| 面板内多次修改 | `previewEditSession` 在内存预览文档上应用，revision 不变，`commands` 不增加；预览渲染读 `editSessionPreview` |
| **取消** | `cancelEditSession`：丢弃预览；当前文档、revision、undo 深度、**redo 栈全部保持打开前状态**（特别要求：取消不得清空已有 redo） |
| **应用** | `commitEditSession`：若预览与 base 内容相同 → 不写命令（noDocumentChange）；否则以 base revision 为 `expectedRevision` 提交**一条** `compoundEdit`，`_durableCommit()` 一次；此后一次 `undo()` 回到打开前，一次 `redo()` 重做整段 |
| 应用时 base 已被其他写入改变 | `REVISION_CONFLICT`，会话保留，由 UI 提示重新打开或取消 |
| 会话期间调用 `edit()` / `undo()` / `redo()` / 导入 | 拒绝 `EDIT_SESSION_IN_PROGRESS`（或先隐式取消并在返回值中标明，U1 审阅时定；默认**拒绝**，避免历史交错） |
| 会话期间调用手势 | 拒绝 `GESTURE_IN_PROGRESS` / `EDIT_SESSION_IN_PROGRESS`，二者互斥 |
| 嵌套事务 | 支持一层显式子事务：`beginEditSession(parent: s)`；子事务应用 = 把步骤并入父会话预览，不单独写命令；子事务取消 = 回到子事务开始时的父预览。深度 > 1 拒绝 `EDIT_SESSION_NESTING_LIMIT`。若审阅认为不需要，可降为全部拒绝嵌套 |
| 预览中某一步被拒绝 | 该步不进入会话，返回错误码，之前的预览保留 |
| 异常 / 关闭工程 / 切换工程 | 活动会话按取消处理 |
| 崩溃 / 进程被杀 | 预览只在内存，从未写库；重启后工程 = 打开面板前的已提交状态，历史完整。**不需要**恢复日志 |
| `AutosaveScheduler` | 会话期间没有持久提交，不触发 `onDurableCommit`；若空闲计时来自更早提交而触发 checkpoint，checkpoint 记录的是已提交 head，不含预览，安全。应用后只计一次提交 |
| 保存 / 归档 | 显式保存与归档读取已提交 head，不含未应用预览；若 UI 在面板打开时触发保存，保存的是打开前状态（与取消语义一致） |

`EditGesture` 保持不变；U1 可在内部把手势视为「单目标会话」的特例，但不改其公开行为与既有测试。

#### 3.1.3 约束

- `studio_document` 与新增 SDK 代码纯 Dart，不引入 `dart:io` / `dart:ffi`（Web-safe）。
- 不改命令历史完整性校验规则，不改 `undoCommand`/`redoCommand` 的顶端校验。

### 3.2 Slice U2：工作台历史统一与面板会话接入（`studio_editor_ui`）

#### 3.2.1 统一历史门面

新增 `WorkbenchHistoryFacade`（`studio_editor_ui`，Web-safe），对 UI 暴露统一的 `canUndo/canRedo/undo/redo/beginPanelSession/preview/cancel/apply`。后端：

| 数据所在 | 后端 | 处理 |
| --- | --- | --- |
| `StudioWorkspace` SQLite 工程（官方编辑器 `studio_editor_ui.dart` 的 Undo 按钮 `:3444`） | U1 事务化命令历史 | 直接委托 |
| 桌面工作台草稿（S-1 `DesktopWorkbenchSession`） | 草稿时间线 | 方案 A（默认）：在会话内实现与 U1 同语义的**日志式历史**（记录每次提交的前后快照 + 会话分组），undo/redo 语义与 U1 一致，并随草稿持久化历史（可选，审阅定）；方案 B：把草稿时间线落到 `StudioWorkspace.openOrCreateProject(projectId: draftId)`，直接复用 U1。B 更彻底但牵动草稿保存格式与导出冻结路径，作为后续独立切片评估 |
| S-2 `StudioWorkbenchController` | 同上门面 | 改为委托门面；若该外壳已非产品入口，标注为兼容层并保持行为 |
| S-3 `MemoryProjectCommandPort` / `DraftBoundProjectPort` | 内存端口 | 实现同一会话接口（内存版 compound），协同面板接入 |
| S-4 曲线卡片本地栈 | 卡片内 | 卡片「应用」时把结果作为会话中的一步交给门面；卡片内撤销只在卡片未应用前有效 |

S-1 的 `_Snapshot` 还包含播放头、选择、吸附、面板布局等非时间线状态：统一后 undo 只恢复**时间线数据**，播放头 / 选择是否跟随恢复按剪映 / Adobe 习惯（默认不回退播放头，恢复被删片段的选择），并在测试中固定。

`putMedia`、`setProxyMode` 等素材库 / 预览模式变更：U3 判定是否属于「时间线数据变化」；属于则进历史，不属于则不再占用 undo 步。

#### 3.2.2 面板会话接入

桌面与移动端（紧凑布局 `compact_workbench_drawer.dart`、底部面板）统一：

| 面板 | 打开 | 实时修改 | 取消 | 应用 |
| --- | --- | --- | --- | --- |
| 调色（基础调色 / LUT） | 开始会话 | 滑杆实时预览，不提交 | 回到打开前 | 合并为 1 步 |
| 滤镜 / 特效 | 同上 | 同上 | 同上 | 同上 |
| 变换 / 裁剪 / 不透明度 | 同上 | 同上 | 同上 | 同上 |
| 遮罩（依赖 U3 的 mask 操作） | 同上 | 同上 | 同上 | 同上 |
| 字幕（文本 / 样式 / 动效） | 同上 | 同上 | 同上 | 同上 |
| 音频（片段增益 / 关键帧 / 主总线 / 混音） | 同上 | 同上 | 同上 | 同上 |
| 转场 / 变速曲线 | 同上 | 同上 | 同上 | 同上 |

- 移动端：面板底部「✕ 取消」「✓ 应用」，系统返回键 / 下滑关闭默认等同**取消**（若审阅认为应等同应用，按审阅结论改）。
- 桌面端：检查器中现有「应用××」按钮保留为「提交本项到当前会话」或改为实时预览；离开面板 / 切换选中片段时若会话有未应用修改，按面板规则（默认提示应用或取消，使用内嵌条而非 dialog）。
- 专业面板滑杆每次 `onChanged` 提交的问题（M-8）：改为拖动开始开会话、拖动中预览、松手应用为 1 步。

#### 3.2.3 `studio_editor_ui` 红线

- 继续使用 `package:material_ui/material_ui.dart`（当前 108 个文件使用）与 `EditingBayTokens`（66 个文件引用）；新增文件零 `package:flutter/material.dart`。
- 零新增 dialog；取消 / 应用与未保存提示用面板内嵌按钮条。
- 取消 / 应用按钮触控目标 ≥ 48×48 dp，含语义标签。
- 不改字幕烧录、视频 / 字幕轨静音准入、`SetAudioTrackState`、`syncLock` 既有规则。

### 3.3 Slice U3：全量时间线变更操作覆盖审计与补齐

1. **审计表**：枚举所有会改变时间线数据的入口，逐项标注「所属栈 / 是否经 `EditOperation` / 是否可 undo / 是否可 redo / 是否可进入会话」。范围至少包括：
   - `StudioWorkspace` 的 `edit`、`rename`、导入（视频 / 音频 / 字幕 `importCaptions` → `SetCaptions`、标记 `importMarkers` → `SetMarkers`）、peer adoption；
   - S-1 的全部 `_pushUndo` 调用点（见 2.5）；
   - `ProfessionalWorkbenchController` 的 130 处 `commitProfessional`；
   - `professional_nle_adapter` 的 5 处直接 `applyEdit`；
   - AI 写回（`EditorAiWritebackController`，`SetCaptions` / `SetMarkers`）；
   - S-2～S-5。
2. **补齐缺失操作**（`studio_document`，每项含正向应用、undo/redo 快照往返、拒绝码）：
   - M-1：`SetClipMask`（新增 / 替换 `blobHash`、`invert`、`enabled`）、`RemoveClipMask`；
   - M-2：`SetClipMaskTransform`；
   - M-3：`SetClipMaskTransformKeyframe`、`RemoveClipMaskTransformKeyframe`；
   - M-4：核实后按需 `SetCaptionStyle`；
   - M-5：核实后按需补通用启停；
   - M-6～M-9：工作台字段映射到文档操作（增益 → `SetClipGain`，轨道状态 → `SetAudioTrackState` / `SetTrackState` 等），无法映射的标注为「工作台专有字段」并保证经统一门面可 undo/redo。
   - 遮罩相关操作必须复用既有 PEC 准入规则（G26/G34/G36/G38/G49/G50/G51/G52 的拒绝码），不放宽预览 / 导出准入。
3. **自动化守卫测试**：
   - 文档层：枚举 `EditOperation` 全部子类（sealed 类可穷举），每个子类至少一条「应用 → undo → 内容等于操作前 → redo → 内容等于操作后」用例；新增子类未登记即失败。
   - 工作台层：静态扫描 `studio_editor_ui/lib` 中直接修改会话时间线字段（`_clips =`、`_tracks =`、`_professional =`、`commitProfessional(`）的位置，若不在允许名单（统一门面内部）则失败。
   - 存储层：每次 revision 递增必须对应一条 `commands` 记录（已有完整性校验），补一条测试覆盖 `compoundEdit`。

### 3.4 Slice U4：Undo / Redo 效果与耗时基准核验

- 环境：云端 Linux CPU，`dart test` / `flutter test`，固定单线程；记录 CPU 型号与 Dart 版本。**只代表云端口径，不冒充六端真机。**
- 场景：
  - B-1：100 片段（2 视频轨 + 2 音频轨），逐条编辑 200 次后连续 undo 200 次、redo 200 次；
  - B-2：500 关键帧（不透明度 / 变换 / 增益混合），随机改 200 个关键帧后 undo/redo 往返；
  - B-3：单面板 50 次连调 → 应用为 1 条 `compoundEdit`，再 undo / redo 各 1 次；对比「50 次分别提交后 undo 50 次」；
  - B-4：取消路径：面板 50 次连调后取消，测取消耗时与库写入次数（应为 0）；
  - B-5：工作台草稿 S-1 路径在统一前后的同样场景。
- 指标：每次 undo / redo / 应用 / 取消的耗时 P50 / P95 / 最大值；SQLite 文件增长；内容哈希一致性（效果）。
- 预热 5 次，采样 ≥ 50 次。
- 初始阈值（R1 提议，首轮实测后校准并记录）：单次 undo / redo P95 ≤ 50 ms（B-1/B-2），面板合并应用 P95 ≤ 80 ms（B-3），取消 P95 ≤ 10 ms（B-4）；回归阈值 = 基线 P95 × 1.5。
- 输出：`docs/studio/undo-redo/benchmark-*.md` 记录原始数据与结论。

---

## 4. TDD 测试矩阵、边界红线与风险

### 4.1 测试矩阵

| 切片 | 用例 | 断言 |
| --- | --- | --- |
| U1 | T1 会话内 3 种不同操作、2 个片段预览后应用 | `commands` 只增 1 条，`undoDepth` +1 |
| U1 | T2 应用后一次 undo | 内容哈希 = 打开前；一次 redo 后 = 应用后 |
| U1 | T3 预览后取消 | 文档、revision、undo/redo 深度、`canRedo` 与打开前一致 |
| U1 | T4 先 undo 一步产生 redo，再开面板取消 | 原 redo 仍可 redo |
| U1 | T5 预览内容与 base 相同后应用 | 不写命令 |
| U1 | T6 会话中某步被拒绝 | 返回该步错误码，预览保持上一次有效值 |
| U1 | T7 会话期间 `edit`/`undo`/`redo` | `EDIT_SESSION_IN_PROGRESS` |
| U1 | T8 base 被外部改变后应用 | `REVISION_CONFLICT` |
| U1 | T9 子事务应用 / 取消 | 并入父会话 / 回到子事务开始 |
| U1 | T10 关闭并重开数据库 | 含 `compoundEdit` 的历史可 undo/redo，重启后无未应用预览 |
| U1 | T11 会话期间 autosave 触发 | checkpoint 为已提交 head |
| U1 | T12 `invertCommand` 指向复合命令 | 按 3.1.1 选定语义 |
| U2 | W1–W7 各面板打开 → 多次修改 → 取消 / 应用（widget 测试，真实点击） | 同 T2/T3；取消 / 应用按钮 ≥ 48×48 |
| U2 | W8 专业面板滑杆拖动 | 一次拖动 = 1 步 undo |
| U2 | W9 工作台 undo 与官方编辑器 undo 语义一致 | 同一操作序列结果一致 |
| U2 | W10 草稿重开 | 历史行为按 3.2.1 选定方案 |
| U2 | W11 红线扫描 | 新增文件零 `package:flutter/material.dart`、零新 dialog |
| U3 | C1 每个 `EditOperation` 子类 undo/redo 往返 | 内容一致 |
| U3 | C2 mask 增删改 / 变换 / 关键帧 undo/redo | 内容一致，PEC 拒绝码不变 |
| U3 | C3 守卫扫描 | 绕过门面的直接写入为 0 |
| U4 | B-1～B-5 | 效果一致 + 耗时记录与阈值 |

回归：`studio_store` `command_history_test.dart`、`studio_sdk` `edit_gesture_test.dart`、`command_history_media_test.dart`、`studio_document` `field_invert_*`、`studio_editor_ui` `nle_random_undo_ui_test.dart` 全部保持通过。

### 4.2 边界红线

- 不改 SQLite `user_version = 9`、不新增表、不改 `schemas/project.schema.json`。
- 不改 `native/`、`LICENSE.core`、`docs/implementation/`。
- `studio_document` 纯 Dart Web-safe。
- 不触碰他人工作区与共享检出 `/workspace/agent-foundation-20261125`；不推送、不合 `main`。
- 不把云端结果标为真机通过；不重启六端全量用例编写。

### 4.3 风险

| 风险 | 缓解 |
| --- | --- |
| 旧版本读取 `compoundEdit` payload 的兼容性 | U1 T10 + 用 `3637085e` 的读取逻辑验证 payload 校验只要求 `kind is String` |
| 工作台草稿与 SQLite 工程是两套数据 | 先统一语义（方案 A），方案 B 单独评估 |
| `_Snapshot` 含非时间线状态，统一后 undo 行为变化 | 明确规则并固定测试；必要时保留视图状态不回退 |
| 专业面板 130 处 `commitProfessional` 改动量大 | 在 `commitProfessional` 入口统一接入会话，逐面板切换 |
| 遮罩操作与 PEC 准入耦合 | 复用既有准入函数，不新写判定 |
| 复合命令步骤多导致 payload 变大 | 快照恢复不依赖步骤重放；记录 payload 大小 |
| 取消语义与移动端返回键冲突 | 交美术设计 / 跨端审阅确定 |

---

## 5. 待四方审阅的问题

**字幕导出**
1. M-4：`SetCaptions` 是否能完整表达 `textStyle` 样式效果的增删改？若不能，是否同意补 `SetCaptionStyle`？
2. 字幕面板会话：批量改样式 / 改文本后「应用」合并为一步，取消回到打开前；ASR 结果不得覆盖手改字幕的规则在会话预览中是否需要同样生效？
3. 字幕导入（`importCaptions` → `SetCaptions`）作为一步 undo 是否符合预期？

**音频**
1. M-6/M-7/M-9：工作台片段 `gainDb`/`muted`、轨道 `solo`/`visible`/`gainDb`、混音 `setMixer`/`duck` 是否都应视为时间线数据并纳入统一历史？
2. 音频面板（增益、增益关键帧、主总线）会话的取消 / 应用语义是否会影响播放中的音频状态？
3. 视频 / 字幕轨静音准入、`SetAudioTrackState`、`syncLock` 规则在事务中保持不变，是否同意？

**跨端**
1. 复合命令 payload `compoundEdit` 不改 `user_version = 9`，跨设备同步 / peer adoption 收到该 payload 时是否需要额外处理？
2. 草稿持久化历史（方案 A）与落到 `StudioWorkspace`（方案 B）哪个更利于跨端工程互通？
3. 移动端返回键 / 下滑关闭面板默认等于取消，是否同意？

**美术设计**
1. 面板「✕ 取消 / ✓ 应用」的位置、样式、≥ 48×48 dp 触控目标，以及桌面端离开面板时的内嵌提示条样式。
2. 调色 / 滤镜 / 变换 / 遮罩 / 字幕 / 音频面板中哪些控件应实时预览、哪些保留显式「应用」？
3. undo 后是否回退播放头与选择（默认不回退播放头）？
4. 遮罩编辑入口的界面设计与 M-1～M-3 操作的对应关系。

---

## 6. 修改记录（R1）

| 日期 | 版本 | 修改内容 | 依据 |
| --- | --- | --- | --- |
| 2026-12-24 | R1 | 新建本文：核对 `3637085e` 实码（底层持久历史、`EditGesture` 10 类单目标、72 个 `EditOperation`、缺失操作 M-1～M-9、独立撤销栈 S-1～S-5），规划 U1 底座事务层、U2 工作台统一与面板会话、U3 覆盖审计与守卫、U4 效果与耗时基准，列出测试矩阵、红线、风险与四方审阅问题 | 用户 `[t619u]` 第 1 项 |
| 2026-12-24 | U1 | 完成 Slice U1 底座事务层与编辑会话先红后绿 TDD 实现（`studio_document` `CompoundEditOperation`、`studio_store` `compoundEdit` 校验与单步 undo/redo/invert、`studio_sdk` `EditSession` 会话 API），22/22 U1 新用例及核心回归全绿（云端 Linux CPU 口径） | 四方审阅 4/4 共识 |

---

## 7. Slice U1 实码落地与 RED/GREEN 证据（云端 Linux CPU 口径）

- 分支：`jiujiu/undo-redo-u1-transaction-code-20261224`（基线 `7c7a5eca`，隔离克隆，push 禁用）。
- 改动范围：严格限定在 `packages/studio_document`、`packages/studio_store`、`packages/studio_sdk` 与本文档；零改 `schemas/project.schema.json`、SQLite `user_version = 9`（无新表）、`native/`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui/`、`studio_peer_*`、`apps/` 与冻结测试。
- 纯净度：`packages/studio_document/lib/compound_edit.dart` 与 `packages/studio_sdk/lib/edit_session.dart` 均零 `dart:io` / `dart:ffi`。
- 四方审阅共识落地：
  - `CompoundEditOperation` 原子顺序求值、任一步失败零部分写入并透传原错码、嵌套扁平化、空/净零改动返回原文档（`noDocumentChange` 且保留 redo 栈）；
  - `commandHistory()` 对 `compoundEdit` payload 做 fail-closed 格式校验（`transactionVersion == 1`、`label is String`、`steps` 为含 `kind` 字符串的列表，异常返回 `HISTORY_FORMAT_UNSUPPORTED`），单条入栈支持 1 步 undo / 1 步 redo 与整段字段级 `invertCommand`；
  - `StudioWorkspace` 会话 API（`beginEditSession` / `previewEditSession` / `previewEditSessionAll` / `commitEditSession` / `cancelEditSession` / `hasActiveEditSession` / `activeEditSessionOpCount` / `editSessionPreview`）：支持 1 层嵌套子事务（深度 > 1 拒 `EDIT_SESSION_NESTING_LIMIT`），活动会话期间拒并发 `edit`/`rename`/`undo`/`redo`/`invertCommand`/`beginGesture`（`EDIT_SESSION_IN_PROGRESS`），`SetCaptions(automatic: true)` 的 `MANUAL_FIELD_LOCKED` 与轨道准入红线在 `previewEditSession` 即时生效且失败不污染上次有效预览，取消不清空已有 redo 栈且不留 `manualFields` 残留，`AutosaveScheduler` 永不持久化未提交预览。
- **RED（编码前，仅因缺失 U1 符号加载失败）**：
  - `studio_document`: `u1_compound_edit_operation_20261224_test.dart` → `+0 -1`（缺失 `CompoundEditOperation`）
  - `studio_store`: `u1_compound_command_history_20261224_test.dart` → `+0 -1`（缺失 `CompoundEditOperation`）
  - `studio_sdk`: `u1_edit_session_transaction_20261224_test.dart` → `+0 -1`（缺失 `EditSession` / `beginEditSession` 等）
- **GREEN（编码后，云端 Linux CPU 本机）**：
  - `dart analyze` 全部 7 个 U1 新增/改动源码与测试文件：`No issues found!`（0 诊断）
  - `studio_document` U1 + 回归（`edit_algebra_test.dart` + `caption_interval_edit_test.dart` + `u1_compound_edit_operation_20261224_test.dart`）：`+19 All tests passed!`（其中 U1 7/7）
  - `studio_store` U1 + 回归（`command_history_test.dart` + `transactions_test.dart` + `caption_transactions_test.dart` + `u1_compound_command_history_20261224_test.dart`）：`+30 All tests passed!`（其中 U1 6/6）
  - `studio_sdk` U1（`u1_edit_session_transaction_20261224_test.dart`）：`+9 All tests passed!`（9/9）；`workspace_test.dart` 回归全绿
- 诚实口径声明：以上所有测试与静态分析均在云端 Linux CPU 环境运行，不代表六端真机或物理声卡/沙盒验收。
