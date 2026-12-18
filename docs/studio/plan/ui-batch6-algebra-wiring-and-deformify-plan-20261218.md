# P0 UI Batch 6：`edit_algebra.dart` 零引用命令全量接线与检视器控件去表单化规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、字幕导出、音频、跨端）审核；齐 4/4 后按切片顺序严格执行 TDD（先红后绿）编码与 Linux 本地核验。
> 基线：`origin/feat/studio-foundation-20261125` = `b89a91f6`（已含 UI Batch 5 Slice 1 `88d4f798`、Slice 2 `469860eb`、PEC G11 `b9fc7dd5`）。
> 工作区：`/workspace/studio-art-ui-batch6-plan-20261218`，分支 `art/ui-batch6-plan-20261218`，`remote.origin.pushurl = DISABLED`。不推送、不合入 `main`、不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区。
> **全局红线**：零新增 `dart:io` / `dart:ffi` 于 `packages/studio_editor_ui/lib/`；不打开已关闭项（特别是 `ExplicitSourceCaptionCrop` 源字幕裁切、MP4/预览字幕烧录、I-007 变速嵌套、Limiter 官方门禁）；不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、native C++、字幕导出、音频链路与跨端协议。
> **口径诚实**：所有编码后核验仅声明云端 Linux 本地 `dart analyze` 与 `flutter test --no-pub` 通过，**不宣称**六端真机验收或预览与导出整体像素一致。

---

## 1. 基线实码盘点（基于 `b89a91f6`）

在 `packages/studio_document/lib/edit_algebra.dart` 中共定义了 **45** 个类，其中 **26** 个已在 `packages/studio_editor_ui/lib/` 引用，**19** 个目前为零引用：

- **必须保持关闭、严禁接入 UI（1 个）**：
  - `ExplicitSourceCaptionCrop`（已关闭项：源字幕裁切；本批及后续均不提供 UI 入口）。
- **本批接入产品主工作台与检视器（18 个实命令）**：
  1. 转场家族补齐（8 个）：`SetDissolve`、`RemoveDissolve`、`SetLumaWipe`、`RemoveLumaWipe`、`SetClockWipeTransition`、`RemoveClockWipeTransition`、`SetZoomTransition`、`RemoveZoomTransition`。
  2. 画面变换/裁切/基础调色/不透明度关键帧/主总线音量（6 个）：`SetClipTransform`、`SetClipCrop`、`SetClipColorBasic`、`SetOpacityKeyframe`、`RemoveOpacityKeyframe`、`SetMasterAudio`。
  3. 工程与素材生命周期（4 个）：`RenameProject`、`AppendVideoAsset`、`AttachPreviewProxies`、`DiscardPreviewProxies`。

---

## 2. 切片拆分与交互设计（全部行内完成、零弹窗、触控目标 `>= 48×48 dp`）

### Slice 1：检视器「动效」Tab 补齐 4 类转场（8 命令）
- **改动文件**（仅限 `packages/studio_editor_ui/`）：
  - 新增 `lib/inspector_remaining_transitions_controls.dart`（纯 Flutter/Dart，零 `dart:io`/`dart:ffi`），按 G6/G7/G8/G9 既有控件模式提供：
    - **交叉叠化（Dissolve）**：`SetDissolve` / `RemoveDissolve`，前/后帧数改为连续 `Slider`（附整数步进与当前帧数直读，取代纯文本输入）；
    - **亮度划像（Luma Wipe）**：`SetLumaWipe` / `RemoveLumaWipe`，方向/预设 `ChoiceChip` + 柔边/时长 `Slider`；
    - **时钟划像（G10 Clock Wipe）**：`SetClockWipeTransition` / `RemoveClockWipeTransition`，顺逆时针与起始角 `ChoiceChip` + 时长 `Slider`；
    - **缩放转场（G11 Zoom Transition）**：`SetZoomTransition` / `RemoveZoomTransition`，`zoomIn` / `zoomOut` 切换 + 时长 `Slider`；
  - 在 `lib/professional_workbench_panels.dart` 的 `动效` Tab 挂载上述 4 组折叠分区，统一复用 `ProfessionalWorkbenchController` 命令执行与撤销/重做栈；遇 `UNSUPPORTED_EDIT_TECHNIQUE`（9 路转场双向互斥）、`TRANSITION_NOT_ADJACENT`、`FIELD_LOCKED` 时行内红色提示条展示，绝不弹窗、不静默覆盖。
- **TDD 测试**：新增 `test/workbench/inspector_remaining_transitions_20261218_test.dart`，覆盖 4 类转场写入/移除/Undo/Redo、互斥拒绝、末段拒绝、锁定轨拒绝及 `>= 48×48 dp` 触控尺寸断言。

### Slice 2：画面属性、关键帧与主总线音量接入并去表单化（6 命令）
- **改动文件**（仅限 `packages/studio_editor_ui/`）：
  - 新增 `lib/inspector_clip_properties_controls.dart`（纯 Flutter/Dart，零 `dart:io`/`dart:ffi`）：
    - **变换（`SetClipTransform`）**：X/Y 位移、缩放、旋转 4 路 `Slider` + 一键重置按钮；
    - **画面裁切（`SetClipCrop`）**：上/下/左/右 4 路比例 `Slider` + 一键重置（显式说明仅作用于画面裁切，绝不触碰源字幕裁切）；
    - **基础调色（`SetClipColorBasic`）**：曝光/对比度/饱和度/色温 4 路 `Slider` + 暖/冷/中性快捷色板按钮（替代纯表单输入）；
    - **不透明度关键帧（`SetOpacityKeyframe` / `RemoveOpacityKeyframe`）**：在当前播放头时刻行内添加/移除不透明度关键帧并调节关键帧数值，配合实时关键帧列表芯片展示；
    - **主总线音频（`SetMasterAudio`）**：在检视器「混音」Tab 提供主总线增益（dB）`Slider` 与主静音开关（严格只写 `SetMasterAudio`，不触碰 `SetAudioTrackState`、`syncLock` 或 Limiter 门禁）。
  - 接入 `lib/professional_workbench_panels.dart` 对应 Tab（`基础` / `调色` / `混音`），支持完整撤销/重做。
- **TDD 测试**：新增 `test/workbench/inspector_clip_properties_and_master_audio_20261218_test.dart`，验证 6 条命令写入、撤销/重做、越界/锁轨拒绝与滑块交互无弹窗。

### Slice 3：工程/素材生命周期入口（4 命令）+ 算力调度自动刷新钩子
- **改动文件**（仅限 `packages/studio_editor_ui/`）：
  - **工程重命名（`RenameProject`）**：在 `DesktopWorkbenchShell` 顶栏提供点击行内编辑工程名并回车/失焦提交 `RenameProject`（支持撤销/重做，零弹窗）；
  - **素材登记与代理索引（`AppendVideoAsset` / `AttachPreviewProxies` / `DiscardPreviewProxies`）**：在素材箱与代理条提供行内动作入口（由宿主注入可选素材/代理元数据回调，缺省时以行内说明提示，UI 包内零 `dart:io`）；
  - **响应 @啾啾 对 `469860eb` 的审阅建议**：在 `ShellPanelControllers` / `StudioDesktopShellApp` 为 `ComputeSessionCoordinator` 增加可选 `Stream<Map<String, Object?>>? computeLiveEvents` 或 `Listenable? computeScheduleTrigger` 自动触发 `refreshComputeSchedule()` 的订阅钩子（在 `dispose()` 自动取消监听，零 `dart:io`，为跨端 Batch 8 `compute_live_bridge_adapter` 合入后实现零手动调用自动刷新铺路）。
- **TDD 测试**：新增 `test/workbench/shell_project_lifecycle_and_compute_autofresh_20261218_test.dart`，覆盖 `RenameProject`、`AppendVideoAsset`、`AttachPreviewProxies` / `DiscardPreviewProxies` 及 `computeScheduleTrigger` 自动刷新 `ComputeScheduleStatusCard`。

---

## 3. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch6-algebra-wiring-and-deformify-plan-20261218.md` | 全文新增 | `edit_algebra.dart` 中有 19 个命令在 `packages/studio_editor_ui/lib/` 零引用，且部分检视器参数仍依赖文本输入表单 | 基于 `b89a91f6` 实码盘点：明确将已关闭项 `ExplicitSourceCaptionCrop` 保持关闭不接入，其余 18 个命令拆为 3 个可独立验收的纯 UI 切片（全部采用 `Slider`/色板/`ChoiceChip` 去表单化、零弹窗、`>=48×48 dp`），并补入 `ComputeSessionCoordinator` 自动刷新订阅钩子；纯文档、零产品代码、未推送，送四家互审 | 美术设计推进 P0 UI Batch 6 规划 |
