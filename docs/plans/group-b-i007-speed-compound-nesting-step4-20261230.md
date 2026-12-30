# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 4 — 嵌套片段关键帧透明度与二维变换渲染投影（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
  - Step 3：`docs/plans/group-b-i007-speed-compound-nesting-step3-20261230-r2.md`（已落地 `4d03e307`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `4d03e307f2795552c609e3a6591e98e77f231aca`。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层投影、关键帧插值合成与 SDK 纯 Dart 离屏像素合成均可在本机实测；不宣称原生 MP4 像素编码或真机播放验收。

---

## 一、现状核查（按 `4d03e307` 只读审计）

1. **文档准入已放行但渲染投影一刀切拒绝**：
   - `DOC/local_admission.dart:351` 对视频轨嵌套片段已调用 `clipOpacityQ16(d, c)`，允许嵌套片段携带 `opacity` / `transform2d` 关键帧。
   - 然而 `DOC/nest_render_projection.dart:413-420`（`_validateVideoNestEffects`）对任意 `opacity` 或 `transform2d` 上 `keyframes.isNotEmpty` 统一抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_CLIP_EFFECT_UNSUPPORTED`），静态读取 `_staticOpacityQ16ForNestClip`（`:428-445`）与 `_staticTransform2dForNestClip`（`:447-469`）也不接收 `localTime`。
   - 这导致剪映高频场景「给整段复合片段做淡入淡出、整体缩放推拉或位移动画」在预览、播放与导出时全部报错。
2. **基础能力已完备**：
   - `DOC/effect_registry.dart` 已提供 `validatedOpacityPoints` / `opacityValueAt`（`:1-65`）与 `validatedTransformPoints` / `transformValueAt`（`:275-360`）；
   - `DOC/nest_render_projection.dart:833` 已计算每层嵌套片段的本地时间 `localTime = seqTime - clipStart`（内层嵌套自动继承外层 `timeMap` / `speedCurve` 重映射后的 `seqTime`）；
   - Step 3 已交付 `NestedOpacityGroup`（按完整路径键 `groupKey`）与 `composeNestedRgbaLayerStack`，可直接承接逐帧变化的 `parentOpacityQ16 < 65536` 多层离屏合成。
   - 既有 Step 2 测试中 `NEST_CLIP_EFFECT_UNSUPPORTED` 仅测 `colorBasic` 光栅效果（`group_b_i007_step2_nest_render_projection_20261230_test.dart:563`），与放行 `opacity`/`transform2d` 关键帧零冲突。

---

## 二、范围与非目标

### 本切片范围（Step 4：嵌套片段关键帧 `opacity` 与 `transform2d` 渲染投影）
1. **放行并严格校验嵌套片段的 `opacity` 与 `transform2d` 关键帧**：
   - `_validateVideoNestEffects`（`DOC/nest_render_projection.dart:405-426`）不再因 `keyframes.isNotEmpty` 拒绝 `opacity` / `transform2d`；
   - 改为复用 `DOC/effect_registry.dart` 的 `validatedOpacityPoints(e, clip)`（含 `OPACITY_RANGE`、`OPACITY_KEYFRAME_LIMIT`、范围/单调性/缓动校验）与 `validatedTransformPoints(e, clip)`（含 `validateTransform2d`、`TRANSFORM_KEYFRAME_LIMIT`、参数名/缓动/范围校验）；
   - 校验每条关键帧的 `localTime` 必须落在**所属序列**（`owningSequence['frameRate']`，兼容子序列与根序列帧率不同的场景）的帧网格上，否则抛 `KEYFRAME_NOT_ON_FRAME`；
   - 若同一嵌套片段同时挂载多条 `opacity` 或多条 `transform2d`，显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_CLIP_EFFECT_UNSUPPORTED`），防止静默丢弃后一条效果。
2. **逐帧采样与跨层合成**：
   - 将 `_staticOpacityQ16ForNestClip` / `_staticTransform2dForNestClip` 升级为按 `localTime` 采样的 `_opacityQ16ForNestClipAt(clip, effectsById, owningFrameRate, localTime)` 与 `_transform2dForNestClipAt(clip, effectsById, owningFrameRate, localTime)`（静态无关键帧时退化为与 Step 2/3 逐位一致的结果）；
   - 视频渲染投影（`DOC/nest_render_projection.dart:889-900`）传入 `localTime = seqTime - clipStart`：
     - 外层关键帧 `opacity` 与内层 `opacity` / 叶层 `opacity` 按既有规则合成：当 `subLayers.length > 1 && parentOpacityQ16 < 65536` 时，若 `allowOffscreenGroupOpacity == true` 按该帧采样值压入 `NestedOpacityGroup(groupKey: pathIds.join('/'), clipId: clipId, opacityQ16: parentOpacityQ16)`，若 `allowOffscreenGroupOpacity == false` 保持抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；当某帧采样值为 `65536`（100%）时该帧不建多余离屏组；
     - 外层关键帧 `transform2d` 与内层/叶层 `transform2d` 经既有 `composeTransform2d` 逐帧合成（产生切变时仍抛 `NEST_TRANSFORM_SHEAR`）；
     - 若外层嵌套带 `speedCurve` 或 `timeMap`（如 2x 变速），内层嵌套片段的 `localTime` 自动按重映射后的 `childTime` 求值。
3. **导出资产叶 `hasEffects` 准确标记**：
   - `ResolvedNestedExportLeaf` 新增可选 `this.hasAnimatedParentEffects = false`，`hasEffects` 计入 `|| hasAnimatedParentEffects`；
   - `resolveNestedExportAssetRefs`（`DOC/nest_render_projection.dart:1380-1465`）在任意祖先嵌套片段存在已启用且 `keyframes.isNotEmpty` 的 `opacity` 或 `transform2d` 时将 `hasAnimatedParentEffects` 置 `true`（即使在 `t = 0` 时采样值恰为 `1.0` 或单位矩阵，也保证 `adoptPreservedResources` 不误判为无视觉效果）。

### 非目标（留给后续切片）
- 不开放嵌套片段自身光栅/调色/遮罩效果（`colorBasic` 等仍抛 `NEST_CLIP_EFFECT_UNSUPPORTED`）、快照级效果（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）、切变（`NEST_TRANSFORM_SHEAR`）或嵌套音频变速曲线/增益自动化（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）。
- 不修改 `apps/studio_web/lib/wasm_program_compositor.dart`（Web 保持单层可随逐帧 `opacityQ16` 正常投影、多层仍诚实拒 `WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED`、背景非单位变换仍拒 `WEB_WASM_PREVIEW_NEST_BACKGROUND_TRANSFORM_UNSUPPORTED`）。
- 不修改 `SDK/studio_sdk.dart`、`local_admission.dart`、`effect_registry.dart`、schema、`u3` 白名单或任何既有测试文件。
- 不翻转诚实门 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。

---

## 三、目标设计

### 3.1 `DOC/nest_render_projection.dart`
1. **校验函数 `_validateVideoNestEffects(Map<String, dynamic> d, Map clip, Map<String, Map<String, dynamic>> effectsById, {required FrameRate owningFrameRate})`**：
   - 保持 `_allowedVideoNestEffects = {'opacity', 'transform2d', 'studio.fx/speedCurve'}`；
   - 统计 `opacityCount` 与 `transformCount`，任一 `> 1` 抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED')`；
   - 对 `opacity`：调用 `validatedOpacityPoints(e, clip)`，逐点检查 `owningFrameRate.quantize(t, Rounding.tiesToEven) == t`（不满足抛 `KEYFRAME_NOT_ON_FRAME`）；
   - 对 `transform2d`：若 `e['enabled'] != false`，调用 `validatedTransformPoints(e, clip)`，逐点检查 `owningFrameRate.quantize(t, Rounding.tiesToEven) == t`（不满足抛 `KEYFRAME_NOT_ON_FRAME`）；
   - 在 `validateNestedClipForRender`（构造期）、`resolveNestedVideoLayersAt`（逐帧期）与 `resolveNestedExportAssetRefs`（导出期）三处统一传入当前所属序列的 `FrameRate`（顶层为根序列帧率，递归进入子序列时为 `childSeq['frameRate']`）。
2. **逐帧求值函数**：
   - `_opacityQ16ForNestClipAt(Map clip, Map<String, Map<String, dynamic>> effectsById, Q localTime)`：找到 `type == 'opacity'` 效果，若 `enabled == false` 返回 `65536`；否则调用 `opacityValueAt(e, localTime, points: List<Map>.from(e['keyframes']))` 并 `(value * 65536).round().clamp(0, 65536)`；
   - `_transform2dForNestClipAt(Map clip, Map<String, Map<String, dynamic>> effectsById, Q localTime)`：找到 `type == 'transform2d'` 效果，若 `enabled == false` 返回 `null`；否则按 `identityTransform2d.keys` 调用 `transformValueAt(e, k, localTime, points: List<Map>.from(e['keyframes']))`，`validateTransform2d(p)` 后若全等于单位矩阵返回 `null`，否则返回 `p`。
3. **导出叶标记 `ResolvedNestedExportLeaf`**：
   - 新增 `final bool hasAnimatedParentEffects;`（默认 `false`）；
   - `bool get hasEffects => opacityQ16 != 65536 || transform2d != null || (rasterEffects != null && rasterEffects!.isNotEmpty) || hasAnimatedParentEffects;`；
   - `resolveNestedExportAssetRefs` 中 `walkNestClip` 透传 `bool parentHasAnimatedEffects`，并以 `Q.of(0)` 计算静态基线 `clipOpacity` / `clipTransform`，同时若当前 `clip` 含已启用且 `keyframes.isNotEmpty` 的 `opacity` 或 `transform2d`，则令 `nextHasAnimated = true`。

### 3.2 `SDK` 纯 Dart 像素验证（不改 `SDK` 产品代码）
- `composeNestedRgbaLayerStack` 与 `TimelineVideoGraph(..., allowOffscreenGroupOpacity: true)` 在 Step 3 已完全接通 `groupStack` 与 `transform2d`，本切片零改动 `SDK` 产品文件，仅在 `SDKTEST` 新增纯 Dart 逐帧离屏合成验证（覆盖淡入淡出关键帧在 `t=0` / 中间帧 / 尾帧的精确像素值）。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`
2. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step4_nest_keyframe_opacity_transform_20261230_test.dart`（覆盖 T1–T5）
3. 新增 `packages/studio_sdk/test/group_b_i007_step4_nest_keyframe_sdk_20261230_test.dart`（覆盖 T6）

既有测试文件与 `SDK` / `Web` 产品文件一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T7）

- **T1（嵌套关键帧 `opacity` 逐帧投影与离屏组透明度）**：复合片段挂 `opacity` 关键帧（0s→`0.0`、1s→`0.5`、2s→`1.0`）：
  - 单层子序列：验证 0s / 0.5s / 1s / 2s 的 `opacityQ16` 精确为 `0` / `16384` / `32768` / `65536` 且 `groupStack.isEmpty`；
  - 多层子序列（背景 + 叶）：`allowOffscreenGroupOpacity: true` 时在 1s 输出 `groupStack = [NestedOpacityGroup(groupKey: 'nest-1', clipId: 'nest-1', opacityQ16: 32768)]`，在 2s（100%）不建多余组（`groupStack.isEmpty`）；`allowOffscreenGroupOpacity: false` 在 1s 仍抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`。
- **T2（嵌套关键帧 `transform2d` 逐帧合成与切变拒绝）**：复合片段挂 `transform2d` 关键帧（`tx` / `sx` / `sy` 线性插值），与子叶层自身 `transform2d` 经 `composeTransform2d` 逐帧精确合成；在旋转+非等比缩放导致切变的帧抛 `NEST_TRANSFORM_SHEAR`。
- **T3（外层变速/变速曲线 × 内层嵌套关键帧 + 历史引脚组合）**：外层 2x 变速包裹带关键帧 `opacity` 的内层嵌套，验证外层 `t = 0.5s` 精确采样到内层 `localTime = 1.0s` 的关键帧值；同步验证历史引脚嵌套带关键帧 `opacity`/`transform2d` 正常工作且输入 `ProjectDocument` 哈希零变化。
- **T4（校验边界与错误码）**：非帧网格关键帧抛 `KEYFRAME_NOT_ON_FRAME`（含子序列帧率与根序列不同场景）；越界/超限抛 `OPACITY_RANGE` / `OPACITY_KEYFRAME_LIMIT` / `TRANSFORM_KEYFRAME_LIMIT`；重复 `opacity` 或重复 `transform2d` 抛 `NEST_CLIP_EFFECT_UNSUPPORTED`；`colorBasic` 等光栅效果仍抛 `NEST_CLIP_EFFECT_UNSUPPORTED`；`enabled: false` 时退回 100% / 单位矩阵。
- **T5（导出叶 `hasEffects` 与零漏检）**：复合片段挂 `opacity` 关键帧（`t = 0` 为 `1.0`、`t = 1s` 为 `0.5`）或 `transform2d` 关键帧（`t = 0` 为单位矩阵、`t = 1s` 为缩放 `0.5`），`resolveNestedExportAssetRefs` 产出的叶 `hasAnimatedParentEffects == true` 且 `hasEffects == true`。
- **T6（SDK 纯 Dart 逐帧离屏像素淡入淡出）**：在 `SDKTEST` 用 `TimelineVideoGraph(..., allowOffscreenGroupOpacity: true)` 对两层不透明复合片段（红底 + 蓝叶）的 0→1 淡入关键帧在 `t = 0s`、`1s`（50%）、`2s`（100%）采样并经 `composeNestedRgbaLayerStack` 合成到不透明黑底，验证像素精确为 `[0, 0, 0, 255]`、`[0, 0, 128, 255]`（精确 50%，非 75%）、`[0, 0, 255, 255]`。
- **T7（全量回归、诚实门与静态检查）**：原样重跑 `packages/studio_document/test/nle/compound/`、`packages/studio_document/test/preview_export_consistency/`、`packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`、`u3` 守卫（0 新增违规）；`flutter analyze` 对全部 3 个文件 0 问题；`studio_document` 零 `dart:io`；诚实门保持不变。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读审计并起草规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生端到端 MP4 像素编码或真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
