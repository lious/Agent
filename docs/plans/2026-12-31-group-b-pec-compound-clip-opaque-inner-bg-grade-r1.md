# 组 B #1（PEC）：默认非透明内部背景的单层复合片段调色（R1）

- 基线：`feat/studio-foundation-20261125` @ `8f424907e2f492be4341e34b0b5439c446d44217`；
  `main` @ `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。仅规划，字幕导出、音频、跨端、美术设计 **4/4 审核同意后**才编码。
- 缩写：`FS` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`；
  `NP` = `packages/studio_document/lib/nest_render_projection.dart`；
  `N` = `UNSUPPORTED_EDIT_TECHNIQUE / NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。

## 1. 问题与商业价值
- `packages/studio_nle_ops/lib/src/editorial_apply.dart:600-607` 创建复合片段时克隆父序列，内部背景通常为默认不透明黑 `[0,0,0,1]`。
  `NP:1294-1313` 对任意 `alpha > 0` 生成背景层，`FS:1813-1814` 因此拒绝所有带路径调色的新建复合片段。
- `c53f1f69` 已把可达内部叶子配置传入产品预览与导出快照。本切片补齐渲染：用户先调色再建复合片段，或对默认复合片段调色，桌面预览与导出直接可用，无需改动工程背景。

## 2. 现状与改动范围
- 准入：单轨 `FS:317-330`，多轨 `FS:1954-1994`（`FS:2197`，任何轨道采样前统一预检），共用 `_admitCompoundGradeTrack`（`FS:1755-1862`）。
- 采样与调色：单轨 `FS:379-416`，多轨 `FS:2451-2510`，均调用 `previewLayerDocumentAt` 与 `FS:1740-1751` 的 `_gradeCompoundPathRgba`，根合成使用透明路径的合并透明度。
- 现有采样器若收到非透明背景，会在 `studio_sdk.dart:3848-3865` 进入 `_composeNestedVideoLayers`，把背景与叶子预先合并；`FS` 无法从合并结果分离叶子。
  半透明内部背景在该处还会因 `parseOpaqueSequenceBackgroundRgba` 返回 null 而回退为黑底（`studio_sdk.dart:3951-3954`）。
- `FS:2109-2137` 的 `_stackOverBackground` 只用于不透明根背景，不能用于半透明内部背景。
- 实现只改 `FS`，新增 1 份单测，按 §5 同步 3 份既有测试。产品快照、`studio_document`、UI、Web 均不改实现。

## 3. 设计
### 3.1 准入判定（采样前）
1. 保留既有转场、深度、同源、时间检查。内容层 `content = nested.where((l) => !l.isBackground)`；
  有内容时恰好 1 层且 `pathClipIds == [outer, leaf]`（`length == 2`），背景层恰好 1 层且 `pathClipIds == [outer]`。所有层必须属于同一个外层复合片段。
2. 仅当 `pathGrade && hasInnerBackground` 进入新路径，替换 `FS:1814`。内部背景 `alpha == 0` 的透明路径保持逐字节不变；无路径调色、仅有根上轨调节层时保持既有行为。
3. 新路径若 `childSeq == null`、背景层数量不为 1，或存在 `sourceDocumentJson != null`，抛 `N`。
  读取 `raw = childSeq['backgroundRGBA']`，必须为 4 个有限数且各分量在 [0,1]，并与背景层 `backgroundRGBA` 一致，否则抛 `N`；保留畸形背景的既有解析错误。
4. 保留效果、内部调节层与 LUT 预检；多轨全部轨道在任何采样前完成。
  所有新路径（含空档）仍要求 `previewLayerDocumentAt != null`，否则抛 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。
5. 将 `_admitCompoundGradeTrack` 与两处局部变量的记录类型集中扩展，保存：`compoundId`、`leafId`、可选的内部背景字节、`leafOpacityQ16`、`outerOpacityQ16`、`childSeqId`。
  多轨预检保存的计划直接复用到渲染，不重新读取实时文档。

### 3.2 独立计算内外透明度与变换
- `L[0] = fps.quantize(time, Rounding.floor) - outer.timelineRange.start`；
  `L[1] = outer.sourceRange.start + L[0] - leaf.timelineRange.start`，沿用现有精确 `Q` 校验（`FS:1816-1848`）。
  背景层的 `leafLocalTime == 0` 不参与叶子时间比对。
- 实际透明度不是固定的乘积：`NP:1356-1401` 在外层 `opacity < 65536` 且同时有背景和叶子时，把外层透明度放入 `groupStack`，叶子层 `opacityQ16` 只剩叶子自身值；
  空档时背景层的 `opacityQ16` 才是外层值。外层透明度为 1 时也不保证可反推。因此新路径**不除、不拆分** `point.opacityQ16` 或内容层 `opacityQ16`。
- 叶子：`oL = clipOpacityQ16(docJson, leafClip, L[1])`（`studio_document/lib/effect_registry.dart:9-25`）。无内容时不求值。
- 外层：严格复现私有 `_opacityQ16ForNestClipAt`（`NP:453-468`），使用已导出的 `validatedOpacityPoints` 与 `opacityValueAt`：按外层 `effectIds` 顺序找第一个 `opacity` 效果；
  无效果或 `enabled == false` → `oO = 65536`；
  否则 `oO = (opacityValueAt(e, L[0], points: points) * 65536.0).round().clamp(0, 65536)`。两者均支持既有关键帧，每个交付帧独立求值；
  重复或非法效果由既有校验拒绝。
- 叶子的文档 `transform2d`（含关键帧）由原生覆盖采样烘入叶子像素，允许。
  新路径的**外层**若有启用且非恒等的 `transform2d`，或外层启用的 `transform2d` 含任何关键帧，整个内部画布（含背景）都需要随之变换；本切片不做该重采样，采样前抛 `N`。
  外层无变换、禁用变换或静态恒等变换放行。透明路径的变换行为不变。

### 3.3 Step 1：纯叶子采样
- 单轨取当前 `doc`，多轨取当前轨的 `previewDoc`，深拷贝其 JSON。
  只把 `sequences` 中 `id == childSeqId` 的子序列 `backgroundRGBA` 改为 `[0,0,0,0]`，重建 `ProjectDocument`，以原根时间 `time` 调用唯一的 `previewLayerDocumentAt!(copy, time)`。
- 核实依据：副本只剩一个叶子层，`studio_sdk.dart:3866-3914` 走单层覆盖采样，返回直通 BT.709 RGB + 几何覆盖 alpha（含静止图 alpha 与既有变换）；
  `studio_sdk.dart:1170-1195` 不向原生覆盖采样传 `opacityQ16`。因此得到的 `X0` 不含内部背景，也未乘片段透明度。不构造独立单叶子文档，避免丢失外层时间映射、根画布和片段 ID。
- 不修改原文档、实时文档或冻结导出文档；多轨必须使用当前轨的单轨副本。缺失采样器不回退 `previewDocumentAt`。

### 3.4 Step 2–4：内部像素数学
1. **Step 2**：`X1 = G'[leaf](X0)`，复用 `_gradeCompoundPathClipRgba`（`FS:1719-1737`）。
  `G'` 先执行原调色（无效 LUT 即使全透明也抛错），再恢复输入中 `alpha == 0` 的原始像素。无调色或恒等调色保持原值。若叶子透明度为 0，仍执行调色校验。
2. **适配输出画布**：`(W,H)` 单轨为 `(graph.previewWidth, graph.previewHeight)`，多轨为根画布 `(width,height)`。
  `X2 = X1`，尺寸不同时 `X2 = fitProgramRgbaIntoOutput(..., padAlpha: 0)`；适配后新增的 `alpha == 0` 留边清为 `[0,0,0,0]`。
  尺寸或字节长度不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`。内部背景必须在适配之后铺满整个输出画布，保证根画布上的留边也显示内部背景（与现有嵌套合成铺满背景一致）。
3. **背景量化**：`NP:1294-1313` 只保存浮点背景。
  四个分量统一采用 `studio_document/lib/s5_video_track_stack.dart:57-70` 的 `B[c] = (raw[c] * 255.0).round().clamp(0,255)`，不调用会拒绝半透明背景的 `parseOpaqueSequenceBackgroundRgba`。
  新建纯背景画布 `D`。若正 alpha 量化为 0，`D = [0,0,0,0]`。
4. **Step 3**：叶子透明度只乘一次：`S = copy(X2)`，`S.a = oL == 65536 ? X2.a : ((X2.a * oL) + 32768) >> 16`，RGB 不变。
  然后调用现有 `_composeStraightAlphaOverRgba(D, S)`（`FS:63-98`），即直通 alpha 的编码 RGB 空间 Porter-Duff over：
   - `S.a == 0` → 保留 `D`；`S.a == 255` → 取 `S`；`D.a == 0` → 取 `S`；
   - 否则 `sa = S.a/255`，`da = D.a/255`，`ao = sa + da*(1-sa)`；
`I.rgb = round((S.rgb*sa + D.rgb*da*(1-sa))/ao)`，`I.a = round(ao*255)`，均限制在 [0,255]。
   - 半透明叶子会透出内部背景，叶子透明度为 0 时只剩内部背景。
5. **Step 4**：`O = G'[outer](I)`。调色对象是合并后的整张内部画面；`I.a == 0` 的像素恢复原值。不把内部背景的透明度额外乘入外层。

### 3.5 Step 5：根合成与根调节层
- 单轨 `FS:409-414` 以 `opacityQ16: oO` 调用 `_stackOverBackground`；多轨 `FS:2553` 以同一 `oO` 加入轨道栈。
  仅在此处应用一次外层透明度，沿用根栈既有线性光合成；不再使用内容层或 `point` 的透明度，也不在像素中预乘外层透明度。
- 新路径完成后跳过重复的调色与重复适配；多轨不得因 `point.assetId` 进入其他适配分支。根上轨纯调色调节层继续按 `FS:2423-2447` 从下到上作用于根合成结果。
- 示例：纯叶子调色后 RGB 为 200、alpha 255，内部黑底，`oL = oO = 32768`，外层恒等：内部 RGB 约为 100、alpha 255，再以 0.5 合成到根画面。外层为 0 时最终只显示根画面。

### 3.6 内部空档
- `content.isEmpty` 且存在唯一背景层、外层带调色时进入新路径（背景层 `isGap == false`，见 `timeline_graph.dart:85`，因此 `FS:2253` 不会跳过）。
  其他情况下若外层片外的根空档，保持原行为。
- 不解码、不调用任何采样回调；直接填充 `D`，计算 `O = G'[outer](D)`，再按 Step 5 乘一次 `oO`。不对外层调色前不存在的叶子应用 `G[leaf]`。外层以外的根空档不会生成内部背景。
- 若父复合片段映射时间超出子序列范围，而投影仍生成背景层，按同样空档处理。

### 3.7 一致性
- 预览与导出共用上述纯 Dart 函数；只用同一份输入文档、快照和交付帧时间。导出继续使用冻结文档。内部计算不依赖平台、GPU 或缓存状态。

## 4. 继续 Fail-Closed 的边界
- 多个内容层、`pathClipIds.length > 2` 或不符合 §3.1 的路径长度、蒙版/运动、重定时/倒放/定格/变速、内部或路径上启用的调节层，均在采样前抛 `N`；
  嵌套转场及受影响的根调节层转场保持 `NEST_TRANSITION_UNSUPPORTED`。
- `sourceDocumentJson != null` 且有路径调色继续抛 `N`。缺少 `previewLayerDocumentAt` 抛 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。
  无效 LUT 保持既有 `CLIP_COLOR_GRADE_LUT_INVALID`，在采样前校验。透明度与变换的既有文档错误原样抛出。
- 不触碰 `nestRuntimeOpened`、`SPEED_NEST_RUNTIME_CLOSED` 或任何诚实锁。失败不返回部分帧，不丢弃效果后继续渲染。
- Web 零改动：有路径调色仍报 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`；无路径调色、仅根上轨调节层仍走 `sm_preview` 回退 + 调节层；
  Web WASM 预览中内部非透明背景加内容仍报 `WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED`；
  Web 导出保持 `WEB_WASM_EXPORT_NEST_UNSUPPORTED`，字幕保持 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`。

## 5. 既有测试与诚实边界
### 5.1 仅更新以下 3 个既有拒绝测试（共 6 处断言）
1. `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart:238-263`，循环 `for (final targetId in ['nest-1','leaf-v1'])`（原共享夹具 `[0,0,0,1]`）。
  改为对两个目标断言精确的内部合成调色像素，并断言采样副本的子序列背景为透明。保留第 178 行用例中的透明成功部分和 `265+` 多叶子拒绝部分，更新用例名称及后续计数断言；不改第 12–14 行共享夹具。
2. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart:1167-1172`，T5 的 3 处 `expectReject`：`1169` 单轨、`1170` 仅叶子调色、`1171` 多轨。
  三处均改为按 §3 计算期望像素，并断言预览与导出逐字节一致。
3. `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart:1442-1452`，T5 第 `1451` 行 `await _rejectBoth(p, snaps)`。
  保留默认背景与快照透传断言，改为分别渲染预览快照和冻结导出快照，断言精确内部合成结果及两者 0-LSB 一致。

- 核对上述三文件及其他检索到 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 的测试，未发现其他专门断言默认 `[0,0,0,1]` 内部背景拒绝调色的用例。产品测试回调若要如实模拟分离采样，须根据收到的副本文档返回未合并的叶子；不能返回已压入背景的像素。
- 其余拒绝测试、透明内部背景测试保持不变。若回归中出现其他受影响的既有测试，停止并提交修订规划，不擅自扩大修改范围。

### 5.2 诚实边界
- 0-LSB 仅指桌面/SDK 中上述准入范围内，`S1ProgramCompositor` 预览与 `encodeS1ProgramFrameSequence` 编码前 RGBA 的宽、高和全部字节一致；
  不保证 Web 或有损 MP4 编码后一致。
- 内部合成采用现有嵌套合成的编码 RGB 空间，根合成采用现有线性光空间，两级在各自边界量化为 8 位。内部背景铺满根输出画布，不单独按子序列画布内缩。
- 无路径调色的复合片段、不经新路径的半透明背景仍保持既有渲染（包括 §2 所述旧回退），本切片不改。外层非恒等变换、多叶子和递归嵌套仍不支持。
- 音频、`clipAudioGainCurvesByClipId`、音频重定时拒绝、字幕裁切与烧录均不变。

## 6. 验收测试
新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`。
采样回调按真实覆盖采样语义：传入透明副本才返回纯叶子，返回值不预乘片段透明度；若收到非透明内部背景则返回已合并画面，使错误实现失败。
- **T1 默认背景与顺序**：默认 `[0,0,0,1]` 及彩色不透明 `[r,g,b,1]`；分别仅叶子、仅外层、两者调色，使用不可交换的两个调色；单轨与多轨均与独立计算的逐步期望值一致，并与错误顺序不同。
  断言采样副本仅目标子序列背景改变，原文档未变，`previewDocumentAt` 未被调用。
- **T2 半透明与留边**：内部背景 `a = 0.5`、极小正 alpha；叶子含带 alpha 的像素及透明留边，叶子使用会污染透明像素的 LUT；跨尺寸适配 `padAlpha: 0` 后留边显示内部背景。
  `[0,0,0,0]` 与旧透明路径逐字节一致。
- **T3 透明度拆分**：叶子与外层透明度组合 `{0, 0.5, 1} × {0, 0.5, 1}`；另测 24 fps 与 29.97 fps 下内外关键帧在各自局部时间求值。断言不重复相乘、不丢失任一透明度。
- **T4 空档与根调节层**：内部空档采样次数为 0，输出外层调色后的内部背景，覆盖外层 0、0.5、1；外层片外显示根背景。两个根上轨纯调色调节层按顺序作用。
- **T5 Fail-Closed**：§4 每一类及外层非恒等/关键帧变换，单轨和多轨均验证错误码及所有采样回调次数为 0；把不支持的复合片段放在第二条轨道，验证第一条轨道也不采样。
- **T6 预览/导出一致性**：T1–T4 全部走真实预览与导出帧源入口，编码前宽、高、RGBA 逐字节相同；导出期间修改实时文档不影响冻结导出。§5.1 第 3 项验证产品端到端默认复合片段。
- **T7 回归**：§5 三份测试、I-007 step2/3/4、PEC 调色与调节层回归、`packages/studio_document/test/nle/compound/`、`packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（12/12）、Web 嵌套导出守卫；
  运行 `dart analyze` / `flutter analyze`，0 新增问题。

## 7. 文件边界与发布
- 允许文件仅 5 个：`FS`；§6 新增测试；§5.1 列出的 3 个既有测试。复用 `studio_document`、`studio_interchange` 已有导出，不新增依赖。
- 零 `pubspec.yaml`、零新增 `dart:io`、零 UI / 文案 / Widget Key / 布局、零 Web、零 C++、零音频与字幕改动。
- 编码和上传前 `git fetch`，核对 `docs/plans/HANDOFF.md` 活跃认领及远端并发提交；重叠文件先合并并重新验证，不覆盖。
  仅提交到 `feat/studio-foundation-20261125`，不合入 `main`。
- 后续切片：外层非恒等变换下的内部背景重采样、多叶子、递归多层复合片段、内部调节层与 Web 支持。
