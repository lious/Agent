# 缩放交叉转场（Zoom / Cross-Zoom）进入节目合成器 · 预览↔导出一致性规划（G11，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：本规划工作区 `/workspace/studio-pec-g11-plan-20261218` 从 `76a09a12` 切出。`76a09a12` 已含 G1–G9（含 G9 `irisWipe`）。**G10 `clockWipe`** 代码在 `3268a12b`（`/workspace/studio-pec-g10-20261218`）；盘点时本地 `feat/studio-foundation-20261125` 已于 2026-12-18 11:50（Asia/Shanghai）合入为 `6fab3e59`，而 `origin/feat/studio-foundation-20261125` 仍为 `76a09a12`。**G11 编码必须在含 G10 的基线上进行**（G10 已推送到远端之后），因为 G11 的互斥登记要改到 G10 新增的 `clock_wipe_transition.dart`。
> 工作区：`/workspace/studio-pec-g11-plan-20261218`，分支 `jiujiu/pec-g11-plan-20261218`，`remote.origin.pushurl = DISABLED`。不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或任何其他工作区。
> **全局红线**：不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（**本刀零 UI**）、`native/studio_media/src/pulse_playback.inc`、字幕导出/样式；`packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`；不接付费 API；不下载大模型权重。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过及后续 Linux 实测全绿也不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 范围、目标与非目标

### 1.1 目标

把剪映「缩放」类转场 / Adobe Premiere Pro「Cross Zoom」对应的**缩放交叉转场**（`studio.fx/zoomTransition@1.0.0`）接入**同一个节目合成器**：监视器预览与 `encodeS1ProgramFrameSequence` 导出读取同一份工程状态、经过同一 native 节点 `render_zoom_frame`，在同一交付帧上逐像素一致。

### 1.2 范围（本刀只做这些）

- 纯 Dart 数据契约与参考数学：新增 `packages/studio_document/lib/zoom_transition.dart`。
- 编辑代数 `SetZoomTransition` / `RemoveZoomTransition`；本地准入、S2 表面、`DefinitionFingerprinter`、`requiredFeatures` 校验、多轨单轨切片副本。
- 与既有 8 类转场（`dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe`）及 `speedCurve` 的双向互斥。
- `TimelineVideoGraph` 采样与配方、`studio_media_io.dart` / `studio_sdk.dart` 配方传递、native `render_zoom_frame` 与能力键 `zoomTransitionCpuV1`。
- Linux 本地 TDD 测试（数学、准入/编辑、合成器预览↔导出一致性、负例/防冒充）。

### 1.3 非目标

- **不做运动模糊 / 径向模糊**：Premiere「Cross Zoom」带径向模糊观感；本刀是**清晰双线性缩放 + 线性光交叉溶解**，不含任何模糊。文档、测试名、UI 后续命名都不得把本刀写成「带模糊的 Cross Zoom」。
- 不做可调最大倍率、不做自定义缩放中心、不做旋转缩放。
- 零 UI：不改 `packages/studio_editor_ui/`，检查器控件由美术设计后续批次接入。
- 不改片段自身 `transform2d` 语义、不改 schema、不做音频交叉淡化。
- 片段音频淡化单独保存（`clip-fade-separate-storage-draft-20261211.md`）、非黑 `backgroundRGBA`、多轨 `blendMode`、YUV420 剩余差值（码率档相关）均不在本刀。

### 1.4 验证边界

编码与测试只在云端 Linux 执行并报告（`dart analyze` + `flutter test --no-pub` + 重编 Linux `libstudio_media.so`）。**不宣称** Windows / macOS / iOS / Android / Web 通过。

---

## 2. 只读代码盘点与缺口审计

### 2.1 已实现、不再列为待做

| 项 | 证据 |
| --- | --- |
| `dissolve` + `lumaWipe` + `push`（G5）+ `slide`（G6）+ `wipe`（G7）+ `dipToColor`（G8）+ `irisWipe`（G9） | `76a09a12`：`packages/studio_document/lib/{luma_wipe,push_transition,slide_transition,wipe_transition,dip_to_color_transition,iris_wipe_transition}.dart`；native `render_dissolve_frame` / `render_luma_wipe_frame` / `render_push_frame` / `render_slide_frame` / `render_wipe_frame` / `render_dip_to_color_frame` / `render_iris_wipe_frame` |
| `clockWipe`（G10） | `3268a12b`：`clock_wipe_transition.dart`、`render_clock_wipe_frame`、能力键 `clockWipeTransitionCpuV1` |
| `crop` / `colorBasic` / `opacity` / `transform2d` / 文件 LUT | `s2AdmittedEffectTypes = {'crop','colorBasic','opacity','transform2d','lut','lut3d','fileLut'}` |
| 多轨 source-over、G3 变速曲线、S3 节目声音、S4 字幕（有字体） | 已合入 |

### 2.2 候选核对（确认「尚未实现」）

| 候选 | 代码核对结果 | 判断 |
| --- | --- | --- |
| **缩放交叉转场 Zoom / Cross-Zoom** | 在 `76a09a12` 与 `3268a12b` 上检索 `zoomTransition` / `zoom_transition` / `crossZoom`：`packages/`、`native/` **0 命中**。`zoom` 仅出现在 `selection_drag_display.dart`（捏合缩放不是编辑）和字幕动效预设 `zoomIn`（`caption_motion`，属字幕线） | **未实现**；转场家族中唯一缺的「基于缩放 + 混合」类型（现有 8 类全是溶解、纯色、平移或几何遮罩） |
| 片段音频淡化单独保存 | 代码中无片段淡化存储；四家 2026-12-11 审查结论为「存放位置四家都不选，暂不实现」，分割/锁定/跟随规则未一致；且与音频助手节目声音范围相邻 | 不选：规则未定、易与音频线重叠 |
| 片段模糊 / 像素化效果 | `s2AdmittedEffectTypes` 不含 blur；native `studio_media.cpp` 无 blur 节点 | 未实现，但属片段效果新家族，需另定效果参数与时间语义，边界不如转场先例清晰 |
| 非黑 `backgroundRGBA` | `studio_sdk.dart` 非 `[0,0,0,1]` 抛 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`；`timeline_graph.dart` 抛 `TIMELINE_BACKGROUND_UNSUPPORTED` | 未实现，但横跨预乘黑底、补边、多轨，耦合面广 |
| 多轨 `blendMode` | `design.md` §4.7 时间线视频轨无 `blendMode` 字段 | 需先定数据契约 |
| YUV420 剩余差值 | `yuv420-remaining-diff-source-20261211.md` 定性为 libx264 默认 CRF 23 有损，且与码率档相关；是编码损耗而非效果语义缺口 | 不作为 G11 功能刀 |

**选定 G11 = 缩放交叉转场（`studio.fx/zoomTransition@1.0.0`）**：明确未实现；剪映/Premiere 都有对应转场，产品价值高；完全复用 G5–G10 的 sequence 效果插件先例，零 schema、零 UI；与四位队友在途工作零重叠。

### 2.3 方案比较

| 方案 | 结论 |
| --- | --- |
| 扩展 `Transition.kind` = `zoom` | **否**：schema `Transition.kind` 枚举仅 `dissolve` / `audioEqualPower`，改 schema 触发 `user_version=9` 风险 |
| **sequence 效果插件 `studio.fx/zoomTransition@1.0.0`** | **采用**：G5–G10 先例 |
| FFmpeg `xfade=zoomin` 导出 | **否**：违反 `design.md` §4.5，监视器无法共用同一合成器 |
| 用 `transform2d` 关键帧 + `dissolve` 拼出 | **否**：`dissolve` 与其他转场互斥，且会改写用户片段变换关键帧 |

---

## 3. 数据契约、编辑代数、准入与互斥

### 3.1 常量与封闭参数（拟新增 `packages/studio_document/lib/zoom_transition.dart`，纯 Dart，零 `dart:io` / `dart:ffi`）

| 符号 | 值 |
| --- | --- |
| `zoomTransitionEffectType` | `'studio.fx/zoomTransition'` |
| `zoomTransitionPluginVersion` | `'1.0.0'` |
| `zoomTransitionRequiredFeature` | `'studio.craft.zoom-transition.v1'` |
| `zoomTransitionModes` | `{'zoomIn', 'zoomOut'}` |
| `zoomTransitionDefaultMode` | `'zoomIn'` |
| `zoomTransitionMaxScale` | `2.0`（固定常量，不作为参数存储） |

参数为**恰好 8 键**的封闭集合：`sequenceId`、`trackId`、`leftClipId`、`rightClipId`、`cut`、`before`、`after`、`mode`。多键、缺键、空 id、`mode` 非字符串或不在集合内 → `UNSUPPORTED_EDIT_TECHNIQUE`。效果体要求：`pluginVersion == '1.0.0'`、`owner.kind == 'sequence'` 且 `owner.id == sequences[0].id`、`extensions` 为空、`keyframes` 为空（与 `isAdmittedSequenceClockWipeTransition` 同构）。

进度沿用 `lumaWipeProgress`：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`，有理数精确计算。

### 3.2 缩放交叉几何与混合语义（Dart 参考与 C++ 共用同一定义）

画布中心 `cx = W * 0.5`，`cy = H * 0.5`，`Z = 2.0`。

| `mode` | 出镜 A 的缩放 `sA(p)` | 入镜 B 的缩放 `sB(p)` |
| --- | --- | --- |
| `zoomIn` | `1 + (Z - 1) * p`（A 由 1 放大到 2） | `Z - (Z - 1) * p`（B 由 2 缩小回 1） |
| `zoomOut` | `1 - (1 - 1/Z) * p`（A 由 1 缩小到 0.5） | `1/Z + (1 - 1/Z) * p`（B 由 0.5 放大回 1） |

- 输出像素 `(x, y)` 在缩放后的某一侧缓冲区中的取样坐标（像素中心约定与 `render_opacity_frame` 一致）：`u = ((x + 0.5) - cx) / s + cx - 0.5`，`v = ((y + 0.5) - cy) / s + cy - 0.5`。
- 双线性取样**线性光**三分量；四个邻点中落在缓冲区外的邻点按黑色 0 计入（与 `render_opacity_frame` 变换路径「out-of-source neighbours have transparent coverage 0」后合成到黑底一致）。`zoomOut` 时 `s < 1`，画面四周出现黑边，这是定义的一部分。
- 混合：`out = (1 - p) * A_zoomed + p * B_zoomed`，在线性光中进行，随后按既有 BT.709 编码曲线（`linear < 0.018 ? 4.5 * linear : 1.099 * pow(linear, 0.45) - 0.099`）量化为 RGBA8，再经既有 RGBA→YUV420P BT.709 limited 转换。
- 端点：`p <= 0` 直接 `render_opacity_frame(dst, a, ..., ta)`；`p >= 1` 直接 `render_opacity_frame(dst, b, ..., tb)`，保证与无转场帧零漂移。
- 顺序：先用 `render_opacity_frame(..., linear_capture)` 得到已施加片段自身 `opacity` / `transform2d` 的 A、B 画布线性缓冲，再对画布缓冲做中心缩放取样，因此片段自身变换与转场缩放解耦、次序固定。

### 3.3 编辑代数（`packages/studio_document/lib/edit_algebra.dart`）

- `SetZoomTransition(leftClipId, rightClipId, before, after, {mode = zoomTransitionDefaultMode})`，`toJson` `kind = 'setZoomTransition'`。
- `RemoveZoomTransition(effectId)`，`toJson` `kind = 'removeZoomTransition'`。
- `_zoomTransitionEdit` 完全沿用 `_clockWipeTransitionEdit`：按 `leftClipId` 找轨道，`_requireLumaTargetsUnlocked` 锁定轨拒绝 `FIELD_LOCKED`；`cut` 由左片段 `timelineRange` 末端推出；同一片段对已有 zoom 且参数相同为 no-op；维护 `requiredFeatures` 中的 `studio.craft.zoom-transition.v1`；最后 `requireLocalEditingWritable`。
- 在编辑分派与 switch（G10 的 `case SetClockWipeTransition()` 附近）登记两个新操作；在变速/重定时对带转场片段的拒绝列表（G10 在 `edit_algebra.dart` 约 1251 行的类型列表）中加入 `zoomTransitionEffectType`。
- 撤销/重做沿用仓库快照 `before_ref` / `after_ref`（`edit_algebra.dart` 注释），不新增逆操作代数。

### 3.4 准入、S2 表面、指纹、资源闭包与多轨副本

| 位置 | 改动 |
| --- | --- |
| `local_admission.dart` | 「未消费效果」白名单加入 `!isAdmittedSequenceZoomTransition(d, e)`；调用 `requireZoomTransitionProfile(d)` |
| `luma_wipe.dart` `requireAdmittedRequiredFeatures` | admitted 集合加入 `studio.craft.zoom-transition.v1`，并校验该 feature 与 zoom 效果存在性一致 |
| `s2_program_effects.dart` | `admitS2ProgramEffects` 新增可选参数 `hasZoomTransition = false`；`admitS2ProgramEffectsFromProjectJson` 识别 `studio.fx/zoomTransition` / `zoomTransition` / `zoom_transition`，不计入未知效果 |
| `definition_fingerprint.dart` | 有 zoom 时调用 `requireZoomTransitionProfile`；sequence 拥有的 zoom 效果视为已准入；`known` 类型集合加入 `zoomTransitionEffectType` |
| `s5_video_track_stack.dart` | 单轨切片副本保留归属当前 `trackId` 的 zoom 效果；该轨移除后清理 `studio.craft.zoom-transition.v1` |
| `studio_document.dart` | 导出 `zoom_transition.dart` |
| `timeline_graph.dart` | `TimelineVideoPoint` 新增 `ZoomTransitionSample? zoom`；采样窗口与 `compileDissolves` 配方输出 `recipe['zoom'] = {'mode': ..., 'progress': [...]}`，且**绝不**与 `mixFramesQ16` 或其他转场键同时输出 |

### 3.5 双向互斥（预览与导出 `BOTH_REFUSE`，统一 `UNSUPPORTED_EDIT_TECHNIQUE`）

- `requireZoomTransitionProfile`：同一 `(leftClipId, rightClipId)` 上存在 `transitions[]` 中的 dissolve 或任一其他 7 类 sequence 转场效果 → 拒绝；同一轨道时间窗 `[cut - before, cut + after)` 与任一其他转场窗口重叠 → 拒绝；左右片段非 linear、rate ≠ 1、非 asset 源、带 `speedCurve` → 拒绝；handle 不足 → `HANDLE_UNAVAILABLE`；片段不相邻 → 拒绝。
- 反向登记：在 `push_transition.dart`、`slide_transition.dart`、`wipe_transition.dart`、`dip_to_color_transition.dart`、`iris_wipe_transition.dart`、`clock_wipe_transition.dart`、`speed_curve.dart` 的「其他转场类型」排除列表中各加入 `studio.fx/zoomTransition`，使从任一侧设置都能拒绝重叠。
- `transitions[].kind = 'zoom'` 仍由 schema / S2 拒绝（`S2_TRANSITION_KIND_UNSUPPORTED`），zoom 只能以 sequence 效果存在。

---

## 4. 原生合成器与 SDK 契约

### 4.1 配方与能力键

- 预览配方键 `zoom: {'mode': 'zoomIn'|'zoomOut', 'p': Q}`；导出段配方键 `zoom: {'mode': ..., 'progress': [Q, ...]}`，长度等于段帧数。
- `packages/studio_media/lib/studio_media_io.dart`：`previewAsync` 新增可选 `zoom` 参数；转场计数（「至多一个转场」）加入 `zoom`；能力检查 `capabilities['zoomTransitionCpuV1'] != true` 时拒绝。
- `packages/studio_sdk/lib/studio_sdk.dart`：`previewAssetSource` 参数与计数、配方组装、监视器采样传递、`encodeS1ProgramFrameSequence` 中转场节点资格化（`qualifiedNodes.add('zoomTransition:${e['id']}')`）、`setZoomTransition` / `removeZoomTransition` 包装（能力缺失时诚实拒绝），逐处对照 G10 `clockWipe` 在 `studio_sdk.dart` 的 29 处引用镜像添加。
- native 能力表新增 `{"zoomTransitionCpuV1", true}`。

### 4.2 `render_zoom_frame`（`native/studio_media/src/studio_media.cpp`）

```
struct ZoomTransition { double p = 0.0; std::string mode = "zoomIn"; };
ZoomTransition parse_zoom_transition(const J &v, const J *progress = nullptr);
void render_zoom_frame(AVFrame *dst, AVFrame *a, AVFrame *b, int opacity_a, int opacity_b,
                       const Transform2d &ta, const Transform2d &tb, const ZoomTransition &zoom,
                       SwsContext *&scaler, const std::function<void()> &check);
```

1. `!a || !b || a->width != b->width || a->height != b->height` → `DISSOLVE_SOURCE_MISMATCH`。
2. `parse_zoom_transition`：非对象、缺 `mode`、`mode` 非 `'zoomIn'`/`'zoomOut'`、进度缺失或越界 → `UNSUPPORTED_EDIT_TECHNIQUE`；进度沿用 `parse_progress`。
3. `p <= 0` / `p >= 1` 端点短路（见 §3.2）。
4. `render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left)` 与 B 同理，得到线性光缓冲。
5. 按 §3.2 计算 `sA`、`sB`，对每个输出像素双线性取样并线性混合，每 32 行调用一次 `check()` 响应取消。
6. 编码 RGBA8 后走与 `render_clock_wipe_frame` 相同的 RGBA→YUV420P BT.709 limited 输出。
7. 接入点：导出 `Output::render` 分派（G10 `if(secondary && clock)` 之前或之后新增 `zoom` 分支）、预览配方解析（`previewBase.erase("zoom")`、`zoom` 与其他转场键共存 → `UNSUPPORTED_EDIT_TECHNIQUE`、无 `secondary` 却带 `zoom` → `DISSOLVE_RECIPE_FIELDS`）、导出段解析（同样的键白名单 `base.erase("zoom")` 与共存拒绝）、逐帧指针选择（`segments[si].contains("zoom")`）。

### 4.3 管线次序与音频不变性

- 次序：`zoom` 转场合成 → 尺寸 remap → File LUT → S4 字幕 → 最终 YUV420。无字体且有字幕仍诚实拒 `S1_CAPTIONS_UNSUPPORTED`。
- `zoomTransition` 只作用于视频轨两片段切点，不改节目音频求值、`pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、Limiter；有/无 zoom 时节目音频 PCM 逐样本一致。

---

## 5. 拟改动文件与不触碰边界（编码阶段，四家齐票且 G10 已在基线后实施）

### 5.1 拟新增 / 修改

| 文件 | 变更 |
| --- | --- |
| `packages/studio_document/lib/zoom_transition.dart`（新增） | 常量、8 键校验、进度、缩放/取样参考函数、`requireZoomTransitionProfile` |
| `packages/studio_document/lib/studio_document.dart` | 导出新文件 |
| `packages/studio_document/lib/edit_algebra.dart` | `SetZoomTransition` / `RemoveZoomTransition` 与分派 |
| `packages/studio_document/lib/local_admission.dart` | 准入白名单与 profile 调用 |
| `packages/studio_document/lib/luma_wipe.dart` | `requiredFeatures` 准入集合 |
| `packages/studio_document/lib/s2_program_effects.dart` | `hasZoomTransition` 与 id 识别 |
| `packages/studio_document/lib/definition_fingerprint.dart` | 指纹挂钩 |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 单轨副本保留与 feature 清理 |
| `packages/studio_document/lib/{push,slide,wipe,dip_to_color,iris_wipe,clock_wipe}_transition.dart`、`speed_curve.dart` | 反向互斥登记 |
| `packages/studio_document/lib/timeline_graph.dart` | 采样与配方 |
| `packages/studio_media/lib/studio_media_io.dart`、`packages/studio_sdk/lib/studio_sdk.dart` | 配方传递、能力检查、SDK 包装 |
| `native/studio_media/src/studio_media.cpp` | `render_zoom_frame`、解析、分派、能力键 |
| 测试（新增） | `packages/studio_document/test/preview_export_consistency/zoom_transition_math_20261218_test.dart`、`.../zoom_transition_admit_edit_20261218_test.dart`、`packages/studio_sdk/test/preview_export_consistency/zoom_transition_compositor_20261218_test.dart` |

### 5.2 明确不触碰

`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试断言、`packages/studio_editor_ui/`、`native/studio_media/src/pulse_playback.inc`、字幕导出/样式/ASS 侧车、`studio_hw_codec_ports` / `studio_peer_*` / XD10。

### 5.3 护栏清单

| 护栏 | 本规划 |
| --- | --- |
| 不升 schema v10、不改 `user_version` | 满足（sequence 效果插件，`effects[]` 已允许插件类型） |
| 纯 Dart 包零新增 `dart:io` / `dart:ffi` | 满足（`zoom_transition.dart` 仅依赖 contracts 与同包文件） |
| 零 UI | 满足 |
| 不与字幕导出、音频、跨端、美术设计在途工作重叠 | 满足：不改字幕/音频/跨端文件，不改 UI |
| 不把 G10 当作已在 `76a09a12` | 满足：明确 G11 编码基线须含 G10 |

---

## 6. TDD 测试矩阵（先红后绿，仅 Linux）

### 6.1 数学（`zoom_transition_math_20261218_test.dart`）

1. 进度端点、四分位、中点与越界夹紧精确；NTSC `30000/1001` 保持有理数精确。
2. `zoomIn` / `zoomOut` 的 `sA(p)`、`sB(p)` 在 `p = 0, 0.25, 0.5, 0.75, 1` 的精确值（`zoomIn`: `sA(0.5)=1.5`, `sB(0.5)=1.5`；`zoomOut`: `sA(0.5)=0.75`, `sB(0.5)=0.75`）。
3. 取样坐标：画布中心像素不动；`zoomIn` 中点边缘像素取自更靠内的源位置；`zoomOut` 中点边缘像素落到缓冲外 → 黑色。
4. 端点 `p<=0` / `p>=1` 分别等于 A / B 原帧。
5. 非法 `mode`、多余键、缺键、空 id → `UNSUPPORTED_EDIT_TECHNIQUE`。
6. `ZoomTransitionSample.toRecipe` 输出 `p` 与 `mode`。

### 6.2 准入与编辑（`zoom_transition_admit_edit_20261218_test.dart`）

1. `SetZoomTransition` 写入效果与 `requiredFeature`；相同参数 no-op；`RemoveZoomTransition` 清除并移除 feature。
2. 非法 `mode` / 多余参数键拒绝。
3. 锁定轨 `Set` / `Remove` 拒绝 `FIELD_LOCKED`。
4. 与 dissolve / lumaWipe / push / slide / wipe / dipToColor / irisWipe / clockWipe / speedCurve 的双向互斥拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`。
5. 同轨窗口重叠（含跨类型）拒绝。
6. `CLIP_NOT_FOUND`、`REF_NOT_FOUND`、`HANDLE_UNAVAILABLE`、不相邻、非帧对齐。
7. `transitions[].kind = 'zoom'` 仍拒绝 `S2_TRANSITION_KIND_UNSUPPORTED`。
8. S2 表面、`DefinitionFingerprinter`、`projectJsonWithSingleVideoTrack`、`TimelineVideoGraph` 配方只输出 `zoom` 键。

### 6.3 合成器预览↔导出一致性与防冒充（`zoom_transition_compositor_20261218_test.dart`）

1. `zoomIn` 与 `zoomOut`：监视器帧 vs `encodeS1` 解码帧同一交付帧 0 差（或既有编码容差口径，须与 G10 测试同口径并如实记录）；`p = 0.25/0.50/0.75`；端点与相邻无转场帧零漂移。
2. **防冒充 dissolve**：同一素材、`p = 0.5` 时 zoom 帧与 dissolve 帧必须不同（缩放改变边缘内容）。
3. **防冒充 irisWipe / clockWipe / wipe**：zoom 帧是全画面混合，不存在硬边遮罩分界；用左右半区都同时含 A、B 贡献的断言区分。
4. **防冒充 dipToColor**：`p = 0.5` 时 zoom 帧不等于任何纯色。
5. `zoomOut` 中点四角为黑（缩小留边），`zoomIn` 中点四角非黑边。
6. 多轨 source-over 叠轨中单轨 zoom：监视器 vs 导出 0 差。
7. zoom + File LUT + S4 字幕：次序 LUT 在字幕前；无字体 `S1_CAPTIONS_UNSUPPORTED`。
8. 节目音频 PCM 有/无 zoom 逐样本一致。
9. native 负例：非法 `mode`、`zoom` 与 `mixQ16`/其他转场键共存、无 `secondary` 带 `zoom`、能力缺失。
10. G7–G10 回归测试全部保持通过。

### 6.4 诚实声明

仅 Linux 本地验证；不宣称六端真机通过；不宣称预览与导出整体一致；不修改 `remainingAcceptance`。

---

## 7. 风险与回滚

- 风险 1：互斥漏登记 → 双向登记 + 单测矩阵 + native 共存拒绝三重兜底。
- 风险 2：Dart 参考与 C++ 双线性取样的边界/浮点差异 → 统一像素中心约定与「缓冲外邻点为黑」，用奇数/偶数画布与边缘像素单测锁定；最终一致性以同一 native 节点输出为准。
- 风险 3：G10 尚未推送到远端时开工 → 编码前确认基线含 `clock_wipe_transition.dart`。
- 回滚：单一独立插件 `studio.fx/zoomTransition@1.0.0`，零 schema / 零迁移 / 零 UI，可整提交 `git revert`。

---

## 8. 提请四家互审关注点

1. **@字幕导出**：是否确认零触碰字幕导出/样式/ASS 侧车，保持 `zoom → File LUT → S4 字幕` 次序与无字体 `S1_CAPTIONS_UNSUPPORTED`？
2. **@音频**：是否确认零触碰 `pulse_playback.inc`、节目声音、`SetAudioTrackState`、`syncLock`、Limiter 与片段音频淡化，并含 PCM 不变回归？
3. **@美术设计**：是否确认零 UI 改动，且 `mode ∈ {'zoomIn','zoomOut'}`、固定 `Z = 2.0`、不含运动模糊的定义可以接受并便于后续检查器接入？
4. **@跨端**：是否确认纯 Dart 包零新增 `dart:io` / `dart:ffi`，仅声明 Linux 本地实测，与 XD10 零冲突？

---

## 9. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否把已实现的 G1–G10 / File LUT / 多轨 / S3 / S4 重列为缺口？ | 否（§2.1） |
| 选定项是否确认未实现？ | 是：`76a09a12` 与 `3268a12b` 检索 `zoomTransition` / `zoom_transition` / `crossZoom` 均 0 命中 |
| 是否重开未定规则的片段音频淡化或改 schema / `user_version`？ | 否 |
| 接口名、拒绝码、能力键是否对照实码？ | 是（以 G10 `clockWipe` 在 `3268a12b` 的接线为镜像；zoom 相关新名字为本规划定义） |
| 是否诚实保持「仅 Linux、未宣称整体一致」？ | 是 |

---

## 10. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `zoom-transition-compositor-plan-20261218.md` | 全文新增 | 无 | 基于 `76a09a12` + G10 `3268a12b` 只读盘点，选定 G11 缩放交叉转场（`studio.fx/zoomTransition@1.0.0`，`mode ∈ {'zoomIn','zoomOut'}`，固定 `Z = 2.0`，清晰双线性缩放 + 线性光交叉溶解，不含运动模糊）进入同一节目合成器；写明数据契约、编辑代数、准入、双向互斥、native 配方与算法、护栏、TDD 矩阵；纯文档、零产品代码、未推送 | 持续推进时间线预览↔导出一致性；四步流程 Stage 1，送四家互审 |
