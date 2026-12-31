# PEC ②-c2-b：复合片段内层多轨时间线、分割、同轨移动与左右修剪（R2）

> **For agentic workers:** 规划使用 superpowers:brainstorming、superpowers:writing-plans；审核使用 superpowers:requesting-code-review、superpowers:receiving-code-review；编码使用 superpowers:using-git-worktrees、superpowers:test-driven-development、superpowers:subagent-driven-development（无子代理时用 superpowers:executing-plans）；测试使用 superpowers:verification-before-completion、superpowers:systematic-debugging。按下方复选框执行。

- 日期：2027-01-01（Asia/Shanghai，UTC+8）
- 认领：啾啾；工作区 /workspace/studio-jiujiu-pec-nested-editing-ui-c2b-20270101；分支 jiujiu/pec-nested-editing-ui-c2b-20270101
- 基线：feat/studio-foundation-20261125 @ 442363f1bc427f2f15542f4ac7d7818883a62fd9。本文行号均指该基线。
- 上位规划：docs/plans/2027-01-01-group-b-pec-nested-editing-ui-r1.md，其中第 70 行定义 ②-c2-b。
- 状态：R1 规划 d96bbe1d 已通过 4/4 审核；R2 已完成本地实现与串行测试（见 §14），待字幕导出、音频、跨端、美术设计进行 4/4 代码审查。本次不改共享 HANDOFF.md，由合并方下次更新台账时登记本切片。

**Goal:** 用户从主工作台进入多层复合片段后，直接看到按时间比例排列的内层多轨时间线，并能分割、同轨移动和左右修剪内层片段；每次完成的编辑成为外层工程中的一条可撤销操作。

**Architecture:** 在已合入的 ②-c2-a 内层编辑器中增加专用画布，保留原有片段列表。控制器生成子序列副本，通过带可选结构编辑参数的 CommitNestedWriteback 原子更新子序列和顶层效果，再经现有 _publish 写入同一工程和统一历史。

**Tech Stack:** Flutter / Dart、package:material_ui/material_ui.dart、studio_document 有理数 Q、WorkbenchLocaleScope、EditingBayPalette。

## Global Constraints

- 遵守 docs/studio/DEVELOPMENT-PROCESS.md，顺序为规划设计 → 审核优化 → 编码 → 测试。实现发现规划缺口时，先补规划、记录修改并重新送审。
- 新 UI 只使用 package:material_ui/material_ui.dart。零弹窗：不使用 showDialog、showModalBottomSheet、Dialog、AlertDialog。不引入 dart:io、dart:ffi、dart:isolate、dart:html。
- 新增按钮和独立拖动控件在所有平台均为 ≥48×48 dp。颜色全部来自 EditingBayPalette.of(context)，不写硬编码 Color(0x...)。
- 文案提供 zhHans、en、ja、es、ar，读取 WorkbenchLocaleScope.maybeOf(context)；缺少作用域时为简体中文。零 runtimeType.toString()，用户界面不出现内部术语「剪映式」。不用 DateTime.now、Timer.，不烧录字幕或标记。
- 不改 schema v10、跨端/RTC 协议、SetAudioTrackState、syncLock、音频 prepare/poll/dispatch、limiter。不合入 main，不 force-push。
- 嵌套深度最多 8；时间区间左闭右开。测试逐文件串行运行。

## 1. 现状：已完成、已定规则与缺口

### 1.1 已进入代码

| 能力 | 位置 |
|---|---|
| 主工作台进入多层复合片段、选择、定位 | packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:448、packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:590、packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:600 |
| 父子时间换算 | packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:381、packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:387、packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:405 |
| 内层重命名、启用/停用的即时写回 | packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:762，结束于 932 行 |
| 跨层撤销、重做恢复层级 | packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:1110 |
| 文档写回命令 | packages/studio_document/lib/nest_edit.dart:676，实现 packages/studio_document/lib/nest_edit.dart:952 |
| 根时间线分割、移动、修剪 | packages/studio_document/lib/edit_algebra.dart:3176、packages/studio_document/lib/edit_algebra.dart:3200、packages/studio_document/lib/edit_algebra.dart:3218 |
| 效果关键帧裁切函数 | packages/studio_document/lib/effect_registry.dart:98、packages/studio_document/lib/effect_registry.dart:399、packages/studio_document/lib/clip_gain.dart:130 |

### 1.2 已定规则，继续沿用

- 子时间 = 复合片段 sourceRange.start +（父时间 − 复合片段 timelineRange.start）。唯一播放位置是根 session.playheadUs。
- 共享复合实例只修改当前路径，其他实例保留各自固定的版本。
- 进入、返回、选择、缩放和切换吸附不进入撤销历史。内层编辑时不得误改根时间线选区。
- 锁定、只读工程、过期路径、活动事务和转场冲突均失败关闭，不用其他命令绕过。
- 不提供会引入变速的 fit。

### 1.3 真实缺口

1. 内层片段当前只以列表呈现，见 packages/studio_editor_ui/lib/nested_compound_editor_view.dart:728。用户看不到多个轨道上的时间位置、空隙和相邻关系，也不能拖动片段。
2. 内层检查区 packages/studio_editor_ui/lib/nested_compound_editor_view.dart:739 只有重命名。
3. packages/studio_editor_ui/lib/workbench_session.dart:5090 起，内层分割快捷键只提示返回主时间线。
4. CommitNestedWriteback 只能提交 editedChildSequence，不能同步顶层 effects。右段若直接复制原 effectIds，效果所有者会冲突。
5. 现有写回要求所有片段位置不变，见 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:717，不能直接用于时间编辑。

## 2. 方案对比与切片拆分

| 方案 | 优点 | 问题 | 结论 |
|---|---|---|---|
| A：②-c2-b 一次完成全部功能 | 一次交付完整 | 删除、复制、重建复合关系、时长伸缩和根画布迁移的数据风险不同，文件和审核范围过大 | 不采用 |
| B：首刀新增专用内层多轨画布，只做保持容器总时长的分割、同轨移动和左右修剪 | 沿用现有入口、面包屑和历史；不改根时间线拖拽代码；可以独立交付并审核 | 暂时与原列表并存，②-c2-b4 再统一画布 | 采用 |
| C：首刀直接让 ProTimelineEditor 切换到子序列 | 最终界面统一 | 根画布同时处理根选区、关键帧、转场和多种拖拽，容易回归主时间线 | 留到 ②-c2-b4 |
| D：复用旧 Phase 6 工作副本 | 改动少 | 返回前用户看不到结果，撤销语义与现有即时写回不一致 | 不采用 |

选择 B 的原因：剪映进入复合片段、Premiere 打开嵌套序列后，用户最常做的是定位播放头、分割、移动和修剪。这三种操作可以在不改变容器总时长的前提下完成，且每次结果都能立即撤销。②-c2-b1 把编辑限制在当前子序列范围内，先稳定效果同步、边界约束和单步历史，再在其上增加会移除或新增内容的操作。

| 子切片 | 范围 | 为什么单独拆出 |
|---|---|---|
| **②-c2-b1（本文首刀，唯一可在审核后编码）** | 内层多轨时间线、选择与进入、播放头分割、同轨拖动与微调、吸附、左右修剪、精确输入、效果同步 | 首个可独立交付的闭环 |
| ②-c2-b2 | 内层删除、波纹删除、复制副本；链接音视频以外的字幕/标记绑定迁移；蒙版等其他关键帧的分割同步 | 删除要清理效果和引用；复制要深拷贝效果及专业数据；波纹删除会影响后续片段。这些引用处理不同于 b1 |
| ②-c2-b3 | 内层新建复合片段与分解 | 会新增或删除序列层级，需要处理嵌套深度、共享实例、路径变化和 ID 重映射 |
| ②-c2-b4 | 内层接入完整 ProTimelineEditor | 需要让根画布识别任意子序列，涉及主时间线核心文件，应在 b1–b3 行为稳定后单独回归 |
| ②-c2-b5 | 容器时长变化时的内联选择：保持裁剪、延长、波纹；不提供 fit | 会改变外层复合片段甚至后续主时间线内容，需要用户明确选择 |

原 ②-c2-b 的全部内容都保留在上述子切片中，没有删除任何功能。

## 3. ②-c2-b1 严格文件范围（9 个）

| # | 文件 | 变更 |
|---|---|---|
| 1 | docs/plans/2027-01-01-group-b-pec-nested-editing-ui-c2b-r1.md | 本文档；实施后追加实测和修改记录 |
| 2 | packages/studio_document/lib/nest_edit.dart | 修改：新增可选结构编辑参数及效果同步 |
| 3 | packages/studio_editor_ui/lib/nested_compound_editor_controller.dart | 修改：状态、校验提取、分割、移动、修剪、Esc |
| 4 | packages/studio_editor_ui/lib/nested_compound_editor_view.dart | 修改：挂载新画布 |
| 5 | packages/studio_editor_ui/lib/nested_inner_timeline_view.dart | 新增：内层多轨画布、工具条、精确编辑区 |
| 6 | packages/studio_editor_ui/lib/nested_inner_timeline_i18n.dart | 新增：5 语种目录 |
| 7 | packages/studio_editor_ui/lib/workbench_session.dart | 修改：仅接入内层分割快捷键 |
| 8 | packages/studio_editor_ui/test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart | 新增：T1–T14 |
| 9 | packages/studio_document/test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart | 新增：D0–D4 |

第 2、3、4、7 项在基线存在；第 1、5、6、8、9 项在基线不存在。不修改 professional_nle_adapter.dart、pro_timeline_editor.dart、desktop_workbench_shell.dart、共享导出文件、既有测试或 apps/studio_demo/analysis_options.yaml。超出此范围须先补规划并重新送审。

### 3.1 并发避让

开工前已 fetch，并核对远端 HANDOFF.md 及下列工作区的提交、规划和未提交文件。

| 在途切片 | 已核对版本 | 不触碰的文件（以下 UI 文件位于 packages/studio_editor_ui/lib/） |
|---|---|---|
| A49 R3 | 27cd355b | audio_final_3panels_i18n.dart、audio_envelope_loudness_strip.dart、audio_i023_underrun_phase_strip.dart、audio_v024_parity_diagnostics_strip.dart 及其测试、规划 |
| M63 R3 | 748f0dbc | workbench_inspector_task_play_3panels_i18n.dart、inspector_basic_color_mix_controls.dart、background_task_pipeline_panel.dart、play_presentation_host.dart 及其测试、规划 |
| M64 | 4568c6ae | workbench_settings_progress_ux_3panels_i18n.dart、settings_capability_center.dart、workbench_task_progress_badge.dart、studio_platform_ux.dart 及其测试、规划 |
| C49 | 26014fb9 及未提交改动 | inspector_3d_runtime_transitions_4panels_i18n.dart、nerf_3dgs_l1_inspection_panel.dart、phase7_model_runtime_settings.dart、inspector_remaining_transitions_controls.dart、inspector_iris_wipe_controls.dart 及其测试、规划 |
| X52 | 5ddfb949 及未提交改动 | multidevice_4panels_i18n.dart、compute_schedule_status_card.dart、collab_edit_panel.dart、web_responsive_status_banner.dart、touch_trim_preview_overlay.dart 及其测试、规划 |
| PEC ②-c3-b | c36e0510，送审中 | packages/studio_sdk/lib/s1_native_cpu_frame_source.dart、packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart，以及该规划 5.1–5.3 节列出的 packages/studio_sdk/test 下 8 个测试文件和 packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart |
| 另一 bot 账号 | 远端 HANDOFF.md 第 20–22 行 | preview_transform_handle_overlay.dart、caption_bilingual_sidecar_audit_strip.dart、offline_media_relink_panel.dart、audio_v024_parity_diagnostics_strip.dart、desktop_interaction.dart、professional_keymaps.dart |

本切片 9 个文件与上述范围交集为空。HANDOFF.md 第 289 行记录 ②-c2-a 已合入并释放其文件，因此本切片可以使用内层控制器、内层视图和 workbench_session.dart。PEC ②-c3-b 规划第 213 行提到 workbench_session.dart 只是为了避让，它本身不改该文件。编码前再次 fetch 并核对。


## 4. 与剪映、Adobe Premiere Pro 的交互对齐

| 操作 | 剪映复合片段 | Adobe Premiere Pro 嵌套序列 | 本切片行为 |
|---|---|---|---|
| 进入和返回 | 进入复合片段，在同一界面编辑内部内容，通过顶部返回主时间线 | 双击嵌套片段打开嵌套序列；用序列标签切回 | 沿用 ②-c2-a：桌面双击复合片段进入，手机点选后可用「进入复合片段」；内层面包屑逐层返回 |
| 内层多轨时间线 | 视频轨在上、音频轨在下，片段长度与时间成比例，竖线表示播放头 | V 轨从上到下递减，A 轨在下；标尺显示当前序列时间 | 按当前子序列绘制全部轨道，包括空轨道；标尺和播放头使用当前子序列时间 |
| 选择片段 | 单击或轻点选中，选中片段显示两端手柄 | 选择工具 V 单击选中；双击内部嵌套片段打开下一层 | 单击立即选中画布和列表中的同一片段；双击内层复合片段进入下一层；普通片段双击只保持选中 |
| 分割 | 在播放头处分割所选片段，画面内容保持连续 | Ctrl/⌘+K 在播放头添加编辑点，另有剃刀工具 C | 工具条按钮和现有 split 快捷键都在播放头分割；不新增剃刀模式 |
| 拖动移动 | 横向拖动片段，靠近播放头或其他片段边缘时吸附 | 选择工具拖动；S 切换吸附 | 横向拖动只在同一轨道内移动；吸附到播放头、片段边缘和边界；原位置留下空隙 |
| 左右修剪 | 拖选中片段的左、右手柄，向内剪短，向素材余量内拖可恢复 | 选择工具拖入点或出点是常规修剪，波纹修剪是另一工具 | 左右边缘分别修剪，另一端固定；修剪后留下空隙，不推动其他片段 |
| 撤销重做 | 完成一次拖动或修剪后，一次撤销恢复 | 整个拖动手势和内部序列修改都由工程历史管理 | 每个完成的编辑写入外层工程的统一历史一条；撤销、重做自动回到发生编辑的层级 |

本切片与 Premiere 的一个明确差异：拖到另一个片段上时，Premiere 可能执行覆盖或插入。本切片不覆盖、不插入，显示冲突并拒绝，避免静默丢失内容。Premiere 的独立序列标签也不在本切片复制，沿用现有面包屑。

### 4.1 平台差异

- **macOS**：鼠标或触控板拖动，吸附阈值 8 dp；按住 Option 临时关闭吸附；悬停显示本地化提示。分割、撤销、重做沿用现有键位。
- **Windows**：鼠标拖动，阈值 8 dp；按住 Alt 临时关闭吸附。
- **Linux**：与 Windows 相同的桌面交互。云端 Linux widget test 是本次后续验证环境。
- **iOS**：390×844；轻点选中，选中后在画布下方出现移动、左修剪、右修剪三个 48×48 dp 控件。片段本身也可横向拖动；纵向滑动用于滚动页面。
- **Android**：390×844 与 844×390 使用同一触控布局；保留可见的返回上一层按钮，不改变系统返回行为。
- **Web**：只读使用传入的 profile 决定桌面或触控布局：widget.profile.kind == StudioPlatformUxKind.mobileCompact 时为触控，见 packages/studio_editor_ui/lib/nested_compound_editor_view.dart:341。桌面 Web 用桌面交互。Web 降低优先级，但代码保持可编译。不修改 studio_platform_ux.dart。

## 5. 界面与编辑规则

### 5.1 内层多轨时间线

1. 在 packages/studio_editor_ui/lib/nested_compound_editor_view.dart:716 之前插入 NestedInnerTimeline。原片段列表保留在画布下方，继续提供重命名、启停和进入按钮，因此 ②-c2-a 的入口不变。
2. 画布 Key：nested-inner-timeline。轨道从当前子序列读取，排序与 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:1297 相同：非音频轨按 order 降序，音频轨在下按 order 升序。空轨道也显示。轨道行高至少 56 dp。
3. 默认 1× 时，时间轴宽度等于可视区域去掉 72 dp 轨道名称列后的宽度。缩放为 1×、2×、4×，按钮 nested-inner-zoom-out、nested-inner-zoom-in。放大后横向滚动，轨道名称列固定。
4. 片段块 Key：nested-inner-clip-<clipId>。左坐标 = start / 子序列时长 × 时间轴宽度，宽度 = duration / 子序列时长 × 时间轴宽度。名称原样显示，超出省略。停用时显示「已停用」，锁定轨道显示「已锁定」。片段块宽度保持时间比例。宽度不足 48 dp 的短片段，会在画布下方显示对应的选择按钮 nested-inner-select-<clipId>（≥48×48 dp）；点击后使用精确区的独立控件编辑。
5. 父级可见窗口之外的区域用 canvas 色半透明覆盖，旁边显示「父级不可见」。允许在当前子序列内编辑这些区域，分割则要求播放头位于父级可见窗口内。
6. 点击标尺 nested-inner-ruler 调用 seekNestedEditor；超出父级可见窗口时沿用现有错误，播放头不动。播放头 Key：nested-inner-playhead。
7. 双击使用被动 Listener 记录指针，不给片段设置 onDoubleTap，保证单击无延迟。两次抬起间隔 ≤300 ms、位移 ≤kTouchSlop 才算双击；拖动、取消、多指时清除记录。双击成功后清除记录，避免三击连续进入两层。片段获得焦点时按 Enter，若为复合片段则进入下一层。

### 5.2 工具条与精确编辑

- 工具条 nested-inner-toolbar 使用可换行 Wrap：分割 nested-inner-split、吸附 nested-inner-snap（默认开启）、前移一帧 nested-inner-nudge-prev、后移一帧 nested-inner-nudge-next、放大、缩小。
- 选中片段后显示 nested-inner-precise，包含移动控件 nested-inner-move-handle、左修剪控件 nested-inner-left-handle、右修剪控件 nested-inner-right-handle，均为 ≥48×48 dp，横向拖动与拖动画布对应位置效果相同。
- 画布内选中片段宽度 ≥144 dp 时，片段两端显示修剪手柄 nested-inner-trim-in-<clipId>、nested-inner-trim-out-<clipId>，每个手柄宽 48 dp、高为整行（≥48 dp）。片段宽度不足 144 dp 时隐藏片段内手柄，改用精确区的独立修剪控件。
- 精确区提供起点 nested-inner-start-input、入点 nested-inner-in-input、出点 nested-inner-out-input，三个值都按当前子序列时间输入秒数，各自有后缀为 -apply 的应用按钮。解析使用 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:142：非负十进制，最多 6 位小数。每个字段记录初始文本；用户直接应用未修改的字段时视为空操作，避免把四舍五入后的显示值写回。显示使用 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:157。
- 拖动中显示预览块 nested-inner-drag-preview、起止时间和吸附线 nested-inner-snap-guide。无效预览同时显示图标和本地化文字，不只依赖颜色。

### 5.3 分割

1. 用 nestedEditorLocalTimeForRoot 把 session.playheadUs 转为当前内层时间 t。播放头不在父级可见窗口内时拒绝，提示「请将播放头移到当前复合片段内」。
2. 有选中片段时只分割该片段。没有选中片段时，按画布顺序选择包含 t 的第一个未锁定非音频轨片段，找不到再找音频轨；仍找不到则提示「播放头处没有可分割的片段」。
3. 设片段为 [s, e)，源起点为 u。必须 s < t < e，且 t − s 和 e − t 都不小于一帧。一帧长度为根 sequenceFrameRateQ 的帧时长，见 packages/studio_editor_ui/lib/professional_nle_adapter.dart:3254。不满足时提示「分割位置必须位于片段内部，且两侧至少保留一帧」。
4. 左段保留原 ID。右段 ID 为 nested-split-<n>，n 取 _allocation++，递增直到整个文档 JSON（包括保留数据）中没有任何对象的 id 字段等于该值。两段分别用同一个 _makeVersionAllocator(beforeDoc) 分配版本。
5. 左段 timelineRange = [s, t−s]，sourceRange = [u, t−s]；右段 timelineRange = [t, e−t]，sourceRange = [u+(t−s), e−t]。静帧图片采用同样计算，与根 SplitClip 一致。
6. 右段深拷贝名称、启用状态和来源。用户名称不加后缀、不翻译。提交后选中左段，播放头不动。
7. 内层 DesktopShortcutId.split 调用同一方法。splitAll 仍只提示返回主时间线。现有文本输入焦点判断保持不变。

### 5.4 同轨移动与吸附

1. 拖动开始时记录片段 ID、路径、整个 beforeDoc 对象和原始位置。使用被动 Listener 记录按下位置，在 onHorizontalDragStart 和 onHorizontalDragUpdate 中读取 globalPosition，以当前位置减去按下位置得到总位移。位移 / 时间轴宽度 × 子序列时长 = 时间变化。
2. 吸附候选包括：当前子序列 0 和结束位置；当前子序列其他片段（含其他轨道）的起点和终点；父级可见窗口两端；当前内层播放头；d['markers'] 中 sequenceId 等于当前子序列的 absolute 标记时间。排除正在拖动的片段自身。
3. 移动时同时比较片段起点和终点；修剪时只比较被拖动的边。桌面阈值 8 dp，触控阈值 12 dp。选择像素距离最小的候选；距离相同时优先播放头，其次选择较早的候选时间，再次选择片段起点。吸附后使用候选点的精确 Q。
4. 未吸附时，把移动片段的起点或修剪边换算到根时间（超出父级可见窗口时也使用同一线性换算），按根帧率以 Rounding.tiesToEven 对齐到最近帧，再换回内层时间。关闭吸附或按住 Alt/Option 时只做帧对齐。
5. 精确输入不做吸附，按输入值提交。逐帧微移将片段移动一个根帧长度，保留原有偏移。
6. 移动只改变 timelineRange.start，时长、sourceRange 和效果关键帧不变。允许跨过另一片段移动到足够大的空隙。垂直拖动不会换轨；换轨属于 ②-c2-c。
7. 松手时若文档对象、路径或目标片段已变化，丢弃预览并提示「内容已变化，请重新操作」。结果与原数据相同则为空操作，不增加历史。
8. Esc、指针取消、第二根手指、切换层级、撤销、切换草稿或销毁视图都会取消预览；取消后的松手不提交。
9. Esc 顺序：有拖动预览先取消拖动；否则有未提交的精确输入则还原输入；否则沿用 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:660，取消重命名或返回上一层。

### 5.5 左右修剪

- 左修剪到 a：timelineRange 变为 [a, e−a]，sourceRange 变为 [u+(a−s), e−a]，右端固定。
- 右修剪到 b：timelineRange 变为 [s, b−s]，sourceRange 变为 [u, b−s]，左端固定。
- 普通修剪不推动其他片段，剪短后留下空隙。

### 5.6 保持容器总时长的边界约束与失败关闭

本切片所有层的 lengthPolicy 都为 null。缩短、移动或分割后，目标轨道用空隙补足到原子序列时长。因此当前子序列、各层复合容器和根序列的总时长都不变，外层后续片段不会移动。

| 条件 | 处理与内联提示 |
|---|---|
| 新起点 < 0，或新终点 > 当前子序列时长 | 拒绝：「超出当前复合片段的时长范围。请缩短片段或调整位置。」不自动延长容器 |
| 与同轨其他片段重叠 | 拒绝：「与同一轨道上的片段重叠，未做修改。」首尾相接不算重叠 |
| 源起点 < 0 | 拒绝：「已到达素材起点，无法继续扩展。」 |
| 视频或音频源终点超过对应 stream 的 duration；内层复合片段源终点超过所引用子序列的 duration | 拒绝：「已到达素材或子片段的终点，无法继续扩展。」依据 packages/studio_document/lib/project_semantics.dart:218 |
| 修剪后时长小于一帧 | 拒绝：「片段至少需要保留一帧。」 |
| 轨道锁定、字段锁、只读、活动事务、路径过期、转场冲突 | 沿用现有错误；提示放在错误区，文档不变 |

静帧图片没有源时长上限，只受源起点 ≥0、当前子序列范围和相邻片段限制。失败时不自动吸附到合法边界，不夹紧到边界，不发布部分结果。所有提示都在界面内显示，下一次成功操作或用户切换选区时清除。

### 5.7 支持范围

| 片段类型 | 移动 | 分割、修剪 |
|---|---|---|
| 普通视频、音频、静帧图片，线性 1 倍速 | 支持 | 支持 |
| 指向当前版本的内层复合片段 | 支持 | 支持 |
| 指向历史版本的内层复合片段 | 支持，保持原引用 | 拒绝，提示引用历史版本 |
| 静态效果；opacity、gain、transform2d 关键帧 | 支持 | 支持，按 §6.1 同步 |
| 其他类型关键帧，包括 motionMask | 支持 | 拒绝：「此片段的动画暂不支持在内层分割或修剪。」留到 ②-c2-b2 |
| 变速、速度曲线、倒放、定格 | 支持移动整个片段，保持源映射 | 拒绝，留到 ②-c2-g |
| linkGroupId 非空，或出现在 linkGroups[].members[].clipId | 拒绝 | 拒绝，留到 ②-c2-e |
| captions 或 markers 的 anchor.clipId 指向该片段 | 拒绝 | 拒绝，留到 ②-c2-b2；字幕和标记保持不变 |
| data['clips'][id] 为非空 Map 的专业数据或调节层 | 支持，保留原 ID | 拒绝，留到 ②-c2-b2 |
| 字幕轨道上的片段 | 拒绝 | 拒绝 |

变速判断使用 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:266；分割和修剪还要求 timeMap.kind == 'linear' 且 timeMap.rate == 1。链接结构见 packages/studio_document/lib/nest_edit.dart:89，锚点见 packages/studio_document/lib/project_semantics.dart:509。

字段锁：移动检查目标的 timelineRange；分割和修剪检查 timelineRange、sourceRange、timeMap。分割本身会复制效果，因此只要目标有效果，分割就检查 effects 和 effectIds；修剪改变关键帧时同样检查。涉及带关键帧的 gain 效果时检查 gain。路径上每个复合容器的 source 或 source.version 被锁定时也拒绝，因为写回会更新该引用。检查函数为 packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:705。

## 6. 数据写入与撤销语义

### 6.1 文档层效果同步

在 packages/studio_document/lib/nest_edit.dart 的 CommitNestedWriteback 之前新增以下类型。该文件是 edit_algebra.dart 的 part，edit_algebra.dart 已由 packages/studio_document/lib/studio_document.dart 第 97 行导出。

```dart
enum NestedStructuralEditKind { move, split, trimIn, trimOut }

final class NestedStructuralEdit {
  const NestedStructuralEdit({
    required this.clipId,
    required this.kind,
    this.rightClipId,
  });

  final String clipId;
  final NestedStructuralEditKind kind;
  final String? rightClipId;

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'kind': kind.name,
    if (rightClipId != null) 'rightClipId': rightClipId,
  };
}
```

CommitNestedWriteback 增加可选命名参数 this.structuralEdit，字段类型为 NestedStructuralEdit?。为 null 时，toJson() 不增加字段，现有调用、Agent 调用和序列化结果保持不变。

非 null 时，在 packages/studio_document/lib/nest_edit.dart:1048 这段循环结束后执行私有函数 _syncNestedStructuralEffects(d, before, operation, version, newId)：

1. 从 before.toJson() 找到原片段，从新子序列找到编辑后的片段；任一不存在则抛 REF_NOT_FOUND。
2. 校验几何关系：
   - move：时长、sourceRange 不变。
   - trimIn：片段右端和源右端不变，改变量一致。
   - trimOut：片段左端和源起点不变，时长改变量一致。
   - split：rightClipId 非空且在旧文档中不存在；右段与原片段同轨；原片段的时间起点和源起点不变；右段时间起点等于原片段新终点，右段源起点等于原片段新源终点，右段两端等于原片段编辑前的两端；右段初始 effectIds 与原片段相同。
   - 非 split 操作的 rightClipId 必须为 null。任一条件不满足抛 INVALID_RANGE。
3. move 不修改效果。其他操作只处理目标片段的 effectIds，不调用会重写全文档效果的 packages/studio_document/lib/edit_algebra.dart:2011。
4. 对每个效果，要求它存在且 owner.kind == 'clip'、owner.id == 原片段 ID，否则抛 REF_NOT_FOUND。
   - 关键帧非空且类型不是 opacity、gain、transform2d：抛 UNSUPPORTED_EDIT_TECHNIQUE。
   - 原片段：offset = 新 sourceRange.start − 旧 sourceRange.start；duration = 新 timelineRange.duration。关键帧非空时调用对应 crop 函数并更新效果版本；静态效果保持不变。
   - split 右段：深拷贝效果，新效果 ID = newId()，版本 = version(新效果 ID)，owner = {'kind':'clip','id':rightClipId}。关键帧非空时以右段 sourceRange.start − 旧 sourceRange.start 为偏移裁切，再为每个关键帧分配新 ID。按原顺序写入右段 effectIds。
5. 锁定由文档层再次检查：分割有效果的片段，或修剪导致关键帧变化时，目标的 lockedFields 含 *、effects、effectIds 或以 effects.、effectIds. 开头的项则抛 FIELD_LOCKED；gain 关键帧在 lockedFields 含 gain 时同样拒绝。
6. 之后继续现有祖先版本更新和 ProjectDocument.fromJson 校验。函数只修改局部副本 d，抛错时原文档不变。

### 6.2 控制器

在 extension NestedCompoundEditor on ProfessionalWorkbenchController（packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:167）中新增：

```dart
bool splitNestedEditorClipAtPlayhead({String? clipId});
bool moveNestedEditorClip(String clipId, doc.Q newStart);
bool trimNestedEditorClip(
  String clipId, {
  required bool leftEdge,
  required doc.Q to,
});

/// dryRun 为 true 时只校验并返回结果，不发布。
NestedInnerEditResult editNestedEditorStructure(
  NestedInnerEditRequest request, {
  bool dryRun = false,
});
```

同一控制器文件新增：

```dart
final class NestedInnerEditRequest {
  const NestedInnerEditRequest({
    required this.clipId,
    required this.kind,
    required this.time,
  });
  final String clipId;
  final doc.NestedStructuralEditKind kind;
  final doc.Q time;
}

final class NestedInnerEditResult {
  const NestedInnerEditResult({
    required this.ok,
    this.start,
    this.end,
    this.errorCode,
  });
  final bool ok;
  final doc.Q? start;
  final doc.Q? end;
  final String? errorCode;
}
```

三个公开方法都转发到 editNestedEditorStructure。dryRun 不改变状态、不显示错误、不发布，直接返回错误码。提交时空操作返回 ok=true 且不增加历史。

实现步骤：

1. 将 _writeInnerClipField 第 769–850 行的事务、只读、路径和目标校验提取为私有方法 _prepareInnerClipWrite(List<NestedEditorStep> writePath, String clipId, {bool preview = false})。新增私有类 _InnerClipWriteTarget，保存 beforeDoc、raw、refreshedPath、editedSeq、track、clip。校验失败时该方法设置原有错误并返回 null。重命名和启用/停用继续使用它，行为不变。空路径也视为过期路径，返回 null。预览传 preview=true：NestedCompoundEditorState 增加临时字段 previewError，类型为 NestedCompoundEditorTextKey?，以及 bool previewing。预览期间 _setNestedError 只写入 previewError，不修改正式反馈，也不调用 status；预览结束时读取 previewError 并复位这两个字段。
2. 按 §5.6、§5.7 校验，并在 editedSeq 中修改目标片段。只重建目标轨道空隙：检查重叠后，从 0 到子序列时长补齐开头、中间和末尾空隙。与原空隙起止完全相同的空隙保留原记录；新空隙 ID 为 nested-wb-<n>，从 _allocation++ 取得并跳过已存在 ID。若无 source 的条目含有 id、trackId、timelineRange 之外的字段，拒绝并提示「此轨道包含暂不支持编辑的内容」，避免丢失数据。参考 packages/studio_document/lib/nest_edit.dart:899。
3. dryRun 不重建空隙、不分配版本，在第 2 步完成范围和重叠校验后继续检查效果，最后返回计算结果；文档层效果类型和锁的拒绝在预览中另行检查同一组条件，保证预览与提交一致。为此控制器提供 _innerStructuralPreviewError，检查目标效果是否存在、所有者、关键帧类型和效果锁，使用与 §6.1 相同的条件。
4. 提交时调用 doc.applyEdit，传入 CommitNestedWriteback，entryPath 为当前路径，layerPolicies 每层为 doc.NestLayerPolicy(nestClipId: step.nestClipId, lengthPolicy: null)，structuralEdit 为本次操作。
5. 发布前新增 _structuralResultIsBounded 比较前后文档：序列集合和所有序列时长相同；目标片段只按请求变化；仅 split 可新增一个右段；其他所有有 source 的片段，其 timelineRange、sourceRange 不变。路径容器只允许 source.version 和 version 更新。其他共享实例保持原固定版本。不满足则设置 errDurationSideEffect，不发布。
6. 只调用一次 _publish(afterDoc, '已更新复合片段内容', operation: 'CommitNestedWriteback')，见 packages/studio_editor_ui/lib/professional_nle_adapter.dart:1058。该发布沿用现有预览刷新和后台任务依赖重算，不新增后台任务种类。
7. 若 session.undoDepth 增加，调用一次 session.attachNestedEditContextToLastUndo，见 packages/studio_editor_ui/lib/workbench_session.dart:1274。NestedEditorEditContext 的 pathClipIds 为当前路径，targetClipId 为原片段 ID，operationKind 为 split、move、trimIn 或 trimOut。随后刷新路径版本，清除反馈，留在当前层。
8. StudioException 的映射与第 890–910 行一致；COLLISION 映射为重叠错误，SOURCE_OUT_OF_RANGE 映射为素材边界错误，UNSUPPORTED_EDIT_TECHNIQUE 映射为动画不支持错误。

撤销语义：一次拖动从按下到松手，或一次分割、一次精确输入、一次逐帧微移，只产生外层工程统一历史中的一条记录。子序列、片段、空隙、效果和祖先版本一起恢复。撤销后若发生新编辑，清空重做。重做恢复已保存的结果，不重新生成 ID。从主时间线撤销内层编辑时，沿用 onNestedEditorHistoryRestored 自动回到对应层级。进入、返回、选择、缩放、定位播放头、切换吸附、预览和取消都不写入历史。

### 6.3 状态与错误显示

NestedCompoundEditorState（packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:103）新增以下字段。错误用字符串保存，避免修改 professional_nle_adapter.dart 的导入列表：

```dart
String? innerTimelineErrorCode;
bool Function()? cancelActiveInnerTimelineEdit;
```

设置新错误时清除旧 errorKey 和 noticeKey；调用现有 _setNestedError（packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:431）、seekNestedEditor 设置反馈、clearNestedEditorFeedback、selectNestedEditorClip 和 NestedCompoundEditorState.clear 时，清除 innerTimelineErrorCode。清除反馈时保留取消回调。新画布只在 innerTimelineErrorCode 非空时显示 nested-inner-error。共享校验产生的旧错误仍显示在原 nested-editor-error。

历史恢复（onNestedEditorHistoryRestored）、导航返回（returnNestedEditorTo，packages/studio_editor_ui/lib/nested_compound_editor_controller.dart:557）和 clearNestedEditorOnDraftChange 在改变路径前调用 cancelActiveInnerTimelineEdit，丢弃草稿。视图销毁时仅在回调属于自己时移除回调。

## 7. 多语言、RTL 与动态皮肤

- nested_inner_timeline_i18n.dart 定义 enum NestedInnerTimelineTextKey 和 final class NestedInnerTimelineI18n，提供 static String tr(BuildContext context, NestedInnerTimelineTextKey key, [Map<String,String> args = const {}])。直接读取 WorkbenchLocaleScope.maybeOf(context)，见 packages/studio_editor_ui/lib/workbench_locale.dart:226。另提供 static NestedInnerTimelineTextKey? errorKeyForCode(String code)。
- 文案键固定为：title、split、snap、zoomIn、zoomOut、nudgePrev、nudgeNext、start、inPoint、outPoint、apply、moveHandle、leftHandle、rightHandle、shortClips、hiddenByParent、locked、disabled、errPlayhead、errNoClip、errSplit、errContainerBounds、errOverlap、errSourceStart、errSourceEnd、errMinDuration、errInvalidInput、errStale、errHistorical、errAnimation、errSpeed、errLinked、errAnchored、errProfessional、errCaption、errTrackItem。每个键写出五种语言。这些文案只用于界面控件和提示，不改写用户名称。
- 工具条、轨道名称和提示使用 NestedCompoundEditorI18n.chromeDirectionOf(context)，阿拉伯语从右向左。
- 时间轴、标尺、播放头、时间输入和时间数值使用常驻纯技术 LTR 守卫：外层始终为 Directionality(textDirection: TextDirection.ltr)，内层再用现有 WorkbenchLtrMedia，见 packages/studio_editor_ui/lib/workbench_locale.dart:260。不随语言切换方向。阿拉伯语下向右拖动仍表示时间增加。用户说明文字不放入该守卫。
- 片段名、轨道自定义名称原样显示，不做子串替换或翻译。
- 颜色通过 EditingBayPalette.of(context) 获取，见 packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart:628：画布 canvasColor、面板 surfaceColor、片段块 surfaceRaisedColor、分隔 hairlineColor、选中边框和播放头 accentColor、正文 textPrimaryColor、次要文字 textSecondaryColor、停用 disabledColor、错误 Color(palette.statusError)、警告 Color(palette.statusWarn)、焦点 Color(palette.focusRing)。选中块使用 surfaceRaisedColor 加 2 dp accent 边框，文字仍用 textPrimaryColor。父级不可见区域用 canvasColor.withValues(alpha: 0.45)。
- 四种皮肤 darkPro、lightStudio、highContrastDark、highContrastLight 与四种强调色 iceBlue、emerald、amber、coral 均适用。切换语言或皮肤保留层级、选区和未提交输入；文档未变时拖动预览继续保留。

## 8. 实施步骤

### Task 1：纯 RED 界面测试

**Files:** 新增文件 8。
**Consumes:** 基线已有的 DesktopWorkbenchShell、enterNestedEditor、seekNestedEditor。
**Produces:** T1–T14。

- [ ] 确认 4/4 审核通过，fetch 并核对 HANDOFF.md，在最新功能分支上建立独立工作区。
- [ ] 从 packages/studio_editor_ui/test/group_b_pec_nested_editing_ui_20270101_test.dart 复制辅助函数到新测试：_versionAllocator（第 20 行）、_findFirstNestInSequence、_findClip、_buildThreeLayerChain（第 93 行）、_buildOffsetFixture（第 138 行）、_wrapShell（第 270 行）、_doubleTapCenter（第 321 行）、_tapVisible（第 331 行）、_enterVisible（第 339 行），会话和平台初始化方式复制该测试 T1（第 347 行起的 main）。不导入旧测试文件。新测试只导入基线已存在的库，通过 Key 查找新界面。
- [ ] 建立夹具 F1：基于 _buildOffsetFixture，根复合 A 位于 10–16 秒；A 内复合 B 位于 3–7 秒，源起点 1 秒；B 内最内层 seqB 时长 8 秒；所有序列帧率设为 30/1。把该层原片段 clip-v1 设为时间 1–3 秒、源起点 2 秒，名称为「片头 🎬 字幕」。深拷贝一份 clip-v2，时间为 5–7 秒、源起点 0，清空效果，名称为「第二个镜头」。两段之间及首尾补空隙。增加一条空视频轨和一条含音频片段的音频轨；音频片段从现有根音频轨复制，分配新 ID、清空效果和链接，并设为目标轨道 ID。所有音视频流时长设为 60 秒。经 doc.ProjectDocument.fromJson 校验后绑定。可见父级窗口为 B 内 1–5 秒：根 A 覆盖 A 内 2–8 秒，与 B 的 3–7 秒相交，换算为 B 内 1–5 秒。
- [ ] 建立夹具 F2：使用 _buildThreeLayerChain，验证根 → A → B → C 的第三层编辑。
- [ ] 编写 §9 全部界面测试，并让每个测试在进入内层后先断言 nested-inner-timeline 存在，保证基线运行期失败而不是编译失败。
- [ ] 运行：

```bash
cd /workspace/studio-jiujiu-pec-nested-editing-ui-c2b-20270101/packages/studio_editor_ui
timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart
```

预期退出码 1，失败原因是找不到新界面或行为断言不成立。编译错误、夹具错误或加载失败不算有效 RED。把实际结果写入本文档修改记录。

### Task 2：文档层

**Files:** 修改文件 2，新增文件 9。
**Produces:** NestedStructuralEdit、NestedStructuralEditKind、CommitNestedWriteback.structuralEdit。

- [ ] 在修改文档层之前，新增文件 9，复制 packages/studio_document/test/nle/compound/nested_writeback_test.dart 第 1–119 行中所需的辅助函数和夹具（clipOf、sequenceOf、nestOn、edit、packedDepth1 及其依赖）。先写 D0：给包内片段添加一个静态效果，构造左右两段，右段 effectIds 为空，用旧 CommitNestedWriteback 写回，断言右段会获得独立效果。运行 timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart，预期运行期断言失败。
- [ ] 按 §6.1 实现文档命令。校验分割前后关系时，从 before.toJson() 读取提交前数据。
- [ ] 用 D1–D4 替换 D0，保留 D0 的运行记录。运行同一命令，预期全部通过。

### Task 3：控制器

**Files:** 修改文件 3。
**Consumes:** Task 2。
**Produces:** §6.2 的三个编辑方法、editNestedEditorStructure 和 §6.3 状态。

- [ ] 提取公共校验后，运行既有 test/group_b_pec_nested_editing_ui_20270101_test.dart，预期原有用例全部通过。
- [ ] 按 §5、§6.2 实现分割、移动、修剪和预览。核心数据变换如下，clip 为目标片段，s、e 为其起止时间，u 为源起点，t 为分割时间：

```dart
void setRange(Map item, String key, doc.Q start, doc.Q duration) {
  item[key] = {'start': start.toJson(), 'duration': duration.toJson()};
}

// 分割，已通过全部边界检查
final right = _deepCopyJsonMap(clip);
right['id'] = rightId;
setRange(clip, 'timelineRange', s, t - s);
setRange(clip, 'sourceRange', u, t - s);
setRange(right, 'timelineRange', t, e - t);
setRange(right, 'sourceRange', u + (t - s), e - t);
```

- [ ] 实现 Esc 优先级和历史恢复、返回、切换草稿时的取消逻辑。

### Task 4：界面、翻译与快捷键

**Files:** 修改文件 4、7，新增文件 5、6。
**Consumes:** Task 3、nestedEditorCurrentClipRows()。
**Produces:** NestedInnerTimeline。

- [ ] 新增翻译目录，写入全部键的五种语言。
- [ ] 新增视图，构造函数为：

```dart
class NestedInnerTimeline extends StatefulWidget {
  const NestedInnerTimeline({
    super.key,
    required this.session,
    required this.touch,
  });

  final DesktopWorkbenchSession session;
  final bool touch;
}
```

该视图自行从 session.professional 读取当前文档、行和窗口，不要求父视图传入额外状态。

- [ ] 在 nested_compound_editor_view.dart 导入 nested_inner_timeline_view.dart，并在第 716 行 if (rows.isEmpty) 之前插入：

```dart
NestedInnerTimeline(
  key: const ValueKey('nested-inner-timeline-host'),
  session: _session,
  touch: widget.profile.kind == StudioPlatformUxKind.mobileCompact,
),
const SizedBox(height: 8),
```

- [ ] 删除 workbench_session.dart 第 5090 行与其他编辑快捷键合并的 case DesktopShortcutId.split:，另加独立分支：

```dart
        case DesktopShortcutId.split:
          professional.splitNestedEditorClipAtPlayhead();
          return;
```

- [ ] 重跑 Task 1 的测试，预期 T1–T14 全部通过。执行 §10 验证，记录结果，提交代码送 4/4 审查。

## 9. TDD 纯 RED → GREEN 验收

F1 中 clip-v1 为 [1,3)，源起点 2 秒；clip-v2 为 [5,7)。除特别说明外，先进入 B 内层。

| 用例 | 真实交互 | 基线 RED | GREEN 通过条件 |
|---|---|---|---|
| T1 多轨画布 | Linux 1440×1000，从主工作台双击进入 B；点击缩放 2×、4×，再缩小到 1× | 找不到 nested-inner-timeline | 视频轨、空视频轨、音频轨顺序正确；clip-v1 左坐标为时间轴宽度的 1/8，宽度为 2/8；父级不可见区域有标记；缩放不改文档和历史 |
| T2 点选与双击 | 单击 clip-v1；返回 A，双击内层复合 B；F2 中逐层进入 C 并点选叶子 | 找不到新片段块 | 单击立即选中且列表同步；双击 B 进入；普通片段双击不进入；导航和选择不增加历史 |
| T3 分割 | F1 根游标设为 12.5 秒（B 内 2.5 秒），选中 clip-v1 点分割；撤销后发送内层 split 快捷键；另测边界位置 | 找不到分割按钮或快捷键仍提示返回 | 两段为 [1,2.5)、[2.5,3)，源区间为 [2,3.5)、[3.5,4)；左段原 ID，右段新 ID；两段名称均为「片头 🎬 字幕」；每次 undoDepth +1；边界分割失败；根片段数量不变 |
| T4 拖动与播放头吸附 | 将播放头设在 B 内 4 秒；横向拖动 clip-v1，使右端接近 4 秒；关闭吸附后再次拖动 | 找不到新片段块 | 拖动中出现预览和吸附线，文档未变；松手后片段为 [2,4)，源起点仍为 2；关闭吸附后落在最近帧；每次只增加一条历史 |
| T5 边缘吸附 | 先把 clip-v1 右修剪到 2 秒；拖动其右端接近 clip-v2 起点 5 秒；再按住 Alt 拖动 | 找不到新片段块 | 吸附到精确 5 秒；首尾相接允许；按住 Alt 不显示吸附线；跨到另一空隙成功 |
| T6 左右修剪 | 拖 clip-v1 左柄到 1.5 秒，再拖左柄到 0.5 秒；用右端输入框设为 4 秒 | 找不到新修剪控件 | 第一次左修剪后 [1.5,3)，源起点 2.5；第二次后 [0.5,3)，源起点 1.5；右修剪后 [0.5,4)，源起点不变；容器时长不变 |
| T7 边界与失败关闭 | 分别将片段拖到 clip-v2、拖出 0 或 8 秒；将源起点设为 0 后向外拉左柄；输入非法秒数 | 找不到新画布 | 每种情况显示对应内联提示；工程 JSON 和 undoDepth 不变；没有 Dialog 或底部弹窗 |
| T8 取消与过期 | 拖动中按 Esc；另一次拖动发送指针取消；再一次拖动中通过外部操作改变文档后松手 | 找不到新画布 | 预览消失且不提交；第一次 Esc 不退出当前层，再次 Esc 返回上一层；过期拖动提示内容已变化 |
| T9 单条撤销与重做 | F2 在 C 分割；返回 B 移动内层复合片段；返回主时间线；连续撤销、重做；撤销后做新编辑 | 找不到新画布 | 每次编辑对应一条外层历史；自动回到对应层级；片段、空隙、效果和祖先版本一起恢复；重做恢复相同 ID；新编辑清空重做 |
| T10 锁定与关联 | 分别构造锁定轨、字段锁、链接片段、字幕锚点、标记锚点、蒙版关键帧、变速片段和转场 | 找不到新画布 | §5.7 规定拒绝的操作均显示内联提示；字幕、标记和工程数据不变；蒙版片段仍可移动 |
| T11 效果 | 给 clip-v1 添加静态效果和 opacity 关键帧，执行分割、左修剪；撤销 | 找不到新画布 | 右段效果和关键帧 ID 独立；分割点两侧插值连续；撤销恢复原效果 |
| T12 iOS 与 Android | iOS 390×844；Android 390×844 和 844×390；分别点选、分割、拖动独立移动控件、输入精确修剪值；纵向滑动 | 找不到新画布 | 两个平台各自完成三种编辑；纵向滑动不修改片段；所有新增按钮 ≥48×48 dp；无溢出 |
| T13 五语种与 RTL | 无 WorkbenchLocaleScope 进入；再依次切换 zhHans、en、ja、es、ar | 找不到新画布 | 默认简体中文；五种语言显示对应文案；阿拉伯语工具条 RTL，时间轴、时间和输入始终 LTR，向右拖动时间增加；用户名称不变；目录五表键和占位符一致 |
| T14 皮肤与兼容 | 输入未提交的精确值，切换 4 皮肤和 4 强调色；返回主时间线拖动根片段 | 找不到新画布 | 新画布颜色等于当前 EditingBayPalette；层级、选区和输入保留；根拖动不变。静态扫描新增文件，确认无旧 Material 导入、弹窗、硬编码颜色、runtimeType.toString() 和用户可见的内部术语 |

| 文档用例 | 操作 | 通过条件 |
|---|---|---|
| D0（仅 RED） | 用旧命令分割带效果片段 | 因右段未获得独立效果而断言失败 |
| D1 | split，原片段含静态效果、opacity、gain、transform2d 关键帧 | 左右两段效果独立，关键帧在切口连续；其他片段和轨道拥有的效果不变 |
| D2 | 不传 structuralEdit | toJson() 不含 structuralEdit；原有写回结果不变 |
| D3 | 带 motionMask 关键帧的分割；不一致的右段；锁定效果 | 分别抛出 UNSUPPORTED_EDIT_TECHNIQUE、INVALID_RANGE、FIELD_LOCKED；原文档不变 |
| D4 | move、trimIn、trimOut；另有共享同一子序列的复合实例 | move 不改效果；左右修剪按 §6.1 更新关键帧；共享的另一实例保持原固定版本 |

## 10. 静态分析与串行回归

```bash
cd /workspace/studio-jiujiu-pec-nested-editing-ui-c2b-20270101/packages/studio_editor_ui
timeout 120 flutter analyze --no-pub \
  lib/nested_compound_editor_controller.dart \
  lib/nested_compound_editor_view.dart \
  lib/nested_inner_timeline_view.dart \
  lib/nested_inner_timeline_i18n.dart \
  lib/workbench_session.dart \
  test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart

for f in \
  test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart \
  test/group_b_pec_nested_editing_ui_20270101_test.dart \
  test/workbench/pro_timeline/pro_timeline_test.dart \
  test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart \
  test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart \
  test/agent_nest_routing_ag13_20261225_test.dart; do
  timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s "$f" || break
done

cd /workspace/studio-jiujiu-pec-nested-editing-ui-c2b-20270101/packages/studio_document
timeout 120 dart analyze lib/nest_edit.dart test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart
timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart
timeout 120 dart test --concurrency=1 --timeout=30s test/nle/compound/nested_writeback_test.dart

cd /workspace/studio-jiujiu-pec-nested-editing-ui-c2b-20270101/packages/studio_store
timeout 120 dart test --concurrency=1 --timeout=30s test/nested_writeback_persist_undo_test.dart
```

静态分析预期无问题，以上回归预期全部通过。若实际实施工作区不同，替换命令中的工作区路径。上位规划基线曾记录 u9_playhead_preservation_lp10_lp11_20261225_test.dart T5、i18n_main_workbench_wiring_20261231_test.dart T6、group_a_step1_undo_panel_20261228_test.dart T8、group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart T4 等既有失败；如补充运行这些文件，须单独记录并与基线比对，不得计为通过。代码完成后仍须其他助手 4/4 审查，才能合入 feat/studio-foundation-20261125。

## 11. 总清单完整保留

以下三份总清单和 PEC 队列同时保留，任何一份都不能替代另一份。

### 11.1 组 A（五项）

1. Undo/Redo（含面板会话与剪映交互对齐；本切片接入跨层撤销）。
2. Agent 时间线路由。
3. 跨端工程互通与归档。
4. 后台任务中心。
5. 全量测试。

### 11.2 组 B（四项）

1. 时间线预览与导出一致（PEC），含 PEC 遮罩对齐。
2. 美术设计与商业化 UI 工作台。
3. 音频 / 字幕 / 跨端三条专项线收口。
4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实可视化交互用例。先完成跨平台用例设计目录，再按同一目录多平台落地执行。Web 降低优先级，不删除、不标为通过。

### 11.3 2026-12-31 商业化新增两项

1. 全站多语言接入：将 studio_i18n_a11y 5 语种与 RTL 逐步接入主工作台及各面板，替代硬编码文案。
2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

### 11.4 PEC 队列

| 项 | 状态与内容 |
|---|---|
| ① | 已合入 |
| ②-a | 已合入：多叶子复合片段调色与离屏组透明度 |
| ②-b | 已合入：复合片段内部上轨调节层 |
| ②-c1 | 已合入：递归复合片段调色 |
| ②-c2-a | 已合入：多层复合片段进入/返回、时间游标、重命名、启用/停用 |
| **②-c2-b** | **②-c2-b1 本地实现完成（R2），待 4/4 代码审查**；②-c2-b1 为首刀，②-c2-b2 删除与复制、②-c2-b3 内层新建与分解复合片段、②-c2-b4 接入完整 ProTimelineEditor、②-c2-b5 时长变化策略均待处理 |
| ②-c2-c | 待处理：内层新增/删除轨道、跨轨移动、从素材库添加素材、轨道锁定 |
| ②-c2-d | 待处理：内层调色、动画、蒙版检查器，独立旁通调节层，内层单独预览 |
| ②-c2-e | 待处理：共享复合实例、独立副本、链接音视频同步编辑、历史快照升级 |
| ②-c2-f | 待处理：Agent 时间线路由和旧 Phase 6 面板迁移，撤销历史面板跨层跳转 |
| ②-c2-g | 待处理：变速、倒放、定格及转场嵌套路径的 UI 时间换算 |
| ②-c3-a | 已合入：递归复合容器 transform2d |
| ②-c3-b | 送审中：规划 c36e0510，嵌套 motionMask 与调节层自身 transform2d，分 ②-c3-b1/b2/b3；未齐 4/4 不编码 |
| ②-c3-c | 待处理：嵌套内部线性叠化 dissolve |
| ②-c3-d | 待处理：其余嵌套转场、根序列参与转场的复合片段、复合片段上方根调节层转场 |
| ②-c3-e | 待处理：历史 snapshot pin |
| ②-c3-f | 待处理：组合错切及变换路径统一核对 |
| ②-c3-g | 待处理：嵌套 0 号底轨调节层、I-007 嵌套变速 |
| ③-a | 已合入：原生 sm_export 解码器复用与 rasterEffectsFrames |
| ③-b | 已合入：Web 转场窗口逐帧 rasterEffectsFrames |
| ④ | 待处理：真机 / 真实产物验证 |
| ⑤ | 暂停：全量测试，等待其他功能和 UI 完成后继续 |

## 12. 诚实口径声明

R1 提交只新增规划文档，没有生产代码，当时没有运行本切片的实现测试；R2 的实现与实测见 §14。后续验证限于云端 Linux 静态分析和串行 Flutter/Dart 测试。不宣称物理真机、付费接口、商店发行或六端全量测试通过，不宣称 PEC 整体完成或 I-023 关闭。本切片完成后也只代表 ②-c2-b1 完成，不代表 ②-c2-b 全部完成。

## 13. R1 修改记录

| 版本 | 日期 | 基线 | 修改内容 |
|---|---|---|---|
| R1 | 2027-01-01 | 442363f1 | 新建纯规划；对照已合入的 ②-c2-a 区分已完成与缺口；将 ②-c2-b 拆为 ②-c2-b1 至 ②-c2-b5；确定首刀 9 个文件、交互规则、固定容器时长的失败关闭规则、效果同步、撤销语义和 TDD 验收；保留全部总清单和 PEC 队列。待 4/4 审核。 |

## 14. R2：②-c2-b1 实现与实测记录

日期：2027-01-01（Asia/Shanghai，UTC+8）。依据已通过 4/4 审核的 R1 规划 `d96bbe1d` 实现，基线 `442363f1`。提交范围为 §3 的 9 个文件。实现待其他助手进行 4/4 代码审查，审查通过前不合入 `feat/studio-foundation-20261125`。提交前核对远端 `e6b738f4` 的 `docs/plans/HANDOFF.md`，远端提交未改动本切片文件，其他在途切片与本切片无文件重叠。

### 14.1 纯 RED

- 文档 D0：`+0 -1`，旧命令分割带效果片段后，右段未获得独立效果，断言失败。
- 界面 T1–T14：`+0 -14`。

### 14.2 实现与修正

1. `packages/studio_document/lib/nest_edit.dart`：新增 `NestedStructuralEditKind`、`NestedStructuralEdit` 和 `CommitNestedWriteback.structuralEdit` 可选参数，同步分割、移动和左右修剪时的效果与关键帧；不传该参数时保持原有写回行为。
2. `packages/studio_editor_ui/lib/nested_compound_editor_controller.dart`：提取公共写入准备逻辑，实现内层分割、同轨移动、左右修剪、拖动预览、取消、过期检测和内联错误。专业数据从控制器 `data['clips']` 读取；轨道锁定使用锁定轨道 ID 集合判断。带锚点片段因现有标记写入限制而准备失败时，仍拒绝编辑并显示对应的锚定提示。
3. `packages/studio_editor_ui/lib/nested_inner_timeline_view.dart` 与 `nested_inner_timeline_i18n.dart`：新增多轨画布、缩放、工具条、精确编辑及五种语言。`_pro` 的返回类型修正为 `ProfessionalWorkbenchController`，并导入其定义所在文件。拖动开始时立即更新预览；拖动过期判断改用 `canonicalJson`，避免因每次读取重建文档对象而误判。
4. `packages/studio_editor_ui/lib/nested_compound_editor_view.dart`：挂载内层画布。可用高度小于 180 dp 时，整个内层编辑器可纵向滚动。手机横屏且屏幕高度小于 500 dp 时，去掉根入口栏的上下内边距，消除 844×390 下底部 2.4 dp 的溢出；按钮仍为至少 48×48 dp。
5. `packages/studio_editor_ui/lib/workbench_session.dart`：分割快捷键接入 `professional.splitNestedEditorClipAtPlayhead()`。
6. 旧列表双击回归：②-c2-a 的 T1 曾为 12/13。诊断确认第一次点击选中 B 后，列表上方展开精确编辑区，B 的纵向位置从 862 下移到 1104，第二次点击落空。对 §5.1、§5.2 的布局作如下调整：画布和工具条保留在原列表上方，精确编辑区移到原片段列表下方、原重命名检查器上方。下方精确区通过 `NestedInnerTimelineLink` 与画布共用缩放、吸附、输入、拖动和取消状态；输入框同步改由下方精确区执行，避免在主画布构建期间通知另一个子树。选择片段不再推动原列表，因此单击无延迟，双击可进入下一层。未使用常驻占位，手机上不增加空白区域。
7. 新增测试：修正文档测试夹具和异常类型导入；界面测试移除多余导入，拖动前先滚动到可见控件，T10 使用合法裁剪范围，并在完成初始分割和移动检查后再绑定标记锚点。既有测试未修改，也未修改 `studio_platform_ux.dart`、共享导出文件或 `apps/studio_demo/analysis_options.yaml`。

### 14.3 最终静态分析

| 目录 | 命令与范围 | 结果 |
|---|---|---|
| `packages/studio_editor_ui` | `flutter analyze --no-pub`，§10 列出的全部 6 个文件 | No issues found! |
| `packages/studio_document` | `dart analyze lib/nest_edit.dart test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart` | No issues found! |

### 14.4 最终串行测试

每个测试文件单独启动进程，前一个进程结束后再启动下一个；统一使用 `--concurrency=1 --timeout=30s`，Flutter 测试另加 `--no-pub`。

| 运行目录 | 测试文件 | 通过数 |
|---|---|---|
| `packages/studio_document` | `test/nle/compound/nested_inner_structural_edit_c2b1_20270101_test.dart` | 4/4 |
| `packages/studio_editor_ui` | `test/group_b_pec_nested_inner_timeline_c2b1_20270101_test.dart` | 14/14 |
| `packages/studio_editor_ui` | `test/group_b_pec_nested_editing_ui_20270101_test.dart` | 13/13 |
| `packages/studio_editor_ui` | `test/workbench/pro_timeline/pro_timeline_test.dart` | 17/17 |
| `packages/studio_editor_ui` | `test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart` | 5/5 |
| `packages/studio_editor_ui` | `test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart` | 7/7 |
| `packages/studio_editor_ui` | `test/agent_nest_routing_ag13_20261225_test.dart` | 8/8 |
| 仓库根目录 | `packages/studio_document/test/nle/compound/nested_writeback_test.dart` | 5/5 |
| 仓库根目录 | `packages/studio_store/test/nested_writeback_persist_undo_test.dart` | 1/1 |

最终合计 **74/74 通过**。最后两项读取相对路径 `fixtures/project/local-video.json`，从各自包目录运行会因找不到夹具失败，因此改为从仓库根目录运行；既有测试本身未改。§10 提到的其他既有失败套件本轮未补充运行，不计为通过。

### 14.5 R2 诚实口径

当前仅完成本地云端 Linux 上的 ②-c2-b1 实现和上述自动测试。iOS 与 Android 仅由 Flutter 测试模拟视口验证。不宣称物理真机、付费接口、商店发行或六端全量测试通过，不宣称 PEC 整体完成或 I-023 关闭。§11 的组 A 五项、组 B 四项、2026-12-31 两项商业化事项及完整 PEC 队列继续保留，任何一组都不能替代另一组；②-c2-b2 至 ②-c2-b5 仍待处理。

| 版本 | 日期 | 基线 | 修改内容 |
|---|---|---|---|
| R2 | 2027-01-01 | 442363f1；规划 d96bbe1d | 记录 ②-c2-b1 实现、修复内容、精确编辑区移至原片段列表下方的布局调整、RED 与最终静态分析和串行测试结果；保留全部总清单和 PEC 队列。状态更新为本地实现完成、待 4/4 代码审查。 |
