# 组 B 字幕规划（R3）：字幕烧录与动态文字的预览与导出一致（PEC）

- 状态：**R3 修订稿，待审核**。R2 在远端 `3a722ff3`。字幕导出、音频、跨端和美术设计都不同意 R2：源区间裁剪的词时间换算漏了宿主片段的 `timelineRange.start`。R1 在远端 `ba89fa90`。字幕导出、音频、跨端和美术设计都不同意 R1。要求写清动态字幕页到时间线字幕的对应关系、词级时间基准、页内预览必须读取已关联时间线字幕、同步时 `manualEdited` 与时间线 `manualFields` 的保护范围，以及源区间裁剪的切口与速率换算。本稿推送到远端 `feat/studio-foundation-20261125` 供字幕导出、音频、跨端、美术设计审核。未获 4/4 同意前不修改产品代码、不编码。
- 基线提交：产品代码基线为 `c758eced93a72393dad68abd68bfd78b26bad5b0`。写 R2 时远端 `feat/studio-foundation-20261125` 顶端是 `ba89fa90fd7d0157e223bcbb0add93102b0e82ff`，即字幕规划 R1。`3ecdf098` 只更新了 `docs/plans/HANDOFF.md`。这两次提交都没有改产品代码，产品代码与 `c758eced` 相同。不合入 `main`。
- 对应接力台账：`docs/plans/HANDOFF.md`「组 B 的实施顺序」第 4 项（字幕：烧录和动态文字的预览与导出一致）。
- 本稿按规划文稿推送规则提交到远端分支，供四方审核。

---

## 一、现状与缺口（基于 `c758eced93a72393dad68abd68bfd78b26bad5b0` 实码核对）

### 1.1 已有基础（直接复用，不推倒重来）

1. **全工程画布字幕合成钩子已就位**：`packages/studio_document/lib/s1_program_compositor.dart:108-146, 213-231` 的 `S1ProgramCompositor` 已在文件 LUT 之后调用 `drawCaptionsOntoProgramFrame`（`packages/studio_document/lib/caption_program_frame_draw.dart:117-209`），并保持两项红线：非工程全画布尺寸拒绝（`S4_CAPTION_LAYOUT_NOT_FULL_CANVAS`）、空字形覆盖拒绝（`S4_CAPTION_GLYPH_UNAVAILABLE`）。
2. **跨端字形整形与 CPU 光栅化器已就位**：`packages/studio_sdk/lib/caption_shaper_coverage.dart:52-298` 已用 `studio_text_shaper`（`SharedTextShaper` + `GlyphRasterizer`）从工程 `fontRefs`（`BlobStore.resolve`）或 demo 字体加载字形，不依赖 Flutter overlay 或 `libass`。
3. **纯 Dart 确定性字幕动效采样器已就位**：`packages/studio_document/lib/caption_motion.dart` 已实现 `CaptionMotionSampler`（`extensions['studio.caption_motion.v2']`，全整数时间与输出：6 种入场 `none / fadeIn / slideIn / scaleIn / bounceIn / typewriter`、3 种出场 `none / fadeOut / slideOut`、5 种循环 `none / sway / blink / breathe / perCharPulse`、3 种词级高亮 `none / karaoke / bounce`），以及 `readProjectCaptionMotion`、`inheritMotionOnCaptionSplit`。
4. **可撤销字幕样式存储已就位**：`packages/studio_document/lib/caption_style_edit.dart:5-64` 已实现 `SetCaptionStyle` / `RemoveCaptionStyle` / `readProjectCaptionStyle`（`extensions['studio.caption_style.v1']`），与 `InspectorCaptionStyleControls`（`packages/studio_editor_ui/lib/inspector_caption_style_controls.dart:36-91, 306-480`）接线，同时保持 `CaptionCue.fromProjectJson`（`packages/studio_document/lib/caption.dart:231-236`）的文档红线（`styleEffectId == null`、`speakerId == null`、`words.isEmpty`）。
5. **桌面宿主与监视器已有基础接线**：`apps/studio_demo/lib/main.dart:183-201, 448-469` 与 `packages/studio_sdk/lib/studio_sdk.dart:5991-6098` 已向 `S1ProgramCompositor` 注入 `coverageForCaption`；`packages/studio_editor_ui/lib/program_compositor_monitor.dart:533-568` 已从 `nleDocument` 读取可见字幕（`visibleOnly: true`）。
6. **源区间字幕裁剪文档层与确认预览已就位**：`packages/studio_document/lib/explicit_source_caption_crop.dart` 与 `packages/studio_sdk/lib/explicit_source_caption_crop_preview.dart` 已实现源锚定字幕显式源区间裁剪及只读确认预览。

### 1.2 待关闭的六处实码缺口

1. **合成器未读取 `studio.caption_motion.v2` 动效与词级时间戳，监视器与桌面导出均只绘制静态字幕**：
   - `packages/studio_document/lib/s1_program_compositor.dart:121, 228` 调用 `captionProgramDrawEntriesFromSnapshot(input.snapshot)` 时未传入 `motionByCaptionId`，`caption_s1_compose.dart:57` 全部回落为静止 `CaptionMotionSpec()`。
   - `packages/studio_document/lib/caption_program_frame_draw.dart:155-167` 构造 `WordTimedCaption` 时未传 `words`，导致 `CaptionMotionSampler._buildUnits`（`caption_motion.dart:993-1010`）中的 `karaoke` / `bounce` 词级高亮分支永远不会执行。
   - `NormalizedTimelineSnapshot`（`packages/studio_document/lib/program_compositor_contract.dart`）与 `ExportTimelineClone`（`packages/studio_document/lib/export_timeline_clone.dart:36-150`）目前只携带 `captionEntries`（仅 `id / text / timelineRange`）和 `captionFonts`，没有钉死字幕动效、样式、词级时间戳和烧录开关。
2. **`studio_text_shaper` 光栅化与 `CaptionGlyphCoverage` 忽略 `studio.caption_style.v1` 样式及逐单元/旋转动效**：
   - `packages/studio_sdk/lib/caption_shaper_coverage.dart:21-48, 162-185` 始终使用 `defaultCaptionTextStyle`（纯白 `[1, 1, 1, 1]`、固定 48 px、`strokePx: 0`、无背景底板），完全忽略 `extensions['studio.caption_style.v1']` 的 `fontSize`、`textColor`、`outlineColor`、`outlineWidth`、`backgroundColor`、`backgroundOpacity`、`fontRef` 与 `enabled`。
   - `caption_shaper_coverage.dart:28-30, 103-106` 只消费了 `CaptionMotionFrame` 的平均缩放与整句平移，忽略了 `motion.units`（`typewriter` 显隐、`karaoke/bounce` 词级色与局部缩放、`perCharPulse` 逐字脉冲）、`motion.rotationMilliDeg`（`sway`）以及非等比缩放。
   - `packages/studio_document/lib/caption_program_frame_draw.dart:13-33, 62-109` 的 `CaptionGlyphCoverage` 只有单色 `fillR / fillG / fillB` 与单通道 `coverage`，无法在同一条字幕中合成「半透明底板 + 描边 + 普通字色 + 高亮字色」。
   - `caption_shaper_coverage.dart:1` 顶层 `import 'dart:io'`（仅 `coverageForCaptionFromProjectFontRefs` 需要 `File`），纯 Dart 排版光栅化未与 `dart:io` 解耦。
3. **导出栏 `captionBurnEnabled` 与 `captionBurnExecutionWired` 未接通到导出快照与合成器**：
   - `packages/studio_editor_ui/lib/workbench_session.dart:2907-2910` 声明了 `captionBurnEnabled = false`、`exportCaptionsHaveMotion = false`、`captionBurnExecutionWired = false`、`captionBurnWebLibassMissing = false`。
   - `packages/studio_editor_ui/lib/export_rail_taskbar.dart:435-480` 的 `pro-export-caption-burn` 开关从未被 `professional_workbench_controller.dart:1257-1363`（`exportCloneTimelineFromSession` / `bindExportCloneForExportStart`）读取；当前桌面导出无条件把可见字幕写入 `payload['captions']`。
   - 反之，若在关闭烧录时直接将 `captionEntries` 置空，`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:111-117` 会因为工程仍有可见字幕而抛出 `S4_CAPTION_SNAPSHOT_MISMATCH`。
   - `apps/studio_demo/lib/main.dart:183-201, 448-469` 绑定 `coverageForCaption` 时未同步 `captionBurnExecutionWired`；`exportCaptionsHaveMotion` 也未根据 `nleDocument` 中的动效状态计算；`export_rail_taskbar.dart:439, 452` 文案仍写「只烧静态字幕」「导出的字幕不含动效」。
4. **动态字幕页预览与节目监视器/桌面导出仍是两套求值与绘制源**：
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:1244-1304` 仅用 Flutter `Wrap` + `Transform.scale` + 硬编码黄/白/黑颜色预览 `professionalData['clips'][clipId]` 上的 `primaryText / asrWords / captionStyle`（`karaoke / bounce / typewriter`），不经 `CaptionMotionSampler`，也不写回 `nleDocument` 的 `captions` 与 `studio.caption_motion.v2`。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:10057-10105`（`planCaptionBurnin`）与 `7443-7460`（`setKineticTitleTemplate` / `KineticTitleEvaluator`）仅写入规划态（`_storeDemoOrPlanningState`），未接入时间线字幕或节目合成器。
   - `packages/studio_editor_ui/lib/studio_workbench_monitor.dart:131-137` 与 `default_workbench_live_preview.dart:372` 仍用 `LiveCaptionOverlay`（`live_caption_overlay.dart:60-291`）独立叠层，不走 `S1ProgramCompositor`。
5. **Web 导出未对字幕烧录显式拒绝，存在静默丢弃风险**：
   - `apps/studio_web/lib/wasm_program_compositor.dart:161-365` 的 `registerWasmEncodeS1Override` 在 `sm_export` 前已拒绝非恒等调色（`CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`）和动效蒙版（`CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`），但未检查 `snapshot.captionEntries`；`sm_export` 只编码视频片段，遇到带字幕且开启烧录的工程会静默产出无字幕成片。
   - `export_rail_taskbar.dart:463` 仍写「Web 无 libass，开启时诚实失败」，但本工程字幕烧录不依赖 `libass`，文案失实。
6. **源区间字幕裁剪在分裂/裁空时未同步扩展表**：
   - `packages/studio_document/lib/explicit_source_caption_crop.dart:146-175` 在 `split`（生成 `rightCaptionId`）和 `croppedEmpty`（删除原字幕）时只改写 `captions` 列表，未同步继承或清理 `extensions['studio.caption_motion.v2']` 与 `extensions['studio.caption_style.v1']`，导致裁剪分裂后的右半段丢失动效/样式或残留孤立键。

---

## 二、方案设计

核心原则：**桌面监视器预览（`ProgramCompositorMonitor`）与桌面视频导出（`encodeS1ProgramFrameSequence` / `exportVideo`）必须走同一套字幕求值（`CaptionMotionSampler` + `CaptionProgramStyleSpec`）与同一套全工程画布光栅化（`studio_text_shaper` + `drawCaptionsOntoProgramFrame`），禁止第二套渲染或静默丢弃。**

### 2.1 纯 Dart 字幕样式与绘制规范（无 `dart:io`，位于 `studio_document`）

1. **新增 `CaptionProgramStyleSpec`**（位于 `packages/studio_document/lib/caption_program_frame_draw.dart` 或同包独立文件 `caption_program_style.dart`）：
   - 从 `extensions['studio.caption_style.v1']` 中单条 `byCaptionId[captionId]` 解析；缺失或 `enabled == false` 时退回默认样式（白字 `#FFFFFF`、无描边、无底板、字号取 `canvas.captionHeightPx`）。
   - 支持的规范化字段与校验（非法类型、非有限数、非法颜色字符串或越界均抛 `StudioException('TEXT_STYLE_INVALID', field)`）：
     - `fontRef: String?`（可选字体引用 ID。`studio_document` 只校验它是字符串，不查询 `FontRegistry`，也不为此新增对 `studio_text_shaper` 的依赖。是否已注册由 `studio_sdk` 光栅化时通过 `fontRegistry.resolve` 判断，未注册则拒绝，不静默替换）
     - `fontSizePx: double?`（解析 `parameters['fontSize']`；非空时范围 `[6, 1024]`；为空时使用 `canvas.captionHeightPx.toDouble()`）
     - `textColorRgba: List<double>`（解析 `parameters['textColor']`，支持 `#RRGGBB` / `#RRGGBBAA`，默认 `[1, 1, 1, 1]`）
     - `highlightColorRgba: List<double>`（解析 `parameters['highlightColor']`，用于 `karaoke` / `bounce` 的 `colorRole == 'highlight'`，默认 `#FFE047`）
     - `unreadColorRgba: List<double>`（解析 `parameters['unreadColor']`，用于 `colorRole == 'unread'`，默认主字色 60% alpha）
     - `outlineWidthPx: double`（解析 `parameters['outlineWidth']`，默认 `0`，范围 `[0, 32]`）
     - `outlineColorRgba: List<double>`（解析 `parameters['outlineColor']`，默认 `#000000`）
     - `backgroundColorRgba: List<double>`（解析 `parameters['backgroundColor']` 与 `parameters['backgroundOpacity']`，默认 `[0, 0, 0, 0]`；`backgroundOpacity` 范围 `[0, 1]`）。`backgroundOpacity > 0` 但缺少 `backgroundColor` 时，底板颜色按 `#000000`，alpha 取该 `backgroundOpacity`，与检查器打开底板时补 `#000000` 一致。只有 `backgroundOpacity` 缺失或为 0 时，底板保持全透明。
     - `bold: bool`（解析 `parameters['bold']`，默认 `false`；诚实边界：纯 CPU 扫描线不合成假粗体，字重由所选 `fontRef` 字形本身决定）
2. **保持 `CaptionCue.fromProjectJson` 文档红线，词级时间戳不写入 `ProjectDocument['captions'][i]['words']`**：
   - `packages/studio_document/lib/caption.dart:231-236` 规定 `ProjectDocument['captions']` 中 `styleEffectId`、`speakerId` 须为 `null` 且 `words` 须为空列表（否则 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`）。
   - 为避免破坏既有 `local_admission.dart` 与全部 D6/U3 合约，词级时间戳统一存放在工程扩展 `extensions['studio.caption_words.v1']`（结构 `{ 'schema': 'studio.captionWords.v1', 'byCaptionId': { captionId: [ { 'text', 'startMs', 'endMs', 'index' } ] } }`），并在快照中透传为 `captionWordsByCaptionId`。
   - **时间基准定死为字幕本地毫秒**：`startMs` / `endMs` 从该字幕 `timelineRange.start` 起算，不是片段本地时间，也不是序列绝对时间。绘制时 `captionLocalTimeUs` 同样从该字幕的 `timelineRange.start` 起算（`caption_delivery_frame.dart:24-33`）。
   - 构造 `WordTimedCaption` 时固定 `startMs: 0`、`endMs: captionDurationMs`，`words` 使用上述字幕本地毫秒。`CaptionMotionSampler` 用 `caption.startMs + localTimeMs` 与 `word.startMs` 比较（`caption_motion.dart:996`），`startMs` 为 0 时比较的就是字幕本地时间，不会再叠加一次字幕起点。禁止把首词起点写入 `WordTimedCaption.startMs`。
   - 校验规则：若 `extensions['studio.caption_words.v1']` 存在但结构损坏（非 Map、缺字段、`startMs < 0`、`endMs < startMs`），抛 `StudioException('CAPTION_MOTION_INVALID', path)`。
3. **向后兼容扩展 `CaptionProgramDrawEntry` 与 `CaptionGlyphCoverage`**：
   - `CaptionProgramDrawEntry` 新增带默认值的可选参数：`style = const CaptionProgramStyleSpec.defaults()`、`words = const <TimedWord>[]`。
   - `CaptionGlyphCoverage` 保留既有单色 `coverage + fillR/fillG/fillB` 字段（兼容所有既有 `s4_*` 单测），新增可选 `rgba: Uint8List?`（长度须为 `width * height * 4`，非预乘 `[R, G, B, A]` 0..255）。
   - `blitGlyphCoverageIntoProgramFrame`：当 `rgba != null` 时，按每像素 `a = (rgba[si + 3] * opacityPermille) ~/ 1000` 做 Porter-Duff `source-over` 合成；当 `rgba == null` 时沿用既有单色 `coverage` 分支。
   - 新增 `CaptionCoverageResult`（或允许 `CaptionCoverageForEntry` 返回 `skippedEmpty` vs `unavailable`）：明确区分**合法空帧**（如 `typewriter` 第 0 帧全部单元 `visible == false`，或 `slideIn`/`slideOut` 完全移出工程画布）与**缺字形失败**（存在可见单元但字形不可用，必须抛 `S4_CAPTION_GLYPH_UNAVAILABLE`）。既有 `CaptionCoverageForCaption` 签名继续保留为向后兼容适配层。

### 2.2 统一字幕与动态文字求值与光栅化管线（监视器与桌面导出逐字节同源）

1. **帧命中与动效采样（`drawCaptionsOntoProgramFrame`）**：
   - 仍严格在工程全画布尺寸上执行（`base.width == engineeringCanvasWidth && base.height == engineeringCanvasHeight`，否则抛 `S4_CAPTION_LAYOUT_NOT_FULL_CANVAS`）。
   - 沿用 `captionCoversDeliveryFrame`、`captionLocalTimeUs`、`captionDurationUs` 有理数帧网格计算。
   - 构造 `WordTimedCaption(id: cap.id, startMs: 0, endMs: durMs, text: cap.text, words: cap.words)` 并调用 `CaptionMotionSampler().sample(...)`。`localTimeMs` 取 `captionLocalTimeUs(...) ~/ 1000`，即从该字幕 `timelineRange.start` 起算的字幕本地毫秒。`words` 已是字幕本地毫秒，且 `WordTimedCaption.startMs` 固定为 0。
   - 若 `motion.window == 'before' || motion.window == 'after'` 或 `motion.opacityPermille <= 0`，跳过该条字幕。
   - 若 `motion.units.isNotEmpty && motion.units.every((u) => !u.visible || u.opacityPermille <= 0)`（例如 `typewriter` 首帧），合法跳过该条字幕，不抛 `S4_CAPTION_GLYPH_UNAVAILABLE`。
2. **`studio_text_shaper` 样式 + 逐单元 + 描边 + 底板 + 旋转光栅化（拆分纯 Dart 库）**：
   - 将 `packages/studio_sdk/lib/caption_shaper_coverage.dart` 中不依赖 `dart:io` 的纯 Dart 光栅化代码拆到 `packages/studio_sdk/lib/caption_shaper_coverage_pure.dart`，原文件 re-export 该库并只保留 `File` 版的 `coverageForCaptionFromProjectFontRefs`。
   - 字体解析：若 `cap.style.fontRef != null`，必须通过 `fontRegistry.resolve(fontRef: cap.style.fontRef!)` 解析；缺失时直接抛 `StudioException`（不静默回落到未请求的字体）。
   - 排版与逐单元对应：
     - 以 `cap.style.fontSizePx`（或 `canvas.captionHeightPx`）与 `defaultCaptionLayoutRect(canvas)` 在完整工程画布上调用 `SharedTextShaper.shape`。
     - 词级模式（`cap.words.isNotEmpty`）：按词顺序定位每个词在整形后字形序列中的区间，映射到 `motion.units[wordIdx]`；字符级模式（`cap.words.isEmpty`）：按 Unicode rune 顺序映射到 `motion.units[runeIdx]`，与 `CaptionMotionSampler._buildUnits`（`caption_motion.dart:973-976`）保持 1:1 对齐。
     - `unit.visible == false`：跳过绘制该单元，但保留整行排版位置，避免 `typewriter` 过程中已出现文字抖动。
     - `unit.scalePermille != 1000`（如 `bounce` 激活词 `1200` 或 `perCharPulse`）：以单元字形框中心为锚点缩放该单元像素，不改变其它单元基线。
     - `unit.colorRole`：`'highlight'` → `style.highlightColorRgba`，`'unread'` → `style.unreadColorRgba`，`'read'` / `'normal'` → `style.textColorRgba`。
     - **防双重透明度衰减**：`CaptionMotionSampler._buildUnits`（`caption_motion.dart:980`）已将整句 `wholeOpacity` 写入 `unit.opacityPermille`。因此合成到 `CaptionGlyphCoverage.rgba` 时仅按 `unit.opacityPermille` 调制单元 alpha，并在传给 `blitGlyphCoverageIntoProgramFrame` 时传 `opacityPermille: 1000`（无 `units` 时才用 `motion.opacityPermille`），禁止乘两次导致半透明偏暗。
   - **描边与半透明底板（确定性 CPU 绘制）**：
     - 底板（`style.backgroundColorRgba[3] > 0`）：按可见字形联合包围盒扩展内边距（水平 `0.35 * fontSizePx`、垂直 `0.20 * fontSizePx`，裁切到工程画布），先铺底板 RGBA（alpha 随整句 `motion.opacityPermille` 衰减）。
     - 描边（`style.outlineWidthPx > 0`）：对字形联合覆盖掩码做半径 `r = style.outlineWidthPx.round().clamp(1, 32)` 的欧氏圆盘膨胀（`dx*dx + dy*dy <= r*r` 取最大覆盖值），以 `style.outlineColorRgba` 合成在底板之上、字形填充之下。
   - **整句非等比缩放、旋转与平移**：
     - 等比缩放（`scalePermilleX == scalePermilleY`）直接作用于 `fontSizePx` 保持矢量轮廓锐利；非等比缩放（`scalePermilleX != scalePermilleY`）以字幕中心为锚点做确定性双线性重采样。
     - 若 `motion.rotationMilliDeg != 0`（`sway` 循环），以字幕包围盒中心为枢轴做确定性双线性反向映射旋转。
     - 最后叠加 `motion.offsetXPx / motion.offsetYPx`（`slideIn / slideOut`）并裁切到 `[0, canvas.widthPx) × [0, canvas.heightPx)`；若完全移出画布外，返回合法空帧标记而非 `S4_CAPTION_GLYPH_UNAVAILABLE`。

### 2.3 `NormalizedTimelineSnapshot`、导出克隆钉死与 `captionBurnEnabled` / `captionBurnExecutionWired` 接线

1. **`NormalizedTimelineSnapshot` 新增字段**（`packages/studio_document/lib/program_compositor_contract.dart`）：
   - `bool burnCaptions = true`（默认值 `true`，保证既有 Foundation `exportVideo` 与全部 S4 单测零破坏）
   - `Map<String, Map<String, dynamic>>? captionMotionByCaptionId`（冻结深拷贝）
   - `Map<String, Map<String, dynamic>>? captionStylesByCaptionId`（冻结深拷贝）
   - `Map<String, List<Map<String, dynamic>>>? captionWordsByCaptionId`（冻结深拷贝）
2. **`S1ProgramCompositor` 与 `S1NativeCpuFrameSource` 配合 `burnCaptions`**：
   - `S1ProgramCompositor.admitS1`、`composePixels`、`compose`：当 `!snapshot.burnCaptions` 时不要求 `coverageForCaption` 且跳过字幕绘制；当 `snapshot.burnCaptions` 为 `true` 且 `captionEntries.isNotEmpty` 时，继续强制要求 `coverageForCaption != null`（否则 `S1_CAPTIONS_UNSUPPORTED`），并从 `snapshot` 读取 `captionMotionByCaptionId`、`captionStylesByCaptionId`、`captionWordsByCaptionId` 构造 `CaptionProgramDrawEntry`。
   - `S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:111-117`）：仅在 `input.snapshot.burnCaptions` 为 `true` 时执行 `S4_CAPTION_SNAPSHOT_MISMATCH` 检查；当 `burnCaptions == false` 时，允许工程存在可见字幕而 `captionEntries` 为空（明确由用户关闭烧录，不是静默遗漏）。
3. **导出克隆钉死（`ExportTimelineClone` 与 `ProfessionalWorkbenchController`）**：
   - `exportCloneTimelineFromSession()`、`bindExportCloneForExportStart()`（`professional_workbench_controller.dart:1257-1363`）：
     - 在导出启动时钉死 `payload['captionBurnEnabled'] = session.captionBurnEnabled`。
     - 若 `session.captionBurnEnabled == true`：写入 `payload['captions'] = doc.captionEntriesFromProjectJson(project, visibleOnly: true)`，并同步提取钉死 `captionMotionByCaptionId`（经 `readProjectCaptionMotion(project)` 校验，损坏即抛 `CAPTION_MOTION_INVALID`）、`captionStylesByCaptionId`（经 `CaptionProgramStyleSpec` 校验，非法即抛 `TEXT_STYLE_INVALID`）、`captionWordsByCaptionId`。
     - 若 `session.captionBurnEnabled == false`：写入 `payload['captions'] = <Map<String, dynamic>>[]`，不烧录硬字幕（侧车 SRT/VTT/ASS 交付路径保持独立可用）。
   - `export_timeline_clone.dart:36-150`（`_snapshotFromTimeline`）与 `professional_workbench_controller.dart:1519-1650`（`_snapshotFromTaskFixedTimeline` / `_exportComposeSnapshot` / `executeRenderJob` 4488-4502 行）：完整透传上述四个新字段，确保排队后修改开关、文字、样式、动效或轨道静音不会影响已钉死的导出任务。
   - `packages/studio_sdk/lib/studio_sdk.dart:5991-6113`（Foundation `exportVideo`）：同步提取 `captionMotionByCaptionId`、`captionStylesByCaptionId`、`captionWordsByCaptionId` 写入 `NormalizedTimelineSnapshot`（`burnCaptions: true`），保持 Foundation 与产品壳行为一致。
4. **监视器同步（`ProgramCompositorMonitor`）**：
   - `packages/studio_editor_ui/lib/program_compositor_monitor.dart:529-580` 的 `_snapshotFromSession` 提取同一套 `captionMotionByCaptionId`、`captionStylesByCaptionId`、`captionWordsByCaptionId`（监视器始终 `burnCaptions: true`，按 `isCaptionTrackVisibleInProject(projectJson)` 控制轨道静音/独奏可见性）。
   - 当 `SetCaptionMotion`、`SetCaptionStyle`、字幕文本或词级时间发生变更时，通知监视器重新合成当前帧。
5. **`captionBurnExecutionWired` 与 `exportCaptionsHaveMotion` 诚实状态**：
   - `DesktopWorkbenchSession.captionBurnExecutionWired` 默认保持 `false`（裸会话、未绑定 `coverageForCaption` 或 Web 宿主下仍为 `false`，既有裸会话单测语义完全保持真实）。
   - 桌面宿主 `apps/studio_demo/lib/main.dart:183-211, 448-469` 在绑定含非空 `coverageForCaption` 的 `S1ProgramCompositor`（及后续 `onComposeLiveDocumentBound` 重绑成功）时，将 `session.captionBurnExecutionWired = true`；若无可用字体导致 `coverageForCaption == null`，保持 `false`。
   - `session.exportCaptionsHaveMotion` 改为根据 `nleDocument` 中 `extensions['studio.caption_motion.v2']` 是否含非静止动效实时同步（不再写死 `false`）。

6. **烧录开关默认关闭与当前导出行为的关系（本轮明确选择）**：
   - 现状：`captionBurnEnabled` 默认 `false`（`workbench_session.dart:2907`），但 `bindExportCloneForExportStart`（`professional_workbench_controller.dart:1334`）无论开关是否打开，都会把可见字幕写入 `payload['captions']`。合成器只要快照里有字幕条目且已注入 `coverageForCaption`，就会把静态字幕画进节目帧。导出栏在开关打开且未接通时提示「字幕烧录尚未接通，不会假装已烧录」，与这条无条件写入并不一致。
   - 本轮选择：产品壳桌面导出以导出启动时钉死的 `captionBurnEnabled` 为准。默认关闭时，产品壳桌面导出不烧录硬字幕，即使工程里有可见字幕；用户打开开关后，导出才烧录样式与动效字幕。这会改变「开关关闭时仍把可见字幕写入导出快照」的现状，属于接通烧录开关，而不是保持无条件烧录。
   - 节目监视器始终绘制可见字幕，供编辑时查看，不读取 `captionBurnEnabled`。因此只有开关打开时，监视器画面才与产品壳桌面导出的字幕结果一致。开关关闭时，预览有字幕、导出无硬字幕，是用户选择的交付差异，不写成预览与导出已经一致。
   - Foundation `exportVideo` 与既有 S4 测试没有这个产品开关，快照 `burnCaptions` 默认 `true`，继续按可见字幕烧录，避免破坏既有合约。
   - 侧车字幕导出（SRT / VTT / ASS）不受烧录开关影响。

### 2.4 动态字幕页与源区间字幕裁剪对齐

1. **动态字幕页（`packages/studio_editor_ui/lib/professional_workbench_panels.dart:1244-1305`）**：
   - 页内字级动态状态预览改为调用 `CaptionMotionSampler().sample(...)`，淘汰与合成器脱节的硬编码 `i <= activeWordIndex` / `scale: 1.2` 逻辑。预览输入不得使用 `controller.caption()`：有 `asrWords` 时，它把 `WordTimedCaption.startMs` 设为第一个词的 `startMs`（`professional_workbench_controller.dart:3734-3744`），而且数据来自选中片段的 `primaryText` / `asrWords` / `captionStyle`，不是时间线字幕。
   - 在动态字幕页提供明确可撤销操作，把当前选中片段的动态文字样式与词级时间同步写入时间线字幕。对应规则如下，不按文本匹配，也不新建字幕：
     - 选中片段 id 取 `ProfessionalWorkbenchController.clipId`。
     - 目标字幕是 `nleDocument['captions']` 中 `anchor.kind` 为 `clipLocal` 或 `source`，且 `anchor.clipId` 等于该选中片段 id 的条目。`anchor.kind == absolute` 的字幕没有 `clipId`，一律不关联。
     - 没有目标字幕时拒绝本次同步，不新建字幕，状态说明该片段没有关联的时间线字幕。
     - 有一条或多条目标字幕时，对每一条目标字幕写入相同的动效预设。一个片段上的多条字幕都挂在该片段上，页内状态是片段级的，没有单条字幕选择。
     - 目标字幕所在字幕轨若锁定，整次同步拒绝，不写任何一条。
     - `manualEdited` 是 `professionalData['clips'][clipId]['asrWords']` 词条上的标记，用来保护这些词不被后续识别结果覆盖。它不是时间线字幕字段。用户明确执行同步时，写入的是当前 `asrWords` 的文本和时间，包括已经 `manualEdited == true` 的词。同步不清除、也不改写 `asrWords` 上的 `manualEdited`。
     - 同步不改时间线字幕的 `text`、`timelineRange` 或 `manualFields`，只写 `studio.caption_motion.v2` 与 `studio.caption_words.v1`。
     - 时间线字幕的手工保护是该字幕上的 `manualFields`，可包含 `text`、`timing`、`style`、`speaker`。它和片段 `asrWords` 上的 `manualEdited` 不是同一侧。本次同步是用户明确操作，不是自动识别覆盖。`manualFields` 含 `text` 或 `timing` 时，不因此拒绝写入上述两个扩展，因为同步不改字幕正文，也不改字幕的 `timelineRange`。同步也不增删 `manualFields`。
   - **页内词时间换算**：动态字幕页现在用片段本地毫秒 `max(0, (playheadUs - clip.startUs) ~/ 1000)` 直接和 `asrWords.startMs` 比较（`professional_workbench_panels.dart:1176-1179`），所以页内 `asrWords` 是片段本地毫秒。写入 `studio.caption_words.v1` 前换成字幕本地毫秒：
     - 字幕相对片段起点的时间线偏移 `offset = caption.timelineRange.start - host.timelineRange.start`。
     - `captionLocalMs = clipLocalMs - roundTiesToEven(offset 换成毫秒)`。
     - 换算后，丢掉与该字幕本地区间 `[0, captionDurationMs)` 不相交的词。仍相交但越界的词，把 `startMs` 钳到 0，把 `endMs` 钳到 `captionDurationMs`。
     - 页内预览在存在目标字幕时，读取播放头所在那条目标字幕在 `nleDocument` 中的 `studio.caption_motion.v2`、`studio.caption_style.v1` 和 `studio.caption_words.v1`，与监视器和桌面导出使用同一份扩展数据。采样时间是该字幕的本地毫秒：`captionLocalMs = clipLocalPlayheadMs - roundTiesToEven(offset 换成毫秒)`。构造 `WordTimedCaption` 时 `startMs` 固定为 0，`words` 使用该字幕已存储的字幕本地毫秒。不把 `mapLegacyCaptionStyle` 的页内样式，也不把片段 `asrWords`，当作已同步后的预览源。
     - 播放头不在任何目标字幕内时，页内不显示词级高亮。
     - 没有目标字幕，或目标字幕还没有写入这些扩展时，页内可以继续显示片段上的 `asrWords` 状态，但必须标明尚未写入时间线，不能显示成已与监视器或导出一致。检查器之后单独改时间线字幕的样式或动效时，页内预览跟随时间线扩展，不跟随片段配置。
   - 根据 `session.captionBurnExecutionWired` 诚实展示边界提示：`true` 时显示「桌面端已接入合成器字幕烧录（含样式与动效，与节目监视器共用求值）；Web 端开启烧录时诚实拒绝」；`false` 时保留既有未接通提示。
   - `packages/studio_editor_ui/lib/export_rail_taskbar.dart:438-479` 同步更新文案：`pro-export-caption-burn` 副标题改为「默认关闭 · 开启后按节目合成器烧录样式与动效字幕」；当 `exportCaptionsHaveMotion` 为 `true` 且 `captionBurnExecutionWired` 为 `true` 时，不再显示过时的「导出的字幕不含动效」。
2. **源区间字幕裁剪（`packages/studio_document/lib/explicit_source_caption_crop.dart`）**：
   - 当 `applyExplicitSourceCaptionCrop` 触发 `ExplicitSourceCaptionCropShape.split`（生成 `rightCaptionId`）时：
     - 若 `extensions['studio.caption_motion.v2']` 包含原 `captionId`，调用 `inheritMotionOnCaptionSplit` 为 `rightCaptionId` 继承动效；
     - 若 `extensions['studio.caption_style.v1']` 包含原 `captionId`，深拷贝样式条目到 `rightCaptionId`。
   - 当触发 `ExplicitSourceCaptionCropShape.croppedEmpty` 删除原字幕时：同步从 `studio.caption_motion.v2`、`studio.caption_style.v1` 与 `studio.caption_words.v1` 移除该 `captionId`，避免孤立键。
   - 词级时间裁切先把源切口换成字幕本地时间线时间。`removeStart`、`iStart`、`iEnd` 和 `anchor.range` 都是相对宿主 `sourceRange.start` 的源时间（`explicit_source_caption_crop.dart:60-62`）。绘制用的字幕本地时间来自 `timelineRange`。宿主只允许线性 `timeMap`，`rate` 可以不是 1。换算使用与 `projectSourceCaptionTimeline`（`caption.dart:305-336`）相同的步骤：先用线性逆映射得到相对宿主片段起点的时间线偏移，即源偏移除以该线性 `rate`；再加上宿主片段的 `timelineRange.start`，得到序列上的时间线位置；再减去裁切前该字幕的 `timelineRange.start`，得到原字幕本地时间。也就是：字幕本地时间 = 宿主 `timelineRange.start` + 源偏移 / `rate` − 裁切前该字幕 `timelineRange.start`，等价于 源偏移 / `rate` −（裁切前该字幕 `timelineRange.start` − 宿主 `timelineRange.start`）。宿主片段不从序列 0 开始时，不能省略宿主 `timelineRange.start`。不另写一套速率公式。
   - 记原字幕在源坐标中的范围为 `[s, e)`。`split` 时左段保留源区间 `[s, iStart)`，右段保留 `[iEnd, e)`，中间 `[iStart, iEnd)` 被删除。
     - 左段保留原 `captionId`。把 `iStart` 换成原字幕本地时间 `leftKeepEndMs`。删除 `startMs >= leftKeepEndMs` 的词；仍跨过该边界的词把 `endMs` 裁到 `leftKeepEndMs`。
     - 右段使用 `rightCaptionId`。把 `iEnd` 换成原字幕本地时间 `rightKeepStartMs`，不要用 `iStart`。删除 `endMs <= rightKeepStartMs` 的词；仍跨过该边界的词把 `startMs` 裁到 `rightKeepStartMs`。然后每个保留词减去 `rightKeepStartMs`，使时间相对右段新的 `timelineRange.start`。被删中间区间里的词不得留在右段。
   - `trimmedStart` 保留源区间 `[iEnd, e)`，字幕 id 不变。按 `iEnd` 换算出的原字幕本地时间作为新起点，裁掉并平移，规则与右段相同。
   - `trimmedEnd` 保留源区间 `[s, iStart)`，字幕 id 不变。按 `iStart` 换算出的原字幕本地时间作为保留终点，规则与左段相同。
   - `split` 时样式和动效仍按上文继承到 `rightCaptionId`。词级时间按本段裁切后分别写回左右两段。

### 2.5 跨端与 Web 边界

1. **Web 导出显式拒绝字幕烧录（绝不静默丢弃）**：
   - `apps/studio_web/lib/wasm_program_compositor.dart:196-225`（`registerWasmEncodeS1Override`）在 `clipColorGrades`、`clipMotionMasks` 检查之后增加：
     - 若 `snapshot.burnCaptions && snapshot.captionEntries.isNotEmpty`，抛出 `StudioException('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED')`。
     - 若 `snapshot.burnCaptions == false`，Web `sm_export` 正常放行（与桌面关闭字幕烧录一致）。
2. **Web 导出栏诚实文案**：
   - `packages/studio_editor_ui/lib/export_rail_taskbar.dart:460-465` 将 `'Web 无 libass，开启时诚实失败'` 更新为 `'Web 导出暂不支持字幕烧录（sm_export 不含字形绘制），开启时诚实拒绝'`（保留 `Key('pro-export-burn-web-fail')`）。
3. **无 `dart:io` 泄漏**：
   - `studio_document` 保持零 `dart:io`；`studio_sdk` 拆出 `caption_shaper_coverage_pure.dart` 零 `dart:io`；Web 不导入 `studio_sdk.dart` 聚合 barrel。
4. **双监视器路径边界**：
   - `ProgramCompositorMonitor` 上不叠加 `LiveCaptionOverlay`，避免双重字幕或与导出不一致；`StudioWorkbenchMonitor` / `DefaultWorkbenchLivePreview` 保持演示/历史组件定位，不宣称与导出一致。

---

## 三、文件边界（须获 4/4 审核同意后方可修改）

### 3.1 允许修改或新增的产品文件

- `packages/studio_document/`：
  - `lib/caption_program_frame_draw.dart`（扩展 `CaptionProgramStyleSpec`、`CaptionProgramDrawEntry`、`CaptionGlyphCoverage.rgba`、`drawCaptionsOntoProgramFrame` 与合法空帧区分）
  - `lib/caption_s1_compose.dart`（解析透传动效、样式与词级时间扩展表）
  - `lib/program_compositor_contract.dart`（`NormalizedTimelineSnapshot` 新增 `burnCaptions`、`captionMotionByCaptionId`、`captionStylesByCaptionId`、`captionWordsByCaptionId`）
  - `lib/export_timeline_clone.dart`（`_snapshotFromTimeline` 透传上述四字段）
  - `lib/s1_program_compositor.dart`（按 `burnCaptions` 门控并向 `captionProgramDrawEntriesFromSnapshot` 透传动效/样式/词级时间）
  - `lib/explicit_source_caption_crop.dart`（`split` 继承与 `croppedEmpty` 清理扩展表）
  - `lib/studio_document.dart`（仅导出新增纯 Dart 字幕样式/词级时间符号，按需）
- `packages/studio_sdk/`：
  - `lib/caption_shaper_coverage_pure.dart`（新增：无 `dart:io` 的纯 Dart `studio_text_shaper` 样式/逐单元/描边/底板/旋转光栅化）
  - `lib/caption_shaper_coverage.dart`（re-export 纯 Dart 库，保留 `File` 字体加载并接入新覆盖回调）
  - `lib/s1_native_cpu_frame_source.dart`（`S4_CAPTION_SNAPSHOT_MISMATCH` 仅在 `snapshot.burnCaptions == true` 时触发）
  - `lib/studio_sdk.dart`（Foundation `exportVideo` 透传 `captionMotionByCaptionId` / `captionStylesByCaptionId` / `captionWordsByCaptionId`）
- `packages/studio_editor_ui/`：
  - `lib/professional_workbench_controller.dart`（导出克隆钉死 `captionBurnEnabled` 与字幕动效/样式/词级时间；`exportCaptionsHaveMotion` 同步；动态字幕页同步写入 `nleDocument` 可撤销方法）
  - `lib/program_compositor_monitor.dart`（`_snapshotFromSession` 透传动效/样式/词级时间；变更触发重合成）
  - `lib/professional_workbench_panels.dart`（动态字幕页改用 `CaptionMotionSampler` 采样、提供同步写入时间线入口、按 `captionBurnExecutionWired` 更新边界文案）
  - `lib/export_rail_taskbar.dart`（更新字幕烧录副标题、动效提示与 Web 拒绝文案）
- `apps/studio_demo/`：
  - `lib/main.dart`（绑定/重绑 `coverageForCaption` 时同步 `session.captionBurnExecutionWired`）
- `apps/studio_web/`：
  - `lib/wasm_program_compositor.dart`（`burnCaptions && captionEntries.isNotEmpty` 时抛 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`）

### 3.2 允许新增或调整的测试文件

- 新增定向测试：
  - `packages/studio_document/test/group_b_caption_pec_20261228_test.dart`
  - `packages/studio_sdk/test/group_b_caption_pec_20261228_test.dart`
  - `packages/studio_editor_ui/test/group_b_caption_pec_20261228_test.dart`
  - `apps/studio_web/test/group_b_caption_pec_20261228_test.dart`（纯 Dart/Wasm 覆盖层拒绝行为断言）
- 既有测试影响说明：
  - 裸 `DesktopWorkbenchSession()` 仍保持 `captionBurnExecutionWired == false`，因此 `capability_d6_caption_20261228_test.dart`、`group_a_step3_t22_t23_workbench_20261228_test.dart`、`native_background_runners_registration_r4_test.dart`、`export_rail_taskbar_b6_20261227_test.dart`、`export_rail_and_media_bin_test.dart` 中对裸会话 `captionBurnExecutionWired == false` 的断言无需破坏；若 `export_rail_taskbar_b6_20261227_test.dart` 断言了旧的 `'Web 无 libass，开启时诚实失败'` 文案，仅允许同步更新该一条文案断言。

### 3.3 明确不触碰的边界

- 不放宽 `packages/studio_document/lib/caption.dart:231-236`（`CaptionCue.fromProjectJson`）与 `packages/studio_document/lib/local_admission.dart` 对 `styleEffectId / speakerId / words` 的既有红线。
- 不修改 `packages/studio_media/`（本轮不改动 C++ 媒体引擎或新增 `libass` 依赖）。
- 不接线 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`。

---

## 四、定向测试计划（编码完成后执行）

- **T1（样式字幕监视器与桌面导出一致）**：配置 `SetCaptionStyle`（字号、主字色、描边宽度与颜色、半透明底板、以及 `enabled: false` 退回默认），验证 `ProgramCompositorMonitor` 路径与桌面 `encodeS1ProgramFrameSequence` 路径在同一工程画布、同一帧索引产出逐像素一致的 RGBA / YUV420；验证未注册 `fontRef` 显式拒绝。
- **T2（入场/出场/循环动效与合法空帧）**：覆盖 `fadeIn`、`slideIn`、`scaleIn`、`bounceIn`、`fadeOut`、`slideOut`、`sway`（旋转）、`blink`、`breathe`、`perCharPulse`；验证监视器与桌面导出同帧一致、帧间变化符合 `CaptionMotionSampler`；验证 `typewriter` 全不可见首帧与完全滑出画布帧合法跳过，不误抛 `S4_CAPTION_GLYPH_UNAVAILABLE`；验证透明度仅调制一次无双重衰减。
- **T3（词级动态文字高亮三处同源）**：配置 `karaoke`、`bounce`、`typewriter` 与 `studio.caption_words.v1` 词级时间，验证动态字幕页状态、监视器合成帧与桌面导出帧在激活词切换时刻的高亮色与 1.2x 局部缩放完全一致，且 `ProjectDocument['captions'][i]['words']` 仍为空列表通过 `local_admission`。覆盖第一个词的 `startMs` 不为 0，以及字幕 `timelineRange.start` 与宿主片段起点不一致。页内采样使用 `WordTimedCaption.startMs == 0`，并读取已关联时间线字幕的扩展，而不是 `controller.caption()`。尚未同步时断言页内标明未写入时间线。
- **T4（`captionBurnEnabled` 开关与导出克隆钉死）**：产品壳默认 `captionBurnEnabled = false` 时，桌面导出不含硬字幕且不触发 `S4_CAPTION_SNAPSHOT_MISMATCH`，同时监视器仍绘制可见字幕；`captionBurnEnabled = true` 时桌面导出烧录字幕，并与监视器同帧一致；任务入队后修改 `captionBurnEnabled`、字幕文字、样式、动效或轨道静音，已钉死导出任务输出不受影响。Foundation `exportVideo` 在未设置 `burnCaptions` 时仍按默认 `true` 烧录可见字幕。
- **T5（轨道静音/独奏与 `captionBurnExecutionWired` 诚实状态）**：静音字幕轨后监视器与导出均不绘制字幕；裸 `DesktopWorkbenchSession` 下 `captionBurnExecutionWired == false`；绑定含非空 `coverageForCaption` 的 `S1ProgramCompositor` 后为 `true`；无字体覆盖时保持 `false`；`exportCaptionsHaveMotion` 随动效存在与否同步变化。
- **T6（损坏数据与既定红线拒绝）**：损坏的 `studio.caption_motion.v2` / `studio.caption_words.v1` 抛 `CAPTION_MOTION_INVALID`；非法 `studio.caption_style.v1`（非法颜色、越界字号/描边/底板透明度）抛 `TEXT_STYLE_INVALID`；存在可见单元但字形覆盖为 `null` 抛 `S4_CAPTION_GLYPH_UNAVAILABLE`；非全画布抛 `S4_CAPTION_LAYOUT_NOT_FULL_CANVAS`；`burnCaptions == true` 且快照漏传可见字幕仍抛 `S4_CAPTION_SNAPSHOT_MISMATCH`。
- **T7（源区间字幕裁剪扩展表一致）**：`applyExplicitSourceCaptionCrop` 触发 `split` 后，右半段 `rightCaptionId` 继承原字幕的 `studio.caption_motion.v2`、`studio.caption_style.v1` 与裁到右半段本地时间轴后的 `studio.caption_words.v1`；左半段词级时间裁掉切口之后的部分；`trimmedStart` / `trimmedEnd` 按裁后本地时间轴裁切词级时间；触发 `croppedEmpty` 后扩展表不留孤立键；裁剪后的工程在监视器与桌面导出中一致。覆盖宿主片段 `timelineRange.start` 不为 0，且线性 `rate` 不为 1 的情况，断言左右段以及 `trimmedStart`、`trimmedEnd` 的词边界按「宿主 `timelineRange.start` + 源偏移 / `rate` − 裁切前字幕 `timelineRange.start`」计算。
- **T8（Web 导出显式拒绝与无 `dart:io`）**：Web `registerWasmEncodeS1Override` 在 `burnCaptions == true && captionEntries.isNotEmpty` 时抛 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`（绝不静默丢弃）；`burnCaptions == false` 时正常放行；静态校验 `caption_shaper_coverage_pure.dart` 不含 `dart:io`。
- **T9（既有回归）**：重跑 `packages/studio_document/test/preview_export_consistency/s4_*`、`packages/studio_sdk/test/preview_export_consistency/s4_*`、`caption_side_burnin_contract_20261217_test.dart`、`capability_d6_caption_20261228_test.dart`、`export_rail_taskbar_b6_20261227_test.dart` 与 `explicit_source_caption_crop` 既有测试，确认无回退。

---

## 五、明确不做与诚实边界

1. **不宣称整体 PEC 已完成**：本规划仅覆盖桌面端字幕烧录与动态文字的预览/导出一致，不代表整体预览与导出一致（PEC）全部闭环。
2. **Web 端本轮不实现视频内字幕烧录**：Web `sm_export` 不含字幕光栅化，开启烧录且存在可见字幕时以 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 诚实拒绝；Web 侧车字幕（SRT / VTT / ASS）导出与时间线编辑不受影响。
3. **不接入纯规划演示面板**：`planCaptionBurnin`（`CaptionBurninPlanner`）与 `KineticTitleEvaluator`（`setKineticTitleTemplate`）本轮继续保持纯规划演示态，不伪装成已接入节目合成器；`LiveCaptionOverlay` 不宣称与导出一致。
4. **排版与字形能力诚实边界**：不实现任意 ASS 高级脚本特效（`\pos`、`\clip`、`\p` 矢量绘图）无损烧录，不实现彩色字体表（COLR / sbix / CBDT / SVG）渲染，不做 CPU 假粗体/假斜体合成。
5. **不恢复已暂停的测试项**：组 A 第 5 项全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停；Linux 定向测试通过不写成六端真机验收通过。
6. **不越界修改与流程纪律**：不接线 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`；不合入 `main`；未获字幕导出、音频、跨端、美术设计 4/4 同意前不编码。
