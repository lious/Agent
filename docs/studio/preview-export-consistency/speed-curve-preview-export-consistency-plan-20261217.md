# 变速曲线进入节目合成器 · 预览↔导出一致性规划（G3，2026-12-17 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（美术设计、音频、字幕导出、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `ba977135`（含已合入的 G1 码率档 CRF、G4 ProRes 口径、G2 `push` 转场；相对先前委派的 `1ddcc540`，**变速 / `RetimeMap` / `timeMap` 路径无差异**）。
> 分支：`jiujiu/pec-speed-curve-plan-20261217` @ `/workspace/studio-pec-speed-curve-plan-20261217`。不推送，不合入 `main`。
> 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、SQLite `user_version=9`、`schemas/project.schema.json` 的 `TimeMap` oneOf。
> **预览与导出仍然不一致。** 本文通过也不等于预览与导出整体一致，也不等于六端已验证。Web wasm 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 现状只读核对（基线 `ba977135`）

### 1.1 已落地、不要再当缺口（对照盘点 `PEC-INVENTORY-74c9a490.md` §1 + 已合入 G1/G2/G4）

| 项 | 证据 |
| --- | --- |
| 恒定 linear `rate≠1` | `RetimeMap.linear`；`s5_rate_capture_frames_encode_s1_test.dart`；`admitS5ProgramScope` 允许正速率 |
| piecewise 折线 TimeMap | `RetimeMap.piecewise` + `sourceAt`/`invert`；`s5_piecewise_retime_source_at_test.dart`；`task13_effect_matrix_compose_vs_export_test.dart` 的 `piecewise_retime`；`task13_program_audio_pcm_matrix_test.dart` 的 `piecewise_audio` |
| 画面与声音共用同一映射 | design 3.11 item 10；`clipSourceOffsetAt`（`retime.dart:219–228`）；节目音频 `mapRetimeStereoPcm`（`audio_mix_recipe.dart:177–214`） |
| 字幕源锚点逆映射 | `projectSourceCaptionTimeline`（`caption.dart:304–327`）对 piecewise 调 `RetimeMap.invert` |
| G1/G4/G2 | 已合入 `ba977135`；本刀**不重开**码率档、ProRes 口径、`push` 转场 |

### 1.2 Schema 与数据模型（变速）

- `schemas/project.schema.json` `$defs/TimeMap`（约 805–860 行）：`oneOf` 仅允许
  - `kind: "linear"` + `rate`（`Time`/`Q`）
  - `kind: "piecewise"` + `knots[{u,v}]` + `interpolation: "linear"`（`minItems: 2`，`maxItems: 2048`）
- **没有** `kind: "curve"` / speed-ramp / bezier 变速字段。在 `timeMap` 写未知 `kind` 的工程过不了 schema，且会被解析拒绝。
- Clip 必填 `timeMap`、`timelineRange`、`sourceRange`（schema `Clip` required 列表）。
- SQLite `user_version=9`；本刀**不**升版本、**不**改 schema。

### 1.3 求值与拒绝（精确路径 / 行号）

| 符号 | 路径:行 | 行为 |
| --- | --- | --- |
| `RetimeMap.fromClipTimeMap` | `packages/studio_document/lib/retime.dart:35–76` | `linear` / `piecewise` 准入；其它 kind → `RETIME_RENDER_NOT_IMPLEMENTED`（:74–75） |
| `RetimeMap.sourceAt` / `invert` / `split` | 同文件 `:137–200` | 全程 `Q`；piecewise 段内线性插值；`split` 只服务 piecewise |
| `clipSourceOffsetAt` | 同文件 `:219–228` | linear：`rate * timelineLocal`（允许略出域供 dissolve 采样）；piecewise：夹到域后 `sourceAt` |
| `SpeedMappingDisplay` | `packages/studio_document/lib/speed_mapping_display.dart` | UI 可用性：`curvePointEditing` → `SPEED_CURVE_EDITING_NOT_OPENED`（:14, :88–91, :144–145）；`smoothCurve`/`freeze` → `SPEED_P2_NOT_POSITIVE_RATE`；`reverse` → `RETIME_DIRECTION_UNSUPPORTED`；`opticalFlow` → `RETIME_INTERP_UNSUPPORTED` |
| 本地准入 | `packages/studio_document/lib/local_admission.dart:242–274` | 仅 `linear`/`piecewise`；其它 → `FEATURE_NOT_IMPLEMENTED`；linear 校验 `rate * timelineDuration == sourceDuration`；piecewise 校验 `map.duration`/`sourceDuration` 与 ranges 一致 |
| 图采样 | `packages/studio_document/lib/timeline_graph.dart:131–132, 218, 494` | 构造时 `fromClipTimeMap`；采样经 `clipSourceOffsetAt` |
| 帧源 | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:80–86` | 导出/监视器共用路径上预检 `RetimeMap` |
| 节目音频 | `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:103–107`；`packages/studio_media/lib/audio_pipeline.dart:97–116`；`audio_mix_recipe.dart:45–90, 136–214` | prepare 段嵌入 `timeMap`；`mapRetimeStereoPcm` 用同一 `sourceAt`；注释明确「Does not implement speed curves」 |
| 字幕 | `packages/studio_document/lib/caption.dart:285–327` | `_linearRate` 仍拒非 linear；`projectSourceCaptionTimeline` 已走 `invert` |
| Native 选帧 | `native/studio_media/src/studio_media.cpp` `Input::at`（约 225+）、`prepare_preview_frame`（约 1185+） | 目标时间 → 取 PTS **不晚于**目标的最后一帧（顺序推进）；与 Dart 交付网格 floor 对齐的既有契约不变 |
| 取样整型 | `packages/studio_document/lib/time.dart:7, 90–94` | `Rounding.tiesToEven`；`sampleIndex` |

### 1.4 管线中变速的位置（已实现）

节目帧路径（监视器 = `ProgramCompositorMonitor`，导出 = `encodeS1ProgramFrameSequence` / `s1_offline_program_frame_export_io.dart`）共用：

1. 交付帧索引 → 时间（`FrameRate.frameIndex(..., floor)`）
2. **源时间映射**（本刀关注点）：`clipSourceOffsetAt` / `RetimeMap.sourceAt`
3. 解码选帧（native `prepare_preview_frame` / `Input::at`）
4. opacity / transform2d / colorBasic / crop
5. 转场（dissolve / luma wipe / **push@ba977135**）
6. 多轨 source-over（若多视频轨）
7. 文件 LUT（字幕前）
8. 字幕字形绘制（有字体前提；无字体 `S1_CAPTIONS_UNSUPPORTED`）
9. 最终 YUV420 → 尺寸 remap → 编码

声音：同一 `RetimeMap` → `mapRetimeStereoPcm` → 增益/关键帧 → 总线；limiter 默认关。

### 1.5 仓内已有「变速曲线」但未接产品合成器（禁止直接当出口）

| 模块 | 路径 | 问题 |
| --- | --- | --- |
| `SpeedRampCurve` / `TimeRemapEvaluator` | `packages/studio_motion_fx/lib/src/speed_ramp.dart`（256 行） | **double** 积分 / 二分；源进度坐标系；含 reverse/freeze/preservePitch 字段；**零**产品 `lib/` 消费者写入工程 |
| `SpeedRampRetimePlanner` | `packages/studio_nle_ops/lib/src/retime/` + ADR 0440 | 编译 FFmpeg `-vf/-af` 字符串；线性段用 `ln`；**不是** `S1ProgramCompositor` 路径 |
| 工作台控制器 | `professional_workbench_controller.dart` 约 4587 行 `speedRampRetime` | 只把规划说明写进 session 展示数据；filtergraph 侧仍标 `speedCurve: true` 为 unsupported（约 3587 行） |

若把上述 double/FFmpeg 规划器直接接到监视器或 `encodeS1`，会与既有 `Q`/`RetimeMap` 形成**双份实现分叉**，本刀明确拒绝。

### 1.6 依赖恒定 `timeMap.rate` 的编辑代数（曲线片段上会静默算错，必须诚实拒）

下列代码直接 `Q.fromJson(clip['timeMap']['rate'])`，piecewise/曲线片段**没有**可依赖的单一瞬时 `rate` 字段：

- `edit_algebra.dart`：`SplitClip` ~1905；`TrimClip` ~1945；`RollCut` ~1996–1997；`SlideClip` ~2047–2048；关键帧偏移 ~997
- `ripple_trim.dart:138, 279`
- `overwrite.dart:66`
- `persistent_audio.dart:168, 363–364, 445–446, 518, 547`

转场侧面要求 linear `rate == 1`：

- dissolve：`local_admission.dart:356–358` → `TRANSITION_PROFILE_UNSUPPORTED`
- luma wipe：`luma_wipe.dart:137, 264–265`
- push：`push_transition.dart:182–186`

### 1.7 G3 缺口定义（本刀对象）

> **相对 design / 盘点 G3：** 非 piecewise 的「速度随时间连续变化」（speed ramp / speed curve）在预览与导出路径上仍 **BOTH_REFUSE**（`RETIME_RENDER_NOT_IMPLEMENTED` / `FEATURE_NOT_IMPLEMENTED` / `SPEED_CURVE_EDITING_NOT_OPENED`），不是「预览有导出无」。线性与 piecewise 已一致落地，**不要重做**。

---

## 2. 候选方案与取舍（brainstorming）

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A. 扩展 schema `TimeMap.kind=curve`** | 改 `project.schema.json`，可能动 `user_version` | 数据模型直观 | 触碰本刀红线；跨端/互操作面扩大 | **不采用** |
| **B. clip 所属效果插件 `studio.fx/speedCurve`（推荐）** | 对齐 luma wipe / push：Effect.type 插件 + `requiredFeatures`；**不改** `TimeMap` oneOf | 零 schema / 零 `user_version`；参数封闭可审；与 G2 先例一致 | 求值时要在 `clipSourceOffsetAt` 识别效果；`timeMap` 仍承担端点时长合同 | **采用** |
| **C. 复用 `studio_motion_fx` double 曲线接合成器** | 直接调用 `TimeRemapEvaluator` | 少写积分 | double≠`Q`；与音频 `sampleIndex(tiesToEven)` 分叉；含 reverse/freeze/pitch 易越界 | **不采用** |
| **D. 把曲线稠密采样成 piecewise knots** | 只写 `timeMap.piecewise` | 零新效果类型 | 近似误差；采样密度无单一真相；编辑后再采样易漂 | **不采用** |

**推荐 B：** 速度曲线以 clip 效果插件持久化；**单一数学真相**落在 `studio_document` 纯 Dart `Q` 求值模块；预览、导出、节目音频、字幕逆映射都只调用该模块。

---

## 3. 设计目标与明确非目标

### 3.1 目标（本刀可验收）

1. 在 Linux 产品路径上，对挂有已准入 `studio.fx/speedCurve@1.0.0` 的 clip：监视器交付帧与 `encodeS1` 预编码节目帧（经同一 `preview_pixels`）**逐帧 0 差**。
2. 同一曲线映射用于节目音频取样（变速即变调，见 §5），避免声画静默失步。
3. 源字幕锚点逆映射使用同一曲线的 `invert`（与 piecewise 同一合同：`ANCHOR_OUT_OF_RANGE` 语义不变）。
4. 未挂曲线时，既有 linear / piecewise 行为与测试**零回归**。
5. 倒放 / 定格 / 光流 / 保调 / 未知插值：**继续**按既有拒绝码 BOTH_REFUSE，不发明新静默回退。

### 3.2 非目标 / 红线

- 不改 `schemas/project.schema.json` 的 `TimeMap`；不升 `user_version=9`。
- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`。
- 不把 `studio_nle_ops` FFmpeg filtergraph / `setpts`/`atempo` 规划器接到 `S1ProgramCompositor` 或 `encodeS1`。
- 不在 `studio_editor_ui` / web `lib` **新增** `dart:io`。
- 不碰音频 `prepare/poll/dispatch`、Pulse underrun 主路径、`SetAudioTrackState`、不擅自打开 `syncLock`。
- 不改字幕烧录政策（不把字幕偷偷烧进 MP4/预览旁路）；S4 字形仍走合成器内绘制 + 字体前提。
- 不做完整曲线编辑器 UI（节点拖拽/贝塞尔手柄）；本刀可只提供**命令 + SDK/测试写入**；若四家要求最小只读指示器可另开一小刀。
- 不做 Web wasm YUV420、六端真机、全量跨平台 ≥10000 用例；不合入 `main`；本分支不推送（合入由啾啾在四家通过后核验推送）。
- 不宣称「预览与导出已整体一致」；默认 CRF H.264 有损残差只记录。
- 不重开 G5 片段淡化；不发明音频码率档。

---

## 4. 单一数学真相（全程 `Q`）

### 4.1 参数模型（效果 `parameters`，封闭集合）

效果：

- `type`: `studio.fx/speedCurve`
- `pluginVersion`: `1.0.0`
- `owner`: `{kind: clip, id: <clipId>}`（**仅 clip**；sequence/track 拒绝）
- `requiredFeatures` 增加：`studio.craft.speed-curve.v1`
- `enabled`: bool
- `keyframes`: **必须为空数组**（速度点不走通用特效关键帧表，避免双存储）
- `parameters`（多一个或少一个 → `UNSUPPORTED_EDIT_TECHNIQUE`）：

| 字段 | 类型 | 约束 |
| --- | --- | --- |
| `points` | 数组 | `minItems: 2`，`maxItems: 64`（本刀上限；可审后调整但须写进测试） |
| `points[i].u` | `Time`/`Q` | 片段内时间；`points[0].u == 0`；`points[last].u == timelineRange.duration`；严格递增 |
| `points[i].rate` | `Time`/`Q` | **瞬时速度**（源时间 / 时间线时间）；`rate > 0`；本刀窗口对齐 UI 常量速：`1/4 ≤ rate ≤ 4`（越界 → 拒绝，不静默夹紧） |

**坐标系：** `u` = clip-local timeline（与 `RetimeMap` 的 `u` 一致）；速度 `s(u)` 在相邻点之间对 `u` **线性**插值。  
**不采用** `studio_motion_fx` 的「源进度 → 速度」坐标系，避免与 `RetimeMap`/`caption.invert` 两套原点。

### 4.2 积分（闭式，全程 `Q`，无 double、无 `ln`）

相邻点 \( (u_i, s_i) \to (u_{i+1}, s_{i+1}) \)：

\[
s(u) = s_i + (u - u_i)\cdot\frac{s_{i+1}-s_i}{u_{i+1}-u_i}
\]

源偏移增量：

\[
\Delta v = \int_{u_i}^{u_{i+1}} s(u)\,du = (u_{i+1}-u_i)\cdot\frac{s_i + s_{i+1}}{2}
\]

（梯形公式；速度线性 ⇒ 精确。）  
任意 \( u \in [u_i, u_{i+1}] \)：

\[
v(u) = v_i + (u-u_i)\cdot s_i + (u-u_i)^2\cdot\frac{s_{i+1}-s_i}{2(u_{i+1}-u_i)}
\]

全部用 `Q` 加减乘除实现。`v(0)=0`；`v(duration)` 必须等于 `sourceRange.duration`（准入校验，失败 → `TIME_MAP_MISMATCH`）。

### 4.3 逆映射 `invert(v)`

在已积好的段表上按 `v` 定位段，段内对二次式求根：选取落在 `[u_i, u_{i+1}]` 的根；端点精确返回。域外 → `INVALID_RANGE`（字幕层继续翻译为 `ANCHOR_OUT_OF_RANGE`，与 piecewise 一致）。

因 `s(u)>0`，`v(u)` 严格递增，逆映射唯一。

### 4.4 与 `timeMap` 的合同（避免 schema 分叉）

- Clip **仍须**带合法 `timeMap`（schema 必填）。
- 本刀规定：挂有已准入 speedCurve 时，`timeMap` **必须**为 `linear`，且

  `rate * timelineRange.duration == sourceRange.duration == v(duration)`  

  即 `rate` 为曲线的**平均速率**（端点合同），**不是**瞬时采样公式。
- **中间时刻**的源偏移**禁止**再用 `rate * u`；必须走 §4.5 求值入口。
- 同一 clip **禁止**同时带 speedCurve 与 `timeMap.kind=piecewise`（冲突 → `UNSUPPORTED_EDIT_TECHNIQUE` 或 `TIME_MAP_MISMATCH`，编码时固定一码并写测试）。
- 无 speedCurve 时：行为与今日完全一致。

### 4.5 单一求值入口（禁止双份实现）

新建（编码阶段，本刀仅规划）：

- 模块建议：`packages/studio_document/lib/speed_curve.dart`
  - `isSpeedCurveEffect` / `speedCurveEffects` / `admitSpeedCurveOnClip`
  - `SpeedCurveMap`：`sourceAt(Q u)` / `invert(Q v)` / `averageRate`
  - `requireSpeedCurveProfile(projectJson)`
- **唯一**对外时间映射函数保持：

  `clipSourceOffsetAt(clip, timelineLocal)`  

  扩展为：若 clip 有已准入 speedCurve → `SpeedCurveMap.sourceAt`；否则现有 `RetimeMap` 路径。

- 节目音频：`mapRetimeStereoPcm` **或**其调用方改为对 speedCurve clip 走同一 `sourceAt`（推荐：把 `RetimeMap`/`SpeedCurveMap` 收成共享接口，或让 `mapRetimeStereoPcm` 接受 `Q Function(Q u) sourceAt`）。**禁止**在 `audio_pipeline.dart` / native 再实现一套曲线。
- 字幕：`projectSourceCaptionTimeline` 在 speedCurve 时调同一 `invert`。
- Native **不**实现曲线：只消费已经映射好的绝对源时间（现状 `recipe["time"]`）。

### 4.6 帧与取样量化（沿用既有，不新造）

| 步骤 | 规则 |
| --- | --- |
| 播放头 → 交付帧 | `FrameRate.frameIndex(t, Rounding.floor)`（与 `TimelineVideoGraph.sampleFrame` 一致） |
| 交付帧 → 源时间 | §4.2 `sourceAt`（`Q`） |
| 源时间 → 解码帧 | native `Input::at`：PTS ≤ 目标的最后一帧 |
| 音频样点 | `sampleIndex(sourceOffset, 48000, Rounding.tiesToEven)`（与 piecewise 相同） |

不在本刀引入 optical-flow / frame-blend 补帧；缺源帧时遵循既有解码错误码，不发明插值。

---

## 5. 音频 / 变速联动边界

| 议题 | 本刀决定 |
| --- | --- |
| 曲线片段节目声 | **做**：与画面同一 `sourceAt` 重采样 PCM（变速 → **变调**） |
| `preservePitch` / 保调 | **不做**：继续拒绝；若效果参数或旁路请求保调 → 沿用/映射到既有「未实现」语义（不接 `atempo` 链、不开新 DSP）。展示层可继续 `SPEED_P2_NOT_POSITIVE_RATE` / 明确 `FEATURE_NOT_IMPLEMENTED`，编码时固定一码并写 BOTH_REFUSE 测 |
| reverse / freeze | **不做**：继续 `RETIME_DIRECTION_UNSUPPORTED` / `SPEED_P2_NOT_POSITIVE_RATE`；速度点 `rate > 0` 且无零速段 |
| optical flow | **不做**：继续 `RETIME_INTERP_UNSUPPORTED` |
| 官方音频时钟 | **不改** `prepare/poll/dispatch`、Pulse、`SetAudioTrackState` |
| limiter | 默认关；本刀不改 `ProgramLimiterChoice` |
| 音频码率档 | 继续不发明 |
| 内嵌视频声 | 曲线作用于宿主 clip 的 time 映射后，内嵌声随同一源时间窗解码/重采样（与当前 linear/piecewise 合同一致）；不新开「视频轨 mute 联动」 |

若四家要求「本刀音频完全不跟曲线、画面跟曲线」——**拒绝该分叉**（会导致预览声画失步）。只允许「双端都做变调取样」或「双端都拒曲线」（本刀选前者）。

---

## 6. 管线顺序、组合规则与编辑操作

### 6.1 合成顺序（不变，曲线只替换步骤 2）

`源映射(曲线|linear|piecewise) → 解码 → transform/opacity/color/crop → 转场 → 多轨 → LUT → 字幕 → YUV420 → 尺寸 remap → 编码`

### 6.2 组合

| 组合 | 规则 |
| --- | --- |
| 曲线 + opacity/transform/colorBasic/crop/LUT/字幕/尺寸 remap | **允许**；曲线只改源时间 |
| 曲线 + dissolve / luma wipe / push | **拒绝**（上述转场均要求 linear `rate==1`）；码沿用 `TRANSITION_PROFILE_UNSUPPORTED` / `UNSUPPORTED_EDIT_TECHNIQUE` |
| 曲线 + piecewise `timeMap` | **拒绝**（§4.4） |
| 同一 clip 多个 speedCurve 效果 | **拒绝** |
| 嵌套 sequence 源 | 本刀**不**新开 I-007 嵌套变速产品化；若子序列 clip 自带曲线，外层仍只通过既有 `RetimeMap` 栈合同（`nest.dart`）——若无现成接线则保持今日拒绝/未实现，不在本刀扩大 |
| 多视频轨 | 曲线按 clip 生效；逐轨采样后 source-over，与 S5 一致 |

### 6.3 编辑代数（依赖恒定 rate 的操作）

对**带有已准入 speedCurve** 的 clip，下列操作必须**诚实拒绝**（建议码：`SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE` 或复用 `FEATURE_NOT_IMPLEMENTED`——**编码前由四家选定一码**；不得继续读平均 `rate` 假装 trim/split）：

- `SplitClip` / `TrimClip` / `RollCut` / `SlideClip`（`edit_algebra.dart` 上述行号）
- `ripple_trim` / `overwrite` 中读 `timeMap.rate` 的路径
- 依赖 rate 换算的 persistent audio 配对调整

允许的操作（不依赖瞬时 rate 几何）：`MoveClip`、删除、启用/禁用、锁定字段检查、`SetSpeedCurve`/`RemoveSpeedCurve` 自身。

提供 `RetimeMap.split` 的曲线版**不在本刀范围**（避免半截曲线静默重积）。

### 6.4 命令（编码阶段）

- `SetSpeedCurve(clipId, points)` / `RemoveSpeedCurve(effectId)`
- 写入时：校验点列、重算并写回 clip `timeMap.linear.rate = averageRate`、`sourceRange.duration = v(duration)`（若用户未同时改源范围，则要求调用方传入匹配的 source duration，或命令内同步更新——**实现时选一并测**；不得留下 `TIME_MAP_MISMATCH` 可提交状态）
- 撤销 / 版本 / 锁定字段规则对齐 `SetFileLut` / `SetLumaWipe`

### 6.5 UI

- 本刀**默认不做**曲线编辑面板；`SpeedMappingDisplay.curvePointEditingOpened` 在命令可写工程后可改为 admitted（仅表示「数据面已打开」），或保持 refused 直到 UI 刀——**请四家表决**（见 §9）。
- `MotionFxInspectorPanel` / `speedRampRetime` 展示数据**不得**被误认为已接合成器；本刀不删除它们，但验收不得依赖它们。

---

## 7. 改动文件清单（仅审核通过后的编码阶段；本提交零产品代码）

| 包 | 文件 | 职责 |
| --- | --- | --- |
| `studio_document` | 新建 `lib/speed_curve.dart` | 模型、积分、`sourceAt`/`invert`、准入 |
| `studio_document` | `lib/retime.dart` | `clipSourceOffsetAt` 分派到曲线 |
| `studio_document` | `lib/local_admission.dart` | `requireSpeedCurveProfile`；放行已准入 clip 效果 |
| `studio_document` | `lib/edit_algebra.dart` | `SetSpeedCurve`/`RemoveSpeedCurve`；曲线 clip 上拒 split/trim/… |
| `studio_document` | `lib/caption.dart` | `projectSourceCaptionTimeline` 走曲线 `invert` |
| `studio_document` | `lib/audio_mix_recipe.dart` | 音频映射走同一 `sourceAt` |
| `studio_document` | `lib/definition_fingerprint.dart` / `effect_registry`（若有登记点） | 指纹/登记对齐 luma wipe |
| `studio_document` | `lib/speed_mapping_display.dart` | 按四家表决更新展示可用性 |
| `studio_document` | `lib/studio_document.dart` | export |
| `studio_media` | `lib/audio_pipeline.dart` | 确认只消费嵌入的映射结果，无第二套曲线 |
| `studio_sdk` | `lib/s1_native_cpu_frame_source.dart` / `product_shell_program_audio_evaluator.dart` | 预检/段构建兼容曲线 |
| `studio_sdk` / `studio_document` / `studio_editor_ui` | 新建 `test/preview_export_consistency/*speed_curve*_20261217_test.dart` | §8 矩阵 |
| native | **不改**（除非回归发现契约注释） | 仍按绝对源时间选帧 |

不改：`schemas/project.schema.json`、`user_version`、`prepare/poll/dispatch`、字幕边车导出主路径、Web wasm。

---

## 8. Linux 验收矩阵（可量化）

环境：`STUDIO_MEDIA_LIBRARY` 指向本机 `libstudio_media.so`；有字体用例设 `STUDIO_CAPTION_FONT`，无字体用例显式 unset。

### 8.1 纯 Dart 数学 / 准入

| 测试文件（建议名） | 断言 |
| --- | --- |
| `packages/studio_document/test/preview_export_consistency/speed_curve_math_20261217_test.dart` | 两端点、中点、整段积分 = `sourceDuration`；段内二次式与手工 `Q` 一致；`invert(sourceAt(u))=u`；半值不依赖 double；非法点列拒绝 |
| `packages/studio_document/test/preview_export_consistency/speed_curve_admit_edit_20261217_test.dart` | 封闭参数；与 piecewise 互斥；`Set`/`Remove` 撤销；曲线 clip 上 Split/Trim 诚实拒；无效果时 linear/piecewise 回归 |

### 8.2 SDK 双出口（画面）

| 测试文件 | 断言 |
| --- | --- |
| `packages/studio_sdk/test/preview_export_consistency/speed_curve_compositor_20261217_test.dart` | 至少 2 段变速（如 0.5×→2×）；多交付帧：监视器 `preview_pixels` vs `preEncoderSamples`→`preview_pixels` **orderedEquals 0 差**；中点帧 **qp0** 再编码解码后 Y/U/V **0/0/0**；有字体：曲线+字幕同帧 0 差；无字体：`S1_CAPTIONS_UNSUPPORTED`；曲线+dissolve/push：**拒绝**；未挂曲线的 rate=2 / piecewise 回归仍绿 |

### 8.3 节目音频

| 测试文件 | 断言 |
| --- | --- |
| 同上文件内或 `speed_curve_program_audio_20261217_test.dart` | 曲线下 prepare 波形与「按同一 `sourceAt` 逐样点金标准」一致；与画面中点源时间对齐（抽样检查）；不引入保调 |

### 8.4 有损口径

- 默认 CRF（或 G1 `recommended`）成片差值：**只记录**，不作为本刀通过条件。
- 通过条件 = 预编码节目帧 ↔ 监视器 0 差 + qp0 0/0/0。

### 8.5 分析与回归

- `dart analyze` 触及包 0 error。
- 回归：`s5_piecewise_*`、`s5_rate_*`、`task13_effect_matrix_*`、`task13_program_audio_*`、`push_transition_compositor_*`、字幕相关既有 PEC 测。

---

## 9. 请四位助手确认的点

1. 是否同意方案 **B**（`studio.fx/speedCurve@1.0.0` clip 效果插件），不改 `TimeMap` schema / `user_version=9`？
2. 是否同意 §4 全程 `Q` 梯形/二次积分，**拒绝**接线 `studio_motion_fx` double / nle_ops FFmpeg 规划器？
3. 是否同意瞬时 `rate` 窗口 `1/4…4`、点上限 64、速度线性插值（非贝塞尔）？
4. 是否同意音频 **跟随曲线并变调**，保调/倒放/定格/光流继续拒绝？
5. 是否同意曲线 clip 上 Split/Trim/Roll/Slide 等依赖恒定 rate 的操作诚实拒绝（请选定拒绝码）？
6. 是否同意本刀 **不做**曲线编辑 UI，仅命令+测试写入；`SpeedMappingDisplay` 是否同步改为 admitted？
7. 是否同意转场（dissolve/luma wipe/push）与曲线互斥，沿用现有转场拒绝码？

---

## 10. 剩余预览↔导出一致性缺口简表（核对后）

| ID | 项 | 本刀 |
| --- | --- | --- |
| G1 | H.264 CRF 码率档 | 已合入 `ba977135` — 不重开 |
| G2 | `push` 转场 | 已合入 `ba977135` — 不重开 |
| G3 | 变速曲线 | **本刀规划对象** |
| G4 | ProRes 口径 | 已合入（继续记未一致）— 不重开 |
| G5 | 片段淡化 | 四家已定暂不实现 — 不重开 |
| — | 倒放/定格/光流/保调 | 仍拒绝 |
| — | 其它转场（slide 等） | 仍 BOTH_REFUSE |
| — | Web wasm YUV420 | t581u 降优先级 — 非本批阻塞 |
| — | 六端真机 / 全量用例 / 合入 main | 长期红线 |

---

## 11. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `speed-curve-preview-export-consistency-plan-20261217.md` | 全文新增 | 无 | 基于盘点与 `ba977135` 只读核对，起草 G3 变速曲线以 clip 效果插件进入同一 `RetimeMap`/`clipSourceOffsetAt` 数学面的规划（全程 `Q` 二次积分、声画同映射变调、编辑/转场边界、Linux 验收矩阵）；零产品代码、未推送 | 父助手委派：阶段一规划设计（brainstorming + writing-plans）；用户催促进程与规范核对上下文 |

---

## 12. 审核收口与实现修改记录（2026-12-17）

四家互审同意后进入编码；本刀在 `jiujiu/pec-speed-curve-plan-20261217` 落地，**未推送**、未动共享检出与 `main`。验证范围仅限 Linux；预览与导出整体仍不一致。

### 12.1 四家同意的 3 条收口（已实现）

| # | 收口 | 落地 |
| --- | --- | --- |
| 1 | 依赖恒定线性 rate 的编辑（Split/Trim/Roll/Slide 等）在曲线 clip 上拒绝，拒绝码 **`SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`** | `edit_algebra.dart` / 准入路径；`speed_curve_admit_edit_20261217_test.dart` 覆盖 |
| 2 | **`SpeedMappingDisplay.curvePointEditing` 保持 refused**（`SPEED_CURVE_EDITING_NOT_OPENED`）；本刀只开数据面命令+测试，不开曲线点编辑 UI | `speed_mapping_display.dart` 未改 opened；SDK/document 测试均断言 refused |
| 3 | **`invert(v)` 纯 BigInt**（`bigintIsqrt` / 定点，**禁止 `double.sqrt`**）+ **source-anchored 字幕 cue** 与 `ANCHOR_OUT_OF_RANGE` 用例 | `speed_curve.dart`；`speed_curve_math_20261217_test.dart` + admit 测试中 source-anchored 用例 |

### 12.2 `effectIds` 方案 1 与 `sourceAt` 恒速短路（实现细节）

- **方案 1（clip 拥有效果必须进入 `clip.effectIds`）**：`SetSpeedCurve` 写入 clip-owned `studio.fx/speedCurve@1.0.0` 时同步把 effect id 写入该 clip 的 `effectIds`；`RemoveSpeedCurve` 同步摘除。视觉/音频已准入管线（`admittedClipEffects` / `admittedAudioClipEffects`）**跳过** `speedCurve`，避免被当成可合成滤镜二次应用；时间映射只走 `clipSourceOffsetAt(..., project:)` → `SpeedCurveMap.sourceAt`。
- **`sourceAt` 恒速短路**：段内 `ds == 0` 时走 `v0 + du * rate`，不构造 `du²`，避免小时间基（如 1/48000）在 Q 分母上限 1e9 上溢出。
- **非恒速 `sourceAt`**：`du²·ds/(2·seg)` 在 BigInt 上合并后再经 `_qFromExact` 建 Q；若约分后分母仍 >1e9，则定点量化到与 `speedCurveSqrtQ` 相同的 `P=1e6`（仍纯 BigInt，无 double）。音频 `mapSpeedCurveStereoPcm` 与画面共用同一 `sourceAt`。
- **线性平均速率合同**：挂曲线后 clip `timeMap` 保持 `linear`，`rate` 写成 `averageRate`，`sourceRange.duration` 写成 `sourceDuration`；feature `studio.craft.speed-curve.v1` 同步进 `requiredFeatures`。
- **转场互斥**：dissolve / luma wipe / push 在曲线 clip 上拒绝（含平均速率为 1 的曲线）。push/dissolve 将曲线检查提前到 handle 检查之前，避免误报 `HANDLE_UNAVAILABLE` / `TRANSITION_HANDLE_MISSING`。

### 12.3 本刀测试与分析（Linux）

- `studio_document` PEC+retime：`199/199` 通过（含 math/admit 新测）；另 `speed_curve_math` 含音频粒度 `sourceAt` 不溢出。
- `studio_sdk` `speed_curve_compositor_and_audio_pec_20261217_test.dart`：**5/5**（监视器 vs encodeS1 0 差、prepare vs export PCM 逐样本一致、有字体字幕 0 差 / 无字体拒绝、dissolve/luma/push 互斥、curvePointEditing refused）。
- 回归：`push_transition_compositor` + `caption_side_burnin_contract`（有字体与无字体）通过；`studio_editor_ui` `task13_s1_h264_bitrate_status` + `caption_burnin_planner_contract`：**3/3**。
- 四包 `dart analyze`：**0 error**（仅既有 warning/info）。

### 12.4 明确未做 / 红线

- 未改 schema / `user_version=9` / `InversePatch` kind / 冻结测试 / `remainingAcceptance` / `LICENSE.core`。
- 未接 `studio_motion_fx` / nle_ops FFmpeg 曲线路径；未开保调、倒放、定格、光流、曲线编辑 UI。
- 未推送、未合入 `feat/studio-foundation-20261125` / `main`；预览与导出整体仍不一致；非六端真机验收。
