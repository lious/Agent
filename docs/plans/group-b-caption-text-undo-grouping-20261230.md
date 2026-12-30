# 组 B 规划：字幕文本框连续输入合并为 1 步撤销（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `cb571cdad5e3415d28c2e1ade56ee63d443cf492`（组 B 显式 `auto-close` 移动模式完成后的 HANDOFF 更新）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文所有 `文件:行号` 均按 `cb571cda` 核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`UI` = `packages/studio_editor_ui/lib`。
- **需求来源与切片选择**：
  - 组 A 补强（一）R2 `docs/plans/group-a-undo-perf-hardening-20261230-r2.md` §2.3（第 99–102 行）明确：「字幕文本框保持现状：桌面端没有面板会话时，每次 `onChanged` 仍是 1 步撤销……按输入合并字幕编辑需要单独设计（例如在不改变 `onChanged` 即时写入的前提下，用焦点获得/失去界定一组输入），并同时复核上述测试，留作后续独立规划」。第 183 行再次列为遗留：「字幕文本框按输入合并：见 2.3，留作后续独立规划。」
  - 用户侧价值：剪映中在字幕文本框连续输入一段文字后，一次撤销即回到输入前；当前桌面端每敲一个字符（含输入法组合过程中的每次 `onChanged`）都记 1 步撤销，改一句 10 个字的字幕需要按 10 次撤销，且迅速耗尽历史上限 `maxHistoryEntries`（`UI/workbench_session.dart:614`）。
  - 其余组 B 候选的核查结论见第一节 1.4。

---

## 一、现状核查（只读，按 `cb571cda`）

### 1.1 字幕文本框与写入路径

1. **四个字幕文本框**：`UI/professional_workbench_panels.dart:1259-1264`（主字幕文本，`onChanged: c.setPrimaryCaptionText`）、`1291-1296`（副字幕文本，`onChanged: (v) => c.set('secondaryText', v)`）、`1297-1302`（主字幕语言代码，`c.set('primaryLanguage', v)`）、`1303-1308`（副字幕语言代码，`c.set('secondaryLanguage', v)`）。四者都使用私有组件 `_SyncedCaptionTextField`（`2034-2087`）。
2. **逐次写入**：`_SyncedCaptionTextField` 的 `TextField`（`2080-2085`）把 `onChanged` 直接接到回调（`2084`），没有 `FocusNode`、`onSubmitted` 或 `onEditingComplete`。`didUpdateWidget`（`2062-2069`）在外部值变化时把控制器文本替换为新值并把光标放到末尾。
3. **控制器写入**：
   - `setPrimaryCaptionText`（`UI/professional_workbench_controller.dart:4300-4305`）调用 `setMany({'primaryText': value, 'manualPrimaryEdited': true}, ...)`。
   - `set`（`2295-2322`）：有面板会话时写 `session.professionalPanelPreview` 并调 `commitProfessionalPanelPreview`（`2296-2313`）；否则取 `data`（深拷贝）修改后调 `session.commitProfessional`（`2315-2321`）。
   - `setMany`（`2324-2348`）：同样分支，无面板会话时在 `2344-2347` 调 `commitProfessional`。
4. **会话提交与撤销记录**：
   - `commitProfessional`（`UI/workbench_session.dart:776-822`）：先 `debugProfessionalJsonRoundTrips++`（`784`）并深拷贝；内容无变化时直接返回、不记撤销（`791-797`）；否则 `_pushUndo()`（`800`）。
   - `commitProfessionalPanelPreview`（`715-727`）：无面板会话时回落到 `commitProfessional`（`719-721`）；有面板会话时也调用 `_pushUndo()`（`723`）。
   - `_pushUndo`（`5442-5455`）：`_transactionDepth > 0` 时不记（`5444`）；有面板会话时，若 `active.inLocalGroup` 则不记（`5447`），否则向 `active.localUndo` 追加 1 步并清 `localRedo`（`5448-5450`）；无面板会话时向全局 `_undo` 追加 1 步并清 `_redo`（`5453-5454`）。
   - 结论：**桌面端（无面板会话）每次 `onChanged` 记 1 步全局撤销；移动端抽屉或面板会话内每次 `onChanged` 记 1 步面板局部撤销**（应用面板时整体仍为 1 步全局撤销，但面板内局部撤销同样逐字符）。

### 1.2 可复用的既有机制与不能直接复用的原因

- 滑块手势合并：`beginSliderGesture`（`UI/professional_workbench_controller.dart:828-835`）在没有面板会话时 `beginPanelSession(label: 'slider:$key')` 并置 `_sliderOwnsSession = true`（`689`）；`endSliderGesture`（`837-844`）对应 `applyPanelSession()`。
- **不能照搬到文本框**：`undo()`（`UI/workbench_session.dart:5147-5148`）与 `redo()`（`5160-5161`）在 `_panelSession != null` 时直接返回。文本框获得焦点后若开启面板会话，用户在输入过程中按 Ctrl+Z 或点 `workbench-undo`（`UI/studio_workbench_transport.dart:81-90`）将完全无响应；且 `beginPanelSession`（`3665-3668`）在已有会话时抛 `EDIT_SESSION_IN_PROGRESS`。因此本切片采用**不开启面板会话的撤销合并组**。
- 面板指纹 `_panelEditFingerprint()`（`3561-3596`）基于 `toProjectJson()`，忽略播放头、吸附、选中与离线状态，包含 `professional`，可用于判断一组输入是否净无变化。
- 既有同步事务 `runEditTransaction`（`3598-3645`）只能合并同一同步调用内的写入，无法跨多次 `onChanged` 事件，不适用于本问题。

### 1.3 既有测试约束

- `packages/studio_editor_ui/test/capability_d6_caption_20261228_test.dart:340-344` 与 `packages/studio_editor_ui/test/inspector_grouping_caption_i18n_20261219_test.dart:209-211` 在 `tester.enterText` 后立即断言会话中的字幕文本已更新。`enterText` 不触发失焦或提交。因此**必须保留 `onChanged` 即时写入**，只合并撤销记录。

### 1.4 其余组 B 候选核查（为何不选）

| 候选 | `cb571cda` 现状 | 结论 |
| --- | --- | --- |
| I-007 变速嵌套 + 复合嵌套 | 文档层已有 `MakeCompound`、`UpgradeNest`（`DOC/nest_edit.dart:323`）、`openNested`、`CommitNestedWriteback`（`DOC/nest_edit.dart:644`）；UI 已有可编辑进入 `enterNestedEditable`（`UI/professional_nle_adapter.dart:1627-1667`）、子片段 ±1 帧 `trimNestedChildClip`（`1693-1747`）与写回 `evaluateNestedWriteback`（`1976-2140`）。但 `SpeedMappingDisplay.nestRuntimeOpened` 仍为 `false`（`DOC/speed_mapping_display.dart:51`），`refuseNestRuntime` 仍抛 `SPEED_NEST_RUNTIME_CLOSED`（`151-153`）；分配记录要求「I-007 和复合嵌套一起做」（`docs/studio/closed-items-assignment-20261210.md:38`），且 `DOC/speed_curve.dart:330` 等大量逻辑只读 `sequences[0]`。 | 范围大、跨文档层与 UI 多层，属于多切片工程，不宜作为下一个单切片。 |
| `KeyframesHonestyNote` 旧壳清理 | `UI/closed_items_entry_shell.dart:612-627` 仍写「不按已登记字段分行，不定空行」，在 `674` 装配；`ClosedItemsEntryShell` 只在 `test/art_reachability/closed_items_entry_shell_test.dart` 中使用，产品壳未引用。 | 仅测试可见的陈旧文案，用户价值低；可并入后续诚实文案清理。 |
| C18/C19 `sourceCaptionCropClosed=true` | `UI/caption_bilingual_sidecar_audit_strip.dart:32`、`UI/caption_sidecar_import_merge_strip.dart:33` 仍写该锁；同列表 `captionBurnInEnabled=false`（两文件第 29、30 行）在字幕 PEC 后也已陈旧。两条旁路位于 `CaptionDeliveryDiagnosticsDock`（`UI/caption_delivery_diagnostics_dock.dart:741, 755`），经 `UI/professional_workbench_panels.dart:526` 可见。 | 诚实文案对齐，价值中等偏低；且需同时审定同列表其他锁，留作单独小切片。 |
| 视频/字幕 mute/solo、limiter 入口、声线克隆入口 | `setTrackMuteSolo` 已按轨道类型分流到 `SetVisualTrackMuteSolo`（`UI/professional_nle_adapter.dart:1217-1261`）；`AudioLoudnessLimiterPanel` 已进入检查器混音页（`UI/professional_workbench_panels.dart:436`，`UI/desktop_workbench_shell.dart:1631` 传入 `loudnessController`）；`VoiceCloneSurface` 已接入人物页（`UI/studio_desktop_shell_app.dart:521`）。 | 入口已接线；剩余为 V-024 等验收口径，不是代码缺口。 |
| 移动端长按/双指 | 专业时间线已接 `TimelineTouchGestureCoordinator`（`UI/pro_timeline_editor.dart:163`，`UI/studio_desktop_shell_app.dart:450`），长按取消边缘拖动（`1253-1256`）。 | 剩余为真机验收，Linux 上无法完成。 |
| 未开平台端口 I-016–I-020 | 平台端口。 | 按任务要求排除。 |
| Slip/Roll/Slide 字段级 invert | 须单独设计审核。 | 不作为本切片。 |

---

## 二、目标设计

### 2.1 会话层：撤销合并组（`UI/workbench_session.dart`）

新增会话内状态（不持久化、不进入 `_Snapshot`）：

```dart
Object? _undoCoalesceOwner;
bool _undoCoalescePushed = false;
String? _undoCoalesceBaseFingerprint;
List<_Snapshot>? _undoCoalesceRedoBefore;
int _undoCoalesceUndoLengthBefore = 0;
```

新增公开方法：

1. `void beginUndoCoalesce(Object owner)`
   - 若已有合并组且 `identical(_undoCoalesceOwner, owner)`，直接返回。
   - 若已有合并组且属于其他 owner，先 `endUndoCoalesce(_undoCoalesceOwner!)`。
   - 记录 owner、`_undoCoalescePushed = false`、`_undoCoalesceBaseFingerprint = _panelEditFingerprint()`、当前重做栈副本（无面板会话时 `_redo`，有面板会话时 `active.localRedo`）以及当前撤销栈长度（无面板会话时 `_undo.length`，有面板会话时 `active.localUndo.length`）。
2. `void endUndoCoalesce(Object owner)`
   - owner 不匹配或无合并组时直接返回（幂等）。
   - 若本组曾记录过撤销步，且当前 `_panelEditFingerprint()` 等于 `_undoCoalesceBaseFingerprint`（用户把文字改回原样），并且对应撤销栈长度仍等于「记录前长度 + 1」、栈顶确为本组记录的那一步：移除该栈顶，并把重做栈恢复为 `_undoCoalesceRedoBefore`（净无变化不留空撤销步，也不吞掉原有重做）。
   - 清空合并组状态。
3. `bool get undoCoalesceActive => _undoCoalesceOwner != null;`（仅供测试与调试）。

修改 `_pushUndo()`（`5442-5455`）：在 `_transactionDepth > 0` 判断之后、面板会话判断之前加入：

```dart
if (_undoCoalesceOwner != null) {
  if (_undoCoalescePushed) return; // 同组后续写入不再记撤销
  _undoCoalescePushed = true;      // 首次实际写入照常记录改前快照
}
```

- 首次实际写入仍走原有分支：无面板会话时 `_pushGlobalUndoEntry(_snap())` 并清 `_redo`；有面板会话且不在 `inLocalGroup` 时 `_pushPanelLocalUndoEntry` 并清 `localRedo`；处于 `inLocalGroup` 时原本就不记，保持不变。
- 内容无变化的写入在 `commitProfessional` `791-797` 已提前返回，不会调用 `_pushUndo`，因此不会误占「首次」。
- `commitProfessional` 仍每次 `debugProfessionalJsonRoundTrips++` 并深拷贝，计数行为与基线一致。

### 2.2 合并组的结束时机（保证撤销/重做语义）

在下列入口**先结束当前合并组**，再执行原逻辑：

1. `undo()`（`5147`）与 `redo()`（`5160`）：用户输入中直接按撤销时，先结束本组（本组已写入的内容成为 1 步），再撤销该步，一次回到输入前。
2. `panelLocalUndo()`（`3537`）与 `panelLocalRedo()`（`3548`）：同上，针对面板局部栈。
3. `applyPanelSession()`（`3699`）与 `cancelPanelSession()`（`3682`）：面板结束前收口本组。
4. `beginPanelSession`（`3665`）、`beginPanelLocalGroup`（`3512`）、`endPanelLocalGroup`（`3520`）：避免合并组跨越面板或局部组边界。
5. `restoreProjectJson`（`4569`，含可撤销与非撤销路径）与 `bindDraft`（`5175`）：直接丢弃合并组状态（不移除任何栈项），因为工程已被替换或恢复。
6. `runEditTransaction`（`3601`）开始时结束合并组，避免事务回滚与合并组的栈长度判断互相干扰。

合并组不改变 `canUndo` / `canRedo` 的判定；输入过程中撤销按钮保持可用。

### 2.3 文本框接线（`UI/professional_workbench_panels.dart`）

`_SyncedCaptionTextField` 新增可选参数 `this.groupUndo = false`，四个字幕文本框（`1259`、`1291`、`1297`、`1303`）传入 `groupUndo: true`。该组件目前只被这四处使用，其他文本框不受影响。

`_SyncedCaptionTextFieldState`：

1. `groupUndo == true` 时创建 `FocusNode`，监听焦点：
   - 获得焦点：`controller.session.beginUndoCoalesce(this)`。
   - 失去焦点：`controller.session.endUndoCoalesce(this)`。
2. `onChanged` 仍立即调用 `widget.onChanged`（保留即时写入，满足 1.3 的既有测试）。在调用前，若 `groupUndo` 且本字段持有焦点但当前合并组不属于本字段（例如上一组被 `undo()` 结束而焦点仍在），重新 `beginUndoCoalesce(this)`。
3. `onSubmitted`（桌面回车）与 `onTapOutside`：结束本组并 `unfocus`。
4. `dispose`：若本组属于本字段则结束本组（切换选中片段时 `ValueKey('${c.clipId}-primaryText')` 变化会重建字段）。
5. `didUpdateWidget` 中若 `fieldKey` 变化，先结束旧组。
6. 组件需要拿到会话：新增可选参数 `final DesktopWorkbenchSession? session;`（默认 `null`，不破坏现有构造），四个字幕文本框调用处传入 `session: c.session`（`_caption(BuildContext, ProfessionalWorkbenchController c)`，`UI/professional_workbench_panels.dart:1197-1199`；`session` 为 `UI/professional_workbench_controller.dart:469` 的公开字段）。`groupUndo == true` 但 `session == null` 时按基线行为运行，不合并。

每个字段、每次获得焦点到失去焦点之间的全部输入构成 1 组；主字幕与副字幕分别成组。输入法组合期间的多次 `onChanged` 都在同一焦点组内，因此同样合并。

### 2.4 不改变的行为

- `onChanged` 即时写入、`manualPrimaryEdited` 置位、ASR 覆盖提示逻辑不变。
- 程序直接调用 `setPrimaryCaptionText` / `set('secondaryText', ...)` 等（非文本框焦点组内）仍每次记 1 步。
- 移动端抽屉面板会话：合并作用于 `localUndo`，应用面板时仍为 1 步全局撤销。
- 不修改 `DOC`、不修改 schema、不新增 `commitProfessional` 调用点。

---

## 三、修改文件清单

1. **修改** `packages/studio_editor_ui/lib/workbench_session.dart`：撤销合并组状态与 `beginUndoCoalesce` / `endUndoCoalesce` / `undoCoalesceActive`；`_pushUndo` 合并判断；2.2 所列入口收口。
2. **修改** `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：`_SyncedCaptionTextField` 焦点组接线，四个字幕文本框传入 `groupUndo: true` 与 `session`。
3. **新增** `packages/studio_editor_ui/test/group_b_caption_text_undo_grouping_20261230_test.dart`：T1–T6。

不修改 `professional_workbench_controller.dart` 的写入方法；如实现时发现必须修改，先补规划再送审。

---

## 四、测试与验收矩阵

- **T1（桌面端逐字符输入合并为 1 步）**：选中字幕片段，点击 `ValueKey('<clipId>-primaryText')`，依次输入多个字符（用 `tester.enterText` 分多次或 `testTextInput.updateEditingValue` 模拟逐字符）。断言每次输入后 `c.text('primaryText', '')` 立即更新；`undoDepth` 只增加 1；一次 `session.undo()` 恢复输入前文本与 `manualPrimaryEdited`；一次 `redo()` 重现最终文本。副字幕、主/副语言代码字段同样各验证一次。
- **T2（焦点边界与字段切换）**：主字幕输入后失焦，再聚焦副字幕输入：两组各 1 步，共 2 步；切换选中片段导致字段重建时，旧组被收口，不吞并新片段的输入。
- **T3（净无变化与撤销/重做交互）**：输入若干字符后删回原文并失焦：`undoDepth` 不变，原有 `redo` 栈保留；输入中直接调用 `session.undo()`：先收口本组再撤销，一次回到输入前；撤销后焦点仍在并继续输入：新输入形成新的 1 步，且 `redo` 被清空。
- **T4（面板会话 / 移动端抽屉）**：开启面板会话（或 `openMobileDrawerSession`）后逐字符输入：`localUndo` 只增加 1 步；`panelLocalUndo()` 一次回到输入前；`applyPanelSession()` 后全局 `undoDepth` 只增加 1。
- **T5（既有即时写入回归）**：重跑 `capability_d6_caption_20261228_test.dart`、`inspector_grouping_caption_i18n_20261219_test.dart`，确认 `enterText` 后立即断言仍通过。
- **T6（工程切换与恢复）**：输入中调用非撤销 `restoreProjectJson` 或切换 `bindDraft`：合并组被丢弃，不移除恢复后的栈项，后续输入正常成组。
- **T7（守卫、回归与静态检查）**：`u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规（未新增 `commitProfessional` 调用点或直接写 `_professional`）；组 A 撤销补强回归、`closed_items_entry_shell_test.dart` 通过；修改文件不含 `dart:io`；`flutter analyze` 0 错误 0 警告。

---

## 五、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；`/tmp/agent-repo` 未修改，未推送。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
- 不宣称 I-007 变速嵌套、复合嵌套、C18/C19 诚实文案或 `KeyframesHonestyNote` 旧壳已处理；这些仍为后续待处理项。
- 组 A 第 5 项全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停。
