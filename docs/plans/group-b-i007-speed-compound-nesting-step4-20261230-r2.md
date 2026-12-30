# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 4 — 嵌套片段关键帧透明度与二维变换渲染投影（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2（已闭合四方 R1 全部必改项与非阻塞校准），待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
  - Step 3：`docs/plans/group-b-i007-speed-compound-nesting-step3-20261230-r2.md`（已落地 `4d03e307`）
  - Step 4 R1：`docs/plans/group-b-i007-speed-compound-nesting-step4-20261230.md`（`03b3a4bf`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `03b3a4bf14c267227ca268de8c41f9bc1a3b8e4a`（产品代码与 `4d03e307f2795552c609e3a6591e98e77f231aca` 一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层投影、关键帧插值合成与 SDK 纯 Dart 离屏像素合成均可在本机实测；不宣称原生 MP4 像素编码或真机播放验收。

---

## 一、R1 四方意见闭合对照表

1. **乱序关键帧排序（美术设计提醒、字幕导出 #1、跨端 #1）**：`_opacityQ16ForNestClipAt` 与 `_transform2dForNestClipAt` 一律传入已排序的 `points: validatedOpacityPoints(e, clip)` 与 `points: validatedTransformPoints(e, clip)`（绝不传未排序的原始 `e['keyframes']`）；T1 补乱序关键帧（如 `[2s→1.0, 0s→0.0]`）回归断言。
2. **帧网格校验与既有准入规则统一（字幕导出 #2、跨端 #2）**：取消 R1“兼容子序列与根序列异帧率”的额外承诺，保持 `DOC/local_admission.dart`（`:354`）与 `DOC/effect_registry.dart`（`:15-21, 290-296`）零改动；`_validateVideoNestEffects` 与叶片段准入保持完全一致——按当前文档根序列帧率 `curDoc['sequences'][0]['frameRate']` 校验 `KEYFRAME_NOT_ON_FRAME`（历史引脚快照内按快照 `snapJson['sequences'][0]['frameRate']`），并明确写明异帧率下嵌套与叶片段关键帧均须对齐该文档根序列帧网格。T4 经 `TimelineVideoGraph` 实测合法与非帧网格正反两方向。
3. **导出叶去重键纳入 `hasAnimatedParentEffects`（字幕导出提醒、跨端 #3）**：`resolveNestedExportAssetRefs`（`DOC/nest_render_projection.dart:1462-1471`）去重键纳入 `hasAnimatedParentEffects`，防止同根嵌套内共享同一子序列的静态实例排在动画实例前导致 `adoptPreservedResources` 漏检；T5 补双实例共享子序列去重回归测试。
4. **签名、`enabled: false`、行号与边界校准（音频/跨端/字幕导出提醒）**：
   - 全文统一 3 参签名 `_opacityQ16ForNestClipAt(clip, effectsById, localTime)` 与 `_transform2dForNestClipAt(clip, effectsById, localTime)`；
   - 明确 `enabled: false` 语义：重复 `opacity` / `transform2d` 计数包含禁用项（对齐 `admittedClipEffects` `.single`）；禁用 `opacity` 仍执行 `validatedOpacityPoints` + 帧网格校验（对齐 `clipOpacityQ16`）且求值返回 `65536`；禁用 `transform2d` 跳过校验且返回 `null`（对齐 `clipTransform2d:287`）；
   - `ResolvedNestedExportLeaf.hasEffects` 保留原 `rasterEffects != null`；
   - 导出遍历固定在 `t = 0` 合成静态基线变换（中间帧切变仅在逐帧渲染时拒绝）；
   - 行号校准：`_validateVideoNestEffects`（`:396-426`）、`resolveNestedExportAssetRefs`（`:1318-1522`）、`local_admission.dart:354`；T1 片段时长设为 `3s`（`> 2s` 半开区间边界）且单层夹具使用透明背景；T4 重复效果详情 `NEST_CLIP_EFFECT_UNSUPPORTED` 直接调投影函数断言。

---

## 二、范围与非目标

### 本切片范围（Step 4：嵌套片段关键帧 `opacity` 与 `transform2d` 渲染投影）
1. **放行并严格校验嵌套片段的 `opacity` 与 `transform2d` 关键帧**：
   - `_validateVideoNestEffects`（`DOC/nest_render_projection.dart:396-426`）不再因 `keyframes.isNotEmpty` 拒绝 `opacity` / `transform2d`；
   - 复用 `DOC/effect_registry.dart` 的 `validatedOpacityPoints(e, clip)` 与 `validatedTransformPoints(e, clip)`，并按当前文档根序列帧率 `curDoc['sequences'][0]['frameRate']` 校验每条关键帧 `localTime` 落在帧网格上（不满足抛 `KEYFRAME_NOT_ON_FRAME`，与 `clipOpacityQ16` / `clipTransform2d` 及 `local_admission.dart:354` 完全一致）；
   - 同一嵌套片段挂载多条 `opacity` 或多条 `transform2d`（含禁用项）显式抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED')`。
2. **逐帧采样与跨层合成**：
   - 以 `_opacityQ16ForNestClipAt(clip, effectsById, localTime)` 与 `_transform2dForNestClipAt(clip, effectsById, localTime)` 替换原静态读取，在视频投影（`:889-900`）传入 `localTime = seqTime - clipStart`；
   - 多层子序列且该帧采样 `parentOpacityQ16 < 65536` 时：`allowOffscreenGroupOpacity == true` 按该帧采样值压入 `NestedOpacityGroup(groupKey: pathIds.join('/'), clipId: clipId, opacityQ16: parentOpacityQ16)`，`allowOffscreenGroupOpacity == false` 保持抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；该帧采样为 `65536` 时不建多余离屏组；
   - 外层 `speedCurve` / `timeMap` 自动重映射内层 `seqTime`，内层嵌套关键帧随重映射后的 `localTime` 精确求值。
3. **导出资产叶 `hasEffects` 与去重键**：
   - `ResolvedNestedExportLeaf` 新增 `final bool hasAnimatedParentEffects`（默认 `false`），`hasEffects` 保留原 `rasterEffects != null` 并加入 `|| hasAnimatedParentEffects`；
   - `resolveNestedExportAssetRefs`（`:1318-1522`）去重键纳入 `hasAnimatedParentEffects`；静态基线变换按 `t = 0` 合成（中间帧切变在逐帧渲染期拒绝）。

### 非目标（留给后续切片）
- 不开放嵌套片段自身光栅/调色/遮罩效果（`colorBasic` 等仍抛 `NEST_CLIP_EFFECT_UNSUPPORTED`）、快照级效果（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）、切变（`NEST_TRANSFORM_SHEAR`）或嵌套音频变速曲线/增益自动化（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）。
- 不支持异帧率子序列脱离当前文档根序列帧网格的关键帧时间（与既有叶片段准入边界一致）。
- 不修改 `apps/studio_web/lib/wasm_program_compositor.dart`、`SDK/studio_sdk.dart`、`DOC/local_admission.dart`、`DOC/effect_registry.dart`、schema、`u3` 白名单或任何既有测试文件。
- 不翻转诚实门 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。

---

## 三、目标设计

### 3.1 `DOC/nest_render_projection.dart`
1. **校验函数 `_validateVideoNestEffects(Map<String, dynamic> d, Map clip, Map<String, Map<String, dynamic>> effectsById)`**：
   - 保持 `_allowedVideoNestEffects = {'opacity', 'transform2d', 'studio.fx/speedCurve'}`；
   - 取 `final rate = d['sequences'][0]['frameRate']; final fps = FrameRate(rate['n'], rate['d']);`；
   - 统计 `opacityCount` 与 `transformCount`（含禁用项），任一 `> 1` 抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED')`；
   - `type == 'opacity'`：无论是否禁用均调用 `final points = validatedOpacityPoints(e, clip);` 并逐点检查 `fps.quantize(t, Rounding.tiesToEven) == t`（否则抛 `KEYFRAME_NOT_ON_FRAME`）；
   - `type == 'transform2d'`：若 `e['enabled'] != false`，调用 `final points = validatedTransformPoints(e, clip);` 并逐点检查 `fps.quantize(t, Rounding.tiesToEven) == t`（否则抛 `KEYFRAME_NOT_ON_FRAME`）。
2. **逐帧求值函数（3 参）**：
   - `_opacityQ16ForNestClipAt(Map clip, Map<String, Map<String, dynamic>> effectsById, Q localTime)`：找到 `type == 'opacity'` 效果，若 `enabled == false` 返回 `65536`；否则调用 `final points = validatedOpacityPoints(e, clip);` 与 `opacityValueAt(e, localTime, points: points)` 并 `(value * 65536.0).round().clamp(0, 65536)`；
   - `_transform2dForNestClipAt(Map clip, Map<String, Map<String, dynamic>> effectsById, Q localTime)`：找到 `type == 'transform2d'` 效果，若 `enabled == false` 返回 `null`；否则调用 `final points = validatedTransformPoints(e, clip);`，按 `identityTransform2d.keys` 调用 `transformValueAt(e, k, localTime, points: points)`，`validateTransform2d(p)` 后若全等于单位矩阵返回 `null`，否则返回 `p`。
3. **导出叶标记与去重键**：
   - `ResolvedNestedExportLeaf` 新增 `this.hasAnimatedParentEffects = false`；
   - `bool get hasEffects => opacityQ16 != 65536 || transform2d != null || rasterEffects != null || hasAnimatedParentEffects;`；
   - `resolveNestedExportAssetRefs` 中 `walkNestClip` 透传 `bool parentHasAnimatedEffects`，以 `Q.of(0)` 计算 `clipOpacity` / `clipTransform`，并在当前 `clip` 含已启用且 `keyframes.isNotEmpty` 的 `opacity` 或 `transform2d` 时将 `nextHasAnimated = true`，同时把 `nextHasAnimated` 写入叶去重键。

### 3.2 `SDK` 纯 Dart 像素验证（不改 `SDK` 产品代码）
- `composeNestedRgbaLayerStack` 与 `TimelineVideoGraph(..., allowOffscreenGroupOpacity: true)` 在 Step 3 已完全接通 `groupStack` 与 `transform2d`，本切片零改动 `SDK` 产品文件，仅在 `SDKTEST` 新增纯 Dart 逐帧离屏合成验证。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`
2. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step4_nest_keyframe_opacity_transform_20261230_test.dart`（覆盖 T1–T5）
3. 新增 `packages/studio_sdk/test/group_b_i007_step4_nest_keyframe_sdk_20261230_test.dart`（覆盖 T6）

既有测试文件与 `SDK` / `Web` 产品文件一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T7）

- **T1（嵌套关键帧 `opacity` 逐帧投影、乱序关键帧与离屏组透明度）**：复合片段时长 `3s`，挂 `opacity` 关键帧（0s→`0.0`、1s→`0.5`、2s→`1.0`，并另测乱序存放 `[2s→1.0, 0s→0.0]`）：
  - 单层透明背景子序列：0s / 0.5s / 1s / 2s 的 `opacityQ16` 精确为 `0` / `16384` / `32768` / `65536` 且 `groupStack.isEmpty`，乱序输入与有序输入逐值一致；
  - 多层子序列（背景 + 叶）：`allowOffscreenGroupOpacity: true` 时 1s 输出 `groupStack = [NestedOpacityGroup(groupKey: 'nest-1', clipId: 'nest-1', opacityQ16: 32768)]`，2s（100%）不建多余组（`groupStack.isEmpty`）；`allowOffscreenGroupOpacity: false` 在 1s 仍抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`。
- **T2（嵌套关键帧 `transform2d` 逐帧合成与切变拒绝）**：复合片段挂 `transform2d` 关键帧（`tx` / `sx` / `sy` 线性插值，含乱序关键帧），与子叶层自身 `transform2d` 经 `composeTransform2d` 逐帧精确合成；在旋转+非等比缩放导致切变的帧抛 `NEST_TRANSFORM_SHEAR`。
- **T3（外层变速/变速曲线 × 内层嵌套关键帧 + 历史引脚组合）**：外层 2x 变速包裹带关键帧 `opacity` 的内层嵌套，外层 `t = 0.5s` 精确采样内层 `localTime = 1.0s`；同步验证历史引脚嵌套带关键帧 `opacity`/`transform2d` 正常工作且输入 `ProjectDocument` 哈希零变化。
- **T4（校验边界与错误码）**：经 `TimelineVideoGraph` 实测合法帧网格通过、非帧网格关键帧抛 `KEYFRAME_NOT_ON_FRAME`；越界/超限抛 `OPACITY_RANGE` / `OPACITY_KEYFRAME_LIMIT` / `TRANSFORM_KEYFRAME_LIMIT`；直接调投影函数测重复 `opacity` 或重复 `transform2d`（含禁用项）抛 `NEST_CLIP_EFFECT_UNSUPPORTED`；`colorBasic` 等光栅效果仍抛 `NEST_CLIP_EFFECT_UNSUPPORTED`；禁用 `opacity`/`transform2d` 退回 100% / 单位矩阵。
- **T5（导出叶 `hasEffects` 与共享子序列去重回归）**：复合片段挂 `opacity`（`t=0` 为 `1.0`、`t=1s` 为 `0.5`）或 `transform2d`（`t=0` 为单位矩阵、`t=1s` 为缩放 `0.5`）关键帧，`resolveNestedExportAssetRefs` 产出 `hasAnimatedParentEffects == true` 且 `hasEffects == true`；同根嵌套内共享同一子序列的「前静态 + 后动画（`t=0` 为 1.0）」双实例不被去重合并，动画叶保留 `hasEffects == true`。
- **T6（SDK 纯 Dart 逐帧离屏像素淡入淡出）**：在 `SDKTEST` 用 `TimelineVideoGraph(..., allowOffscreenGroupOpacity: true)` 对两层不透明复合片段（红底 + 蓝叶，时长 `3s`）的 0→1 淡入关键帧在 `t = 0s`、`1s`（50%）、`2s`（100%）采样并经 `composeNestedRgbaLayerStack` 合成到不透明黑底，验证像素精确为 `[0, 0, 0, 255]`、`[0, 0, 128, 255]`（精确 50%，非 75%）、`[0, 0, 255, 255]`。
- **T7（全量回归、诚实门与静态检查）**：原样重跑 `packages/studio_document/test/nle/compound/`、`packages/studio_document/test/preview_export_consistency/`、`packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`、`u3` 守卫（0 新增违规）；`flutter analyze` 对全部 3 个文件 0 问题；`studio_document` 零 `dart:io`；诚实门保持不变。

---

## 六、诚实边界与流程守则

- 本稿为 R2，只读修订规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生端到端 MP4 像素编码或真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
