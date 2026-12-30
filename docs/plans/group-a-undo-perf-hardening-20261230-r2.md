# 组 A 补强规划（一）：Undo / Redo 漏点与热路径深拷贝治理（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方审核**。只写规划，未修改产品代码。须经 **字幕导出、音频、跨端、美术设计 4/4** 全部审核同意后方可进入编码与测试阶段。不合入 `main`。
- **相对 R1**：R1 为远端 `592ed259dd03539bbd1460c3855868bec5df10a0` 的 `docs/plans/group-a-undo-perf-hardening-20261230.md`。四方均不同意 R1，共提出 4 类必须修改。本 R2 逐条闭合：
  1. **T7 与混音面板边界一致**：`_mixer` 构建时仍会调用 `audioBuses` / `trackBusId` / `masterAudioBusId`（经 `nleDocument`）和 `mixerAutomationRows`（经 `_storedNleJson`），整个 `ProfessionalInspector(tab: '混音')` 还挂载读取 `nleDocument` 的 `InspectorAudioGainKeyframeControls`。本切片仍不改 `nleDocument` / `_storedNleJson`，顺手把纯原语读取 `mixerTwoPassEnabled` / `mixerTwoPassTargetLufs` / `mixerTwoPassCeilingDbTp`（`professional_workbench_controller.dart:2900-2915`）一并改读 `professionalPanelPreview`，并将 T7 收紧为验证本切片改动路径（`isAudioTrack`、`mixerTwoPass*`、`mixer`/`ducking` 读取）不再额外深拷贝，不再断言整个混音面板构建增量为 0。
  2. **满栈下 `splitAllAtPlayhead` 保留原选区**：`workbench_session.dart:4834-4847` 原来用长度增长判断是否入栈，满栈裁剪后长度不变会跳过写回。改为用非长度判断（单调追加计数或栈顶引用变化），并在 T5 增加满栈 `splitAllAtPlayhead` 后 `undo()` 恢复原选区的用例。
  3. **滑块手势中断安全收尾**：不在 `dispose()` / `didUpdateWidget()` / 重建期间同步调用 `endSliderGesture()`（会触发 `notifyListeners()` 导致 Flutter 树锁定异常），改为记下持有的旧 `session` 与活跃滑块键并在 `scheduleMicrotask` 中收尾；同时覆盖父控件未销毁但单个滑块因 `controls` 切为 `false`、`session` 切换、LUT 移除或预制件变化而消失的场景。
  4. **T3 前提与 T2/T5 口径补清**：T3 明确关键帧滑块「拖回原值不增加 `undoDepth`」以播放头原本已有该通道关键帧为前提（LUT 强度改的是已有 `previewStrength`，无此限制）；T2 改称「结构非法/缺字段的工程 Map」；T5 明确断言超限时丢弃最旧条目。
- **源码基线**：`5b010a2e1105d5f6f605f38c53cb38878c4959c3`（组 B 关键帧行测试提交）。起草时本地 `/tmp/agent-repo` 检出的 `origin/feat/studio-foundation-20261125` 顶端为 `3978b6024ba98f2bae935ad08e0eed240661c6c8`（只更新 `docs/plans/HANDOFF.md`），相对 `5b010a2e` 的 `packages/` 与 `apps/` 没有变化，本文所有行号均按 `5b010a2e` 的文件内容核对。`main` 保持 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。
- **任务来源**：用户要求「Undo / Redo 是所有会导致时间线数据变化的编辑操作，都需要支持的，另外还需要注意耗时情况；后台任务中心，也是长耗时任务都需要支持的」。此前只读全仓核查列出的 Undo / Redo 漏点、历史栈无上限和热路径整树深拷贝，由本规划（一）处理；后台任务中心漏接的长耗时任务留作下一份独立规划「组 A 补强（二）」。

---

## 一、现状核对（对照 `5b010a2e1105d5f6f605f38c53cb38878c4959c3`）

### 1.1 自动保存恢复的撤销前快照抓晚了

1. `restoreProjectJson` 定义于 `packages/studio_editor_ui/lib/workbench_session.dart:4275-4631`；`restoreProjectJsonUndoable`（`4264-4273`）以 `undoable: true` 转调它。产品入口是 `ProfessionalWorkbenchController.restoreAutosaveRecord`（`packages/studio_editor_ui/lib/professional_workbench_controller.dart:7642-7664`，在 `7655` 调用 `session.restoreProjectJsonUndoable`），界面入口是 `packages/studio_editor_ui/lib/phase6_workbench_panels.dart:1189`。
2. 所有校验失败的 `return false` 都在改写会话字段之前：片段校验 `4298-4313`、预制件校验 `4334-4345`、入出点 `4368-4370`、强度/关键帧/标记/轨道增益 `4372-4384`、媒体 id 重复 `4559-4561`。`loadedProfessional` 在 `4562-4564` 由 `jsonDecode(jsonEncode(...))` 生成，若抛出则由 `4629-4630` 的 `catch` 返回 `false`，此时尚未改写字段。
3. 但 `4565-4570` 先覆盖 `_professional`、`keyframes`、`previewStrength`、`_media`、`_captionSidecars`、`_fontRefUris`，`4571-4579` 写 `lastMigrationReport`，之后 `4580-4581` 才执行 `preRestoreSnap = undoable ? _snap() : null` 与 `preRestoreFp = undoable ? _panelEditFingerprint() : null`。
4. `_Snapshot`（`313-352`）保存 `professional`、`keyframes`、`previewStrength`、`media`、`captionSidecars`、`fontRefUris`；`_snap()`（`5158-5176`）深拷贝 `_professional`；`_restore`（`5189-5211`）恢复这些字段。`_panelEditFingerprint`（`3283-3316`）基于 `toProjectJson()`，而 `toProjectJson` 包含 `professional`（`4183`）、`media`（`4184`）、`captionSidecars`（`4185-4194`）、`fontRefUris`（`4195-4200`）、`keyframes`（`4208`）。
5. **后果**：撤销前快照里的这 6 个字段已经是恢复后的值。若自动保存快照只改了这些字段（例如只改了专业参数、关键帧、媒体、字幕侧车或字体引用），`4597-4598` 的前后指纹相同，恢复根本不记入撤销栈；若同时改了片段等后续字段，会记 1 步，但 `undo()` 只能还原片段等字段，这 6 个字段停在恢复后的值。
6. `undoable` 分支 `4596-4609`：有活动面板会话时写入 `active.localUndo` 并清 `active.localRedo`，否则写入 `_undo` 并清 `_redo`，然后 `_notifyHistoryRestored()`。非 `undoable` 分支 `4610-4626` 重置 `keyframesExpanded = false`（`4611`）、清撤销/重做栈，并按 `_skipNextSyncRestoreCancel` 决定是否取消旧工程任务。`undoable: true` 不重置 `keyframesExpanded`。

### 1.2 默认实时预览关键帧滑块逐次入栈

1. `packages/studio_editor_ui/lib/default_workbench_live_preview.dart:273-286` 的关键帧 `Slider`（键 `default-keyframe-${channel.name}`，`274`）只有 `onChanged: (v) => s.setKeyframe(channel, v)`（`285`），没有 `onChangeStart` / `onChangeEnd`。该控件由 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1647-1650` 以 `controls: true` 挂载。
2. `DesktopWorkbenchSession.setKeyframe`（`workbench_session.dart:2907-2916`）每次调用都先 `_pushUndo()`（`2909`），再在当前播放头时间替换同通道关键帧（`2910-2914`）。拖动一次滑块会产生几十步撤销。
3. 同一文件的 LUT 强度滑块 `default-lut-strength`（`186-190`）同样只有 `onChanged: s.setPreviewStrength`，而 `setPreviewStrength`（`2919-2924`）每次也 `_pushUndo()`（`2921`）。
4. 既有滑块手势合并机制可直接复用：`ProfessionalWorkbenchController.beginSliderGesture`（`professional_workbench_controller.dart:823-830`）在没有面板会话时 `beginPanelSession(label: 'slider:$key')` 并置 `_sliderOwnsSession = true`（`684`），已有面板会话时改为 `beginPanelLocalGroup()`；`endSliderGesture`（`832-839`）对应 `applyPanelSession()` 或 `endPanelLocalGroup()`。混音滑块已这样接线（`professional_workbench_panels.dart:818-821`）。
5. `applyPanelSession`（`workbench_session.dart:3421-3444`）在指纹与基线相同时返回 `false` 且不入栈，否则把面板基线作为 1 步写入 `_undo` 并清 `_redo`。`endPanelLocalGroup`（`3243-3257`）只在指纹变化时向 `localUndo` 追加 1 步。`_pushUndo`（`5143-5156`）在 `active.inLocalGroup` 时不追加。
6. 字幕文本框：`_SyncedCaptionTextField`（`professional_workbench_panels.dart:2034-2087`）的 `TextField` 在 `2080-2085` 把 `onChanged` 直接接到回调；主字幕 `1259-1264` 接 `c.setPrimaryCaptionText`（`professional_workbench_controller.dart:4295-4300`，内部 `setMany`），副字幕与语言 `1291-1308` 接 `c.set(...)`（`2290-2317`）。没有面板会话时每次 `onChanged` 经 `commitProfessional` 记 1 步；移动端抽屉会自动开启面板会话（`openMobileDrawerSession`，`professional_workbench_controller.dart:730-742`），此时写入属于面板预览。

### 1.3 历史栈没有上限

- `_undo` / `_redo`（`workbench_session.dart:835-836`）与面板局部栈 `_PanelSessionState.localUndo` / `localRedo`（`253-266`，字段在 `265-266`）都是无上限列表。仓库中不存在 `_panelLocalUndo` 之类的其他名字，也没有任何历史上限常量。
- 追加点：`_pushUndo` `5149`、`5154`；`runEditTransaction` `3356`、`3361`；`applyPanelSession` `3431`；`endPanelLocalGroup` `3251`；`restoreProjectJson` 的 `undoable` 分支 `4601`、`4605`；`undo()` 向 `_redo` 追加 `4853`；`redo()` 向 `_undo` 追加 `4866`；`panelLocalUndo` / `panelLocalRedo` `3263`、`3274`。
- 每个快照都深拷贝 `_professional`（`5159`），`undo()` / `redo()` 各再经 `_snap()` 与 `_restore` 深拷贝一次（`4853-4854`、`4866-4867`、`5190`）。栈无限增长会让内存随编辑次数线性增长。
- 构造函数 `DesktopWorkbenchSession`（`521-527`）目前只有 `playbackMonotonicClockUs` 与 `osClipboardAdapter` 两个可选参数。

### 1.4 热路径只读整树深拷贝

1. `professionalData`（`workbench_session.dart:566-569`）每次读取 `debugProfessionalJsonRoundTrips++` 并做一次 `jsonDecode(jsonEncode(_professional))`。`professionalPanelPreview`（`574`）直接返回 `_professional`，不计数、不拷贝。`ProfessionalWorkbenchController.data`（`professional_workbench_controller.dart:2275`）就是 `session.professionalData`。
2. `trackKindFor`（`professional_nle_adapter.dart:594-602`）在 `595` 读 `data['trackKinds']`；未命中时在 `599` 调 `isAudioTrack`。`isAudioTrack`（`professional_workbench_controller.dart:2607-2612`）在 `2608` 读 `data['trackKinds']`。两者都只读字符串或判断键是否存在，不修改也不向调用方暴露 Map。
3. `ProTimelineEditor` 通过 `ListenableBuilder(listenable: widget.session)`（`pro_timeline_editor.dart:245-247`）在每次会话通知时重建；轨道标题在 `406` 与 `408` 各调用一次 `s.professional.trackKindFor(track.id)`。默认工程 `_professional = {}`（`560`），没有 `trackKinds`，因此每次 `trackKindFor` 读 2 次 `data`；默认 V1、A1 两条轨道每次重建共 8 次整树深拷贝。折叠与展开都一样，因为这段代码与 `keyframesExpanded` 无关。`scrubTo`（`workbench_session.dart:3615-3625`）与播放推进都会 `notifyListeners()`，所以擦洗和播放期间每次播放头变化都会重建并产生这些拷贝。关键帧行收集器已只读 `professionalPanelPreview`（`registered_keyframe_rows.dart:239`）。
4. 混音面板 `_mixer`（`professional_workbench_panels.dart:796-833`）：`801` 对每条轨道调用 `c.isAudioTrack`，`802-803` 再读 `c.data['mixer']`；`1069` 再读一次 `c.data['mixer']`；`1048`、`1052`、`1056` 也调用 `c.isAudioTrack`；`1000` 读 `c.data['ducking']`。节目监视器 `program_compositor_monitor.dart:660` 也调用 `isAudioTrack`。
5. `nleDocument`（`professional_nle_adapter.dart:70-403`）在 `71`、`73` 各读一次 `data`，即每次读取 2 次整树深拷贝。它在 `75` 只做浅拷贝 `Map<String, dynamic>.from(stored)`，随后会原地修改嵌套结构：`176` `assets.add(asset)`、`178` 向 `rights` 追加、`199` 与 `218` 修改 `streams`、`221` 改写 `existingStream['duration']`、`391` 替换 `seq['tracks']`。`data` 返回的深拷贝正是这些原地修改的隔离层。

### 1.5 既有测试期望（不得破坏）

- `packages/studio_editor_ui/test/group_a_step1_undo_panel_20261228_test.dart:628-651`：T6 自动保存恢复可撤销、可重做，指纹 `_fp`（`18-37`）来自 `toProjectJson()`。
- `packages/studio_editor_ui/test/group_a_step3_t22_t23_workbench_20261228_test.dart:195-198`：`restoreProjectJsonUndoable` 不取消后台任务、不递增 `projectGeneration`。
- `packages/studio_editor_ui/test/workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart:577-583`：`undoable: true` 保留 `keyframesExpanded`，非撤销恢复重置为 `false`。
- `packages/studio_editor_ui/test/default_workbench_live_preview_m31_20261226_test.dart:135-142`：直接调用 `opacitySlider.onChanged!(0.65)` 后立即断言 `previewValue` 已更新；`179-186` 断言滑块高度 `>= 48dp`。
- `packages/studio_editor_ui/test/group_a_step1_undo_panel_20261228_test.dart:194-203`：直接调用 `setKeyframe` 后 1 步撤销、重做。
- 字幕文本框：`packages/studio_editor_ui/test/capability_d6_caption_20261228_test.dart:340-344` 与 `packages/studio_editor_ui/test/inspector_grouping_caption_i18n_20261219_test.dart:209-211` 在 `enterText` 后立即断言会话中的字幕文本已更新。
- `packages/studio_editor_ui/test/u8b_wire3_desktop_session_slider_preview_20261225_test.dart:7-26,56-75` 断言手势内不增加 `debugProfessionalJsonRoundTrips`；`77-85` 断言面板会话外 `set` 仍深拷贝并记撤销。
- `packages/studio_editor_ui/test/workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart:432-456`：收集器不增加计数；展开相对折叠 `expandedDelta <= collapsedDelta`。
- 历史深度：`packages/studio_editor_ui/test/undo_redo/u4_workbench_draft_benchmark_20261224_test.dart:114-134` 连续 50 次编辑后按 `undoDepth` 全部撤销并比对哈希；组 A 第一步 T8 基准（`group_a_step1_undo_panel_20261228_test.dart:688-788`）每次编辑后立即撤销/重做。检索到的 `undoDepth` 精确断言最大为 3。

---

## 二、方案设计

### 2.1 修复 `restoreProjectJson(undoable: true)` 的晚快照

1. 在 `loadedProfessional` 生成之后（现 `4564` 之后）、第一次改写会话字段（现 `4565` `_professional = loadedProfessional`）之前，插入：
   - `final preRestoreSnap = undoable ? _snap() : null;`
   - `final preRestoreFp = undoable ? _panelEditFingerprint() : null;`
   并删除 `4580-4581` 的原声明。
2. 不变量：
   - 所有校验失败的 `return false` 与 `loadedProfessional` 解析异常都发生在新插入点之前，因此失败的恢复不改状态、不抓快照、不入撤销栈。
   - `undoable: false` 时不抓快照，行为不变。
   - `4596-4626` 的入栈分支、面板局部栈分支、`undoable: true` 保留 `keyframesExpanded`、非撤销分支重置与后台任务取消逻辑全部不改。
   - `lastMigrationReport` 不在 `_Snapshot` 中，撤销不恢复它；本切片不改变这一点。
3. 结果：只改变 `_professional` / `keyframes` / `previewStrength` / `_media` / `_captionSidecars` / `_fontRefUris` 的可撤销恢复也记 1 步；`undo()` 还原全部字段，`redo()` 重新应用恢复后的内容。

### 2.2 默认实时预览滑块按手势合并为 1 步

1. 在 `default_workbench_live_preview.dart` 的三个通道关键帧 `Slider`（`273-286`）上增加：
   - `onChangeStart: (_) => s.professional.beginSliderGesture('default-keyframe-${channel.name}')`
   - `onChanged: (v) => s.setKeyframe(channel, v)` 保持不变，拖动中实时更新预览。
   - `onChangeEnd: (_) => s.professional.endSliderGesture()`
2. LUT 强度滑块 `default-lut-strength`（`186-190`）属于同一控件、同一类逐次入栈问题，按同样方式接入 `beginSliderGesture('default-lut-strength')` / `endSliderGesture()`，`onChanged: s.setPreviewStrength` 不变。
3. 语义：
   - 没有面板会话时，手势自建一个 `slider:` 面板会话；拖动中的每次 `setKeyframe` 只进入面板局部栈，松手时 `applyPanelSession()` 把整次拖动合并为全局 1 步，撤销回到拖动前的值。
   - 已有面板会话时（例如移动端抽屉会话），改为局部组，松手时最多向 `localUndo` 追加 1 步。
   - 拖回原值或没有变化时，`applyPanelSession` / `endPanelLocalGroup` 不入栈，并保留原有重做栈。
   - 直接调用 `onChanged` 而不经过 `onChangeStart`（既有 m31 T3 的调用方式）时，没有手势，行为与现在相同：立即更新并按原规则记撤销。
   - 直接程序调用 `setKeyframe(...)` / `setPreviewStrength(...)` 不经过滑块，仍每次记 1 步。
   - `setKeyframe` 本身不改，包括它对非有限值直接返回、以及对相同值仍入栈的既有行为。
4. 手势中断与防树锁定异常：在 `_DefaultWorkbenchLivePreviewState` 记录本控件正在进行的滑块键 `_activeSliderKey` 与对应的 `_activeSliderSession`（只收尾本控件开始的手势，重复收尾安全幂等）：
   - `dispose()`：若存在未结束手势，先清空本地标记，再通过 `scheduleMicrotask` 在微任务中调用旧 `session.professional.endSliderGesture()`，避免在组件树锁定期间同步触发 `notifyListeners()` 导致外层监听 `setState` 报错。
   - `didUpdateWidget()`：若 `widget.session != oldWidget.session` 或 `!widget.controls` 且存在未结束手势，同样清空本地标记并经 `scheduleMicrotask` 结束旧 `session` 的手势。
   - 单个滑块在父控件仍挂载时消失（例如拖动 `default-lut-strength` 期间 LUT 被移除，或预制件/控制态变化导致当前活跃滑块不再渲染）：`build()` 检测到 `_activeSliderKey` 对应滑块本帧未挂载时，清空本地标记并经 `scheduleMicrotask` 结束对应 `session` 的手势。
5. 不改滑块外观、键名与 `>= 48dp` 触控高度。

### 2.3 字幕文本框：本切片不改，明确边界

- `_SyncedCaptionTextField` 每次 `onChanged` 立即写入会话。既有测试在 `enterText` 后立即断言文本已写入（见 1.5），`enterText` 不会触发失焦或提交动作。若改为按焦点或提交合并，这些测试会失败。
- 因此字幕文本框保持现状：桌面端没有面板会话时，每次 `onChanged` 仍是 1 步撤销；移动端抽屉会话内的输入在应用面板时合并。按输入合并字幕编辑需要单独设计（例如在不改变 `onChanged` 即时写入的前提下，用焦点获得/失去界定一组输入），并同时复核上述测试，留作后续独立规划，不在本切片修改 `professional_workbench_panels.dart` 的字幕文本框。

### 2.4 历史上限

1. 新增 `static const int defaultMaxHistoryEntries = 100;`，构造函数新增可选命名参数 `int maxHistoryEntries = defaultMaxHistoryEntries`，保存为只读字段 `maxHistoryEntries`。`maxHistoryEntries < 1` 时抛 `ArgumentError`。
2. 新增私有方法，在每次向 `_undo`、`_redo`、`localUndo`、`localRedo` 追加之后，若长度超过 `maxHistoryEntries`，从列表头部移除最旧的条目，直到长度等于上限。1.3 列出的全部追加点都经过该方法。
3. 不变量：
   - 上限不小于 100 时，既有测试的历史深度（最多 50 次连续编辑）不受影响。
   - `runEditTransaction` 失败回滚按 `undoLen` 截断 `_undo`（`3338-3340`）；截断只会让栈变短，与上限裁剪不冲突。
   - `splitAllAtPlayhead`（`workbench_session.dart:4834-4847`）不得再用 `_undo.length > undoLenBefore` 或 `active.localUndo.length > localUndoLenBefore` 判断 `splitAtPlayhead()` 是否入栈（栈满裁剪时长度不变，会导致写回原选区 `before` 被跳过）。改为使用单调递增的追加计数（`_undoPushSeq` / `active.localUndoPushSeq`）或比对栈顶快照对象引用（`!identical(...)`），确保满栈时依然把原选区 `before` 写回新追加的栈顶快照。
   - 清空历史的路径（非撤销恢复、`bindDraft`）不变。
4. 上限只限制保留的步数，不改变单步快照仍深拷贝 `_professional` 的事实。

### 2.5 只读路径改读 `professionalPanelPreview`

1. `trackKindFor`（`professional_nle_adapter.dart:595`）与 `isAudioTrack`（`professional_workbench_controller.dart:2608`）改为读取 `session.professionalPanelPreview['trackKinds']`。两者只读取字符串或判断键存在，不修改 Map，也不把 Map 交给调用方，因此不会产生可变别名。返回值与原来逐项相同。
2. 混音面板 `professional_workbench_panels.dart:802-803` 与 `1069` 读取 `mixer`、`1000` 读取 `ducking`，以及 `professional_workbench_controller.dart:2900-2915` 的 `mixerTwoPassEnabled`、`mixerTwoPassTargetLufs`、`mixerTwoPassCeilingDbTp` 读取 `mixerTwoPass`，都只读取布尔或数值用于显示，不暴露可变 Map，全部改为读取 `session.professionalPanelPreview`。写入仍走 `setMixer` 等既有路径，不改。
3. `data` getter 本身不改，其他调用方继续获得深拷贝。
4. 效果：`ProTimelineEditor` 折叠与展开重建、擦洗与播放引起的重建，都不再因 `trackKindFor` 增加 `debugProfessionalJsonRoundTrips`。`pro_timeline_editor.dart` 本身不需要修改。
5. **`nleDocument` 本切片不优化**：它会对浅拷贝后的 `assets`、`rights`、`streams`、`seq['tracks']` 原地修改（见 1.4 第 5 条）。直接改读 `professionalPanelPreview` 会把这些修改写进会话中的 `_professional`，造成别名污染。后续若要优化，需要先证明或改造这些原地修改，单独规划。`_storedNleJson`（`professional_workbench_controller.dart:2919-2923`）、`_nleDocumentIfPresent`（`1487-1493`）与 `_documentForExplicitSourceCaptionCrop`（`professional_nle_adapter.dart:3122-3125`）同样继续读 `data`。因此 `_mixer` 构建中经 `nleDocument` 读取的 `audioBuses`、`trackBusId`、`masterAudioBusId`（`professional_workbench_panels.dart:834-835, 846-848, 867-868`）、经 `_storedNleJson` 读取的 `mixerAutomationRows`（`1058`），以及「混音」页挂载的 `InspectorAudioGainKeyframeControls`（`439`，读取 `nleDocument`），在本切片内仍会触发既有深拷贝，整页混音面板构建的 `debugProfessionalJsonRoundTrips` 增量不会为 0。

---

## 三、Undo / Redo 语义与耗时指标

- **恢复**：可撤销恢复成功且内容有变化时恰好 1 步；撤销还原恢复前的 `_professional`、`keyframes`、`previewStrength`、`media`、`captionSidecars`、`fontRefUris` 以及片段、轨道等其余快照字段；重做重新应用。内容无变化时不入栈。失败的恢复不入栈。
- **滑块**：一次拖动最多 1 步；无变化不入栈；直接程序调用仍逐步可撤销。
- **上限**：`_undo`、`_redo`、`localUndo`、`localRedo` 各自最多 `maxHistoryEntries` 条，超出时丢弃最旧条目。
- **耗时**：
  - `ProTimelineEditor` 每次重建（折叠、展开、擦洗、播放）由 `trackKindFor` 引起的 `debugProfessionalJsonRoundTrips` 增量从默认工程的 8 降为 0。
  - `isAudioTrack`、`mixerTwoPassEnabled` / `mixerTwoPassTargetLufs` / `mixerTwoPassCeilingDbTp` 以及混音面板的 `mixer` / `ducking` 只读读取不再产生整树深拷贝（`audioBuses`、`trackBusId`、`masterAudioBusId`、`mixerAutomationRows` 与 `InspectorAudioGainKeyframeControls` 仍按 §2.5 第 5 条保留既有读取）。
  - 恢复前多抓一次快照只发生在用户主动恢复自动保存时，不是热路径。
  - 组 A 第一步 T8 基准的既有阈值（undo/redo p95 ≤ 50ms）不得回退。

---

## 四、跨端与 Web 兼容边界

- 修改的文件均为纯 Dart / Flutter 代码，**不导入 `dart:io`**，**不导入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`**。
- 桌面端与 Web 端共用 `DesktopWorkbenchShell`，滑块手势回调与只读读取不依赖平台能力。
- 不宣称 iOS / Android / macOS / Windows 真机或真实浏览器已验收。

---

## 五、严格文件边界（4/4 审核通过后才改）

### 产品代码（5 个文件，均为修改）
1. `packages/studio_editor_ui/lib/workbench_session.dart`：移动可撤销恢复的快照点；新增 `maxHistoryEntries`、历史上限裁剪以及 `splitAllAtPlayhead` 非长度入栈判定。
2. `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`：关键帧滑块与 LUT 强度滑块接入滑块手势；在 `dispose`、`didUpdateWidget` 及单滑块消失时经 `scheduleMicrotask` 安全收尾。
3. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：仅 `trackKindFor` 改读 `professionalPanelPreview`。
4. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：仅 `isAudioTrack` 与 `mixerTwoPassEnabled` / `mixerTwoPassTargetLufs` / `mixerTwoPassCeilingDbTp` 改读 `professionalPanelPreview`。
5. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：仅混音面板 `802-803`、`1069`、`1000` 的只读读取改读 `professionalPanelPreview`。

### 定向测试（1 个文件，新增）
6. `packages/studio_editor_ui/test/group_a_undo_perf_hardening_20261230_test.dart`（T1–T8）。

### 明确不改的文件
- `packages/studio_editor_ui/lib/pro_timeline_editor.dart`、`packages/studio_editor_ui/lib/registered_keyframe_rows.dart`、`packages/studio_editor_ui/lib/program_compositor_monitor.dart`。
- `nleDocument` 及其相关读取函数。
- 字幕文本框 `_SyncedCaptionTextField` 及其回调。
- 所有既有测试文件；`packages/studio_document/`、`packages/studio_sdk/`、`apps/`、`native/`。
- `docs/plans/HANDOFF.md` 在编码与复核完成后再单独更新。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（只改专业字段等的可撤销恢复）**：构造只在 `professional`、`keyframes`、`previewStrength`、`media`、`captionSidecars`、`fontRefUris` 上与当前会话不同的工程 JSON，调用 `restoreProjectJsonUndoable`。断言 `undoDepth` 增加 1；`undo()` 后上述字段全部回到恢复前；`redo()` 后回到恢复后的内容。另用 `restoreAutosaveRecord` 走同一路径验证。
- **T2（恢复失败与既有恢复语义）**：`restoreProjectJsonUndoable` 传入结构非法/缺字段的工程 Map 返回 `false`，状态与 `undoDepth` 不变。相同内容的可撤销恢复不入栈。`undoable: true` 保留 `keyframesExpanded`；`restoreProjectJsonUndoable` 不取消后台任务、不递增 `projectGeneration`。活动面板会话中的可撤销恢复写入 `localUndo`，面板局部撤销可回到恢复前。
- **T3（关键帧滑块手势合并与中断安全收尾）**：拖动 `default-keyframe-opacity` 多次变化后松手，`undoDepth` 只增加 1，一次 `undo()` 回到拖动前的值；在播放头原本已有该通道关键帧的前提下，拖走再拖回原值松手不增加 `undoDepth`（若播放头原本无关键帧，拖回默认值仍新增 1 条关键帧记录并记 1 步）。拖动中 `previewValue` 实时变化；直接调用 `onChanged` 仍立即更新；三个通道分别覆盖。LUT 强度滑块验证一次拖动只记 1 步、拖回原 `previewStrength` 不入栈。另验证拖动期间控件卸载（带外层监听器 `setState`）、`controls` 切为 `false`、`session` 切换或 LUT 被移除时，经微任务安全收尾不抛组件树锁定异常且不遗留活动面板会话。
- **T4（程序调用与字幕边界回归）**：直接调用 `setKeyframe` 每次仍记 1 步并可撤销、重做。重跑 `default_workbench_live_preview_m31_20261226_test.dart`、`capability_d6_caption_20261228_test.dart`、`inspector_grouping_caption_i18n_20261219_test.dart`，确认字幕文本框 `enterText` 后立即写入的既有期望不变。
- **T5（历史上限与满栈 `splitAllAtPlayhead`）**：默认上限为 100；连续 120 次可撤销编辑后 `undoDepth == 100`，断言丢弃的是最旧 20 条记录且连续撤销 100 次后回到第 20 次编辑后的状态而非初始态，之后不能再撤销。以 `maxHistoryEntries: 3` 构造会话，验证 `_redo` 与面板 `localUndo` / `localRedo` 同样受限且丢弃最旧条目；并在栈满状态下执行 `splitAllAtPlayhead()` 后调用 `undo()`，断言原有片段选中态被完整恢复（含全局栈与活动面板局部栈两种路径）。`maxHistoryEntries: 0` 抛 `ArgumentError`。
- **T6（时间线重建零深拷贝）**：挂载 `ProTimelineEditor`，在折叠与展开状态下分别触发重建，并调用 `scrubTo` 多次，断言每次 `debugProfessionalJsonRoundTrips` 增量为 0。`trackKindFor` 与 `isAudioTrack` 的返回值与修改前一致（含 `trackKinds` 已存储与缺失两种情况）。
- **T7（混音只读路径去深拷贝与既有计数断言）**：直接调用 `isAudioTrack`、`mixerTwoPassEnabled`、`mixerTwoPassTargetLufs`、`mixerTwoPassCeilingDbTp` 断言 `debugProfessionalJsonRoundTrips` 增量为 0 且返回值不变；在 `professional_workbench_panels.dart` 的混音面板构建中，验证 `mixer` / `ducking` 显示值与修改前一致，且与改动前基线相比不再因 `isAudioTrack`、`mixer`、`ducking`、`mixerTwoPass*` 产生额外深拷贝（不要求整页混音面板构建增量为 0，因为 `audioBuses`、`trackBusId`、`masterAudioBusId`、`mixerAutomationRows` 与 `InspectorAudioGainKeyframeControls` 仍按 §2.5 第 5 条读 `nleDocument` / `_storedNleJson`）。重跑 `u8b_wire3_desktop_session_slider_preview_20261225_test.dart`。
- **T8（既有回归与 Web 安全守卫）**：重跑 `group_a_step1_undo_panel_20261228_test.dart`、`group_a_step3_t22_t23_workbench_20261228_test.dart`、`undo_redo/u4_workbench_draft_benchmark_20261224_test.dart`、`workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart`、`capability_d7_interchange_render_20261228_test.dart`。静态断言本切片修改的产品文件不导入 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。对修改的产品文件与新增测试做静态分析。

---

## 七、明确不做与共同约束

- **后台任务中心**：流式归档准入与取消、桌面端本地 ASR 与 AI 能力绕开调度器、批量外部素材收集、离线面板重链、模型包传输等长耗时任务的统一接入，留作下一份独立规划「组 A 补强（二）」，避免单切片过大。
- **字幕文本框按输入合并**：见 2.3，留作后续独立规划。
- **`nleDocument` 深拷贝**：见 2.5 第 5 条，因原地修改存在别名风险，本切片不改。
- **单步快照深拷贝**：不改为结构共享或增量快照。
- **不恢复已暂停测试**：组 A 全量测试与组 B 六端全量可视化交互测试继续暂停。
- **不自动编码、不合入 `main`**：本 R2 规划须经 **字幕导出、音频、跨端、美术设计 4/4 审核同意** 后，方可进入编码与测试阶段。
