# 组 B #7：键盘快捷键接入复制、粘贴与上/下一个标记（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** 让四个快捷键预设和默认键盘路由都能复制选中片段、在播放头粘贴片段，并跳转到上一个或下一个时间线标记。

**Architecture:** 在 `DesktopShortcutId` 末尾追加四个枚举值，预设和默认路由统一进入 `DesktopWorkbenchSession.handleShortcut`。复制、粘贴复用时间线工具栏按钮现有的会话方法；时间线组件向会话注册手势状态，使键盘与按钮使用同一道守卫。

**Tech Stack:** Flutter / Dart，`packages/studio_editor_ui`，`package:material_ui/material_ui.dart`，`flutter_test`。

- 状态：**规划 R1 已获四方 4/4 同意（音频、跨端、美术设计、字幕导出），编码已完成，待代码 4/4 复测**。实现基于合入主线 `c7ae3ede` 之后的 `33ad0958`。
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 负责：啾啾
- 基线：`feat/studio-foundation-20261125` @ `275759417d7ba8526f7d163828840a710bd5cd47`。下文行号均以此提交为准。
- 分支：`jiujiu/keymap-copy-paste-markers-20261231`
- 对应清单：组 B #7（美术设计与商业化 UI 工作台），衔接组 A #1（Undo/Redo）。
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试；规划使用 `brainstorming`、`writing-plans`）、`docs/plans/HANDOFF.md`。
- 本稿性质：纯规划文档，零 Dart、C++ 或其他产品代码改动。

## 双总清单（完整保留）

### Group A（2026-12-18）
1. Undo/Redo
2. Agent timeline routing
3. Cross-device project interop & archive
4. Background task center
5. Full testing

### Group B
6. Timeline preview & export consistency (PEC)
7. Art design & commercial UI workbench
8. Audio / caption / cross-device specialty-track closure
9. Six-platform full visual interactive testing (paused until feature/UI work finishes)

既有规划中的中文称谓：组 A（2026-12-18 五项）为 1. Undo/Redo、2. Agent 时间线路由、3. 跨端工程互通与归档、4. 后台任务中心、5. 全量测试；组 B 为 时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

组 A 第 5 项全量测试和第 9 项六端全量可视化交互测试继续暂停：iOS、Android、Windows、Linux、macOS、Web 六个平台各自 ≥10000 条互不相同的真实可视化交互用例，等功能与 UI 收口后再做。下文只列本切片的定向测试和回归测试。

## Global Constraints

- 齐 4/4 后才编码；先写测试取得纯 RED，再实现得到 GREEN。
- `studio_editor_ui` 新增代码必须 100% Web-safe；需要 Material 组件时只用 `package:material_ui/material_ui.dart`。不新增 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`。
- 不新增模态弹窗、硬编码 `Color(0x...)`、`DateTime.now` 或 `Timer.`。
- 不烧录字幕或标记，不调用付费 API，不合入 `main`。

## 1. 现状与真实缺口（基线 `27575941`）

1. `packages/studio_interchange/lib/src/keymap/keymap.dart:183-188` 定义四个内置预设。四个预设都列出了复制、粘贴和标记跳转：
   - `defaultStudio`：`gotoPrevMarker` :532-537、`gotoNextMarker` :538-543、`copy` :562、`paste` :563。
   - `jianyingStyle`：:613-618、:619-624、:643、:644。
   - `premiereStyle`：:689-694、:695-700、:719、:720。
   - `resolveStyle`：:775-780、:781-786、:805、:806。
2. `packages/studio_editor_ui/lib/professional_keymaps.dart:822-834` 的 `DesktopShortcutId? professionalShortcut(String action)` 先匹配别名，再按同名 `DesktopShortcutId` 回退。`packages/studio_editor_ui/lib/desktop_interaction.dart:23-56` 的 `enum DesktopShortcutId` 中没有这四个动作。
3. 因此 `professionalActionConnected`（`professional_keymaps.dart:836-837`）返回 false，快捷键面板在 :1323-1324 显示「未接入执行器」。按键时，`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:1113` 只提示「快捷键 … 尚未接入执行器」。
4. 默认路由 `DesktopKeyRouter._raw`（`desktop_interaction.dart:441-532`）也没有 Ctrl/Cmd+C 和 Ctrl/Cmd+V。`DesktopKeyRouter.resolveKeyEvent`（:397-431）当前不读取 Alt。默认路由 :514 把未带主修饰键的 M 一律映射为 `toggleMarker`，所以现在按 Shift+M 或 Alt+M 会添加或删除标记，并产生撤销步骤（`packages/studio_editor_ui/lib/workbench_session.dart:6343-6349`，`void toggleMarker()`）。
5. 复制和粘贴目前只能用鼠标：`packages/studio_editor_ui/lib/pro_timeline_editor.dart:284-310` 的 `pro-timeline-copy`、`pro-timeline-paste` 按钮。标记保存在 `DesktopWorkbenchSession.markers`（`workbench_session.dart:4311`），目前没有上/下一个标记的跳转入口。
6. 前序记录 `docs/plans/candidate-custom-keymaps-p029-20261228-r5.md:32` 只要求未接动作诚实标注「未接入执行器」，没有规定这些动作永久关闭。自定义快捷键本身已经落地，本切片不重做。
7. 已完成项不重复规划：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:57` 的 `_agentCatalogOnlyCapabilityIds` 已为空；Agent 粘贴已在同文件 :2801 起接线。本切片不改 Agent 路由。

## 2. 方案取舍

- **采用：扩展 `DesktopShortcutId`，统一由 `handleShortcut` 执行。** 四个预设和默认路由共用一个执行点，快捷键面板标签由 `professionalActionConnected` 自动更新。
- 不采用：在外壳 `onKey` 中仿照 `openRenderQueue` 单独拦截。默认路由仍需另一条路径，还要额外修改连通性判断。
- 不采用：键盘改走旧的会话内剪贴板 `copySelectedClipsToClipboard` / `pasteClipboardAtPlayhead`。这样会让键盘与工具栏按钮的系统剪贴板校验不一致。

## 3. 键位与交互对齐

### 3.1 键位表

四个预设的现有键位和用户自定义覆盖**原样保留**，只按动作名接上执行器。经核对，四个预设的复制、粘贴键位相同，标记跳转键位并不相同：

| 入口 | `copy` | `paste` | `gotoPrevMarker` | `gotoNextMarker` |
| --- | --- | --- | --- | --- |
| 默认 `DesktopKeyRouter`（未选预设） | Ctrl/Cmd+C | Ctrl/Cmd+V | Alt/Option+M | Shift+M |
| `defaultStudio` | Ctrl/Cmd+C | Ctrl/Cmd+V | Alt/Option+M | Shift+M |
| `jianyingStyle`（剪映风格） | Ctrl/Cmd+C | Ctrl/Cmd+V | Alt/Option+M | Shift+M |
| `premiereStyle`（Premiere 风格） | Ctrl/Cmd+C | Ctrl/Cmd+V | Shift+M | Ctrl/Cmd+Shift+M |
| `resolveStyle`（Resolve 风格） | Ctrl/Cmd+C | Ctrl/Cmd+V | Shift+M | Alt/Option+M |

Windows、Linux 及对应 Web 使用 Ctrl，macOS 使用 Cmd，沿用 `usesMetaModifier`（`desktop_interaction.dart:59-61`）。若强行把四个预设统一成 Alt+M / Shift+M，Premiere 风格和 Resolve 风格下 Shift+M 的方向会反转。因此本切片不改 `keymap.dart`。上表只描述 Studio 当前预设，不宣称与各厂商最新版默认键位逐键相同。

### 3.2 与剪映、Adobe Premiere、DaVinci Resolve 的交互对齐

| 场景 | 对齐的交互习惯 | 本切片行为 |
| --- | --- | --- |
| 复制 | 剪映桌面版选中片段后用 Ctrl/Cmd+C 复制；Premiere、Resolve 在时间线获得焦点时同样复制所选片段。复制不改变序列 | 调用 `copySelectedClipsToOsClipboard`，与工具栏「复制」按钮一致，包含既有复制逻辑带入的链接伙伴。不增加撤销步骤 |
| 粘贴 | 三款编辑器都把片段粘贴到当前播放头；Premiere 还区分普通粘贴和粘贴插入 | 调用 `pasteClipsFromOsClipboard`，起点为 `playheadUs`（`workbench_session.dart:4011`、:4087-4101）。沿用工具栏按钮的默认 `mode: 'reject'`：落点重叠时整次拒绝，不静默覆盖或推开其他片段 |
| 撤销与重做 | 三款编辑器中一次粘贴是一步历史记录 | 一次成功粘贴（含多个片段）只产生一个撤销步骤。`undo()`（:6529）移除本次粘贴的全部片段，`redo()`（:6543）恢复 |
| 文本输入焦点 | 在字幕、工程标题、搜索框中，Ctrl/Cmd+C/V 复制粘贴的是文字 | `isTextEditingFocus`（`desktop_interaction.dart:94-101`）为 true 时，专业预设在 `resolveProfessionalKey`（`professional_keymaps.dart:754-761`）返回 miss，默认路由返回 null，外壳在 `studio_desktop_shell_app.dart:1122` 返回 `KeyEventResult.ignored`。文本框继续使用系统文字复制粘贴，片段剪贴板不被读写 |
| 时间线手势 | 拖动、裁切或缩放时间线期间，不同时粘贴片段 | 任一已挂载 `ProTimelineEditor` 的 `_isTimelineGestureActive`（`pro_timeline_editor.dart:187-191`）为 true 时，键盘复制、粘贴在读写系统剪贴板前拒绝，提示 `GESTURE_IN_PROGRESS`。粘贴读取期间开始手势，由既有回调在写入前再次拒绝。手势期间标记跳转也不移动播放头 |
| 标记跳转 | 剪映用 M 添加标记；Premiere、Resolve 可在标记之间前后跳转，跳转只移动播放头 | 上一个：`session.markers` 中严格小于 `playheadUs` 的最大值。下一个：严格大于 `playheadUs` 的最小值。播放头正在某个标记上时越过该标记；到两端不循环。调用 `scrubTo(int us)`（`workbench_session.dart:5037-5047`），播放中先暂停再定位，预览画面跟随。不产生撤销步骤，不清空重做栈 |
| 裸 M | 三款编辑器都用 M 处理标记 | 保留既有 `toggleMarker` |
| 空状态 | 没有选中片段、没有可用剪贴板或没有相邻标记时，不修改工程 | 使用第 4.5 节的页内提示 |
| 长按 | 长按粘贴不应连续产生大量片段 | 四个新动作不加入 `_repeats`（`desktop_interaction.dart:433-439`）；专业预设只响应 `KeyDownEvent` |

平台差异：Linux、Windows、macOS 与 Web 桌面共用同一套路由。iOS、Android 复用同一纯 Dart 逻辑，连接外接键盘时可使用；触屏用户继续使用已有的 ≥48×48dp「复制」「粘贴」按钮。本切片不新增按钮。

## 4. 详细设计

### 4.1 `desktop_interaction.dart`

1. 在 `enum DesktopShortcutId` 的 `toggleCheatsheet`（:55）之后追加 `copy`、`paste`、`gotoPrevMarker`、`gotoNextMarker`，不改变既有枚举序号。
2. 在 `officialDesktopShortcutSpecs`（:125-306）末尾追加四项，现有速查列表（`desktop_workbench_shell.dart:1923`）会自动显示：
   - `copy`：`复制选中片段`；macOS `⌘C`；Linux/Windows `Ctrl+C`
   - `paste`：`在播放头粘贴片段`；macOS `⌘V`；Linux/Windows `Ctrl+V`
   - `gotoPrevMarker`：`上一个标记`；macOS `⌥M`；Linux/Windows `Alt+M`
   - `gotoNextMarker`：`下一个标记`；macOS `⇧M`；Linux/Windows `Shift+M`
3. 四个新值加入 `textFieldBlockedModifierKeys`（:357-369）；两个标记动作同时加入 `textFieldBlockedSingleKeys`（:337-354），对应 :389-393 的两类判断。
4. `resolve`（:371-395）和 `_raw`（:441-446）各增加具名参数 `bool alt = false`，既有调用保持兼容。`resolveKeyEvent` 用 `HardwareKeyboard.instance.isAltPressed` 读取 Alt 并传入。
5. 在 `primaryModifier` 分支（:449 起）加入 C、V：
   - Ctrl/Cmd+C → `copy`；Ctrl/Cmd+V → `paste`。
   - 同时带 Shift 或 Alt → null。
   - `resolveKeyEvent` 中，若 C 或 V 同时按下了 Control 和 Meta，直接返回 null。错误的主修饰键（macOS 上只按 Ctrl、其他平台只按 Meta）不会得到 `primaryModifier`，也不会触发复制粘贴。
6. 替换 :514 的 M 分支：
   - 裸 M → `toggleMarker`。
   - 仅 Alt+M → `gotoPrevMarker`。
   - 仅 Shift+M → `gotoNextMarker`。
   - Alt+Shift+M → null。
   - 这是**有意的行为变更**：默认路由下 Shift+M 和 Alt+M 不再切换标记。其他按键在按下 Alt 时的既有行为不变。

### 4.2 `professional_keymaps.dart`

在 `professionalShortcut` 的回退分支 :833 之前显式加入：

```dart
  'copy' => DesktopShortcutId.copy,
  'paste' => DesktopShortcutId.paste,
  'gotoPrevMarker' => DesktopShortcutId.gotoPrevMarker,
  'gotoNextMarker' => DesktopShortcutId.gotoNextMarker,
```

用户通过 `setProfessionalKeyBinding`（:551）改绑、`clearProfessionalKeyBinding`（:610）清除或导入自定义方案时，仍按动作名执行。若用户以前把 Ctrl/Cmd+C 分配给了其他动作，专业预设优先（外壳 :1087-1116），保留用户选择。

### 4.3 `workbench_session.dart`：手势注册与执行

在 `DesktopWorkbenchSession`（:697）新增不持久化的状态：

```dart
final Map<Object, bool Function()> _timelineGestureProbes =
    <Object, bool Function()>{};

void registerTimelineGestureProbe(Object owner, bool Function() probe) {
  _timelineGestureProbes[owner] = probe;
}

void unregisterTimelineGestureProbe(Object owner) {
  _timelineGestureProbes.remove(owner);
}

bool get isTimelineGestureActive =>
    _timelineGestureProbes.values.any((probe) => probe());
```

注册方是 Flutter `State`，使用身份相等，多个时间线实例不会互相覆盖。注册和注销不通知监听器，不写快照或 JSON。会话 `dispose`（:1154）中清空该 Map。

`handleShortcut`（:4883-5007）的穷尽 `switch` 新增四个分支，每个分支都 `return`：

```dart
case DesktopShortcutId.copy:
  unawaited(copySelectedClipsToOsClipboard(
    gestureActive: isTimelineGestureActive,
  ));
  return;
case DesktopShortcutId.paste:
  unawaited(pasteClipsFromOsClipboard(
    mode: 'reject',
    gestureActive: isTimelineGestureActive,
    isGestureActive: () => isTimelineGestureActive,
  ));
  return;
case DesktopShortcutId.gotoPrevMarker:
  gotoPreviousMarker();
  return;
case DesktopShortcutId.gotoNextMarker:
  gotoNextMarker();
  return;
```

将 :14 的 `import 'dart:async' show scheduleMicrotask;` 扩展为 `import 'dart:async' show scheduleMicrotask, unawaited;`。

现有两个方法不改：`Future<bool> copySelectedClipsToOsClipboard({bool gestureActive = false})`（:4149）和 `Future<bool> pasteClipsFromOsClipboard({String mode = 'reject', bool gestureActive = false, bool Function()? isGestureActive})`（:4215-4219）。保留切草稿、代次、清空剪贴板以及同工程 `studio.clip.v1` 校验。异步完成后的处理与工具栏按钮一致。

### 4.4 标记跳转

```dart
bool gotoPreviousMarker() => _gotoMarker(forward: false);
bool gotoNextMarker() => _gotoMarker(forward: true);

bool _gotoMarker({required bool forward}) {
  if (isTimelineGestureActive) {
    professionalStatus('时间线手势进行中，无法跳转标记（GESTURE_IN_PROGRESS）');
    return false;
  }
  final sorted = List<int>.of(markers)..sort();
  int? target;
  if (forward) {
    for (final m in sorted) {
      if (m > playheadUs) {
        target = m;
        break;
      }
    }
  } else {
    for (final m in sorted.reversed) {
      if (m < playheadUs) {
        target = m;
        break;
      }
    }
  }
  if (target == null) {
    final base = forward ? '没有下一个标记' : '没有上一个标记';
    professionalStatus(markers.isEmpty ? '$base：当前时间线没有标记' : base);
    return false;
  }
  if (target < 0 || target > timelineDurationUs) {
    professionalStatus('标记位于当前时间线范围之外，未跳转');
    return false;
  }
  scrubTo(target);
  professionalStatus(forward ? '已跳转到下一个标记' : '已跳转到上一个标记');
  return true;
}
```

- 只排序副本，不改写 `markers`。恢复工程时 :5988 直接读取已存列表，因此不假定列表一定有序。重复标记不会让播放头停在原地。
- 只使用工作台 `session.markers`，即 M 键切换、保存和撤销恢复所用的同一份标记，不合并音频节拍标记或文档章节标记。
- 超范围检查避免 `scrubTo` 把播放头静默截断到时间线端点。
- 失败时不移动播放头，也不改变播放状态。
- 成功和失败都不调用 `_pushUndo()`，`editVersion`（:1184）不变。`professionalStatus` 位于 :1026-1029。

### 4.5 页内反馈

所有提示写入 `editMessage`（`workbench_session.dart:4313`），由 `pro_timeline_editor.dart:718`、:729 页内显示。

| 情况 | 反馈 |
| --- | --- |
| 复制时未选中片段 | 「未选中可复制的片段」（:4036-4042），保留原剪贴板 |
| 复制成功 | 「已复制 N 个片段到会话与系统剪贴板」（:4202） |
| 系统剪贴板写入被拒绝 | 「已复制到会话剪贴板，但系统剪贴板写入被拒绝（…）」（:4208） |
| 粘贴时剪贴板为空或内容无效 | 「系统剪贴板内容无效或与当前会话不匹配（OS_CLIPBOARD_PAYLOAD_INVALID）」（:4128-4145） |
| 跨工程粘贴 | 既有 `CROSS_PROJECT_CLIPBOARD_UNSUPPORTED` 提示 |
| 落点重叠或目标锁定 | 沿用 `PasteClips` 的拒绝结果（:4087-4101），不写入 |
| 粘贴成功 | 「已粘贴剪贴板片段」（:4097） |
| 手势进行中 | 复制、粘贴沿用既有 `GESTURE_IN_PROGRESS` 提示；标记跳转显示「时间线手势进行中，无法跳转标记（GESTURE_IN_PROGRESS）」 |
| 系统剪贴板忙 | 「系统剪贴板操作进行中，请稍后重试（OS_CLIPBOARD_BUSY）」 |
| 无相邻标记 | 「没有上一个标记」或「没有下一个标记」；列表为空时附加「：当前时间线没有标记」 |

### 4.6 `pro_timeline_editor.dart`：注册手势状态

手势状态目前是 `_ProTimelineEditorState` 的私有字段，会话和外壳读不到。不注册的话，键盘会绕过按钮已有的手势守卫。

- 新增 `initState`：调用 `super.initState()`，再调用 `widget.session.registerTimelineGestureProbe(this, () => mounted && _isTimelineGestureActive)`。
- `didUpdateWidget`（:234-241）：若会话实例变化，从 `oldWidget.session` 注销，并向新会话注册。
- `dispose`（:223-227）：先注销，再调用 `super.dispose()`。
- 现有两个按钮不改。产品代码中 `ProTimelineEditor` 挂载于 `desktop_workbench_shell.dart:1781`。未挂载时间线时没有活动手势，probe 返回 false。

### 4.7 `studio_desktop_shell_app.dart`：作用范围与回退

外壳 `StudioDesktopShellAppState.onKey`（:1083-1129；类定义 :303）覆盖所有路由。为避免在创作主页、Agent 页等位置误动时间线，或抢走其他页面的文字复制：

1. 专业预设分支 :1109-1111：若结果属于四个新动作，且 `route != StudioDesktopRoute.workbench`（`route` :325），返回 `KeyEventResult.ignored`。
2. 默认路由分支 :1122 之后：若 `id` 属于四个新动作，
   - 不在工作台路由 → 返回 `ignored`。
   - `professionalKeymapTakesOver(session.professional.data)`（`professional_keymaps.dart:214-217`）为 true → 返回 `ignored`。否则 Premiere 风格下未使用的 Alt+M 会被默认路由解释成「上一个标记」。导入的自定义方案若没有这四个动作，也不隐式启用；用户可重新绑定或恢复预设。
3. 其他既有快捷键的回退不变，保留 `professional_keymaps_custom_test.dart:545` 的 T10。冲突（:1093-1098）和已抑制的键（:1099-1101）继续优先处理。外壳已在 :12 导入 `professional_keymaps.dart`，可直接使用 `professionalKeymapTakesOver`。

## 5. 明确不做：`insertEdit` 与 `overwriteEdit`

**决定：** `insertEdit`（插入编辑）和 `overwriteEdit`（覆盖编辑）不在本切片接线。

**原因：** 剪映和 Premiere 的插入、覆盖需要用户明确选定的源素材。当前素材箱 `packages/studio_editor_ui/lib/media_bin_panel.dart:1457-1477` 使用逐行「插入时间线」按钮，会话中没有「当前选中的素材箱素材」。`DesktopWorkbenchSession.insertClip`（`workbench_session.dart:5712-5774`）默认插入 2 秒片段；桌面外壳按钮在没有预制素材时会插入名为「新素材」的占位片段（`desktop_workbench_shell.dart:1131`、:1143）。

**保留行为：**
- 键位不变：`defaultStudio` 和 `premiereStyle` 为 `,` / `.`，`jianyingStyle` 为 `n` / `b`，`resolveStyle` 为 `F9` / `F10`。
- 两者的 `professionalActionConnected` 保持 false，面板继续显示「未接入执行器」；触发时继续提示尚未接入执行器。
- 默认路由不新增这两组键。
- 这只是本切片的范围划分，不是冻结或拒绝该功能。等会话具备明确的素材箱选中来源后，另立规划接入。

其他不做事项：不新增剪切（Ctrl/Cmd+X）、粘贴属性或跨工程粘贴；不改同步锁、`SetAudioTrackState`、Agent 路由、文档 schema、预览与导出渲染。

## 6. 文件边界

本轮 R1 提交只包含本文件。审核通过后的编码严格限定为以下 8 个文件：

| # | 文件 | 允许的改动 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/desktop_interaction.dart` | 第 4.1 节 |
| 2 | `packages/studio_editor_ui/lib/professional_keymaps.dart` | 第 4.2 节 |
| 3 | `packages/studio_editor_ui/lib/workbench_session.dart` | 第 4.3、4.4 节 |
| 4 | `packages/studio_editor_ui/lib/pro_timeline_editor.dart` | 第 4.6 节 |
| 5 | `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 第 4.7 节 |
| 6 | `packages/studio_editor_ui/test/group_b_keymap_copy_paste_markers_20261231_test.dart` | 新增 T1–T6 |
| 7 | `packages/studio_editor_ui/test/professional_keymaps_custom_test.dart` | 仅第 6.2 节 |
| 8 | `docs/plans/2026-12-31-keymap-copy-paste-markers-r1.md` | 记录审核与实施结果，追加「文档修改记录」 |

不改 `packages/studio_interchange/lib/src/keymap/keymap.dart`、`os_clipboard.dart`、`media_bin_panel.dart` 和任何宿主 app。`docs/plans/HANDOFF.md` 留到入库时由负责入库的一方更新。需要超出边界时，先补充规划并重新送审。

### 6.1 与在途切片的零冲突检查

| 在途切片 | 其涉及文件 | 与本切片交集 |
| --- | --- | --- |
| M41（代码 `83b1f135`） | `packages/studio_editor_ui/lib/creation_hub.dart`、`packages/studio_editor_ui/test/creation_hub_m41_20261231_test.dart`、`docs/plans/2026-12-31-slice-m41-creation-hub-polish.md` | 无 |
| M42（规划 `be105341`） | `packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`、`packages/studio_editor_ui/test/project_asset_lifecycle_controls_m42_20261231_test.dart`、`docs/plans/2026-12-31-slice-m42-project-asset-lifecycle-strip-polish.md` | 无 |
| C33（规划 `7bdc2269`） | `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`、`packages/studio_editor_ui/test/caption_sidecar_delivery_package_c33_20261231_test.dart`、`docs/plans/2026-12-31-slice-c33-caption-sidecar-delivery-package-polish.md` | 无 |
| PEC 调节图层 R3（`572e793e`） | `docs/plans/2026-12-31-group-b-pec-adjustment-layer-r3.md` 第 6 节全部 15 个文件，包括 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`、`packages/studio_motion_fx/lib/studio_motion_fx.dart`、`packages/studio_document/lib/program_compositor_contract.dart`、`packages/studio_document/lib/export_timeline_clone.dart`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_editor_ui/lib/program_compositor_monitor.dart`、`packages/studio_editor_ui/lib/professional_workbench_controller.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart`、`packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`、`apps/studio_web/lib/wasm_program_compositor.dart` 及其中 5 个测试文件 | 无 |

编码前和送代码复测前，用 `comm -12` 对比本分支改动文件与上述清单，预期输出为空。

### 6.2 既有断言的明确更新

`packages/studio_editor_ui/test/professional_keymaps_custom_test.dart:468` 当前断言：

```dart
expect(professionalActionConnected('copy'), isFalse);
```

本切片有意接通复制，因此在 GREEN 阶段把该行替换为：

```dart
expect(professionalActionConnected('copy'), isTrue);
expect(professionalActionConnected('paste'), isTrue);
expect(professionalActionConnected('gotoPrevMarker'), isTrue);
expect(professionalActionConnected('gotoNextMarker'), isTrue);
expect(professionalActionConnected('insertEdit'), isFalse);
expect(professionalActionConnected('overwriteEdit'), isFalse);
```

保留 :469（`playPause` 为 true）和 :470（页面仍有「未接入执行器」）。另加逐行检查：快捷键面板行的 Key 为 `pro-keymap-row-<actionId>-<context>`（`professional_keymaps.dart:1303`）。`pro-keymap-row-insertEdit-global` 和 `pro-keymap-row-overwriteEdit-global` 内仍有「未接入执行器」，四个新接通动作的行内没有该文字。

## 7. 纯 RED → GREEN 测试矩阵

新增测试文件必须能在未改动产品代码的基线上编译。RED 阶段只通过外壳按键、`professionalActionConnected` 的字符串参数和既有会话 API 驱动，不引用新增枚举值或新增方法，确保 RED 是行为断言失败，而不是编译错误。

夹具沿用 `packages/studio_editor_ui/test/group_b_os_clipboard_workbench_20261229_test.dart:15-34`、:66-150：调用 `session.bindDraft(draftId: ...)`，用 `commitProfessional` 放入 V1 上 0–4,000,000 µs 的视频片段，注入 `MemoryOsClipboardAdapter`（`packages/studio_editor_ui/lib/os_clipboard.dart:32`）。外壳挂载沿用 `professional_keymaps_custom_test.dart:111-131`。五行入口指默认路由（不设置 keymap）加四个预设；预设通过 `session.commitProfessional({...session.professional.data, 'keymap': presetId})` 设置。每个入口使用独立会话。按键使用真实的 `tester.sendKeyDownEvent` / `sendKeyEvent` / `sendKeyUpEvent`，发到外壳焦点 `desktop-shell-focus`（`studio_desktop_shell_app.dart:1374`），并在每次操作后 pump。

| 编号 | 操作 | 断言 | 基线 RED 预期 |
| --- | --- | --- | --- |
| T1 复制 | 五行入口选中片段后按 Ctrl+C；默认路由和 `jianyingStyle` 另测 macOS Cmd+C 及错误的 Ctrl+C。取消选择后再复制。发送一次长按重复事件 | 成功时 `hasClipboard` 为 true，写入次数 +1，内容为同工程 `studio.clip.v1`；片段和 `editVersion` 不变。macOS Ctrl+C 不复制。未选中时显示「未选中可复制的片段」，原剪贴板和写入次数不变。重复事件不再复制 | 不复制、不写入，断言失败 |
| T2 粘贴与单步撤销 | 五行入口复制后 `scrubTo(10000000)`，再按 Ctrl/Cmd+V；随后按 Ctrl/Cmd+Z、Ctrl/Cmd+Shift+Z。另测播放头在原片段内粘贴、空剪贴板、跨工程剪贴板、Ctrl+Shift+V | 播放头处新增片段，保留源素材、增益和静音。一次撤销移除新增片段，一次重做恢复。重叠粘贴被拒绝。空内容和跨工程分别显示 `OS_CLIPBOARD_PAYLOAD_INVALID`、`CROSS_PROJECT_CLIPBOARD_UNSUPPORTED`。所有失败和 Ctrl+Shift+V 都不改变片段或撤销历史 | 片段数不增加，断言失败 |
| T3 文本框焦点 | 默认路由和 `jianyingStyle` 下，先在时间线复制片段；点击 `workbench-title`（`desktop_workbench_shell.dart:828-832`）打开 `workbench-title-field`（:838）。用 `SystemChannels.platform` 模拟系统文字剪贴板。选中标题文字后按 Ctrl/Cmd+C，再把文字剪贴板设为另一段文字并按 Ctrl/Cmd+V；再按 Shift+M、Alt+M | 文字被正常复制并插入标题框；片段剪贴板适配器的读写次数、片段数和播放头不变。退出标题编辑、焦点回到外壳后，Ctrl/Cmd+C 恢复复制片段 | 最后一步退出文本框后无法复制片段，断言失败 |
| T4 手势守卫 | 复制一个片段后，用 `tester.startGesture` 按住 `pro-timeline-pinch-surface`（`pro_timeline_editor.dart:618-619`）上的点，期间发送粘贴、复制和标记跳转；抬起后重试。另用延迟读取适配器（参照剪贴板测试 :35-62 的 `_PendingOsClipboardAdapter`），在粘贴等待读取时按下指针 | 手势期间复制、粘贴的 `osClipboardErrorCode` 为 `GESTURE_IN_PROGRESS`（getter `workbench_session.dart:4020`），系统剪贴板读写次数不增加，片段和播放头不变。读取途中开始手势也不写入。抬起后粘贴成功。卸载外壳后不再保留手势状态，不抛异常 | 基线按键不产生 `GESTURE_IN_PROGRESS`，断言失败 |
| T5 标记跳转 | 设置 `session.markers = [3000000, 1000000, 2000000, 2000000]`。做一次编辑并撤销，留下重做状态。五行入口按第 3.1 节各自键位，从 0 向后跳转，再向前跳转。另测空标记、播放中跳转、默认路由裸 M 和 Alt+Shift+M | 向后依次为 1000000、2000000、3000000；向前为 2000000、1000000。到两端再按，播放头不变，显示「没有下一个标记」或「没有上一个标记」；空列表显示「当前时间线没有标记」。标记列表和 `editVersion` 不变，`canRedo` 仍为 true。播放中跳转后停止播放。裸 M 仍切换标记；Alt+Shift+M 不改标记 | 默认路由 Shift+M 会增删标记；预设下播放头不动，断言失败 |
| T6 自定义、排除项与作用范围 | 打开 `ProfessionalKeymapsInlinePanel`（`professional_keymaps.dart:918`）；把 `copy` 改绑到 P，再清除；在 `premiereStyle` 按 Alt+M；触发四个预设各自的插入和覆盖键；切到非工作台路由后按 Ctrl+C。挂载 390×844 和 1280×800 两种尺寸 | 四个新动作的面板行没有「未接入执行器」；`insertEdit`、`overwriteEdit` 仍显示该标签，触发后时间线不变并提示尚未接入执行器。改绑后旧键失效、新键生效；清除后不回退。Premiere 风格 Alt+M 不移动播放头。非工作台路由不复制片段。两种尺寸无溢出 | 面板仍把复制标为未接入，断言失败 |

T3、T4 的补充说明：T3 退出标题编辑时把焦点请求回 `desktop-shell-focus` 的 `FocusNode`。标题编辑结束本身可能触发既有标题提交，断言只比较片段和片段剪贴板。T4 在指针按下前记录初始状态；若按下位置位于片段上，抬起可能改变选择，因此手势结束后、重试粘贴前只需确认剪贴板内容仍在。

## 8. 执行步骤与串行回归

- [ ] **Step 1：** 四方 4/4 同意后，在本独立分支新增第 7 节测试文件，不改任何 `lib/` 文件。
- [ ] **Step 2：** 在 `packages/studio_editor_ui` 运行 `flutter test --no-pub --concurrency=1 test/group_b_keymap_copy_paste_markers_20261231_test.dart`。预期退出码非 0，T1–T6 因行为断言失败；记录 RED 输出。
- [ ] **Step 3：** 按第 4 节修改 5 个产品文件，并按第 6.2 节更新既有断言。
- [ ] **Step 4：** 重跑 Step 2 命令，预期 T1–T6 全部通过。
- [ ] **Step 5：** 在 `packages/studio_editor_ui` 运行下列串行回归；随后在仓库根目录对应包运行键位目录测试。

```bash
cd packages/studio_editor_ui
flutter test --no-pub --concurrency=1 \
  test/group_b_keymap_copy_paste_markers_20261231_test.dart \
  test/professional_keymaps_custom_test.dart \
  test/group_b_os_clipboard_workbench_20261229_test.dart \
  test/os_clipboard_test.dart \
  test/commercial/commercial_platform_shortcuts_test.dart \
  test/workbench/pro_timeline/pro_timeline_test.dart \
  test/workbench/creation_hub/studio_platform_ux_test.dart \
  test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart \
  test/marker_edit_ui_test.dart \
  test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart

cd ../studio_interchange
dart test --concurrency=1 test/keymap_catalog_test.dart
```

以上既有测试文件均已在 `27575941` 核实存在。`studio_interchange` 使用纯 Dart 的 `package:test`。

- [ ] **Step 6：** 在 `packages/studio_editor_ui` 对第 6 节文件 1–7 运行 `flutter analyze --no-pub <files>`，预期无新增 error、warning。运行 `git diff --check`，检查新增行的红线，并复查第 6.1 节零冲突。
- [ ] **Step 7：** 更新本文档修改记录，提交到独立分支，送四方代码复测。不自动推送。

## 9. 诚实边界与 UI 红线

- 当前仅为规划，不代表功能已实现。
- 验证只在云端 Linux 上进行静态检查和串行 Flutter 测试。macOS、Windows 键位通过平台参数模拟，不宣称物理真机、真实浏览器、六端全量、付费接口或商店发行验收通过。
- 不宣称 PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- 不把字幕或标记烧录进 MP4 或预览。
- 新增产品代码 100% Web-safe，使用 `package:material_ui/material_ui.dart`；零模态弹窗、零 `DateTime.now`、零 `Timer.`、零硬编码颜色。现有 `pro_timeline_editor.dart` 中的局部计时器不扩大使用。
- 不启用 `insertEdit`、`overwriteEdit`，不伪造素材来源。
- 不合入 `main`，不 force-push。

## 10. 四方审核重点

- **字幕导出：** 字幕文本输入中 Ctrl/Cmd+C/V 仍操作文字；不改字幕导出，不烧录。
- **音频：** 粘贴保留既有音频增益和静音元数据；不改 `SetAudioTrackState`、同步锁和音频播放路径。
- **跨端：** 沿用同工程系统剪贴板校验和切草稿守卫；Web-safe。
- **美术设计：** 第 3.1 节各预设键位保留现有定义；页内提示清楚；插入和覆盖继续诚实标注。

## 文档修改记录

| 日期 | 版本 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | 全文 | 无此文档；四个快捷键动作已在预设中列出但没有执行器 | 基于 `27575941` 新增 R1：规划复制、粘贴、上一个标记、下一个标记四个快捷键；保留各预设现有键位；明确 `insertEdit`、`overwriteEdit` 不在本切片范围；写明文件边界、零冲突检查、RED → GREEN 测试和串行回归 | 用户要求持续推进真实功能缺口，并在规划细节上对齐剪映与 Adobe 交互 |
| 2026-12-31 | R2 | 状态、第 7–8 节实施记录 | 规划 R1，待四方复审 0/4；尚未编码 | 记录四方 4/4 规划同意。纯 RED：仅新增测试、零 lib 改动，T1–T6 均为行为断言失败，退出码 1。GREEN：接通复制、粘贴、上一个标记、下一个标记；四套预设保留各自键位；默认路由裸 M 仍切换标记，Alt+M / Shift+M 分别跳到上一个 / 下一个标记。insertEdit 与 overwriteEdit 仍未接入。T5 曾失败：测试用 toggleSnapping 后 undo，而 toggleSnapping 不入撤销栈，撤销把预设选择撤掉，Premiere / Resolve 因此落到默认路由；空标记且播放中时，pump 会让播放头继续前进，断言把播放推进误判为跳转。修正测试后 T1–T6 为 6/6。analyze 无 error、无 warning，3 条 info 与基线相同。按规划在 packages/studio_editor_ui 串行回归：新测试 6/6，professional_keymaps_custom 20 通过 / 1 失败（T8 从包目录读仓库相对路径，基线同样失败；从仓库根目录 21/21），OS 剪贴板工作台 12/12，os_clipboard 9/9，commercial_platform_shortcuts 7 通过 / 1 失败（基线同样失败），pro_timeline 17/17，studio_platform_ux 11/11，U9 5 通过 / 1 失败（基线同样失败），marker_edit_ui 0 通过 / 1 失败（基线同样失败），U3 12/12；studio_interchange keymap_catalog 7/7。双总清单原文保留。 | 规划 4/4 通过后按纯 RED → GREEN 编码，并保留组 A / 组 B 双总清单 |
