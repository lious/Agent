# 组 B 第一步规划（R3）：调色页分级接入节目合成器（预览与导出一致 PEC）

- **状态**：R4 修订稿，待字幕导出、音频、跨端、美术设计四方 4/4 审核。未获 4/4 前不编码。R3 在远端 `95f6485f`。字幕导出不同意 R3：Web 导出覆盖不能从 `packages/studio_sdk/lib/studio_sdk.dart` 取得 `ClipColorGradeSpec`，因为该 barrel 无条件导入 `dart:io`。跨端已同意 R3。
- **基线**：组 A 第 4 步代码在远端 `45f29775`。R1 规划在远端 `6033b382`。R2 规划在远端 `d9dd1bfc`。R3 规划在远端 `95f6485f`。修订时远端 `feat/studio-foundation-20261125` 顶端是 `95f6485f`。组 A 第 1–4 步已落地。组 A 第 5 步全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停。`timeline.audio.appendAsset` 保持不接线。
- **双总清单归属**：
  - 主归属：**组 B 第 1 项 · 时间线预览与导出一致（PEC）**（承接 `docs/plans/capability-d4-color-scopes-hdr-20261228-r2.md` §3.2 单列后续「P-013 / P-014 节目接线」）。
  - 关联项：**组 B 第 2 项 · 美术设计与商业化 UI 工作台**（使调色页缩略图/示波器与主监视器、导出画面使用同一套调色管线顺序与求值器）。
- **流程**：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 4/4 → 编码 → 定向测试）。不合入 `main`。

---

## 一、现状与缺口（基于 `45f29775` 实码核对）

1. **调色页分级结果未进入节目预览与导出**：
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2398-2612` 中，片段级调色配置存于 `session.professionalData['clips'][clipId]`，包含：
     - 三段 LUT：`inputLut` / `creativeLut` / `outputLut`（预设 `identity` / `warm`）、`*Data`（`cubeText` / `name` / `size`）、`*Bypass`、`*Strength`；
     - 9 通道色轮：`lift` / `gamma` / `gain` 主值 + `liftR/G/B`、`gammaR/G/B`、`gainR/G/B` 偏移，由 `colorWheelChannelFinal`（`:2061-2078`）按 `ColorWheelGroupSpec` 区间夹取；
     - HSL：`hue`、`saturation`、`lightness`；
     - 亮度与 RGB 分通道曲线：`rgbCurve`（`linear` / `contrast` 兼容回落）与 `lumaCurvePoints` / `redCurvePoints` / `greenCurvePoints` / `blueCurvePoints`（经 `MonotoneCubicSpline` 保单调三次插值）。
   - `gradedPixels`（`:2565-2611`）仅用于调色页缩略图与 `scopes`（`:2614-2622`），不进入节目监视器（`ProgramCompositorMonitor`）和离线导出（`encodeS1ProgramFrameSequence`）。
2. **调色页 `gradedPixels` 当前管线顺序与 D4-r2 §3.2 不一致**：
   - 当前 `gradedPixels`（`professional_workbench_controller.dart:2601-2604`）执行顺序为：`inputLut → creativeLut → outputLut → wheels → hsl → curves`。
   - 已获 4/4 的 `docs/plans/capability-d4-color-scopes-hdr-20261228-r2.md` §3.2 规定的节目接线顺序为：`源 → Input LUT → 色轮 → HSL/曲线 → Creative LUT → Output LUT → 字幕叠加`。
   - 若不统一求值顺序，调色页示波器/缩略图将与节目监视器及导出画面出现色偏分歧。
3. **节目合成快照与导出克隆未携带片段级调色配置**：
   - `packages/studio_document/lib/program_compositor_contract.dart:10-70`：`NormalizedTimelineSnapshot` 目前仅携带 `mediaVersionsByClipId`、`captionEntries`、`captionFonts`、`clipGainsByClipId`、`includeEmbeddedAudioInProgramAudio`、`fixedProjectJson`、`mediaBinUriByAssetId`、`captionSequenceFps`、`programEffects`（序列级 File LUT），不含片段级调色配置。
   - `ProgramCompositorMonitor._snapshotFromSession`（`packages/studio_editor_ui/lib/program_compositor_monitor.dart:516-565`）与导出克隆构建链（`exportCloneTimelineFromSession` / `bindExportCloneForExportStart` / `_snapshotFromTaskFixedTimeline` / `_exportComposeSnapshot`，`professional_workbench_controller.dart:1181-1485`；`packages/studio_document/lib/export_timeline_clone.dart:42-95`）均未传递片段级调色数据。
4. **桌面预览与桌面导出共享节目合成入口；Web 导出成片不是这条逐帧路径**：
   - 桌面监视器（`ProgramCompositorMonitor` → `compositor.composeProgramYuv420`）、桌面离线导出（`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`）与 Web 监视器共用 `S1ProgramCompositor` + `S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）。
   - Web 导出不同。`apps/studio_web/lib/main.dart:121` 注册 `registerWasmEncodeS1Override`。该覆盖在 `apps/studio_web/lib/wasm_program_compositor.dart` 用 `sm_export` 的分段配方生成导出文件，`composePixels` 只用来比较第 0 帧（约第 308 行）。只在 `S1NativeCpuFrameSource` 里按片段调色时，Web 监视器会调色，Web 导出文件不会。
   - `S1NativeCpuFrameSource` 在单轨（`:159-277`）与多轨（`_composeStackedVideoTracks`, `:335+`）路径中均已知当前采样片段的 `point.clipId`（以及上层隔离腿转场的 `rightPoint.clipId`），并在 `S1ProgramCompositor.composePixels`（`packages/studio_document/lib/s1_program_compositor.dart:131-146`）中继续按顺序执行序列级 File LUT（`_applyFileLutsIfAny`）→ 字幕绘制（`_drawCaptionsIfAny`）→ YUV420 BT.709 limited。
5. **预渲染失效已覆盖片段调色键**：
   - `packages/studio_editor_ui/lib/workbench_session.dart:1989-2004` 的 `_extractVisualProfessionalForClip` 已把 `_professional['clips'][clipId]` 计入智能预渲染区段指纹。

---

## 二、本规划范围与具体改动设计

### 2.1 在 `studio_color_hdr` 新增统一纯 Dart 片段调色求值器（单一真相源）

- 新增 `packages/studio_color_hdr/lib/src/clip_color_grade.dart` 并由 `packages/studio_color_hdr/lib/studio_color_hdr.dart` 导出。`studio_color_hdr` 为纯 Dart、Web-safe（无 `dart:io`），仅依赖 `studio_contracts`。
- 定义不可变规格类 `ClipColorGradeSpec`（支持 `ClipColorGradeSpec.fromProfessionalClipConfig(Map<String, dynamic> config)`）：
  - **白名单读取键**：`inputLut` / `creativeLut` / `outputLut`、`*Data`（`cubeText`）、`*Bypass`、`*Strength`、`lift` / `gamma` / `gain`、`liftR/G/B`、`gammaR/G/B`、`gainR/G/B`、`hue`、`saturation`、`lightness`、`rgbCurve`、`lumaCurvePoints` / `redCurvePoints` / `greenCurvePoints` / `blueCurvePoints`。
  - **色轮最终值夹取**：与 `ColorWheelGroupSpec` 一致（`lift` 范围 `[-1.0, 1.0]` 默认 `0.0`，`gamma` 范围 `[0.2, 3.0]` 默认 `1.0`，`gain` 范围 `[0.0, 3.0]` 默认 `1.0`），确保与 `ProfessionalWorkbenchController.colorWheelChannelFinal` 完全同值。
  - **恒等判定（`bool get isIdentity`）**：三段 LUT 均旁路/强度为 0/为恒等，色轮为 `(0,0,0) / (1,1,1) / (1,1,1)`，HSL 为 `(0, 1, 1)`，并且四条曲线的**有效曲线**均为 `[(0,0), (1,1)]` 时返回 `true`。有效曲线必须与 `ProfessionalWorkbenchController.curvePoints` 相同：没有 `lumaCurvePoints` 且 `rgbCurve` 为 `contrast` 时，亮度曲线是 `[(0,0),(0.5,0.6),(1,1)]`（`professional_workbench_controller.dart:2489-2494`），不是直线。只设 `rgbCurve=contrast`、没有自定义曲线点的片段不是恒等，不得走快路径。某一段没有 `cubeText` 且预设为 `warm` 时，该段不是恒等，`isIdentity` 为 false。
  - **`.cube` 校验与解析**：已由当前调色页导入路径接受并保存的 `cubeText`，统一求值器必须按 `prefab.CubeLut.parseText`（`packages/studio_prefab_assets/lib/lut_cube.dart`）的接受范围求值，不能改用 `studio_color_hdr` 的 `CubeLut3D.parse` 作为合法性判定。两者接受范围不同：普通 3D cube 两边都接受；带 `LUT_3D_INPUT_RANGE` 的 cube，以及同时带 `LUT_1D_SIZE` 和 `LUT_3D_SIZE` 的 cube，`prefab.CubeLut.parseText` 接受，`CubeLut3D.parse` 拒绝。这类文件现在能导入，调色页也会按解析结果求值。不得把它们当成非法 cube，否则调色页、节目监视器和桌面导出都会失败。
  - `studio_color_hdr` 保持只依赖 `studio_contracts`，不新增对 `studio_prefab_assets` 的依赖，因为后者依赖 Flutter。统一求值器在 `clip_color_grade.dart` 内按 `prefab.CubeLut.parseText` 的接受范围解析已保存的 `cubeText`：忽略 `LUT_3D_INPUT_RANGE` 这类其他字母开头的头；同时存在 `LUT_1D_SIZE` 和有效 `LUT_3D_SIZE` 且 3D 表完整时接受；只有 `LUT_1D_SIZE`、没有有效 `LUT_3D_SIZE` 时拒绝。解析结果的尺寸、表和 domain 与当前 `_stageLut` 交给 `ColorLut3d` 的结果一致。
  - 重复的 `TITLE` 和重复的 `LUT_3D_SIZE` 也由 `prefab.CubeLut.parseText` 接受、由 `CubeLut3D.parse` 拒绝，同样必须接受，不得只补上点名的两类头而仍按 `CubeLut3D` 拒绝重复关键字。只有 `prefab.CubeLut.parseText` 也会拒绝的文本，才在该段未旁路且 `strength > 0` 时抛出 `StudioException('CLIP_COLOR_GRADE_LUT_INVALID', stage)`，**不静默回落**到 `identity` 或 `warm`。当前 `_stageLut` 在解析失败时回落到恒等；本切片对当前导入路径也会拒绝的文本改为显式失败，不把当前导入路径已接受的文本算进这类失败。
  - **`warm` 预设**：与当前 `_stageLut`（`professional_workbench_controller.dart:2437-2456`）相同。某一段没有 `cubeText` 且该段预设为 `warm` 时，使用 `ColorLut1d`：`r * 1.08`、`g`、`b * 0.9`。没有 `cubeText` 且预设为 `identity` 时保持恒等。有合法 `cubeText` 时以 cube 为准，不再套用 `warm`。统一求值器不得丢掉调色页现有的 `warm` 预设。
  - **`contrast` 回落**：统一求值器沿用当前 `curvePoints`（`professional_workbench_controller.dart:2489-2494`）。`lumaCurvePoints` 缺失或不足 2 个点，且 `rgbCurve` 为 `contrast` 时，亮度曲线为 `[(0,0),(0.5,0.6),(1,1)]`。这种配置的 `isIdentity` 为 false。
- 提供 `Uint8List applyClipColorGradeToRgba8(Uint8List rgba, ClipColorGradeSpec spec)`：
  - 当 `spec.isIdentity` 为 `true` 时直接原样返回，零像素遍历开销。
  - 严格按 D4-r2 §3.2 管线顺序逐像素变换 RGB（`[0, 1]` 浮点，输出夹取回 `[0, 255]`）：
    1. `Input LUT`（按 bypass 与 strength 线性混合）
    2. `ColorWheelsNode`（Lift / Gamma / Gain 分通道 RGB）
    3. `HslSecondaryQualifier`（hueShift / saturationGain / luminanceGain）
    4. `RgbLumaCurvesNode`（`luma`、`red`、`green`、`blue` 保单调三次样条）
    5. `Creative LUT`（按 bypass 与 strength 线性混合）
    6. `Output LUT`（按 bypass 与 strength 线性混合）
  - **完整保留 Alpha 通道**（`out[i + 3] = rgba[i + 3]`），避免破坏多轨覆盖率 alpha 或透明层。
- 同步更新 `ProfessionalWorkbenchController.gradedPixels`（`packages/studio_editor_ui/lib/professional_workbench_controller.dart:2565-2611`）：改调 `ClipColorGradeSpec.fromProfessionalClipConfig(config)` + `applyClipColorGradeToRgba8`，使调色页缩略图、四类示波器、节目监视器与导出共享同一份求值代码与顺序。

### 2.2 `NormalizedTimelineSnapshot` 与导出克隆冻结传递

- `packages/studio_document/lib/program_compositor_contract.dart`：
  - 为 `NormalizedTimelineSnapshot` 增加可选字段 `Map<String, Map<String, dynamic>>? clipColorGradesByClipId`（默认 `null`，不破坏任何既有构造方；构造时深层不可变化或不可变拷贝）。
- 监视器路径（`packages/studio_editor_ui/lib/program_compositor_monitor.dart` `_snapshotFromSession`）：
  - 从 `widget.session.professionalPanelPreview['clips']` 提取所有当前工程片段的调色白名单键，写入 `clipColorGradesByClipId`（仅包含有非空配置的片段；若面板预览会话中正在拖动色轮/曲线滑条，实时可见且不触发整份文档 JSON 深拷贝）。
- 导出路径（`packages/studio_editor_ui/lib/professional_workbench_controller.dart` 与 `packages/studio_document/lib/export_timeline_clone.dart`）：
  - `exportCloneTimelineFromSession()` 新增 `'clipColorGradesByClipId'` 字段，从 `session.professionalData['clips']` 深拷贝各片段调色白名单键。
  - `ExportTimelineClone.toNormalizedTimelineSnapshot()` 与 `_snapshotFromTaskFixedTimeline` / `_exportComposeSnapshot` 将该字段透传进 `NormalizedTimelineSnapshot.clipColorGradesByClipId`。
  - 导出启动调用 `fixExportCloneForTask` 后，调色配置随 `ExportTaskFixedContent` 冻结；导出期间用户继续在调色页拖动滑条不会影响已入队/进行中的导出帧。
  - **产品导出重建快照必须透传**：`professional_workbench_controller.dart:3995-4006` 在调用 `encodeS1ProgramFrameSequence` 前重新构造 `NormalizedTimelineSnapshot`，目前只复制 `mediaVersionsByClipId`、`captionEntries`、`captionFonts`、`clipGainsByClipId`、`includeEmbeddedAudioInProgramAudio`、`fixedProjectJson` 和 `mediaBinUriByAssetId`。这一处必须把冻结快照上的 `clipColorGradesByClipId` 一并传入。否则前面已经冻进快照的片段调色会在真正编码前被丢掉，桌面导出仍是未调色画面。

### 2.3 `S1NativeCpuFrameSource` 按片段接入点（单轨 / 多轨 / 转场边界）

- `packages/studio_sdk/pubspec.yaml` 增加本地 workspace 依赖 `studio_color_hdr: { path: ../studio_color_hdr }`，并由 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 导出 `ClipColorGradeSpec`，供 Web 导出覆盖使用同一套 `isIdentity`。不把 `packages/studio_sdk/lib/studio_sdk.dart` 作为 Web 覆盖的导出点。
- 在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中，依据 `input.snapshot.clipColorGradesByClipId` 构造辅助方法 `_gradeClipRgba(Uint8List rgba, String clipId, NormalizedTimelineSnapshot snapshot)`：
  - 若 `clipColorGradesByClipId` 为 `null` 或不含 `clipId`，或解析出的 `ClipColorGradeSpec.isIdentity == true`，零开销原样返回。
  - **调用时机红线：必须在 `fitProgramRgbaIntoOutput`（填充黑边/透明边）之前执行**，确保序列 letterbox/pillarbox 黑边以及 G15 非黑背景布不会被 Lift 或 LUT 染灰。
- 分路径规则：
  1. **单轨无转场（`!point.isGap && point.secondary == null`）**：
     - 黑色背景路径：对 `preview.rgba` 应用 `point.clipId` 调色，随后按既有逻辑执行 `fitProgramRgbaIntoOutput`。
     - 非黑背景路径（G15）：对 `layer.rgba` 应用 `point.clipId` 调色（保留 alpha），随后执行 `fitProgramRgbaIntoOutput` 与 `_stackOverBackground`。
     - 空白区（`point.isGap`）：无片段，不应用片段调色，背景保持纯背景色。
  2. **多轨堆叠无转场（`_composeStackedVideoTracks`, `point.secondary == null`）**：
     - 对每个可见轨道的采样层 `rgba` 应用 `point.clipId` 调色（保留覆盖率 alpha），再执行 `fitProgramRgbaIntoOutput` 与线性光叠层。
  3. **多轨上层隔离腿转场（已通过 `projectJsonWithIsolatedTransitionLeg` 分别采样左右两腿的 dissolve / wipe / push / slide / dip / iris / clock / luma / zoom）**：
     - 分别对 `leftPreview.rgba` 应用 `point.clipId` 调色、对 `rightPreview.rgba` 应用 `rightPoint.clipId` 调色（保留 alpha），再执行 `fitProgramRgbaIntoOutput` 与转场合成。
  4. **单轨或底轨原生融合转场（`point.secondary != null` 且未在 Dart 侧拆腿）**：
     - 若 `point.clipId` 与 `point.secondary!.clipId` 的调色规格均为恒等（`isIdentity`），完全走既有路径，零行为变化。
     - 若任一腿包含非恒等片段调色，**诚实拒绝**并抛出 `StudioException('CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED')`，不静默丢弃调色，也不对原生已混合像素做失真二次调色。单轨/底轨转场拆腿调色另立后续 PEC 切片。
  5. **序列级 File LUT 与字幕顺序**：
     - `S1ProgramCompositor.composePixels` 保持 `nativeFrameSource(input) → _applyFileLutsIfAny → _drawCaptionsIfAny → composeProgramYuv420`，完整形成：`片段源 → 片段 Input LUT → 色轮 → HSL → 亮度/RGB 曲线 → Creative LUT → Output LUT → 适配与轨道叠层 → 序列级 File LUT → 字幕叠加 → YUV420 BT.709 limited`。

### 2.4 调色页状态说明与预渲染联动核对

- `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：更新调色页顶部诚实说明文案，从「仅在调色页预览，未进入节目画面」改为「三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（单轨/底轨转场区段若含调色将显式拒绝；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）」。
- 确认 `workbench_session.dart` 的 `commitProfessional` 与 `commitProfessionalPanelPreview` 均触发 `ProgramCompositorMonitor` 刷新与 `_refreshPreRenderSegments` 指纹失效（无需改动 `workbench_session.dart` 即可满足，除非定向测试暴露遗漏）。

### 2.5 Web 导出：本切片不把片段调色接入 `sm_export`

- 本切片不改 Web 导出成片的分段配方，不把片段调色写入 `sm_export`。
- 在 `registerWasmEncodeS1Override` 内，编码开始前检查 `snapshot.clipColorGradesByClipId`。任一片段的有效调色不是恒等时，抛出 `StudioException('CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED')`，不生成导出文件，也不静默导出未调色成片。
- 这里的恒等必须使用统一的 `ClipColorGradeSpec.isIdentity`，包含 `warm` 预设和 `rgbCurve=contrast` 回落，不得在 Web 覆盖里另写一套恒等规则。`apps/studio_web/pubspec.yaml` 没有直接依赖 `studio_color_hdr`，但已直接依赖 `studio_sdk`。`studio_sdk` 增加 `studio_color_hdr` 后，由 Web 安全、并且该覆盖已经导入的 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 导出 `ClipColorGradeSpec`。不得从 `packages/studio_sdk/lib/studio_sdk.dart` 导出给 Web 使用：该 barrel 无条件 `import 'dart:io'`。既有测试 `apps/studio_web/test/wasm_program_compositor_wiring_test.dart` 断言 `wasm_program_compositor.dart` 不得包含 `package:studio_sdk/studio_sdk.dart`。Web 覆盖继续只通过已有的 `package:studio_sdk/s1_native_cpu_frame_source.dart` 取得 `ClipColorGradeSpec`，不导入 studio_sdk barrel，也不直接 import `studio_color_hdr`，不改 `apps/studio_web/pubspec.yaml`。
- 全部片段恒等或没有片段调色时，Web 导出保持现有行为。
- 因此第 2.2 节的透传必须让 Web 导出覆盖拿到的快照也带上 `clipColorGradesByClipId`。若产品导出重建快照丢掉该字段，Web 拒绝检查会失效，所以 3995-4006 的透传对 Web 同样必须。
- Web 监视器仍走 `S1NativeCpuFrameSource`，按第 2.3 节应用片段调色。

---

## 三、文件边界（4/4 审核通过前不修改任何代码）

1. `packages/studio_color_hdr/lib/src/clip_color_grade.dart`（新增）
2. `packages/studio_color_hdr/lib/studio_color_hdr.dart`（导出新文件）
3. `packages/studio_document/lib/program_compositor_contract.dart`（`NormalizedTimelineSnapshot` 新增可选 `clipColorGradesByClipId`）
4. `packages/studio_document/lib/export_timeline_clone.dart`（透传冻结的 `clipColorGradesByClipId`）
5. `packages/studio_sdk/pubspec.yaml`（添加 `studio_color_hdr` workspace 依赖）
6. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（导出 `ClipColorGradeSpec`；按片段调用 `applyClipColorGradeToRgba8` 及单轨/底轨转场诚实拒绝）
7. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（`_snapshotFromSession` 提取片段调色白名单键）
8. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（`gradedPixels` 复用统一求值器；导出克隆构建与快照透传 `clipColorGradesByClipId`）
9. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（仅更新调色页状态说明文案）
10. `apps/studio_web/lib/wasm_program_compositor.dart`（仅在 Web 导出覆盖中，对非恒等片段调色显式拒绝）
11. 新增定向测试文件：
    - `packages/studio_color_hdr/test/clip_color_grade_20261228_test.dart`
    - `packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart`
    - `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart`
12. 既有测试核对：`packages/studio_editor_ui/test/color_wheels_capability_20261228_test.dart`、`packages/studio_editor_ui/test/capability_d4_color_scopes_20261228_test.dart`（仅在旧断言依赖原 `creativeLut/outputLut` 先于 `wheels/hsl/curves` 的错误顺序时，同步按 D4-r2 §3.2 顺序修订并注明）。

**明确不触碰**：`schemas/project.schema.json`、SQLite `user_version=9`、`native/`、`packages/studio_interchange`、`packages/studio_document/pubspec.yaml`、`apps/studio_demo/analysis_options.yaml`、既有冻结测试。

---

## 四、定向测试矩阵

| 编号 | 验证目标 | 关键断言 |
| --- | --- | --- |
| T1 | 管线顺序与单一真相源 | 同一非恒等三段 LUT + 色轮 + HSL + 曲线输入下，`applyClipColorGradeToRgba8`、`ProfessionalWorkbenchController.gradedPixels` 与 `S1ProgramCompositor.composePixels` 输出逐像素一致，且严格满足 `Input LUT → 色轮 → HSL → 曲线 → Creative LUT → Output LUT`（而非旧顺序）。另测只设 `rgbCurve=contrast`、没有自定义曲线点：`isIdentity` 为 false，节目帧与调色页 `gradedPixels` 都应用 contrast 回落曲线。另测某一段没有 `cubeText` 且预设为 `warm`：统一求值器按 `r * 1.08`、`g`、`b * 0.9` 求值，与改接前的 `gradedPixels` 一致；`identity` 仍恒等 |
| T2 | 预览与导出逐像素一致（单轨，产品导出路径） | 同一含三段 LUT / 色轮 / HSL / 曲线的工程，经 `ProgramCompositorMonitor` 快照与产品导出路径产出的画面逐字节一致。产品导出路径必须经过 `professional_workbench_controller.dart:3995-4006` 的快照重建，不能只直接调用 `encodeS1ProgramFrameSequence`。断言实际送入 `encodeS1ProgramFrameSequence` 的快照仍含冻结的 `clipColorGradesByClipId` |
| T3 | 导出克隆冻结隔离 | 导出启动冻结 `ExportTaskFixedContent` 后，修改工作台色轮/曲线/LUT，已冻结导出快照仍按启动时的调色配置合成，不受后续编辑污染。断言经过 3995-4006 重建后、实际送入编码的快照仍含启动时冻结的片段调色 |
| T4 | Letterbox 黑边与非黑背景不染灰 | 对尺寸小于画布的片段设置正 `lift`（如 `+0.25`），确认画面有效区变亮而 letterbox 黑边或 G15 自定义背景色保持原像素值不变 |
| T5 | 多轨透明层与上层转场双腿独立调色 | 双轨工程中上轨带透明区域（保留 alpha）且两轨配置不同调色，合成后各自生效；上层 cross-dissolve / wipe 转场左右两腿分别应用各自 `clipId` 的调色配置后再混合 |
| T6 | 单轨/底轨原生转场含调色诚实拒绝 | 单轨原生转场区段若两腿均无调色（`isIdentity`）正常通过；若任一腿含非恒等调色，抛出 `StudioException('CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED')` |
| T7 | 非法 `.cube` 文本诚实拒绝，已导入 cube 保持可求值 | `prefab.CubeLut.parseText` 也会拒绝的 `cubeText`，且该段未旁路时，节目合成抛出 `StudioException('CLIP_COLOR_GRADE_LUT_INVALID')`，不静默回落。另测当前导入路径已接受的文件：带 `LUT_3D_INPUT_RANGE 0.0 1.0` 的 3D cube，同时带 `LUT_1D_SIZE` 和 `LUT_3D_SIZE` 的 cube，以及重复 `TITLE` 或重复 `LUT_3D_SIZE` 的 cube。统一求值器、调色页 `gradedPixels` 和节目帧都按该 cube 求值，不抛出 `CLIP_COLOR_GRADE_LUT_INVALID` |
| T8 | 恒等快路径与既有 PEC 回归 | 无调色或全默认配置的工程走 `isIdentity` 快路径，重跑 `packages/studio_sdk/test/preview_export_consistency/` 与 `packages/studio_document/test/preview_export_consistency/` 定向回归全部通过。只设 `rgbCurve=contrast` 的工程不得走恒等快路径 |
| T9 | Web 导出拒绝非恒等片段调色 | Web 导出覆盖在任一片段有效调色非恒等时抛出 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`，不产出文件。全部恒等时 Web 导出行为与现在相同 |

---

## 五、明确不做与诚实边界

- **不做单轨/底轨原生转场的拆腿调色**（本切片对含非恒等调色的单轨/底轨转场显式拒绝 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`，留待后续 PEC 转场切片处理）。
- **不做动效/贝塞尔曲线/形状蒙版（D3-r2）、混音页/两遍 LUFS/总线（D5-r4）、字幕烧录（D6-r4 `captionBurnExecutionWired = false`）的节目接线**，这些仍按各自后续组 B 切片单独规划并送审。
- **不做 GPU/Shader 加速或原生 C++ 调色改写**：桌面预览、桌面导出和 Web 监视器在共用的 `S1NativeCpuFrameSource` 中实现，不触碰 `native/`。
- **不做 Web 导出成片的片段调色**：Web 导出继续用 `sm_export` 分段配方。非恒等片段调色时显式拒绝 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`，留待后续切片把同一套调色接入 Web 导出。
- **不宣称整体 PEC 完成（`previewExportConsistent` 仍保持 `false`）**，不宣称 HDR 实屏/硬编资格、不启动已暂停的组 A 第 5 步全量测试和组 B 第 4 项六端全量可视化交互测试。
- **不改 `timeline.audio.appendAsset`**（继续保持不接线）。
- 须获字幕导出、音频、跨端、美术设计 4/4 同意后再编码。
