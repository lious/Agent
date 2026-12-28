# 组 B 第一步规划（R3）：动效、贝塞尔曲线与形状蒙版接入节目合成器（预览与导出一致 PEC）

- **状态**：R3 修订稿。R2（远端 `6548b29c380ca6be444a1bc7026b3219ccdc870e`）已写入美术设计对 R1 的必须修改：已落盘的 schema 错配曲线在读取时按桶键对应的注册 schema 于内存中修复后再求值。R3 再写入跨端对 R1 的另外两处必须修改：上层隔离腿转场中，左腿动效透明度只在混合前衰减左腿覆盖率 alpha，不乘进会作用于整张混合结果的 `point.opacityQ16`；非法蒙版与损坏曲线使用带错误码的 `ClipMotionMaskException`，由桌面合成器和 Web 导出覆盖映射为对应的 `StudioException`。须获**字幕导出、音频、跨端、美术设计 4/4 审核同意**后方可编码；未获 4/4 前不修改任何产品代码。R1 上音频、字幕导出同意，美术设计、跨端不同意。R2 未送审。四方须审核本 R3，不沿用对 R1 或 R2 的结论。
- **负责助手**：啾啾起草，按 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 4/4 → 编码 → 定向测试）执行。不合入 `main`。
- **基线**：远端 `origin/feat/studio-foundation-20261125` 顶端 `6548b29c380ca6be444a1bc7026b3219ccdc870e`（R2 规划）。产品代码与组 B 第一步调色落地提交 `12c74f04` 相同，其后 `60c5ce1e` 只更新了 `docs/plans/HANDOFF.md`。组 A 第 1–4 步已落地；组 A 第 5 步全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停；`timeline.audio.appendAsset` 保持不接线。
- **双总清单归属**：
  - 主归属：**组 B 第 1 项 · 时间线预览与导出一致（PEC）**（承接 `docs/plans/capability-d3-motion-mask-20261228-r2.md` §二 重要对齐声明单列后续「动效曲线与形状蒙版节目合成接线」）。
  - 关联项：**组 B 第 2 项 · 美术设计与商业化 UI 工作台**（使动效页的贝塞尔曲线与形状蒙版参数与主监视器、桌面离线导出使用同一套纯 Dart 求值器与坐标语义）。
- **不宣称整体 PEC 完成**：本切片完成后 `previewExportConsistent` 仍保持 `false`，不宣称整体 PEC 完成。

---

## 一、现状与缺口（基于 `12c74f04` 实码核对）

1. **动效页贝塞尔曲线与形状蒙版未进入节目预览与导出**：
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2158-2302` 与 `packages/studio_editor_ui/lib/professional_workbench_panels.dart:622-682` 中，片段级动效与形状蒙版配置存于 `session.professionalData['clips'][clipId]`：
     - 曲线：`config['curve']` 按所选属性 id 分桶（同时兼容旧版顶层含 `keys` 的单轨格式，`:2190-2201`），覆盖 `AnimatedPropertySchema.registered`（`packages/studio_motion_fx/lib/src/keyframes.dart:129-158`）全部 13 项注册属性：`opacity`、`crop.left`、`crop.right`、`crop.top`、`crop.bottom`、`position.x`、`position.y`、`anchor.x`、`anchor.y`、`scale.x`、`scale.y`、`rotation`、`audio.gainDb`。
     - 形状蒙版：`config['mask']`（`MaskShape` 枚举：`linear`/`rectangle`/`circle`/`ellipse`/`star`/`polygon`）、`config['feather']`（`[0, 1]`）、`config['maskInvert']`（`bool`），由 `packages/studio_motion_fx/lib/src/masks.dart:13-179` 的 `ShapeMask.coverageAt(x, y, time: t)` 提供确定性 CPU 覆盖率求值。
   - 当前上述配置仅传给 `MotionFxInspectorPanel`（`professional_workbench_panels.dart:670-681`）在页内显示与求值，**完全未进入** `ProgramCompositorMonitor`（`program_compositor_monitor.dart:519-564`）、离线导出（`encodeS1ProgramFrameSequence`）和 `S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）。
2. **两处潜藏实码缺陷（若直接接线将立即触发回归或崩溃）**：
   - **缺口 A（未配置蒙版误默认裁剪）**：`professional_workbench_controller.dart:2282-2302` 的 `masks` getter 在 `config['mask']` 缺失时回落为 `MaskShape.rectangle`（默认 `width=0.5, height=0.5`），`professional_workbench_panels.dart:622-628` 的下拉框也没有 `'none'` 项。若直接按 `masks` getter 接线，所有未设蒙版的既有工程与 PEC 回归用例都会被错误裁成中心 50% 矩形。
   - **缺口 B（非 `opacity` 属性曲线 schema 失配）**：`professional_workbench_controller.dart:2249-2258` 的 `motionTrack` 默认回落总是构造 `property: 'opacity'`（`schema: {id: 'opacity', min: 0, max: 1}`）；用户切换到 `position.x`/`rotation`/`scale.x` 等属性并在空轨上拖动曲线时，`writeMotionCurve`（`:2216-2222`）只改写 `json['property'] = selectedMotionProperty` 而未更新 `json['schema']`，导致 `KeyframeTrack.fromJson` 在 `keyframes.dart:238` 因 `schema.id != property` 抛出 `ArgumentError`（被 `:2211` 的 `catch (_)` 静默吞掉，保存重开后丢失）。
3. **节目合成快照、导出克隆与产品导出重建路径均未携带片段动效/蒙版配置**：
   - `packages/studio_document/lib/program_compositor_contract.dart:10-70`：`NormalizedTimelineSnapshot` 目前在 `12c74f04` 携带了 `clipColorGradesByClipId`，尚未携带 `clipMotionMasksByClipId`。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart` 有四处导出快照构造/重建点需要同步透传：`exportCloneTimelineFromSession`（`:1195-1225`）、`_snapshotFromTaskFixedTimeline`（`:1380-1396`）、`_exportComposeSnapshot`（`:1475-1490`）以及**产品导出重建快照**（`:3933-3942`，在调用 `doc.encodeS1ProgramFrameSequence` 前重新 `new NormalizedTimelineSnapshot(...)`）。
   - `packages/studio_document/lib/export_timeline_clone.dart`（`_snapshotFromTimeline` / `toNormalizedTimelineSnapshot`）目前透传 `clipColorGradesByClipId`，尚未透传 `clipMotionMasksByClipId`。
4. **预览与导出路径差异（含 Web 导出）**：
   - 桌面监视器、桌面离线导出（`encodeS1ProgramFrameSequence`）与 Web 监视器共用 `S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）与 `S1ProgramCompositor.composePixels`（`packages/studio_document/lib/s1_program_compositor.dart:131-146`）。
   - **Web 监视器注意**：`apps/studio_web/lib/wasm_program_compositor.dart:49-58` 构造 `S1NativeCpuFrameSource` 时**只传 `previewDocumentAt`，不传 `previewLayerDocumentAt`**。单轨黑色背景路径不得依赖 `previewLayerDocumentAt` 才能渲染蒙版/变换/透明度，否则 Web 监视器会触发 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。
   - **Web 导出不同**：`apps/studio_web/lib/main.dart:121` 注册 `registerWasmEncodeS1Override`（`apps/studio_web/lib/wasm_program_compositor.dart:160-350`），使用 `sm_export` 分段配方编码，仅用 `composePixels` 比对第 0 帧（`:307-313`）。其已在 `:192-199` 对非恒等 `clipColorGradesByClipId` 抛出 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`；本切片需对非恒等 `clipMotionMasksByClipId` 采取同等诚实拒绝，且不得从含 `dart:io` 的 `package:studio_sdk/studio_sdk.dart` 导入。
5. **与文档级蒙版及智能预渲染的关系**：
   - `InspectorClipMaskControls`（`professional_workbench_panels.dart:2296-2505`）写入 `nleDocument` 的文档级 `mask` 效果（无 `role:'mask'` 资源时为占位元数据 `assets/mask-a.png`，未渲染遮罩）；`studio_document/lib/s5_clip_mask_transform.dart` 与 `s5_clip_mask_keyframes.dart` 负责文档级 `role:'mask'` PNG 遮罩。本切片的 `professional` 形状蒙版不覆写 `nleDocument`。
   - `packages/studio_editor_ui/lib/workbench_session.dart:1989-2004` 的 `_extractVisualProfessionalForClip` 已将 `_professional['clips'][clipId]` 整体计入预渲染指纹，曲线与形状蒙版变更可触发预渲染失效。

---

## 二、本规划范围与具体改动设计

### 2.1 在 `studio_motion_fx` 新增统一纯 Dart 片段动效与形状蒙版求值器（单一真相源）

- 新增 `packages/studio_motion_fx/lib/src/clip_motion_mask.dart` 并由 `packages/studio_motion_fx/lib/studio_motion_fx.dart` 导出。`packages/studio_motion_fx` 已核实为纯 Dart、零依赖、无 `dart:io`（Web-safe）。
- 定义不可变规格类 `ClipMotionMaskSpec`（提供 `ClipMotionMaskSpec.fromProfessionalClipConfig(Map<String, dynamic> config)` 与快照白名单提取函数 `extractClipMotionMasksByClipId(Object? rawClips, {Set<String>? clipIds})`）：
  - **白名单读取键**：仅提取 `curve`、`mask`、`feather`、`maskInvert`（不提取 `adjustment`、`ramp`、`reverse`、`freeze`、`preservePitch` 等非本切片范围键）。
  - **形状蒙版启用判定（修复缺口 A）**：
    - 当 `config['mask']` 缺失、`null`、空串或 `'none'` 时，**不启用形状蒙版**（`mask == null`），即便 `feather` 或 `maskInvert` 有残留值也不产生裁剪（视为无蒙版，避免影响既有工程）。
    - 下拉框当前在未写入 `mask` 时显示 `rectangle`，但 `_choice` 只在用户改选时调用 `c.set`（`professional_workbench_panels.dart:545-552`），因此未改选不会把 `rectangle` 写入工程。改为默认显示 `'none'` 后，用户才能从关闭态明确选择 `rectangle`。已经保存的 `mask: 'rectangle'` 视为用户选择，接入后按矩形蒙版裁切。本切片不另加 `maskEnabled` 开关。
    - 当 `config['mask']` 为 `MaskShape.values` 中合法值（`linear`/`rectangle`/`circle`/`ellipse`/`star`/`polygon`）时，构造与 `ProfessionalWorkbenchController.masks` 相同几何参数的 `ShapeMask`（`centerX=0.5, centerY=0.5, width=0.5, height=0.5, feather=clamped[0,1], invert=maskInvert`，`polygon` 沿用默认三顶点 `[(-0.5,-0.5),(0.5,-0.5),(0,0.5)]`）。
    - 若 `config['mask']` 为非空未知字符串，抛出 `ClipMotionMaskException`，其 `code` 为 `CLIP_MOTION_MASK_INVALID`，不静默回落为 `rectangle`。不得只抛无法区分错误码的 `FormatException`。
  - **贝塞尔曲线解析与 12 项视觉属性语义（修复缺口 B）**：
    - 同时支持分桶格式 `config['curve'][propertyId]` 与旧版单轨格式 `config['curve']['keys']`。
    - 仅求值 12 项**视觉属性**（`opacity`、`crop.left`/`right`/`top`/`bottom`、`position.x`/`y`、`anchor.x`/`y`、`scale.x`/`y`、`rotation`）。`audio.gainDb` 属于节目音频管线，**不在本视频合成器切片求值**，保持参数态（见 §2.4、§五）。
    - **已落盘的 schema 错配曲线（缺口 B 的既有数据，R2 必须修改）**：`writeMotionCurve` 在非 `opacity` 属性上只改 `property`，把默认 opacity 轨的 `schema` 原样写入。这类桶现在被 `storedMotionCurve`（`professional_workbench_controller.dart:2211`）的 `catch` 当作没有曲线，节目画面仍按无本页曲线合成，工程仍可预览和导出。读取规则不得把这些工程变成监视器或桌面导出失败。
      - 分桶格式：以桶键为属性 id。若桶内 `property` 等于该桶键，且 `schema` 是对象、`schema.id` 不等于该属性，则只在内存中把 `schema` 换成 `AnimatedPropertySchema.registered(桶键).toJson()`，再调用 `KeyframeTrack.fromJson`。不因这次读取改写工程文件。
      - 旧版单轨格式（`config['curve']['keys']` 为列表）：以 `property`（缺省 `'opacity'`）为属性 id。若 `schema` 是对象且 `schema.id` 不等于该属性，同样在内存中换成 `AnimatedPropertySchema.registered(该属性).toJson()` 后再解析。
      - 修复成功后按该属性求值，曲线进入节目画面；不是继续忽略这条曲线。动效页 `storedMotionCurve` 使用同一修复，使页面显示与节目求值一致。
      - 修复后仍不合法的数据继续拒绝：JSON 损坏、关键帧为空、时间不严格递增、数值超出该属性注册范围，或分桶内 `property` 与桶键不一致，抛出 `ClipMotionMaskException`，其 `code` 为 `CLIP_MOTION_CURVE_INVALID`。`schema` 缺失或不是对象，也按损坏拒绝，不属于这次写入缺陷留下的「schema 仍是 opacity」形态。
    - 除上述可修复的 schema 错配外，若某视觉属性桶存在但 JSON 损坏、时间不单调或数值越界，抛出 `ClipMotionMaskException`，其 `code` 为 `CLIP_MOTION_CURVE_INVALID`，不静默丢弃曲线。
  - **可区分的错误类型与两端映射（R3）**：
    - `packages/studio_motion_fx` 目前没有依赖，也不依赖 `studio_contracts`。在 `clip_motion_mask.dart` 定义 `final class ClipMotionMaskException implements Exception`，字段 `final String code`，取值只能是 `CLIP_MOTION_MASK_INVALID` 或 `CLIP_MOTION_CURVE_INVALID`。不为此给 `studio_motion_fx` 增加 `studio_contracts` 依赖，也不改它的 `pubspec.yaml`。
    - `ClipMotionMaskSpec.fromProfessionalClipConfig` 与 `isIdentity` 在配置非法时抛出上述异常，不抛裸 `FormatException`。
    - `S1NativeCpuFrameSource` 捕获 `ClipMotionMaskException`，改抛 `StudioException(error.code)`。桌面监视器与桌面导出因此得到 `CLIP_MOTION_MASK_INVALID` 或 `CLIP_MOTION_CURVE_INVALID`。
    - Web 导出覆盖调用 `ClipMotionMaskSpec.fromProfessionalClipConfig(raw).isIdentity` 时同样捕获 `ClipMotionMaskException`，改抛 `StudioException(error.code)`。非法配置不得以未映射的 `ClipMotionMaskException` 或 `FormatException` 离开 Web 导出。
    - `ClipMotionMaskException` 与 `ClipMotionMaskSpec` 一起从 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 导出，供 Web 覆盖捕获。Web 不直接导入 `studio_motion_fx`。
    - 统一默认值与坐标约定：
      - `opacity`：`[0, 1]`，默认 `1.0`；
      - `crop.left`/`right`/`top`/`bottom`：`[0, 1]`，默认 `0.0`（归一化片段边缘裁切比例；`left + right >= 1` 或 `top + bottom >= 1` 时整帧透明）；
      - `anchor.x`/`anchor.y`：归一化锚点，默认 `(0.5, 0.5)`；
      - `position.x`/`position.y`：相对片段宽高的归一化平移量，默认 `(0.0, 0.0)`；
      - `scale.x`/`scale.y`：绕锚点缩放系数，默认 `(1.0, 1.0)`（`|scale| < 1e-6` 时退化为全透明，避免除零/NaN）；
      - `rotation`：绕锚点顺时针旋转角度（degrees），默认 `0.0`。
  - **统一恒等判定（`bool get isIdentity`）**：
    - 仅当 `mask == null`、且 12 项视觉属性均不存在或所有关键帧值恒等于各自默认值（对 `anchor.x`/`anchor.y`，只要 `scale==(1,1)` 且 `rotation==0` 则锚点变化不影响输出，仍为恒等）时返回 `true`。
    - `audio.gainDb` 桶的有无不影响视觉 `isIdentity`。
    - 桌面预览、桌面导出与 Web 导出拒绝必须共用同一个 `ClipMotionMaskSpec.isIdentity`，严禁在 Web 覆盖另写判断。
- 提供纯 Dart 确定性 CPU 求值函数 `applyClipMotionMaskToRgba8({required Uint8List rgba, required int width, required int height, required ClipMotionMaskSpec spec, required double localTimeSec})`：
  - 返回 `({Uint8List rgba, double opacityFactor})`：
    1. **片段内时间采样**：以 `KeyframeEvaluator().evaluate(track, localTimeSec)` 计算当前帧 12 项视觉属性值（`localTimeSec = max(0.0, seconds(deliveryTime - clipStart))`，其中 `seconds(q) = q.n / q.d`。`Q` 没有 `toDouble()`）。
    2. **边缘裁切（Crop）与形状蒙版（Shape Mask）**：在片段归一化坐标 `u = (x + 0.5) / width`、`v = (y + 0.5) / height` 上计算裁切掩码（`u in [cropLeft, 1 - cropRight] && v in [cropTop, 1 - cropBottom]`）与 `ShapeMask.coverageAt(u, v, time: localTimeSec)`，将原像素覆盖率 alpha 按 `round(a * cropMask * maskCov)` 调制（保留 straight RGB，不预乘污染色值）。
    3. **2D 变换（Transform）**：当 `position != (0,0)` 或 `scale != (1,1)` 或 `rotation != 0` 时，按逆映射（先减平移，再绕 `(anchorX * w, anchorY * h)` 逆旋转 `-rotation`、逆缩放 `1/scaleX, 1/scaleY`）在 straight RGBA 上做确定性双线性采样；越界像素输出 `[0, 0, 0, 0]`。
    4. **透明度因子（Opacity）**：返回 `opacityFactor`（`[0, 1]`），由合成器与文档 `point.opacityQ16` 乘法合并为 `effectiveOpacityQ16 = (point.opacityQ16 * opacityFactor).round().clamp(0, 65536)`，避免对文档已有 `AdmittedKeyframeChannel.opacity` 的静默覆盖或二次 sRGB 失真。
- 修复 `professional_workbench_controller.dart:2216-2258` 的 `motionTrack` 与 `writeMotionCurve`：按 `selectedMotionProperty` 构造对应的 `AnimatedPropertySchema.registered(selectedMotionProperty)` 与默认恒等关键帧，并在写入时同步写入正确的 `schema`；修复 `masks` getter（`:2282-2302`）：当 `config['mask']` 缺失或为 `'none'` 时返回空 `MaskStack(const [])`。

### 2.2 节目合成快照、导出克隆与产品导出重建全链路透传

- `packages/studio_document/lib/program_compositor_contract.dart`：`NormalizedTimelineSnapshot` 新增可选字段 `final Map<String, Map<String, dynamic>>? clipMotionMasksByClipId;`（默认 `null`，向后兼容全部既有构造与测试）。
- 预览路径（`packages/studio_editor_ui/lib/program_compositor_monitor.dart:519-564`）：`_snapshotFromSession` 调用 `extractClipMotionMasksByClipId(widget.session.professionalPanelPreview['clips'], clipIds: ...)` 填充 `clipMotionMasksByClipId`，确保拖动贝塞尔手柄或羽化滑条时监视器实时预览同值更新。
- 导出路径（`packages/studio_editor_ui/lib/professional_workbench_controller.dart` 与 `packages/studio_document/lib/export_timeline_clone.dart`）：
  - `exportCloneTimelineFromSession()`（`:1195-1225`）新增 `'clipMotionMasksByClipId'` 字段，从 `session.professionalData['clips']` 深拷贝各片段白名单键。
  - `ExportTimelineClone`（`export_timeline_clone.dart`）在 `_snapshotFromTimeline` / `toNormalizedTimelineSnapshot` 中透传 `clipMotionMasksByClipId`。
  - `_snapshotFromTaskFixedTimeline`（`:1380-1396`）与 `_exportComposeSnapshot`（`:1475-1490`）必须透传 `clipMotionMasksByClipId: base.clipMotionMasksByClipId`。
  - **产品导出重建快照红线（`:3933-3942`）**：调用 `doc.encodeS1ProgramFrameSequence` 前重新构造 `NormalizedTimelineSnapshot` 时，**必须**一并传入 `clipMotionMasksByClipId: snapshot.clipMotionMasksByClipId`（与 `clipColorGradesByClipId` 并列）。若此处漏传，冻结快照里的动效曲线与形状蒙版会在真正编码前及 Web 导出拒绝检查前被静默丢弃。

### 2.3 `S1NativeCpuFrameSource` 按片段接入点与相对调色的管线顺序

- `packages/studio_sdk/pubspec.yaml` 增加本地 workspace 依赖 `studio_motion_fx: { path: ../studio_motion_fx }`。
- `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 导出 `ClipMotionMaskSpec`（与已有的 `export 'package:studio_color_hdr/studio_color_hdr.dart' show ClipColorGradeSpec;` 并列），供 Web 导出覆盖复用，**不通过 `studio_sdk.dart` barrel 导出**。
- **严格管线顺序（相对已落地 `12c74f04` 片段调色）**：
  ```
  片段源解码 (previewDocumentAt / previewLayerDocumentAt)
    → 片段调色 (_gradeClipRgba: Input LUT → 色轮 → HSL → 亮度/RGB 曲线 → Creative LUT → Output LUT)
    → 片段动效与形状蒙版 (_applyClipMotionMaskRgba: Crop → ShapeMask 覆盖率调制 → 2D 变换，输出 straight RGBA + motionOpacity)
    → 画布适配 (fitProgramRgbaIntoOutput，含非恒等动效/蒙版时 padAlpha: 0)
    → 线性光合成 (effectiveOpacityQ16 = point.opacityQ16 × motionOpacity，叠在背景布或下层轨道上)
    → 序列级 File LUT (_applyFileLutsIfAny)
    → 字幕叠加 (_drawCaptionsIfAny)
    → YUV420 BT.709 limited
  ```
  - **原因**：调色在动效/蒙版与 `fitProgramRgbaIntoOutput` 之前执行，确保蒙版外区域、裁切外区域、2D 变换移出区域以及 letterbox 黑边/G15 非黑背景布**永不被 Lift 或 LUT 染灰**；同时蒙版与裁切在片段自身归一化坐标系 `[0,1]×[0,1]` 中求值，与 `ShapeMask` 契约一致。
- **片段本地时间（`localTimeSec`）单一算法**：
  - 在 `S1NativeCpuFrameSource` 中由 `docJson`（监视器为 `liveDocument`，导出为 `fixedProjectJson`）查找 `clipId` 所在 item 的 `timelineRange['start']`（`Q`），计算 `localTimeSec = max(0.0, seconds(time - clipStart))`，其中 `seconds(q) = q.n / q.d`。`Q` 没有 `toDouble()`，换算结果与动效页播放头使用的秒一致。预览与导出采用完全相同的 `Q` 交付帧网格与 `clipStart`，确保关键帧采样时间逐位一致。
- **分路径规则**：
  1. **单轨无转场 · 黑色背景（`!point.isGap && point.secondary == null && _isOpaqueBlack(singleBackground)`）**：
     - 若 `ClipMotionMaskSpec.isIdentity == true`：零开销走既有路径，不改写采样文档，也不再次叠加不透明度。
     - 若非恒等：当前这条路径的画面来自函数开头的 `previewDocumentAt(doc, time)`（`s1_native_cpu_frame_source.dart:186`）。桌面 `previewTimelineDocumentAt` 在 `layerCoverage` 为 false 时把 `point.opacityQ16` 传给 `previewAssetSource`（`studio_sdk.dart:3810`）；Web `wasmPreviewDocumentAt` 在 `point.opacityQ16 != 65536` 时把该值写入预览配方（`wasm_program_compositor.dart:134`）。因此这次采样已经把文档不透明度合成进画面。非恒等动效不得把该结果再按 `point.opacityQ16` 叠一次。
     - 非恒等时的采样改为：若原始 `point.opacityQ16 != 65536`，先用 `projectJsonWithFullOpacityForTrackStack`（`packages/studio_document/lib/s5_video_track_stack.dart:110-134`）得到该片段满不透明度的文档，再调用同一个 `previewDocumentAt`；若本来就是满不透明度，直接用原文档。**不依赖 `previewLayerDocumentAt`**，因为 Web 监视器构造 `S1NativeCpuFrameSource` 时只传 `previewDocumentAt`（`wasm_program_compositor.dart:51-58`）。
     - 然后先 `_gradeClipRgba`，再 `_applyClipMotionMaskRgba`，随后 `fitProgramRgbaIntoOutput(..., padAlpha: 0)`，并调用 `_stackOverBackground`。传入图层的不透明度是 `effectiveOpacityQ16 = (point.opacityQ16 * motionOpacity).round().clamp(0, 65536)`，其中 `point.opacityQ16` 取自改写前的原始采样点，文档不透明度只在这一次线性光合成中应用。`motionOpacity` 是动效透明度因子。
  2. **单轨无转场 · 非黑背景（G15）**：
     - 该路径已经在 `point.opacityQ16 != 65536` 时用 `projectJsonWithFullOpacityForTrackStack` 采样满不透明度图层，再把 `point.opacityQ16` 交给 `_stackOverBackground`（`s1_native_cpu_frame_source.dart:245-284`）。在 `previewLayerDocumentAt` 采样后、`_gradeClipRgba` 之后、`fitProgramRgbaIntoOutput(..., padAlpha: 0)` 之前执行 `_applyClipMotionMaskRgba`，并将 `effectiveOpacityQ16 = point.opacityQ16 × motionOpacity` 传入 `_stackOverBackground`。蒙版/裁切/变换露出的透明区自然显示 G15 背景布。
  3. **空白区（`point.isGap`）**：无片段，不应用动效/蒙版，背景保持纯背景色。
  4. **多轨堆叠无转场（`_composeStackedVideoTracks`, `point.secondary == null`）**：
     - 在每个可见轨道的 `_gradeClipRgba` 之后、`fitProgramRgbaIntoOutput(..., padAlpha: 0)` 之前执行 `_applyClipMotionMaskRgba`，并以 `effectiveOpacityQ16` 加入线性光叠层；上轨被蒙版/裁切/缩放露出的区域透出下层轨道。
  5. **多轨上层隔离腿转场（`s1_native_cpu_frame_source.dart:495-1315` 的 9 种转场：dissolve/wipe/push/slide/dip/iris/clock/luma/zoom）**：
     - 分别在左右两腿的 `_gradeClipRgba` 之后、各自 `fitProgramRgbaIntoOutput` 之前，使用各自 `point.clipId`/`rightPoint.clipId` 与各自的 `localTimeSec` 执行 `_applyClipMotionMaskRgba`。
     - 九种 `compose*CoverageLayer` 只接收右腿的 `rightOpacityQ16` 或 `incomingOpacityQ16`。随后 `layers.add((rgba: ..., opacityQ16: point.opacityQ16))` 把 `point.opacityQ16` 乘到整张已混合结果上，其中包含右腿；dip-to-color 还包含纯色帧。见 `s1_native_cpu_frame_source.dart:539-547`、`633-642`、`729-738`、`824-833`、`920-929`、`1016-1025`、`1113-1122`、`1208-1218`、`1304-1313`。
     - **左腿**：不得把左腿 `opacityFactor` 乘入 `point.opacityQ16`。在混合前，只把左腿 straight RGBA 的覆盖率 alpha 按 `round(alpha * leftOpacityFactor).clamp(0, 255)` 衰减，RGB 不变。`layers.add` 继续使用原来的 `point.opacityQ16`。这样左腿动效透明度不会连带衰减右腿，也不会衰减 dip-to-color 的纯色帧。
     - **右腿**：右腿 `opacityFactor` 只作用在右腿。传入混合函数的右腿不透明度为 `(rightPoint.opacityQ16 * rightOpacityFactor).round().clamp(0, 65536)`，作为 `rightOpacityQ16` 或 `incomingOpacityQ16`。不改左腿，也不改 `layers.add` 的 `point.opacityQ16`。
  6. **单轨或底轨原生融合转场（`point.secondary != null` 且未在 Dart 侧拆腿）**：
     - 两腿均恒等时走既有路径，零行为变化。
     - 任一腿含非恒等动效/蒙版时，**诚实拒绝**并抛出 `StudioException('CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED')`（与 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED` 对称）。

### 2.4 动效页 UI 修正与诚实文案更新

- `packages/studio_editor_ui/lib/professional_workbench_panels.dart:622-667`：
  - 「形状蒙版」下拉选项改为 `['none', ...motion.MaskShape.values.map((v) => v.name)]`，默认 `'none'`。
  - 顶部横幅 `d3-motion-curve-banner` 更新为：「12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出（`audio.gainDb` 曲线、调节图层、倒放/定格/保调未接入；单轨/底轨转场与 Web 导出含非恒等动效/蒙版时显式拒绝）」。
  - `motionPropertyStatus`（`professional_workbench_controller.dart:2224-2235`）按实更新：
    - 12 项视觉属性标明「本页曲线已接入节目监视器与桌面导出（Web 导出与单轨/底轨转场含曲线时显式拒绝）」（`opacity` 同时保留「文档通道已接入」说明）；
    - `audio.gainDb` 保持「文档增益关键帧已接入；本页曲线仅参数，未进入节目音频」。
  - `d3-professional-mask-boundary` 更新为明确说明：本页形状蒙版已接入节目监视器与桌面导出，但不覆写 `nleDocument` 文档级 `mask` 效果；占位元数据 `assets/mask-a.png` 仍未渲染遮罩。
- `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart:117-120`：`motion-fx-honesty-badge` 更新为反映 CPU 节目接线现状，并继续诚实声明未接 GPU、未接 Web 导出、调节图层与 AI 分割未接线。

### 2.5 Web 导出：本切片不把片段动效/蒙版接入 `sm_export`

- 本切片不改 Web 导出成片的 `sm_export` 分段配方，不把片段贝塞尔曲线或形状蒙版写入 `sm_export`。
- 在 `apps/studio_web/lib/wasm_program_compositor.dart` 的 `registerWasmEncodeS1Override` 内（紧接 `:192-199` 的 `clipColorGradesByClipId` 检查），遍历 `snapshot.clipMotionMasksByClipId?.values`：任一片段 `!ClipMotionMaskSpec.fromProfessionalClipConfig(raw).isIdentity` 时，抛出 `StudioException('CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED')`，不产出文件，也不静默导出未应用动效/蒙版的成片。解析抛出 `ClipMotionMaskException` 时，捕获并改抛 `StudioException(error.code)`，错误码为 `CLIP_MOTION_MASK_INVALID` 或 `CLIP_MOTION_CURVE_INVALID`，与桌面端一致。
- **Web 导入约束**：`wasm_program_compositor.dart:12-13` 已导入 `package:studio_sdk/s1_native_cpu_frame_source.dart`（无 `dart:io`），仅需把 `ClipMotionMaskSpec` 和 `ClipMotionMaskException` 加入现有 `show` 列表（`show ClipColorGradeSpec, ClipMotionMaskException, ClipMotionMaskSpec, S1NativeCpuFrameSource`）。**严禁**导入 `package:studio_sdk/studio_sdk.dart`（含 `dart:io`，且被 `apps/studio_web/test/wasm_program_compositor_wiring_test.dart:33` 明确禁止），也无需改动 `apps/studio_web/pubspec.yaml`。
- 全部片段恒等或无动效/蒙版配置时，Web 导出保持现有行为；Web 监视器继续走 `S1NativeCpuFrameSource`，按 §2.3 应用动效与形状蒙版。

---

## 三、文件边界（4/4 审核通过前不修改任何代码）

1. `packages/studio_motion_fx/lib/src/clip_motion_mask.dart`（新增）
2. `packages/studio_motion_fx/lib/studio_motion_fx.dart`（导出新文件）
3. `packages/studio_document/lib/program_compositor_contract.dart`（`NormalizedTimelineSnapshot` 新增可选 `clipMotionMasksByClipId`）
4. `packages/studio_document/lib/export_timeline_clone.dart`（透传冻结的 `clipMotionMasksByClipId`）
5. `packages/studio_sdk/pubspec.yaml`（添加 `studio_motion_fx` workspace 依赖）
6. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（导出 `ClipMotionMaskSpec` 与 `ClipMotionMaskException`；捕获后者并映射为 `StudioException(error.code)`；在 `_gradeClipRgba` 之后按片段调用 `_applyClipMotionMaskRgba`；上层隔离腿转场按 §2.3 第 5 条分别处理左右腿透明度；单轨/底轨转场诚实拒绝）
7. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（`_snapshotFromSession` 提取 `clipMotionMasksByClipId`）
8. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（修复 `motionTrack`/`writeMotionCurve`/`masks` 默认值；导出克隆与三处快照重建含 `:3933-3942` 透传 `clipMotionMasksByClipId`）
9. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（形状蒙版下拉增 `'none'` 默认项；更新状态说明文案）
10. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（仅更新 `motion-fx-honesty-badge` 文案）
11. `apps/studio_web/lib/wasm_program_compositor.dart`（仅从 `s1_native_cpu_frame_source.dart` 引入 `ClipMotionMaskSpec` 与 `ClipMotionMaskException`，在 Web 导出覆盖中对非恒等动效/蒙版显式拒绝，并把 `ClipMotionMaskException` 映射为对应的 `StudioException`）
12. 新增定向测试文件：
    - `packages/studio_motion_fx/test/clip_motion_mask_20261228_test.dart`
    - `packages/studio_sdk/test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart`
    - `packages/studio_editor_ui/test/group_b_step1_motion_mask_pec_20261228_test.dart`
13. 既有测试同步核对（均已核实精确文件名）：
    - `packages/studio_editor_ui/test/capability_d3_motion_mask_20261228_test.dart`（同步 T3 属性状态文案断言；确认 T1/T2/T4/T5/T6 仍通过）
    - `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`（如 `motion-fx-honesty-badge` 文案断言受影响则同步更新）
    - `apps/studio_web/test/wasm_program_compositor_wiring_test.dart`（确认不引入 `dart:io` 与 `studio_sdk.dart` barrel）

**明确不触碰**：`schemas/project.schema.json`、SQLite `user_version=9`、`native/`、`packages/studio_media/lib/audio_pipeline.dart`、`packages/studio_document/pubspec.yaml`、`apps/studio_web/pubspec.yaml`、`packages/studio_interchange`、`timeline.audio.appendAsset`。

---

## 四、定向测试矩阵

| 编号 | 验证目标 | 关键断言 |
| --- | --- | --- |
| T1 | 单一真相源与 12 项视觉属性 / 形状蒙版求值 | 覆盖 `opacity`、`crop.*`、`position.*`、`anchor.*`、`scale.*`、`rotation` 与 6 种 `MaskShape`（含 `feather`、`maskInvert`），`applyClipMotionMaskToRgba8` 与 `S1ProgramCompositor.composePixels` 输出逐像素一致；缺省或 `mask='none'` 时 `isIdentity == true`；仅设 `audio.gainDb` 曲线时视觉 `isIdentity == true` |
| T2 | 相对片段调色的管线顺序 | 同时启用正 `lift`（如 `+0.25`）与 `circle` 形状蒙版 / `crop.left=0.25` / `scale.x=0.5`：蒙版内有效像素变亮，蒙版外/裁切外/letterbox 区域保持纯背景色（黑或 G15 自定义背景），**不被 Lift/LUT 染灰** |
| T3 | 预览与导出逐像素一致（产品导出路径） | 同一含贝塞尔缓动曲线（在不同交付帧 `f=0, f=15, f=29` 采样不同值）与 `ellipse` 羽化蒙版的工程，经 `ProgramCompositorMonitor` 与产品导出路径（必须经过 `professional_workbench_controller.dart:3933-3942` 快照重建）产出画面逐字节一致；断言实际传入 `encodeS1ProgramFrameSequence` 的快照保留 `clipMotionMasksByClipId` |
| T4 | 导出克隆冻结隔离 | 导出启动冻结 `ExportTaskFixedContent` 后，修改工作台曲线手柄与形状蒙版参数，经过 `:3933-3942` 重建送入编码的快照仍按启动时冻结配置合成，不受后续编辑污染 |
| T5 | 修复非 `opacity` 曲线 schema 落盘与重开，并读取已落盘的错配曲线 | 切换到 `position.x`、`scale.x`、`rotation`、`crop.left` 编辑曲线并保存重开，不再因 `schema.id != property` 丢弃；撤销恢复正常。另构造修复前已落盘的桶：`property` 为 `position.x`、`schema.id` 为 `opacity`。监视器与桌面导出不得因此失败；读取后按 `position.x` 的注册 schema 求值，画面与同一条曲线在 schema 正确时一致。动效页 `storedMotionCurve('position.x')` 也能读到该曲线 |
| T6 | 多轨透明叠层与上层隔离腿转场 | 双轨工程中上轨应用 `circle` 蒙版或 `scale=0.5` 透出下轨画面；上层 cross-dissolve / wipe 转场左右两腿分别按各自 `clipId` 与各自 `localTimeSec` 求值动效/蒙版后再混合。左腿 opacity 曲线变化只改变左腿可见度，不改变右腿可见度；dip-to-color 的纯色帧不因左腿 opacity 曲线变暗。右腿 opacity 曲线只改变右腿 |
| T7 | 单轨/底轨原生转场诚实拒绝与非法配置拒绝 | 单轨原生转场两腿恒等时正常通过，任一腿非恒等时抛出 `StudioException('CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED')`；未知 `mask` 字符串在桌面监视器、桌面导出和 Web 导出都得到 `StudioException('CLIP_MOTION_MASK_INVALID')`。损坏曲线桶（时间不单调、数值越界、JSON 损坏，或分桶内 `property` 与桶键不一致）在这三处都得到 `StudioException('CLIP_MOTION_CURVE_INVALID')`。Web 导出不得漏出未映射的 `ClipMotionMaskException`。仅 `schema.id` 与属性不一致、且桶内 `property` 等于桶键的已落盘曲线不走这条拒绝，按 T5 修复后求值 |
| T8 | 恒等快路径与既有 PEC 回归 | 无动效/蒙版配置或 `mask='none'` 的既有工程走 `isIdentity` 快路径，从仓库根目录运行 `packages/studio_sdk/test/preview_export_consistency/`、`packages/studio_document/test/preview_export_consistency/` 与 `group_b_step1_color_grade_pec_20261228_test.dart` 全部通过 |
| T9 | Web 导出拒绝非恒等动效/蒙版 | Web 导出覆盖在任一片段 `clipMotionMasksByClipId` 非恒等时抛出 `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`，不产出文件；全部恒等或仅含 `audio.gainDb` 曲线时保持现有行为 |

---

## 五、明确不做与诚实边界

- **不做 `audio.gainDb` 本页曲线接入节目音频**（留待后续音频 PEC 切片与 D5-r4 统筹处理，本切片不改 `packages/studio_media/lib/audio_pipeline.dart`）。
- **不做调节图层（`adjustment` / `AdjustmentLayerClip`）节目合成接线**（仍为检查器参数预览）。
- **不做单轨/底轨原生转场的拆腿动效/蒙版合成**（含非恒等动效/蒙版时显式拒绝 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`）。
- **不做 Web 导出成片的动效/蒙版写入 `sm_export`**（含非恒等动效/蒙版时显式拒绝 `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`）。
- **不做文档级占位蒙版 `assets/mask-a.png` 伪造渲染**，不实现倒放、定格、保调 DSP、光流补帧、AI 分割或自动跟踪（无授权权重）。
- **文档级变换与本页动效串联，不互相覆盖**：采样阶段已经应用的文档级 `transform2d`、裁切和 `role: 'mask'` 遮罩保持不变。本页曲线和形状蒙版在调色之后、画布适配之前继续作用在该采样结果上。两者同时存在时允许串联，不因同时存在而拒绝。
- **不改贝塞尔画布纵轴范围**：`bezier_curve_editor_card.dart` 现有纵轴显示范围保持不变。本切片只把已保存的曲线数值接入节目求值，不改画布交互。
- **不做 GPU/Shader 或原生 C++（`native/`）改写**；桌面预览、桌面导出与 Web 监视器共用纯 Dart CPU 求值器。
- **不宣称整体 PEC 完成（`previewExportConsistent` 保持 `false`）**，不启动已暂停的组 A 第 5 步全量测试和组 B 第 4 项六端全量可视化交互测试。
- **不改 `timeline.audio.appendAsset`**（继续保持不接线）。
- **审核硬性门禁**：本规划为啾啾起草，必须经**字幕导出、音频、跨端、美术设计 4/4 审核同意**后方可编码。本 R3 只修订规划，未改动任何产品代码。
