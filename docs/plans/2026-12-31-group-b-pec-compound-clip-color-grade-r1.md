# 组 B #1（PEC）：单层复合片段调色与根序列纯调色调节层对齐（R1）

- 状态：待字幕导出、音频、跨端、美术设计 4/4 审核；通过前不编码。
- 目标分支：`feat/studio-foundation-20261125`，不合入 `main`。
- 基线：`ea779504be8efadb3297349dfadebd7da732e4d8`；代码与首次核查的 `8b4d29e70a8fc165760b55dadb27d04a6f7bf334` 相同，期间仅更新 `docs/plans/HANDOFF.md`。`main`：`5b753f0df4f8fa6b2f4fc940017defd486822ab0`。
- 下文 `FS` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`；错误 `N` 统一指 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`。

## 1. 问题与商业价值

创作者通常先给复合片段内的素材调基础色，再给整个复合片段统一风格，最后用主时间线调节层做整体调色。当前桌面/SDK 预览与离线导出共用的 `S1NativeCpuFrameSource` 会拒绝嵌套路径上的全部非恒等调色（FS:1509-1530），这也是对标剪映的主要 PEC 缺口。本切片开放递归单层复合片段，并保证预览与导出逐字节一致。

## 2. 现状与改动范围

- `packages/studio_document/lib/nest_render_projection.dart` 的实际入口是 `resolveNestedVideoLayersAt`（:1183）。`ResolvedNestedVideoLayer`（:51-86）提供 `isBackground`、`leafClipId`、`leafLocalTime`、根到叶的 `pathClipIds`、`opacityQ16`、`transform2d`、`groupStack`、`sourceDocumentJson`；不提供中间祖先的局部时间。`timeline_graph.dart:285-328` 把这些字段传入 `TimelineVideoPoint`。`sampleFrame` 只返回最上层（`timeline_graph.dart:1017`），所以必须检查完整的 `sampleLayersAt`。

- 该投影不区分 `studio.adjustmentLayer`：根序列与内部序列都按可见视频轨、`order` 升序、半开区间 `[start, start+duration)` 收集普通视频层（:1168-1182、:1324-1356、:1407-1439）。内部调节层因此会被当作另一层视频。

- FS:314-315 与 :1752-1758 是单轨、多轨两个预检点。FS:478-483、:506-520、:562-608、:1977-1992、:2022-2035 均跳过嵌套片段。多轨根上轨调节层已在 FS:1930-1954 通过 `_applyUpperAdjustmentLayerStackRgba`（:1249-1294）处理下方合成结果。

- 根上轨调节层目前并不检查下方是否为复合片段，因为 FS:1509-1530 只遍历嵌套层自身的 `pathClipIds`。因此，无自身调色的复合片段上方若有根调节层，部分工程可能已经能渲染。本切片对这些组合也执行 §4 检查；原本能通过的多层或带不支持效果的组合将明确报错，这是需要审核确认的行为收紧。

- 实现只改 `FS`；新增 1 份单测；按 §5 更新 1 份既有测试。`studio_document`、桌面 UI、Web、音频、字幕、C++/WASM 均不改。

- `HANDOFF.md` 显示另一账号负责 UI polish、快捷键与画布交互，当前无重叠认领；本切片是本账号下一步任务。开工前与推送前再次 `git fetch`，核对 `feat/studio-foundation-20261125` 与认领表，有并发改动先合并再重测。

## 3. 设计

### 3.1 准入判定（两条渲染路径共用，采样前完成）

对每条根轨道的当前复合片段读取 `pointLayers`。定义「路径自身调色」为 `pathClipIds` 中任一片段存在非恒等 `clipColorGradesByClipId`；「根调节」为多轨路径中位于该根复合片段上方、当前处于活动半开区间、已启用且非恒等（按 FS:1220-1233）的根调节层。仅当两者至少之一存在时进入新逻辑；否则保持原有行为与像素不变，原有的蒙版、动效、变速拒绝继续生效。

新逻辑必须满足：

1. `pointLayers.where((l) => !l.isBackground).length <= 1`；大于 1 抛 `N`。递归嵌套只要展平后仅一个内容层即可放行。

2. 路径非空、各 ID 与父子序列实际归属一致，最终叶子时间与 `leafLocalTime` 相等，否则抛 `N`。

3. 内部序列若存在 `isBackground` 背景层（`nest_render_projection.dart:1294-1311`）：若存在路径自身调色，抛 `N`，因为扁平采样结果无法区分内部背景与叶子像素。仅存在根调节时允许，根调节作用于下方完整合成画面。

4. 上方调节层从完整根文档 `docJson` 查找，而非只含单轨的 `singleJson`；仅统计可见根视频轨，并处理调节层自身的转场。不同根轨道的复合片段分别计数。

5. 若复合片段内部为空档且只有背景层，路径以该复合片段结束，不要求出现内容叶子；仅根调节时按 §3.3 第 4 步处理。

6. `sourceDocumentJson != null` 的历史固定快照：若存在路径自身调色，抛 `N`，避免读取与快照不一致的文档；仅根调节时允许。

### 3.2 精确局部时间

在 FS 内从根序列沿实际父子关系遍历，不使用全局 `_findClipById`：

- `t = fps.quantize(fps.frameTime(deliveryFrameIndex), Rounding.floor)`，`U[0] = t`。
- 路径 `C[0..n]`，`C[0]` 为最外层复合片段，`C[n]` 为叶子：
  - `L[i] = U[i] - C[i].timelineRange.start`
  - `U[i+1] = C[i].sourceRange.start + L[i]`（仅复合片段）
- 每一级验证 `0 <= L[i] < C[i].timelineRange.duration`，且 `L[n] == point.leafLocalTime`。全部使用精确 `Q`，仅在调用既有调节函数时转成秒。

- 数值示例：最外层复合片段从根时间 2 s 开始，`sourceRange.start = 1/2 s`；内部叶子从子序列 1/4 s 开始。根时间 `t = 3 s` 时，外层局部时间为 1 s，子序列时间为 3/2 s，叶子局部时间为 5/4 s。

### 3.3 渲染顺序

1. **叶子**：`P = X0`，对叶子执行既有 `_gradeClipRgba`（FS:671-679）。
2. **内部调节层：不支持。** 内部当前活动项若带启用的调节层配置，且该复合片段存在路径自身调色或根调节，抛 `N`。原有内部路径上的非恒等调节层拒绝不变。这样无需在扁平投影中猜测内部调节层的影响范围。
3. **由内向外**：依次对 `C[n-1], C[n-2], …, C[0]` 应用各复合片段自身的 `_gradeClipRgba`。
4. **根序列上轨调节层**：完成下方合成后，按根轨道 `order` 升序复用 FS:1930-1954 的既有完整调色栈。每个调节层使用自身局部时间 `max(0, t - A.timelineRange.start)`。位于复合片段下方的调节层不作用于该复合片段。

直接挂在复合片段或路径片段自身上的调节层配置（既有测试中的 `clip-nested`）仍抛 `N`；调节层只允许作为独立的根上轨存在。

### 3.4 像素数学

- 每级 `G(P) = applyClipColorGradeToRgba8(P, spec)`，固定六阶段：Input LUT → 色轮 → HSL → 曲线 → Creative LUT → Output LUT；每级输出按既有函数量化为 RGBA8，再作为下一级输入。
- 写成递归形式：`I[n] = G[C[n]](X0)`，`I[i] = G[C[i]](I[i+1])`，`i = n-1, …, 0`。每个像素独立处理，不合并各级参数。
- 根调节层阶段 B：`e = lift · intensity(L_A) · opacity`；`|e| > 1e-9` 时，在线性光中乘以 `2^e` 后编码回 sRGB，Alpha 不变。若该调节层的曝光非零且同时带 `lift`，阶段 A 按 FS:651-668 去掉 `lift`，避免重复曝光。
- Alpha 保持不变。为保护透明留边，新增包装函数：先执行既有 `G`（保证无效 LUT 即使在全透明帧也抛 `CLIP_COLOR_GRADE_LUT_INVALID`），再把原始 `alpha == 0` 的像素恢复为原值。恒等调色直接返回原缓冲。
- 根调节层阶段 A：`round((1-w)·B + w·G(B))`，限制在 `[0,255]`，其中 `w = clamp(intensity(L_A)·opacityQ16/65536, 0, 1)`；随后执行阶段 B 曝光。保留既有 lift 去重、阈值与 LUT 先行校验。
- 清除多轨路径中的歧义：复合片段位于根上轨时同样在 FS:1977 应用路径调色；FS:2022-2035 不新增直接附加的调节层。

### 3.5 采样、透明度与合成

- 有路径自身调色时，三个入口都使用直通色覆盖采样：单轨非黑背景 FS:560-577、多轨 FS:1975-1992，以及单轨不透明黑背景（路由到与 FS:536-616 相同的覆盖采样流程，以黑背景合成）。
- 调色在既有 `fitProgramRgbaIntoOutput` 之前执行；之后的留边使用透明 padding，避免调色影响根画布留边。单轨新增路径也显式使用 `padAlpha: 0`，再合到根背景。
- 嵌套采样结果已包含嵌套透明度，沿用 `effectiveOpacityQ16 = 65536`，不得再次相乘。
- 需要路径自身调色但 `previewLayerDocumentAt == null` 时，采样前抛既有 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`，不在已压到黑底的画面上猜像素。仅根调节、无路径自身调色时保持原采样与合成。
- 性能：每帧不增加解码；新增成本 `O(W·H·(n+1))`，深度仍受 `NestResolver.maxDepth` 限制。

- 单轨在 FS:314、多轨在 FS:1752 构建同一个私有渲染计划；多轨处理每条轨道时记录下方复合片段，供上方调节层及其转场检查。
- 单轨黑背景的新增路由只在存在路径自身调色时启用，复用覆盖采样及 `_stackOverBackground`。

## 4. 继续 Fail-Closed 的边界

以下针对 §3.1 的新逻辑；未涉及新调色的既有工程不变。

| 情况 | 行为 |
| --- | --- |
| 同一复合片段内活动非背景视频层 > 1 | `N`；投影阶段已有错误优先透传 |
| 路径上非恒等专业蒙版 `studio.mask.*`、专业动效/变换 | `N`（FS:692-713 等既有判定） |
| 路径上快照变速、倒放、定格；文档 `timeMap` 非 `linear` 且 `rate == 1`；文档 `studio.fx/speedCurve` | `N`；FS:1352-1402、:1481-1499 保持原样 |
| 根上轨调节层带蒙版（`adjSpec.masks.entries` 非空），或带非恒等专业动效/蒙版/变速 | `N`；仅无蒙版、纯调色调节层放行 |
| 内部或直接附加的调节层 | `N` |
| 路径上的未知文档效果或文档级光栅/调色效果 | 原有 `NEST_CLIP_EFFECT_UNSUPPORTED` 优先；新增预检再对路径上除 `opacity`、`transform2d` 外的启用效果抛 `N` |
| 内部转场、接触复合片段或内部片段的原生转场 | `NEST_TRANSITION_UNSUPPORTED`（`nest_render_projection.dart:324-407`）；FS 若见嵌套点 `secondary != null` 同样拒绝 |
| 根上轨调节层自身处于转场且覆盖当前复合片段 | `NEST_TRANSITION_UNSUPPORTED`，不让转场调节层绕过本规则 |
| Web 导出 | 零 Web 改动；实际代码为 `apps/studio_web/lib/wasm_program_compositor.dart:619-627` 的 `WEB_WASM_EXPORT_NEST_UNSUPPORTED`，保留原码；仓库中不存在 `NEST_WEB_EXPORT_UNSUPPORTED` |

- 文档级叶子效果也必须纳入新预检，因为 `_validateVideoNestEffects` 主要校验复合片段。文档既有 `opacity` 与 `transform2d` 已由采样器渲染，仅在此保留；不开放任何新的专业动效。
- 无效 LUT 继续抛 `CLIP_COLOR_GRADE_LUT_INVALID`，无效调节配置继续抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。失败时不返回部分帧。
- 零 `pubspec.yaml` 改动、零新增 `dart:io`、零 UI/文案/Widget Key/布局改动；`studio_document` 不导入 `studio_color_hdr`。

## 5. 诚实边界与既有测试

- 片段自身调色是快照创建时冻结的配置（`program_compositor_contract.dart:136-138`），`_gradeClipRgba` 无时间参数。本切片计算并校验每级局部时间，但**不新增**片段调色关键帧插值；随时间变化的是根调节层的强度曲线。若需片段调色逐帧动画，另立切片。
- 内部序列带不透明背景是常见配置。即使只有一个内容层，只要内层带背景且路径自身有调色，本切片也会拒绝；此时创作者需移除内部背景，或只使用根上轨调节层。
- 要求覆盖采样会改变仅实现 `previewDocumentAt` 的外部调用方行为；这种调用方在新增调色时收到明确错误。
- 只声明桌面/SDK 的 `S1ProgramCompositor` 预览与 `encodeS1ProgramFrameSequence` 离线导出在编码前 RGBA 一致；不声明 Web、多层嵌套或有损 MP4 编码后逐字节一致。
- 全仓测试中断言 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 的文件仅以下 5 个；另查嵌套与调色相关测试，未发现使用其他写法断言同一放宽场景的用例。

| 文件与行号 | 当前断言 | 本 4/4 规划内处理 |
| --- | --- | --- |
| `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart:176-217`，异常码在 :209-212 | 父复合片段 `nest-1` 或叶子 `leaf-v1` 的 `saturation: 1.25` 在采样前被拒，`previewCalls == 0` | **更新**：增加覆盖采样回调，两个目标分别断言调色结果。另加多叶子用例，保留采样前抛 `N` 且采样次数为 0 的断言 |
| `packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart:816-837`，码在 :831-834 | 调节层 `lift: 1.0` 直接挂在复合片段 `clip-nested` 上 | **不改** |
| `packages/studio_sdk/test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart:1021-1045`，码在 :1039-1042 | 调节层 `lift: 0.0` 加 `creativeLut: warm` 直接挂在 `clip-nested` 上 | **不改** |
| `packages/studio_sdk/test/preview_export_consistency/clip_preserve_pitch_program_audio_pec_20261231_test.dart:1259-1277`，码在 :1272 | 嵌套音频 speedCurve | **不改** |
| `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart:1541-1551`，码在 :1549 | 嵌套音频倒放 | **不改** |

## 6. 验收测试

新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`：

- **T1**：分别在叶子、外层复合片段及两者同时设置 LUT、色轮、HSL、曲线；与按顺序直接调用既有调色函数的结果 0-LSB 一致。使用不可交换的两组调色，证明反向顺序结果不同。
- **T2**：三层递归复合片段，根起点与各层 `sourceRange.start` 非零，24/29.97 fps；验证每级局部时间及半开区间起止边界。
- **T3**：单轨黑背景、单轨非黑背景、多轨底轨与多轨上轨复合片段；半透明像素 Alpha 不变，全透明像素与根画布留边不被路径调色改变，透明度只应用一次。
- **T4**：两个根上轨调节层叠加，带强度曲线；位于复合片段下方的调节层不影响它；禁用或恒等调节层不改变结果。
- **T5**：§4 每类拒绝至少一例，包括多层、内部背景、内部调节层、直接附加调节层、蒙版、动效、各类变速、转场、历史快照、缺少覆盖采样、无效 LUT；预检拒绝时采样次数为 0。
- **T6**：`S1ProgramCompositor` 与 `encodeS1ProgramFrameSequence` 输出 0-LSB 一致；无新调色或恒等调色的工程与原输出一致。
- **T7 回归**：§5 五份测试；`packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`、`group_b_i007_step4_nest_keyframe_sdk_20261230_test.dart`；`packages/studio_document/test/nle/compound/`；`packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart`、`group_b_pec_native_transition_adjustment_layer_20261231_test.dart`；`packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`；Web 嵌套导出守卫。运行 `dart analyze` / `flutter analyze`，要求 0 新增问题。

### 6.1 新增测试的判定细节

- 断言错误时同时检查 `StudioException.code` 与 `path`，避免仅因其他异常而误判通过。
- T2 同时覆盖同一子序列被两个根复合片段复用的情形：共享叶子按相同配置处理，两个外层复合片段各自使用自己的调色与局部时间。
- T4 覆盖调节层强度为 0、透明度为 0，以及强度为 0 但 LUT 无效的情形；最后一种必须抛 `CLIP_COLOR_GRADE_LUT_INVALID`。
- T5 覆盖内部叶子在当前帧之前或之后活动的情形：不活动的内部片段不影响当前帧的层数统计。
- T6 使用相同的冻结快照分别驱动预览与导出，比较宽度、高度和全部 RGBA 字节。

## 7. 文件边界与发布

- 回滚：还原本切片涉及的实现与测试文件即可；文档格式与快照格式不变，无需迁移工程。
- 允许修改：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`。
- 允许新增：`packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`。
- 允许更新的既有测试：**仅** `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart:176-217`。§5 其余四份测试全部保持不变；回归若暴露其他既有测试冲突，停止并提交修订规划复审。
- 4/4 同意后才编码。按规范登记并在完成后更新 `HANDOFF.md` 属于独立的接力台账更新，须保留另一账号内容。验证通过后仅推送 `feat/studio-foundation-20261125`，不合入 `main`。
- 后续切片：内部调节层、多层复合片段调色、复合片段转场、内部背景下的逐层调色、Web 导出。
