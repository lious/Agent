# 组 B #1（PEC）：根序列上轨调节层之间的 Push / Slide / Zoom 几何转场对齐（纯规划 R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (\`- [ ]\`) syntax for tracking.

- **状态**：纯规划 R1（零 \`.dart\` 改动），待字幕导出、音频、跨端、美术设计 4/4 独立只读审查同意后方可按纯 RED → GREEN 编码。
- **责任方**：啾啾（接管另一账号 \`42fd44b3\` 在 \`7c92def5\` 正式移交的组 B #1 PEC 剩余队列第 ① 项）。
- **工作区 / 分支 / 基线**：\`/workspace/studio-jiujiu-pec-upper-adjustment-geometric-20270101\` · \`jiujiu/pec-upper-adjustment-geometric-transitions-r1-20270101\` · 基线 \`9345fc4d\`（\`origin/feat/studio-foundation-20261125\`）。\`origin\` push URL = \`DISABLED\`；不推送、不合入 \`main\`、不 force-push。
- **规划文件**：\`docs/plans/2027-01-01-group-b-pec-upper-adjustment-geometric-transitions-r1.md\`
- **诚实口径**：本规划只描述云端 Linux 纯 Dart CPU 路径的设计与测试矩阵；不宣称物理真机验收、桌面 \`libstudio_media.so\` 或真实 \`studio_media.wasm\` 像素验收、付费接口、商店发行、六端全量完成或 PEC 全部达成。

**Goal:** 让根序列非底轨上「两端都是已启用调节层」的 Push / Slide / Zoom 转场不再抛出 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\`，而是只移动调节层的效果作用区域，下方合成画面保持静止，且节目预览与桌面离线导出逐字节一致。

**Architecture:** 复用现有上轨调节层转场分支：先合成下方栈 \`belowRgba\`，再分别求出左、右调节层作用在同一张 \`belowRgba\` 上的结果。几何转场不把这两张结果送进会搬动像素的 \`composePushCoverageLayer\` / \`composeSlideCoverageLayer\` / \`composeZoomCoverageLayer\`，而是用同一套位移、方向和缩放公式，只决定每个输出像素采用哪一端的调节结果，或在未覆盖处退回未调节的 \`belowRgba\`。

**Tech Stack:** Dart / Flutter，\`packages/studio_sdk\` 的 \`S1NativeCpuFrameSource\`，\`packages/studio_document\` 已导出的 Push / Slide / Zoom 几何函数，\`packages/studio_motion_fx\` 已有的调节层求值。

## Global Constraints

- 只实现已经 4/4 审核通过的设计；规划未通过前不编码。
- 零 \`pubspec.yaml\` 改动，零新增 \`dart:io\`，零 C++ / WASM 改动，零 schema 改动。
- 不修改 \`packages/studio_editor_ui/lib/professional_workbench_panels.dart\`（组 A #4 代码 \`90f54f00\` 占用）。
- 不把真机、付费接口、商店发行、六端全量或 PEC 标成通过。六端全量测试继续暂停。Web 保持低优先级且本刀不改 Web。
- 字幕不烧录：不改字幕轨、\`coverageForCaption\`、桌面烧录或 Web \`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED\`。

---

## 一、主线总清单（完整保留，互不替代）

### 组 A（2026-12-18 既定五项）
1. **Undo/Redo**（编辑命令历史与可逆性收口）
2. **Agent 时间线路由**（自然语言 / 多步组合剪辑命令路由与审批卡）
3. **跨端工程互通与归档**（跨端工程打包、未用素材排除与离线重连）
4. **后台任务中心**（非阻塞任务队列、取消 / 重试与依赖级联重跑；组 A #4 代码 \`90f54f00\` 仍在复测 / 合入流程中）
5. **全量测试**（继续暂停，等功能与 UI 收口后再做）

### 组 B（既定主规划四项）
1. **时间线预览与导出一致 PEC**（本规划所属；队列第 ① 项）
2. **美术设计与商业化 UI 工作台**
3. **音频 / 字幕 / 跨端三条专项线收口**
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 条；继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：将 \`packages/studio_i18n_a11y\` 的英 / 简中 / 日 / 西 / 阿（含 RTL）逐步接入主工作台及各面板，替代硬编码文案。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 \`EditingBayTokens\` 静态色值升级为可动态切换的令牌层。

本刀不推进上述清单中的其他项，也不从清单中删除任何一项。

---

## 二、现状核对（基线 \`9345fc4d\`）

### 2.1 拒绝点

交接说明写的是 \`s1_native_cpu_frame_source.dart:1835-1844\`。在当前基线，同一拒绝已位于 \`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:2589-2596\`：

\`\`\`dart
if ((leftAdj != null && leftAdj.enabled) ||
    (rightAdj != null && rightAdj.enabled)) {
  if (isPushTransitionPoint(point) ||
      isSlideTransitionPoint(point) ||
      isZoomTransitionPoint(point)) {
    throw const StudioException(
      'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
      'upper-track adjustment layer does not support Push/Slide/Zoom geometric transitions',
    );
  }
\`\`\`

进入该分支的前提是 \`upperTransitionAdmitted\`，且 \`!point.isNestedResolved && !point.secondary!.isNestedResolved\`（\`:2577-2578\`）。\`upperTrackPushAdmitted\` / \`upperTrackSlideAdmitted\` / \`upperTrackZoomAdmitted\`（\`packages/studio_document/lib/s5_multitrack_admission.dart:44-53\`、\`:58-67\`、\`:128-137\`）只在该轨不是最底可见视频轨时为真。因此本拒绝只作用于根序列的非底轨。

此前已通过的 \`docs/plans/2026-12-31-group-b-pec-native-transition-adjustment-layer-r2.md\` 明确把这一拒绝留下来，理由是：若把已含下方画面的 \`belowRgba\` 整帧送进几何合成器，下方整栈会被一起推移、错位或缩放出黑边；若以后支持，必须只对调节权重 / 蒙版做几何变换。本规划按这一既定方向设计，不另造合成器。

### 2.2 现有上轨调节层转场在做什么

拒绝之后的原地转场（CrossDissolve、Wipe、DipToColor、IrisWipe、ClockWipe、LumaWipe）走 \`_composeUpperAdjustmentTransitionLayer\`（\`:1176\` 起）：

1. \`belowRgba = layers.isEmpty ? opaqueProgramBackgroundRgba(width, height, stackBackground) : await composeCurrentStack(layers)\`（\`:2597-2599\`）。
2. 调节层腿调用 \`_applyUpperAdjustmentLayerStackRgba\`（\`:1326\`）：Stage A 先 \`applyClipColorGradeToRgba8\`，再 \`blendClipAdjustmentLayerRgba8\`；Stage B 再 \`applyClipAdjustmentLayerToRgba8\`（\`color.exposure\`）。两者都保持 Alpha 不变，权重为强度 × 层不透明度 × 蒙版覆盖，蒙版按画布归一化坐标 \`((px + 0.5) / width, (py + 0.5) / height)\` 取样，局部时间来自 \`_clipLocalTimeSec\`。
3. 普通片段腿才离轨采样、调色、动效 / 蒙版，并以 \`padAlpha: 0\` 适配后叠到 \`belowRgba\` 上。
4. 两端结果交给 \`_dispatchNativeTransitionCoverageLayer\`（\`:1044\`），\`rightOpacityQ16: 65536\`。

因此「两端都是调节层」时，左右结果是同一张下方画面的两种调色，像素位置没有被转场改过。几何转场若直接调度这三个覆盖合成器，就会把下方画面本身搬走。

### 2.3 已有几何公式（只复用，不改）

| 转场 | 参数 | 位移 / 缩放 | 像素规则 |
| --- | --- | --- | --- |
| Push | \`direction\` ∈ \`left\` / \`right\` / \`up\` / \`down\`，默认 \`pushTransitionDefaultDirection = 'left'\` | \`pushEvenDisplacement(p, extent)\` = \`2 * roundHalfEven(p * extent / 2)\`；\`right\` / \`down\` 取负。\`extent\` 为偶数宽或高，奇数或小于 2 抛 \`UNSUPPORTED_EDIT_TECHNIQUE\` | \`pushSourceForPixel\`：源坐标仍在画布内则取左腿，否则取右腿；两者都不在画布内返回 null，现有合成器抛 \`UNSUPPORTED_EDIT_TECHNIQUE\` |
| Slide | \`direction\` 同上，默认 \`slideTransitionDefaultDirection = 'left'\` | \`slideEvenDisplacement\`，位移不取负 | \`slideSourceForPixel\`：未覆盖返回 null，出画布抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`。未覆盖处保留静止的 outgoing；覆盖处把移位后的 incoming 以线性光叠在 outgoing 上 |
| Zoom | \`mode\` ∈ \`zoomIn\` / \`zoomOut\`，默认 \`zoomTransitionDefaultMode = 'zoomIn'\`，最大缩放 \`zoomTransitionMaxScale = 2.0\` | \`zoomTransitionScales\`：\`zoomIn\` 时 \`scaleA = 1 + (Z - 1) * p\`、\`scaleB = Z - (Z - 1) * p\`；\`zoomOut\` 时 \`scaleA = 1 - (1 - 1/Z) * p\`、\`scaleB = 1/Z + (1 - 1/Z) * p\` | \`p == 0\` 原样返回 left；\`p == 1\` 返回 right；中间用 \`zoomTransitionSampleCoords\` 与 \`samplePremultipliedCoverageBilinear\`，画外邻域贡献 0，再按 \`p\` 线性混合 |

进度仍由各转场自己的有理数进度给出，与交付帧网格一致，因此 24 fps 与 29.97 fps 不另设公式。

### 2.4 既有拒绝断言（编码时必须同步，否则回归失败）

| 文件 | 行号 | 现状 |
| --- | --- | --- |
| \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart\` | \`:1246-1295\` | 上轨 Push / Slide / Zoom，两端调节、仅左端、仅右端（含 \`lift: 0.0\` 的已启用恒等调节）都断言 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\` |
| 同上 | \`:1298\` 起 | 右腿畸形调节配置优先报 \`CLIP_ADJUSTMENT_LAYER_INVALID\`，必须保持 |
| \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart\` | \`:1319-1378\` | 上轨左端已启用调节 + 右端 \`pecReverse: true\` 的 Push / Slide / Zoom 断言同一拒绝码 |
| 同上 | \`:1380\` 起 | 右腿畸形 retime 优先报 \`CLIP_RETIME_INVALID\`，必须保持 |

\`:2528-2530\` 在上轨转场分发前调用 \`_transitionHasNonIdentityRetime\`，用于非短路解析；畸形配置在这里抛 \`CLIP_RETIME_INVALID\`。两端调节层规格在 \`:2579-2586\` 解析，畸形配置抛 \`CLIP_ADJUSTMENT_LAYER_INVALID\`。

### 2.5 Web

\`apps/studio_web/lib/wasm_program_compositor.dart:568-582\`：导出快照中任一非恒等调节层抛 \`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED\`。本刀不改 Web。因此 Web 导出继续诚实拒绝，不宣称 Web 预览或 Web 导出与桌面一致。

### 2.6 占用文件

组 A #4（\`90f54f00\`）修改 \`packages/studio_editor_ui/lib/professional_workbench_panels.dart\`。该文件 \`:683\` 的 \`d3-motion-curve-banner\` 仍写「原生转场含上轨调节图层 Push/Slide/Zoom … 时显式拒绝」。本刀不改这句，也不改引用它的三份测试：

- \`packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart:129\`
- \`packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart:188\`
- \`packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart:140\`

这句提示在组 A #4 合入之后再单独同步。在那之前，横幅会暂时落后于本刀实现；规划如实记录，不在本刀改 UI。

M52、A41、X43、C44 占用的面板与测试文件本刀也不碰。

---

## 三、方案比较

1. **直接复用三个覆盖合成器（不采用）**：左右腿已经是「下方画面 + 调节」。Push 会把下方画面推走，Slide 会让进入端盖住并移动下方画面，Zoom 会缩放下方画面并在缩小侧露出黑边。这正是旧规划拒绝的原因。
2. **只变换调节权重，再在静止的下方画面上重算调节（采用）**：每个输出像素的底图坐标不变。几何只决定该像素落在离开端、进入端，还是未覆盖区。重叠处只选一端或按进度在两端已调色结果之间混合，不对同一像素连续施加两次调节。
3. **把调节结果当普通上轨画面做几何转场，再与下方画面混合（不采用）**：调节层没有自己的画面；这样会把下方画面复制进转场，仍然移动底图。

---

## 四、设计语义

### 4.1 产品对齐

剪映的调节层只作用于它下方的画面，自身不提供画面。Premiere Pro 的调整图层和 After Effects 的调整图层同样是效果载体：对调整图层做位置、推入或缩放，改变的是效果覆盖的区域，而不是把下方素材整帧推走。本刀对齐这一习惯：

- 调节层只承载下方合成画面的效果域。
- Push / Slide / Zoom 作用于离开调节层 A 与进入调节层 B 的效果作用区域；若该调节层带空间蒙版，蒙版随该作用区域一起移动或缩放。
- 下方底层视频保持静止，不整帧推移、滑入或缩放。
- 不复制剪映或 Adobe 的素材、图标或品牌元素。

### 4.2 本刀放行范围

仅当同时满足：

1. 根序列、\`trackIndex > 0\` 的上轨转场；
2. 转场为 Push、Slide 或 Zoom；
3. 左右两端都有 \`adj.enabled == true\` 的调节层（含 \`lift: 0.0\` 的已启用恒等调节）；
4. 两端都不是嵌套解析结果。

仅一端是已启用调节层、另一端是普通视频或图片的混合几何转场，继续抛出：

\`\`\`dart
throw const StudioException(
  'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
  'upper-track adjustment layer does not support Push/Slide/Zoom geometric transitions',
);
\`\`\`

原因：普通腿的像素就是画面内容，几何转场应当移动它；调节腿则不能移动下方画面。两种运动不能塞进同一次像素搬运。混合情况留待后续切片，不在本刀假装支持。

### 4.3 共同前置

放行路径在任何腿采样之前完成：

1. 两端 \`_clipAdjustmentLayerSpec\` 已解析；畸形配置仍为 \`CLIP_ADJUSTMENT_LAYER_INVALID\`。
2. \`_transitionHasNonIdentityRetime\` 已解析；畸形 retime 仍为 \`CLIP_RETIME_INVALID\`。合法的倒放 / 定格不改变调节层的局部时间规则，也不移动 \`belowRgba\`。
3. 对两端调节层片段检查文档 \`transform2d\`：用已有 \`admittedClipEffects\` 找到已启用的 \`transform2d\`。若 \`keyframes\` 非空，或 \`clipTransform2d(docJson, clip, localTime)\` 返回非 null（静态非恒等），在采样前抛出上述同一 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\`。\`clipTransform2d\` 在恒等时返回 null，所以关键帧必须单独看 \`keyframes\`，避免某一时刻恰好为恒等而被放行。
4. 两端都是调节层时，本路径不调用离轨采样器，因此不新增 \`S5_TRACK_STACK_ADAPTER_UNAVAILABLE\`。
5. 嵌套序列、复合片段内部调节层、根上轨调节层压在复合片段转场之上，继续走既有 \`NEST_SNAPSHOT_EFFECT_UNSUPPORTED\` / \`NEST_TRANSITION_UNSUPPORTED\`，本刀不放宽。

然后才计算 \`belowRgba\`，并对两端分别调用 \`_applyUpperAdjustmentLayerStackRgba\`，得到 \`EA\`、\`EB\`。\`EA\` 与 \`EB\` 的每个像素都对应同一坐标的下方画面。畸形 \`.cube\` LUT 仍在零不透明度或零强度之前由 Stage A 抛出 \`CLIP_COLOR_GRADE_LUT_INVALID\`。

输出 Alpha 取 \`belowRgba\` 的 Alpha。调节层不改 Alpha，几何只改选哪一种调色。

### 4.4 Push

对每个输出像素 \`(x, y)\` 调用现有 \`pushSourceForPixel\`，位移与方向规则与 \`composePushCoverageLayer\` 完全相同。

- 取到左腿：输出 \`EA(x, y)\`。
- 取到右腿：输出 \`EB(x, y)\`。
- 返回 null：抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`，与现有 Push 合成器一致。

权重在源坐标 \`(sx, sy)\` 上的调节蒙版，等价于把该端蒙版平移到输出位置；颜色仍取输出坐标上的 \`EA\` 或 \`EB\`，所以底图不动。若蒙版在源坐标处覆盖不足 1，则该端结果本身已经按现有权重与未调节画面混合，这里不再二次混合。

\`progress == 0\` 时位移为 0，整幅等于左端非转场上轨调节结果。\`progress == 1\` 时整幅等于右端。中间每个像素只属于一端，接缝两侧不叠加两次调节，也不插入黑缝：两端结果都来自不透明的 \`belowRgba\`，Push 的覆盖选择不会写入黑色。

四个方向 \`left\` / \`right\` / \`up\` / \`down\` 都要覆盖。边界像素按偶数位移落在接缝的一侧，不单独插值。

### 4.5 Slide

outgoing 是左腿，incoming 是右腿，与 \`composeSlideCoverageLayer\` 一致。对每个输出像素调用 \`slideSourceForPixel\`。

- 未覆盖（返回 null）：输出静止的 \`EA(x, y)\`，即离开端调节作用在原位下方画面上。
- 已覆盖：输出 \`EB(x, y)\`。进入端的效果区域滑入并替换离开端的效果，而不是把 \`EB\` 再调一次色叠在 \`EA\` 上。
- 进入端源坐标越界：抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`。

这样重叠区只有进入端的一次调节，接缝没有黑线。若进入端蒙版在其源坐标处不足 1，\`EB\` 已经包含该权重下与未调节 \`belowRgba\` 的混合；本刀不在此之上再混入 \`EA\`，避免把离开端的调节和进入端的调节乘在一起。这一点与普通 Slide 用 incoming 覆盖率做 source-over 不同，因为这里混合的是效果权重，不是画面覆盖。\`progress == 0\` / \`1\` 仍分别等于左端、右端的非转场调节结果。

### 4.6 Zoom

不调用 \`composeZoomCoverageLayer\` 去缩放 \`EA\` / \`EB\` 的颜色。颜色始终取输出坐标上的静止结果。缩放只作用于效果权重。

定义某端在输出像素上的效果权重 \`w\`：

- 用 \`zoomTransitionSampleCoords(x, y, width, height, scale)\` 得到该端的取样坐标。
- 若取样落在画外（沿用 \`samplePremultipliedCoverageBilinear\` 的画外判定：\`u <= -1\`、\`v <= -1\`、\`u >= width\` 或 \`v >= height\`），该端权重为 0。
- 否则权重为该端调节层在取样坐标处的有效权重：强度 × 层不透明度 × 蒙版覆盖。无蒙版时蒙版覆盖为 1。强度按该端 \`_clipLocalTimeSec\` 求值。层不透明度用该腿的 \`opacityQ16 / 65536.0\`。

然后：

- \`progress == 0\`：直接返回 \`EA\`，与现有 Zoom 的字节级端点一致。
- \`progress == 1\`：直接返回 \`EB\`。
- \`0 < progress < 1\`：
  - 若 \`wA == 0\` 且 \`wB == 0\`：输出未调节的 \`belowRgba(x, y)\`。这是缩小后露出的未覆盖区，退回未调色原画，不填黑。
  - 否则按进度在两端之间混合静止颜色：\`out = (1 - p) * EA + p * EB\`，在 sRGB 字节上线性混合 RGB，Alpha 保持 \`belowRgba\` 的 Alpha。若只有一端权重为 0，该端颜色改用 \`belowRgba\`，再按同一进度混合。

两端权重都为 1 的重叠区得到的是两端已调色结果按进度的交叉混合，不是先套 A 再套 B，因此没有双倍调色。\`zoomIn\` 与 \`zoomOut\` 都按上表缩放。

说明：无蒙版且权重为 1 时，Zoom 在中间进度表现为效果域的交叉渐变，同时未覆盖区画外权重为 0 而露出原画。它不会缩放底图像素。

### 4.7 上方还有轨道

本轨输出替换 \`layers\`，不透明度为 65536，与现有上轨调节层转场相同（\`:2613-2616\`）。更高的普通轨或调节层继续自底向上叠加，不改变本刀公式。

### 4.8 端点与一致性

- \`progress == 0\`：与该时刻仅左端上轨调节层作用在同一 \`belowRgba\` 上的结果 0-LSB 一致。
- \`progress == 1\`：与仅右端一致。
- 节目预览 \`S1ProgramCompositor.composePixels\` 与桌面离线导出 \`encodeS1ProgramFrameSequence\` 共用 \`S1NativeCpuFrameSource\`，编码前 RGBA 0-LSB 一致。
- 不保证有损 MP4 编码后一致，不保证 Web。

---

## 五、Fail-Closed 矩阵

| 场景 | 结果 |
| --- | --- |
| 上轨两端已启用调节层 + Push / Slide / Zoom，无关键帧变换、非嵌套 | 本刀放行，按第四节 |
| 上轨仅一端已启用调节层 + Push / Slide / Zoom | 保持 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\` |
| 两端调节层均未启用 | 不进入调节层分支，保持现有普通上轨几何转场 |
| 畸形调节配置，含右腿 | \`CLIP_ADJUSTMENT_LAYER_INVALID\`，优先于几何判断 |
| 畸形 retime，含右腿 | \`CLIP_RETIME_INVALID\`，优先于几何判断 |
| 调节层腿已启用 \`transform2d\` 且含关键帧，或静态非恒等 | 采样前 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\` |
| 畸形 \`.cube\` LUT，含零不透明度 / 零强度 | \`CLIP_COLOR_GRADE_LUT_INVALID\` |
| 嵌套 / 复合片段内部调节层，或复合片段上的转场 | 保持 \`NEST_SNAPSHOT_EFFECT_UNSUPPORTED\` / \`NEST_TRANSITION_UNSUPPORTED\` |
| Push 两端源坐标都在画布外，或 Slide 进入端源坐标越界，或奇数画幅 | \`UNSUPPORTED_EDIT_TECHNIQUE\` |
| Web 导出含非恒等调节层 | 保持 \`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED\`（\`wasm_program_compositor.dart:579\`） |
| Web 导出字幕烧录 | 保持 \`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED\` |

「采样前」指：在计算 \`belowRgba\`、调用 \`_applyUpperAdjustmentLayerStackRgba\` 或任何离轨采样之前拒绝。拒绝用例用采样计数断言 \`previewCalls == 0\`（测试替身计数）。

---

## 六、文件范围

预计编码只动下列文件：

1. **修改** \`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart\`：\`:2589-2596\` 的拒绝改为「两端都已启用则进入效果域几何路径，否则保持原拒绝」；新增的私有辅助函数放在同一文件，不改 \`studio_document\`、\`studio_motion_fx\`。
2. **新增** \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart\`。
3. **更新** \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart:1246-1295\`：两端已启用的拒绝断言改为正向像素断言；仅一端已启用的用例继续断言原拒绝码。
4. **更新** \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart:1319-1378\`：仅一端已启用调节层的用例继续断言原拒绝码；若该用例两端都已启用，则改为正向断言。畸形 retime 的 \`CLIP_RETIME_INVALID\` 断言不改。

明确不改：\`professional_workbench_panels.dart\`、上述三份 UI 文案测试、\`apps/studio_web/**\`、\`packages/studio_web_media/**\`、共享 barrel、字幕与音频路径。

---

## 七、RED → GREEN 测试矩阵

新测试文件先在未改 \`lib/\` 时运行，预期失败（当前两端已启用的几何转场仍抛拒绝）。再写最少实现使其通过。每个测试文件单独进程、\`--concurrency=1\`、\`--timeout=30s\`，外层 \`timeout 120\`。

- [ ] **T1 Push**：V1 为带横向与纵向色差的底图，V2 左端 \`lift > 0\`、右端 \`lift < 0\`，两端都已启用。方向覆盖 \`left\` / \`right\` / \`up\` / \`down\`。在 \`progress\` 为 0、0.5、1 取样。断言：底图边缘与静止参照一致，没有整帧位移；接缝两侧分别等于 \`EA\` 与 \`EB\`；\`progress == 0 / 1\` 与对应非转场上轨调节层 0-LSB 一致；无黑缝。
- [ ] **T2 Slide**：同样的双调节层，四个方向，\`progress\` 为 0、0.5、1。未覆盖区等于静止的 \`EA\`；覆盖区等于 \`EB\`，不等于对 \`EA\` 再施加右端调节；接缝无黑线。
- [ ] **T3 Zoom**：\`zoomIn\` 与 \`zoomOut\`，\`progress\` 为 0、0.5、1。端点分别等于 \`EA\`、\`EB\`。缩小后画外权重为 0 的像素等于未调节 \`belowRgba\`，不是黑色。重叠区等于两端结果按进度的混合，而不是两次调节。
- [ ] **T4 预览等于导出，且覆盖 24 fps 与 29.97 fps**：对 T1–T3 的代表帧，比较 \`composePixels\` 与 \`encodeS1ProgramFrameSequence\` 的 \`preEncoderRgbaDiagnostic\`，要求 \`orderedEquals\`。同一组在 24 fps 与 30000/1001 fps 下各跑一次，进度仍取转场自身的有理数进度。
- [ ] **T5 组合轨道**：V1 视频 + V2 双调节层几何转场 + V3 普通叠加层；以及 V3 为非转场调节层。断言自底向上叠加后，V2 没有移动 V1，V3 仍叠在结果之上。另加带空间蒙版的调节层，断言蒙版随 Push 位移，底图坐标不变。
- [ ] **T6 Fail-Closed 与零采样**：仅一端已启用调节层的三种几何转场仍为 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\`；右腿畸形调节为 \`CLIP_ADJUSTMENT_LAYER_INVALID\`；右腿畸形 retime 为 \`CLIP_RETIME_INVALID\`；关键帧 \`transform2d\` 与静态非恒等 \`transform2d\` 在采样前拒绝；嵌套 / 复合内部调节层保持原嵌套错误码；Web 导出守卫保持 \`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED\`。上述拒绝路径断言采样计数为 0。

回归（串行）：

- 更新后的 \`group_b_pec_native_transition_adjustment_layer_20261231_test.dart\`
- 更新后的 \`group_b_pec_native_transition_retime_20261231_test.dart\`
- \`clip_adjustment_layer_compositor_pec_20261231_test.dart\`
- \`group_b_pec_adjustment_layer_full_grade_20261231_test.dart\`
- \`dart analyze\` 覆盖改动的 Dart 文件

---

## 八、实施步骤（审核通过后）

### Task 1: 纯 RED

**Files:**
- Create: \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart\`

- [ ] 写入 T1–T6。
- [ ] 运行：\`timeout 120 flutter test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart\`
- [ ] 预期：两端已启用的 Push / Slide / Zoom 因 \`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED\` 失败。

### Task 2: 最小实现

**Files:**
- Modify: \`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:2589-2596\`

- [ ] 两端都已启用时，按第四节计算静止底图上的效果域几何；仅一端启用时保留原异常与原文案。
- [ ] 关键帧或静态非恒等 \`transform2d\` 在采样前拒绝。
- [ ] 再跑新测试，预期通过。

### Task 3: 同步旧拒绝断言并回归

**Files:**
- Modify: \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart:1246-1295\`
- Modify: \`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart:1319-1378\`

- [ ] 只改与本刀放行范围冲突的断言。
- [ ] 串行跑第七节回归。
- [ ] 不改 UI 横幅。

---

## 九、非目标

- 一端调节层、一端普通片段的上轨 Push / Slide / Zoom。
- 递归 / 多叶子复合片段调色与内部调节层。
- 原生 \`sm_export\` 连续子段解码器复用，以及解除 Web 密集光栅动画子段上限。
- 桌面真机与真实 WASM 像素验收，未开平台端口 I-016–I-020。
- 组 A #5 全量测试与组 B #4 六端可视化交互测试。
- Web 导出调节层。
- \`professional_workbench_panels.dart:683\` 文案。

---

## 十、文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 摘要 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 啾啾 | 初始纯规划：接管组 B #1 PEC 队列第 ① 项。核对当前拒绝点 \`s1_native_cpu_frame_source.dart:2589-2596\`、上轨调节层合成、Push / Slide / Zoom 既有几何函数、Web 导出 \`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED\` 与两份旧拒绝断言。设计为只移动调节效果作用区域，下方画面静止；仅两端都已启用调节层时放行；混合腿、关键帧变换、嵌套继续 Fail-Closed。避开组 A #4 占用的 \`professional_workbench_panels.dart\`。完整保留组 A、组 B 与两项商业化总清单。 |
| R1-Code | 2027-01-01 | 啾啾 | 按 4/4 通过的纯规划 R1 完成纯 RED → GREEN 实现与串行回归：新增 `group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart`（纯 RED 退出码 1，0/6 失败），在 `s1_native_cpu_frame_source.dart` 实现上轨双已启用调节层 Push / Slide / Zoom 效果域几何转场与采样前 Fail-Closed 预检，同步 `group_b_pec_native_transition_adjustment_layer_20261231_test.dart` 两端已启用断言，`dart analyze` 0 issues，9 份 PEC 测试 147/147 全绿。 |

---

## 十一、代码实现与实测实证（云端 Linux 纯 Dart CPU 口径）

### 11.1 纯 RED 实证（未修改 `lib/` 前）
- 命令：`dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart`
- 结果：**退出码 1，0 通过 / 6 失败**：
  - T1–T5 均在 `s1_native_cpu_frame_source.dart:2592` 抛出 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；
  - T6 在混合腿零采样断言处失败（`Expected: <0>, Actual: <1>`），验证采样前预检缺失。

### 11.2 GREEN 静态分析与串行回归实证
- `dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart` → **`No issues found!`**（退出码 0）。
- 串行单文件回归（`--concurrency=1 --timeout=30s`，共 9 份测试 **147/147 全绿**）：
  - `group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart`：**6/6** ✅（含 24 fps 与 30000/1001 fps 0-LSB 预览==导出一致、Push 4 方向 + 空间蒙版随 Push 位移、Slide 4 方向无双倍调色、Zoom 缩小画外退回未调节原画不填黑、V1+V2+V3 组合轨与全量采样前 Fail-Closed `previewCalls == 0`）
  - `group_b_pec_native_transition_adjustment_layer_20261231_test.dart`：**6/6** ✅
  - `group_b_pec_native_transition_retime_20261231_test.dart`：**6/6** ✅（6b 现有用例均为单端启用调节层混合腿，继续断言原拒绝码与 `CLIP_RETIME_INVALID`，无需改动）
  - `clip_adjustment_layer_compositor_pec_20261231_test.dart`：**3/3** ✅
  - `group_b_pec_adjustment_layer_full_grade_20261231_test.dart`：**5/5** ✅
  - `group_b_pec_audio_equal_power_program_audio_20261231_test.dart`：**6/6** ✅
  - `group_b_pec_compound_clip_color_grade_20261231_test.dart`：**40/40** ✅
  - `group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：**67/67** ✅
  - `group_b_pec_native_transition_grade_motion_20261231_test.dart`：**8/8** ✅
- 红线核对：`lib/` 零新增 `dart:io`，零 `pubspec.yaml` / UI / Web / C++ / WASM / schema 改动。
