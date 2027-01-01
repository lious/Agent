# 组 B #1（PEC）切片 ②-c3-b3：无调色复合片段与深度 2 透明单叶快速路径的叶子/容器蒙版 — 纯规划 R1

> **For agentic workers:** 规划经字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后，使用 Superpowers `subagent-driven-development`（推荐）或 `executing-plans` 按任务执行；编码前加载 `using-git-worktrees`、`test-driven-development`，完成前加载 `verification-before-completion`，失败时用 `systematic-debugging`。代码再经 4/4 复测后才合入 `feat/studio-foundation-20261125`。
> **基线**：`6a486f7d058ee796d2eb4e2b86f0a2409a39caa9`（`origin/feat/studio-foundation-20261125`）。已在共享检出 `git fetch origin` 并阅读最新 `docs/plans/HANDOFF.md`。②-c3-b2 已合入 `83acdf48`，台账提交为 `6a486f7d`。
> **认领**：啾啾，独立克隆 `/workspace/studio-jiujiu-pec-c3b3-20270101`，分支 `jiujiu/pec-c3b3-20270101`，`origin push=DISABLED`。本次严格只新增本文档，不改共享检出和 `HANDOFF.md`；合并方下次更新台账时登记本切片。
> **状态**：纯规划，待 4/4 审查。未编码、未运行测试、未推送。

**Goal**：用户给尚未调色的复合片段、或深度 2 透明单叶复合片段中的叶子/容器加上形状蒙版、羽化、反相或运动蒙版后，只显示蒙版覆盖的区域；预览与导出在同一帧逐字节一致。交互对齐剪映：蒙版属于被选中的片段，进入复合片段后给内部叶子或容器加蒙版，返回后外层看到的是已经裁切过的合成结果。

**Architecture**：不新写蒙版公式。当非历史复合路径上存在非恒等 `motionMask`，且当前没有走离屏内合成时，把该路径切换到 ②-c3-b1 已实现的离屏渲染器，并允许这些蒙版 ID 通过既有拒绝检查。没有蒙版的旧路径逐字节保持原行为。

**Tech Stack**：Dart SDK、纯 Dart CPU RGBA8、`dart test` / `flutter test`。不新增依赖、持久化字段或 schema，保持 schema v10。

## Global Constraints

- 遵循 `docs/studio/DEVELOPMENT-PROCESS.md`：规划设计 → 审核优化 → 编码 → 测试。本次规划使用 `brainstorming`、`writing-plans`。实现中发现规划不完善，先补充规划并重新审核。
- 只修改第 5 节严格列出的文件；不改共享 barrel、`packages/studio_document`、`packages/studio_store`、UI 生产代码、`packages/studio_motion_fx`、原生 C++ 或 `apps/studio_web`。
- 新增代码不得引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`Color(0x...)`、`DateTime.now`、`Timer.` 或 `runtimeType.toString()`。
- Dart/Flutter 测试严格串行，每个文件一个进程，`--concurrency=1 --timeout=30s`。
- 不把字幕或标记烧进 MP4 或基础预览帧；不改音频、`SetAudioTrackState`、`syncLock`、默认 limiter 或跨端/RTC 协议。
- 不合入 `main`，不 force-push。提交作者与提交者为 `Grok Bot <grok-bot@example.invalid>`。不提交 `apps/studio_demo/analysis_options.yaml`。

## 1. 既有定义与现状

`S1` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`。行号以基线 `6a486f7d` 为准。

上位定义来自 `docs/plans/2027-01-01-group-b-pec-nested-mask-r1.md`：

- 第 50 行：**②-c3-b3** 将 b1/b2 扩展到无调色复合片段和深度 2 透明单叶快速路径，并同步 UI 产品快照测试。依赖 b2，且须在 ②-c2-a 合入后基于最新分支实施。
- 第 4.4 节：在 `_admitCompoundGradeTrack` 检测非历史路径上的非恒等 `motionMask`，记为 `pathMask`。为真时不提前返回 `null`，令 `useInnerCompositor = true`，并把离屏蒙版准入条件扩到包含 `pathMask`。没有蒙版的旧路径逐字节保持原行为；恒等蒙版不触发路径切换。
- 第 5.3 节原列 4 个文件：`S1`、`group_b_pec_compound_clip_color_grade_20261231_test.dart`、产品快照测试、以及该上位规划文档。本文是 ②-c3-b3 自己的规划，因此文档项改为本文，不回写上位规划。

②-c3-b2 第 9 节继续登记同一范围。②-c2-a 已合入 `7da19ca5`。②-c3-b2 已合入。

### 1.1 已实现或已定，不再列为待做

| 已有能力 | 当前代码 |
|---|---|
| 有调色或内部调节层的递归复合、多叶复合、非透明内部背景上的叶子与容器蒙版 | ②-c3-b1。`admitOffscreenMasks = !hasSnapshotDoc && useInnerCompositor && (pathGrade || hasInnerAdjustment)`（3021） |
| 内部蒙版调节层、根上轨蒙版调节层、调节层自身静态与关键帧 `transform2d`、产品双表去重 | ②-c3-b2 |
| 根序列普通片段运动蒙版、普通片段上方根调节层蒙版 | 既有根路径 |
| 产品预览与导出通过递归片段 ID 透传 `clipMotionMasksByClipId` | `program_compositor_monitor.dart`、`professional_workbench_controller.dart`；本切片不改这些生产文件 |
| 无蒙版的无调色复合片段、深度 2 透明单叶快速路径 | 保持现状。`T6: ungraded and identity compound unchanged` |

### 1.2 确实未实现

| 缺口 | 当前行为 | 位置 |
|---|---|---|
| 无调色复合片段上的叶子或容器蒙版 | 开头若 `!pathGrade && !hasInnerAdjustment && !rootAdjustmentAbove` 直接返回 `null`（2893）。之后即使根上轨调节层使流程继续，`!pathGrade && !hasInnerAdjustment` 仍返回 `null`（3043）。计划为空时，`_refuseNestedSnapshotEffects` 不放行蒙版 | 2893、3043、4064 |
| 深度 2、透明内部背景、单叶的快速路径上的蒙版 | 即使有路径调色，`useInnerCompositor` 仍为 false（2962–2965）。返回的计划 `innerBackgroundRgba8 == null`，`_admittedCompoundMotionMaskIds` 得到空集（2736），随后拒绝蒙版 | 3044–3055；颜色测试 1392–1410 行对 `_singleCompoundDoc()` 的 `nest-1` 与 `leaf-v1` 蒙版仍期望拒绝 |
| 产品快照中的单叶蒙版 | `T3: $layout rejects unsupported mask/motion before sampling` 在 `single`、`bottom`、`upper` 三种布局仍期望 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 产品测试 986–1038 |

深度 2 透明单叶快速路径包括**已调色**的单叶：有路径调色但未进入离屏合成。因此本切片同时覆盖“无调色复合片段”和“已调色但仍走单叶快速路径”的蒙版。无调色的多叶、不透明内部背景、递归复合片段也因没有路径调色而返回 `null`，一并纳入。

## 2. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| A. 在单叶快速路径输出后再套一次蒙版 | 少改准入 | 容器蒙版、多层透明度、容器变换的顺序与离屏路径不同，容易和已通过的 b1 像素不一致 | 不采用 |
| B. 仅当存在非恒等路径蒙版时，切换到既有离屏内合成，并放行这些蒙版 ID | 复用 b1 的蒙版、透明度、容器变换顺序；无蒙版路径不变 | 需要同时改开头返回、离屏开关、蒙版准入和后段返回 `null` | **采用** |
| C. 所有无调色复合片段一律改走离屏 | 分支更少 | 改变无蒙版旧路径像素，违反“没有蒙版的旧路径逐字节保持” | 不采用 |

## 3. 产品入口与交互对齐

剪映中，蒙版加在当前选中的片段上。复合片段可以整体加蒙版，也可以进入复合片段后给内部叶子加蒙版。蒙版只限制该层可见范围，不改变时间线位置。撤销后蒙版消失，重做后恢复。预览与导出看到同一结果。

本切片不新增 UI，不改变进入/返回。产品仍把同一份专业配置写入 `clipMotionMasksByClipId`。产品快照测试只改断言，不改 UI 生产代码。A52 在途修改 `program_compositor_monitor.dart` 的文案，本切片不碰该文件。

## 4. 渲染设计

### 4.1 `pathMask`

在 `_admitCompoundGradeTrack` 中，`hasSnapshotDoc` 为 false 时，检查当前 `nested` 路径上的片段 ID（含根复合片段、中间容器、叶子）是否存在非恒等 `_hasNonIdentityClipMotionMask`。任一为真则 `pathMask = true`。历史 snapshot pin（`sourceDocumentJson != null`）不设置 `pathMask`，继续走现有拒绝，留给 ②-c3-e。

恒等蒙版、`mask: 'none'`、仅 `audio.gainDb` 曲线不使 `pathMask` 为真。

### 4.2 准入改动

1. 2893 行改为：`if (!pathGrade && !hasInnerAdjustment && !rootAdjustmentAbove && !pathMask) return null;`
2. `useInnerCompositor` 增加 `|| pathMask`。
3. `admitOffscreenMasks` 改为：`!hasSnapshotDoc && useInnerCompositor && (pathGrade || hasInnerAdjustment || pathMask)`。
4. 3043 行改为：`if (!pathGrade && !hasInnerAdjustment && !pathMask) return null;`

其余校验不变：转场仍 `NEST_TRANSITION_UNSUPPORTED`；重定时、非 1 倍速、直接挂在叶子或容器上的启用调节层、未支持文档效果继续拒绝。`_buildCompoundInnerSteps` 已在返回 `null` 之前构建步骤，因此无调色路径也能得到带蒙版的内部步骤。

离屏渲染顺序沿用 b1：内部画面自底向上 → 本层调节层 → 容器调色 → 容器蒙版 → 容器变换 → 容器组透明度。叶子蒙版在叶子自身像素上生效。

### 4.3 不变行为

- 没有非恒等路径蒙版时，不改变是否返回 `null`、是否离屏、输出像素。
- 已由 b1/b2 放行的有调色离屏蒙版保持原结果。
- 根上轨调节层在下方复合片段无调色时的既有行为保持；只有复合片段自身路径出现蒙版时才因 `pathMask` 进入离屏。
- 历史 pin 上的蒙版继续失败关闭。

### 4.4 预览、导出与总清单

预览读 `liveDocument()`；导出读冻结的 `fixedProjectJson` 和同一快照。单轨与多轨共用 `_admitCompoundGradeTrack`。渲染无跨帧状态。

- Undo/Redo：撤销或重做蒙版后，下一帧按对应数据渲染。
- Agent 时间线路由：Agent 写入同一蒙版配置后得到相同结果。
- 跨端工程互通与归档：无新字段。
- 后台任务中心：后台导出只读固定快照。不改 C50 已合入的级联文件。

### 4.5 失败关闭

- 新解析在第一次采样前完成。多轨预检失败时所有轨道采样次数为 0。
- 未知形状、非字符串蒙版、非法羽化：`CLIP_MOTION_MASK_INVALID`。损坏运动曲线：`CLIP_MOTION_CURVE_INVALID`。
- 继续拒绝：嵌套转场（②-c3-c/d）、历史 pin（②-c3-e）、嵌套 0 号底轨调节层和嵌套变速（②-c3-g）、直接挂载的启用调节层。
- 缺少 `previewLayerDocumentAt` 且因此进入离屏时，仍为 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。

## 5. 严格文件边界

实现阶段严格 4 个文件：

1. 修改 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：第 4.2 节。
2. 修改 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`：1392–1410 行单叶蒙版改为正向；保留同测试中的重定时拒绝。新增无调色单叶、无调色多叶、容器蒙版用例，覆盖单轨和多轨，断言预览与导出逐字节一致，且蒙版结果不同于关闭蒙版的输出。
3. 修改 `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart`：仅测试。把 `mask` 与 `motion` 从拒绝表拆出，在 `single`、`bottom`、`upper` 三种布局断言预览与导出成功且逐字节一致；非法蒙版加入拒绝表，继续断言 0 采样。不改 UI 生产代码。
4. 本文档：追加 RED/GREEN 实测记录。

本次纯规划只新增第 4 项。

若实现出现清单外回归，先记录原因并补充规划、重新送审，不擅自扩大范围。

### 5.1 并行切片避让

最新台账 08:00 在途：

- PEC ②-c2-b1 代码 R2：`nest_edit.dart`、`nested_compound_editor_controller.dart`、`nested_inner_timeline_i18n.dart`、`nested_inner_timeline_view.dart`、`nested_compound_editor_view.dart`、`workbench_session.dart`。
- M65 R2：`streaming_archive_panel.dart`、`preset_thumbnail_preview_grid.dart`、`caption_source_range_crop_panel.dart`、`workbench_theme_switcher_panel.dart`。
- M66：`art_reachability_surfaces.dart`、`prefab_shell_wiring.dart`、`studio_workbench_inspector.dart`、`inspector_section_accordion.dart`。
- X54：`agent_multistep_composer.dart`、`creation_drafts.dart`、`device_pairing_panel.dart`、`desktop_interaction.dart`。

台账尚未写入 C51、A52，但对应独立工作区已有规划提交：

- C51：`caption_batch_diagnostics_panel.dart`、`caption_timeline_delivery_panel.dart`、`inspector_caption_style_controls.dart`、`pro_timeline_editor.dart`、`caption_timeline_4panels_i18n.dart`。
- A52：`pro_timeline_editor.dart`、`professional_keymaps.dart`、`program_compositor_monitor.dart`、`undo_history_panel.dart`、`workbench_timeline_keymaps_monitor_undo_4panels_i18n.dart`。

上述文件与本切片 4 文件交集为空。`S1` 在 b2 合入后没有其他在途切片占用。编码、合入和推送前再次 fetch 并核对 `HANDOFF.md`。若其他执行者已认领 `S1`，停止并重新协调。

## 6. 纯 RED → GREEN 测试矩阵

### 6.1 夹具

沿用颜色测试的 `_singleCompoundDoc()`（深度 2、透明子序列背景、单叶 `leaf-v1`）和 `asMulti`。无调色用例不传路径调色。多叶用例在子序列增加第二条叶子轨道。容器蒙版挂在 `nest-1`。产品测试沿用 `_flat(layout:)` 与 `compound()`，默认透明内部背景。

### 6.2 矩阵

| 编号 | 类型 | 操作 | 预期 |
|---|---|---|---|
| T1 兼容 | 兼容，RED 可绿 | 无蒙版的无调色复合片段；恒等蒙版 | 与当前输出逐字节一致 |
| T2 已调色单叶快速路径 | 正向，RED | `_singleCompoundDoc()` 上 `nest-1`、`leaf-v1` 分别加圆形蒙版，单轨与多轨 | 由拒绝改为成功；预览等于导出；不同于去掉蒙版的输出 |
| T3 无调色单叶与多叶 | 正向，RED | 不传路径调色；叶子蒙版；多叶时只遮住其中一个叶子 | 成功且预览等于导出；被遮区域外保留下层或背景 |
| T4 容器蒙版 | 正向，RED | 无调色复合片段的 `nest-1` 加矩形蒙版、羽化、反相 | 容器合成结果被蒙版裁切；预览等于导出 |
| T5 产品快照 | 正向，RED | 三种布局的叶子 `mask` 与 `motion` | 预览与两种导出成功且逐字节一致 |
| T6 失败关闭 | 失败关闭 | 非法蒙版；重定时；历史 pin；直接挂载调节层 | 既有错误码，0 采样 |
| T7 撤销重做与冻结导出 | 正向 | 同一帧源依次渲染无蒙版、有蒙版、无蒙版、有蒙版；导出固定有蒙版后改活动文档 | 重复结果一致；冻结导出保持有蒙版结果 |

### 6.3 实施任务

**Task 1：纯 RED**
- 只改第 5 节测试文件，不改 `lib/`。
- 运行颜色测试与产品快照测试。预期退出码 1，零编译错误，正向用例因现有拒绝而运行期失败。

**Task 2：准入切换**
- 只改 `S1` 第 4.2 节四处条件。
- 重跑上述测试，预期正向用例通过。

**Task 3：回归、记录与提交**
- 运行第 6.4 节。
- 把实测写入本文。
- 只提交第 5 节文件。不推送。

### 6.4 静态分析与逐文件串行回归

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
cd /workspace/studio-jiujiu-pec-c3b3-20270101
timeout 120 dart analyze packages/studio_sdk/lib/s1_native_cpu_frame_source.dart \
  packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart

cd packages/studio_sdk
for f in \
  test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart \
  test/group_b_i007_step2_nest_render_sdk_20261230_test.dart \
  test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart
do
  timeout 120 dart test --concurrency=1 --timeout=30s "$f" || break
done

cd ../studio_editor_ui
timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart
timeout 120 flutter analyze test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart
```

预期静态分析 `No issues found!`，SDK 测试退出码 0。产品快照测试在本切片把 mask/motion 改为正向后，若仍只剩既有失败 `T4: recursive compound nest collects inner clips but refuses rendering`，对照基线如实记录。该 T4 夹具带叶子调色且没有蒙版，不属于本切片要改的断言。其他失败视为回归。

## 7. 验收口径

- 通过条件：4/4 规划审查、有效纯 RED、新增与改写测试 GREEN、静态分析无问题、串行回归符合 6.4、改动仅限第 5 节文件、代码 4/4 复测。
- 仅限云端 Linux 编码前 RGBA 静态分析与串行测试。不宣称真机、真实 `libstudio_media.so` 或 `studio_media.wasm` 像素验收、Web 导出、商店发行或六端全量测试通过，不宣称 PEC 整体达成。

## 8. Studio 全局总清单（完整保留，互不替代）

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心（明确记录接入了哪些业务功能；前置叠加效果变化后按依赖顺序重跑下游任务）；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC），包括 ②-c2、②-c3 全部子切片，以及桌面/WASM 像素一致性和平台端口 I-016–I-020；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各 ≥10000 条互不相同、覆盖全量功能的真实可视化交互用例；先完成跨平台用例设计目录，再按平台分别落地和执行。等待其他功能与 UI 工作完成后再继续，避免返工。Web 降低优先级，但不删除、不标为通过。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入：将 `studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 逐步接入主工作台及各面板，替代硬编码文案；
  2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

## 9. 保留的后续 PEC 队列

- **②-c2-b2..b5 / ②-c2-c..g**：嵌套复合片段编辑界面的其余切片；基线时 ②-c2-b1 正在代码复测。
- **②-c3-b4**：Web 导出接入嵌套蒙版与调节层渲染。
- **②-c3-b5**：下方没有复合片段的普通根调节层，也读取自身 `transform2d` 和运动曲线。
- **②-c3-c**：嵌套内部线性叠化 `dissolve`。
- **②-c3-d**：其余嵌套转场、根序列上参与转场的复合片段、复合片段上方根调节层转场。
- **②-c3-e**：历史 snapshot pin 的调色与调节层。
- **②-c3-f**：组合错切（`NEST_TRANSFORM_SHEAR`）及旧路径变换统一核对。
- **②-c3-g**：嵌套 0 号底轨调节层、I-007 嵌套变速。
- **④、⑤**：桌面与 WASM 像素一致性和平台端口 I-016–I-020；功能与 UI 全部收口后的全量测试。

## 10. 修改记录

| 版本 | 日期（Asia/Shanghai，UTC+8） | 内容 |
|---|---|---|
| R1 | 2027-01-01 | 基于 `6a486f7d` 新建纯规划。对照上位 b1 规划第 50 行、4.4、5.3 节和 b2 后续队列，确认 ②-c3-b3 范围；对照当前 `S1` 与测试，区分 b1/b2 已实现的离屏蒙版，以及仍拒绝的无调色路径和深度 2 透明单叶快速路径。文档项改为本文。保留全部总清单。未改代码，未运行测试，待 4/4 审查。 |
| R2 | 2027-01-01 | 规划 4/4 通过后实现。`S1` 按第 4.2 节加入 `pathMask` 并在有非恒等路径蒙版时切换到既有离屏内合成；颜色测试把已调色单叶蒙版改为正向并新增无调色单叶、多叶、容器蒙版、失败关闭与撤销重做用例；产品快照测试把 `mask`/`motion` 拆为三种布局的正向用例，非法蒙版继续 0 采样拒绝。修正测试夹具同色与 T6 匹配器误用，删除临时调试打印。既有产品 T4 断言保持不变并如实记录。记录见第 11 节。未推送。 |

## 11. R2 实现实测记录（2027-01-01，Asia/Shanghai UTC+8）

实现基于规划提交 `3ab07d1b`（基线 `6a486f7d`），严格只改第 5 节 4 个文件。纯 RED → GREEN。

### 11.1 纯 RED（只改两份测试，未改 `lib/`）

- `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`：`+40 -7`，退出码 1，零编译错误。失败用例：改写后的 `T5: retime reverse/freeze on path rejected; graded single-leaf masks render (PEC 2-c3-b3)`，以及新增 `T2: graded depth-2 transparent single-leaf nest-1/leaf-v1 masks preview == export`、`T3: ungraded single-leaf leaf mask renders and preview == export`、`T3: ungraded multi-leaf masks only the upper leaf and keeps lower leaf outside`、`T4: ungraded container mask rectangle / feather / invert crops composite`、`T6: invalid mask, retime, historical pin and direct adjustment stay fail-closed`、`T7: undo/redo sequence repeats and frozen export keeps masked result`。正向用例均因既有 `UNSUPPORTED_EDIT_TECHNIQUE / NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 拒绝而失败；T6 当时因缺少 `previewLayerDocumentAt` 时先被蒙版拒绝（实际 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`，期望 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`）而失败。兼容用例 `T1: ungraded compound without mask and identity masks unchanged` 在 RED 阶段即通过。
- `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart`：`+32 -7`，退出码 1。失败为新增 6 条 `T3: {single,bottom,upper} renders supported {mask,motion} in preview and both exports`（预览阶段即被拒绝），加上既有 `T4: recursive compound nest collects inner clips but refuses rendering`。

### 11.2 GREEN 与回归（实现 `S1` 第 4.2 节后）

- `dart analyze` `s1_native_cpu_frame_source.dart` 与颜色测试：`No issues found!`；`flutter analyze --no-pub` 同样两文件及产品快照测试：`No issues found!`。
- 颜色测试：`+47 -0`，`All tests passed!`。
- 产品快照测试：`+38 -1`。唯一失败是既有 `T4: recursive compound nest collects inner clips but refuses rendering`：该夹具带叶子调色且没有蒙版，递归复合现已能渲染，旧断言仍期望拒绝。按第 6.4 节如实记录，本切片未改该断言。
- 第 6.4 节 SDK 串行回归（每文件一个进程，`--concurrency=1 --timeout=30s`）全部退出码 0：nested_mask `+16`、nested_adjustment_mask `+17`、compound_container_transform `+23`、recursive_compound_clip_grade `+6`、compound_clip_inner_adjustment `+19`、compound_clip_multileaf_grade `+22`、compound_clip_opaque_inner_bg_grade `+67`、group_b_i007_step2_nest_render_sdk `+3`、clip_motion_mask_compositor_pec `+6`。

### 11.3 实现与测试修正说明

- `S1`：非历史路径上，根复合片段、中间容器或叶子存在非恒等 `motionMask` 时 `pathMask = true`；2893 行提前返回、`useInnerCompositor`、`admitOffscreenMasks`、3043 行返回 `null` 四处按第 4.2 节加入 `pathMask`。历史 snapshot pin 不设置 `pathMask`。若蒙版解析抛错，且该路径原本会越过提前返回，则不在此处抛出，保持原有错误顺序；原本会提前返回的路径直接抛出同一解析错误。
- 调试期间曾临时加入一行 `DBG` 打印，提交前已完全删除。
- 测试修正（不改生产语义）：无调色单叶与容器蒙版用例的多轨夹具中，下层普通片段与叶子取样颜色相同，蒙版裁切后露出的下层颜色与未遮挡时一致，导致「不同于关闭蒙版」断言失败；改为按片段返回不同纯色的图层取样器 `_c3b3Source`。多叶用例原先假设未遮挡输出的角点为 `leaf-v2`，实测未遮挡的无调色多叶旧路径角点为 `leaf-v1`，而加蒙版后的离屏结果中心为 `leaf-v2`、角点为 `leaf-v1`，故去掉对未遮挡角点颜色的假设，保留「不同于关闭蒙版」、中心/角点分层颜色与预览等于导出断言。T6 历史 pin 断言误把 `throwsA` 匹配器 `_nestReject` 当作异常值匹配，改为直接匹配 `StudioException` 的 code/path。产品快照新增用例中额外加入的「不同于无蒙版」断言，在 `bottom`/`upper` 布局下普通片段与叶子取样同色，无法体现差异；该断言超出第 6.2 节 T5 要求（预览与两种导出成功且逐字节一致），已移除，像素差异由颜色测试覆盖。

仅限云端 Linux 静态分析与串行测试口径。不宣称真机、真实 `libstudio_media.so` / `studio_media.wasm` 像素验收、Web 导出、商店发行、六端全量测试通过或 PEC 整体达成。代码仍待 4/4 复测。
