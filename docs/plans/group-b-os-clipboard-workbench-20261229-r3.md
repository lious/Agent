# 组 B 规划：专业工作台 OS 剪贴板接线

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **状态**：**R3，待四方审核**。修订自 R2 `docs/plans/group-b-os-clipboard-workbench-20261229-r2.md`（远端 `836d8801`）。只写规划，未修改产品代码，未推送。齐 4/4（字幕导出、音频、跨端、美术设计）同意之前不编码。
- **对应基线**：源码对照 `4c4805ac2a07225485474feb88e6a627304cd7a1`。R2 提交后，远端 `feat/studio-foundation-20261125` 顶端是 `836d8801d03dcebccc927eb5f186c708ebcf2e27`。`main` 保持 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`。
- **对应来源**：`docs/studio/closed-items-assignment-20261210.md` 跨端关闭项「OS 剪贴板」、`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`。

## 一、现状核对（对照远端 `4c4805ac2a07225485474feb88e6a627304cd7a1` 源码）

### 1.1 底层合同与旧演示壳已具备的部分

- **Web 安全 OS 剪贴板控制器（`packages/studio_editor_ui/lib/os_clipboard.dart`）**：
  - `StudioOsClipboardAdapter`（L10–13）、`FlutterOsClipboardAdapter`（L16–29，仅依赖 `package:flutter/services.dart`，零 `dart:io`）和 `MemoryOsClipboardAdapter`（L32–58）已完整实现。
  - `StudioOsClipboardEnvelope`（L61–116）定义了结构化同工程片段包 `studio.clip.v1`（`supportedSchemaVersion = 9`，字段含 `projectId`、`clipIds`、`payloadHash`；信封只带片段编号和哈希，不带片段内容）。
  - `StudioOsClipboardController`（L164–341）已实现 `copyClips`（L172–216）、`readClipsForPaste`（L218–281）、`copyCaptionPlainText`（L284–303）与 `pasteCaptionPlainText`（L307–340），并在 `packages/studio_editor_ui/test/os_clipboard_test.dart` 具备单测。
- **文档核心与适配器（`studio_document` / `professional_nle_adapter.dart`）**：
  - `ProjectDocument.projectId`（`packages/studio_document/lib/studio_document.dart:285`）提供当前工程唯一标识。
  - `ClipboardPayload`、`PasteClips`、`buildClipboard`（`packages/studio_document/lib/clipboard.dart:5, 123, 239`）已实现同工程片段打包与粘贴（支持 `reject`/`overwrite`/`insert` 碰撞模式，保留 `clipLocal`/`absolute`/`source` 字幕规则）。
  - `ProfessionalNleAdapter.applyDocumentEditOperation`（`packages/studio_editor_ui/lib/professional_nle_adapter.dart:1863–1872`）与 `_resolveSinglePasteOverrides`（L1915, 2091–2168）在执行 `doc.PasteClips` 时已根据 `session.clipboard` 保留每条粘贴片段的音频 `gainDb`、`muted`、`assetId`。
- **旧开发壳接线（`packages/studio_editor_ui/lib/clipboard_controls.dart:72–145`）**：
  - 仅在旧演示壳 `FoundationApp`（`studio_editor_ui.dart`，含 `dart:io`，Web 不可导入）中接了 `_copyToOsClipboard` / `_pasteFromOsClipboard`。

### 1.2 专业产品工作台的五处实际断层

1. **会话剪贴板未接 OS 剪贴板（`packages/studio_editor_ui/lib/workbench_session.dart:27–38, 2583–2660`）**：`WorkbenchSessionClipboard` 注释明确写明 `Never persisted, never reads or writes the OS clipboard`。`copySelectedClipsToClipboard()`（L2595）只写内存 `_clipboard`，不写 OS 剪贴板；`pasteClipboardAtPlayhead()`（L2644）只读内存 `_clipboard`，不校验 OS 剪贴板信封。
2. **产品时间线按钮未走 OS 剪贴板且空态锁死（`packages/studio_editor_ui/lib/pro_timeline_editor.dart:273–289`）**：工具栏「复制」（`Key('pro-timeline-copy')`，L274）直接调同步 `s.copySelectedClipsToClipboard`；「粘贴」（`Key('pro-timeline-paste')`，L282）写死 `onPressed: s.hasClipboard ? s.pasteClipboardAtPlayhead : null`，当 `_clipboard == null`（例如关工程重开或外部系统剪贴板有跨工程/损坏文本）时按钮被灰掉，用户无法触发 OS 剪贴板读取与诚实拒绝提示。
3. **缺少时间线手势进行中保护（`pro_timeline_editor.dart:173–184`）**：`ProTimelineEditor` 已有拖拽/双指缩放状态（`active`、`_pinchActive`、`_pinchLockedUntilAllUp`、`_canvasPointers`），但复制/粘贴按钮未将手势活跃态传给 OS 剪贴板控制器，未按 `GESTURE_IN_PROGRESS` 拒绝。
4. **桌面与 Web 产品壳无法注入 OS 剪贴板适配器（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:135–176, 488–512`）**：`StudioDesktopShellApp`（同时被桌面宿主和 `apps/studio_web/lib/main.dart:136` 挂载）没有 `osClipboardAdapter` 注入点，无法在桌面/Web 壳层统一注入或用 `MemoryOsClipboardAdapter` 做确定性测试。
5. **缺少异步竞态与状态反馈字段**：`DesktopWorkbenchSession` 未记录 `osClipboardStatus`、`osClipboardErrorCode` 与并发防重入标记，未处理 `await readPlainText()` / `writePlainText()` 期间切换草稿、关闭工程或新起手势的竞态。

## 二、方案设计

### 2.1 `DesktopWorkbenchSession` OS 剪贴板状态与异步命令（`packages/studio_editor_ui/lib/workbench_session.dart`）

1. **保持既有同步 API 不变（保护组 A 第四步 T10 回归）**：
   - `bool copySelectedClipsToClipboard()`（L2595）和 `bool pasteClipboardAtPlayhead({String mode = 'reject'})`（L2644）的签名、返回值和同步语义保持完全不变，不触发 OS 剪贴板 I/O，确保既有 `group_a_step4_agent_routing_t10_agent_20261228_test.dart` 与 `group_a_step4_agent_routing_t10_workbench_20261228_test.dart` 零破坏。
2. **新增依赖注入与状态字段（Web 安全，仅导入 `os_clipboard.dart`，零 `dart:io`）**：
   - `DesktopWorkbenchSession` 构造参数新增可选 `StudioOsClipboardAdapter? osClipboardAdapter`，字段 `StudioOsClipboardAdapter osClipboardAdapter` 默认 `const FlutterOsClipboardAdapter()`（支持构造注入和壳层绑定后赋值）。
   - 新增只读状态：`String? osClipboardStatus`、`String? osClipboardErrorCode`、`bool get isOsClipboardBusy => _osClipboardBusy`。
   - 新增会话剪贴板清空代次 `clipboardClearEpoch`，初始为 0，不写入工程 JSON，不进入撤销栈。
   - `clearClipboard()`（L2636）现在在 `_clipboard == null` 时直接返回。改为无论 `_clipboard` 是否为空，都把 `osClipboardStatus` 与 `osClipboardErrorCode` 清成 `null`，再清空 `_clipboard`，并且每次调用都让 `clipboardClearEpoch` 加 1。会话包本来就是空时也要递增。不擦除用户 OS 剪贴板。
   - 另外两处直接写 `_clipboard = null`，不经过 `clearClipboard()`：非撤销的 `restoreProjectJson`（L4375）和切换草稿的 `bindDraft`（L4663）。这两处同样清空 `osClipboardStatus` 与 `osClipboardErrorCode`，并且无论当时 `_clipboard` 是否为空，都让 `clipboardClearEpoch` 加 1。可撤销的 `restoreProjectJsonUndoable` 不走 L4375 的清空分支，本轮不改它的剪贴板行为。
3. **新增 `Future<bool> copySelectedClipsToOsClipboard({bool gestureActive = false})`**：
   - 若 `gestureActive == true`：立刻拒绝，设 `osClipboardErrorCode = 'GESTURE_IN_PROGRESS'`、`osClipboardStatus = 'Cannot access OS clipboard while a timeline gesture is active.'`、`editMessage = '时间线手势进行中，无法写入系统剪贴板（GESTURE_IN_PROGRESS）'`，不改动 `_clipboard` 与 OS 剪贴板，`notifyListeners()`，返回 `false`。
   - 若 `_osClipboardBusy == true`：拒绝并设 `osClipboardErrorCode = 'OS_CLIPBOARD_BUSY'`、`editMessage = '系统剪贴板操作进行中，请稍后重试（OS_CLIPBOARD_BUSY）'`，`notifyListeners()`，返回 `false`。
   - 记录 `final startDraftId = boundDraftId;`、`final startGeneration = projectGeneration;`、`final startClearEpoch = clipboardClearEpoch;`。调用 `copySelectedClipsToClipboard()` 构建会话片段包；若返回 `false`（空选区或 `doc.buildClipboard` 拒绝），不访问 OS 剪贴板，清空旧 `osClipboardErrorCode`，直接返回 `false`。
   - 取快照 `final snap = _clipboard!;`，置 `_osClipboardBusy = true`，在 `try ... finally { _osClipboardBusy = false; }` 中调用 `StudioOsClipboardController(adapter: osClipboardAdapter).copyClips(projectId: snap.payload.projectId, clipIds: snap.payload.clipIds, payloadHash: snap.payload.hash, gestureActive: false)`。
   - `await` 返回后，不能只比较 `boundDraftId`。关闭工程不会改 `boundDraftId`：`_performOpenHub`（`studio_desktop_shell_app.dart:770–774`）和 `openPlayPresentation`（约 L1026–1029）只调用 `drafts.close()` 与 `session.clearClipboard()`，`drafts.close()` 只把 `openDraftId` 设为 `null`。重开同一草稿时 `bindDraft` 因 `boundDraftId` 未变直接返回，不会再清状态。
   - 因此复制在写入返回后，若 `boundDraftId != startDraftId`，或 `projectGeneration != startGeneration`，或 `clipboardClearEpoch != startClearEpoch`，或当前 `_clipboard` 已不是本次复制写入的那份快照 `snap`（同一对象，或同一 `copySequence` 且同一 `draftId`），则不得写回 `osClipboardStatus`、`osClipboardErrorCode` 或 `editMessage`，并返回 `false`。关闭工程本身不推进 `projectGeneration`，所以 `projectGeneration` 不能代替会话快照核对；关闭后重开同一草稿时，非撤销 `restoreProjectJson` 会在 L4375 清空 `_clipboard`，并可能推进 `projectGeneration`。这覆盖 `clearClipboard()`、非撤销 `restoreProjectJson`、`bindDraft`，以及等待期间另一次复制替换了会话快照。关闭工程后会话已被清空时，成功和失败路径都不得把状态写回已关闭或已清空的会话。
   - 若 `result.isOk`：设 `osClipboardErrorCode = null`、`osClipboardStatus = result.message`、`editMessage = '已复制 ${snap.payload.clipIds.length} 个片段到会话与系统剪贴板'`，`notifyListeners()`，返回 `true`。
   - 若 `!result.isOk`（如权限被拒 `OS_CLIPBOARD_PERMISSION_DENIED`）：保留会话 `_clipboard` 快照（同会话内仍可回退使用），但诚实上报失败：设 `osClipboardErrorCode = result.errorCode`、`osClipboardStatus = result.message`、`editMessage = '已复制到会话剪贴板，但系统剪贴板写入被拒绝（${result.errorCode}）'`，`notifyListeners()`，返回 `false`。绝不伪造写入成功。
4. **新增 `Future<bool> pasteClipsFromOsClipboard({String mode = 'reject', bool gestureActive = false, bool Function()? isGestureActive})`**：
   - 前置拦截：若 `gestureActive || (isGestureActive?.call() ?? false)`，按 `GESTURE_IN_PROGRESS` 拒绝且不读 OS 剪贴板；若 `_osClipboardBusy`，按 `OS_CLIPBOARD_BUSY` 拒绝。
   - 在 `await` 之前捕获基线：`final startDraftId = boundDraftId;`、`final startGeneration = projectGeneration;`、`final startClearEpoch = clipboardClearEpoch;`、`final startProjectId = professional.nleDocument.projectId;`、`final startExistingIds = _existingNleClipIds();`（从 `professional.nleDocument.toJson()` 根序列全部轨道的 clip 项提取 `id`，覆盖视频/音频/字幕/嵌套，避免只看 `_clips` 漏项）、`final startSnap = _clipboard;`、`final expectedHash = (startSnap != null && startSnap.draftId == startDraftId) ? startSnap.payload.hash : null;`。
   - 置 `_osClipboardBusy = true`，在 `try ... finally { _osClipboardBusy = false; }` 中调用 `StudioOsClipboardController(adapter: osClipboardAdapter).readClipsForPaste(currentProjectId: startProjectId, existingClipIds: startExistingIds, expectedPayloadHash: expectedHash, gestureActive: false)`。
   - **`await` 后竞态复核**：
     - 若 `boundDraftId != startDraftId`，或 `projectGeneration != startGeneration`：草稿或工程代次已变，直接返回 `false`，不改写新草稿，也不写回 OS 状态或 `editMessage`。
     - 若 `clipboardClearEpoch != startClearEpoch`：等待期间发生过 `clearClipboard()`、非撤销 `restoreProjectJson` 的清空分支或 `bindDraft` 的清空。即使开始时 `startSnap` 为空，成功和失败路径都不得写回 `osClipboardStatus`、`osClipboardErrorCode` 或 `editMessage`，并返回 `false`。关闭工程会调用 `clearClipboard()`，但不改 `boundDraftId`，也不推进 `projectGeneration`；会话包本来为空时，关闭前后 `_clipboard` 都是 `null`，所以不能靠快照是否仍为空来判断。
     - 若开始时 `startSnap` 不为空，而返回后 `_clipboard` 已不是 `startSnap`（被另一次复制替换）：成功和失败路径都不得写回这些状态，并返回 `false`。
     - 开始时会话剪贴板本来为空，且 `clipboardClearEpoch` 未变时，仍按既有拒绝码写回诚实提示。
     - 若 `isGestureActive?.call() == true`：等待期间新起了时间线手势，按 `GESTURE_IN_PROGRESS` 拒绝，不改文档，返回 `false`。
   - 若 `!result.isOk`：写入 `osClipboardErrorCode = result.errorCode`、`osClipboardStatus = result.message`，按第 2.2 节矩阵映射中文 `editMessage`，不改动文档、不入撤销栈，`notifyListeners()`，返回 `false`。
   - 若 `result.isOk`：再次核对当前 `_clipboard != null && _clipboard!.draftId == startDraftId && _clipboard!.payload.hash == result.envelope?.payloadHash`（防止 `await` 期间发生 `clearClipboard()` 或新一次复制）；若已不一致，按 `OS_CLIPBOARD_PAYLOAD_INVALID` 拒绝并返回 `false`。一致则调用 `pasteClipboardAtPlayhead(mode: mode)`：若成功，设 `osClipboardErrorCode = null`、`osClipboardStatus = result.message` 并返回 `true`；若文档层拒绝（如轨道锁定、`syncLock` 或 `reject` 碰撞），保留 `pasteClipboardAtPlayhead` 写下的文档拒绝提示，返回 `false`。

### 2.2 拒绝码与状态文案矩阵

| 错误码 | 触发场景 | 文档 / 撤销栈 | `editMessage` 约定 |
| --- | --- | --- | --- |
| `GESTURE_IN_PROGRESS` | 拖拽/双指缩放中点击复制或粘贴，或等待读取期间新起手势 | 不改动、不入栈 | `时间线手势进行中，无法读写系统剪贴板（GESTURE_IN_PROGRESS）` |
| `OS_CLIPBOARD_BUSY` | 上一次异步 OS 剪贴板读写尚未结束时重复触发 | 不改动、不入栈 | `系统剪贴板操作进行中，请稍后重试（OS_CLIPBOARD_BUSY）` |
| `OS_CLIPBOARD_PERMISSION_DENIED` | 系统或浏览器拒绝剪贴板读/写（`PlatformException`） | 读取失败不改动；写入失败保留会话剪贴板并诚实报错 | 明确包含 `OS_CLIPBOARD_PERMISSION_DENIED` |
| `OS_CLIPBOARD_PAYLOAD_INVALID` | 系统剪贴板为空、非 `studio.clip.v1` JSON、格式损坏、或与当前会话 `payloadHash` 不匹配（含重开工程后无会话快照） | 不改动、不入栈 | `系统剪贴板内容无效或与当前会话不匹配（OS_CLIPBOARD_PAYLOAD_INVALID）` |
| `CROSS_PROJECT_CLIPBOARD_UNSUPPORTED` | `envelope.projectId != currentProjectId` | 不改动、不入栈 | `不支持跨工程粘贴系统剪贴板片段（CROSS_PROJECT_CLIPBOARD_UNSUPPORTED）` |
| `CLIP_NOT_FOUND` | `envelope.clipIds` 中有片段已不在当前工程根序列中 | 不改动、不入栈 | `系统剪贴板引用的源片段已不存在（CLIP_NOT_FOUND）` |
| 文档层拒绝码（如 `OVERLAP` / `FIELD_LOCKED` / `SYNC_LOCK_VIOLATION`） | OS 信封校验通过但 `doc.PasteClips` 被文档代数拒绝 | 不改动、不入栈 | 沿用 `pasteClipboardAtPlayhead` / `applyDocumentEditOperation` 既有拒绝文案 |

### 2.3 `ProTimelineEditor` 按钮接线与手势保护（`packages/studio_editor_ui/lib/pro_timeline_editor.dart`）

- 新增状态 getter：`bool get _isTimelineGestureActive => active != null || _pinchActive || _pinchLockedUntilAllUp || _canvasPointers.isNotEmpty;`。
- `Key('pro-timeline-copy')`（「复制」，L273–280）：保留原 `Key` 与 `minimumSize: const Size(48, 48)`，`onPressed` 改为 `() { unawaited(s.copySelectedClipsToOsClipboard(gestureActive: _isTimelineGestureActive)); }`。
- `Key('pro-timeline-paste')`（「粘贴」，L281–289）：保留原 `Key` 与 `minimumSize: const Size(48, 48)`，`onPressed` 改为 `() { unawaited(s.pasteClipsFromOsClipboard(gestureActive: _isTimelineGestureActive, isGestureActive: () => mounted && _isTimelineGestureActive)); }`。不再在 `s.hasClipboard == false` 时灰掉按钮，使用户在系统剪贴板为空、损坏或来自其他工程时点击即可收到诚实拒绝文案。
- **严禁后台轮询**：不在 `build()`、定时器、`initState`、焦点切换或草稿打开时自动调用 `osClipboardAdapter.readPlainText()`。

### 2.4 `StudioDesktopShellApp` 注入与 Web 兼容（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`）

- `StudioDesktopShellApp` 构造参数（L135–176 区域）新增可选 `this.osClipboardAdapter`（类型 `StudioOsClipboardAdapter?`），导入 `os_clipboard.dart`（纯 Dart + `flutter/services.dart`，零 `dart:io`）。
- 在 `initState` 初始化 `session`（L488–512 区域）时，若 `widget.osClipboardAdapter != null`，设置 `session.osClipboardAdapter = widget.osClipboardAdapter!`。
- `apps/studio_web/lib/main.dart:136` 挂载 `StudioDesktopShellApp`，默认获得 `FlutterOsClipboardAdapter`，且绝不导入 `package:studio_editor_ui/studio_editor_ui.dart`。

### 2.5 字幕纯文本与音画数据边界

- **字幕纯文本编辑**：字幕文本框（`TextField` / `EditableText`）继续使用平台原生纯文本复制/粘贴，不被时间线片段剪贴板拦截；`os_clipboard.dart` 既有的 `copyCaptionPlainText` / `pasteCaptionPlainText` 保持原样，本轮不在字幕面板新增重复按钮。
- **音频与字幕数据一致性**：OS 信封校验通过后，粘贴完全复用 `pasteClipboardAtPlayhead` → `professional.applyDocumentEditOperation(doc.PasteClips(...))`，自动经过 `ProfessionalNleAdapter._resolveSinglePasteOverrides`（保留 `gainDb`、`muted`、`assetId`）并遵循现有 `clipLocal`/`absolute`/`source` 字幕及预览失效规则。

## 三、撤销 / 重做（Undo / Redo）与工程数据边界

1. **复制不入撤销栈**：`copySelectedClipsToOsClipboard` 不修改 `nleDocument`、不递增 `revision`、不写入撤销栈。
2. **粘贴拒绝不入撤销栈**：任何 OS 剪贴板拒绝、竞态中止或 `doc.PasteClips` 拒绝都不修改 `nleDocument`、不递增 `revision`、不写入撤销栈。
3. **粘贴成功单步可撤销/重做**：通过 `pasteClipboardAtPlayhead` 走 `applyDocumentEditOperation(doc.PasteClips(...))`，整次粘贴作为一个撤销步；撤销一步还原文档片段与音频覆写，重做一步恢复。
4. **切工程/关闭工程清空会话剪贴板**：`_performOpenHub`（`studio_desktop_shell_app.dart:774`）与 `openPlayPresentation`（L1029）继续调用 `session.clearClipboard()`，清空 `_clipboard`、`osClipboardStatus`、`osClipboardErrorCode`，不主动擦除用户系统剪贴板；重开同一草稿后若直接点粘贴，因 `expectedPayloadHash == null`，OS 校验返回 `OS_CLIPBOARD_PAYLOAD_INVALID`，不凭空恢复旧会话。
5. **不持久化剪贴板**：不写入工程 JSON，不新增 SQLite 表。

## 四、平台差异（按端分别列明）

| 平台 | OS 剪贴板承载 | 行为与限制说明 |
| --- | --- | --- |
| Linux | `FlutterOsClipboardAdapter`（`Clipboard.setData`/`getData`） | 仅在用户点击复制/粘贴时读写，无后台轮询 |
| macOS | `FlutterOsClipboardAdapter` | 同上；遵循系统剪贴板明文通道 |
| Windows | `FlutterOsClipboardAdapter` | 同上；遵循系统剪贴板明文通道 |
| Web | `FlutterOsClipboardAdapter`（经 `StudioDesktopShellApp`，零 `dart:io`） | 浏览器要求用户手势上下文且可能拒绝 `clipboard-read`/`clipboard-write`；被拒时捕获 `PlatformException` 并诚实上报 `OS_CLIPBOARD_PERMISSION_DENIED` |
| iOS | `FlutterOsClipboardAdapter` | iOS 16+ 读取系统剪贴板可能弹出系统粘贴确认横幅；禁止后台轮询以避免误触发系统弹窗 |
| Android | `FlutterOsClipboardAdapter` | 遵循系统剪贴板访问提示与权限规则；仅在显式点击时读写 |

- **诚实声明**：本规划若通过 4/4 并进入编码与验证，仅在云端 Linux 环境使用 `MemoryOsClipboardAdapter` 与 Flutter 测试框架运行定向单测和 Widget 测试，不宣称 macOS、Windows、iOS、Android 真机或真实浏览器剪贴板权限弹窗已实测通过。

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（3 个文件：全部为修改，串行落地）

1. `packages/studio_editor_ui/lib/workbench_session.dart`：引入 `os_clipboard.dart`，新增 `osClipboardAdapter`、`osClipboardStatus`、`osClipboardErrorCode`、`_osClipboardBusy`、`clipboardClearEpoch`、`_existingNleClipIds()`、`copySelectedClipsToOsClipboard()`、`pasteClipsFromOsClipboard()`；`clearClipboard()`、非撤销 `restoreProjectJson` 的 L4375、以及 `bindDraft` 的 L4663 都清空 OS 状态字段，并递增 `clipboardClearEpoch`；既有同步方法不变。
2. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：新增 `_isTimelineGestureActive`，将 `pro-timeline-copy` 与 `pro-timeline-paste` 接到上述异步方法并保留 `48×48` 尺寸与既有 `Key`。
3. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：引入 `os_clipboard.dart`，新增可选 `osClipboardAdapter` 参数并在初始化 `session` 时注入。

### 定向测试（1 个文件：新增）

1. `packages/studio_editor_ui/test/group_b_os_clipboard_workbench_20261229_test.dart`：覆盖下方 T1–T9。

### 明确不改的文件

- 不改 `packages/studio_editor_ui/lib/os_clipboard.dart`（既有控制器与协议已完备）。
- 不改 `packages/studio_editor_ui/lib/clipboard_controls.dart` 与 `packages/studio_editor_ui/lib/studio_editor_ui.dart`。
- 不改 `packages/studio_document/**`、`packages/studio_nle_ops/**`、`packages/studio_editor_ui/lib/professional_nle_adapter.dart`。
- 不改 `apps/studio_web/lib/main.dart`（通过 `StudioDesktopShellApp` 自动继承）。
- 不改既有测试文件 `group_a_step4_agent_routing_t10_*_test.dart` 与 `os_clipboard_test.dart`。
- 不改 `apps/studio_demo/analysis_options.yaml`。

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（同工程 OS 剪贴板往返 + 单步撤销/重做 + 音频元数据保留）**：在 `StudioDesktopShellApp(osClipboardAdapter: memoryAdapter)` 或 `ProTimelineEditor` 中选中带自定义 `gainDb`/`muted` 的片段，点击 `pro-timeline-copy`，断言 `memoryAdapter.writeCount == 1` 且文本可被 `StudioOsClipboardEnvelope.tryDecode` 解码为同工程 `studio.clip.v1`；移动播放头后点击 `pro-timeline-paste`，断言 `memoryAdapter.readCount == 1`、新增粘贴片段且保留 `gainDb`/`muted`、撤销一步还原且重做一步恢复；断言两个按钮尺寸仍 `>= 48×48`。
- **T2（跨工程拒绝）**：向 `memoryAdapter.text` 写入不同 `projectId` 的合法 `studio.clip.v1` 信封，调用 `pasteClipsFromOsClipboard()`，断言返回 `false`、`osClipboardErrorCode == 'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED'`、文档 `revision` 与片段数未变、撤销栈未增长。
- **T3（空/损坏/不匹配信封拒绝）**：分别测试空串、非 JSON 文本、字段缺失 JSON、以及关工程重开后 `clearClipboard()` 清空会话快照再粘贴，断言均返回 `false`、`osClipboardErrorCode == 'OS_CLIPBOARD_PAYLOAD_INVALID'`、文档未改动。
- **T4（源片段已删除拒绝）**：复制后删除源片段，再调用 `pasteClipsFromOsClipboard()`，断言返回 `false`、`osClipboardErrorCode == 'CLIP_NOT_FOUND'`、文档未改动。
- **T5（权限被拒诚实上报）**：`memoryAdapter.writeError = PlatformException(code: 'denied')` 时复制返回 `false`、`osClipboardErrorCode == 'OS_CLIPBOARD_PERMISSION_DENIED'`、会话 `_clipboard` 仍保留且文案明确指出系统剪贴板写入被拒；`memoryAdapter.readError = PlatformException(code: 'denied')` 时粘贴返回 `false`、`osClipboardErrorCode == 'OS_CLIPBOARD_PERMISSION_DENIED'` 且不改文档。
- **T6（手势进行中拦截）**：`gestureActive: true` 时复制和粘贴均返回 `false`、`osClipboardErrorCode == 'GESTURE_IN_PROGRESS'`、`memoryAdapter.readCount == 0` 且 `writeCount == 0`；另测 `readPlainText()` 挂起期间 `isGestureActive` 变为 `true`，完成后仍按 `GESTURE_IN_PROGRESS` 拒绝且不改文档。
- **T7b（关闭工程期间复制写入未结束）**：用 `Completer` 挂起 `writePlainText()`，在完成前调用 `clearClipboard()` 模拟 `_performOpenHub` / `openPlayPresentation` 关闭工程，此时 `boundDraftId` 保持不变。完成 `Completer` 后断言复制返回 `false`，且 `osClipboardStatus`、`osClipboardErrorCode`、`editMessage` 仍是清空后的值，没有被写回。成功写入和权限失败两条都要覆盖。另测关闭后重开同一草稿：挂起 `writePlainText()`，完成前 `clearClipboard()`，再打开同一草稿，使 `boundDraftId` 不变；完成后断言不把成功或失败状态写回会话，且不恢复会话片段包。粘贴分两条：开始时已有会话快照，以及开始时会话剪贴板为空。两条都挂起 `readPlainText()`，在完成前调用 `clearClipboard()`，此时 `boundDraftId` 与 `projectGeneration` 不变。完成后断言粘贴返回 `false`，且不把 `osClipboardStatus`、`osClipboardErrorCode` 或 `editMessage` 写回已清空的会话。开始时为空、期间没有清空时，仍允许写回诚实拒绝。
- **T7（异步竞态：切草稿与清空剪贴板）**：用 `Completer` 挂起 `readPlainText()`，在完成前切换 `boundDraftId` 或调用 `clearClipboard()`，完成 `Completer` 后断言返回 `false` 且不修改新草稿文档、不污染新草稿状态。
- **T8（严禁后台轮询）**：挂载 `StudioDesktopShellApp(osClipboardAdapter: memoryAdapter)`、打开工作台、点击选区与重绘多帧，不点击复制/粘贴时断言 `memoryAdapter.readCount == 0` 且 `memoryAdapter.writeCount == 0`。
- **T9（既有同步接口零破坏）**：直接调用同步 `session.copySelectedClipsToClipboard()` 与 `session.pasteClipboardAtPlayhead()`，断言仍按 T10 语义成功，且 `memoryAdapter.readCount == 0`、`writeCount == 0`。

## 七、明确不做与共同约束

- 不支持跨工程片段粘贴（维持 `CROSS_PROJECT_CLIPBOARD_UNSUPPORTED`）。
- 不做后台剪贴板轮询，不在焦点切换或定时器里读取系统剪贴板。
- 不新增新的碰撞模式控件或 `auto-close` 移动模式（`auto-close` 留待独立规划）。
- 本轮只接工具栏「复制」「粘贴」按钮，不把 Cmd/Ctrl+C、Cmd/Ctrl+V 接到系统剪贴板。快捷键若要同一语义，另开规划。
- 系统剪贴板信封不含片段内容。粘贴仍使用当前会话里哈希匹配的片段包。关闭或切换工程后会话包被清空，即使系统剪贴板仍留着旧信封，也按 `OS_CLIPBOARD_PAYLOAD_INVALID` 拒绝，不从系统剪贴板重建片段。
- 不修改 `StudioOsClipboardEnvelope` 协议版本（保持 `studio.clip.v1`）。
- 不接线 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`。
- Web 不导入 `package:studio_editor_ui/studio_editor_ui.dart`。
- 不修改远端分支，不合入 `main`，4/4 同意前不编码。
