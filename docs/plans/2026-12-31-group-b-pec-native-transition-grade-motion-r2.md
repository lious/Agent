# 组 B #1（PEC）：单轨与底轨原生转场接入片段调色与动效/蒙版（R2）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（PEC：预览与导出一致性）**；承接 `docs/plans/group-b-step1-pec-color-grading-20261228-r4.md` 与 `docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md` 留下的单轨/底轨原生转场显式拒绝缺口。
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `f02ecb580127374b68ea5f04949650386c30f3a0`（R1 规划提交，父提交 `7f884392c79a9aa36d4e1b41e82af86fa4855baa`，仅新增 R1 文档；含 `preservePitch` R2 实现 `5ba35588`..`1885dfe3`；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。下文行号均按 `f02ecb58` 逐行核对。
- 双账号分工与防撞车声明：本切片仅触碰 `studio_sdk`（`s1_native_cpu_frame_source.dart` 及 PEC 单测）、`studio_document`（`s5_upper_dissolve_layer.dart` 的离轨取样副本清理及其单测）与 `studio_editor_ui` 诚实横幅/属性文案（`professional_workbench_panels.dart`、`professional_workbench_controller.dart` 及断言同步），**不触碰**另一 bot 账号认领的 M/X/A/C 剪映深色无障碍 polish 切片、快捷键线、`preview_transform_handle_overlay.dart` 与 `UndoHistoryPanel`。编码前与推送前均须 `git fetch` 并检查 `docs/plans/HANDOFF.md`，遇重叠文件先合并并重跑测试。

## R1 → R2 修订对照

R1：`docs/plans/2026-12-31-group-b-pec-native-transition-grade-motion-r1.md`（提交 `f02ecb580127374b68ea5f04949650386c30f3a0`，195 行，sha256 `d3a5ce98b0ebafde29a5f1cfc26965916e34218e58793843ec4d862543774816`）。R1 审核结果：音频同意、美术设计同意；字幕导出 2 项必改、跨端 3 项必改。R2 需重新取得 4/4 同意。

| 编号 | 审核意见 | R2 修订 | 位置 |
| --- | --- | --- | --- |
| 必改 1 | 字幕导出：离轨取样副本保留 `clipLocal` 字幕及被删字幕的 `textStyle`，导致 `ANCHOR_INVALID` / `REF_NOT_FOUND` | 取样副本清空 `d['captions']`，并过滤全部 `owner['kind'] == 'caption'` 的效果；字幕仍由外层 `S1ProgramCompositor` 绘制 | §3.3、T11 |
| 必改 2 | 字幕导出：未清理 `linkGroups` / `selectionGroups`，导致 `REF_NOT_FOUND` / `LINK_OFFSET_MISMATCH` | 清空两组列表，并将所有序列、所有轨道上保留片段的 `linkGroupId` / `selectionGroupId` 置 `null`；补字幕 + 链接音频集成测试与文档单测 | §3.3、T11、§8 |
| 必改 3 | 跨端：单轨纯黑背景把左腿 `point.opacityQ16` 乘到整层 | 单轨纯黑仅预衰减左腿，最终以 `65536` 叠黑；单轨非黑与底轨保持整层左腿不透明度 | §3.2、§4.1、T1、T2、T4 |
| 必改 4 | 跨端：单轨非黑与底轨的信箱/静态变换/裁切边偏离不透明原生基线 | 无有效文档蒙版的腿先调色，再在专业动效前压成不透明黑；画布外补信箱边单独用不透明黑填充；保留文档蒙版与专业动效透明 | §3.2、§4.1、§4.2、T4、T5 |
| 必改 5 | 跨端：Web 导出错误码错误，未说明 Web 预览缺少覆盖采样器 | 改为实际错误码，并写明 Web 预览与 `studio_demo` 接入后仍 fail-closed | §2、§5、§6、T7、T9 |
| 非阻塞 | 背景解析行号 | `s1_native_cpu_frame_source.dart:325` → `:326`（语句为 `326-328`） | §4.1 |
| 非阻塞 | LumaWipe 参数 | `matte` → `softness` / `invert`（`:2147-2149`，参数定义见 `2148-2149`） | §9 |
| 非阻塞 | 底轨接入点 | 直接挂在 `:2277` 回落处，不加 `trackIndex == 0` 限制 | §1、§4.2 |
| 非阻塞 | 美术设计：T10 回归补充 | 增加 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）与 `motion_fx_inspector_panel_m30_20261226_test.dart` | T10 |

行号校正：字幕导出审核意见中写作 `s5_upper_dissolve_layer.dart:389` 的 `ProjectDocument.fromJson(d)`，实际位于 `:396`（`:389` 是 G52 注释）；`project_semantics.dart` 的 `clipLocal` 字幕锚点校验位于 `520-524`，其中抛出 `ANCHOR_INVALID` 为 `:523`。

## 1. 现状与缺口（只读核对）

1. **单轨与多轨底轨原生转场遇调色/动效/蒙版直接拒绝**：
   - `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:309-315`（单轨路径）与 `:2277-2282`（多轨底轨原生转场回落路径）在 `point.secondary != null` 时调用 `_refuseNativeTransitionIfGraded`（`:615-623`，抛 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`）与 `_refuseNativeTransitionIfMotionMasked`（`:650-658`，抛 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`）。
   - 结果：剪辑师在最常见的主视频轨（单轨 V1 或多轨底轨 V1）上为已调色（三段 LUT / 色轮 / HSL / 曲线）或已加 12 项视觉动效曲线/形状蒙版的片段添加任何原生转场（叠化、划像、推动、滑动、浸入颜色、光圈、时钟、亮度划像、缩放），桌面节目监视器与桌面离线导出都会直接报错拒绝。
2. **上轨 9 类纯 Dart 离轨转场合成器已就位且已接入逐腿调色与动效/蒙版**：
   - `s1_native_cpu_frame_source.dart:1180-2276` 对多轨上轨（`trackIndex > 0`）的 9 类原生转场（CrossDissolve `:1284`、Wipe `:1405`、Push `:1528`、Slide `:1650`、DipToColor `:1773`、IrisWipe `:1896`、ClockWipe `:2020`、LumaWipe `:2142`、Zoom `:2265`）均已使用 `projectJsonWithIsolatedTransitionLeg`（`packages/studio_document/lib/s5_upper_dissolve_layer.dart:79`）拆出左右独立单片段文档，经 `coverageSampler = previewIsolatedTransitionLegAt ?? previewLayerDocumentAt` 取样后逐腿执行 `_gradeClipRgba` 与 `_applyClipMotionMaskRgba`，再用 `studio_document` 导出的 9 个纯 Dart `compose*CoverageLayer` 合成。
   - 桌面节目监视器（`packages/studio_sdk/lib/studio_sdk.dart:1281-1315`）与桌面离线导出（`packages/studio_sdk/lib/studio_sdk.dart:6325-6355`）均已共用同一 `S1NativeCpuFrameSource`，且两者都已传入 `previewIsolatedTransitionLegAt`（内含 `_isolatedLegIsDissolveOnly`，`:2968-2998`）与 `previewLayerDocumentAt`。
3. **诚实横幅明确标注了此遗留缺口**：
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:741`（`pro-color-pec-honesty`）：「单轨/底轨转场区段若含调色将显式拒绝」。
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`d3-motion-curve-banner`）：「单轨/底轨转场含非恒等动效/蒙版…显式拒绝」。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2751, 2756`（`motionPropertyStatus`）：「Web 导出与单轨/底轨转场含曲线时显式拒绝」。

## 2. 依赖图与边界（纯 Dart、零 `dart:io`、零 C++）

1. **依赖图零新增**：
   - 不修改任何 `pubspec.yaml`；不新增任何跨包依赖。
   - `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 仅依赖 `dart:typed_data`、`studio_color_hdr`、`studio_motion_fx`、`studio_contracts`、`studio_document`、`studio_interchange`，**保持零 `dart:io`**，Web/WASM 编译与 Chrome Web 测试零受影响。
   - 零原生 C++ `libstudio_media.so` 编译需求，全部逻辑为纯 Dart CPU 求值，可在本机完整单测与桌面/Web 回归验证。
2. **明确不在本切片范围内（保持 fail-closed）**：
   - **调节图层转场**：单轨与多轨仍保留 `_refuseNativeTransitionIfAdjustmentLayer`（`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`，`:684-696`），因调节图层语义为作用于下方已合成堆栈，跨转场双腿叠加语义留给后续切片。
   - **倒放/定格/保调转场**：视频侧仍保留 `_refuseNativeTransitionIfRetimed`（`:744-753`）与音频侧 `_refuseTransitionProgramAudioClipRetime`（`product_shell_program_audio_evaluator.dart:744-764`），继续抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`。
   - **嵌套片段快照效果**：仍由 `_refuseNestedSnapshotEffects`（`:307, 1152`）在转场前拒为 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
   - **Web 导出**：`apps/studio_web/lib/wasm_program_compositor.dart` 保持不动，继续显式拒绝：非恒等片段调色 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`（`:247`）、动效/蒙版 `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`（`:262`）、调节图层 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`（`:278`）、倒放/定格 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`（`:293`）。
   - **Web 预览与 `studio_demo`**：`tryCreateWasmProgramCompositor`（`apps/studio_web/lib/wasm_program_compositor.dart:48-73`，构造 `S1NativeCpuFrameSource` 于 `:61-69`）和 `apps/studio_demo/lib/main.dart:207-212` 都**没有注入** `previewIsolatedTransitionLegAt` / `previewLayerDocumentAt`。接入后，二者在单轨/底轨含非恒等调色或动效/蒙版的转场上会抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`。此前错误码为 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`（`s1_native_cpu_frame_source.dart:622`）或 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`（`:657`）；仍然 fail-closed，只是错误码改变，**Web 预览与 `studio_demo` 并未获得本切片的渲染能力**。双腿恒等的转场在这两处仍走原快路径。
   - **字幕烧录与节目音频**：字幕烧录位于 `S1ProgramCompositor` 在 `nativeFrameSource` 产出帧之后的叠加阶段，天然叠加在转场调色/动效结果之上；节目音频与 `studio_nle_ops` 零改动。

## 3. 核心设计：统一 9 类转场纯 Dart 离轨合成辅助函数

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 内新增两个纯判定辅助与一个统一转场合成方法，供**单轨、多轨底轨与多轨上轨**三处共用（消除上轨 `:1180-2276` 约 1,000 行重复模板代码；三条路径共用同一取样、调色、动效与 9 类合成实现，仅以 `mode` 区分单轨纯黑、单轨非黑/底轨与上轨的透明度语义）：

### 3.1 非恒等判定（先全量解析、防单边掩盖非法配置）

```dart
static bool _transitionHasNonIdentityColorGrade(
  TimelineVideoPoint point,
  NormalizedTimelineSnapshot snapshot,
) {
  final secondary = point.secondary;
  if (secondary == null) return false;
  final left = _hasNonIdentityClipColorGrade(point.clipId, snapshot);
  final right = _hasNonIdentityClipColorGrade(secondary.clipId, snapshot);
  return left || right;
}

static bool _transitionHasNonIdentityMotionMask(
  TimelineVideoPoint point,
  NormalizedTimelineSnapshot snapshot,
) {
  final secondary = point.secondary;
  if (secondary == null) return false;
  final left = _hasNonIdentityClipMotionMask(point.clipId, snapshot);
  final right = _hasNonIdentityClipMotionMask(secondary.clipId, snapshot);
  return left || right;
}
```

- **关键细节**：先分别求值 `left` 与 `right` 再 `||`，避免左腿非恒等短路跳过右腿解析导致右腿损坏 LUT（`CLIP_COLOR_GRADE_LUT_INVALID`）或非法蒙版/曲线（`CLIP_MOTION_MASK_INVALID`）被漏检。

### 3.2 统一离轨转场合成 `_composeIsolatedTransitionCoverageLayer`

- **签名要点**：接收 `singleTrackJson`（单轨传 `docJson`；多轨传 `singleJson`）、`outerDocJson`（固定传 `docJson`，供 `_clipLocalTimeSec` 查询原始时间线起点）、`point`（要求 `point.secondary != null`）、`time`、`width`、`height`、`snapshot`，以及 `mode`：
  ```dart
  enum _IsolatedTransitionMode {
    upperCoverage,          // 上轨：保持既有覆盖路径，不压黑
    singleBlack,            // 单轨纯黑：底边压黑，左腿预衰减 point.opacityQ16
    baseOpaqueBlackEdges,   // 单轨非黑与 :2277 底轨回落：底边压黑，整层应用 point.opacityQ16
  }
  ```
  - `singleBlack` 与 `baseOpaqueBlackEdges` 统称基础轨道模式（`baseEdges = mode != upperCoverage`）。
- **前置守卫**：
  1. `final coverageSampler = previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;` 若为 `null`，**fail-closed 抛 `StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE')`**（与既有上轨 `:1187` 完全一致，绝不静默退化为未调色/未动效的 `previewDocumentAt`）。
  2. 通过 `projectJsonWithIsolatedTransitionLeg(singleTrackJson, leg: point, time: time)` 与 `projectJsonWithIsolatedTransitionLeg(singleTrackJson, leg: rightPoint, time: time)` 分别构造 `leftDoc` 与 `rightDoc`（`s5_upper_dissolve_layer.dart:79` 仅要求输入为单视频轨文档，天然同时兼容单轨 `docJson` 与多轨 `singleJson`；若柄区不足自动抛 `HANDLE_UNAVAILABLE`；取样副本清理见 §3.3）。
- **已核对的透明度来源与先后顺序**：
  - `studio_sdk.dart:3872-3910`：先由 `previewAssetSource` 以原生覆盖模式取样，文档静态 `transform2d` / `crop` 在此阶段已写入直通 RGBA + 覆盖 alpha（`native/studio_media/src/studio_media.cpp:1996-2006`；恒等时 `C = 255`，`:1982-1984`）；随后 `_applyStillAlphaIfAny`（`:3891`）与 `_applyClipMaskIfAny`（`:3899`）合入静帧自身 alpha 与文档 `mask`（`:2034-2060`）。
  - 因此覆盖采样器返回时，静态 `transform2d` / 文档 `crop`、静帧 alpha 与文档蒙版已经合并在同一个 alpha 通道中，无法从返回像素反推来源。
  - 专业动效 `_applyClipMotionMaskRgba`（`s1_native_cpu_frame_source.dart:967-988`）在采样返回之后执行；`packages/studio_motion_fx/lib/src/clip_motion_mask.dart:360-525` 依次处理专业裁切与形状蒙版（`:413-440`）、专业 2D 变换（`:442-523`），并单独返回 `opacityFactor`。
  - 源帧与输出画布尺寸不同时产生的信箱边，由 `:1252-1275` 的 `fitProgramRgbaIntoOutput` 在**专业动效之后**生成（`packages/studio_interchange/lib/src/render/export_post_compose.dart:100-148`，填充区固定 RGB 为 0，alpha 为 `padAlpha`；内部像素按最近邻复制）。
  - 既有无调色/无动效底轨转场输出不透明 `C = 255`（`native/studio_media/src/studio_media.cpp:1945-1970`）；单轨纯黑原生转场同样输出不透明像素（`:650-663`）。

- **逐腿取样 + 调色 + 动效/蒙版 + 尺寸适配**：
  1. `leftPreview = await coverageSampler(leftDoc, time)`、`rightPreview = await coverageSampler(rightDoc, time)`；若 `leftPreview.width != rightPreview.width || leftPreview.height != rightPreview.height`，抛 `StudioException('DISSOLVE_SOURCE_MISMATCH')`。
  2. **文档蒙版判定（逐腿独立）**：对生成的孤立腿 JSON（即 `leftDoc` / `rightDoc`）取该腿片段，若其 `effectIds` 引用的 `d['effects']` 中存在 `type == 'mask'`、`owner['kind'] == 'clip'`、`owner['id'] == leg.clipId` 且 `enabled != false` 的效果，则该腿 `hasDocMask = true`。此判定覆盖 G26 静态蒙版、G34/G36/G38 变换蒙版及 G52 已烘焙关键帧蒙版；不使用只接受 G26 子集的 `clipMaskSpec`（`packages/studio_document/lib/s5_clip_mask.dart:52-122`）做判定。禁用蒙版视为无文档蒙版；非法蒙版仍由采样阶段原有校验 fail-closed。
  3. 左腿：`_gradeClipRgba` → **基础轨道压黑** → `_applyClipMotionMaskRgba` → `_attenuateStraightRgbaAlpha(lMotion.rgba, lMotion.opacityFactor)`。
     右腿：`_gradeClipRgba` → **基础轨道压黑** → `_applyClipMotionMaskRgba` → `effectiveRightOpacityQ16 = _effectiveOpacityQ16(rightPoint.opacityQ16, rMotion.opacityFactor)`。
  4. **基础轨道压黑规则**（在源帧尺寸上，逐腿独立执行）：
     - `baseEdges && !hasDocMask`：调用 `composeCoverageLayerOverBlack(rgba: graded, width: ..., height: ...)`（`packages/studio_document/lib/s5_clip_mask.dart:449-480`，`studio_document/lib/studio_document.dart:112` 已导出，纯 Dart 线性光）。`C == 255` 字节不变；`C == 0` 输出 `[0,0,0,255]`；半透明边按 `encodeBt709(decodeBt709(rgb) * C/255)` 合成，最终 `C = 255`。**无论该腿是否含专业动效/蒙版都执行**：静态变换与文档裁切区域先变成不透明黑，随后执行的专业 `opacity` / `crop` / 2D 变换 / 形状蒙版再在该不透明图上产生新的透明 alpha，透出序列背景或参与另一条腿的混合。因此同一条腿同时有静态裁切与专业形状蒙版时，两者也能区分。
     - `baseEdges && hasDocMask`：**不压黑该腿源帧**，保留文档蒙版与静态变换/裁切已合并的 alpha，与既有带文档蒙版转场一致（`studio_sdk.dart:3339-3406`、`:3445-3605` 均以离轨覆盖腿合成）；随后照常执行专业动效。
     - `upperCoverage`：完全保持既有上轨 `:1205-1283` 顺序与像素，不压黑。
     - 两条腿决策互不影响：例如左腿有文档蒙版、右腿没有时，只压黑右腿。
     - 先调色再压黑：调色保留 alpha（`packages/studio_color_hdr/lib/src/clip_color_grade.dart:349,405`），完全透明区域压黑后恒为纯黑，不会被抬黑的 LUT 染成灰色。
  5. 若 `lw != width || lh != height`，双腿均经 `fitProgramRgbaIntoOutput(..., outputWidth: width, outputHeight: height, padAlpha: ...)` 适配至画布尺寸：
     - `baseEdges`：逐腿设置 `padAlpha: hasDocMask ? 0 : 255`。无文档蒙版的腿只把此次新生成的外圈信箱像素填为不透明黑 `[0,0,0,255]`；内部已由专业动效/蒙版产生的透明像素原样保留。这一步是必需的，因为第 4 步发生在生成外圈信箱边之前，单独做第 4 步覆盖不到这里。
     - 带文档蒙版的非黑单轨/底轨腿沿用既有覆盖路径的 `padAlpha: 0`（非黑单轨 `:535-542`、多轨 `:2365-2372`）。
     - `upperCoverage`：双腿保持 `padAlpha: 0`，避免遮住下方轨道。
     - 随后校验 `lw == width && lh == height && rw == width && rh == height && lRgba.length == expectedBytes && rRgba.length == expectedBytes`，否则抛 `S5_TRACK_STACK_SIZE_MISMATCH`。
  6. **单轨纯黑的左腿文档不透明度**：仅 `mode == singleBlack && point.opacityQ16 != 65536` 时，在尺寸适配之后、9 类合成之前执行 `lRgba = _attenuateStraightRgbaAlpha(lRgba, point.opacityQ16.clamp(0, 65536) / 65536.0)`（`s1_native_cpu_frame_source.dart:993-1003`）。右腿不做此衰减。其他模式不在此步衰减左腿。
  7. **合成之后绝不再整层压黑**，以免抹掉专业动效/蒙版或文档蒙版产生的透明。

- **9 类转场分发**：
  1. `isCrossDissolvePoint(point)` → `composeDissolveCoverageLayer`
  2. `isWipeTransitionPoint(point)` → `composeWipeCoverageLayer`
  3. `isPushTransitionPoint(point)` → `composePushCoverageLayer`
  4. `isSlideTransitionPoint(point)` → `composeSlideCoverageLayer`
  5. `isDipToColorTransitionPoint(point)` → `composeDipToColorCoverageLayer`
  6. `isIrisWipeTransitionPoint(point)` → `composeIrisWipeCoverageLayer`
  7. `isClockWipeTransitionPoint(point)` → `composeClockWipeCoverageLayer`
  8. `isLumaWipeTransitionPoint(point)` → `composeLumaWipeCoverageLayer`
  9. `isZoomTransitionPoint(point)` → `composeZoomCoverageLayer`
  - **兜底**：若未来扩展出以上 9 类之外的未识别转场，保留 fail-closed（含调色抛 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`，否则含动效/蒙版抛 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`）。

### 3.3 `projectJsonWithIsolatedTransitionLeg` 纯视频取样副本清理

修改 `packages/studio_document/lib/s5_upper_dissolve_layer.dart:79-398`。该函数只构造用于画面取样的深拷贝（`:87`），上轨、单轨、底轨以及 `studio_sdk.dart:3425` 的 `_sampleIsolatedTransitionLeg` 共用；清理统一作用于所有调用方。原始工程文档、快照和用户数据不变。

1. **字幕与字幕效果（必改 1）**：
   - 现状：`:126-139` 在 `time < tlStart` 时把腿的 `tlStart` 向前扩展（目标片段范围在 `:148-151` 写回）；`:348-357` 仍保留锚定到该腿的字幕，最终校验会在 `packages/studio_document/lib/project_semantics.dart:520-524` 因 `start(c) != start(clip) + q(ar['start'])` 抛 `ANCHOR_INVALID`。同时 `:348-356` 会删除另一条腿及绝对锚定的字幕，而 `:237-253` 只清理 `owner['kind'] == 'clip'` 的效果，遗留的 `textStyle` 会在 `project_semantics.dart:455-458` 抛 `REF_NOT_FOUND`（`/effects/owner`）。
   - 修改：在 `:233-236` 读取 `owner` 之后、`:237` 之前插入：
     ```dart
     if (owner is Map && owner['kind'] == 'caption') {
       continue;
     }
     ```
     过滤必须在 `:329` 写回 `d['effects']`、`:331-346` 重算特征及 `:363-385` 清理未引用蒙版 blob 之前完成，现有这些步骤都基于 `nextEffects`。
   - 用下面的赋值整体替换 `:348-357`：
     ```dart
     d['captions'] = <dynamic>[];
     ```
   - 保留 `fontRefs`、`defaultFontRef` 与空的 caption 轨道：`project_semantics.dart` 仅在引用字体时检查引用（`:481-487`、`:585-589`），不拒绝未引用字体或空 caption 轨道。
   - 外部字幕绘制不变：`S1ProgramCompositor.composePixels` 在 `packages/studio_document/lib/s1_program_compositor.dart:156` 取得帧源后，于 `:162` 经 `_drawCaptionsIfAny`（`:114-148`）使用原始 `input.snapshot` 与 `coverageForCaption` 绘制字幕。
2. **链接组与选择组（必改 2）**：
   - 现状：移除另一条转场腿后，`project_semantics.dart:373-381` 对缺失的链接成员抛 `REF_NOT_FOUND`；保留腿扩展柄区改变起点后，`:387-390` 抛 `LINK_OFFSET_MISMATCH`；选择组在 `:406` 抛 `REF_NOT_FOUND`。片段上残留的组 ID 也会在 `:235-246` 被拒绝。
   - 修改：紧接在 `d['captions']` 清空之后，且在 `:393` 烘焙蒙版与 `:396` `ProjectDocument.fromJson(d)` 之前执行：
     ```dart
     d['linkGroups'] = <dynamic>[];
     d['selectionGroups'] = <dynamic>[];
     for (final s in (d['sequences'] as List).cast<Map>()) {
       for (final t in (s['tracks'] as List).cast<Map>()) {
         for (final item in (t['items'] as List? ?? const []).cast<Map>()) {
           if (item['source'] == null) continue; // Gap 不含这两个字段
           item['linkGroupId'] = null;
           item['selectionGroupId'] = null;
         }
       }
     }
     ```
   - **只能置 `null`，不能删除键**：`schemas/project.schema.json` 显示 `linkGroupId` / `selectionGroupId` 是 Clip 必填字段（`:877-878`），且允许 null（`:925-944`）；顶层 `captions`、`linkGroups`、`selectionGroups` 同样必填且允许空数组。Gap 禁止额外属性（`schemas/project.schema.json:985-1005`），所以跳过 Gap（含 `:178-188` 新建的前置 Gap）。遍历全部序列与全部轨道，不能只处理当前视频轨。
   - 原工程的链接音频副本本身仍保留在取样副本的音轨上，本切片不改变音频求值；链接组的准入检查已在外层原始文档完成。
3. 保留 `:396` 的 `ProjectDocument.fromJson(d)` fail-closed 校验，不吞掉其他校验错误。更新 `:66-78` 文档注释以说明上述清理。

## 4. 单轨与多轨底轨接入路径（逐行核对）

### 4.1 单轨路径（`s1_native_cpu_frame_source.dart:309-355`）

1. 在 `:309-315` 移除 `_refuseNativeTransitionIfGraded` 与 `_refuseNativeTransitionIfMotionMasked`，保留 `_refuseNativeTransitionIfAdjustmentLayer` 与 `_refuseNativeTransitionIfRetimed`。
2. 在 `:326-328`（起始行 `:326`）解析 `singleBackground = parseOpaqueSequenceBackgroundRgba(seq['backgroundRGBA'])` 后，立即校验 `if (singleBackground == null) throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');`（确保非法背景在进入离轨转场分支前即拒绝）。
3. 计算：
   ```dart
   final singleTransitionGradedOrMasked =
       !point.isGap &&
       point.secondary != null &&
       !point.isNestedResolved &&
       !point.secondary!.isNestedResolved &&
       (_transitionHasNonIdentityColorGrade(point, input.snapshot) ||
           _transitionHasNonIdentityMotionMask(point, input.snapshot));
   ```
4. 当 `singleTransitionGradedOrMasked == true`：
   - 该分支须放在 `:341` 的 `if (singleMotionNonIdentity)` 之前作为独立分支，不能落入既有取样分支。
   - `cw = graph.previewWidth; ch = graph.previewHeight;`
   - `final black = _isOpaqueBlack(singleBackground);`
   - `composed = await _composeIsolatedTransitionCoverageLayer(singleTrackJson: docJson, outerDocJson: docJson, point: point, time: time, width: cw, height: ch, snapshot: input.snapshot, mode: black ? _IsolatedTransitionMode.singleBlack : _IsolatedTransitionMode.baseOpaqueBlackEdges);`
   - **单轨不透明纯黑**（`black == true`）：原生转场只把 `point.opacityQ16` 作用于左腿（`packages/studio_sdk/lib/studio_sdk.dart:3477-3496`；`native/studio_media/src/studio_media.cpp:1787-1794`、`:646-651`、`:663`）。按 §3.2 第 6 步仅预衰减左腿，9 类合成后执行 `rgba = await _stackOverBackground(width: cw, height: ch, backgroundRgba8: singleBackground, layers: [(rgba: composed, opacityQ16: 65536)]);`，右腿不被压暗。
   - **单轨非纯黑**：按 §3.2 处理各腿底边，然后执行 `rgba = await _stackOverBackground(width: cw, height: ch, backgroundRgba8: singleBackground, layers: [(rgba: composed, opacityQ16: point.opacityQ16)]);`，沿用既有覆盖路径（`:562-566`、上轨 `:1292`）的整层左腿不透明度。
   - 无文档蒙版腿上的静态变换、文档裁切与信箱边为不透明黑；文档蒙版与专业动效/形状蒙版产生的透明区域透出实际序列背景色。`point.opacityQ16` 每种模式下只应用一次。
5. 当 `singleTransitionGradedOrMasked == false`（双腿均为恒等调色且恒等动效/蒙版）：完全沿用原有 `previewDocumentAt(doc, time)` 快路径，零性能回归、零像素漂移。

### 4.2 多轨底轨路径（`s1_native_cpu_frame_source.dart:1175-2285`）

1. 保留 `:1162-1179` 的 `admitMultiTrackLayerTransition`、`_refuseNativeTransitionIfAdjustmentLayer` 与 `_refuseNativeTransitionIfRetimed`。
2. 上轨 9 类转场分支（`:1180-2276`）统一委托给 `_composeIsolatedTransitionCoverageLayer(..., mode: _IsolatedTransitionMode.upperCoverage)` 并 `layers.add((rgba: composed, opacityQ16: point.opacityQ16)); continue;`。
3. 底轨直接在 `:2277-2282` 的 `if (point.secondary != null)` 回落处接入，**不额外增加 `trackIndex == 0` 限制**（上轨 9 类已在 `:1180-2276` 提前 `continue`）。移除 `_refuseNativeTransitionIfGraded` 与 `_refuseNativeTransitionIfMotionMasked`，保留调节图层与倒放/定格守卫，改为：
   - 若 `point.secondary != null && !point.isNestedResolved && !point.secondary!.isNestedResolved && (_transitionHasNonIdentityColorGrade(point, input.snapshot) || _transitionHasNonIdentityMotionMask(point, input.snapshot))`：
     调用 `_composeIsolatedTransitionCoverageLayer(singleTrackJson: singleJson, outerDocJson: docJson, point: point, time: time, width: width, height: height, snapshot: input.snapshot, mode: _IsolatedTransitionMode.baseOpaqueBlackEdges)`，无论 `stackBackground` 是否纯黑，都将 `(rgba: composed, opacityQ16: point.opacityQ16)` 压入 `layers` 并 `continue`：底轨无文档蒙版的腿先按 §3.2 压成不透明黑，整层只在此处应用一次 `point.opacityQ16`（对应 `studio_media.cpp:1945-1970`），交由底部 `composeCurrentStack(layers)` 在 `stackBackground` 上与上方视频轨一起按线性光 source-over 合成。
   - 若双腿均为恒等，仍沿用原 `sampleLayer(previewDoc, time)` 快路径。

### 4.3 桌面预览与桌面离线导出同源确认

- 桌面节目监视器（`studio_sdk.dart:1281-1315`）与桌面离线导出（`studio_sdk.dart:6325-6355`）均已注入 `previewIsolatedTransitionLegAt`（内部调用 `_isolatedLegIsDissolveOnly(outerJson, isolatedLegDoc, time)`，`:2968-2998` 仅按隔离单轨活动片段 ID 在外层 JSON 中反查是否属于 dissolve 转场，天然兼容单轨与底轨）及 `previewLayerDocumentAt`。
- 因此桌面监视器与桌面离线导出自动 100% 共享本切片代码路径，`studio_sdk.dart` 零改动。

## 5. 守卫矩阵与跨端/音频/字幕边界

| 场景 | 桌面节目监视器 / 桌面离线导出 | Web 导出（`wasm_program_compositor.dart`） | 说明 |
| --- | --- | --- | --- |
| 单轨/底轨原生转场 + 双腿恒等调色与动效 | 通过（沿用原生快路径） | 通过（恒等透传） | 零回归；Web 预览与 `studio_demo` 同样沿用快路径 |
| 单轨/底轨 9 类原生转场 + 任一腿非恒等调色或动效/蒙版（有 `coverageSampler`） | 通过（纯 Dart 离轨逐腿求值 + 对应 `compose*CoverageLayer`） | 显式拒绝 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`（`:247`）/ `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`（`:262`） | 桌面预览与离线导出逐像素同源 |
| 单轨/底轨转场含调色/动效/蒙版但缺少 `coverageSampler`（Web 预览 `wasm_program_compositor.dart:61-69`、`apps/studio_demo/lib/main.dart:207-212`） | 显式拒绝 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | 导出仍优先返回上行列出的调色/动效 Web 导出拒绝码 | 错误码由原先的转场拒绝码改变，仍 fail-closed；**未获得**该渲染能力，禁止静默退化 |
| 转场任一腿含非法 LUT 或非法蒙版/曲线 | 显式拒绝 `CLIP_COLOR_GRADE_LUT_INVALID` / `CLIP_MOTION_MASK_INVALID` | 解析阶段按原错误拒绝（`:243-265`） | 左右双腿均解析校验 |
| 任意原生转场含非恒等调节图层 | 显式拒绝 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` | 拒绝 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`（`:278`） | 维持现有边界 |
| 任意原生转场含倒放/定格或变速保调 | 显式拒绝 `CLIP_RETIME_TRANSITION_UNSUPPORTED` | 倒放/定格拒绝 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`（`:293`） | 维持视频与音频双侧守卫 |
| 嵌套片段携带调色/动效/蒙版 | 显式拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`） | 拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`（`WEB_WASM_EXPORT_NEST_UNSUPPORTED`，`:319-326`）；若同时含非恒等调色/动效，先返回对应调色/动效拒绝码 | 维持现有边界 |
| 字幕烧录 + 单轨/底轨调色/动效转场（可同时含链接音频/选择组） | 正常叠加（仅离轨取样副本按 §3.3 清理；字幕在 `S1ProgramCompositor` 叠于合成帧之后） | Web 字幕烧录继续拒绝 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`（`:297-299`）；若同时含非恒等调色/动效，按现有检查顺序先返回调色/动效拒绝码 | 零冲突；字幕轨道与原始文档不变 |

Web 预览与 `studio_demo` 的说明：`tryCreateWasmProgramCompositor`（`apps/studio_web/lib/wasm_program_compositor.dart:61-69`）和 `apps/studio_demo/lib/main.dart:207-212` 均未注入 `previewIsolatedTransitionLegAt` 或 `previewLayerDocumentAt`。本切片不给这两处新增采样器；它们预览单轨/底轨含调色或动效/蒙版的转场时，由原来的 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED` / `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED` 改为 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，依旧拒绝出帧。§6 所述桌面渲染能力仅指已注入覆盖采样器的桌面节目监视器与桌面离线导出。

## 6. UI 诚实文案与既有测试断言同步

不改变任何 Widget Key、布局、色板或 `Semantics(liveRegion: true)`，仅同步 3 处已过时的「单轨/底轨转场拒绝」描述：

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:741`（`Key('pro-color-pec-honesty')`）：
   - 更新为：`三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）`
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`Key('d3-motion-curve-banner')`）：
   - 更新为：`12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
3. `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2751, 2756`（`motionPropertyStatus`）：
   - `opacity`：`文档通道已接入；本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）`
   - 其余 11 项视觉属性：`本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）`
   - `audio.gainDb`（`:2754`）与 `motion-fx-honesty-badge`（`motion_fx_inspector_panel.dart:114`）本就未提及单轨/底轨转场拒绝，保持不变。
4. **必须同步的既有测试断言（共 6 处）**：
   - `packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart:591-682`（原 T6 断言 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED` → 改为验证缺少 `coverageSampler` 时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，提供 `coverageSampler` 后单轨与底轨均正确逐腿调色合成）；
   - `packages/studio_sdk/test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart:856-905`（原 T7 断言 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED` → 同上同步）；
   - `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart:549`（精确匹配 `pro-color-pec-honesty`）；
   - `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart:129`（精确匹配 `d3-motion-curve-banner`）；
   - `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart:140`（精确匹配 `d3-motion-curve-banner`）；
   - `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart:188`（精确匹配 `d3-motion-curve-banner`）。

## 7. 验证矩阵（T1–T11）

- **T1（单轨调色 × 转场逐腿正确性）**：单轨 CrossDissolve 中分别验证「仅左腿调色」「仅右腿调色」「双腿不同调色」「双腿恒等」四组像素输出，且与手动逐腿 `applyClipColorGradeToRgba8` 后调用 `composeDissolveCoverageLayer` + `_stackOverBackground` 的期望像素完全一致。补充**单轨纯黑、左腿 `point.opacityQ16 == 32768`（非 `65536`）对照**：取接近起点、中点与接近终点的进度，左右腿使用可区分的常量颜色；去除调色时与原生未调色基线（允许取整误差 ≤ 1/255）对照，加入调色时与「左腿 alpha 预乘 `32768/65536` → `composeDissolveCoverageLayer` → 以 `65536` 叠黑」的期望一致。断言右腿独占区域（Wipe）及接近终点的右腿颜色保持原亮度，不被左腿不透明度压暗；另测左腿 `opacityQ16 == 0`。
- **T2（单轨动效/蒙版 × 转场逐腿正确性）**：单轨 CrossDissolve 中分别验证「仅左腿圆形蒙版」「仅右腿 2D 平移/透明度曲线」「双腿同时含调色 + 蒙版/透明度曲线」，断言左右腿独立生效且不双重乘算文档透明度。补充**单轨纯黑、左腿 `point.opacityQ16 != 65536` 且叠加专业透明度曲线**的用例：左腿同时应用文档不透明度与专业 `opacityFactor` 各一次，右腿仅应用自身右腿不透明度；非黑单轨在相同输入下仍按整层 `point.opacityQ16` 合成。
- **T3（单轨 9 类全转场矩阵）**：单轨分别覆盖 CrossDissolve、Wipe、Push、Slide、DipToColor、IrisWipe、ClockWipe、LumaWipe、Zoom 全部 9 类转场，均携带非恒等调色或动效/蒙版，全部正常出帧且相对未调色/未动效基线产生预期差异。
- **T4（多轨底轨转场 + 上轨叠层合成）**：双视频轨中底轨（`trackIndex == 0`）存在 CrossDissolve / Wipe 且底轨片段含非恒等调色与形状蒙版、上轨含半透明前景，验证底轨转场先逐腿调色/蒙版合成再与上轨按线性光 source-over 正确叠加。另在非纯黑序列背景（深蓝）下做以下对照：
  - **仅调色边缘对照**：底轨左右两条腿同时分别设置（a）源帧宽高比与画布不同产生信箱边、（b）文档静态 `transform2d` 缩小/平移、（c）文档静态 `crop`，以及三者组合；仅加调色，无专业蒙版、无文档蒙版。断言这些边缘及双腿共有边缘为不透明黑 `[0,0,0,255]`，与去掉调色的原生未调色基线一致（边缘比较允许 `±1`）；同时断言左腿 `opacityQ16 != 65536` 时底轨仍以整层 `point.opacityQ16` 叠到序列背景。
  - **专业蒙版对照**：同一片段再加专业圆形形状蒙版，断言蒙版内部的静态变换/裁切区仍为不透明黑、蒙版外部透出深蓝序列背景；另测专业 `opacity`、专业裁切与专业平移也会产生透明。
  - **文档蒙版对照**：仅左腿带有效文档 `mask`（右腿无），断言左腿文档蒙版外透出深蓝背景、右腿静态裁切边仍为不透明黑；禁用该文档蒙版后左腿按无文档蒙版处理。
  - **上轨回归**：上轨同样含静态变换/信箱边时保持透明，继续透出下轨。
- **T5（单轨非纯黑背景色）**：单轨非纯黑 `backgroundRGBA`（如深蓝）下做与 T4 相同的对照：
  - 左右两条腿同时分别构造信箱边（源帧与画布宽高比不同）、文档静态 `transform2d` 缩小/平移、文档静态 `crop` 及组合，仅开启调色（无专业蒙版、无文档蒙版），断言这些边缘为不透明黑，与同背景的原生未调色转场基线一致；左腿 `opacityQ16 != 65536` 时验证整层左腿不透明度。
  - 同一转场改为含专业形状蒙版（双腿同时设置同一圆形蒙版，便于检查共同蒙版外区域），验证蒙版外透明区域正确透出深蓝序列背景色而非黑底，蒙版内的静态裁切/变换区域仍为黑。
  - 增加有效文档 `mask` + 调色用例，验证文档蒙版外透出序列背景色；使用会抬亮黑色的 LUT 时，静态裁切/信箱黑边仍保持纯黑。
- **T6（桌面预览与桌面离线导出同源 PEC）**：同一含单轨/底轨调色与蒙版转场的文档与快照，分别经实时 `liveDocument` 预览模式与冻结 `fixedProjectJson` 离线导出模式求值，逐字节完全一致。
- **T7（Fail-closed 守卫全集）**：
  - 缺少 `previewIsolatedTransitionLegAt` 与 `previewLayerDocumentAt` 时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，模拟 Web 预览与 `studio_demo` 的注入状态，分别覆盖单轨与底轨的调色转场和动效转场；
  - 左腿非恒等 + 右腿损坏 LUT / 非法蒙版时仍抛 `CLIP_COLOR_GRADE_LUT_INVALID` / `CLIP_MOTION_MASK_INVALID`；
  - 单轨与底轨转场含非恒等调节图层继续抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；
  - 单轨与底轨转场含倒放/定格继续抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`；
  - 嵌套片段含调色/动效继续抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
- **T8（UI 诚实文案与属性状态单测）**：验证 `pro-color-pec-honesty`、`d3-motion-curve-banner`、`d3-motion-property-status-*` 全部 13 项与 `motion-fx-honesty-badge` 渲染及语义正确，无异常。
- **T9（Web 端 Chrome 编译与守卫回归）**：运行 `apps/studio_web` Chrome Web 测试，确认 Web 导出继续 fail-closed 并返回准确错误码：`CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`（`:247`）、`CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`（`:262`）、`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`（`:278`）、`CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`（`:293`）；无调色/动效但开启字幕烧录时仍返回 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`（`:297-299`）。Web 预览经 `tryCreateWasmProgramCompositor` 预览单轨含调色/动效转场时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`。确认无 `dart:io` 污染。
- **T10（全量定向回归与静态分析）**：回归 `clip_color_grade_compositor_pec_20261228_test.dart`、`clip_motion_mask_compositor_pec_20261228_test.dart`、`group_b_step1_color_grade_pec_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`group_b_audio_pec_20261228_test.dart`、`group_b_pec_adjustment_layer_20261231_test.dart`、`group_b_pec_reverse_freeze_20261231_test.dart`、`group_b_pec_audio_reverse_freeze_20261231_test.dart`、`group_b_pec_preserve_pitch_20261231_test.dart`、`capability_d3_motion_mask_20261228_test.dart`，并对全部修改文件执行 `flutter analyze` / `dart analyze` 0 问题。增加 `studio_document/test/s5_isolated_transition_leg_cleanup_20261231_test.dart`、既有 `packages/studio_document/test/preview_export_consistency/g17_upper_track_dissolve_layer_20261218_test.dart`、`g30_clip_mask_dissolve_20261219_test.dart`、`g44_no_mask_dissolve_transparent_still_alpha_20261219_test.dart`、`g52_transition_mask_transform_keyframes_20261224_test.dart`，以及 `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`。一并运行 `u3` 守卫：
  ```sh
  (cd packages/studio_editor_ui && LD_LIBRARY_PATH=/tmp/sqlite-3541-step5 flutter test test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart test/motion_fx_inspector_panel_m30_20261226_test.dart)
  (cd packages/studio_document && LD_LIBRARY_PATH=/tmp/sqlite-3541-step5 dart test test/undo_redo/u3_missing_operations_and_exhaustiveness_20261224_test.dart test/s5_isolated_transition_leg_cleanup_20261231_test.dart)
  (cd packages/studio_store && LD_LIBRARY_PATH=/tmp/sqlite-3541-step5 dart test test/undo_redo/u3_full_operation_coverage_and_guard_20261224_test.dart)
  ```

- **T11（字幕 + 链接音频 + 选择组的单轨/底轨转场）**：
  - **集成**：分别构造单轨与多轨底轨工程，左右腿带调色，并另跑一组专业动效/蒙版；左腿和右腿均链接到音轨片段（`linkGroups`），并把左右视频腿放入同一 `selectionGroups`。添加带 `styleEffectId`（`textStyle`）的 `clipLocal` 字幕：一条锚定左腿且覆盖转场前半段，一条锚定右腿；另加一条带 `textStyle` 的绝对锚定字幕。
  - 桌面实时预览与桌面离线导出分别求值转场前半段 `time < right.tlStart` 和后半段 `time >= right.tlStart`，断言不抛 `ANCHOR_INVALID` / `REF_NOT_FOUND` / `LINK_OFFSET_MISMATCH`。开启字幕烧录时，字幕按原始时间线叠加在转场画面之上，不受片段调色影响；关闭烧录时输出与移除字幕后的同工程一致。求值前后原始工程 JSON 不变，音频链接与节目音频结果不变。
  - **文档单测**：直接调用 `projectJsonWithIsolatedTransitionLeg`，对左右腿、左柄区、片段内和右柄区断言返回值通过 `ProjectDocument.fromJson`，`captions` / `linkGroups` / `selectionGroups` 为空，所有 `owner['kind'] == 'caption'` 效果被移除；全部序列中保留的视频/音频片段 `linkGroupId`、`selectionGroupId` 为 `null`，Gap 不新增这两个字段；保留片段自身的文档蒙版与蒙版 blob、`fontRefs` 和音轨片段；输入文档不变。上轨调用同一函数也要回归。
  - **Web**：同一工程去掉调色/动效后，开启 Web 字幕烧录仍抛 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`，证明隔离清理不会绕过 Web 字幕导出拒绝；未开启 Web 烧录的恒等工程仍可导出。

## 8. 预计改动文件清单

1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（新增 `_transitionHasNonIdentityColorGrade`、`_transitionHasNonIdentityMotionMask`、`_composeIsolatedTransitionCoverageLayer`；接入单轨与底轨并复用至上轨 9 类转场）
2. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_grade_motion_20261231_test.dart`（新增 T1–T7、T11 集成专项 PEC 单测）
3. `packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart`（同步 T6 断言）
4. `packages/studio_sdk/test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart`（同步 T7 断言）
5. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（更新 `pro-color-pec-honesty` 与 `d3-motion-curve-banner` 文案）
6. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（更新 `motionPropertyStatus` 文案）
7. `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart`（同步 `:549` 断言）
8. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（同步 `:129` 断言）
9. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart`（同步 `:140` 断言）
10. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart`（同步 `:188` 断言）

11. `packages/studio_document/lib/s5_upper_dissolve_layer.dart`（`projectJsonWithIsolatedTransitionLeg` 清理纯视频取样副本中的字幕、字幕效果、链接组与选择组）
12. `packages/studio_document/test/s5_isolated_transition_leg_cleanup_20261231_test.dart`（新增 `projectJsonWithIsolatedTransitionLeg` 单元测试，T11）

## 9. 风险与回退

- **柄区不足风险**：单轨/底轨转场走 `projectJsonWithIsolatedTransitionLeg` 时若转场柄区超界（负源时间）会抛 `HANDLE_UNAVAILABLE`，这与既有上轨及原生转场语义完全一致，属于正确的 fail-closed。
- **上轨重构回归风险**：将上轨 9 类转场同步委托给 `_composeIsolatedTransitionCoverageLayer` 时，须逐一核对每类转场入参（尤其是 `DipToColor` 的 `colorRgb`、`LumaWipe` 的 `softness` / `invert`（`:2148-2149`）、`Zoom` 的 `mode` 与 `rightOpacityQ16` 传递）并跑全既有 `studio_sdk` 多轨转场 PEC 回归集。
- **透明静帧差异**：既有 CrossDissolve 对可解码的透明 PNG 会保留静帧自身 alpha（G44，`studio_sdk.dart:1834-1850`）。离轨采样返回的 alpha 已混合静帧 alpha 与几何覆盖，`S1NativeCpuFrameSource` 无法区分。本切片按 §3.2 对单轨/底轨无文档蒙版的腿统一压黑，因此**仅在新增的调色/动效转场路径**中，透明静帧的自身透明区域会变为不透明黑；未调色/未动效的快路径与上轨不受影响，单轨纯黑下两者视觉一致。若后续需要在非黑背景下保留透明静帧 alpha，需由 `studio_sdk` 额外返回静帧覆盖信息，另立切片处理。带有效文档蒙版的腿仍保留原覆盖。
- **共享离轨函数影响面**：§3.3 的清理同时影响上轨以及 `studio_sdk.dart:3415` 的既有带文档蒙版转场取样；这些路径都只取画面，字幕由外层重绘。T10 回归既有文档蒙版转场测试。
- **锚定标记遗留风险**：若原始工程存在锚定到被移除转场腿的 `clipLocal` 标记，隔离副本仍会在 `project_semantics.dart:533-535` 抛 `REF_NOT_FOUND`（`/markers/anchor`）。这是既有离轨取样的限制，本次不改变标记数据；如需支持，应在同一纯视频取样副本中一并清理标记及 `sequence.markerIds`。
- **回退方式**：所有改动集中在 `s1_native_cpu_frame_source.dart`、`s5_upper_dissolve_layer.dart` 与 UI 诚实文案及其测试，无 schema 或存储格式变更，可按单笔提交无损回退。
