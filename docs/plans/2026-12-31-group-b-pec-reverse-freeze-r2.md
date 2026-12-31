# 组 B #1（PEC）/ D3：视频片段倒放与定格（`reverse` / `freeze`）接入节目监视器与桌面离线导出（R2）

- 状态：待四方复审（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（时间线预览与导出一致 PEC）**，并对应能力对齐矩阵 **D3（动效、关键帧、蒙版与调节图层）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `c7ae3ede`（R1；基线代码 `8c464bdb`）
- **R1 → R2 修订对照**：
  1. **补齐文档蒙版 3 处重解码点的源时刻覆写**（响应跨端 R1 必改 1）：除 `studio_sdk.dart:3870-3872` 与 `wasm_program_compositor.dart:176` 外，同步将源时刻覆写接入 `_applyKeyframedClipMaskWithEffectsIfAny`（G50，`studio_sdk.dart:2412-2422`）、`_applyTransformedClipMaskWithEffectsIfAny`（G38，`studio_sdk.dart:2782-2792`）与 `_applyClipMaskWithEffectsIfAny`（G34，`studio_sdk.dart:3193-3203`），杜绝文档蒙版重解码覆盖倒放/定格像素；T5 补测「倒放/定格 + 文档蒙版」逐像素验证。
  2. **改用 Dart `Zone` 作用域传递解码时刻覆盖表**（响应跨端 R1 必改 2）：取消按 `ProjectDocument` 实例绑定的 `Expando`，改为 `runWithClipRetimeSourceOverride(Map<String, RationalTime> overrides, fn)` 在私有 `Zone` 键上作用域传递（调用结束后自动出栈，无残留、并发合成互不干扰），彻底解决 `previewTimelineDocumentAt`（`:3721`）/ `previewTimelineLayerDocumentAt`（`:3744`）二次调用 `admitWorkbenchMediaForPictureSampling`（`:1427`）返回新 `ProjectDocument.fromJson` 实例导致 `Expando` 静默丢失的问题；T6 补测二次准入返回新文档实例场景。
  3. **修正 `d3-reverse-freeze-reason` 文案消除自相矛盾**（响应跨端 R1 必改 3）：保留 `Key('d3-reverse-freeze-reason')`，将 `:690-692` 更新为准确区分旧文档级禁用开关与新 PEC 开关的诚实说明（全仓无测试断言旧原文）。
  4. **补齐非阻塞细节**（响应跨端 R1 非阻塞与美术设计 R1 提醒）：注明 Foundation 路径 `renderTimelineFromAudioClock`（`studio_editor_ui.dart:312`，解码位于 `studio_sdk.dart:816/837`）不经过 S1、不在本切片范围内；新开关沿用 `contentPadding: EdgeInsets.zero` 对齐 390×844 窄屏。
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`、`docs/plans/2026-12-31-group-b-pec-adjustment-layer-r3.md`、`docs/studio/spec/s4-speed-mapping-display-v1.md`
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。
- 下文行号均按 `8c464bdb` 逐行核对。

## 1. 现状与缺口（只读核对）

1. **旧倒放/定格开关被有意禁用，且不能复用**：
   - `professional_workbench_panels.dart:646-647` 注释「Legacy reverse/freeze switches stay visible on this page, but they cannot be turned on and cannot write the motion curve. Do not implement P2.」；
   - `:655-656` 的 `_disabledUnavailableToggle` 生成 `Key('closed-legacy-reverse-disabled')` / `Key('closed-legacy-freeze-disabled')`（`:623`），`onChanged: null`；
   - 三处既有测试断言其禁用：`art_reachability/closed_items_wiring_test.dart:133-147`、`capability_d3_motion_mask_20261228_test.dart:140-143`、`professional/professional_panels_test.dart:67-78`；
   - `professional_workbench_controller.dart:2729-2737` 的 `ramp` getter 固定 `reverse: false`、`freezes: const []`；
   - 文档级 P2 仍关闭：`retime.dart:49-51`（线性 rate ≤ 0 拒绝）、`:98-99`（`direction != 1` 抛 `RETIME_DIRECTION_UNSUPPORTED`）、`:114-115`（分段 v 非严格递增抛 `RETIME_NON_MONOTONE`）、`:75-76`，`local_admission.dart:343-345`，`speed_mapping_display.dart:53-54, 92-99`。
   - 结论：本切片**不打开旧开关、不改 `timeMap`、不改 `SpeedMappingDisplay`**，而是新增独立的专业面板 PEC 开关，只作用于节目画面取样。
2. **`preservePitch` 未接入任何音频处理**：`:657` 开关可写 `professionalData['clips'][clipId]['preservePitch']`，但 `:695-696` `d3-preserve-pitch-note` 写明「保调请求仅为元数据，需 DSP 后端，不改变输出音频」；`studio_nle_ops/lib/src/engine.dart:323-324` 对 `preservePitch` 抛 `pitchPreserveRuntimeClosed`。**决定：`preservePitch` 留在下一音频 PEC 切片，本切片不读、不写、不改其文案。**
3. **画面源时间公式**（单轨与多轨逐轨单轨副本共用）：
   - `timeline_graph.dart:307` 先按序列帧率 `Rounding.floor` 量化；
   - `timeline_graph.dart:346-351` 与 `:1021-1022`：`sourceTime = sourceRange.start + clipSourceOffsetAt(clip, tq − timelineRange.start, project)`；
   - `retime.dart:221-243`：有已准入 speedCurve 时用曲线并钳到曲线域；线性为 `rate * local`；分段线性钳到结点域；
   - 解码入口 `studio_sdk.dart:3870-3872` `previewAssetSource(point.assetId!, point.sourceTime, ...)`，`studio_sdk.dart:909` 仅拒绝 `time < 0`。
4. **节目音频不经过画面取样**：`audio_mix_recipe.dart:46-58` 与 `product_shell_program_audio_evaluator.dart:132, 161-163` 只读文档 `timeMap` 正速率，不读 `professionalData` 的倒放/定格。
5. **守卫位置**：单轨原生转场 `:304-307`；多轨在 `:954-956` 于 `point.secondary != null` 时统一拦截，位于上层 9 个分支（叠化 `:957`、划像 `:1077`、推移 `:1200`、滑动 `:1322`、叠色 `:1445`、光圈 `:1568`、时钟 `:1692`、亮度 `:1814`、缩放 `:1937`，各自 `continue` 在 `:1070, 1192, 1315, 1437, 1560, 1683, 1807, 1930, 2052`）之前；底轨转场 `:2054-2057`；嵌套 `_refuseNestedSnapshotEffects` `:694-714`，调用点 `:302`、`:936`。Web 导出守卫 `wasm_program_compositor.dart:236-275`（调节图层 `:260-275`），位于 `registerWasmEncodeS1Override` `:201` 内；Web 预览 `:57` 复用 `S1NativeCpuFrameSource`。

## 2. 范围

### 2.1 目标
1. 节目监视器预览与桌面离线导出共用 `S1NativeCpuFrameSource`，对视频片段按倒放/定格重映射**源取样时刻**，逐帧 PEC 一致。
2. 非法配置、全部原生转场、嵌套快照、Web 导出全部显式 fail-closed。
3. 诚实横幅如实写明「仅画面取样，音频不倒放、不定格静音，保调未接入」。

### 2.2 明确不做
- 不启用旧 `closed-legacy-reverse-disabled` / `closed-legacy-freeze-disabled`，不改 `ramp`，不实现文档级 P2 `timeMap` 倒放/定格/平滑曲线，不改 `SpeedMappingDisplay`。
- 不接入 `preservePitch`、倒放音频、定格静音、音频变速 DSP（下一音频 PEC 切片）。
- 不改变片段时长、不插入冻结段（Phase 28 `freezeHold` 规划器 `professional_workbench_controller.dart:12998-13027` 为仅报告用途，保持不变）。
- 不做光流补帧、GPU、Web 导出倒放/定格（Web 导出显式拒绝）。
- 不启动组 A 全量与组 B 六端全量可视化测试。

## 3. 数据契约与快照透传

### 3.1 `packages/studio_motion_fx`（新增 `lib/src/clip_retime.dart`，由 `studio_motion_fx.dart` 导出；纯 Dart、零 `dart:io`）
1. `ClipRetimeException(code, [detail])`，非法配置统一 `CLIP_RETIME_INVALID`。
2. 存储键：`professionalData['clips'][clipId]['pecReverse']`、`['pecFreeze']`。**不读旧键 `reverse` / `freeze`**（旧键可由 `professional_controller_test.dart:38-39` 一类调用写入，保持其无渲染效果）。
3. `extractClipRetimeByClipId(Object? rawClips, {Set<String>? clipIds})`：仅当 `pecReverse` 或 `pecFreeze` 存在且不为 `false` 时产出 `{'pecReverse': ..., 'pecFreeze': ...}` 深拷贝；非 bool 原样透传，解析时拒绝。
4. `ClipRetimeSpec.fromProfessionalClipConfig(raw)`：缺失或 `false` 视为关闭；任一键非 bool 抛 `CLIP_RETIME_INVALID`；`isIdentity => !reverse && !freeze`。

### 3.2 `packages/studio_document`
- `program_compositor_contract.dart:23` 之后新增 `final Map<String, Map<String, dynamic>>? clipRetimeByClipId;`，按 `:61-66` 同样深冻结；不引入 `studio_motion_fx`、零 `dart:io`（该文件现有 import 仅 `:1-2`）。
- `export_timeline_clone.dart`：在 `:72-86` 之后同样解析 `timeline['clipRetimeByClipId']`，并在 `:168` 之后传入快照。

### 3.3 `packages/studio_editor_ui`
- 预览：`program_compositor_monitor.dart` `_snapshotFromSession`（`:557`）在 `:615-618` 之后注入 `clipRetimeByClipId: extractClipRetimeByClipId(widget.session.professionalPanelPreview['clips'], clipIds: ...)`。监视器经 `session.addListener`（`:313, 323`）重建，无单独视觉指纹缓存需要扩展。
- 导出：`professional_workbench_controller.dart` `exportCloneTimelineFromSession()`（`:1532`）在 `:1578-1583` 之后写 `'clipRetimeByClipId'`；三处快照重建 `:1838`、`:1940`、`:5672` 旁透传 `clipRetimeByClipId`。
- 面板：在 `:656` 之后新增两个可用开关 `SwitchListTile(key: Key('d3-pec-reverse'), contentPadding: EdgeInsets.zero)`「倒放（仅画面）」与 `SwitchListTile(key: Key('d3-pec-freeze'), contentPadding: EdgeInsets.zero)`「定格（整段保持首帧，仅画面）」，经既有 `set`（`:2472-2500`）写入 `pecReverse` / `pecFreeze`，沿用撤销/重做。旧禁用开关（`closed-legacy-reverse-disabled` / `closed-legacy-freeze-disabled`）保持 `onChanged: null` 不变；`Key('d3-reverse-freeze-reason')`（`:690-692`）更新为诚实说明：
  `旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（仅画面）」「定格（整段保持首帧，仅画面）」开关（仅作用于 S1 节目画面取样，不影响音频）。`

## 4. 源时刻数学与合成器接入（`studio_sdk`）

### 4.1 精确公式
记片段 `timelineRange = [T0, T0 + D)`，序列帧率 `fps`，帧长 `Δ = fps.frameTime(1)`（`time.dart:84`），`tq = fps.quantize(t, floor)`。
- 视频片段时间线边界均在帧格上（`timeline_graph.dart:157-158`），故首个取样时刻 `tFirst = T0`；末个取样时刻 `tLast = fps.quantize(T0 + D, floor)`，若该值等于 `T0 + D` 则再减 `Δ`。
- 正向源时刻 `F(tq) = sourceRange.start + clipSourceOffsetAt(clip, tq − T0, project)`（含 speedCurve / 分段线性 / 线性 rate，沿用既有钳制）。
- **倒放**：`tq' = tFirst + tLast − tq`，源时刻 `= F(tq')`。首帧显示原末帧，末帧显示原首帧；结果必为该片段某个正向取样时刻，因此天然落在正向取样范围内，不额外钳到媒体时长。
- **定格**：源时刻 `= F(tFirst)`，整段保持首个取样帧；标签「定格 1 秒」只属于旧禁用开关，新开关不宣称 1 秒。
- **同时为真**：定格优先，源时刻 `= F(tFirst)`，倒放不改变结果。
- 变速：`F` 已含 rate / speedCurve，倒放与定格在其后镜像或保持，不改变速度大小。
- 动效/蒙版/调节图层关键帧：`_clipLocalTimeSec`（`:718-749`）仍按时间线本地时间 `tq − T0` 求值，**不随倒放/定格反向或冻结**。
- **实现方式（不得改写 `sourceRange.start`）**：`project_semantics.dart:177-178` 在 `ProjectDocument.fromJson`（`studio_document.dart:193-196`）中拒绝 `sourceRange.start < 0`（`INVALID_RANGE`），而倒放/定格所需的 `start' = 目标源时刻 − offset(u)` 在 `offset(u) > 目标源时刻` 时为负，因此取样副本改写 `sourceRange.start` 不可行；`timelineRange` 也不能平移（`validator.dart:393-396` 拒绝 `COLLISION` / `IMPLICIT_GAP`）。
- 改为**`Zone` 作用域解码时刻覆盖表**：新增 `packages/studio_sdk/lib/clip_retime_source_override.dart`，提供 `runWithClipRetimeSourceOverride<T>(Map<String, RationalTime> overrides, T Function() body)` 与 `resolveClipRetimeSourceTime(String? clipId, RationalTime fallback)`，通过私有 `Zone` 键传递 `clipId → 目标源时刻`。优点：① 不依赖 `ProjectDocument` 实例身份，即使 `previewTimelineDocumentAt`（`:3721`）/ `previewTimelineLayerDocumentAt`（`:3744`）内二次调用 `admitWorkbenchMediaForPictureSampling`（`:1427`）返回全新 `ProjectDocument.fromJson(json)` 实例，覆盖表依然准确生效；② 不同帧/并发合成各自隔离在独立 `Zone` 中，调用返回或抛异常时自动出栈，无残留、无并发互扰；③ 不写入文档、不持久化。
- 解码处只替换送入解码的源时刻，`point.opacityQ16`、`transform2d`、`rasterEffects` 与文档蒙版几何仍按原时间线时间求值，同步覆盖**全部 5 处解码调用点**：
  1. 桌面主解码：`studio_sdk.dart:3870-3872` `previewAssetSource(point.assetId!, resolveClipRetimeSourceTime(point.clipId, point.sourceTime), ...)`；
  2. 文档蒙版 G50 重解码：`studio_sdk.dart:2412-2422`（`_applyKeyframedClipMaskWithEffectsIfAny`）；
  3. 文档蒙版 G38 重解码：`studio_sdk.dart:2782-2792`（`_applyTransformedClipMaskWithEffectsIfAny`）；
  4. 文档蒙版 G34 重解码：`studio_sdk.dart:3193-3203`（`_applyClipMaskWithEffectsIfAny`）；
  5. Web 预览解码：`wasm_program_compositor.dart:176`。
- 范围边界：Foundation 路径的 `renderTimelineFromAudioClock`（`studio_editor_ui.dart:312`，解码位于 `studio_sdk.dart:816/837`）不经过 `S1NativeCpuFrameSource`，不在本切片范围内。
- 测试桩若忽略文档内容直接返回固定帧，则看不到倒放/定格；T5–T7 必须使用真实 `StudioWorkspace.previewTimelineDocumentAt` 解码路径。
- 图片片段：源时刻不影响静态画面，像素不变；但守卫仍按开关判定，图片片段启用倒放/定格时在转场、嵌套与 Web 导出中同样拒绝，非法配置仍校验。

### 4.2 接入点
- 单轨：在 `:299` 得到 `time` 后用 `graph` 求出当前片段与 `tq`，算出目标源时刻；转场点（`secondary != null`）先在 `:304-307` 拒绝。随后将 `:339`（`sampleDoc`）、`:399`（`doc`）与非黑底分支 `:483`（`layerDoc`）的取样调用包裹在 `runWithClipRetimeSourceOverride({clip.id: targetSourceTime}, () => ...)` 中。
- 多轨：每轨在 `:937` 得到 `point` 后计算目标源时刻；转场由 `:954-956` 与底轨 `:2054-2057` 先拒绝。普通取样 `:2094` 包裹在 `runWithClipRetimeSourceOverride({point.clipId!: targetSourceTime}, () => ...)` 中。上层调节图层不绘制自身源画面，覆盖对其无像素影响。
- `Zone` 作用域在同步/异步返回或异常退出时自动隔离，无需手动清除。
- 音频与字幕：不登记任何音频输入；字幕按时间线时间叠加与烧录，不随画面倒放。

### 4.3 Fail-closed 守卫
- 非法配置：`ClipRetimeException` 映射为 `StudioException('CLIP_RETIME_INVALID')`。
- 原生转场：新增 `_refuseNativeTransitionIfRetimed`，转场两腿任一 `pecReverse` 或 `pecFreeze` 为真即抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`，挂入单轨 `:304-307`、多轨上层统一拦截 `:954-956`（覆盖 9 个分支及其 `continue`）、底轨 `:2054-2057`。
- 嵌套：`_refuseNestedSnapshotEffects`（`:694-714`）增加非恒等 retime 检查，命中抛 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
- 根时间线上的嵌套序列片段（`source.kind == 'sequence'`）若自身启用倒放/定格，同样抛 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`，不静默正放。

## 5. 平台、音频、字幕与 UI 诚实边界

| 平台 | 预览 | 导出 |
| --- | --- | --- |
| 桌面 | `S1NativeCpuFrameSource` 实算倒放/定格 | `encodeS1` 复用同一源，逐帧一致 |
| Web | 预览经 `wasm_program_compositor.dart:57` 的 `S1NativeCpuFrameSource`，画面一致 | `:260-275` 之后新增守卫：非法抛 `CLIP_RETIME_INVALID`，启用倒放/定格抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED` |
| 移动端 | 复用纯 Dart 契约 | 不宣称真机验收 |

- **音频（明确决定）**：倒放/定格只改画面取样。带音频的视频片段启用后，节目音频仍按原方向、原时间、原速率播放；定格不静音。该差异由横幅明示，不静默。倒放音频、定格静音策略与 `preservePitch` 归入下一音频 PEC 切片。
- **字幕**：字幕时间不随画面倒放或定格，横幅不宣称字幕同步变化。
- `d3-motion-curve-banner`（`:669-670`）新完整文案，保留两条既有精确子串：
  `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（仅画面取样；片段音频仍按原方向与原时间播放），audio.gainDb 曲线已接入节目音频（保调未接入；单轨/底轨转场含非恒等动效/蒙版、全部原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- `motion-fx-honesty-badge`（`motion_fx_inspector_panel.dart:113`，外层 `Semantics(liveRegion: true)` 在 `:97-98`）新完整文案：
  `纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（仅画面取样，音频不倒放、不定格静音）；未接 GPU、未接 Web 导出，AI 分割未接线。`
- 需同步的整串断言：`group_b_pec_adjustment_layer_20261231_test.dart:129`（横幅整串）与 `:137`（徽章整串）、`motion_fx_inspector_panel_m30_20261226_test.dart:83`（徽章整串）。`group_b_step1_motion_mask_pec_20261228_test.dart:562` 与 `group_b_audio_pec_20261228_test.dart:347` 为子串断言，保持通过。

## 6. 计划改动文件清单

1. `packages/studio_motion_fx/lib/src/clip_retime.dart`（新增）
2. `packages/studio_motion_fx/lib/studio_motion_fx.dart`（导出）
3. `packages/studio_document/lib/program_compositor_contract.dart`
4. `packages/studio_document/lib/export_timeline_clone.dart`
5. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
6. `packages/studio_sdk/lib/clip_retime_source_override.dart`（新增，`Zone` 作用域解码时刻覆盖表）
7. `packages/studio_sdk/lib/studio_sdk.dart`（主解码 `:3870-3872` 及文档蒙版 G50 `:2412-2422`、G38 `:2782-2792`、G34 `:3193-3203` 全部 4 处源时刻覆写）
8. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`
9. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
10. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
11. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`
12. `apps/studio_web/lib/wasm_program_compositor.dart`（`:176` 预览解码源时刻覆盖；`:275` 之后 Web 导出守卫）
13. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`（仅同步 `:83`）
14. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（仅同步 `:129`、`:137`）
15. `packages/studio_motion_fx/test/clip_retime_20261231_test.dart`（新增 T1–T4）
16. `packages/studio_sdk/test/preview_export_consistency/clip_retime_compositor_pec_20261231_test.dart`（新增 T5–T7）
17. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart`（新增 T8）
18. `apps/studio_web/test/clip_retime_web_export_guard_20261231_test.dart`（新增 T9）

## 7. 定向测试计划（4/4 通过后编码并执行）

1. **T1**：提取只收 `pecReverse` / `pecFreeze`，忽略旧键 `reverse` / `freeze`，深拷贝且不改输入。
2. **T2**：解析缺失/false/true；非 bool 抛 `CLIP_RETIME_INVALID`；`isIdentity` 正确。
3. **T3**：倒放公式：首帧对应原末帧、末帧对应原首帧，含 rate = 2、speedCurve、分段线性，并核对视频片段时间线边界均在帧格上（`timeline_graph.dart:157-158`），故 `tFirst = T0`。
4. **T4**：定格整段等于首取样帧；倒放与定格同时为真时等于定格；关键帧本地时间不反向。
5. **T5**：单轨预览帧与 `encodeS1` 导出帧逐像素一致；覆盖目标源时刻小于正向 offset（不触发 `INVALID_RANGE`）、透明度/变换仍按原时间线时间，并覆盖**倒放/定格 + 文档蒙版**（验证蒙版重解码不覆盖倒放/定格像素）。
6. **T6**：多轨上层与底轨倒放/定格 PEC；覆盖二次准入（`admitWorkbenchMediaForPictureSampling` 返回全新 `ProjectDocument` 实例）场景确认 `Zone` 覆盖不丢失；同片段动效曲线仍按时间线本地时间；节目音频 PCM 与未启用时逐样本一致。
7. **T7**：单轨、底轨、上层 9 个原生转场分支中启用倒放或定格均抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`；嵌套快照抛 `UNSUPPORTED_EDIT_TECHNIQUE`；非法配置抛 `CLIP_RETIME_INVALID`。
8. **T8**：新开关写入 `pecReverse` / `pecFreeze`，预览快照与导出克隆均携带 `clipRetimeByClipId`，撤销/重做恢复；旧禁用开关仍 `onChanged == null`；390×844 与 1280×800 下两处横幅无溢出。
9. **T9**：经 `tryCreateWasmProgramCompositor` / `registerWasmEncodeS1Override` 真实入口，启用倒放/定格抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`，非法抛 `CLIP_RETIME_INVALID`，关闭时放行。
10. **T10**：回归 `group_b_step1_motion_mask_pec_20261228_test.dart`、`group_b_audio_pec_20261228_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart`、`group_b_pec_adjustment_layer_20261231_test.dart`、`clip_motion_mask_compositor_pec_20261228_test.dart`、`clip_adjustment_layer_compositor_pec_20261231_test.dart`、`capability_d3_motion_mask_20261228_test.dart`、`art_reachability/closed_items_wiring_test.dart`、`professional/professional_panels_test.dart`，以及 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）；改动与新增文件 `flutter analyze` 0 错误 0 警告。
