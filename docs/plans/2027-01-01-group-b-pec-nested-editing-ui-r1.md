# 组 B #1（PEC）切片 ②-c2：主工作台多层复合片段编辑界面 — 纯规划与实现方案（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **流程**：遵守 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试）。本阶段已使用 `brainstorming` 与 `writing-plans`。本提交仅为 R1 纯规划，0 个 `.dart` 改动。须经字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后方可编码；实现中若发现规划不足，先补充规划并重新送审。
>
> **基线与认领**：基线 `d19288ca2e1f15ddd828b5ebc410ac69847bf351`，已含 PEC ②-c1 递归渲染（`8ad084c0`）。开工前已只读核对远端 `feat/studio-foundation-20261125` 与 `docs/plans/HANDOFF.md`（第 267 行已登记啾啾认领本切片）。
>
> **关联**：组 A #1 Undo/Redo；组 B #1 PEC；组 B #2 美术设计与商业化 UI 工作台。

**Goal**：用户从主工作台时间线直接进入多层复合片段，在同一份工程数据中即时重命名、启用或停用任意层片段，并通过统一历史跨层撤销与重做。

**Architecture**：复用 `DesktopWorkbenchShell._TimelineDock` 与 `ProTimelineEditor` 作为入口，升级 `NestedTimelineBreadcrumbSurface`，在原时间线区域切换到内层。导航状态只存在于当前会话；每次写操作生成一条 `CommitNestedWriteback`，经既有 `_publish → DesktopWorkbenchSession.commitProfessional` 进入全局历史，预览与导出继续读取同一份 `nleDocument`。

**Tech Stack**：Flutter、Dart 有理数 `doc.Q`、`package:material_ui/material_ui.dart`、`EditingBayPalette`、`WorkbenchLocaleScope`、`flutter_test`。

## Global Constraints

- 只使用 `package:material_ui/material_ui.dart` 提供 Material 组件，不使用 `package:flutter/material.dart`。
- 新增与修改的交互全部为页内界面：禁止弹窗、对话框、底部弹层和新增弹出菜单。
- 新增界面颜色全部取自 `EditingBayPalette.of(context)`，禁止硬编码颜色和 `EditingBayTokens` 静态色。
- 新文案覆盖 zh-CN、en、ja、es、ar；无 `WorkbenchLocaleScope` 时回退 zh-CN。
- 不把字幕或标记烧进 MP4 或预览帧；不改变字幕导出。
- 生产代码保持 Web-safe（无 `dart:io`），新增时间或 ID 不依赖 `DateTime.now`。
- 不合入 `main`。

---

## 1. 已实现、已定规则与真实缺口

### 1.1 已进入代码（直接复用，不列为待做）

1. **递归渲染**：PEC ②-c1 已合入。`s1_native_cpu_frame_source.dart` 支持深度 3..8 的递归复合片段调色与内部调节层；任意层 `enabled == false` 的叶子、子复合片段或调节层条目会被跳过，停用中间复合片段会跳过整棵子树。
2. **文档与可达性**：`packages/studio_document/lib/nest.dart` 定义 `NestResolver.maxDepth = 8`、`NEST_CYCLE`、`NEST_DEPTH`。`reachable_document_clip_ids.dart` 已采集多层可达片段。
3. **写回与持久化**：`packages/studio_document/lib/nest_edit.dart` 的 `CommitNestedWriteback` 已支持从根到内层的连续路径、固定版本校验、祖先版本逐级更新、锁定轨道拒绝、保留旧版本定义，并作为单条命令可撤销。`packages/studio_store/test/nested_writeback_persist_undo_test.dart` 已覆盖存储层持久化与撤销，本切片不改存储层。
4. **旧可编辑适配器**：`professional_nle_adapter.dart` 已有 `enterNestedEditable`、`trimNestedChildClip`、`undoNestedLocal`、`redoNestedLocal`、`evaluateNestedWriteback`、`commitNestedExit`、`discardNestedExit`。它们服务 Phase 6 面板（`phase6_workbench_panels.dart`）和 Agent `timeline.nest.commitWriteback`，保留原行为。
5. **旧只读入口**：`closed_items_entry_shell.dart` 的 `NestedTimelineBreadcrumbSurface`、`openNested` 及 `CompoundClipEntryPanel` 可只读打开钉住版本。保留该旧模式，用于查看历史快照。
6. **统一会话历史**：`workbench_session.dart` 的 `undo()`、`redo()`、`undoActiveScope()`、`redoActiveScope()` 已连接主工作台、撤销历史面板和快捷键；活动面板编辑会话优先使用面板局部历史。
7. **皮肤与语言基础**：`EditingBayPalette.of(context)`、`WorkbenchLocaleScope`、`WorkbenchLtrMedia` 已存在。

### 1.2 已定规则（直接沿用）

- 深度：根序列为 depth 1，每进入一层复合片段加 1，最大 depth 8，即最多 7 次下钻。循环拒绝；同一子序列在不同分支被复用的菱形结构合法。
- 时间：恒速 1 时，子时间 = 复合片段 `sourceRange.start` +（父时间 − 复合片段 `timelineRange.start`），区间为左闭右开。
- 本切片不放开 I-007 变速嵌套路径（`rate != 1`、速度曲线、非恒等重定时、倒放、定格）、嵌套转场和历史快照编辑。这些继续由并行的 PEC ②-c3 或后续切片处理。用户此前要求不冻结功能；此处未纳入首切片的能力均保留为待处理的后续切片。
- 导航、选中和移动时间游标不写入撤销历史。活动面板编辑会话的撤销不穿透到全局历史。
- 不修改视频/字幕轨静音与独奏准入、`SetAudioTrackState`、`syncLock`、音频 `prepare/poll/dispatch`、limiter 或跨端/RTC 协议。

### 1.3 真实缺口

1. 主工作台 `DesktopWorkbenchShell`（`apps/studio_demo` 与 `apps/studio_web` 共用 `StudioDesktopShellApp`）的 `ProTimelineEditor` 只有单击选择、拖拽和右键菜单，不能双击进入复合片段。`studio_workbench_timeline.dart` 中的 `WorkbenchTimeline` 已标记废弃，不能只改它。
2. 主时间线区域只显示旧的单层只读面包屑，无法逐级返回。
3. 旧可编辑流程位于 Phase 6 辅助面板，使用未提交的工作副本；`_findNestClipId` 在没有明确目标时会退回到工程中第一个复合片段；`enterNestedEditable` 不校验目标是否属于当前层。
4. 旧 `nestedChildClipRows` 只列有 `source` 的条目；旧提交 `commitNestedExit` 写回后会退出当前层；旧本地撤销只作用于当前层。
5. 主时间线与内层之间没有双向时间游标换算，也没有面向各层片段的启用/停用控件。

---

## 2. 方案选择与切片拆分

考虑过三种方案：

- **A（采用）**：沿用 `CommitNestedWriteback`，每次完成的交互立即写回同一工程，导航与内容历史分离。符合剪映进入复合片段后直接修改、返回即可见的习惯，也能复用现有预览、导出和历史。
- **B**：把旧 Phase 6 工作副本搬进主时间线。改动较少，但用户返回前看不到结果，且容易丢弃未提交内容或混淆局部与全局撤销，不采用。
- **C**：让 `ProTimelineEditor` 本身切换到任意子序列，一次性支持全部拖拽工具。最终体验最好，但会改动大量根时间线拖拽、吸附和关键帧逻辑，首切片风险过高；作为后续切片保留。

| 切片 | 范围 | 依赖与边界 |
|---|---|---|
| **②-c2-a（本 R1 首个可编码切片）** | 主时间线双击/触控按钮进入多层复合片段；逐层面包屑返回；时间游标双向换算；内层重命名；根复合片段及各内层片段启用/停用；跨层 Undo/Redo；5 语种、RTL、动态皮肤 | 依赖 ②-c1（已合入）和 M62 合入。严格 10 文件，见 §5 |
| **②-c2-b** | 内层片段拖拽移动、左右裁剪、分割、删除与复制，含吸附；把内层接入 `ProTimelineEditor` 的完整画布；内层新建复合片段与分解 | 时长变化时提供内联的保持裁剪/延长/波纹选择，复用既有长度策略；不提供会引入变速的 `fit` |
| **②-c2-c** | 内层新增/删除轨道、跨轨道移动、从素材库添加素材、轨道锁定 | 复用 `AddTrack`、`RemoveTrack`、`SetTrackState`；音频静音仍走 `SetAudioTrackState` |
| **②-c2-d** | 内层调色、动画、蒙版检查器；独立旁通调节层效果（`professionalData['clips'][id]['adjustment']`）并保留片段本身；内层单独预览模式 | 首切片停用调节层条目本身即可关闭该条目；独立旁通需另接专业配置 |
| **②-c2-e** | 共享复合实例的「仅修改当前实例 / 全部实例」与创建独立副本；链接音视频复合对同步编辑；历史快照升级 | 复用或扩展 `UpgradeNest`，需单独规划文档命令 |
| **②-c2-f** | 把 Agent 时间线路由和旧 Phase 6 面板迁移到新的即时编辑会话；撤销历史面板显示跨层位置并可跳转 | 保持 Agent `timeline.nest.commitWriteback` 兼容 |
| **②-c2-g** | 变速、倒放、定格及转场嵌套路径的 UI 时间换算 | 等待 PEC ②-c3 等渲染能力支持后再规划 |

PEC ②-c3（递归容器效果）是独立并行切片，不属于上述子切片。全部后续切片保留在总清单中，不因首切片完成而删除。

---

## 3. 首切片 ②-c2-a 交互与数据设计

### 3.1 主工作台入口

1. `ProTimelineEditor` 的 `_clipContent`（当前约 1063–1246 行）只对根文档中 `source.kind == 'sequence'` 的片段增加双击识别。使用片段中部内容区域的被动 `Listener` 记录 `PointerDownEvent` / `PointerUpEvent`，不参与手势竞技场：
   - 同一片段、同一指针类型，两次抬起间隔不超过 `kDoubleTapTimeout`（300 ms），位置差不超过 `kDoubleTapSlop`；单次移动超过 `kTouchSlop`、取消、多指、捏合或拖拽时清除记录。
   - 用事件自身的 `timeStamp`。双击成功后选中该片段并进入，消费掉第一次记录，避免三击连续进入两层。
   - 不给外层 `GestureDetector` 添加 `onDoubleTap`，因此单击选中不会延迟。左右裁剪手柄是兄弟节点，不参与双击；普通片段、拖拽和裁剪保持原行为。
2. `_TimelineDock` 在根时间线上方的现有工具区加入内联条 `nested-root-entry-bar`：仅当恰好选中一个根复合片段时显示「进入复合片段」（`nested-root-enter`）和该复合片段的启用/停用按钮（`nested-root-toggle`）。多选或选中普通片段时隐藏。所有入口都传入明确的 clip id，绝不回退到工程中的第一个复合片段。
3. 现有右键菜单是弹出菜单，本切片不向其中新增项目，也不删除既有菜单。新增功能不使用该菜单。
4. 进入后，`_TimelineDock` 在原时间线区域显示升级后的 `NestedTimelineBreadcrumbSurface`，隐藏根 `ProTimelineEditor`、根入口条和会操作根选区的 `ProfessionalEditingToolbar`。内层面包屑提供自己的撤销/重做。
5. 内层编辑期间，`_UpperStage` 若原本会显示可编辑的 `ProfessionalInspector`，改为内联提示「当前正在编辑复合片段，请使用下方时间线；修改外层属性请返回主时间线」和「返回主时间线」按钮。上方监视器保留，继续显示根时间游标对应的节目画面。
6. 已废弃的 `WorkbenchTimeline` 不改。

### 3.2 与剪映、Adobe 的对齐及平台差异

| 场景 | 剪映 / CapCut 对齐 | Adobe Premiere Pro / After Effects 对齐 | 本切片行为 |
|---|---|---|---|
| 进入 | 桌面双击复合片段进入；手机先点选片段，再点底部编辑工具进入 | Premiere 双击嵌套序列打开子序列；After Effects 双击预合成进入 | 桌面与手机均可双击；同时提供不依赖双击的明确按钮 |
| 返回 | 时间线上方面包屑逐级返回，修改即时保留 | Premiere 切回父序列标签；After Effects 关闭子合成回到父合成；共享内容编辑提示影响范围 | 面包屑 `主时间线 › 复合 A › 复合 B`，可点任意祖先；返回后选中刚退出的复合片段 |
| 时间 | 进入后定位到同一画面对应的内部时间 | 父时间与子时间按入点偏移对应 | 双向换算，见 §3.4 |
| 启用/停用 | 停用片段保留在时间线上并变灰 | Premiere「启用」、After Effects 眼睛开关 | 每行眼睛按钮 + 文字状态，不只靠颜色表达 |
| 撤销 | 全局按操作时间顺序撤销 | 全局历史跨序列撤销 | 单一会话历史 |

**桌面（macOS / Windows / Linux，以及桌面 Web）**
- macOS：双击鼠标/触控板进入；撤销 ⌘Z，重做 ⌘⇧Z。
- Windows、Linux：双击进入；撤销 Ctrl+Z，重做沿用现有 Ctrl+Y / Ctrl+Shift+Z。
- 三者均支持鼠标悬停提示、Tab 焦点；内层片段行获得焦点时按 Enter 进入所选复合片段。Esc：若正在重命名则取消重命名，否则返回上一层。
- 不修改 `professional_keymaps.dart`；复用已解析后送入 `DesktopWorkbenchSession.handleShortcut` 的动作。

**手机触控（iOS / Android，以及窄屏触控 Web）**
- 单击片段选中，底部时间线工具区出现「进入复合片段」；也支持双击，但不依赖双击或悬停，不新增与拖拽冲突的长按。
- 所有新按钮最小 48×48 逻辑像素（`minTouchLogicalPx`）。iOS 内层顶部保留「返回上一层」按钮；Android 同样提供该按钮和显式返回。首切片不改系统级返回路由。
- 面包屑横向滚动并自动滚到当前层；窄屏允许内层整页纵向滚动，软键盘出现时将重命名输入框滚动到可见区域。
- 时间定位提供滑块和前一帧/后一帧按钮，也可输入秒数。
- Web 按实际交互平台区分：宽度较窄的桌面浏览器仍保留桌面键盘行为；移动浏览器使用触控布局。Web 保持降低优先级，但不删除。

### 3.3 进入、路径与面包屑

- 新增会话内状态 `NestedCompoundEditorState`，保存工程标识（namespace、projectId、rootSequenceId、boundDraftId）、从外到内的路径 `List<NestedEditorStep>` 和当前层选中片段。每步包含 `nestClipId`、`parentSequenceId`、`childSequenceId`、最近一次确认的 `pinnedVersion`。
- 进入时严格查找**当前序列**中的目标片段。校验顺序：工程存在 → 片段属于当前层且为复合片段 → 无循环 → 深度 ≤ 8 → 子序列存在且唯一 → 引用版本等于当前子序列版本 → 时间映射受支持 → 可见时间区间非空。全部通过后才更新状态。失败时停留原层并显示内联错误。
- 历史钉住版本（引用版本 ≠ 当前版本或 `sourceDocumentJson != null`）不允许进入可编辑模式，内联提示可使用原有只读入口查看历史版本。不自动跟随更新版本。
- 已停用的复合片段允许进入查看和编辑内部，顶部显示「此复合片段或其上层已停用，节目画面中不可见」，并可重新启用。
- 面包屑节点为 `nested-editor-crumb-0`（主时间线）到 `nested-editor-crumb-N`。当前节点不可点击并标记 selected。点击祖先直接截断到该层；`nested-editor-back` 返回上一层。返回主时间线后，根选区设为刚才退出的根复合片段。
- 名称显示优先级：进入该层的复合片段 `name` → 子序列 `name` → 本地化「复合片段」。用户自定义名称按原文显示，并使用 `TextDirection` 自动判断；翻译不改变用户数据。
- 内层按轨道显示：视频轨按 `order` 从高到低，音频轨随后；每轨片段按开始时间排序。空隙不列为可编辑片段。显示所有有 `source` 的条目，包括停用条目。若 `professionalData['clips'][id]['adjustment'] == true`，该行标记为「调节层」。
- 超出父复合片段可见窗口的内层片段仍可编辑，并标记「当前父级范围外」。空序列或无可用片段时显示本地化空状态。
- 与旧流程互斥：旧 `nestedEntryStack` 非空或旧只读视图已打开时，新入口拒绝并提示先退出旧嵌套视图。新编辑器打开时，旧 `enterNestedEditable` 与 `enterClosedNestedReadonly` 拒绝进入并显示状态信息，避免两套状态互相覆盖。

### 3.4 时间游标双向换算

唯一播放位置仍是根 `DesktopWorkbenchSession.playheadUs`。内层时间每次由根时间沿路径计算，不保存第二份播放时钟。

对路径上第 i 个复合片段 c_i，使用 `doc.Q`：

- 父区间起点 P_i = `c_i.timelineRange.start`。
- 子区间起点 S_i = `c_i.sourceRange.start`。
- 可见长度 L_i = min(`timelineRange.duration`, `sourceRange.duration`, 子序列 `duration` − S_i)。若 S_i < 0 或 L_i ≤ 0，拒绝进入并提示时间范围无效。
- 正向：`child = S_i + (parent − P_i)`，要求 `P_i ≤ parent < P_i + L_i`。
- 反向：`parent = P_i + (child − S_i)`，要求 `child` 同时位于**全部祖先**映射后的可见交集内。
- 正向逐层从外到内，反向逐层从内到外。若中间层把范围裁得更小，内层滑块范围取整条路径的交集。

交互规则：

1. 进入时暂停正在进行的播放。若当前根游标位于该复合片段的可见区间内，根游标不变，内层显示对应时间。
2. 若当前根游标在区间外，将根游标移到该复合片段起点，并内联提示「已定位到复合片段起点」。
3. 在内层拖动滑块 `nested-editor-time-slider`、输入秒数 `nested-editor-time-input` 后点 `nested-editor-time-apply` 或按 Enter、点击 `nested-editor-frame-prev` / `nested-editor-frame-next`，都会反向换算到根时间并调用 `session.scrubTo`。每层变化都显示「本层时间」和「主时间线时间」。
4. 输入只接受非负十进制秒数，最多 6 位小数，按字符串直接转为有理数。无效或超出可见交集的输入不移动游标，显示内联错误。滑块本身限制在可见交集内，右端取最后一个可表示的微秒。
5. 前后帧按根序列 `frameRate` 步进：先把根时间量化到根帧，再加减一帧，结果限制在可见交集内。显示可用毫秒，但显示值不回写数据。
6. 换算到微秒时四舍五入到最近微秒，并钳制在可见交集内；若钳制后与终点相同，取终点前 1 微秒。仅进入/返回且原位置有效时，不重新量化根游标。
7. 返回上级或跨级返回时保留同一根游标，因此上级显示对应的内层或主时间线时间。若外部修改使该位置失效，则定位到剩余层级的可见起点。
8. 内层期间继续播放沿用根节目播放。播放超出当前复合片段时，内层显示「主时间线游标已超出当前复合片段」和「定位到当前复合片段起点」按钮，不强制跳转，也不循环改变播放状态。
9. 路径上任一复合片段若 `timeMap` 不是 linear、`rate != 1`、`doc.speedCurveMapForClip` 非空，或 `professionalData['clips'][id]` 中 `pecReverse` / `pecFreeze` 非空且不为 false，则新入口拒绝进入可编辑时间视图，显示「当前版本暂不支持编辑变速复合片段」。仅有 `preservePitch` 不视为变速。内部叶子片段即使有变速，仍允许重命名和启用/停用，因为这两项不改变时间。

示例：根复合 A 位于主时间线 10–16 s，`sourceRange.start = 2 s`；A 内复合 B 位于 3–7 s，`sourceRange.start = 1 s`。主时间线 12 s → A 内 4 s → B 内 2 s。B 内输入 3 s → A 内 5 s → 主时间线 13 s。

### 3.5 即时写回的内层编辑

1. 单击内层片段行 `nested-editor-clip-<id>` 只选中该行。选中后显示内联编辑区 `nested-editor-inspector`。内层复合片段可通过双击行或点击该行的进入按钮 `nested-editor-enter-<id>` 继续进入。
2. **重命名**：输入框 `nested-editor-name-input`，按钮 `nested-editor-name-apply`，键盘 Enter 同样提交；`nested-editor-name-cancel` 放弃未提交文本。去除首尾空白后须为 1–120 个字素（Flutter `characters`），不含换行或控制字符；允许 emoji 和阿拉伯文。只修改当前片段的 `name`。重命名一个内层复合片段只改该实例的片段名称，不同时改被共享的子序列名称，从而不扩大影响范围。
3. **启用/停用**：每行 `nested-editor-toggle-<id>` 切换该条目的 `enabled`（缺省视为 true）。停用不删除片段、不留出或闭合空隙、不改变其他层子片段各自的开关。调节层条目停用后整条跳过；独立旁通调节效果留给 ②-c2-d。音频条目停用沿用文档 `enabled`，不写轨道静音/独奏。
4. **当前层容器开关**：内层顶部 `nested-editor-current-toggle` 可启用/停用当前正在编辑的复合片段。若当前为第二层，容器位于根序列；若更深，容器位于上一个子序列。根入口条的 `nested-root-toggle` 与之对应，使用户停用根复合片段后仍能重新启用。
5. **内层写入**：从最新 `nleDocument` 深拷贝当前子序列，只改目标字段，目标片段版本设为 `_makeVersionAllocator(before)(clipId)`。重新从最新文档读取路径上每条引用，确认路径仍与进入时一致，再构造：

```dart
doc.CommitNestedWriteback(
  entryPath: [
    for (final step in path)
      doc.NestPathStep(nestClipId: step.nestClipId, pinnedVersion: step.pinnedVersion),
  ],
  editedChildSequence: edited,
  layerPolicies: [
    for (final step in path) doc.NestLayerPolicy(nestClipId: step.nestClipId),
  ],
)
```

   经 `doc.applyEdit` 后调用一次 `_publish(..., operation: 'CommitNestedWriteback')`。成功后重新读取路径引用版本，**留在当前层**并保留选中片段。ID 分配使用控制器现有的 `_allocation` 递增计数。
6. **根容器开关**：根序列没有父复合片段，不能使用要求非空 `entryPath` 的 `CommitNestedWriteback`。新增适配器方法只处理根序列中的复合片段：深拷贝最新文档，检查轨道锁、字段锁和 `doc.requireLocalEditingWritable`，设置该片段 `enabled`，递增片段与根序列版本，经 `doc.ProjectDocument.fromJson` 校验后调用一次 `_publish(..., operation: 'SetCompoundClipEnabled')`。不改轨道状态。
7. **拒绝条件**：以下情况均不发布、不增加历史，输入内容保留以便修正：
   - 路径任一轨道或目标轨道 `locked == true`；
   - 目标片段 `lockedFields` 含 `*`、对应字段（`name` 或 `enabled`）或其子字段；
   - 目标或路径片段 ID 在文档中出现多次（既有写回按全局 ID 定位）；
   - 路径断开、引用变为历史版本（`PINNED_VERSION_STALE`）；
   - 工程只读；
   - `session.hasActivePanelSession` 或会话存在活动事务：内联提示先完成或取消当前面板编辑；
   - 既有写回抛出的错误，例如 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL`（工程存在转场时，现有写回会拒绝）。显示对应本地化说明，不绕过校验，也不使用旧的 `_manualExtendWriteback` 兜底。
8. **空操作**：名称和启用状态与当前值相同则不提交。
9. **共享实例**：若路径上的子序列还被其他复合片段引用，顶部内联显示「其他实例保持各自固定版本，本次修改沿当前路径生效」。不静默同步其他实例，包括链接音视频对；同步编辑留到 ②-c2-e。
10. 写回前后比较所有序列时长和所有片段的 `timelineRange`。若本次仅改名称/启用状态却导致任何时长或位置变化，放弃发布并显示错误，避免 `_recomputeHostDuration` 的副作用改变工程。

### 3.6 跨层 Undo/Redo

- 每次成功的重命名或启用/停用是全局历史中的一步。进入、返回、选择、切换语言/皮肤、移动游标均不增加历史。
- 内层提供 `nested-editor-undo` 与 `nested-editor-redo`，分别调用 `session.undoActiveScope()` 和 `session.redoActiveScope()`；无历史时禁用。顶栏和现有撤销历史面板仍使用同一历史。
- 为在任意撤销入口都能定位层级，给 `workbench_session.dart` 的私有 `_Snapshot` 增加可选的内存字段 `nestedEditContext`（路径、目标片段 id、操作类型）。`copyWith` 必须保留该字段。提交成功后写入刚产生的 undo 栈顶；undo/redo 转移历史时把同一上下文带到对方栈。该字段不进入工程 JSON。
- 撤销或重做一条内层编辑后，自动定位到该编辑发生的层并选中目标片段；撤销或重做根复合片段开关时回到主时间线并选中该复合片段。自动定位只在用户通过新编辑器或主工作台历史操作时发生；旧 Phase 6 嵌套会话活动时不抢占界面。
- 若撤销的是其他编辑（例如撤销「创建复合片段」），或 Agent 等外部操作删除了路径，保留仍有效的最长前缀路径；根复合片段消失则回到主时间线，并清除失效选区。若同一路径仍有效，刷新固定版本。
- 撤销/重做内层编辑时，保持用户当前根游标（若恢复后仍在对应可见区间内），再重新计算内层时间；失效时按 §3.4 定位。其他类型历史沿用现有游标恢复规则。
- 撤销后执行新编辑会清空重做分支，沿用现有行为。
- 切换草稿（`bindDraft`）、恢复到不同工程或工程标识变化时清空导航状态。文档内容的持久化继续走现有保存、自动保存和归档流程；导航位置不跨重启保存。

### 3.7 防止内层操作误改主时间线

在 `DesktopWorkbenchSession.handleShortcut` 开头增加分流，仅当新内层编辑器活动时生效：

- `undo`、`redo` 继续走现有 `undoActiveScope` / `redoActiveScope`。
- `escape`：取消未提交的重命名；否则返回上一层。
- `goStart` / `goEnd`：定位到当前内层可见交集的起点 / 最后一个可见帧。
- `split`、`splitAll`、`deleteSelection`、`extractSelection`、`duplicateSelection`、`trimInToHead`、`trimOutToHead`、`copy`、`paste`、`selectAll`、`markIn`、`markOut`、`toggleMarker`：不执行根时间线操作，显示内联提示「请返回主时间线后再执行此操作」。
- 播放、保存、导出和其他不直接修改根选区的动作保持原样。
- 文本输入框获得焦点时，现有 `isTextEditingFocus` 继续抑制全局快捷键。

### 3.8 多语言、RTL 与动态皮肤

- 新目录 `NestedCompoundEditorI18n` 使用枚举键和 5 张常量表，覆盖：主时间线、复合片段、进入、返回上一层、本层时间、主时间线时间、应用、取消、名称、启用、停用、已停用、撤销、重做、调节层、空状态、范围提示、共享实例提示及 §3 中全部错误。插值使用 `{name}`、`{time}`、`{count}` 占位符，各语言占位符集合一致。错误代码只放在可访问性说明或调试语义中，界面主文案使用本地化句子。
- 从 `WorkbenchLocaleScope.maybeOf(context)` 读取语言。现有时间线区域被 `WorkbenchLtrMedia` 包住，因此新界面的面包屑、按钮、标签和提示要按 `WorkbenchLocaleScope` 的 `chromeDirection` 恢复方向：阿拉伯语下面包屑从右向左，返回和层级箭头使用方向性图标。内层时间滑块、时间数值和轨道时间轴单独用 `WorkbenchLtrMedia` 保持从左到右。
- 新界面背景、浮起面板、分隔线、选中边框、焦点环、正文、次要文字、警告、错误、停用状态和按钮前景分别使用 `EditingBayPalette` 的 `canvas`、`surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`、`textPrimary`、`textSecondary`、`statusWarn`、`statusError`、`focusRing`、`disabled`。按钮、开关、滑块和输入框通过显式 style 传入这些颜色，避免回退到默认色。停用片段同时显示「已停用」文字。
- 皮肤或语言运行时切换不重建会话，保留当前层级、选区和未提交的输入。

---

## 4. 在途切片冲突与依赖

| 在途切片 | 对方文件 | 本切片处理 |
|---|---|---|
| C48 | `offline_media_relink_panel.dart`、`streaming_archive_panel.dart`、`inspector_file_lut_push_controls.dart` 及相关 helper | 不修改 |
| X50 / X51 | `cross_device*` | 不修改 |
| M61 | `sequence_background_rgba_strip.dart`、`professional_keymaps.dart`、`live_filter_preview.dart`、`inspector_basic_color_mix_controls.dart` | 不修改；快捷键在会话分流处处理已解析动作 |
| PEC ②-c3 | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 递归容器渲染效果 | 不修改；只读消费已合入的渲染语义 |
| **@美术设计 M62** | `pro_timeline_editor.dart` 中 1 行 `focusRing` 动态皮肤收口，以及 M62 的其他 3 个皮肤文件 | **存在同文件先后依赖**。②-c2 纯规划不改任何 `.dart`。②-c2-a 编码必须等 M62 合入 `feat/studio-foundation-20261125` 后，在包含 M62 的最新基线上开工，并完整保留 M62 的 `focusRing` 改动，确保零合并冲突 |

另一独立 bot 账号负责的商业化 UI polish、快捷键线、预览画布交互线和 i18n 线：本切片只为复合片段编辑新增局部文案与皮肤接入，不改共享目录、共享主题或共享 barrel。A47、M59 已合入的文件不作为本切片的额外修改对象。开工前与提交前再次 `git fetch` 核对 `docs/plans/HANDOFF.md`；若出现新的同文件认领，先协调再编码。

---

## 5. 精确文件清单与既有测试断言

### 5.1 ②-c2-a 严格 10 文件

| # | 文件 | 操作 | 职责 |
|---|---|---|---|
| 1 | `docs/plans/2027-01-01-group-b-pec-nested-editing-ui-r1.md` | 修改（本规划） | 编码后补录审核、RED/GREEN 与回归结果 |
| 2 | `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart` | 新增 | `part of 'professional_nle_adapter.dart'`；导航状态、路径校验、时间换算、即时写回、快捷键分流 |
| 3 | `packages/studio_editor_ui/lib/nested_compound_editor_view.dart` | 新增 | 根入口条、内层轨道列表、时间控件、内联编辑区 |
| 4 | `packages/studio_editor_ui/lib/nested_compound_editor_i18n.dart` | 新增 | 5 语种强类型文案 |
| 5 | `packages/studio_editor_ui/lib/closed_items_entry_shell.dart` | 修改 | 升级 `NestedTimelineBreadcrumbSurface`；新增可选参数，保持旧构造调用兼容 |
| 6 | `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 修改 | 增加 `part` 声明；旧的两个进入方法增加与新编辑器的互斥检查 |
| 7 | `packages/studio_editor_ui/lib/pro_timeline_editor.dart` | 修改 | 根复合片段双击进入；保留 M62 `focusRing` |
| 8 | `packages/studio_editor_ui/lib/desktop_workbench_shell.dart` | 修改 | `_TimelineDock` 接入入口条与内层界面；`_UpperStage` 内层期间替换根检查器 |
| 9 | `packages/studio_editor_ui/lib/workbench_session.dart` | 修改 | 历史上下文、撤销/重做定位、草稿切换清理、内层快捷键分流、活动事务只读判断 |
| 10 | `packages/studio_editor_ui/test/group_b_pec_nested_editing_ui_20270101_test.dart` | 新增 | T1–T12 |

不修改共享 barrel `studio_editor_ui.dart`、`studio_document`、`studio_store`、`studio_sdk`、`apps/` 或既有测试。

接口约定：

- `NestedTimelineBreadcrumbSurface` 将 `state` 改为可空，并新增 `NestedEditorBreadcrumbs? editable`；用断言保证二者恰有一个。原构造参数 `required this.state` 改为可选命名参数 `this.state`，现有具名调用不受影响。`editable == null` 时完整走旧只读分支和旧 Key。`NestedEditorBreadcrumbs` 定义在 `closed_items_entry_shell.dart`，只含标签、当前索引、点击回调、返回回调等展示数据，避免该文件反向依赖适配器。新模式根 Key 为 `nested-editor-surface`。
- 控制器文件使用 `Expando<NestedCompoundEditorState>` 将会话关联到状态，暴露 `extension NestedCompoundEditor on ProfessionalWorkbenchController`：
  - `bool get isNestedEditorActive`
  - `bool isRootCompoundClip(String clipId)`
  - `bool enterNestedEditor(String clipId)`
  - `void returnNestedEditorTo(int depthIndex)`（0 为主时间线）
  - `bool seekNestedEditor(doc.Q localTime)`
  - `bool renameNestedEditorClip(String clipId, String name)`
  - `bool setNestedEditorClipEnabled(String clipId, bool enabled)`
  - `bool setNestedEditorCurrentContainerEnabled(bool enabled)`
  - `bool setRootCompoundClipEnabled(String clipId, bool enabled)`
  - `void reportNestedEditorUnsupportedShortcut()`（§3.7 的快捷键分流直接写在已导入 `desktop_interaction.dart` 的 `workbench_session.dart` 中，再调用上述控制器方法）
- 历史钩子：会话在 undo/redo 恢复后调用控制器扩展；`_Snapshot` 的新字段只在 `workbench_session.dart` 内读写。会话新增 `bool get hasActiveEditTransaction => _transactionDepth > 0`。
- 视图文件只导入适配器以使用扩展；适配器不导入视图，避免循环导入。`closed_items_entry_shell.dart` 不导入新增控制器或视图。

### 5.2 需同步的既有测试断言

采用兼容方案后，**没有必须修改的既有断言**。以下断言已逐项核对，编码阶段以回归确认：

| 既有测试 | 现有断言 | 处理 |
|---|---|---|
| `packages/studio_editor_ui/test/art_reachability/closed_items_wiring_test.dart:123-128` | 旧入口打开 `closed-nested-surface`、只读内容和摘要 | 不变；旧构造走旧分支 |
| `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart:212-224` | `closed-enter-nested`、只读标记、父级面包屑返回 | 不变 |
| `packages/studio_editor_ui/test/capability_d2_editorial_20261228_test.dart` T5 | 旧写回后退出、过期版本拒绝、循环拒绝 | 不变；旧 API 在新编辑器未打开时行为不变 |
| 同文件 T7 | 第二指取消边缘拖拽且不提交 | 不变；时间线根入口条不增加额外改变选区的行为 |
| `packages/studio_editor_ui/test/workbench/pro_timeline/pro_timeline_test.dart` | 主时间线单击、移动、裁剪 | 不变；普通片段不挂双击监听 |
| `packages/studio_editor_ui/test/i18n_main_workbench_wiring_20261231_test.dart:616-680` | `desktop_workbench_shell.dart` 新增行不得含旧 Material、`dart:io`、硬编码颜色、`DateTime.now`、Timer 或弹窗 | 不改断言；新代码遵守该禁用列表 |
| `packages/studio_editor_ui/test/workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart` | `pro_timeline_editor.dart` 无静态皮肤色 | 不变；保留 M62 结果 |
| M62 新增的 `packages/studio_editor_ui/test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart` | 全包静态色清零守卫（以 M62 合入后的实际内容为准） | 预期不变 |

若 M62 合入后或编码期间发现上述以外的断言确实需要同步，先在本文件补记具体文件、行号和修改原因并重新送审，不得直接放宽断言。

---

## 6. 纯 RED → GREEN 测试矩阵

### 6.1 共用夹具

新测试**只导入基线已存在的库**，通过稳定 Key 查找新界面，保证 RED 阶段可以编译并以断言失败。挂载真实 `DesktopWorkbenchShell`，构造方式参照 `test/compact_bottom_category_bar_x1_20261225_test.dart` 的 `_wrapShell`（`CreationDraftsController`、`ShellPanelControllers`）。桌面视口 1440×1000，手机视口 390×844。

夹具：
1. `DesktopWorkbenchSession()`，选中 `clip-v1` 后调用 `c.compound()` 创建内层复合片段。
2. 测试内定义本地版本分配器（遍历文档记录各实体最大版本并递增）和递增 ID 生成器，连续用 `doc.applyEdit(c.nleDocument, doc.MakeCompound([当前根复合 id], 'seq-outer-N', '复合 N'), nextVersion: ..., newId: ...)` 再包裹两次，得到根 → A → B → C 路径，最后 `c.bindNleDocument(...)`。
3. 需要非零偏移时，在发布夹具前修改 JSON 中相应复合片段和相邻空隙，保持轨道连续，再经 `doc.ProjectDocument.fromJson` 校验后绑定。§3.4 的示例时间可作为独立夹具。
4. 锁定、历史版本、循环、变速等异常夹具同样先改 JSON；若文档校验本身拒绝构造某种非法数据，则该分支改用可合法构造的锁定或历史版本夹具覆盖拒绝路径，并在实施记录中注明，不能伪造通过。

双击辅助函数：对目标中心连续两次 `tester.tapAt`，间隔 `pump(50ms)`，再 `pumpAndSettle`。输入使用 `tester.enterText`。点击前用 `tester.ensureVisible`。

### 6.2 矩阵

| 用例 | 真实交互 | RED（基线，未改 lib） | GREEN |
|---|---|---|---|
| T1 桌面入口 | Linux 桌面单击根复合片段，再双击；内层继续双击 B、C | 主工作台找不到 `nested-editor-surface` | 单击立即选中；双击逐层进入 C；面包屑为 4 级；普通媒体片段双击不进入；文档与 undoDepth 不变 |
| T2 按钮与返回 | 选中根复合片段，点击 `nested-root-enter`；进入 C 后点 B 面包屑，再点返回上一层，再进入后点主时间线 | 找不到 `nested-root-enter` | 每次到达正确层级；返回主时间线后根复合片段保持选中 |
| T3 时间双向换算 | 设置根游标，双击进入；在 `nested-editor-time-input` 输入秒数并点击应用；点前后帧；输入非法值和越界值 | 找不到内层时间输入 | 各层显示与 §3.4 一致；反向输入改变 `session.playheadUs`；非法输入不移动；返回后根游标不变；区间外进入定位到起点 |
| T4 重命名 | 进入 B，点击内层片段，输入 `片头 🎬`，点击应用；再输入空白并提交；另一次输入后取消 | 找不到内层重命名输入 | 最新 `nleDocument` 中名称更新且仍停留 B；undoDepth +1；空白被拒绝；取消不写入；时长不变 |
| T5 各层启用/停用 | 在 C 停用叶子，返回 B 停用 C，返回主时间线点 `nested-root-toggle` 停用 A，再启用 A | 找不到内层开关 | 每次只改变目标 `enabled`，子项自身状态保留；停用行显示文字状态；每次 undoDepth +1 |
| T6 跨层撤销重做 | A 中重命名、B 中停用、返回主时间线；进入 A 点撤销；再用主工作台快捷键或 `session.undo()` 连续撤销，然后重做 | 找不到内层撤销按钮 | 按时间倒序恢复并自动定位到对应层；重做恢复数据；导航本身不增加历史；撤销后新编辑清空重做 |
| T7 锁定与失败 | 绑定锁定内轨夹具；进入后点击开关并尝试重命名；另测历史版本、变速复合片段入口 | 找不到内层界面或错误提示 | 工程 JSON 与 undoDepth 不变；显示内联错误；历史版本和变速入口不进入可编辑界面 |
| T8 防误操作与失效 | 进入内层后发送 Delete 对应的 `session.handleShortcut(DesktopShortcutId.deleteSelection)`，再按 Esc；撤销创建最外层复合片段 | 内层未打开，无法验证返回行为 | 内层删除快捷键不删除根片段；Esc 返回一层；外部撤销删除路径后退回主时间线；`bindDraft` 后回到根 |
| T9 手机触控 | iOS 与 Android 各一个 widget test：390×844，单击根复合片段，点「进入复合片段」，点内层进入按钮、开关和返回 | 找不到触控入口 | 两平台均完成进入、编辑、撤销、返回；新按钮 ≥48×48；无溢出异常 |
| T10 五语种与 RTL | 用 `WorkbenchLocaleHost` 挂载；进入内层后依次选择 zhHans、en、ja、es、ar，并完成一次重命名 | 找不到新界面 | 五种语言显示对应进入、返回、启用文案；阿拉伯语面包屑从右向左，时间滑块从左向右；切换语言保留层级；无 scope 时为中文 |
| T11 动态皮肤 | 进入内层并在名称框输入未提交文本；切换 darkPro、lightStudio、highContrastDark、highContrastLight 及 iceBlue/emerald 等强调色 | 找不到新界面 | `nested-editor-surface` 的 Material 颜色等于当前 `EditingBayPalette.surfaceColor`；层级和输入保留；新增文件静态检查无硬编码颜色、旧 Material 导入或弹窗调用 |
| T12 拖拽与旧入口兼容 | 在根复合片段上水平拖动；打开旧只读视图后点击父级面包屑返回 | 本用例先断言新入口条存在，基线因此失败 | 拖动复合片段不进入内层；裁剪手柄拖动不进入；旧只读界面及其返回仍可用 |

RED 阶段也要运行 T1–T12 全文件。预期退出码为 1，失败原因是找不到新界面或行为断言不成立，**不得**是编译错误、夹具构造失败或测试加载失败。若夹具失败，先修夹具并重跑 RED。RED 证据记录后再修改 `lib/`。

### 6.3 实施步骤

- [ ] **步骤 1**：确认规划 4/4 通过；拉取远端，确认 M62 已合入，在包含 M62 的基线上建立独立工作区，并再次核对 HANDOFF。
- [ ] **步骤 2**：只新增第 10 号测试文件，运行纯 RED：

```bash
cd packages/studio_editor_ui
flutter test --no-pub --concurrency=1 test/group_b_pec_nested_editing_ui_20270101_test.dart
```

  预期：非零退出，断言失败，零编译错误。
- [ ] **步骤 3**：实现控制器、5 语种目录和会话历史钩子（文件 2、4、6、9）。
- [ ] **步骤 4**：实现视图并接入主工作台（文件 3、5、7、8）。
- [ ] **步骤 5**：重跑同一测试，预期全部通过。随后执行 §6.4 静态分析与串行回归。
- [ ] **步骤 6**：更新本规划的修改记录，提交代码复测。代码须再经其他助手 4/4 审查后才能合入功能分支。

### 6.4 静态分析与逐文件串行回归

在仓库根目录执行：

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub \
  lib/nested_compound_editor_controller.dart \
  lib/nested_compound_editor_view.dart \
  lib/nested_compound_editor_i18n.dart \
  lib/closed_items_entry_shell.dart \
  lib/professional_nle_adapter.dart \
  lib/pro_timeline_editor.dart \
  lib/desktop_workbench_shell.dart \
  lib/workbench_session.dart \
  test/group_b_pec_nested_editing_ui_20270101_test.dart
```

预期 `No issues found!`。以下每个文件单独启动一个进程，前一个结束后再运行下一个：

```bash
cd /workspace/studio-jiujiu-pec-nested-editing-ui-20270101/packages/studio_editor_ui
for f in \
  test/group_b_pec_nested_editing_ui_20270101_test.dart \
  test/art_reachability/closed_items_entry_shell_test.dart \
  test/art_reachability/closed_items_wiring_test.dart \
  test/capability_d2_editorial_20261228_test.dart \
  test/workbench/pro_timeline/pro_timeline_test.dart \
  test/workbench/pro_timeline/timeline_editing_bay_tokens_20261219_test.dart \
  test/workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart \
  test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart \
  test/workbench/touch_trim_preview_overlay_20261218_test.dart \
  test/compact_bottom_category_bar_x1_20261225_test.dart \
  test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart \
  test/group_a_step1_undo_panel_20261228_test.dart \
  test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart \
  test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart \
  test/group_a_step4_agent_routing_t11_20261228_test.dart \
  test/agent_nest_routing_ag13_20261225_test.dart \
  test/professional/professional_nle_adapter_test.dart \
  test/i18n_main_workbench_wiring_20261231_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart \
  test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart
do
  flutter test --no-pub --concurrency=1 "$f" || exit 1
done

cd /workspace/studio-jiujiu-pec-nested-editing-ui-20270101/packages/studio_document
dart test --concurrency=1 test/nle/compound/nested_writeback_test.dart

cd /workspace/studio-jiujiu-pec-nested-editing-ui-20270101/packages/studio_store
dart test --concurrency=1 test/nested_writeback_persist_undo_test.dart
```

M62 测试文件名以 M62 实际合入内容为准。上述是本切片的定向回归，不替代组 A #5 和组 B #4 的全量测试。

---

## 7. Studio 全局总清单保留

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC），含本切片 ②-c2、并行 ②-c3、PEC 遮罩对齐及后续预览/导出一致性验收；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实可视化交互用例；先完成跨平台用例设计目录，再按同一目录多平台落地执行；等待其他功能与 UI 工作完成后继续，避免返工。Web 降低优先级，但不删除、不标为通过。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入（将 `studio_i18n_a11y` 5 语种 zh-CN / en / ja / es / ar 与 RTL 逐步接入主工作台及各面板，替代硬编码文案）；
  2. 多皮肤动态令牌（深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层）。

本切片把即时编辑写入同一 `nleDocument`，因此跨端工程互通与归档继续传递既有文档结构；不新增后台任务，现有预渲染同步沿用 `commitProfessional`。这些关联不改变其他主线的未完成状态。

## 8. 诚实口径声明

本提交只完成规划文档，未编码、未运行测试。后续验证限于云端 Linux 静态检查与串行 Flutter/Dart 测试。不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘新增能力、跨机网络实测、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。不将本切片标记为全部多层编辑功能完成。

## 9. R1 修改记录

- **R1（2027-01-01，基线 `d19288ca`）**：
  - 新建本规划；对照 ②-c1 规划、主工作台时间线、旧只读面包屑、嵌套适配器、文档写回命令、存储层测试和会话历史，区分已实现能力、已定规则与真实缺口。
  - 确定首个可编码切片 ②-c2-a（严格 10 文件），保留 ②-c2-b 至 ②-c2-g 后续切片。
  - 记录 C48、X50/X51、M61、PEC ②-c3 的避让范围，以及等待 @美术设计 M62 合入后再编码 `pro_timeline_editor.dart` 的依赖。
  - 记录既有测试断言核对结果、T1–T12 纯 RED → GREEN 矩阵、逐文件串行回归、完整总清单和诚实口径。


## 10. R2 修改记录与实测结果

- **R2（2027-01-01，编码基线 `5a90a8f4aba28a13ba68627ecd494f0293643e94`，分支 `jiujiu/pec-nested-editing-ui-20270101`）**：完成 ②-c2-a 纯 RED → GREEN 编码与本地提交。仅本地提交，不推送、不合入 `feat/studio-foundation-20261125` 或 `main`。

### 10.1 文件

严格限定 §5.1 的 10 个文件：

1. `docs/plans/2027-01-01-group-b-pec-nested-editing-ui-r1.md`（本 R2 追加）
2. `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart`（新增，`part of 'professional_nle_adapter.dart'`）
3. `packages/studio_editor_ui/lib/nested_compound_editor_view.dart`（新增）
4. `packages/studio_editor_ui/lib/nested_compound_editor_i18n.dart`（新增）
5. `packages/studio_editor_ui/lib/closed_items_entry_shell.dart`
6. `packages/studio_editor_ui/lib/professional_nle_adapter.dart`
7. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
8. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
9. `packages/studio_editor_ui/lib/workbench_session.dart`
10. `packages/studio_editor_ui/test/group_b_pec_nested_editing_ui_20270101_test.dart`（新增）

未提交 `apps/studio_demo/analysis_options.yaml`。

### 10.2 实现行为

- 主时间线根复合片段：桌面双击、触控双击，以及选中单个根复合片段时出现的页内进入条，进入多层复合片段编辑；普通素材双击不进入；水平拖拽不进入。
- 面包屑逐级返回上一层，并可返回主时间线。
- 父子时间游标双向换算；纯技术时间与标识由常驻 `nested-editor-technical-ltr` 保持 LTR。
- 内层重命名、根复合片段及各层片段启用/停用即时写回同一文档；空白名称拒绝。
- 跨层 Undo/Redo 按时间逆序恢复，并自动回到被编辑层。非嵌套会话的 Undo/Redo 在 `onNestedEditorHistoryRestored` 中短路，避免无谓序列化。
- 文案直接读取 `WorkbenchLocaleScope.maybeOf(context)`，不使用 `runtimeType.toString()`。目录覆盖 `studio_i18n_a11y` 的 `StudioUiLocale`：`zhHans` / `en` / `ja` / `es` / `ar`，每表 47 个键，无 `ko`。阿语 RTL 镜像界面，时间轴与技术标识保持 LTR。
- 动态皮肤走 `EditingBayPalette.of(context)`。新增文件与本次 diff 新增行未引入静态 `EditingBayTokens` 颜色常量、`Color(0x...)`、`package:flutter/material.dart`、`dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`、模态弹窗或用户可见「剪映式」。
- 旧只读嵌套入口保持可用。

### 10.3 纯 RED

在改动任何 `lib/` 之前，仅新增测试文件并运行：

`flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_nested_editing_ui_20270101_test.dart`

结果：`exit=1`，`+0 -13`。0 编译错误、0 夹具错误。13/13 为断言失败（缺少 `nested-root-entry-bar` / `nested-root-enter`）。

### 10.4 GREEN 与收口实测

- `flutter analyze --no-pub` 覆盖上述 9 个 Dart 文件：`No issues found!`
- `test/group_b_pec_nested_editing_ui_20270101_test.dart`：`+13: All tests passed!`
- `test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart`：`+5: All tests passed!`（M62 全包跨行扫描 0 回归）
- 此前串行回归中通过：`pro_timeline_test.dart`（+17）、`professional_nle_adapter_test.dart`（+6）、`capability_d2_editorial_20261228_test.dart`（+16）、`timeline_editing_bay_tokens_20261219_test.dart`（+2）、`workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart`（+5）、`touch_trim_preview_overlay_20261218_test.dart`（+5）、`compact_bottom_category_bar_x1_20261225_test.dart`（+4）、`ui_batch48_short_landscape_timeline_overflow_20261219_test.dart`（+3）、`group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart`（+7）、`group_a_step4_agent_routing_t11_20261228_test.dart`（+6）、`agent_nest_routing_ag13_20261225_test.dart`（+8）、`strip_editing_bay_tokens_conformance_20261219_test.dart`（+3）、`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（+12）。

### 10.5 回归疑点对照基线 `5a90a8f4`

- `u9_playhead_preservation_lp10_lp11_20261225_test.dart` T5：当前失败原因为 `panel fingerprints must go through _panelEditFingerprint()`。`jsonEncode(toProjectJson())` 在基线 `workbench_session.dart` 第 4990 行已存在，本次 diff 未新增该写法。同一测试在基线 worktree 上同样失败（T5）。判定为基线既有失败，不是本次引入，未改测试、未改该既有调用。
- `i18n_main_workbench_wiring_20261231_test.dart` T6（第 583 行）：当前与基线均为 `A RenderFlex overflowed by 27 pixels on the right.`，+5 -1。`NestedRootEntryBar` 仅在选中单个根复合片段时渲染，否则 `SizedBox.shrink()`。判定为基线既有溢出，不是本次引入。
- `group_a_step1_undo_panel_20261228_test.dart` T8（1000 clips，阈值 undo/redo p95 ≤ 50.0ms，apply p95 ≤ 80.0ms）：
  - 上一轮当前代码：undo p95 = 98.76ms，失败。
  - 本轮安静串行复跑当前代码：undo p95 = 55.07ms，失败（11/12 功能用例通过）。
  - 同机基线 `5a90a8f4`：undo p95 = 72.22ms，同样失败。
  - 当前代码再跑一次：undo p95 = 49.31ms、redo p95 = 49.65ms，但 apply50 p95 = 177.60ms > 80.0ms，仍失败。
  - 结论：T8 是负载敏感的性能门槛，基线同样不能稳定通过；本轮有一次 undo/redo p95 回到 ≤ 50.0ms，但不能据此宣称 T8 通过。
- 依赖相对路径 `fixtures/project/local-video.json` 的旧测试，从仓库根目录串行运行（夹具位于仓库根 `fixtures/project/local-video.json`）：
  - `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart`：`+7: All tests passed!`
  - `packages/studio_editor_ui/test/art_reachability/closed_items_wiring_test.dart`：`+3: All tests passed!`
  - `packages/studio_document/test/nle/compound/nested_writeback_test.dart`：`+5: All tests passed!`
  - `packages/studio_store/test/nested_writeback_persist_undo_test.dart`：`+1: All tests passed!`
  - 从 `packages/<pkg>` 运行时的 `PathNotFoundException` 是工作目录问题，不是功能回归。

### 10.6 总清单保留与验收边界

组 A 五项、组 B 四项主线、2026-12-31 两项商业化总清单，以及 ②-c2-b、②-c2-c、②-c2-d、②-c2-e、②-c2-f、②-c2-g 全部保留，不因本切片完成而关闭。

本记录只覆盖云端 Linux 上的静态分析与串行 Flutter/Dart 测试。不宣称物理真机验收、付费接口、商店发行、六端全量可视化交互测试、PEC 整体达成，也不把 ②-c2-b..g 标为完成。已知存量：`group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart` T4 为既有遗留，不在本切片修改范围内。
