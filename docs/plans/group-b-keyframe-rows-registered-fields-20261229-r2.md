# 组 B 规划：专业时间线按已登记字段展示关键帧行（R2）

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方审核**。只写规划，未修改产品代码。须经 **字幕导出、音频、跨端、美术设计 4/4** 全部审核同意后方可进入编码与测试阶段。
- **相对 R1**：R1 为远端 `53daf1ed27a1252e8df9fe5f2d1da0035e34b062` 的 `docs/plans/group-b-keyframe-rows-registered-fields-20261229.md`。美术设计与音频同意 R1，没有必须修改的点。跨端不同意，提出 3 条必须修改。本 R2 闭合这 3 条：
  1. 不再要求整次时间线重建的 `debugProfessionalJsonRoundTrips` 增量为 0。现役 `ProTimelineEditor` 在 `pro_timeline_editor.dart:369-371` 调用 `s.professional.trackKindFor`，`trackKindFor`（`professional_nle_adapter.dart:594-597`）读取 `data`，而 `data` 是 `session.professionalData`（`professional_workbench_controller.dart:2275`），每次读取都会深拷贝并递增该计数（`workbench_session.dart:566-568`）。改为只约束新增收集器和关键帧行读取 `session.professionalPanelPreview`，并断言新增路径不额外增加深拷贝。
  2. 拖拽跟随只适用于移动预览。`pro_timeline_editor.dart:461-463` 在移动和左缘修剪时都会把可视左缘换成 `dragTarget`。左缘修剪提交会按源起点偏移重定关键帧局部时间（`edit_algebra.dart:1984-1990`），预览阶段文档未改，关键帧留在已提交的时间线位置。
  3. 损坏隔离扩大到 `nleDocument` 的结构损坏。`restoreProjectJson` 在 `workbench_session.dart:4551-4554` 原样载入 `json['professional']`，损坏结构可以进入会话。
- **源码基线**：产品代码仍以 `cc26aad3afdd3238272663d29b8331de87102373` 为准。起草本 R2 时远端 `origin/feat/studio-foundation-20261125` 顶端为 `53daf1ed27a1252e8df9fe5f2d1da0035e34b062`（只新增 R1 规划）。原基线说明：`cc26aad3afdd3238272663d29b8331de87102373`（记录源字幕区间裁切完成的 `docs/plans/HANDOFF.md` 更新；产品代码 `ca9af7c1`，测试 `df6aff9d`）。`origin/main` 保持 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`。
- **任务来源与切片选择**：
  - 剩余列表对照 `docs/studio/closed-items-assignment-20261210.md:35,38`、`docs/studio/refused-frozen-to-pending-20261211.md:24,27`、`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`。
  - 原先列于其前的「工作台 MP4 烧录与预览烧录」桌面端已由组 B 字幕 PEC（`docs/plans/group-b-caption-pec-20261228-r3.md` / 远端 `2747436d..04fef901`）闭环，`apps/studio_demo/lib/main.dart:400,471` 已将 `captionBurnExecutionWired` 置为 `true` 且 `ExportRailTaskbar`（`packages/studio_editor_ui/lib/export_rail_taskbar.dart:435-485`）已接线 `pro-export-caption-burn`；Web 端因 `sm_export` 不含字形绘制按既定边界以 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 诚实拒绝。因此按既有剩余列表顺序，下一项未闭环切片为 **关键帧行（按已登记字段展示）**。

---

## 一、现状核对（对照远端 `cc26aad3afdd3238272663d29b8331de87102373`）

### 1.1 已有已登记字段与关键帧读写基础（直接复用，不新造字段或命令）

1. **文档层 `nleDocument`（`packages/studio_document`）6 类已登记效果与参数**：
   - `opacity`：`packages/studio_document/lib/edit_algebra.dart:1788-1885`（`SetOpacityKeyframe` / `RemoveOpacityKeyframe`）、`effect_registry.dart:9-59`，已登记参数为 `value`。
   - `transform2d`：`packages/studio_document/lib/transform_edit.dart:3-60`（`SetTransformKeyframe` / `RemoveTransformKeyframe`）、`effect_registry.dart:242-250`（`identityTransform2d`），7 个已登记参数：`translateX`、`translateY`、`scaleX`、`scaleY`、`rotationDeg`、`anchorX`、`anchorY`。
   - `crop`：`packages/studio_document/lib/raster_keyframe_edit.dart:4-75`（`SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe`）、`effect_registry.dart:517-522`（`identityCrop`），4 个已登记参数：`left`、`top`、`right`、`bottom`。
   - `colorBasic`：`packages/studio_document/lib/raster_keyframe_edit.dart:4-75`、`effect_registry.dart:523-527`（`identityColorBasic`），3 个已登记参数：`exposureStops`、`contrast`、`saturation`。
   - `mask`：`packages/studio_document/lib/clip_mask_edit.dart:72-120, 360-405`（`SetClipMaskTransformKeyframe` / `RemoveClipMaskTransformKeyframe`），已登记参数为 `transform`。
   - `gain`：`packages/studio_document/lib/clip_gain_edit.dart:15-50, 180-220`（`SetGainKeyframe` / `RemoveGainKeyframe`），已登记参数为 `gainDb`。
2. **专业工作台动效曲线（`packages/studio_motion_fx`）13 个已登记属性**：
   - `packages/studio_motion_fx/lib/src/keyframes.dart:129-158`（`AnimatedPropertySchema.registered`）登记 13 项：`opacity`、`crop.left`、`crop.right`、`crop.top`、`crop.bottom`、`position.x`、`position.y`、`anchor.x`、`anchor.y`、`scale.x`、`scale.y`、`rotation`、`audio.gainDb`。
   - 存储在 `professional['clips'][clipId]['curve']`（按属性分桶或兼容旧版单轨顶层 `keys`），由 `packages/studio_motion_fx/lib/src/clip_motion_mask.dart:131-180`（`parseClipMotionCurveBucket`）与 `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2440-2506` 读写。
3. **无拷贝只读视图与色彩/形状图例**：
   - `packages/studio_editor_ui/lib/workbench_session.dart:566-574`：`session.professionalPanelPreview` 返回 `_professional` 只读引用，不触发 `session.professionalData` 的 `jsonDecode(jsonEncode(_professional))` 整树深拷贝（`debugProfessionalJsonRoundTrips` 保持不增）。
   - `packages/studio_editor_ui/lib/workbench_motion_language.dart:153-180`（`MotionLanguageLegend`）：已定义 12D 非纯色视觉语言（色值 + 形状 `diamond` / `square` / `triangle` + 文本）。

### 1.2 实际缺口（缺口仍未关闭）

1. **现役专业时间线无关键帧行与展开入口**：
   - `DesktopWorkbenchShell`（`packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1781`）挂载的是 `ProTimelineEditor`（`packages/studio_editor_ui/lib/pro_timeline_editor.dart:145`）。
   - `ProTimelineEditor` 工具栏（`pro_timeline_editor.dart:260-330`）没有关键帧行展开/折叠开关；轨道行列表 `trackRows`（`pro_timeline_editor.dart:355-545`）每条轨道固定单行 `SizedBox(height: 78)`，未在轨道下按已登记字段展开关键帧行，用户只能在右侧检视器逐项翻看，无法在时间线对齐查看各字段的关键帧位置。
2. **旧时间线已废弃且仅单行叠画**：
   - `packages/studio_editor_ui/lib/studio_workbench_timeline.dart:23` 已标 `@Deprecated('Use DesktopWorkbenchShell / ProfessionalTimeline instead...')`，其 `workbench-keyframes-expand`（`:128-135`）只在片段底部绘制单行 12px `_ClipKeyframePainter`（`:675-687, 807-858`），将全部通道点叠在同一条线上，不按已登记字段分行。
3. **诚实说明页仍保留未分行口径**：
   - `packages/studio_editor_ui/lib/closed_items_entry_shell.dart:611-626`（`KeyframesHonestyNote`）仍写「不按已登记字段分行，不定空行」，且被 `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart:219-232` 冻结断言。本切片保持该旧壳测试不变（见第五节），在现役 `ProTimelineEditor` 落地真实按已登记字段分行，并严格遵守「只展示已登记字段、不定空行」。

---

## 二、方案设计

### 2.1 纯 Dart 已登记字段关键帧行收集器（新增 `packages/studio_editor_ui/lib/registered_keyframe_rows.dart`，Web 安全）

新增纯 Dart 数据模型与只读收集器，**零 `dart:io`、零 barrel 导入、零 `professionalData` 深拷贝**（仅读取 `session.professionalPanelPreview`、`session.tracks`、`session.clips`）：

1. **不可变数据结构**：
   - `RegisteredKeyframePoint`：`clipId`、`timelineUs`（按所属片段当前时间线起点换算的微秒位置）、`localTimeSec`、`valueSummary`（用于 `Tooltip` / `Semantics`）、`interpolation`（`hold` / `linear` / 曲线插值名）、`effectEnabled`（文档效果 `enabled != false`；曲线恒为 `true`）。
   - `RegisteredKeyframeRow`：`trackId`、`fieldId`（稳定主键，如 `doc:opacity.value`、`doc:transform2d.scaleX`、`doc:crop.left`、`doc:colorBasic.contrast`、`doc:mask.transform`、`doc:gain.gainDb`、`curve:position.x`）、`source`（`document` / `motionCurve`）、`motionPropertyId`（仅 `curve:*` 非空，用于同步检视器曲线属性选择）、`label`（中英文稳定标签）、`channel`（映射至 `AdmittedKeyframeChannel`，决定 `MotionLanguageLegend` 色值与形状）、`effectEnabled`（该行是否全为已停用效果）、`points`（按 `timelineUs` 升序排列，至少 1 个点）。
   - `TrackKeyframeRowsResult`：`rows`（`List<RegisteredKeyframeRow>`）与 `skippedUnregisteredCount`、`skippedInvalidCount`（只读诊断计数，便于单测验证未登记字段与损坏数据被诚实过滤而不崩溃）。
2. **严格白名单（只认已登记字段，绝不渲染未登记字段，绝不生成空行）**：
   - **文档层 `nleDocument`（`session.professionalPanelPreview['nleDocument']`）**：
     - 仅当 `nleDocument` 是 `Map` 且含 `effects` 列表时扫描。按 `sequences` 中对应片段的 `effectIds`（若 `sequences` 缺失或片段尚未同步则回落 `effect['owner']['kind'] == 'clip' && effect['owner']['id'] == clip.id`）关联到当前轨道的 `clip`。
     - 仅接受以下 6 类已登记 `(type, param)`：
       - `('opacity', 'value')` → `doc:opacity.value`（`AdmittedKeyframeChannel.opacity` / `diamond`）
       - `('transform2d', p)` 且 `doc.identityTransform2d.containsKey(p)` → `doc:transform2d.$p`（`AdmittedKeyframeChannel.transform2d` / `square`）
       - `('crop', p)` 且 `doc.identityCrop.containsKey(p)` → `doc:crop.$p`（`AdmittedKeyframeChannel.transform2d` / `square`）
       - `('colorBasic', p)` 且 `doc.identityColorBasic.containsKey(p)` → `doc:colorBasic.$p`（`AdmittedKeyframeChannel.opacity` / `diamond`）
       - `('mask', 'transform')` → `doc:mask.transform`（`AdmittedKeyframeChannel.transform2d` / `square`）
       - `('gain', 'gainDb')` → `doc:gain.gainDb`（`AdmittedKeyframeChannel.gain` / `triangle`）
     - 其他任何 `type` 或 `param` 一律计入 `skippedUnregisteredCount` 并忽略，不生成行。
     - 每个关键帧的 `localTime` 经 `doc.Q.fromJson` 转为秒数 `localTimeSec`；若 `localTime` 损坏、非有限数、或超出 `[0, clip.durationUs / 1e6]`（允许 1 微秒浮点容差），计入 `skippedInvalidCount` 并跳过，不抛未捕获异常。
     - 时间线位置：`timelineUs = effectiveClipStartUs + (localTimeSec * 1e6).round()`。
     - **只有移动预览**（`dragSide == 'move'` 且该片段正在拖动）把 `effectiveClipStartUs` 设为临时起点 `dragTarget`，使关键帧行跟随片段移动。
     - **左缘修剪预览**（`dragSide == 'left'`）虽然也会把片段可视左缘换成 `dragTarget`（`pro_timeline_editor.dart:461-463`），但预览阶段文档未改，提交时才按源起点偏移重定关键帧局部时间（`edit_algebra.dart:1984-1990`）。因此左缘修剪预览仍用已提交的 `clip.startUs` 加 `localTime`，关键帧不得跟着可视左缘移动。
     - 右缘修剪预览不改变可视左缘，同样使用已提交的 `clip.startUs`。未拖拽时使用已提交的 `clip.startUs`。
   - **动效曲线 `professional['clips'][clipId]['curve']`**：
     - 复用 `ProfessionalWorkbenchController._motionCurveBuckets` 同款逻辑（同时兼容多属性分桶与旧版顶层含 `keys` 的单轨映射）。
     - 键名必须在 `ProfessionalWorkbenchController.motionPropertyIds`（即 `motion.AnimatedPropertySchema.registered` 的 13 项）内；否则计入 `skippedUnregisteredCount` 并跳过。
     - 调用 `motion.parseClipMotionCurveBucket(bucket, expectedProperty: propId, requirePropertyMatch: !isLegacySingleTrack)` 解析；若抛出 `motion.ClipMotionMaskException` 或 `ArgumentError`（损坏桶或非法范围），捕获并计入 `skippedInvalidCount` 后跳过，**绝不阻塞时间线构建**。
     - 仅当 `track.keys.isNotEmpty` 且存在有效有限时间点 `0 <= kf.time <= clip.durationUs / 1e6 + 1e-6` 时产出 `curve:$propId` 行；`audio.gainDb` 映射为 `AdmittedKeyframeChannel.gain`（`triangle`），`opacity` 映射为 `AdmittedKeyframeChannel.opacity`（`diamond`），其余 11 项（裁剪/位置/锚点/缩放/旋转）映射为 `AdmittedKeyframeChannel.transform2d`（`square`）。
3. **确定性排序与轨道可见性**：
   - 若 `!track.visible`，直接返回空行列表（与 `pro_timeline_editor.dart:451` 隐藏轨道不画片段一致）。
   - 同轨内按固定顺序输出：`doc:opacity.value` → `doc:transform2d.*`（按 `identityTransform2d.keys` 顺序）→ `doc:crop.*`（按 `identityCrop.keys` 顺序）→ `doc:colorBasic.*`（按 `identityColorBasic.keys` 顺序）→ `doc:mask.transform` → `doc:gain.gainDb` → `curve:*`（按 `motionPropertyIds` 顺序）。
   - **严禁生成空行**：任何无有效关键帧的已登记字段都不出现在 `rows` 中。

### 2.2 会话视图开关（`packages/studio_editor_ui/lib/workbench_session.dart`）

1. 在 `DesktopWorkbenchSession` 新增非撤销视图开关：
   - `bool keyframesExpanded = false;`（默认折叠，确保既有 844×390 短横屏与所有 `ProTimelineEditor` 布局测试零回归）。
   - `void setKeyframesExpanded(bool value)` 与 `void toggleKeyframesExpanded()`：值变化时仅更新标志并调用 `notifyListeners()`，**不调用 `_pushUndo()`**，不写入 `_Snapshot`，不改变工程 revision，不触发后台任务失效。
   - 在 `restoreProjectJson`（非撤销重建草稿路径）与切工程路径中将 `keyframesExpanded` 重置为 `false`，避免切换工程后残留上个工程的展开态。

### 2.3 专业时间线界面与交互（`packages/studio_editor_ui/lib/pro_timeline_editor.dart`）

1. **工具栏入口（48×48dp）**：
   - 在 `ProTimelineEditor` 工具栏（`pro_timeline_editor.dart:260-330`）紧邻「标记 M」之后新增按钮：
     - `Key('pro-timeline-keyframes-expand')`
     - `TextButton.styleFrom(minimumSize: const Size(48, 48))`
     - 文案：`关键帧行 ${s.keyframesExpanded ? "开" : "关"}`（带语义选中态 `Semantics(button: true, toggled: s.keyframesExpanded)`）。
     - 点击调用 `s.toggleKeyframesExpanded()`。
2. **轨道下方展开的已登记字段行**：
   - 仅当 `s.keyframesExpanded == true` 时，在 `trackRows` 中紧跟每个 `track` 主行（`height: 78`）之后插入该轨的 `RegisteredKeyframeRow` 子行。
   - 每条子行 `Key('pro-keyframe-row-${track.id}-${row.fieldId}')`，固定高度 **`48.0` dp**（满足 48×48dp 触控最小尺寸与无障碍要求）：
     - **左侧行头（宽 `headerWidth`）**：可点击区域（`Key('pro-keyframe-row-head-${track.id}-${row.fieldId}')`，高 48dp），展示通道形状色标 + 字段中文/英文名 + 关键帧数（如 `不透明度 (opacity) · 2`；若效果已停用附加 `· 已停用`）。点击时：若该轨下对应片段未选中则选中首个含该字段关键帧的片段（`s.selectClip(firstClipId)`）；若是 `curve:*` 行则同步调用 `s.professional.selectMotionProperty(row.motionPropertyId!)`，方便用户直接在检视器继续编辑该字段曲线。
     - **右侧轨道泳道（`Expanded` + `ClipRect` + `Stack`）**：与主轨道共享同一 `pps`、`s.scrollOffset` 和播放头竖线（`s.playheadUs / 1e6 * pps - s.scrollOffset`）。
       - 对每个 `point` 在其 `x = point.timelineUs / 1e6 * pps - s.scrollOffset` 位置绘制对应形状（`diamond` / `square` / `triangle`）与 `MotionLanguageLegend.colorForChannel(row.channel)` 色标（同时提供 `Tooltip` 与 `Semantics`，非纯色表达），可点击命中区宽/高均 `>= 48` dp（水平居中于 `x`，使用 `Key('pro-keyframe-point-${track.id}-${row.fieldId}-$index')`），点击时调用 `s.scrubTo(point.timelineUs)` 并选中 `point.clipId`（只读跳转，不改文档）。
3. **无关键帧时的诚实提示（不定空行）**：
   - 当 `s.keyframesExpanded == true` 且全部轨道均无任何已登记字段的关键帧时，**不生成任何空字段行**，仅在 `trackRows` 顶部（或 `editMessage` 下方）显示单行诚实提示 `Key('pro-timeline-keyframes-empty-note')`：「当前工程暂无已登记字段的关键帧；可在检视器动效、裁剪、调色或混音面板添加」。
4. **短横屏与溢出保护**：
   - `ProTimelineEditor` 在 `box.maxHeight < 96` 时走 `SingleChildScrollView`，常规高度走 `Expanded(child: wrapPinchSurface(ListView(children: trackRows)))`（`pro_timeline_editor.dart:640-663`），展开的关键帧子行自然随 `ListView` 纵向滚动，不在 `844×390` 短横屏引发 `RenderFlex` 溢出。

### 2.4 拒绝与诚实边界（Fail-Closed）

1. **未登记字段一律拒绝展示**：`nleDocument` 中未在 6 类白名单内的 `effect.type` 或 `keyframe.param`，以及 `curve` 中不在 `AnimatedPropertySchema.registered` 13 项内的属性名，一律过滤不渲染，绝不伪造字段行。
2. **损坏数据隔离**：损坏的 `curve` 桶（`ClipMotionMaskException`）或越界/非有限 `localTime` 关键帧只跳过该条并记入诊断计数，不让时间线抛出构建异常，也不静默写回或篡改用户文档。
   - `restoreProjectJson` 会原样载入 `json['professional']`（`workbench_session.dart:4551-4554`），因此 `nleDocument` 的结构损坏也必须隔离，不能假定列表和 Map 形状正确。
   - 下列情况跳过对应范围并计入 `skippedInvalidCount`，不抛未捕获异常：`nleDocument` 不是 Map；`effects` 存在但不是列表；效果项不是 Map；效果的 `keyframes` 存在但不是列表；关键帧不是 Map；`sequences` 存在但不是列表，或其中片段、`effectIds` 的形状损坏；`professional['clips']` 或某个 clip 的 `curve` 不是可解析的 Map。
   - 跳过只影响展示，不写回、不修复用户文档。
3. **锁定轨与隐藏轨诚实表现**：隐藏轨（`!track.visible`）不展示其关键帧行；锁定轨（`track.locked`）允许只读查看与播放头跳转，但本切片不新增写操作（既有检视器写入口仍按 `FIELD_LOCKED` 拒绝）。
4. **新增路径不额外深拷贝**：新增收集器和关键帧行只读 `session.professionalPanelPreview`，严禁在新增路径里调用 `session.professionalData` 或 `session.professional.nleDocument`。
   - 不要求整次 `ProTimelineEditor` 重建的 `debugProfessionalJsonRoundTrips` 增量为 0。现役时间线在 `pro_timeline_editor.dart:369-371` 已通过 `trackKindFor` 读取 `session.professionalData`，默认工程的 V1、A1 会让每次重建都增加该计数。本切片不改这条既有读取。
   - 验收方式：直接调用收集器前后，计数不增加；同一工程在展开与折叠两种状态下各重建一次，展开相对折叠不额外增加计数。

---

## 三、撤销 / 重做（Undo / Redo）语义

- **展开/折叠开关与关键帧跳转不入撤销栈**：点击 `pro-timeline-keyframes-expand`、点击行头同步检视器属性、或点击关键帧点跳转播放头，均不调用 `_pushUndo()`，不影响既有撤销/重做步数。
- **与既有关键帧编辑撤销/重做自动同步**：用户在检视器通过 `SetOpacityKeyframe`、`SetTransformKeyframe`、`SetRasterEffectKeyframe`、`SetGainKeyframe`、`SetClipMaskTransformKeyframe` 或 `writeMotionCurve` 写入/删除关键帧后，执行 1 步 `session.undo()` / `session.redo()` 时，`session.professionalPanelPreview` 恢复对应快照，`ProTimelineEditor` 重建后关键帧行与关键帧点即时同步增删，无需额外同步状态。

---

## 四、跨端与 Web 兼容边界

- 新增 `registered_keyframe_rows.dart` 与修改的 `workbench_session.dart`、`pro_timeline_editor.dart` 全部为纯 Dart / Flutter 代码，**严禁导入 `dart:io`**，**严禁导入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`**。
- 桌面端（Linux / macOS / Windows）与 Web 端（`apps/studio_web`）共用同一套 `DesktopWorkbenchShell` → `ProTimelineEditor`，不依赖原生库、不依赖文件系统。
- 不宣称 iOS / Android / macOS / Windows 真机触控或六端全量可视化测试已验收通过。

---

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（3 个文件：1 新增 + 2 修改）
1. **新增** `packages/studio_editor_ui/lib/registered_keyframe_rows.dart`：已登记字段白名单、不可变行/点模型与零拷贝只读收集器。
2. **修改** `packages/studio_editor_ui/lib/workbench_session.dart`：新增非撤销 `keyframesExpanded`、`setKeyframesExpanded`、`toggleKeyframesExpanded`（及切工程/清空草稿重置）。
3. **修改** `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：工具栏新增 48×48dp `pro-timeline-keyframes-expand` 开关，轨道下按 `RegisteredKeyframeRow` 渲染已登记字段行、关键帧色标形状点、跳转/联动交互及无关键帧时的诚实提示。

### 定向测试（1 个文件：新增）
4. **新增** `packages/studio_editor_ui/test/workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart`（T1–T9）。

### 明确不改的文件
- `packages/studio_editor_ui/lib/closed_items_entry_shell.dart` 与 `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart`（旧诚实壳与冻结单测留待后续独立清理，不在本切片修改，避免破坏既有回归）。
- `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`（已标记 `@Deprecated`，不扩大改动面）。
- `packages/studio_document/`、`packages/studio_motion_fx/`、`packages/studio_sdk/`、`apps/`、`native/`、`schemas/project.schema.json`。
- `timeline.audio.appendAsset`、音频 I-023 / V-024 limiter、C18/C19 `sourceCaptionCropClosed=true`、Retime/转场源余量冲突、`auto-close` 移动模式。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（默认折叠与 48×48dp 入口）**：`ProTimelineEditor` 默认 `keyframesExpanded == false`，不渲染任何 `pro-keyframe-row-*`；工具栏 `pro-timeline-keyframes-expand` 存在且尺寸 `>= 48×48dp`；点击展开/折叠不入撤销栈（`canUndo` 不变）。
- **T2（无关键帧不定空行）**：展开后若工程无任何已登记字段关键帧，断言 `pro-keyframe-row-*` 数量为 0，并显示 `pro-timeline-keyframes-empty-note` 诚实提示。
- **T3（文档层 6 类已登记字段分行与确定性顺序）**：在同一视频轨与音频轨的片段上分别写入 `opacity`、`transform2d`（`scaleX`、`rotationDeg`）、`crop`（`left`）、`colorBasic`（`contrast`）、`mask`（`transform`）与 `gain`（`gainDb`）关键帧，展开后断言每项独立成行、按固定顺序排列、行高 `>= 48dp`、未写关键帧的其余已登记参数不生成空行。
- **T4（动效曲线 13 项已登记属性分行与旧单轨兼容）**：在 `professional['clips'][clipId]['curve']` 写入分桶曲线（如 `position.x`、`audio.gainDb`）及旧版顶层含 `keys` 单轨曲线，断言正确产出 `curve:*` 行，且点击行头同步 `session.professional.selectedMotionProperty`。
- **T5（未登记字段与损坏数据 Fail-Closed 过滤）**：注入未登记文档 `effect.type`（如 `unknownFx`）、未登记 `param`（如 `transform2d.skewX`）、未登记曲线属性名（如 `custom.blur`）以及损坏的 `curve` 桶与越界 `localTime`，断言时间线零异常构建、未登记字段零行渲染、`skippedUnregisteredCount > 0`、`skippedInvalidCount > 0`。
  - 另经 `restoreProjectJson` 载入结构损坏的 `professional.nleDocument`，分别覆盖：`effects` 不是列表、效果项不是 Map、`keyframes` 不是列表、关键帧不是 Map。断言时间线零异常构建，对应损坏计入 `skippedInvalidCount`，且不写回文档。
- **T6（点击关键帧点只读跳转、隐藏轨隔离与新增路径不额外深拷贝）**：点击关键帧点断言 `session.playheadUs` 跳转至该点 `timelineUs`、选中所属片段且不产生撤销记录；隐藏轨（`visible: false`）不展示其关键帧行。直接调用收集器前后 `session.debugProfessionalJsonRoundTrips` 不增加；同一工程展开与折叠各重建一次时，展开不比折叠额外增加该计数。不要求单次时间线重建的计数增量为 0。
- **T6b（移动预览跟随、左缘修剪预览不跟随）**：移动预览中，关键帧点的 `timelineUs` 使用临时起点 `dragTarget` 加局部时间。左缘修剪预览中，关键帧点仍使用已提交的 `clip.startUs` 加局部时间，不随可视左缘的 `dragTarget` 移动。
- **T7（与既有关键帧编辑的 Undo / Redo 联动）**：经适配器写入文档关键帧或曲线关键帧，展开看到对应行；执行 `session.undo()` 后该行消失，执行 `session.redo()` 后该行恢复。
- **T8（844×390 短横屏溢出回归 + Web 安全与 barrel 守卫）**：在 `844×390` 短横屏展开多条关键帧行断言零 `RenderFlex` 溢出；静态断言新增与修改的 3 个产品文件均不含 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- **T9（既有回归）**：重跑 `packages/studio_editor_ui/test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart`、`packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart`、`packages/studio_editor_ui/test/group_b_os_clipboard_workbench_20261229_test.dart`、`packages/studio_editor_ui/test/workbench/group_b_synclock_command_status_20261229_test.dart`，确认零回归。

---

## 七、明确不做与共同约束

- **不新增关键帧拖拽改值/新增/删除命令**：本切片聚焦「按已登记字段展示关键帧行 + 只读跳转/检视器属性联动」，不新造时间线内联曲线拖拽或新的 `EditOperation`（关键帧写入继续走既有检视器控件，保持单一写入源）。
- **不混入其他待处理切片**：不触碰 Retime/转场源余量冲突处理、`auto-close` 移动模式、I-007 变速嵌套、未开平台端口 I-016–I-020、`timeline.audio.appendAsset` 或 C18/C19 `sourceCaptionCropClosed=true`。
- **不恢复已暂停测试**：组 A 全量测试与组 B 六端全量可视化交互测试继续暂停。
- **不自动编码、不合入 `main`**：本 R2 规划须经 **字幕导出、音频、跨端、美术设计 4/4 审核同意** 后，方可进入编码与测试阶段。
