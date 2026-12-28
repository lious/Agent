# 候选规划 R5：自定义快捷键方案与冲突管理（P-029）

- **日期**：2026-12-28
- **负责助手**：啾啾起草，送字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **对应双总清单**：
  - 主归属：**组 B · 美术设计与商业化 UI 工作台**（剪映式专业交互对齐）
  - 联动项：**组 A · Undo/Redo**（快捷键修改、重置、切换、导入均纳入一步撤销/重做）
- **对应能力对齐项**：`docs/studio/plan/pro-nle-capability-alignment-v1.md` **D8 · P-029（自定义快捷键方案与冲突管理）**，Phase 5F / 5.12 范围中的纯 Dart 与工作台 UI 切片
- **状态**：R5 修订稿。纯文档，零 `.dart` 改动。R1 经字幕导出、音频、跨端、美术设计只读审核，结论均为不通过。R4 已被 R5 取代，复审以 R5 为准。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。

---

## 一、范围与诚实边界

### 1.1 本切片要做什么

在 `6c25c604` 基线上，`packages/studio_interchange/lib/src/keymap/keymap.dart` 已经实现了纯 Dart（无 `dart:io`）的 `KeymapPresetCatalog`，包含 4 套内置预设（`defaultStudio`、`jianyingStyle`、`premiereStyle`、`resolveStyle`）、`applyOverrides`、`detectConflicts`、`exportJson` 与 `importJson`。但 `packages/studio_editor_ui/lib/professional_keymaps.dart` 目前只提供预设下拉选择与只读绑定列表，尚未开放用户自定义改键、冲突消解、保留键拦截与 JSON 导入导出。

本切片补齐以下能力：

1. **自定义改键与单条/全部重置**：用户可在「快捷键方案」面板修改任意动作的快捷键（键名 + 修饰键）、清除绑定、恢复单条默认或恢复当前预设全部默认。
2. **冲突检测与防误触发**：实时展示冲突数量与冲突明细；改键冲突时给出明确提示与「取消 / 替换」选择；存在未消解冲突的按键在运行时拒绝静默执行首个动作，改为提示冲突。
3. **系统/浏览器保留键拦截**：拒绝绑定会破坏系统、浏览器或辅助功能导航的保留键，给出明确原因且不修改原绑定。
4. **自定义方案 JSON 导入/导出**：复用 `KeymapPresetCatalog.exportJson` / `importJson`，提供剪贴板/文本框导出与校验导入，非法文档拒绝覆盖当前配置。
5. **运行时生效与 Undo/Redo**：`selectedProfessionalKeymap` 与 `professionalKeyAction` 读取合并后的有效快捷键方案；所有改动均通过 `session.commitProfessional` 写入工程数据，支持一步撤销/重做。

### 1.2 明确不做与诚实边界

- **不改未覆盖的原有快捷键**：`DesktopKeyRouter` 原有硬编码快捷键表保持不变。专业方案未接管时，按键仍走原路径。专业方案接管后，只有从未被该方案占用、也没有被用户改走或清除的按键，才回落到原路径。被改走或清除的旧按键不再回落。详见第九节。
- **不冒充未接入动作已执行**：预设中未映射到 `DesktopShortcutId` 且非 `openRenderQueue` 的动作，在列表中明确标注「未接入执行器」；触发时继续通过 `session.professionalStatus('快捷键 $action 尚未接入执行器')` 提示，不宣称已打通对应功能。
- **不涉及第三方素材或商标兼容宣称**：`Studio 默认`、`剪映风格`、`Premiere`、`DaVinci Resolve` 仅作为行为映射预设名称，不使用任何第三方图标、配色资产或官方兼容宣称。
- **不改其他子系统**：不改调色页（`professional_workbench_panels.dart`）、节目预览/导出管线（PEC）、音频/字幕/跨端核心逻辑、Agent 时间线路由、SQLite `userVersion = 9`、`task-status.json` 或 `multidevice-status.json`。
- **不宣称真机/浏览器/全量验收通过**：本切片测试仅覆盖云端 Linux 下的单元与 widget 测试；macOS / Windows / iOS / Android 真机键盘布局、物理外接键盘、真实浏览器截键行为及 `I-055` / 六端可视化交互测试均另行验收。

---

## 二、产品界面入口

改动落在已有的快捷键方案入口，不新增顶层孤立入口：

1. **设置中心内嵌入口**：`SettingsCapabilityCenter`（`packages/studio_editor_ui/lib/settings_capability_center.dart`）中点击 `Key('pro-keymap-settings')`（「快捷键方案」），展示 `ProfessionalKeymapsInlinePanel`（`Key('pro-keymap-inline-panel')`）。
2. **弹窗入口**：`showProfessionalKeymaps(...)` 复用同一个 `ProfessionalKeymapsInlinePanel`。
3. **保留既有测试 Key**：保留 `Key('pro-keymap-inline-panel')`、`Key('pro-keymap-presets')`、`Key('pro-keymap-conflicts')`，避免破坏既有回归测试。

---

## 三、数据结构、存储与旧工程兼容

所有数据仍落在同一份工程数据 `controller.session.professionalData`（即 `controller.data`）中，不引入第二套持久化存储，也不升 SQLite schema：

1. **`keymap`（沿用现有键）**：`String`，内置预设 id，默认 `'defaultStudio'`。可选值仍为 `defaultStudio`、`jianyingStyle`、`premiereStyle`、`resolveStyle`。
2. **`keymapOverrides`（新增键）**：`List<Map<String, Object?>>`，按动作存储用户自定义覆盖。每项结构：
   - `op`：`'set'` 或 `'remove'`（单条「恢复默认」直接从该列表中删除对应 `actionId` + `context` 的记录，回落到基础预设）。
   - `actionId`：`String`
   - `context`：`String`（默认 `'global'`）
   - `key`：`String`（`op == 'set'` 时必填）
   - `modifiers`：`List<String>`（`KeyModifier.name` 列表，`op == 'set'` 时必填）
   - `description`：`String`（可选）
3. **`keymapCustomPreset`（新增可选键）**：`Map<String, Object?>?`，仅当用户通过「导入 JSON」载入自定义方案时写入（保存 `KeymapPreset.toJson()` 规范化内容）。若为 `null`，基础方案由 `keymap` 对应的内置预设提供。
4. **有效方案计算（`selectedProfessionalKeymap`）**：
   - 若 `keymapCustomPreset` 非空且可合法反序列化，以其作为 `base`（平台字段按当前运行 `KeymapPlatform` 适配，使 `KeyModifier.primary` 在跨端打开同一工程时自动映射为当前平台的 `⌘` 或 `Ctrl`）；否则以 `KeymapPresetCatalog().builtIn(presetId, platform: platform)` 作为 `base`。
   - 再将 `keymapOverrides` 解析为 `List<KeymapOverride>` 并调用 `KeymapPresetCatalog().applyOverrides(base, overrides)` 得到最终有效 `KeymapPreset`。
5. **旧工程兼容**：
   - 旧工程仅含 `keymap` 或不含任何快捷键键时，`keymapOverrides` 视为空列表、`keymapCustomPreset` 视为 `null`，行为与 `6c25c604` 完全一致。
   - 若 `keymapOverrides` 中出现损坏条目或未知修饰键，跳过该损坏条目并在面板提示「已忽略无效自定义绑定」，不导致崩溃。
6. **Undo / Redo 规则**：
   - 每次单条改键、清除绑定、单条恢复默认、全部重置、切换内置预设、导入 JSON，均只调用一次 `controller.session.commitProfessional(nextData, message: ...)`，保证一步撤销/重做完整恢复 `keymap`、`keymapOverrides`、`keymapCustomPreset` 与 `keymapSuppressedChords`。
   - 切换内置预设下拉框时，清空 `keymapOverrides` 与 `keymapCustomPreset` 并写入新 `keymap`，整次切换作为一步可撤销操作。

---

## 四、改键交互、保留键、冲突规则与输入框保护

### 4.1 改键交互与非键盘捕获替代

每条绑定行显示：动作说明、当前按键标签（`catalog.displayLabel(b, p)`）、执行器状态标签（若 `b.actionId != 'openRenderQueue' && professionalShortcut(b.actionId) == null` 则显式标注「未接入执行器」），以及「修改」与「恢复默认」按钮（按钮最小触控尺寸 `EditingBayTokens.minTouch` = 48px）。

点击「修改」展开该行内联编辑器，提供两种等价操作方式：

1. **表单选择（键盘/读屏/触控通用替代）**：
   - 修饰键勾选：`Primary（⌘/Ctrl）`、`Alt`、`Shift`。
   - 键名输入/选择框：支持单字符键（`A`–`Z`、`0`–`9`、`[`、`]`、`-`、`=`、`,`、`.`、`/`）与常用命名键（`Space`、`ArrowLeft`、`ArrowRight`、`ArrowUp`、`ArrowDown`、`Backspace`、`Delete`、`Home`、`End`、`F1`–`F11`。表单不提供 `F12`，因为 `F12` 是保留键，绑定会被拒绝）。
   - 操作按钮：「应用」、「清除绑定」、「取消」。
2. **按键捕获模式（桌面物理键盘便捷方式）**：
   - 点击「按键录入」后，在局部 `Focus` 捕获下一次 `KeyDownEvent`，自动填充修饰键与键名，不直接落库，仍由用户点击「应用」确认。
   - 按键录入期间，事件在局部被消费，不冒泡至工作台全局 `onKey`，避免误触发剪辑操作。

### 4.2 输入框防误触

- `professionalKeyAction` 继续严格检查 `if (textFieldFocused || event is! KeyDownEvent) return null;`。
- 在 `SettingsCapabilityCenter` 内打开快捷键面板进行键名输入或 JSON 文本框编辑时，`isTextEditingFocus()` 为 `true`，所有全局剪辑快捷键自动屏蔽。
- 注意：当 `c.data['keymap'] == null` 但存在 `keymapOverrides` 或 `keymapCustomPreset` 时，`professionalKeyAction` 仍应生效；仅当三者皆为空时才沿用原有回落行为（不拦截默认 `DesktopKeyRouter`）。

### 4.3 保留键拦截规则

为避免覆盖系统退出、窗口关闭、焦点导航与开发者工具快捷键，在「应用」单条改键与「导入 JSON」校验时，拦截以下保留组合（按解析后的平台修饰键判定）：

- **全平台导航与确认保留键**（无修饰键或仅 `Shift`）：`Tab`、`Escape`、`Enter`。
- **macOS / webMacOS 系统与浏览器保留键**：`Meta+Q`、`Meta+W`、`Meta+H`、`Meta+M`、`Meta+Tab`、`Meta+Space`、`Meta+T`、`Meta+N`、`Meta+L`、`F12`。
- **Linux / Windows / webLinux / webWindows 系统与浏览器保留键**：`Ctrl+W`、`Ctrl+Q`、`Ctrl+T`、`Ctrl+N`、`Ctrl+L`、`Ctrl+Tab`、`Alt+F4`、`Alt+Tab`、`F12`。

命中保留键时：
- 单条改键拒绝写入，在行内显示明确错误提示（例如「`⌘W` 为系统/浏览器保留键，无法绑定」），原绑定保持不变。
- JSON 导入若包含保留键条目，该条目记为 `WarningSeverity.error` 并拒绝覆盖当前方案。

### 4.4 冲突检测与消解规则

1. **面板展示**：
   - 保留 `Key('pro-keymap-conflicts')` 显示 `冲突检测：${conflicts.length}`。
   - 当 `conflicts.isNotEmpty` 时，在其下方列出每条冲突的按键标签与冲突动作列表，并在绑定列表中高亮标注涉及冲突的行。
2. **改键时冲突处理**：
   - 若用户新设定的按键与其他动作冲突，冲突判断忽略 `context`，不直接静默写入，而是在行内弹出清晰冲突提示（列出被占用动作名）并提供两个按钮：「取消」与「替换（清除原动作绑定）」。
   - 选择「替换」时，在同一次 `commitProfessional` 事务中写入当前动作的 `set` 覆盖与原冲突动作的 `remove` 覆盖，一步撤销可同时恢复两条绑定。
3. **运行时冲突防护**：
   - 若当前有效方案中仍存在未消解冲突（例如来自历史导入数据），`professionalKeyAction` 对命中多个动作的按键**不得静默执行第一个匹配动作**，而是返回冲突结果，由 `studio_desktop_shell_app.dart` 的 `onKey` 调用 `session.professionalStatus('快捷键冲突：$label（${actions.join(' / ')}），请在快捷键方案中解决')` 并返回 `KeyEventResult.handled`。

---

## 五、JSON 导入与导出（纯 Dart / Web-safe）

- **导出**：面板提供「导出 JSON」折叠区，展示 `KeymapPresetCatalog().exportJson(effectivePreset)` 的规范化文本，并提供「复制 JSON」按钮（使用 `Clipboard.setData`，不依赖 `dart:io`）。
- **导入**：面板提供「导入 JSON」多行文本框与「校验并导入」按钮：
  1. 调用 `KeymapPresetCatalog().importJson(text)`。
  2. 追加运行本规划 4.3 节的保留键检查。
  3. 若 `result.preset == null` 或存在任意 `WarningSeverity.error`，拒绝覆盖当前工程快捷键，并在面板列出全部错误消息。
  4. 若无错误，通过一次 `commitProfessional` 写入 `keymapCustomPreset` 并清空 `keymapOverrides`；若有非致命 `warning`（如 schema 警告或冲突警告），在状态栏与面板同时提示。

---

## 六、平台差异

| 平台 | Primary 修饰键与显示 | 导入/导出方式 | 交互与布局说明 |
| --- | --- | --- | --- |
| **Linux / Windows 原生 demo** | `Ctrl`（显示 `Ctrl+...`） | 剪贴板复制 + 文本框粘贴，纯内存不写盘 | 宽屏下 `SettingsCapabilityCenter` 为 240px 左栏 + 右侧列表；支持按键捕获与表单改键；Windows 额外提示 `Alt+F4` 保留。 |
| **macOS** | `Meta`（显示 `⌘...`） | 剪贴板复制 + 文本框粘贴 | `usesMetaModifier` 自动切换 `⌘` 显示与匹配；保留键按 macOS 规则拦截 `⌘Q/⌘W/⌘H/⌘M/⌘Tab/⌘Space`。 |
| **Web（webMacOS / webLinux / webWindows）** | 按宿主 OS 自动选 `⌘` 或 `Ctrl` | 剪贴板 + 文本框，零 `dart:io` 导入 | 面板顶部注明「浏览器可能优先拦截 `Ctrl/⌘+W/T/N/L` 等标签页快捷键」。 |
| **iOS** | `detectDesktopInteractionPlatform` 把 iOS 映射为 macOS，主修饰键是 Meta，显示 `⌘` | 剪贴板 + 文本框 | 外接键盘未做真机验收。 |
| **Android** | `detectDesktopInteractionPlatform` 把 Android 归到 Linux，主修饰键是 Ctrl | 剪贴板 + 文本框 | 外接键盘未做真机验收。 |
| **窄屏布局** | 同上，按宿主平台 | 剪贴板 + 文本框 | 设置中心在 `constraints.maxWidth < 600` 时改为纵向布局。工作台紧凑布局的断点是 `mobileCompactBreakpoint = 720`。本规划不使用 680。按钮与表单控件满足 48px 最小触控尺寸，默认提供表单选择改键。 |

---

## 七、改动文件边界与冲突检查

### 7.1 计划改动文件

1. `packages/studio_editor_ui/lib/professional_keymaps.dart`：
   - 有效方案合并（`selectedProfessionalKeymap` 支持 `keymapOverrides` 与 `keymapCustomPreset`）。
   - 保留键校验辅助函数与冲突分辨结果类型。
   - `ProfessionalKeymapsInlinePanel` 扩展：绑定行内联编辑、冲突明细与替换、单条/全部重置、JSON 导出与校验导入、未接入执行器标签。
2. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：
   - `onKey` 处理冲突按键结果，提示冲突而不静默执行首个动作（仅局部几行）。
3. `packages/studio_editor_ui/test/professional_keymaps_custom_test.dart`（新增）：
   - 覆盖 T1–T8 单元与 widget 测试。

### 7.2 与其他并行规划的冲突检查

- 与色轮规划 R4（`professional_workbench_panels.dart` + `professional_workbench_controller.dart`）**零文件重叠**。
- 与本地三份界面打磨候选（`live_caption_overlay.dart`、`sequence_background_rgba_strip.dart`、`cross_device_project_handoff_panel.dart`）**零文件重叠**。
- 不修改 `packages/studio_interchange` 已有公共 API 签名，直接复用其既有导出能力。

---

## 八、测试计划（云端 Linux `flutter test`）

审核齐 4/4 并编码完成后，执行以下自动化测试：

- **T1（有效方案与旧工程兼容）**：无 `keymapOverrides` / `keymapCustomPreset` 时，`selectedProfessionalKeymap` 与旧行为一致；损坏覆盖条目被安全忽略而不崩溃。
- **T2（自定义改键与跨端修饰键 + Undo/Redo）**：修改 `splitEdit` / `playPause` 绑定后，`professionalKeyAction` 在 `macOS`（`Meta`）与 `linux`/`windows`（`Ctrl`）下均按新按键生效；一步撤销后恢复旧绑定，重做后恢复新绑定。
- **T3（冲突检测、替换与运行时防双触发）**：绑定冲突按键时出现冲突提示；点「替换」在同一事务内清除原动作绑定并支持一步撤销还原双动作；存在未消解冲突时，`onKey` 不静默执行首个动作并写入冲突状态提示。
- **T4（保留键拦截）**：尝试绑定 `Meta+Q` / `Meta+W`（macOS）与 `Ctrl+W` / `Alt+F4` / `Tab` / `F12`（Linux/Windows）均被拒绝，原绑定不变。
- **T5（输入框保护）**：`textFieldFocused: true` 时，自定义快捷键与预设快捷键均返回 `null`，不触发剪辑操作。
- **T6（JSON 导出与导入往返）**：导出当前含覆盖的方案后再导入，绑定完整还原且支持一步撤销；非法 JSON、未知修饰键、含保留键的 JSON 均报错且不覆盖当前配置。
- **T7（切换预设、重置与未接入动作诚实标注）**：切换内置预设清空覆盖并可一步撤销恢复；「恢复全部默认」清空覆盖；未映射到 `DesktopShortcutId` 的动作在 UI 标示「未接入执行器」，触发时只报状态。
- **T8（窄屏布局与 Web-safe 边界）**：在 390px 窄屏下 `ProfessionalKeymapsInlinePanel` 无溢出、按钮满足 48px 触控高度、表单改键可用；确认新增/修改文件零 `dart:io` 导入。

测试结果只记为云端 Linux `flutter test` 通过，不标为真机、浏览器实测、全量测试或六端可视化交互测试通过。


---

## 九、R2 修订：回落、冲突、接管、键名和导入显示

### 9.1 专业方案何时接管

`professionalKeyAction` 在 `6c25c604` 里于 `c.data['keymap'] == null` 时直接返回未命中。默认工程没有写入 `keymap`，所以默认仍走 `DesktopKeyRouter`。

R2 规定接管条件：

- `keymap` 是四套内置预设之一，或
- `keymapOverrides` 非空，或
- `keymapCustomPreset` 非空。

默认工程里，用户第一次改键、清除绑定或导入 JSON 时，同一次 `commitProfessional` 写入 `keymap: 'defaultStudio'`（若当时已选其他内置预设，则写入该预设），并写入对应覆盖或自定义方案。从这一步起，专业方案接管按键。撤销这一步后，若三个条件都不再满足，回到原来的路由器路径。

接管之后，原有路由器只处理专业方案从未占用的按键。

### 9.2 被改走或清除的旧按键不再回落

专业方案接管时，先算出「被抑制的组合」：

- 当前基础方案（内置预设，或导入的自定义方案）里出现过的按键组合；
- 加上 `keymapOverrides` 里曾经写入过、后来又被改走或清除的组合。

若某个组合现在不在有效方案的任何绑定里，但它属于上述被抑制的组合，则这次按键视为已处理：不执行动作，也不交给 `DesktopKeyRouter`。

若某个组合既不在有效方案里，也不属于被抑制的组合，才回落到 `DesktopKeyRouter`。

因此，把 `playPause` 从 Space 改到 P 之后，按 P 播放或暂停，按 Space 不再播放或暂停。清除 `playPause` 的绑定后，Space 同样不再经路由器播放或暂停。

### 9.3 冲突不按 context 分开

冲突检测和运行时判断都忽略 `context`。同一组修饰键加规范键名，只要对应两个及以上动作，就算冲突，即使一个是 `timeline`、一个是 `global`。

面板冲突数按这个规则统计。改键撞上另一个 `context` 的同一组合时，同样给出「取消 / 替换」。

运行时若该组合仍对应多个动作，不执行其中任何一个，并提示冲突。

### 9.4 冲突和抑制不能用未命中表示

运行时结果分成四种，不能都用 `null` 表示：

- 未命中：可以继续交给 `DesktopKeyRouter`，但被抑制的组合除外。
- 命中一个动作：执行该动作。
- 冲突：返回已处理，提示冲突，不进入路由器。
- 被抑制：返回已处理，不执行动作，不进入路由器。

`onKey` 在冲突和被抑制时返回 `KeyEventResult.handled`。

### 9.5 规范键名

存储和匹配都使用规范键名，不使用 `logicalKey.keyLabel` 的显示文字。

- `LogicalKeyboardKey.space` 对应 `Space`
- 方向键对应 `ArrowLeft`、`ArrowRight`、`ArrowUp`、`ArrowDown`
- `LogicalKeyboardKey.backspace` 对应 `Backspace`
- `LogicalKeyboardKey.delete` 对应 `Delete`
- `Home`、`End`、`Escape`、`Enter`、`Tab` 使用这些规范名
- `F1` 到 `F12` 使用 `F1` 到 `F12`
- 字母存为大写 `A` 到 `Z`，数字为 `0` 到 `9`

匹配时按 `LogicalKeyboardKey` 映射到规范键名，再与绑定比较。按键录入捕获到的键也按同一规则存成规范键名。现有预设里的 `Space`、`Backspace`、`Delete` 必须仍能命中。

### 9.6 导入后的预设下拉框

现有下拉框的选项只有四套内置预设。导入的自定义方案如果 `id` 不是这四个之一，下拉框增加一项「自定义」，值为 `custom`，并选中这一项。不把未知 `id` 直接当作下拉框的 `value`。

### 9.7 与 D8 草稿的关系

`capability-d8-workspace-interaction-20261228.md` 里的 P-029 由本规划取代。D8 的送审范围是 P-030、P-031、P-032，D8 不再改 `professional_keymaps.dart`。

### 9.8 补充测试

- **T9**：专业方案接管后，把 `playPause` 从 Space 改到 P，按 P 触发播放或暂停，按 Space 不触发，也不经 `DesktopKeyRouter` 触发。清除 `playPause` 后，Space 同样不触发。
- **T10**：从未被专业方案占用的按键，仍按原路径回落。
- **T11**：`timeline` 的 `razor` 与某个 `global` 动作使用同一组合时，面板提示冲突；若冲突未消解，运行时报告冲突，不执行其中任何一个，也不进入路由器。
- **T12**：方向键等命名键按规范键名绑定后能触发。`Space`、`Backspace`、`Delete` 仍能命中现有预设。
- **T13**：默认工程第一次改键后，专业方案接管。撤销这一步后，回到原来的路由器路径。
- **T14**：导入 `id` 不是四套内置预设的自定义方案后，下拉框显示「自定义」，不触发断言。


## 十、R3 修订：录入修饰键、导入修饰键和窄屏断点

### 10.1 按键录入时的主修饰键

按键录入捕获到当前平台的主修饰键时，存为 `primary`，不存成 `meta` 或 `ctrl`。

- macOS 和 iOS 上，⌘ 存为 `primary`。
- Linux、Windows 和 Android 上，Ctrl 存为 `primary`。

这样同一工程换到另一端打开时，`primary` 会映射为该端的 ⌘ 或 Ctrl。

如果用户同时按下了并非当前平台主修饰键的另一个修饰键，例如 macOS 上的 Ctrl，则按实际按下的 `ctrl` 或 `meta` 存储，不改成 `primary`。

### 10.2 导入 JSON 里的显式修饰键

导入的 JSON 如果带显式 `meta` 或 `ctrl`，保持原样，不转换成 `primary`。只有 `primary` 在跨端打开时按当前平台映射。显式 `meta` 在 Linux 或 Windows 上仍表示 Meta，显式 `ctrl` 在 macOS 上仍表示 Ctrl。

### 10.3 补充测试

- **T15**：在 macOS 上录入 ⌘ 加某个键，存储为 `primary`。同一绑定在 Linux 或 Windows 上按 Ctrl 加该键生效。
- **T16**：导入带显式 `meta` 的 JSON 后，该修饰键仍是 `meta`，不改成 `primary`。
- **T17**：设置中心宽度小于 600 时使用纵向布局。不把 680 当作断点。


## 十一、R4 修订：抑制集合的持久化

第 9.2 节的被抑制组合不能只从当前 `keymapOverrides` 推出来。覆盖记录按动作保存，单条恢复默认会删掉对应记录，再次改键会替换原来的 `set`。例如把 `playPause` 从 Space 改到 P，再改到 Q，P 已经不在基础方案里，也不在当前覆盖里。

新增工程数据键 `keymapSuppressedChords`：

- 类型：字符串列表。每一项是规范化后的组合，包含修饰键和规范键名，不包含 `context`。
- 专业方案接管后，只要某个组合曾经出现在基础方案里，或者曾经被用户绑定过，就把它加入这个列表。之后这个组合被改走、清除或被另一次改键替换，列表里仍然保留。
- 单条恢复默认、全部重置、再次改键，都不从 `keymapSuppressedChords` 删除已经记录的组合。
- 切换到另一套内置预设时，把新预设基础方案里的组合并入这个列表，已经记录的组合仍保留。
- 运行时：有效方案没有绑定该组合，且该组合在 `keymapSuppressedChords` 里，则视为被抑制，不执行动作，也不交给 `DesktopKeyRouter`。
- `keymapSuppressedChords` 随工程保存在 `professional` 数据里，并进入撤销快照。撤销一次改键时，同时恢复该步之前的抑制列表。
- 旧工程没有这个键时，视为空列表。只有在专业方案接管之后，才按当时的基础方案补入基础组合；补入发生在第一次改键、清除或导入的同一次提交里。

补充测试：

- **T18**：把 `playPause` 从 Space 改到 P，再改到 Q。按 P 不触发播放或暂停，也不经 `DesktopKeyRouter` 触发。按 Q 触发。保存再打开后，按 P 仍然不触发。
- **T19**：把某个动作改到自定义键后再单条恢复默认，原来的自定义键不经路由器触发原动作。


## 十二、R5 修订：抑制组合的存储形式、重做、导入和 D8

### 12.1 抑制组合保存存储形式

`keymapSuppressedChords` 保存的是存储形式，不是按当前平台解析后的形式。

- 绑定里的 `primary` 在抑制列表里仍保存为 `primary`。
- 显式 `meta`、`ctrl` 保持原样。
- 运行时先按当前平台把 `primary` 解析为 Meta 或 Ctrl，再和按键比较。

因此，在 macOS 上把一个 `primary` 组合改走后，同一工程在 Linux 或 Windows 打开，Ctrl 加该键仍被抑制，不回落到 `DesktopKeyRouter`。

### 12.2 重做、切换预设和导入

- 重做与撤销使用同一份快照，重做后恢复该步之后的 `keymapSuppressedChords`。
- 切换内置预设时，把新预设基础方案里的组合并入抑制列表，已记录的组合保留。
- 导入 JSON 时，把导入方案里的组合，以及导入前有效方案里出现过的组合，并入抑制列表。导入不清空已经记录的组合。
- 改键后再清除该绑定，被清除的自定义组合仍留在抑制列表里。

### 12.3 与 D8 的编码顺序

磁盘上的 `capability-d8-workspace-interaction-20261228.md` 仍在范围里写 P-029 实现，文件边界仍列 `professional_keymaps.dart`。在 D8 修订稿实际删掉这套 P-029 实现和 `professional_keymaps.dart` 之前，不能按专项稿和 D8 同时编码 `professional_keymaps.dart`。P-029 只按本专项稿实施。

### 12.4 补充测试

- **T20**：在 macOS 上把一个 `primary` 组合改走。同一工程在 Linux 或 Windows 上按 Ctrl 加该键，不触发，也不经 `DesktopKeyRouter` 触发。
- **T21**：把动作改到自定义键后再清除。该自定义键不触发，也不经路由器触发。
- **T22**：改键后撤销，再重做。抑制列表分别回到该步之前和该步之后的内容。
