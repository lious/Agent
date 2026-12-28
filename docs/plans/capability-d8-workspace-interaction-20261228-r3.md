# 候选规划：D8 多端专业交互与工作区管理（P-030、P-031、P-032，R3）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R2 复审中跨端不通过，现修订为 **R3（待 4/4 复审）**。R2 已被 R3 取代。
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：**仅 P-030、P-031、P-032**（P-029 已完全移出本规划，由专项稿 `candidate-custom-keymaps-p029-20261228-r5.md` 覆盖）
- **双总清单归属**：组 B 第 2 项美术设计与商业化 UI 工作台；组 B 第 3 项跨端专项线收口；组 A 第 3 项跨端工程互通与归档（跨端能力协商）。

> **P-029 边界声明**：P-029（自定义快捷键方案与冲突管理）的全部实现范围、文件边界（含 `professional_keymaps.dart`）与测试矩阵已从本文件中**彻底删去**，以专项稿 `candidate-custom-keymaps-p029-20261228-r5.md` 为唯一准据。本文件仅在现状一节保留 P-029 的一句话现状索引，不规划任何 P-029 编码。

## 一、现状（对照 `6c25c604` 源码）

### P-029 自定义快捷键方案与冲突管理 — 现状索引（不在本规划范围）

- 当前设置页有 `ProfessionalKeymapsInlinePanel` 只读方案切换；完整改键、冲突管理与导入导出由专项稿 `candidate-custom-keymaps-p029-20261228-r5.md` 规划与审核，本文件不触碰 `professional_keymaps.dart`。

### P-030 自定义工作区布局保存 — 部分

- `WorkbenchWorkspacePreset` 有 `edit`、`color`、`captions`、`play`、`diagnostics` 五个内置预设，只切换左栏目的地和检查器页签。
- 桌面有左右分隔条；没有保存命名布局、选择/删除命名布局或重开恢复分隔位置的代码。

### P-031 触控板手势与移动端精简映射 — 部分，真机受阻

- `TimelineTouchGestureCoordinator` 定义捏合缩放优先、长按多选、拖动预览；它被 `TouchTrimPreviewController` 使用，由 `StudioDesktopShellApp` 创建。
- **时间线缩放现状（源码核实）**：`pro_timeline_editor.dart` 中**没有缩放按钮**；时间线缩放 `s.zoom` 通过快捷键 `zoomTimeline`（`workbench_session.dart:1812-1824`）以及桌面主修饰键 + 滚轮（`DesktopPointerIntent.zoomTimeline`，`desktop_interaction.dart:537-546`）触发，尚未接入时间线上的捏合/触控板缩放手势。
- macOS 触控板、iOS、Android 真机没有证据。

### P-032 跨端能力协商与可访问性资格 — 部分，真机受阻

- 各能力有诚实降级文案，但没有按平台分列状态的统一专业能力协商表；读屏、键盘、触控的真机资格没有证据。

## 二、本规划范围（仅 P-030、P-031、P-032）

1. **P-030 命名布局保存、选择、删除与恢复（存储位置与跨端行为已定）**：
   - **存储归属（已定）**：命名布局记录**只保存在本机用户偏好存储中，不跟随工程文件保存**。跨端打开同一工程时，各端始终使用本机自己的布局记录（避免桌面宽屏的左右栏像素宽度覆盖窄屏或另一台机器的视口）。
   - **各端存储方式**：
     - 原生桌面（Linux / macOS / Windows）：通过宿主注入的轻量偏好存储接口读写本机应用配置目录下的 `workspace_layouts.json`（包内不直接引入 `dart:io`）。
     - Web（`apps/studio_web`）：读写浏览器 `localStorage`（键 `studio.workspaceLayouts.v1`），并诚实提示可能被浏览器清理、不跨设备同步。
     - 未注入存储端口时：退回会话内内存态并提示「未配置本机布局存储，重开后不保留」。
   - **数据结构与管理操作**：记录带 `schemaVersion: 1`、`lastActiveLayoutId: String` 与 `layouts: List<SavedWorkspaceLayout>`（含 `id`、`name`、`basePreset`、`leftRailWidth`、`rightInspectorWidth`、`leftCollapsed`、`rightCollapsed`）。页内提供布局下拉选择器（内置 5 个预设 + 用户命名布局）、页内「保存当前布局」（带名称输入框，重名覆盖前提示）、「删除所选自定义布局」（内置 5 个预设禁止删除）与「恢复默认布局」按钮，不新增弹窗。
   - **切换工程与重开恢复规则（已定）**：重开应用或切换工程时，始终恢复本机记录的 `lastActiveLayoutId` 对应布局（因布局属于本机偏好，切换工程不重置用户工作区）；若该 id 已被删或 JSON 损坏、schema 版本不兼容，自动回退默认 `edit` 预设并记录状态提示。
2. **P-031 触控板与触屏缩放手势（分端与替代操作已定）**：
   - 在 `pro_timeline_editor.dart` 接入缩放手势，以指针/双指中心位置对应的时间线时间为锚点更新 `s.zoom`。
   - **非手势替代操作（已按源码修正）**：源码中不存在缩放按钮，故改为**保留既有快捷键 `zoomTimeline`（放大/缩小/重置）与桌面主修饰键 + 滚轮（`DesktopPointerIntent.zoomTimeline`）作为非手势替代**。
   - **手势竞争关系**：严格遵循 `TimelineTouchGestureCoordinator` 的捏合优先规则——检测到双指捏合缩放时，优先于单指片段拖动与移动端长按多选；**与移动端双指修剪（跨端专项）的分工**：双指落点位于同一片段边缘热区内按跨端双指修剪规则处理，落点位于时间线画布空白区或跨片段区时由本切片捏合缩放接管，两者不重叠触发。
3. **P-032 跨端专业能力协商表（按平台分别列出）**：
   - 在设置中心（`settings_capability_center.dart`）增加专业能力协商表，数据直接来自各端口已有能力说明，**按平台分列展示**（不合成「当前平台」一行），高亮标出当前运行端，并逐项列出抽帧、波形、代理、PCM 加载、ASR、翻译、本地编码、文件互通端口的状态（可用 / 降级 / 不可用 / 未验证）与降级原因。

## 三、平台差异（按端分别列明）

| 平台 | P-030 布局存储 | P-031 缩放与手势 | P-032 能力表状态（抽帧/波形/代理/PCM/ASR/翻译/本地编码） |
| --- | --- | --- | --- |
| 原生桌面·云端 Linux（本轮实测） | 本机 `workspace_layouts.json` | 鼠标+主修饰键滚轮、快捷键 `zoomTimeline`、模拟捏合指针事件 | 抽帧/波形/代理/PCM/本地软件编码：可用；ASR/翻译：缺 `/workspace/models` 时不可用；硬件编码：未启用。 |
| 原生桌面·macOS / Windows（代码共用，未实测） | 本机 `workspace_layouts.json` | macOS 触控板双指捏合（Flutter `ScaleUpdateDetails` / `PointerScaleEvent`）+ 快捷键 `zoomTimeline`；Windows 同桌面指针与快捷键 | 端口代码与 Linux 共用，均标「待该系统实测」，不写成已通过。 |
| Web（`apps/studio_web`） | 浏览器 `localStorage`（非云同步） | 鼠标+主修饰键滚轮、快捷键 `zoomTimeline`、浏览器触控板捏合（受浏览器默认缩放拦截影响，标未实测） | 抽帧/波形/代理/PCM/ASR/翻译/本地编码：全部不可用（显示既有降级原因）；文本互通与参数编辑：可用。 |
| iOS / Android（移动端） | 紧凑布局不展示桌面左右分隔条，只保存当前紧凑预设与折叠状态 | 触屏双指捏合（以双指中点为锚点）；与移动端长按多选、跨端双指修剪按落点分区互斥 | 桌面本地 FFmpeg/Whisper 端口不可用；触屏手势与读屏均标「无真机证据，未验证」。 |

## 四、明确不做

- 不规划、不实现 P-029 快捷键编辑，不改动 `professional_keymaps.dart`。
- 不使用第三方产品图标或素材。
- 不把同机多窗口或模拟捏合测试写成跨物理设备或真机通过。
- 不宣称触控板、iOS、Android 真机或读屏资格通过。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/studio_workbench_models.dart`
2. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
3. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
4. `packages/studio_editor_ui/lib/settings_capability_center.dart`
5. 新增定向测试；本规划文档。

（注：已彻底删去 `professional_keymaps.dart`。）

**重叠文件先后顺序**：`pro_timeline_editor.dart` 在 **D1-r2 → D2-r2** 之后修改（第 3 顺位），以便在 D2 边缘拖动落地后统一验证手势竞争。

`desktop_workbench_shell.dart`：本稿先改布局与工作区，D7-r3 之后再透传互通文件端口。两者不得并行。

## 六、测试矩阵（仅 P-030、P-031、P-032）

- **T1（P-030）**：保存多个命名布局后可在页内选择切换与删除（内置 5 个预设不可删）；重开或切换工程后恢复本机 `lastActiveLayoutId` 对应的栏宽与折叠状态；损坏 JSON 或不兼容 schema 回退默认 `edit` 预设；跨端打开同一工程不覆写本机布局。
- **T2（P-031）**：模拟双指捏合缩放以指针/双指中点为时间锚点更新 `s.zoom`，并优先于单指片段拖动；快捷键 `zoomTimeline` 与主修饰键+滚轮继续可用（仅证明模拟事件逻辑，不写成真机通过）。
- **T3（P-032）**：设置中心能力表按平台分列展示各端状态；Web 端显示抽帧、波形、ASR、翻译、本地编码不可用及真实原因。
- **T4（布局）**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗（仅证明布局尺寸，不写成真机通过）。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸与模拟捏合的 Widget 测试不写成 macOS 触控板、iOS、Android 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
