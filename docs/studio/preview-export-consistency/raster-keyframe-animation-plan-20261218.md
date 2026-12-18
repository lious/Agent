# crop / colorBasic 关键帧动画预览↔导出一致性规划（PEC G13，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：`origin/feat/studio-foundation-20261125` = `508246e7`（已含 G1–G11，含 G11 `zoomTransition`）。**PEC G12 代码 `70b66b03` 尚未合入该基线**，仍在四家审查中（字幕导出、跨端、美术设计已通过，待音频）。本文对 G12 的引用均注明来自 `70b66b03`。
> 工作区：`/workspace/studio-pec-g13-plan-20261218`，分支 `jiujiu/pec-g13-plan-20261218`，`remote.origin.pushurl = DISABLED`。不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他工作区。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过以及后续 Linux 实测全绿，都不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，不作为本批阻塞项。

---

## 1. 背景、既有实现核对与目标

### 1.1 已实现、不再列为缺口（对照 `508246e7` 与 `70b66b03` 代码）

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G1 / G4 | H.264 码率档位（CRF）与 ProRes 记录策略 | `video-bitrate-tier-and-prores-policy-plan-20261217.md`，合入 `29338f4d` |
| — | 节目帧像素格式、YUV420 输入色彩标记、ProRes / WebM YUV420 输入 | `program-frame-pixel-format-*`、`yuv420-*`、`prores-yuv420-input-pixfmt-20261211.md` |
| — | 尺寸 remap 放大 / 黑边一致 | `size-remap-enlarge-letterbox-consistency-plan-20261217.md` |
| — | File LUT 产品写入，LUT 在字幕之前 | `file-lut-product-write-plan-20261217.md` |
| G3 | 速度曲线（`studio.fx/speedCurve`）预览 / 导出一致 | `b8d7c337` |
| G2、G6–G11 | push、slide、wipe、dip-to-color、iris-wipe、clock-wipe、zoom 转场，加既有 dissolve / lumaWipe | `29338f4d`、`556ee4b9`、`765cb080`、`95076093`、`b4c626ed`、`3268a12b`、`b9fc7dd5` |
| — | transform2d 关键帧（hold / linear）、opacity 关键帧 | `effect_registry.dart` `clipTransform2d` / `transformScheduleRange` / `clipOpacityQ16`；native `transform_frames`（`studio_media.cpp:422`） |
| G12 | 多视频轨线性光 source-over、transform / crop 覆盖率 alpha（PiP 露出下层）、非最底轨转场两侧同拒 | `70b66b03`（**审查中，未合入**） |

### 1.2 候选缺口核对（逐项对照代码）

| 候选 | 代码现状 | 结论 |
| --- | --- | --- |
| 片段倒放 / 定格（reverse / freeze） | schema v9 `TimeMap` 只有 `linear` 与 `piecewise` 两种 `kind`；`RetimeMap.piecewise` 要求 `v` 严格递增（否则 `RETIME_NON_MONOTONE`），线性 `rate <= 0` 拒绝 `TIME_MAP_MISMATCH`；`local_admission.dart:257–265` 对其他 kind 拒绝 `FEATURE_NOT_IMPLEMENTED`。要保存倒放 / 定格必须改 schema 或占用 `extensions`，前者被红线禁止 | **不做**：受 schema v9 限制 |
| 视频轨混合模式（multiply / screen / overlay） | `Track` 没有 `blendMode`；`blendMode` 只在图像文档 `Layer`（`normal` / `multiply` / `screen`）。可以用命名空间效果（如 `owner.kind='track'` 的 `studio.fx/blendMode`）保存而不改 schema，但 `local_admission.dart:50–70` 把未被片段消费的效果判为 `UNSUPPORTED_EDIT_TECHNIQUE`，而且 G12 的 native 叠加入口还没合入 | **延后**：依赖 G12 合入，且涉及新的效果准入约定，需单独评审 |
| 多轨上层转场参与叠加 | G12 以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 两侧同拒（`70b66b03` 的 `s5_multitrack_admission.dart`） | **延后**：必须等 G12 合入后再做 |
| transform2d 关键帧 | 已实现（见 1.1） | 不是缺口 |
| **crop / colorBasic 关键帧** | `effect_registry.dart:220–223`：crop 或 colorBasic 只要带任何关键帧，就抛 `RASTER_ANIMATION_NOT_IMPLEMENTED`。`admittedClipEffects` 被 `clipOpacityQ16` 调用（`local_admission.dart:270`），所以这类工程在预览与导出两侧都被拒绝。schema `Effect.keyframes` 本身允许这些关键帧 | **选为 G13**：schema 已支持、两侧一致地缺失，且不依赖 G12 |

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 静帧素材（PNG / WebP）自身的 alpha 通道：`ensure_yuv420p_bt709_limited` 解码时丢弃 alpha（G12 规划 §2.3 第 6 条）。
- 非黑 `backgroundRGBA`：`timeline_graph.dart:68–74` 拒绝 `TIMELINE_BACKGROUND_UNSUPPORTED`，`studio_sdk.dart:3414` 拒绝 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。
- `mask` 效果：仍是 `UNSUPPORTED_EDIT_TECHNIQUE`。
- 字幕动效进入监视器与导出、burnIn 开关：归字幕导出助手。
- 倒放 / 定格、混合模式、上层轨转场：见 1.2。
- `inventory.md` §3 是早期盘点，其中「多轨叠加」「speed curve」等条目已被后续实现取代，不能再当作待做缺口。

### 1.4 目标

让带 crop 或 colorBasic **关键帧**（hold / linear）的视频或静帧片段，在节目监视器预览与 `encodeS1` 导出的同一交付帧上得到相同像素；采样规则与已实现的 transform2d / opacity 关键帧完全一致。剪映与 Adobe 都支持裁剪和基础调色的关键帧动画，这是对齐目标中的基础能力。

### 1.5 Slice 1 范围

- crop（`left` / `top` / `right` / `bottom`）与 colorBasic（`exposureStops` / `contrast` / `saturation`）的 hold / linear 关键帧，按交付帧逐帧采样。
- 单视频轨，以及转场两侧片段（secondary 自带 `rasterEffects`）；多轨叠加在 G12 合入后自然复用同一采样（层采样走同一 `_previewTimelineDocument`）。
- 零 schema 改动，零 UI，**预计零 native C++ 改动**（理由见 §2.3）。

### 1.6 非目标

- 不做 easing（schema `easing` 恒为 `null`）、不做 bezier 曲线。
- 不新增 crop / colorBasic 关键帧编辑命令，不改 UI；本刀只让**已保存在工程里的**关键帧被正确渲染。
- 不改静态 crop / colorBasic 的任何像素，不改尺寸 remap 取样。
- 不改视频 / 字幕轨 mute/solo 的 `FEATURE_NOT_IMPLEMENTED` 语义，不打开 `ExplicitSourceCaptionCrop`。

---

## 2. 数据 / 契约边界与改动点

### 2.1 数据边界

- 沿用 schema v9 的 `Effect.keyframes[]`：`{id, param, localTime, value, interpolation ∈ {hold, linear}, easing: null}`。`project_semantics.dart:465–475` 已保证 `param` 属于 `parameters`、同一 `param` 同一时刻不重复、时间在片段时长内。
- 不新增字段，不改 `schemas/project.schema.json`，不改 SQLite `user_version=9`。
- 关键帧时间是片段本地时间（与 opacity / transform2d 相同），与源 slip 无关。

### 2.2 纯 Dart 采样契约（`packages/studio_document/`，零 `dart:io` / `dart:ffi` / `package:flutter/`）

1. `admittedClipEffects`：crop / colorBasic 带关键帧时不再抛 `RASTER_ANIMATION_NOT_IMPLEMENTED`，改为调用新的 `validatedRasterPoints(effect, clip)`：
   - `param` 必须属于该效果的参数集合，否则 `RASTER_PARAMETERS_UNSUPPORTED`；
   - `easing != null` 或 `interpolation` 不是 hold / linear → `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `value` 非有限数 → `RASTER_PARAMETERS_UNSUPPORTED`；把该值代入静态参数后按 `validateStaticRaster` 校验范围（`CROP_RANGE` / `COLOR_BASIC_RANGE`）；
   - 时间超出 `[0, duration]` → `KEYFRAME_OUT_OF_RANGE`；同一 `param` 同一时刻重复 → `DUPLICATE_KEYFRAME`；
   - 单个效果关键帧数 > 256 → `RASTER_KEYFRAME_LIMIT`（新码，与 `TRANSFORM_KEYFRAME_LIMIT` 对称）；
   - 关键帧时间不在交付帧网格上 → `KEYFRAME_NOT_ON_FRAME`（与 transform2d 相同）。
2. `rasterValueAt(effect, param, localTime, {points})`：逐参数独立求值，语义与 `transformValueAt` 完全相同——首个关键帧之前保持首值，末个之后保持末值；没有该参数关键帧时取静态参数；出边插值在半开区间 `[a, b)` 上线性，恰好等于 `b` 时取 `b` 的值；`hold` 保持左值。先用有理数求 alpha，只做一次 Float64 转换。
3. `clipRasterEffects(project, clip, [Q? localTime])`：新增可选 `localTime`。有效果启用且带关键帧时，按 `localTime ?? 0` 逐参数采样，再丢掉与恒等值相同的项；全部恒等时返回 `null`。采样结果若出现 `left >= right` 或 `top >= bottom`（两个参数各自的曲线可能交叉），该帧拒绝 `CROP_RANGE`，预览与导出同拒，不夹取、不交换。
4. 禁用的 crop / colorBasic（`enabled == false`）保持现状：不参与渲染。

### 2.3 native C++ / FFI 与能力键

- 预览、Foundation 预览与产品导出（`exportUsesNativeRender = false`，统一走 encodeS1 + `S1NativeCpuFrameSource`）都是**逐交付帧**调用 `preview()`，recipe 里的 `rasterEffects` 是该帧的静态值。因此 Dart 逐帧采样后，native 收到的仍是普通静态 `rasterEffects`，由既有 `transform2d(recipe)` 解析（`studio_media.cpp:441–447`）并渲染，像素数学不变。
- **不新增 native 入口，不新增能力键**；继续使用 `staticRasterV1`，缺失时仍为 `RASTER_ADAPTER_UNAVAILABLE`。
- 例外：原生分段编码 `encoderSegment` / `compileDissolves`（`timeline_graph.dart:200`）把整段的静态 `rasterEffects` 写进 segment。产品导出不走这条路，但如果将来有调用方使用，动画会被定格。规定：该路径遇到带动画的 crop / colorBasic 时拒绝 `RASTER_ANIMATION_NOT_IMPLEMENTED`，不得静默定格。

### 2.4 SDK 预览与导出同路径接线

- `timeline_graph.dart` `_clipPoint`（约 250 行）与 `sample` 中的片段采样（约 896 行）：`clipRasterEffects(_document, c)` 改为 `clipRasterEffects(_document, c, time - start)`。转场的 secondary 是 `_clipPoint(right, time)` 的结果，自带已采样的 `rasterEffects`，无需额外处理。
- `encoderSegment`（约 200 行）：检测动画并拒绝（§2.3）。
- 预览缓存键 `'static-raster-linear709-v1': ?rasterEffects`（`studio_sdk.dart:981`）已包含该帧的采样值，动画帧之间不会命中错误缓存。
- G12 多轨层采样 `previewLayerDocumentAt` 走同一 `_previewTimelineDocument`，G12 合入后自动获得逐帧采样。
- 导出资格检查（`studio_sdk.dart:2508`）调用不带时间的 `clipRasterEffects`，取 `localTime = 0` 的采样值，只用于判断节点能否渲染；不影响交付帧像素。

### 2.5 既有测试影响（须在送审时逐项写明）

- `packages/studio_document/test/raster_effect_test.dart:114–121` 断言 `requireLocalEditingWritable` 对带 crop 关键帧的工程抛 `RASTER_ANIMATION_NOT_IMPLEMENTED`。G13 放开后这条断言会失败。编码前先确认该测试是否属于冻结测试：若不是冻结测试，把它改为「准入通过且原文档不被修改」，并在送审说明中写明这是能力放开导致的口径变化，不是放宽断言；若是冻结测试，停止编码并送四家决定。
- `packages/studio_contracts/test/commercial_distinct_v4_exc_refuse_linux_test.dart:1500` 只检查错误码字符串本身，不受影响。
- `effect_availability_display.dart` 的 `rasterAnimationNotImplemented` 常量保留，不删除。

---

## 3. TDD 验证计划（先红后绿，仅 Linux）

### 3.1 纯 Dart 数学（`packages/studio_document/test/preview_export_consistency/g13_raster_keyframe_sampling_20261218_test.dart`）

1. crop `left` 从 0 线性到 0.4，关键帧在 0 与 1 s：中点精确为 0.2；首帧之前、末帧之后保持端点值。
2. `hold`：区间内保持左值，恰好到右关键帧时取右值。
3. 多参数独立：只有 `right` 有关键帧时，其余参数取静态值。
4. colorBasic `exposureStops` 从 -2 到 +2 线性，中点为 0；`saturation` hold。
5. 负例：未知 `param`、easing 非空、越界值、超过 256 个关键帧、不在帧网格上、重复关键帧。
6. 交叉曲线：`left` 上升、`right` 下降并在某帧相交 → 该帧 `CROP_RANGE`。
7. 无关键帧的静态 crop / colorBasic：输出与改动前逐字段相同。
8. 禁用的带动画效果：返回与无此效果相同的结果。

### 3.2 native / FFI 边界

1. 不改 native：确认 `libstudio_media.so` 无需重编即可渲染逐帧 `rasterEffects`；若编码中发现必须改 native，先回到规划补充并重新送审。
2. `staticRasterV1` 缺失 → `RASTER_ADAPTER_UNAVAILABLE`（既有行为回归）。
3. `encoderSegment` 路径遇到动画 crop / colorBasic → `RASTER_ANIMATION_NOT_IMPLEMENTED`。

### 3.3 Linux 预览↔导出对照（`packages/studio_sdk/test/preview_export_consistency/g13_raster_keyframe_preview_export_20261218_test.dart`）

1. crop 线性动画：每个交付帧的监视器节目帧与 `encodeS1` 导出解码前节目帧逐字节相同；裁掉区域随时间变化。
2. colorBasic 曝光动画：预览与导出一致，且不同帧像素确实不同（防止动画被定格）。
3. hold 关键帧：切换帧前后与相邻静态渲染结果一致。
4. crop + colorBasic + transform2d 关键帧 + opacity 关键帧同时存在：顺序 crop → transform2d → colorBasic → opacity 不变，预览与导出一致。
5. 转场（dissolve 与一种 G7–G11 转场）中右侧片段带 crop 动画：secondary 逐帧采样，预览与导出一致。
6. 静帧图片片段带 colorBasic 动画：预览与导出一致。
7. 交叉曲线帧：预览与导出同拒 `CROP_RANGE`。
8. 变速（线性 rate ≠ 1 与 piecewise）片段带 crop 动画：关键帧按片段本地时间采样，预览与导出一致。
9. 带动画 crop 的工程 + File LUT + S4 字幕：LUT 在字幕之前的次序不变；无字体仍 `S1_CAPTIONS_UNSUPPORTED`。
10. 节目音频 PCM 在 G13 前后逐样本一致。
11. Foundation `previewTimelineAt` 与音频时钟帧在动画工程上与同一交付帧一致。
12. 既有回归：`raster_effect_test.dart`（按 §2.5 处理）、opacity / transform 关键帧测试、G3 速度曲线、G6–G11 转场、S5 多轨测试全部通过。
13. G12 合入后补跑：多轨 PiP 上层带动画 crop，覆盖率随 crop 变化，预览与导出一致。

### 3.4 诚实声明

- 以上只代表云端 Linux 本地结果，不代表六端真机、Web 或商店发行验收。
- 即使全部通过，也只说明 crop / colorBasic 关键帧这一项在 Linux 上预览与导出一致；**预览与导出整体仍不一致**。

---

## 4. 全局红线与队友边界

| 边界 | G13 |
| --- | --- |
| `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试 | 零改动（既有测试影响见 §2.5） |
| 音频：`pulse_playback.inc`、`packages/studio_audio_dsp/`、节目声音、limiter | 不改；附 PCM 不变回归 |
| 美术设计：`packages/studio_editor_ui/` | 零 UI |
| 跨端：`packages/studio_peer_*`、XD10 | 不改 |
| 字幕导出：字幕导出 / 样式 / 烧录 | 不改；字幕仍在 LUT 之后绘制 |
| 视频 / 字幕轨 mute / solo | 保持 `FEATURE_NOT_IMPLEMENTED` |
| `ExplicitSourceCaptionCrop` | 保持关闭 |
| `packages/studio_document/lib/` | 纯 Dart，零 `dart:io` / `dart:ffi` / `package:flutter/` |
| G12 `70b66b03` | 不依赖；若 G12 先合入，编码基线改为合入后的远端 HEAD，并补跑 §3.3 第 13 条 |

不接付费 API，不下载大模型权重，不推送，不合入 `main`。

---

## 5. 方案比较（brainstorming）

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A（推荐） | Dart 按交付帧采样 crop / colorBasic，把该帧静态值放进既有 `rasterEffects` | 与 transform2d / opacity 关键帧同一采样语义；零 native 改动；预览与导出共用同一逐帧路径 | 需处理分段编码路径的定格风险（§2.3） | 选 |
| B | native 新增 `rasterFrames` 分段调度 | 与 `transformFrames` 形式对称 | 产品导出不走分段编码，收益为零；增加 native 改动面 | 不选 |
| C | 先做多轨上层转场 | 延续 G12 | G12 未合入，基线冲突 | 延后 |

---

## 6. 实施任务（writing-plans，四家齐票后执行）

1. **Task 1**：写 §3.1 测试并确认失败；实现 `validatedRasterPoints`、`rasterValueAt`，放开 `admittedClipEffects`，扩展 `clipRasterEffects`；测试通过后提交。
2. **Task 2**：写 §3.2 第 3 条与 §3.3 测试并确认失败；接线 `_clipPoint` / `sample` 的逐帧采样，`encoderSegment` 加拒绝；测试通过后提交。
3. **Task 3**：按 §2.5 核对并处理 `raster_effect_test.dart`；跑全部回归，`dart analyze` 改动文件 0 issues，`git diff --stat` 确认未触碰 §4 文件。
4. **Task 4**：代码送 `Studio开发` 四家审查，齐票前不合入、不推送。

---

## 7. 送审问题

1. **@字幕导出**：是否确认字幕绘制次序不变、字幕导出零触碰？
2. **@音频**：是否确认零触碰 Pulse / DSP / limiter，并接受 PCM 不变回归？
3. **@美术设计**：是否接受零 UI、不新增关键帧编辑命令，以及 `raster_effect_test.dart` 断言随能力放开而更新（前提是它不是冻结测试）？
4. **@跨端**：是否确认纯 Dart 包零新增 `dart:io` / `dart:ffi`，仅声明 Linux 本地实测？
5. **四家**：是否同意采样结果出现 `left >= right` 时该帧两侧同拒 `CROP_RANGE`，而不是夹取？是否同意倒放 / 定格因 schema v9 限制、混合模式与上层轨转场因依赖 G12 而延后？

---

## 8. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否把已实现的 transform2d / opacity 关键帧、G1–G12 重列为缺口？ | 否（§1.1） |
| 行号与接口名是否对照实码？ | 是：`effect_registry.dart:220–223`、`562`、`timeline_graph.dart:200/250/896`、`local_admission.dart:257–270`、`studio_media.cpp:422/441`、`studio_sdk.dart:981/2508` 均在 `508246e7` 上核对；G12 引用注明来自 `70b66b03` |
| 是否改 schema / `user_version=9` / UI / 音频 / 字幕 / 跨端？ | 否 |
| 是否存在 TBD / TODO？ | 无 |
| 是否诚实保持「仅 Linux、未宣称整体一致」？ | 是 |
| 本次提交是否零产品代码？ | 是，仅新增本文档 |

---

## 9. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `raster-keyframe-animation-plan-20261218.md` | 全文新增 | 无 | 基于 `508246e7` 与 G12 `70b66b03` 只读盘点：核对倒放 / 定格受 schema v9 限制、混合模式与上层轨转场依赖未合入的 G12、transform2d 关键帧已实现；选定 crop / colorBasic 关键帧动画为 G13，规划 Dart 逐帧采样复用既有静态 `rasterEffects`，零 native 改动；写明既有测试影响、TDD 矩阵、红线与队友边界；纯文档、零产品代码、未推送 | 持续推进时间线预览↔导出一致性；四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
| 2026-12-18 | `raster-keyframe-animation-plan-20261218.md` | §9 修改记录（编码阶段实现偏差说明） | 规划 §2.3 认为产品导出不经过 `encoderSegment` | 编码实测发现 `exportVideo` 在 encodeS1 之前仍会为每个片段构建整段 `encoderSegment` recipe（该 `segments` 仅被已禁用的 native render 分支消费，`simpleS1UncompressedEncode` 恒为 true），导致带动画 crop / colorBasic 的工程在产品导出被 `RASTER_ANIMATION_NOT_IMPLEMENTED` 拒绝。因此在 `packages/studio_sdk/lib/studio_sdk.dart` 的 `exportVideo` 中，对 `clipHasAnimatedRaster` 为真的片段跳过这段未使用的 recipe 构建；直接调用 `encoderSegment` 仍拒绝 `RASTER_ANIMATION_NOT_IMPLEMENTED`，静态 crop / colorBasic 路径不变。零 native 改动。另：节目音频 PCM 不变回归改用 `ExtractAudioClip` 分离出的独立音频轨，因为视频片段带内嵌音频且同一片段有任意视觉效果（包括静态 crop）时，既有 `admittedAudioClipEffects` 会以 `UNSUPPORTED_EDIT_TECHNIQUE` 拒绝导出（G13 之前已存在的边界） | PEC G13 编码（TDD），实现与规划差异透明记录供四家审查 |
