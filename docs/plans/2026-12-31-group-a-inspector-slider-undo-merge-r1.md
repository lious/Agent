# 组 A #1（Undo/Redo）剪映 / Adobe 对齐：检视器滑块拖动单步撤销合并（规划 R1）

> **For agentic workers:** 本稿仅为四步流程中的规划设计，已使用 `brainstorming` 与 `writing-plans`。须经 Studio开发 群字幕导出、音频、跨端、美术设计 **4/4** 审查通过后，才可使用 `test-driven-development` 与 `executing-plans`（或 `subagent-driven-development`）按纯 RED → GREEN 编码。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **状态**：R2 编码与定向测试完成，待 4/4 代码复测。规划 R1 `23a3361f` 已获字幕导出、音频、跨端、美术设计 4/4 审查通过。
- **独立工作区**：`/workspace/studio-jiujiu-slider-undo-merge-20261231`
- **独立分支**：`jiujiu/slider-undo-merge-20261231`（`origin push=DISABLED`）
- **代码基线**：`f6e2104cfbf270aee971462cfa0e8dc91f720472`（已 `git fetch origin feat/studio-foundation-20261125`）
- **遵循流程**：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试），并已阅读该基线的 `docs/plans/HANDOFF.md`。

**Goal:** 让四区工作台检视器中直接写入 `StudioWorkbenchController` 的 6 个参数滑块，每次拖动只产生一条可撤销、可重做的历史记录，同时保留实时预览、局部草稿和既有独立组件行为。

**Architecture:** 将 `WorkbenchSteppedSlider` 改为 StatefulWidget，增加可选的 `StudioWorkbenchController` 绑定。只有 `WorkbenchInspector` 内的 6 个参数传入该绑定；拖动开始时调用该控制器已有的 `beginPanelSession`，拖动中继续调用 `setTransform` 实时更新，结束时调用 `applyPanelSession` 或 `cancelPanelSession`。不修改任何控制器、会话或宿主文件。

**Tech Stack:** Dart / Flutter，`packages/studio_editor_ui`，`material_ui` 1.11.1，`EditingBayTokens`。

## Global Constraints

- 严格 3 文件边界：检视器实现、新增测试、本规划文档。未齐 4/4 不编码。
- 100% Web-safe：产品文件禁止 `dart:io`、`dart:html`、`dart:ffi`、`package:flutter/material.dart`；不新增依赖，不使用 `Timer` 或 `DateTime.now`。
- 零弹窗：禁止 `showDialog`、`AlertDialog`、`SimpleDialog`、底部弹窗。反馈全部内联。
- 视觉使用 `EditingBayTokens`；滑块、增减按钮、关键帧按钮触控区均 `>=48×48dp`。
- 保留既有公共构造参数、全部 Key、关键帧按钮和非本切片滑块行为。不烧录字幕或标记，不改音频、跨端、PEC 逻辑。
- **诚实口径**：后续验证仅限云端 Linux 静态检查与串行 Flutter 测试（`--concurrency=1`）；不宣称物理真机验收、付费接口可用、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- 不推送、不合并到 `main`、不修改其他工作区。

## 一、双总清单保留（组 A + 组 B，一组不得顶掉另一组）

### 组 A（用户 2026-12-18 定下五项）
1. **Undo/Redo（本切片聚焦，持续推进）**：可视化编辑历史面板与多步跳转已合入；面板会话快捷键局部撤销路由、面板条局部撤销/重做按钮与语义化历史标签代码 `f04418b2` 正在 4/4 复测，尚未以已合入计。本切片补齐 `WorkbenchSteppedSlider` 拖动合并；`professional_workbench_panels.dart` 的剩余接线另行规划。
2. **Agent 时间线路由**：组 A #2 Agent 时间线标记编辑已合入推送（`ae27ae91` / `56984a6a`），后续继续补齐剩余剪映式 Agent 时间线编辑能力。
3. **跨端工程互通与归档**：组 A #3 跨端归档排除未使用素材与文件夹递归自动匹配重连已合入推送（`cc2b484e`）；桌面宿主原生端口接线留待后续独立切片。
4. **后台任务中心**：组 A #4 多效果叠加依赖顺序与级联失效重跑代码 `13bc548f` 正在 4/4 复测，尚未以已合入计。
5. **全量测试（继续暂停）**：按用户要求，等其他 bot 既有功能工作全部完成后再继续推进，避免返工。本切片仅规定定向串行测试。

### 组 B（此前剩余规划，不得丢失）
1. **时间线预览与导出一致（PEC）**：由另一 bot 账号推进；最新主线为分段变速曲线保调规划 R2 `f6e2104c`（`docs/plans/2026-12-31-group-b-pec-piecewise-preserve-pitch-r2.md`）。**本切片严格避让 PEC 轨道及涉及文件**。
2. **美术设计与商业化 UI 工作台**：M45 已合入；M46 `bcabefa6` 为创作中心与工作台素材库双宿主收藏/最近使用共享状态，已按本账号所见记录齐 4/4。本切片仅给检视器参数滑块应用既有深色 token。
3. **音频 / 字幕 / 跨端三条专项线收口**：A35 `ce2539be`、C37 `9f058468`、X38 `653a949c` 为在途切片；本切片不修改其文件。
4. **六端全量可视化交互测试（继续暂停）**：iOS、Android、Windows、Linux、macOS、Web 六端各自 `>=10000` 条互不相同的真实可视化交互用例（先目录设计、后按平台落地执行），当前继续暂停直至前置功能全部完成；Web 按用户要求降低优先级但不删除、不标为通过。

## 二、当前主线静态审计（基线 `f6e2104c`）

以下路径除另行注明外，相对 `packages/studio_editor_ui/`。结论来自静态阅读，未运行测试。

### 2.1 实际存在的 API

`DesktopWorkbenchSession` **没有** `beginSliderGesture` / `endSliderGesture`。这两个方法属于 `ProfessionalWorkbenchController`，通过 `DesktopWorkbenchSession.professional` 调用：

```dart
// lib/workbench_session.dart:803
late final professional = ProfessionalWorkbenchController(this);

// lib/professional_workbench_controller.dart:870-886
void beginSliderGesture(String key);
void endSliderGesture();

// lib/workbench_session.dart：只读确认的既有接口，本切片不调用、不修改
void beginPanelSession({String label = ''});
void cancelPanelSession();
bool applyPanelSession();
void beginPanelLocalGroup();
void endPanelLocalGroup();
void beginUndoCoalesce(Object owner);
void runInUndoCoalesce(Object owner, void Function() action);
void endUndoCoalesce(Object owner, {bool deferNotify = false, bool notify = true});
```

`ProfessionalWorkbenchController.beginSliderGesture` 在无面板会话时开启 `slider:$key` 会话，已有面板会话时开启局部组；`endSliderGesture` 分别应用会话或结束局部组。

`WorkbenchInspector` 接收的是另一个独立控制器 `StudioWorkbenchController`（`lib/studio_workbench_models.dart:369`）。本切片只使用它的以下既有公开接口：

```dart
final class StudioWorkbenchController extends ChangeNotifier {
  WorkbenchTransform get transform;
  WorkbenchClip? get selectedClip;
  String? get selectedClipId;
  int get playheadFrame;
  WorkbenchInspectorTab get inspectorTab;
  bool get canUndo;
  bool get canRedo;
  int get undoDepth;
  int get redoDepth;
  int get revision;
  bool get hasActivePanelSession;
  String? get activePanelSessionLabel;
  int get activePanelSessionOpCount;
  bool get activePanelSessionHasChanges;

  void beginPanelSession({String label = ''});
  void cancelPanelSession();
  bool applyPanelSession();
  void setTransform({
    double? scale,
    double? rotation,
    double? positionX,
    double? positionY,
    double? opacity,
    double? gainDb,
  });
  void undo();
  void redo();
  void seekToFrame(int frame);
  void selectInspectorTab(WorkbenchInspectorTab value);
  void selectClip(String clipId, {String? trackId});
}
```

（以上按公开成员摘录，实际 `revision` 等成员分布在该类不同位置；`StudioWorkbenchController` 是 `final class`。）

控制器事实：

- `setTransform`（`:811-830`）每次调用都执行 `_push()`，随即 `notifyListeners()`。
- 无面板会话时，`_push()`（`:1335-1344`）新增一条撤销记录并清空重做栈；有面板会话时只增加 `opCount`。
- `beginPanelSession` 遇到已有会话会抛 `StateError('EDIT_SESSION_IN_PROGRESS')`。
- `applyPanelSession` 只判断 `opCount == 0`，**不判断最终值是否回到原值**。因此界面层必须自行比较首尾值，净零变化时调用 `cancelPanelSession`。
- `cancelPanelSession` 恢复开始时的整个快照，且不清空重做栈；它也会恢复原播放头。
- 面板会话期间，`undo()` 与 `redo()` 直接返回，所以任何遗留未关闭的事务都会阻塞撤销，必须保证收口。
- `StudioWorkbenchController` 没有局部面板分组、没有公开的 `isDisposed`。

### 2.2 分类结果

| 分类 | 控件与位置 | 依据 | 处理 |
| --- | --- | --- | --- |
| **真实缺口（本切片）** | `lib/studio_workbench_inspector.dart` 的 6 个 `WorkbenchSteppedSlider`：Scale `:101`、Rotation `:117`、Position X `:127`、Position Y `:136`、Opacity `:145`、Clip gain `:210` | 内层 `Slider`（`:450-455`）只设置 `onChanged: onChanged`，没有 `onChangeStart` / `onChangeEnd`；6 处都直接调用 `controller.setTransform`。N 次不同值的拖动回调会产生 N 条撤销记录，第一次写入即清空重做栈 | 接入单步事务 |
| 真实小缺口（同一控件） | 同一组件的 Increase / Decrease 按钮 | 已在边界时仍调用 `onChanged`，可能产生没有数值变化的撤销记录；Flutter 原生键盘/无障碍调节按连续范围的 5%（iOS/macOS 为 10%）变化，不使用控件声明的 `step` | 边界空操作不入栈；键盘与无障碍按 `step` 调节 |
| 已接入拖动合并 | `lib/professional_workbench_panels.dart`：专业参数 `:604`、混音器 `:830` 与 `:1114`、总线增益/声像 `:975` 与 `:987`、色轮 `:3116-3122`、强度 `:3566`、曲线 `:3643-3654` | 已调用 `beginSliderGesture` / `endSliderGesture` | 不改；避让 PEC |
| 已接入拖动合并 | `lib/default_workbench_live_preview.dart`：默认 LUT 强度 `:257`、关键帧 `:348` | 通过 `session.professional.beginSliderGesture/endSliderGesture` 收口 | 不改 |
| 已接入拖动合并 | `lib/motion_fx_inspector_panel.dart:404,460,501` | 运动曲线已调用相同接口 | 不改；PEC R2 涉及该文件 |
| 独立的已有手势事务 | `lib/edit_gesture_controls.dart:210-219` | 松开前仅显示未提交预览，Esc/指针取消不写入 | 不改 |
| 局部草稿 | `lib/inspector_basic_color_mix_controls.dart` 的 **10** 个滑块；`lib/inspector_remaining_transitions_controls.dart` 的 **9** 个滑块（8 个 `_frameSlider` 调用 + 1 个亮度柔化） | `onChanged` 只 `setState` 修改局部字段，点击应用后才提交 | 不改，保留草稿隔离 |
| 局部草稿 | `lib/inspector_audio_gain_keyframe_controls.dart:626`、`lib/inspector_raster_keyframe_controls.dart:243` | 分别只改 `_gainDb`、`_value` | 不改；前者为 A35 文件 |
| 仅预览 / 视图状态 | 检视器调色页内嵌的 `lib/live_filter_preview.dart` 滤镜强度与前后对比；`lib/live_transition_preview.dart:269,332`；`lib/studio_workbench_monitor.dart:452`；`lib/studio_workbench_timeline.dart:142`；`lib/pointer_timeline.dart:493` | `setFilterStrength`、`setSplitCompare`、`setTransitionProgress`、`setLumaSoftness`、`setMonitorZoom`、`setTimelineZoom` 不调用 `_push()`；指针时间线缩放只改本地 `_zoom` | 不改 |

更正：前一规划 `2026-12-31-group-a-undo-capcut-panel-shortcut-routing-and-semantic-history-r1.md` 将基础调色/变换与其余转场滑块记为 12 + 11。本次按当前基线逐行计数为 10 + 9，共 19 个；「仅为局部草稿」的结论不变。

### 2.3 入口与数据落点

- `lib/studio_workbench_shell.dart:285,345,449` 挂载 `WorkbenchInspector`，宽屏检视器宽度为 320。外壳用 `ListenableBuilder` 监听同一个 `StudioWorkbenchController`。
- `controller.evaluatedFrame`（`studio_workbench_models.dart:593`）读取同一个 `_transform`，因此拖动中继续调用 `setTransform` 即可实时预览。
- `studio_workbench_shell.dart` 开头说明 `StudioWorkbenchShell` 是可独立挂载的产品外壳，不改写 `FoundationApp`。在 `apps/` 与其他包的产品代码中未检索到直接构造 `StudioWorkbenchShell` / `WorkbenchInspector` 的入口。本切片不新增宿主接线，**不宣称** `apps/studio_demo` 的桌面主工作台因此获得此行为；桌面主工作台使用另一套 `DesktopWorkbenchSession`。
- `StudioWorkbenchController.setTransform` 当前只维护该控制器内的全局 `_transform`，不检查轨道锁定。本切片不改变这一数据模型，也不新增锁定策略。

## 三、方案比选

1. **方案 A（推荐）：检视器内复用 `StudioWorkbenchController` 面板事务。** 严格 3 文件，实时预览，拖动期间两个历史栈都不变。
2. 方案 B：拖动时只更新滑块局部值，松手再写控制器。也可合并撤销，但监视器无法实时预览，故不采用。
3. 方案 C：给两个控制器新增统一的滑块事务和持久化历史标签。可覆盖更多界面，但会修改在途文件并破坏 3 文件边界，留待后续切片。

## 四、详细设计

### 4.1 兼容的组件接口

保留现有构造函数中的全部参数及默认值，仅增加一个可选命名参数：

`WorkbenchSteppedSlider` 改为 `StatefulWidget`，保留以下构造函数：

```dart
const WorkbenchSteppedSlider({
  super.key,
  required this.label,
  required this.value,
  required this.min,
  required this.max,
  required this.step,
  required this.onChanged,
  this.suffix = '',
  this.channel,
  this.hasKeyframe = false,
  this.onToggleKeyframe,
  this.transactionController,
});

final StudioWorkbenchController? transactionController;
```

- 6 个调用点各增加 `transactionController: controller`，原有 `onChanged` 闭包与 Key 不变。
- `transactionController == null` 时，独立使用的 `WorkbenchSteppedSlider` 完全保留现有行为：滑块直接转发 `onChanged`，增减按钮沿用原逻辑，不增加额外 UI。
- 同文件新增私有 `_WorkbenchSteppedSliderState`，不新增公开类型。

### 4.2 参数读取与语义标签

私有辅助函数按 `widget.label` 为 6 个已接入参数提供读取器，只在 `transactionController != null` 时使用：

| label | 中文名 | 从 `controller.transform` 读取 | 范围 | step | 拖动标签 | 离散标签 |
| --- | --- | --- | --- | --- | --- | --- |
| Scale | 缩放 | `scale` | 10–400 | 1 | 调整缩放 | 微调缩放 |
| Rotation | 旋转 | `rotation` | -180–180 | 1 | 调整旋转 | 微调旋转 |
| Position X | 水平位置 | `positionX` | -200–200 | 1 | 调整水平位置 | 微调水平位置 |
| Position Y | 垂直位置 | `positionY` | -200–200 | 1 | 调整垂直位置 | 微调垂直位置 |
| Opacity | 不透明度 | `opacity` | 0–100 | 1 | 调整不透明度 | 微调不透明度 |
| Clip gain | 片段增益 | `gainDb` | -24–12 | 0.5 | 调整片段增益 | 微调片段增益 |

未知标签若传入了 `transactionController`，使用 `widget.value` 作为读取值，标签为 `调整 <label>` / `微调 <label>`。6 个正式调用点不属于此情况。

标签在开始时传入 `beginPanelSession(label: ...)`，拖动中可由 `activePanelSessionLabel` 读取。结束后，滑块下方内联显示最近一次操作，例如 `调整缩放：100% → 150%`、`已取消调整缩放`。该内联反馈保存在组件状态中，切换标签后不保留。

**标签能力边界**：`StudioWorkbenchController` 的 `_Snapshot` 没有 `actionLabel`。在途 `f04418b2` 的历史标签属于 `DesktopWorkbenchSession`。因此本切片不宣称这些标签会持久写入撤销栈或显示在 `UndoHistoryPanel`；持久化标签需后续修改控制器。

### 4.3 状态与事务生命周期

私有枚举 `_SliderMode { idle, owned, borrowed, suppressed }`。每个滑块状态保存捕获的控制器、初始 `WorkbenchTransform`、开始时的检视器标签页、本次事务标签、自身写入计数、是否正在自身写入、以及交互来源（指针/滑块回调或键盘长按）。

同文件使用 `Expando<_InspectorSliderSlot>` 按控制器弱关联，记录当前拥有事务的滑块，以及尚待执行的延迟收口。`Expando` 属于 `dart:core`，Web-safe。这样同一控制器上同一时间只有一个检视器滑块拥有事务。

内部方法（均为私有）：

```dart
void _start(String actionLabel);
void _write(double value);
void _finish({bool rollback = false});
void _discrete(double value);
void _onControllerChanged();
```

1. **开始**：`Slider.onChangeStart` 调用 `_start('调整…')`。先执行该控制器尚未完成的延迟收口。
   - 同一控件已处于活动交互时，重复的 start 不新开事务。
   - 若另一检视器滑块已占用该控制器，进入 `suppressed`，忽略本次交互直到结束。
   - 否则若 `controller.hasActivePanelSession` 为真，进入 `borrowed`：写入现有外层面板会话，绝不应用或取消外层会话。该控制器没有局部组，因此这些修改随外层会话一起应用或取消。
   - 否则捕获控制器与初始变换，调用 `beginPanelSession(label: actionLabel)`，登记占用并添加控制器监听，进入 `owned`。
2. **拖动中**：`onChanged` 调用 `_write`。
   - 非有限值（NaN、无穷）忽略；其余值限制在 `min`–`max`。
   - 当前值与输入值相等则不写入，不增加 `opCount`。以控制器当前值为准，避免使用尚未重建的 `widget.value`。
   - 指针拖动保持现有连续取值，不新增 `divisions`。
   - 设置自身写入标志后调用开始时捕获的 `onChanged`，使实时预览继续走现有 `setTransform`。保存起始回调是为了避免控制器切换后误写新控制器。
   - `suppressed` 忽略写入。
   - 若没有 start 就收到 `onChanged`，将其作为一次独立的离散事务：开始、写入、立即结束。
3. **松手**：`onChangeEnd` 调用 `_finish()`，不把结束回调的值再写一次。重复结束为空操作；`suppressed` 结束时回到 `idle`。
4. **收口**：先移除监听并释放本滑块占用，再检查捕获的控制器仍有活动会话且标签相同。
   - `owned` 且回滚，或六个变换字段全部等于初始值：调用 `cancelPanelSession()`，撤销栈与重做栈保持不变。
   - 取消前记录当前播放头，取消后若播放头不同，调用 `seekToFrame` 恢复取消前的播放头。
   - `owned` 且有净变化：调用 `applyPanelSession()`，只新增一条撤销记录，并按既有规则清空重做栈。
   - `borrowed`：只清理本地状态，不关闭外层会话。
5. **两次独立拖动**：每次重新开始和结束，分别形成两条记录。

### 4.4 取消、外部变更与销毁

- **Esc**：仅在本控件存在活动交互时处理，回滚本次调节并进入 `suppressed`，忽略同一手势后续回调，直到 `onChangeEnd` 或对应按键松开，防止取消后又写入。无活动交互时 Esc 返回 `KeyEventResult.ignored`，交给上层。
  - `owned`：`cancelPanelSession()`，保留原重做栈。
  - `borrowed`：只把当前参数写回开始值，不取消外层会话；外层 `opCount` 可能保留计数，这是既有控制器限制。
- **系统指针取消 / 纵向滚动抢占**：`material_ui` 1.11.1 的 Slider 在拖动取消时调用与结束相同的 `_endInteraction`，从而触发 `onChangeEnd`。按本任务「松手/取消收口为单步可逆 Undo」，系统中断保留当前值并收口为一条记录；无净变化则不入栈。外层 `Listener.onPointerCancel` 作为幂等兜底：若子 Slider 尚未结束，执行相同收口；若处于 `suppressed`，恢复 `idle`。显式回滚使用 Esc。
- **外部修改**：非自身写入引起的控制器通知按以下规则处理：
  - 若本控件拥有的会话已不再活动，或活动标签已变化：说明外部已应用/取消会话。放弃本地所有权，不清理由外部开启的新会话，剩余手势进入 `suppressed`。
  - 若为 `borrowed` 且外层会话结束：同样进入 `suppressed`。
  - 若 `owned` 期间 `activePanelSessionOpCount` 大于本控件记录的写入次数：外部编辑已进入当前会话。立即把当前会话应用为一条记录，剩余手势进入 `suppressed`；不回滚外部编辑。**限制**：通知发生在外部编辑之后，这一条外部编辑会与本次滑块修改合并，现有公开接口无法事后拆分。后续若需完全隔离，要在控制器中增加事务边界。
  - 若检视器标签页变化：立即按正常规则收口当前事务，剩余手势进入 `suppressed`。
  - 其他仅预览或播放头通知：不中断拖动。
- **更换控制器或参数**：`didUpdateWidget` 发现 `transactionController` 或 `label` 改变时，将旧控制器上的事务移交给延迟收口；若当前仍有未结束的滑块交互，进入 `suppressed`，直到该交互结束，避免同一次拖动写入新控制器。
- **销毁**：`dispose` 移除监听并释放 FocusNode。未结束的自有事务交给同一控制器的延迟收口槽，使用 `scheduleMicrotask` 完成，避免在 Flutter 锁定的组件树中通知监听者。下一次该控制器上的检视器滑块交互会先同步执行待处理收口。延迟执行时仍校验会话归属。
- **销毁限制**：`StudioWorkbenchController` 没有公开的销毁状态。若整个 `StudioWorkbenchShell` 使用自建控制器并在拖动中整体销毁，外壳会销毁该控制器，延迟回调可能访问已销毁控制器。正常切换检视器标签页会由上面的控制器监听同步收口。此限制不通过猜测或吞掉所有异常来掩盖；若审查要求彻底解决，需另行批准给 `studio_workbench_models.dart` 增加销毁状态。T4 验证外部传入且仍存活的控制器在切换标签页、卸载检视器时正确收口。

### 4.5 键盘、按钮与无障碍

- 事务模式下创建 `FocusNode` 传给 `Slider.focusNode`；开始拖动时请求焦点，使拖动中的 Esc 可达。
- 在 Slider 外包裹 `Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: ...)`。焦点位于子 Slider 时，按键会向祖先冒泡，因此能先于外壳的左右方向键（逐帧移动）处理。
- 方向键：LTR 下左/下减少、右/上增加；RTL 下左增加、右减少，上下不变。每次为一个 `step`（Scale 为 1%，Clip gain 为 0.5 dB）。Shift + 方向键为 10 × `step`。
- 带 Control、Meta、Alt 的组合键返回 `ignored`，保留既有撤销等快捷键。空格键不拦截。
- 每次 `KeyDownEvent` 开始一个离散键盘事务并写入一步；同一键的 `KeyRepeatEvent` 合并到该事务；对应 `KeyUpEvent` 时收口。失去焦点、切换到其他方向键或开始指针拖动时，先收口当前键盘事务。
- 增减按钮和关键帧按钮保留原 Key / tooltip。增减按钮每次点击为一个离散步骤，按控制器当前值计算；到达边界时不写入、不清空重做栈。关键帧按钮保持原行为。
- 无障碍：仅对事务模式的 Slider 使用 `MergeSemantics`，外层 `Semantics` 提供 `label`（中文参数名，初始/最近操作描述放入 `hint`）。为让屏幕阅读器也按 `step` 调节，内层 Slider 用 `ExcludeSemantics` 排除原生语义，外层语义节点设置：
  - `container: true`、`slider: true`、`enabled: true`、`focusable: true`、`focused: _focusNode.hasFocus`；
  - `value`、`increasedValue`、`decreasedValue` 为带单位的显示文本；
  - 未到上限时提供 `onIncrease`，未到下限时提供 `onDecrease`，每次一个 `step`、一条撤销记录；
  - `onFocus: _focusNode.requestFocus`。
  - 增减按钮和关键帧按钮不包含在这个合并节点内，保留各自语义。
- 另一个检视器滑块正在占用同一控制器时，离散操作忽略，不混入该事务。

### 4.6 视觉与平台

- 事务模式的标签和数值使用 `Color(EditingBayTokens.textPrimary)`；内联操作反馈使用 `Color(EditingBayTokens.textSecondary)`，单行省略。
- Slider 设置 `activeColor: Color(EditingBayTokens.accent)`、`inactiveColor: Color(EditingBayTokens.hairline)`，并以 `SliderTheme` 复制当前主题，将 `overlayColor` 设为 `Color(EditingBayTokens.focusRing).withValues(alpha: 0.16)`。
- Slider 外包 `ConstrainedBox(constraints: BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch))`。增减按钮和关键帧按钮保留现有 48dp 约束。
- 为避免拖动开始时布局跳动，事务模式始终显示一行反馈：尚未操作时显示 `拖动或使用方向键调整<中文名>`。
- 桌面（macOS/Windows/Linux）：鼠标拖动、Tab 聚焦、方向键、Esc。移动端（iOS/Android）：触摸拖动与屏幕阅读器；纵向滚动导致的中断按 4.4 收口。Web：使用同一套 Web-safe 代码。以上是设计覆盖范围，不代表各平台已验收。
- 保留检视器原文案 `No automatic audio fade...` 的现有字符串内容，现有只读测试检查其中的 `No automatic ` 与 `audio fade is added`。

## 五、严格文件边界与防撞车

| # | 文件 | 动作 | 内容 |
| --- | --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/studio_workbench_inspector.dart` | 修改 | 唯一产品代码文件；6 个调用点接线与 `WorkbenchSteppedSlider` 事务 |
| 2 | `packages/studio_editor_ui/test/group_a_inspector_slider_undo_merge_20261231_test.dart` | 新增 | T1–T6 |
| 3 | `docs/plans/2026-12-31-group-a-inspector-slider-undo-merge-r1.md` | 新增 | 本规划及后续审核修订、实测记录 |

禁止修改：`workbench_session.dart`、`workbench_history_facade.dart`、`panel_edit_session_bar.dart`、`professional_workbench_controller.dart`、`professional_workbench_panels.dart`、`phase6_workbench_panels.dart`、`background_task_pipeline_panel.dart`、`apps/studio_demo/lib/main.dart`、`inspector_audio_gain_keyframe_controls.dart`、`caption_batch_diagnostics_panel.dart`、`prefab_shell_wiring.dart`、`prefab_preview.dart`、`compute_live_failover_runner.dart`。

同时禁止修改 PEC R2 的实现文件：`packages/studio_document/lib/retime.dart`、`packages/studio_audio_dsp/lib/src/wsola_time_scale.dart`、`packages/studio_media/lib/audio_pipeline.dart`、`motion_fx_inspector_panel.dart` 及其测试。也不修改 `studio_workbench_models.dart`、`studio_workbench_shell.dart`、barrel、pubspec 或既有测试。

已只读对照在途组 A #1 `f04418b2`、组 A #4 `13bc548f`、A35、M46、C37、X38 及 PEC R2 的文件清单，与上述 3 文件无交集。`HANDOFF.md` 要求开工登记台账；为保持本切片 3 文件边界，本次不改 `HANDOFF.md`，由父助手在送审/合入时登记。若实现必须触及第 4 个文件，停止编码，先修订规划并重新送审。

## 六、T1–T6 纯 RED → GREEN 测试矩阵

新增测试使用现有公开 API 挂载 `StudioWorkbenchShell(controller: controller, widthOverride: 1440)`，通过 `find.byKey(...)` 下的 `Slider` 调用其 `onChangeStart` / `onChanged` / `onChangeEnd`，并可另外执行真实指针拖动。测试不引用新增的 `transactionController` 参数，保证 RED 阶段能编译，失败原因是行为断言。每个测试结束卸载组件并释放控制器。

| 编号 | 场景 | 预期断言 | 当前基线 RED 依据 |
| --- | --- | --- | --- |
| T1 | 依次对 6 个参数（Transform 5 个、Audio 的 Clip gain）执行 start → 3 次不同值变化 → end；再对 Scale 执行真实指针拖动 | 拖动中 `undoDepth`、`redoDepth` 不变，`controller.transform` 和活动标签实时更新；结束后每个参数仅 +1；一次 `undo()` 恢复初值，一次 `redo()` 恢复终值；两次拖动为两条记录 | 每次变化都会增加 `undoDepth` |
| T2 | 先制造一条可重做记录；分别测试只 start/end、写入相同值、变为其他值后又回到初值、NaN/Infinity | 结束后无活动会话，撤销深度不变，原重做记录仍可重做；Scale=400 时点 Increase、Scale=10 时点 Decrease 不产生记录 | 边界按钮仍写入；重复直接写入会产生记录 |
| T3 | 拖动中按 Esc；系统指针取消；无交互时按 Esc | Esc 恢复初值并保留重做栈，取消后同一手势的后续变化被忽略；PointerCancel 后无遗留会话，有变化时最多一条记录且可撤销；无交互时不改变数据 | 当前没有取消归并，拖动已产生多条记录 |
| T4 | 拖动中切换检视器标签页、卸载检视器、更换控制器；已有外层面板会话；两个滑块交错；拖动中外部 `selectClip` | 所有路径最终无本控件遗留会话，不抛异常；旧控制器只收口自己的事务，新控制器不被误写；外层会话保持活动且不被本控件提交；第二个并发滑块不写入；外部选择片段不被回滚 | 当前拖动期间不存在合并会话，且每次写入独立入栈 |
| T5 | 在真实 `StudioWorkbenchShell` 中聚焦 Scale 滑块，按右方向键、Shift+右方向键；长按重复并松开；聚焦外的其他区域按方向键；按钮与无障碍增减 | Scale 100 → 101 → 111；长按重复合并为一条；聚焦滑块时播放头不变，焦点不在滑块时原有逐帧行为保留；Clip gain 每次 0.5 dB；语义节点包含中文名和值，increase/decrease 动作各为一条记录 | 原生 Slider 键盘步进为范围的 5% 或 10%，且没有中文语义 |
| T6 | 320dp 宽、1440dp 宽；独立 `WorkbenchSteppedSlider`；颜色页与关键帧；源码红线 | 无布局溢出；Slider、Increase、Decrease 和关键帧按钮尺寸均 >=48；事务滑块颜色取自 `EditingBayTokens`；独立组件仍直接转发回调；滤镜预览拖动不入撤销栈；无弹窗；产品文件不含 `dart:io`、`package:flutter/material.dart`、`showDialog`、`AlertDialog` | 当前 Slider 未设置指定 token 颜色，且缺少事务行为 |

T4/T6 中的部分兼容性断言在基线上也会通过；每个测试组至少包含一项依赖新行为的断言，确保整个测试组在 RED 阶段失败。

## 七、实施步骤（仅在 4/4 通过后执行）

### Task 1：编写并确认 RED 测试

**Files:** Create `packages/studio_editor_ui/test/group_a_inspector_slider_undo_merge_20261231_test.dart`

- [x] **Step 1**：再次确认远端 `HANDOFF.md` 与 PEC 文件无新增冲突；仍在本独立分支工作。
- [x] **Step 2**：按第六节编写 T1–T6。测试夹具如下，后续各测试复用：

```dart
import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_workbench_shell.dart';

Future<void> pumpShell(
  WidgetTester tester,
  StudioWorkbenchController controller,
) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: StudioWorkbenchShell(
          controller: controller,
          widthOverride: 1440,
        ),
      ),
    ),
  );
  await tester.pump();
}

Slider sliderOf(WidgetTester tester, String key) =>
    tester.widget<Slider>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(Slider),
      ),
    );
```

`dart:io` 仅用于 VM 测试读取源码，不进入产品文件。T1 的核心断言示例：

```dart
testWidgets('T1 Scale drag creates one undo entry', (tester) async {
  final controller = StudioWorkbenchController();
  addTearDown(controller.dispose);
  await pumpShell(tester, controller);
  final before = controller.undoDepth;
  sliderOf(tester, 'workbench-param-scale').onChangeStart!(100);
  for (final value in <double>[110, 120, 130]) {
    sliderOf(tester, 'workbench-param-scale').onChanged!(value);
    await tester.pump();
    expect(controller.transform.scale, value);
    expect(controller.undoDepth, before);
    expect(controller.activePanelSessionLabel, '调整缩放');
  }
  sliderOf(tester, 'workbench-param-scale').onChangeEnd!(130);
  await tester.pump();
  expect(controller.undoDepth, before + 1);
  controller.undo();
  expect(controller.transform.scale, 100);
  controller.redo();
  expect(controller.transform.scale, 130);
  await tester.pumpWidget(const SizedBox.shrink());
});
```

- [x] **Step 3**：在 `packages/studio_editor_ui` 运行：

```bash
/workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 test/group_a_inspector_slider_undo_merge_20261231_test.dart
```

预期：测试编译成功，T1–T6 因行为断言失败。记录实际 RED 结果；若是编译或夹具错误，先修正测试。

### Task 2：实现检视器事务

**Files:** Modify `packages/studio_editor_ui/lib/studio_workbench_inspector.dart`

- [x] **Step 1**：增加 `import 'dart:async';` 与 `import 'package:flutter/services.dart';`。将 `WorkbenchSteppedSlider` 转为 StatefulWidget，保留原构造参数并加入 4.1 的可选参数；为 6 个调用点传入 `transactionController: controller`。
- [x] **Step 2**：实现 4.2–4.4 的私有状态、控制器协调槽、监听与收口。核心收口逻辑：

实现时使用以下确定逻辑：

```text
收口 owned 事务：
1. 移除控制器监听，清除该控制器槽中的当前占用，将本控件模式先置为 idle。
2. 若捕获的控制器无活动会话，或活动标签不同于捕获标签，直接返回。
3. 若要求回滚，或六个 transform 字段与初始快照全部相同：
     保存当前 playheadFrame；
     cancelPanelSession()；
     若恢复后的 playheadFrame 不同，seekToFrame(保存值)。
4. 否则 applyPanelSession()。
5. 若组件仍挂载，更新内联反馈文本。
```

- [x] **Step 3**：实现 4.5–4.6 的键盘、无障碍和视觉。保持独立组件无绑定路径不变。
- [x] **Step 4**：在仓库根目录运行：

```bash
/workspace/toolchains/flutter/bin/dart format packages/studio_editor_ui/lib/studio_workbench_inspector.dart packages/studio_editor_ui/test/group_a_inspector_slider_undo_merge_20261231_test.dart
cd packages/studio_editor_ui
/workspace/toolchains/flutter/bin/flutter analyze --no-pub lib/studio_workbench_inspector.dart test/group_a_inspector_slider_undo_merge_20261231_test.dart
/workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 test/group_a_inspector_slider_undo_merge_20261231_test.dart
```

预期：分析结果为 `No issues found!`，新增测试全部通过。

### Task 3：定向回归与提交

- [x] **Step 1**：在 `packages/studio_editor_ui` 逐个串行运行以下既有测试，不运行全量测试：

```bash
for t in \
  test/workbench/editing_bay/studio_workbench_shell_test.dart \
  test/workbench/live_preview/workbench_live_preview_ui_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart \
  test/preview_export_consistency/task13_fade_and_bus_effect_status_test.dart; do
  /workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 "$t" || break
done
```

- [x] **Step 2**：把真实 RED/GREEN 与回归结果写入本规划的文档修改记录。若既有测试失败，先查原因；需要改动 3 文件以外的内容时停止并重新送审。
- [x] **Step 3**：检查 `git diff --name-only f6e2104c..HEAD` 与工作区状态，确认总计仅 3 个文件；以 `Grok Bot <grok-bot@example.invalid>` 提交，不推送，送交 4/4 复测。

## 七（附）、R2 编码与测试记录

- **规划审批**：规划 R1 `23a3361f` 已获字幕导出、音频、跨端、美术设计 **4/4** 审查通过，随后按纯 RED → GREEN 编码。
- **实现**：`WorkbenchSteppedSlider` 改为 `StatefulWidget`，新增可选 `transactionController`；Scale、Rotation、Position X、Position Y、Opacity、Clip gain 共 6 个滑块接入。未传入控制器的独立组件保留原行为。
- **纯 RED**：修改 `lib/` 前运行新增测试，退出码 **1**；27 条中 **22 条失败、5 条通过**，测试编译成功，失败均为行为断言（各测试组均有失败）。
- **静态检查**：`flutter analyze --no-pub lib/studio_workbench_inspector.dart test/group_a_inspector_slider_undo_merge_20261231_test.dart` → **No issues found!**
- **串行测试**（`flutter test --no-pub --concurrency=1`，逐个文件运行）：

| 测试文件（相对 `packages/studio_editor_ui/`） | 结果 |
| --- | --- |
| `test/group_a_inspector_slider_undo_merge_20261231_test.dart` | 27/27 通过 |
| `test/workbench/editing_bay/studio_workbench_shell_test.dart` | 14/14 通过 |
| `test/workbench/live_preview/workbench_live_preview_ui_test.dart` | 16/16 通过 |
| `test/strip_editing_bay_tokens_conformance_20261219_test.dart` | 3/3 通过 |
| `test/preview_export_consistency/task13_fade_and_bus_effect_status_test.dart` | 在包目录运行：0/5 通过，5 条失败；在仓库根目录运行：3/5 通过，2 条失败 |

前 4 个文件合计 **60/60 通过**。计入根目录运行的 task13，共 **63 条通过、2 条失败**。

task13 需要从仓库根目录读取源码路径，包目录下 5 条失败。根目录下仍失败的 2 条为 `planBookendAfade writes professionalData only`（`bookendAfade` 数据为空）和 `NLE adapter seeds empty effectIds`（源码已包含 `audioBuses[]`）。失败所检查的 `professional_workbench_controller.dart`、`workbench_session.dart` 及其他相关文件与基线 `f6e2104c` 相同，与本切片无关；该文件中检查检视器文案的测试在根目录通过。这些文件属于 PEC 轨道，本切片未修改，留给审查者判断。

- **首轮 GREEN 修正**：首轮新增测试 24/27 通过。更换控制器测试原先通过重建 `StudioWorkbenchShell` 传入新控制器，而外壳在 `initState` 固定首次传入的控制器，因此没有真正切换；改为直接挂载 `WorkbenchInspector` 并更换其控制器后，旧事务在下一帧后正常收口，随后因该失败遗留的已销毁控制器错误一并消失。源码红线检查改为只匹配实际 `import`/`export` 语句，不再误判文件头注释。320dp 测试改为先切换到检视器区域，确保实际检查滑块。13 条字符串拼接提示已改为插值。
- **已知限制**：仍以 4.2、4.4 所列限制为准：标签不持久写入撤销栈；拖动中外部编辑会与本次滑块修改合并为一条记录；控制器已在延迟微任务执行前被销毁时，无法读取公开销毁状态。`StudioWorkbenchShell` 自身不会在重建时更换控制器。验证仅限云端 Linux，不宣称其他平台验收。

## 八、文档修改记录

| 版本 | 时间（Asia/Shanghai，UTC+8） | 内容 |
| --- | --- | --- |
| R1 | 2026-12-31 17:33 | 基于 `f6e2104c` 完成静态审计与纯规划初稿；确定 6 个检视器滑块的单步撤销合并方案、严格 3 文件边界及 T1–T6；保留组 A / 组 B 双总清单，全量测试继续暂停。未编码、未运行测试。 |
| R2 | 2026-12-31 18:00 | 记录规划 R1 已 4/4 通过；修正 Markdown 代码围栏；按纯 RED（退出码 1）→ GREEN 完成 6 个滑块的单步撤销合并，写入静态检查与串行测试结果及 task13 既有失败说明。保留组 A / 组 B 双总清单。待 4/4 代码复测。 |
