# 组 B 规划：字幕文本框连续输入合并为单步撤销（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `96c83b4ae59f40d518120171794c0eb1868051ec`（父提交 `cb571cdad5e3415d28c2e1ade56ee63d443cf492`，产品代码与 `cb571cda` 完全一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。
- **路径缩写**：`UI` = `packages/studio_editor_ui/lib`。
- **需求来源**：组 A 补强（一）R2（`docs/plans/group-a-undo-perf-hardening-20261230-r2.md:99-102, 183`）显式预留的后续切片；对齐剪映「连续输入/IME 组合撤回为 1 步」体验。

### R1 → R2 修订对照（逐项闭合四方审核意见）

1. **写入来源归属校验，杜绝吞并无关编辑**（音频 #1、美术设计 #1、字幕导出 #1、跨端 #1）：新增作用域写入入口 `runInUndoCoalesce(Object owner, void Function() action)`，`_SyncedCaptionTextFieldState` 仅用它包裹自身的 `widget.onChanged(v)`。`_pushUndo()` 仅在 `identical(_activeCoalesceWriteOwner, _undoCoalesceOwner)` 时合并；凡持焦期间发生的其他写入（后台 ASR 写回、`updateCaptionWordTiming`、快捷键 `toggleMarker`、面板按钮、程序直接调用等），`_pushUndo()` 先静默收口当前合并组（`notify: false`），再为该无关编辑正常记入独立撤销步；若用户继续在仍持焦的文本框输入，下次 `runInUndoCoalesce` 自动开启新合并组。
2. **满栈（`maxHistoryEntries`）安全回滚与引用校验**（跨端 #2、音频/美术设计/字幕导出非阻塞）：首次压栈时直接记录本次压入的 `_Snapshot` 对象引用 `_undoCoalescePushedEntry` 与被淘汰的最旧条目 `_undoCoalesceEvictedEntry`（若压栈前已达 `maxHistoryEntries`）。收口时以 `identical(targetStack.last, _undoCoalescePushedEntry)` 核对栈顶，满足净无变化时弹出栈顶、若有被淘汰最旧项则插回索引 0、并恢复原重做栈。
3. **净无变化语义与 `manualPrimaryEdited` / 默认语言码校准**（音频 #2、字幕导出 #2、美术设计非阻塞）：明确净无变化以完整工程指纹 `_panelEditFingerprint()` 判定。`secondaryText`、已有存储键的语言码、以及初始 `manualPrimaryEdited == true` 的主字幕删回原文后指纹相等 → 弹出空撤销并恢复重做栈；初始 `manualPrimaryEdited == false`/缺省的主字幕（`setPrimaryCaptionText` 会写入 `manualPrimaryEdited: true`，`professional_workbench_controller.dart:4300-4305`）及缺省语言码（首次写入持久化 `'zh'`/`'en'` 键）属于真实工程状态变化，保留 1 步撤销以还原该标记/键是诚实行为，不扩大修改范围至 `professional_workbench_controller.dart`。T3 明确覆盖两类前置条件。
4. **`endUndoCoalesce` 刷新通知与组件树锁定保护**（字幕导出 #3、跨端 #3）：仅当净无变化回滚实际改变了撤销/重做栈时才触发 `notifyListeners()`（使 `studio_workbench_transport.dart:92-103` 重做按钮及时恢复可用）；正常失焦/提交同步通知，`dispose()` 与 `didUpdateWidget()` 路径传 `deferNotify: true`，经 `scheduleMicrotask` 在 `!isDisposed`（`workbench_session.dart:949-957`）保护下延后通知，避免 `widget tree was locked` 报错。自建 `FocusNode` 先 `removeListener` 再 `dispose()`。
5. **非阻塞精确校准**（字幕导出、跨端）：修正 `_SyncedCaptionTextField` 切片段复用 State 走 `didUpdateWidget`（`fieldKey` 挂在内部 `TextField:2081`）并处理 `widget.session` 切换；`professional_workbench_panels.dart` 直接 `import 'workbench_session.dart'`；`restoreProjectJson` 仅在校验通过、真正恢复时清理合并组，`bindDraft` 仅在非同草稿早退路径清理；T3 注明「输入中直接撤销」通过撤销按钮/`session.undo()` 触发（因 `desktop_interaction.dart:357-359, 389-392` 持焦时拦截 `Ctrl+Z`）；补齐 IME 组合与持焦切片段用例。

---

## 一、现状核查（只读，按 `96c83b4a` / `cb571cda`）

- **逐键入栈现状**：`UI/professional_workbench_panels.dart:1259-1308` 四处字幕文本框（主文 `primaryText`、副文 `secondaryText`、主语言码 `primaryLang`、副语言码 `secondaryLang`）使用 `_SyncedCaptionTextField`（第 2034–2087 行），每次 `onChanged`（含 IME 组合中间态）均同步调用控制器写入并触发 `WorkbenchSession._pushUndo()`（`UI/workbench_session.dart:5442-5455`），逐字符产生大量撤销步。
- **不可借用 panel session**：`WorkbenchSession.undo()` / `redo()`（第 5147–5148、5160–5161 行）在 `_panelSession != null` 时直接返回 `false`，若文本框持焦即开启 panel session 会导致工具栏撤销按钮在输入期间失效。
- **历史栈与销毁标记**：`UI/workbench_session.dart:609` 默认 `maxHistoryEntries = 100`；第 949–957 行已有 `bool _disposed = false`、`bool get isDisposed => _disposed`；第 959–964 行 `_appendHistoryEntry` 在超上限时移除栈底最旧条目；第 3561–3596 行已有 `_panelEditFingerprint()`。
- **既有测试依赖即时写入**：`capability_d6_caption_20261228_test.dart:509-516` 等测试在 `tester.enterText(...)` 后立即断言模型值，且紧接着在文本框仍持焦时调用 `updateCaptionWordTiming`；因此必须保留 `onChanged` 即时写入，且绝不能吞并持焦期间的非文本框写入。

---

## 二、目标设计

### 2.1 `WorkbenchSession` 会话级作用域撤销合并（`UI/workbench_session.dart`）

新增轻量内存状态（不持久化、不改变工程 JSON）：

```dart
Object? _undoCoalesceOwner;
Object? _activeCoalesceWriteOwner;
bool _undoCoalescePushed = false;
bool _undoCoalesceInPanelSession = false;
String? _undoCoalesceBaseFingerprint;
_Snapshot? _undoCoalescePushedEntry;
_Snapshot? _undoCoalesceEvictedEntry;
List<_Snapshot>? _undoCoalesceSavedRedo;
```

公开 3 个最小方法：

1. **`void beginUndoCoalesce(Object owner)`**：
   - 若已有不同 `_undoCoalesceOwner`，先静默收口旧组（`endUndoCoalesce(_undoCoalesceOwner!, notify: true)`）。
   - 若 `identical(_undoCoalesceOwner, owner)`，保持当前组不变（幂等）。
   - 初始化新组：记录 `_undoCoalesceOwner = owner`、`_undoCoalescePushed = false`、`_undoCoalesceInPanelSession = _panelSession != null`、`_undoCoalesceBaseFingerprint = _panelEditFingerprint()`，清空条目/重做缓存。
2. **`void runInUndoCoalesce(Object owner, void Function() action)`**：
   - 若 `!identical(_undoCoalesceOwner, owner)`（例如先前持焦期间因无关编辑或撤销操作自动收口了旧组），自动调用 `beginUndoCoalesce(owner)` 开启新组。
   - 保存 `final prev = _activeCoalesceWriteOwner; _activeCoalesceWriteOwner = owner;`，在 `try { action(); } finally { _activeCoalesceWriteOwner = prev; }` 内执行 `action()`。
3. **`void endUndoCoalesce(Object owner, {bool deferNotify = false, bool notify = true})`**：
   - 若 `!identical(_undoCoalesceOwner, owner)`，直接返回。
   - 判断是否满足「净无变化回滚」：
     - 目标栈：若 `_undoCoalesceInPanelSession && _panelSession != null`，取 `targetUndo = _panelSession!.localUndo`、`targetRedo = _panelSession!.localRedo`；若 `!_undoCoalesceInPanelSession && _panelSession == null`，取 `targetUndo = _undo`、`targetRedo = _redo`；若前后 panel session 状态已切换，则不做回滚、仅清空分组状态。
     - 当 `_undoCoalescePushed == true`、`targetUndo.isNotEmpty`、`identical(targetUndo.last, _undoCoalescePushedEntry)` 且 `_panelEditFingerprint() == _undoCoalesceBaseFingerprint` 时：
       - `targetUndo.removeLast();`
       - 若 `_undoCoalesceEvictedEntry != null`，执行 `targetUndo.insert(0, _undoCoalesceEvictedEntry!);`（完整恢复满栈时被挤出的最旧历史项）；
       - 若 `_undoCoalesceSavedRedo != null`，恢复 `targetRedo`（`..clear()..addAll(_undoCoalesceSavedRedo!)`）；
       - 标记 `stackChanged = true`。
   - 清空全部 `_undoCoalesce*` 状态字段（保留 `_activeCoalesceWriteOwner` 由 `runInUndoCoalesce` 的 `finally` 还原）。
   - 若 `stackChanged && notify && !_disposed`：
     - `deferNotify == false`：同步调用 `notifyListeners()`；
     - `deferNotify == true`：`scheduleMicrotask(() { if (!_disposed) notifyListeners(); });`。

### 2.2 `_pushUndo()` 与全局边界交互（`UI/workbench_session.dart`）

- **`_pushUndo()`（第 5442–5455 行）改造**：
  - 若 `_undoCoalesceOwner != null`：
    - **来源匹配**（`identical(_activeCoalesceWriteOwner, _undoCoalesceOwner)`）：
      - 若 `_undoCoalescePushed == true`：直接 `return`（合并到本组唯一撤销步）。
      - 若 `_undoCoalescePushed == false`：记录压栈前状态——取当前目标撤销栈与重做栈（全局 `_undo`/`_redo` 或面板 `_panelSession!.localUndo`/`localRedo`），保存 `_undoCoalesceSavedRedo = List<_Snapshot>.of(targetRedo)`，若 `targetUndo.length >= maxHistoryEntries` 则保存 `_undoCoalesceEvictedEntry = targetUndo.first`；随后正常生成并压入 `snap`，记录 `_undoCoalescePushedEntry = snap`、`_undoCoalescePushed = true`。
    - **来源不匹配**（`_activeCoalesceWriteOwner` 为 `null` 或非 `_undoCoalesceOwner`，如后台 ASR 写回、`updateCaptionWordTiming`、`toggleMarker`、面板按钮、程序直接调用等）：
      - 先调用 `endUndoCoalesce(_undoCoalesceOwner!, notify: false)` 结束字幕输入组（紧接着本次写入本身会触发 `notifyListeners()`），然后照常为本次无关写入压入独立撤销步。
- **确定性收口点**（调用 `_clearUndoCoalesceState()` 或 `endUndoCoalesce`，绝不跨操作粘连）：
  - `undo()` / `redo()`（含 `panelLocalUndo()` / `panelLocalRedo()`）：在执行撤销/重做前收口当前合并组（`notify: false`），使输入中点击撤销按钮一步回到输入前，且后续继续输入自动开新组。
  - `beginPanelSession` / `applyPanelSession` / `cancelPanelSession`：进入或退出面板会话前收口。
  - `runEditTransaction`：进入事务前收口。
  - `restoreProjectJson`：**仅在校验通过、确定应用恢复时**收口（校验失败返回 `false` 时不丢弃合并组）。
  - `bindDraft`：**仅在实际切换草稿时**收口（同草稿早退路径不丢弃合并组）。

### 2.3 `_SyncedCaptionTextField` 接入（`UI/professional_workbench_panels.dart`）

- 顶部补充 `import 'workbench_session.dart';`（纯 Dart/Flutter，零 `dart:io`）。
- `_SyncedCaptionTextField`（第 2034–2087 行）新增可选参数：
  - `this.groupUndo = false`
  - `this.session`（`WorkbenchSession?`）
- `_SyncedCaptionTextFieldState` 生命周期：
  - 管理自有 `FocusNode _focusNode`（仅当 `widget.groupUndo && widget.session != null` 时监听焦点变化）：
    - 获焦：`widget.session!.beginUndoCoalesce(this)`；
    - 失焦：`widget.session!.endUndoCoalesce(this)`（同步通知，若净无变化立即刷新重做按钮）。
  - `onChanged: (v)`：当 `widget.groupUndo && widget.session != null` 时包裹为 `widget.session!.runInUndoCoalesce(this, () => widget.onChanged(v))`（保持每次击键/IME 组合即时写入，不延迟写回）；否则直接 `widget.onChanged(v)`。
  - `onSubmitted` 与 `onTapOutside`：若启用合并，收口当前组（`widget.session!.endUndoCoalesce(this)`）。
  - `didUpdateWidget(oldWidget)`：由于 `fieldKey`（如 `ValueKey('${c.clipId}-primaryText')`）挂在内部 `TextField`（第 2081 行），切换片段时外层 `_SyncedCaptionTextFieldState` 会被复用；当 `oldWidget.fieldKey != widget.fieldKey`、`oldWidget.session != widget.session` 或 `oldWidget.groupUndo && !widget.groupUndo` 时，调用 `oldWidget.session?.endUndoCoalesce(this, deferNotify: true)`（延后通知，避免树锁定异常）。
  - `dispose()`：先 `_focusNode.removeListener(_onFocusChange)`，调用 `widget.session?.endUndoCoalesce(this, deferNotify: true)`（微任务内检查 `!session.isDisposed`），再 `_focusNode.dispose()`。
- 四处字幕文本框（`professional_workbench_panels.dart:1259-1308`：主字幕文本、副字幕文本、主语言码、副语言码）传入 `groupUndo: true, session: session`；其余非字幕文本框保持 `groupUndo: false` 不变。
- **`u3` 守卫与性能**：零新增 `commitProfessional` / `editClip` 写点，零新增 `u3` 违规；`debugProfessionalJsonRoundTrips` 不增加额外往返（每组仅在 `beginUndoCoalesce` 与 `endUndoCoalesce` 各算 1 次既有 `_panelEditFingerprint()`）。

---

## 三、修改文件清单（仅编码阶段修改）

1. `packages/studio_editor_ui/lib/workbench_session.dart`：会话级作用域撤销合并（`beginUndoCoalesce` / `runInUndoCoalesce` / `endUndoCoalesce`）、`_pushUndo()` 来源归属校验、满栈引用与淘汰项恢复、边界收口点。
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：直接引入 `workbench_session.dart`、`_SyncedCaptionTextField` 可选 `groupUndo`/`session` 生命周期管理、四处字幕文本框接入。
3. 新增定向测试：`packages/studio_editor_ui/test/workbench/group_b_caption_text_undo_grouping_20261230_test.dart`。

全部修改文件不含 `dart:io`，不引入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`，不修改文档层 schema 与 `professional_workbench_controller.dart`。

---

## 四、测试与验收矩阵（T1–T7）

- **T1（连续逐字输入 & IME 组合合并为 1 步撤销）**：
  - 主字幕、副字幕、主/副语言码 4 个文本框各自连续多次 `onChanged`（逐字输入与带 `composing` 区域的 IME 组合多次 `onChanged`）均只增加 1 步撤销；
  - 每次 `onChanged` 后模型文本立即更新；
  - 1 次 `undo()` 精确回到输入前原文，1 次 `redo()` 精确回到最终文本。
- **T2（焦点、提交、切片段边界切分）**：
  - 失焦后再次获焦输入 → 记为第 2 步独立撤销；
  - 切换不同字幕文本框、按回车提交、`onTapOutside` 均收口当前组；
  - 持焦期间切换选中片段（触发 `didUpdateWidget` 且复用 State）安全收口旧组、不抛 `widget tree was locked`，新片段输入单独成步。
- **T3（净无变化回滚、满栈恢复与输入中直接撤销）**：
  - `secondaryText` 与初始 `manualPrimaryEdited == true` 的主字幕：先制造可重做历史，再输入若干字符并删回原文后失焦 → `undoDepth` 不变、原 `redo` 栈完整恢复，且 `notifyListeners()` 刷新使 UI 重做按钮恢复可用；
  - 初始 `manualPrimaryEdited == false` 的主字幕输入后删回原文 → 因 `manualPrimaryEdited` 变为 `true`，诚实保留 1 步撤销（`undo()` 还原 `manualPrimaryEdited`）；
  - `maxHistoryEntries` 已满时输入后删回原文并失焦 → `undoDepth == maxHistoryEntries`，栈底最旧条目完整恢复，原 `redo` 栈恢复；
  - 持焦输入中途直接通过撤销按钮 / `session.undo()` 撤销 → 一步回到输入前，随后继续输入开启新 1 步撤销组。
- **T4（持焦期间无关编辑不被吞并 & 面板会话兼容）**：
  - 字幕文本框持焦期间触发无关编辑（`updateCaptionWordTiming`、`toggleMarker`、直接调用 `setPrimaryCaptionText` 或后台 ASR 写回）→ 先收口字幕组再为无关编辑记独立撤销步，绝不吞并；随后在仍持焦文本框继续输入开启新组；
  - 在 `beginPanelSession`（移动端抽屉）内连续输入 → 面板局部撤销栈 `panelLocalUndoDepth` 仅增 1 步，`applyPanelSession` 全局只增 1 步，`cancelPanelSession` 完整回退。
- **T5（工程切换、恢复、卸载安全）**：
  - 持焦期间执行有效 `restoreProjectJson` 或切换草稿 `bindDraft` 收口合并组；校验失败的 `restoreProjectJson` 返回 `false` 且不丢弃合并组；
  - 持焦且净无变化状态下直接卸载组件（`dispose()`）及同时销毁 `session`：不抛 `widget tree was locked` 或 `used after being disposed`。
- **T6（既有回归不破坏）**：
  - 重跑 `capability_d6_caption_20261228_test.dart`、`group_a_undo_perf_hardening_20261230_test.dart`、`group_b_source_caption_range_crop_20261229_test.dart`、`group_b_auto_close_move_mode_20261230_test.dart`。
- **T7（守卫与静态检查）**：
  - `u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规；
  - 修改文件不含 `dart:io`；`flutter analyze` 0 新增问题（0 错误、0 警告）。

---

## 五、诚实边界与流程守则

- 本稿为 R2，只读核查并撰写规划；产品代码未修改，未推送代码。
- 须经字幕导出、音频、跨端、美术设计 4/4 复审同意后方可编码。
- 不合入 `main`。
