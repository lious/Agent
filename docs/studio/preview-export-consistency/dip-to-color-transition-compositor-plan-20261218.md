# 纯色过渡转场（Dip-to-Color）进入节目合成器 · 预览↔导出一致性规划（G8，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `73b3cdda`（已合入 G1–G4、G3 变速曲线、G5 push、G6 slide、**G7 硬边方向擦除 wipe**、File LUT、S4 字幕、多轨 source-over、视觉/字幕轨 M/S、字幕 Batch 2 Slice 1、音频 VoiceClone Slice 2、跨端 Batch 3 Slice C、美术 UI Slice A/B/C 与 `I-061` L1）。
> 工作区：`/workspace/studio-pec-g8-plan-20261218`，分支 `jiujiu/pec-g8-plan-20261218`；`origin` push URL = `DISABLED`。不推送，不合入 `main`。
> **全局红线**：不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（**本刀零 UI**）；`packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io`；不接付费 API；不下载大模型权重。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过及后续 Linux 实测全绿也不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 基线 `73b3cdda` 只读代码盘点与缺口审计

> 对照 `docs/studio/preview-export-consistency/design.md`、`inventory.md`、`wipe-transition-compositor-plan-20261217.md`（G7）及 `73b3cdda` 真实代码。**不以**过时清单把已合入能力重列为待做缺口。

### 1.1 已经合入 `73b3cdda`、不要再当待做缺口

| 项 | 证据（`73b3cdda`） |
| --- | --- |
| 一份状态、一个合成器、两个出口 | `S1ProgramCompositor`；`ProgramCompositorMonitor`；`encodeS1ProgramFrameSequence` |
| 最终节目帧 YUV420 + BT.709 limited | `composeProgramYuv420` / `program-yuv420-before-first-encode` |
| `opacity` / `transform2d` / `colorBasic` / `crop` | `s2AdmittedEffectTypes`（`packages/studio_document/lib/s2_program_effects.dart`） |
| `dissolve` + `lumaWipe` + **push** + **slide（G6）** + **wipe（G7）** | `hasLumaWipe` / `hasPushTransition` / `hasSlideTransition` / `hasWipeTransition`；`render_dissolve_frame` / `render_luma_wipe_frame` / `render_push_frame` / `render_slide_frame` / `render_wipe_frame` |
| 文件 LUT 读取 + 产品写入 | `SetFileLut` / `RemoveFileLut`；合成器内字幕前应用 |
| 尺寸 remap（缩小 / 放大 / 补黑边） | `same-aspect-proportional-*` / `different-aspect-fit-black-pad` |
| G1 H.264 CRF 码率档；G4 ProRes 口径 | 已合入；ProRes 格式变化记「未一致」 |
| 多轨 source-over；linear + piecewise；G3 变速曲线 | `s5_video_track_stack.dart`；`RetimeMap`；`studio.fx/speedCurve@1.0.0` |
| S3 节目声音；S4 字幕（有字体）；视觉/字幕轨 M/S | 已合入；无字体诚实拒 `S1_CAPTIONS_UNSUPPORTED` |
| 导出克隆 / 任务内固定 / 钉住 bake 诚实失败 | 已合入 |
| 字幕 Batch 2 Slice 1（`writeAnimatedAssSidecar` + 告警摘要 + 按钮） | `09848e0b` 已合入 |
| 音频 VoiceClone Slice 2（共享 `VoiceConsentLedger` 门控） | `df5229dc` 已合入 |
| 跨端 Batch 3 Slice C（`ComputeSessionScheduleSnapshot`） | `331f0fb5` 已合入 |

### 1.2 已经定下边界、不要当新规则重送审或重开

| 边界 | 依据 |
| --- | --- |
| 不合入 `main`；真机 / 付费 API / 商店发行不得标通过 | 用户长期约束 |
| Web 低优先级（非删除、非标通过） | t581u |
| 导出克隆不给用户单独编辑 UI | t561u |
| **音频片段淡化（G5）暂不实现** | `clip-fade-separate-storage-draft-20261211.md` 四家同意；**本刀 G8 是双视频片段切点转场，不碰音频片段淡化与 `clipGainsByClipId`** |
| 不发明音频码率档 kbps | `design.md` §3.10 |
| 全量跨平台 ≥10000 用例仍暂停 | t460u / t472u |
| 倒放 / 定格 / 光流 / 保调 | 仍拒绝；G3 明确未开 |
| 非默认 canvas；总线音频效果；视频轨 `blendMode` | `design.md` §4.7 明确多轨仅 source-over，本刀不碰 |
| Finisher bake 进合成器 | 钉住即拒；另案 |

### 1.3 与四位队友在途工作零重叠核对

| 队友 | 当前在途范围 | 本刀 G8 是否触碰 |
| --- | --- | --- |
| **字幕导出** | Batch 2 Slice 2（动效 ASS 往返 + ASR 不覆盖手改单测） | **零触碰**（不改 `caption*`、`exportAnimatedAss`、`_plainCaptionControls`、不烧录） |
| **美术设计** | UI Batch 2（Slice 1 G6 `slide` 检查器 + File LUT 回调透传；Slice 2/3 跨端只读卡片与叠层） | **零触碰**（**本刀零 UI**，不改 `packages/studio_editor_ui/` 任何文件） |
| **跨端** | Batch 4 纯 Dart 底层（`studio_hw_codec_ports` `fromJson`/能力通告 + `studio_peer_ui` `ComputeCapabilityRouter`） | **零触碰**（不改 `studio_hw_codec_ports` / `studio_peer_ui` / `studio_peer_io` / `TrimPlanner` / XD10） |
| **音频** | 音频与预览线下一批规划（`prepare/poll/dispatch`、`SetAudioTrackState`、Limiter、VoiceClone） | **零触碰**（不改音频包与节目音轨求值，转场不修改音频 PCM） |

### 1.4 本刀对象选择（G8）与方案比较

在 `73b3cdda` 中，`packages/` 与 `native/` 均无任何 `dipToColor` / `dip_to_color` 实现；G7 规划 §1.3 明确将 `dip-to-color`（叠黑 / 闪黑 / 叠白 / 闪白 / 纯色过渡）列为真实剩余 `BOTH_REFUSE` 缺口。

**候选比较（按 `brainstorming` 评估 3 个候选缺口）：**

| 候选 | 产品价值（剪映 / Adobe 对齐） | 边界清晰度与风险 | 结论 |
| --- | --- | --- | --- |
| **A. 纯色过渡转场 Dip-to-Color（`studio.fx/dipToColorTransition@1.0.0`）** | **极高**：剪映「叠黑 / 闪白 / 纯色过渡」、Adobe Premiere Pro「Dip to Black / Dip to White」是仅次于 Cross Dissolve 的 Top-5 高频剪辑转场 | **极清**：沿用 luma wipe / push / slide / wipe 的 sequence 效果插件先例；两段式场景线性（scene-linear BT.709）混合，无几何锯齿；零 schema/UI 改动 | **选定（G8）** |
| B. 多轨视频混合模式（multiply / screen / overlay） | 中高 | `design.md` §4.7 明确时间线视频轨无 `blendMode` 字段，且需先审轨道级语义，范围更大 | 延后 |
| C. 圆形虹膜擦除（iris / circle wipe） | 中 | 相对 Dip-to-Color 剪辑使用频率低，且需额外定义圆心/宽高比椭圆或正圆与像素抗锯齿规则 | 延后 |

**存储方案比较：**

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| 1. 扩展 `Transition.kind` = `dipToColor` | 改 `schemas/project.schema.json` | 字段名直观 | 破坏 schema `kind` 枚举与 `additionalProperties: false`，触发 `user_version=9` 风险 | **否** |
| **2. Sequence 效果插件 `studio.fx/dipToColorTransition@1.0.0`（推荐）** | 完全沿用 G5 push / G6 slide / G7 wipe 先例 | 不改 schema / `user_version=9`；命令、准入、指纹、多轨副本与 native 管线全部有现网验证模式 | 存储上位于 `effects[]` 而非 `transitions[]`，文档须写清 | **采用** |
| 3. FFmpeg `xfade=fadeblack/fadewhite` | 导出滤镜图 | 写法短 | 违反 `design.md` §4.5，且监视器无法共用同一合成器 | **否** |
| 4. 借用 `render_dissolve_frame` 冒充 | 省 C++ | — | **光学与视觉语义完全错误**（dissolve 中点是 50% A + 50% B，绝不是纯目标色） | **否** |

---

## 2. 数据契约、编辑代数、准入与双向互斥

### 2.1 常量与封闭参数（新增 `packages/studio_document/lib/dip_to_color_transition.dart`，纯 Dart 零 `dart:io`）

| 符号 | 值 |
| --- | --- |
| `dipToColorTransitionEffectType` | `'studio.fx/dipToColorTransition'` |
| `dipToColorTransitionPluginVersion` | `'1.0.0'` |
| `dipToColorTransitionRequiredFeature` | `'studio.craft.dip-to-color-transition.v1'` |
| `dipToColorBlackRgb` | `const [0, 0, 0]`（默认：黑场过渡 / Dip to Black） |
| `dipToColorWhiteRgb` | `const [255, 255, 255]`（白场过渡 / Dip to White） |
| `dipToColorDefaultRgb` | `dipToColorBlackRgb` |
| `dipToColorTransitionCpuReferenceEnabled` | `true` |

**封闭参数集合**（严格 8 键，多键、缺键或类型非法一律抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE')`）：

- `sequenceId`：非空 `String`
- `trackId`：非空 `String`
- `leftClipId`：非空 `String`
- `rightClipId`：非空 `String`
- `cut`：有理时间 `Q` JSON（`{'n': ..., 'd': ...}`）
- `before`：有理时间 `Q` JSON
- `after`：有理时间 `Q` JSON
- `colorRgb`：长度为 3 的 `List`，每个分量必须是 JSON 整数 `int` 且满足 `0 <= c <= 255`（**严格拒绝** `bool`、`double`、非有限数、长度 ≠ 3 或越界值，避免浮点 JSON 序列化漂移导致指纹/no-op 不稳定；代表 BT.709 编码域 8-bit RGB，与 `studio_media.cpp` 的 `linear_lut[256]` 一一对应）。

**禁止出现** `direction`、`softness`、`feather`、`easing`、`midpoint`、`holdFrames`、`audioMix` 等未核准扩展键。

### 2.2 进度与两段式权重（纯 Dart 数学函数）

- **进度**（与 luma wipe / push / slide / wipe 完全一致）：
  - `dipToColorTransitionProgress(Q time, Q cut, Q before, Q after) => lumaWipeProgress(time, cut, before, after)`
  - 公式：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`（精确有理数 `Q`）。
  - 端点：`t == cut - before` → `p == 0`；`t == cut + after` → `p == 1`；`t == cut` 且 `before == after` → `p == 1/2`。
- **两段式权重辅助** `DipToColorPhaseWeights dipToColorPhaseWeights(double p)`（供纯 Dart 单测与文档对齐）：
  - `p <= 0.5`：`phase = 1`（左片段淡向纯色），`colorWeight = 2 * p ∈ [0, 1]`，`leftWeight = 1 - colorWeight`，`rightWeight = 0`。
  - `p > 0.5`：`phase = 2`（纯色淡向右片段），`rightWeight = 2 * (p - 0.5) ∈ (0, 1]`，`colorWeight = 1 - rightWeight`，`leftWeight = 0`。
  - 精确中点 `p == 0.5`：`leftWeight == 0`、`rightWeight == 0`、`colorWeight == 1`（100% 纯目标色）。

### 2.3 编辑代数（`packages/studio_document/lib/edit_algebra.dart`）

- 新增不可变操作类：
  - `SetDipToColorTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId, required Q cut, required Q before, required Q after, List<int> colorRgb = dipToColorDefaultRgb})`
  - `RemoveDipToColorTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId})`
- 规则完全对齐 `_wipeTransitionEdit`：
  - 校验 `colorRgb` 为 3 个 `0..255` 整数，非法抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 写入时把效果挂到 `sequences[0]`（`owner: {'kind': 'sequence', 'id': sequenceId}`），同步向 `requiredFeatures` 加入 `studio.craft.dip-to-color-transition.v1`；移除后若工程不再存在任何 `dipToColorTransition` 效果则摘除该 feature。
  - 同值重复写入为真 no-op（不递增序列版本）；正常变更递增序列版本，完整支持逆操作 / undo / redo / 快照。**不触碰 `field_invert.dart`。**

### 2.4 准入、S2 表面、指纹、资源闭包与多轨副本

1. **本地准入**（`packages/studio_document/lib/local_admission.dart`）：
   - 在已准入 sequence 效果白名单中加入 `isAdmittedSequenceDipToColorTransition(d, e)`；调用 `requireDipToColorTransitionProfile(d)`。
   - `requireDipToColorTransitionProfile(d)` 校验规则与 `requireWipeTransitionProfile` 逐项对齐：
     - `pluginVersion == '1.0.0'`；`owner == {'kind': 'sequence', 'id': seq['id']}`；`extensions` 空；`keyframes` 空。
     - `requireClosedDipToColorParameters(p)` 通过。
     - `left` / `right` / `track` 存在（缺则 `REF_NOT_FOUND`）；同轨相邻（`track['sequenceId'] == p['sequenceId']`、`left['trackId'] == track['id']`、`right['trackId'] == track['id']`、`leftEnd == cut == rightStart`，否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - `before >= 0`、`after >= 0`、`before + after > 0`；`cut` / `before` / `after` 按序列帧率 `Rounding.tiesToEven` 帧对齐（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 两侧 clip 均满足：`timeMap.kind == 'linear'` 且 `rate == 1`、`source.kind == 'asset'`、未挂 `studio.fx/speedCurve`（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 句柄校验复用 `lumaHandlesAvailable(left, right, before, after, assets)`（不足抛 `HANDLE_UNAVAILABLE`）。
     - 同轨转场窗口不可重叠（复用 `lumaWindowsOverlap`，重叠抛 `UNSUPPORTED_EDIT_TECHNIQUE`）。
2. **S2 表面**（`packages/studio_document/lib/s2_program_effects.dart`）：
   - `admitS2ProgramEffects` 新增可选参数 `bool hasDipToColorTransition = false`（保持向后兼容）。
   - `admitS2ProgramEffectsFromProjectJson` 识别 `{'studio.fx/dipToColorTransition', 'dipToColorTransition', 'dip_to_color_transition'}` 并将其归入 `hasDipToColorTransition`（独立于 `s2AdmittedEffectTypes`）。
   - `s2AdmittedTransitionKinds` **仍仅含** `{'dissolve'}`；`transitions[].kind` 为 `dipToColor` / `dip_to_color` / `wipe` / 其它均继续抛 `S2_TRANSITION_KIND_UNSUPPORTED`。
3. **定义指纹与资源闭包**：
   - `definition_fingerprint.dart`：按 push / slide / wipe 同类方式纳入 `requireDipToColorTransitionProfile` 挂钩（参数 `colorRgb` 与窗口进入指纹）。
   - `resource_closure.dart`：无新外部资源引用，仅依赖已有 `left` / `right` clip 资产，与 push / slide / wipe 一致。
4. **双向互斥**（预览与导出 **BOTH_REFUSE**，统一沿用现网拒绝码 `UNSUPPORTED_EDIT_TECHNIQUE`，不发明新码）：
   - 在 `dip_to_color_transition.dart`、`luma_wipe.dart`、`push_transition.dart`、`slide_transition.dart`、`wipe_transition.dart`、`speed_curve.dart` 六处双向登记互斥：
     - 同一对 `(leftClipId, rightClipId)` 上，`dipToColor` 与 `dissolve`（`transitions[]`）/ `lumaWipe` / `push` / `slide` / `wipe` / 另一 `dipToColor` 均互斥 → `UNSUPPORTED_EDIT_TECHNIQUE`。
     - 任一端 clip 挂 `studio.fx/speedCurve` 或 `rate != 1` / `piecewise` → `UNSUPPORTED_EDIT_TECHNIQUE`。
     - 奇数画布继续触发既有 `PROGRAM_FRAME_ODD_DIMENSION`。
5. **多轨副本**（`packages/studio_document/lib/s5_video_track_stack.dart`）：
   - 逐轨副本构建时，若 `dipToColorTransition` 的 `parameters['trackId']` 非当前保留轨，从该轨副本中移除；保留轨正常求值；不改变 `dissolve` 多轨既有行为。

---

## 3. Native / Dart 合成器管线与精确数学（`render_dip_to_color_frame`）

### 3.1 合成管线次序（单源真值，监视器与导出完全一致）

```
视频解码 A/B → 各自 opacity / transform2d / colorBasic / crop（scene-linear BT.709）
  → render_dip_to_color_frame（本刀，scene-linear BT.709 → RGBA → YUV420p BT.709 limited）
  → 多轨 source-over（若多轨）
  → 文件 LUT（S2，Dart apply，字幕前）
  → S4 字幕绘制（不被 dip-to-color 淡黑/淡白影响）
  → 尺寸 remap（缩小 / 放大 / 补黑边）→ 最终节目帧 YUV420p BT.709 limited
      ├── 出口 1：ProgramCompositorMonitor（预览显示）
      └── 出口 2：encodeS1ProgramFrameSequence（H.264 / ProRes / qp 0 编码）
```

### 3.2 Native 算法与配方协议（`native/studio_media/src/studio_media.cpp`）

- **能力位**：在 `capabilities` JSON 中新增 `{"dipToColorTransitionCpuV1", true}`；`packages/studio_media/lib/studio_media_io.dart` 校验 `secondary != null && capabilities['dipToColorTransitionCpuV1'] == true` 且与 `mixQ16`/`lumaWipe`/`push`/`slide`/`wipe` 严格互斥。
- **配方键**：
  - 单帧预览配方：`"dipToColor": {"p": {"n": "<int>", "d": <int>}, "colorRgb": [r, g, b]}`
  - 导出段配方：`"dipToColor": {"colorRgb": [r, g, b], "progress": [{"n": "<int>", "d": <int>}, ...]}`
  - C++ 解析 `parse_dip_to_color_transition(const J &v, const J *progress = nullptr)`：校验 `colorRgb` 为 3 个 `0..255` 整数，`p ∈ [0, 1]`；无 `secondary` 时若含 `"dipToColor"` 抛 `DISSOLVE_RECIPE_FIELDS`（并顺手补齐导出段无 `secondary` 分支漏判 `"wipe"` 的防御校验）；与 `mixQ16`/`mixFramesQ16`/`lumaWipe`/`push`/`slide`/`wipe` 共存抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
- **精确线性光求值 `render_dip_to_color_frame`**：
  1. 校验 `a && b && a->width == b->width && a->height == b->height`（否则抛 `DISSOLVE_SOURCE_MISMATCH`）。
  2. 端点短路（保证端点 0 漂移）：
     - `dip.p <= 0.0` → 直接调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta)` 返回；
     - `dip.p >= 1.0` → 直接调用 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb)` 返回。
  3. 计算目标色在场景线性空间中的三通道值 `dip_linear[3]`（**完全复用 `render_opacity_frame` 的 BT.709 逆 OETF**）：
     - 对 `c ∈ {0, 1, 2}`：`enc = dip.color_rgb[c] / 255.0f`；
     - `dip_linear[c] = (enc < 0.081f) ? (enc / 4.5f) : std::pow((enc + 0.099f) / 1.099f, 1.0f / 0.45f)`。
  4. 分段混合（仅捕获需要的一路线性缓冲，减少无谓内存与计算）：
     - **纯中点 `dip.p == 0.5`**：所有像素直接填 `rgba[at*4 + c] = dip.color_rgb[c]`、`rgba[at*4 + 3] = 255`（保证 `[0,0,0]` → BT.709 limited `Y=16, U=128, V=128`，`[255,255,255]` → `Y=235, U=128, V=128`，任意 RGB 精确还原零舍入误差）。
     - **前半段 `0 < dip.p < 0.5`**：调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left)`，令 `w = static_cast<float>(dip.p * 2.0)`，逐像素逐通道计算 `linear = (1.0f - w) * left[at*3 + c] + w * dip_linear[c]`，再按 BT.709 正向 OETF（`linear < 0.018f ? linear * 4.5f : 1.099f * std::pow(linear, 0.45f) - 0.099f`）量化到 `uint8_t`。
     - **后半段 `0.5 < dip.p < 1.0`**：调用 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right)`，令 `w = static_cast<float>((dip.p - 0.5) * 2.0)`，逐像素逐通道计算 `linear = (1.0f - w) * dip_linear[c] + w * right[at*3 + c]`，再按同一 BT.709 正向 OETF 量化到 `uint8_t`。
  5. 通过与 `render_dissolve_frame` / `render_wipe_frame` 相同的 `SwsContext`（`AV_PIX_FMT_RGBA → AV_PIX_FMT_YUV420P`，`SWS_CS_ITU709` full→limited）输出到 `dst`。
  - **为何不走 `render_dissolve_frame`**：`dissolve` 是 `(1-p)*A + p*B`，中点永远混合 A 与 B；`dipToColor` 前半段仅混合 A 与 `dipColor`、中点纯 `dipColor`、后半段仅混合 `dipColor` 与 B，两者在几何与光学上完全正交。

---

## 4. 文件触及清单（编码阶段）

| 文件 | 变更内容 |
| --- | --- |
| 新增 `packages/studio_document/lib/dip_to_color_transition.dart` | 常量、封闭参数校验、`dipToColorTransitionProgress`、`dipToColorPhaseWeights`、`requireDipToColorTransitionProfile`、`DipToColorTransitionSample`（纯 Dart 零 `dart:io`） |
| `packages/studio_document/lib/studio_document.dart` | 导出 `dip_to_color_transition.dart` |
| `packages/studio_document/lib/edit_algebra.dart` | `SetDipToColorTransition` / `RemoveDipToColorTransition` 与逆操作/快照/no-op |
| `packages/studio_document/lib/local_admission.dart` | 准入白名单 + 调用 `requireDipToColorTransitionProfile` |
| `packages/studio_document/lib/s2_program_effects.dart` | `hasDipToColorTransition` 识别 |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoPoint.dipToColor`、采样与导出段配方生成 |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 逐轨副本移除非本轨 `dipToColorTransition` |
| `packages/studio_document/lib/definition_fingerprint.dart` | 纳入 `dipToColorTransition` profile 挂钩 |
| `packages/studio_document/lib/luma_wipe.dart` / `push_transition.dart` / `slide_transition.dart` / `wipe_transition.dart` / `speed_curve.dart` | 双向互斥表加入 `isDipToColorTransitionEffect` |
| `packages/studio_media/lib/studio_media_io.dart` | 传递 `dipToColor` 配方与校验 `dipToColorTransitionCpuV1` 能力位 |
| `packages/studio_sdk/lib/studio_sdk.dart` | 透传 `dipToColor` 配方至 native 预览与导出段 |
| `native/studio_media/src/studio_media.cpp` | `DipToColorTransition`、`parse_dip_to_color_transition`、`render_dip_to_color_frame`、能力位 `dipToColorTransitionCpuV1` |
| 新增 3 份 Linux 测试文件 | 见 §5 |

**严禁触碰**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（任何 UI 文件）、`field_invert.dart`、S4 字幕绘制/ASS 导出、音频 `prepare/poll/dispatch` / `SetAudioTrackState` / Limiter / VoiceClone、跨端 `studio_hw_codec_ports` / `studio_peer_ui` / XD10。

---

## 5. TDD 分步任务与 Linux 验证矩阵

> 编码阶段严格遵循 `test-driven-development`（红→绿→重构）与 `verification-before-completion`：先写单测看红灯，再写最小实现至全绿，最后重新编译本工作区 `native/studio_media/build/libstudio_media.so` 并以 `STUDIO_MEDIA_LIBRARY` 指向新编库实跑全部 Linux 测试。

### 5.1 实施任务切分（编码期）

- **Task 1（纯 Dart 数学与模型）**：新增 `dip_to_color_transition.dart` + `packages/studio_document/test/preview_export_consistency/dip_to_color_transition_math_20261218_test.dart`（校验进度边界、两段式权重 `p ∈ {0, 0.25, 0.5, 0.75, 1}`、封闭参数与 `colorRgb` 非法值拒绝）。
- **Task 2（编辑代数、准入、S2、指纹、多轨与双向互斥）**：改 `edit_algebra.dart` / `local_admission.dart` / `s2_program_effects.dart` / `definition_fingerprint.dart` / `s5_video_track_stack.dart` / 五份互斥文件 + `packages/studio_sdk/test/preview_export_consistency/dip_to_color_transition_admit_edit_20261218_test.dart`。
- **Task 3（`TimelineVideoGraph` + `studio_media_io` + `studio_sdk` + Native `render_dip_to_color_frame`）**：实现 C++ 节点与能力位，重编 `libstudio_media.so`，新增 `packages/studio_sdk/test/preview_export_consistency/dip_to_color_transition_compositor_20261218_test.dart` 跑完下方全量矩阵。

### 5.2 Linux 验证矩阵（全部须在编码完成后实跑通过）

前提：`STUDIO_MEDIA_LIBRARY` 指向本工作区重编的 `libstudio_media.so`；字幕用例显式传入 `STUDIO_CAPTION_FONT`；无字体仍诚实拒 `S1_CAPTIONS_UNSUPPORTED`。

| # | 验证项与硬断言 |
| --- | --- |
| 1 | **三种色值（黑 `[0,0,0]` / 白 `[255,255,255]` / 自定义色如 `[32,128,224]`）× 窗口关键交付帧（`p=0, 0.25, 0.5, 0.75, 1`）**：监视器最终 YUV420→`preview_pixels(max_long_edge=0)` 与 `encodeS1` `preEncoderSamples` 同转换后 **0 差** |
| 2 | 同批帧 libx264 `-qp 0` 编解码后 Y/U/V 与预编码 **0/0/0** |
| 3 | **光学/像素语义**：`p=0` 逐字节等于无转场左片段；窗口结束后逐字节等于右片段；中点 `p=0.5` 黑场帧全画布 BT.709 limited `Y=16, U=128, V=128`、白场帧 `Y=235, U=128, V=128`；`p=0.25` 仅受左片段与目标色影响（改右片段像素不影响 `p=0.25` 输出）；`p=0.75` 仅受右片段与目标色影响 |
| 4 | **防回归 / 防冒充硬条件**：同一工程中点帧，`dipToColor(black)` ≠ `dipToColor(white)` ≠ `dissolve` ≠ `push` ≠ `slide` ≠ `wipe`（两两均不得逐字节相同） |
| 5 | **dipToColor + 文件 LUT**：LUT 在 dipToColor 之后整体生效（黑场/白场中点帧受 LUT 映射），双出口 **0 差** |
| 6 | **dipToColor + S4 字幕**：有字体时字幕位于 dipToColor 之后（中点纯黑/纯白底上仍清晰绘出字幕），双出口 **0 差**；无字体仍诚实拒 `S1_CAPTIONS_UNSUPPORTED` |
| 7 | **dipToColor + 尺寸 remap（缩小 / 放大 / 补黑边）**：`postRemapPreEncoderSamples` 双出口一致且 `qp 0` **0/0/0** |
| 8 | **多轨叠加**：另一视频轨上的 `dipToColor` 不污染保留轨副本且正常 source-over 叠放，双出口 **0 差** |
| 9 | **双向拒绝与 BOTH_REFUSE**：`transitions.kind = "dipToColor"` → `S2_TRANSITION_KIND_UNSUPPORTED`；非法 `colorRgb`（长度≠3 / 越界 / 浮点 / bool）/ 参数不封闭 / 与 dissolve·luma·push·slide·wipe 双向冲突 / 挂 speedCurve 或 rate≠1 clip / handle 不足 → 预览与导出同拒（`UNSUPPORTED_EDIT_TECHNIQUE` 或 `HANDLE_UNAVAILABLE`） |
| 10 | **节目音轨不变性**：带 `dipToColor` 导出的节目音轨 PCM 与去掉 `dipToColor` 后 **逐样本完全相同** |
| 11 | **回归与静态检查**：G7 `wipe` / G6 `slide` / G5 `push` / `lumaWipe` / `dissolve` / G3 `speedCurve` 既有测试全绿；改动包 `dart analyze` 0 error / 0 warning |

默认 CRF23 有损残差仅作记录，不作通过条件。**不得**宣称预览与导出整体一致或六端真机通过。

---

## 6. 明确不做

- 不做其它转场（zoom、iris、circle open/close、smooth wipe 等）。
- 不做缓动曲线、可调中点偏移（`midpoint`）、纯色停留帧（`holdFrames`）、转场音频交叉淡化或 `audioMix`。
- 不重开音频片段淡化（G5）。
- **不做任何 UI 入口**（待四家审过、代码合入主线后再由 @美术设计 统一规划检查器接入）。
- 不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试。
- 不引入 FFmpeg `xfade`；不引入任何 `dart:io` 到纯 Dart 库；不做 Web wasm、六端真机、全量跨平台用例；不推送；不合入 `main`。

---

## 7. 请四位助手确认的点（四家互审清单）

1. **存储与准入（全员）**：是否同意采用方案 2（sequence 效果插件 `studio.fx/dipToColorTransition@1.0.0`，feature `studio.craft.dip-to-color-transition.v1`），不改 schema / `user_version=9`，`transitions.kind = "dipToColor"` 继续拒 `S2_TRANSITION_KIND_UNSUPPORTED`？
2. **参数与光学语义（全员）**：是否同意 `colorRgb` 为封闭 3 元 `0..255` 整数（默认 `[0,0,0]` 黑、内置 `[255,255,255]` 白），两段式 BT.709 场景线性混合（`p=0.5` 精确纯目标色、`p=0`/`p=1` 短路到 `render_opacity_frame`），并将验收 #4（中点帧与 dissolve/push/slide/wipe 均不得逐字节相同）设为防冒充硬条件？
3. **@字幕导出**：是否确认管线次序 `dipToColor → File LUT → S4 字幕`（字幕不被纯色过渡压黑/压白，无字体仍拒 `S1_CAPTIONS_UNSUPPORTED`），且与 Batch 2 Slice 2（ASS 往返与 ASR 手改保护）零重叠？
4. **@音频**：是否确认 G8 仅作用于双视频片段切点画面、不重开 G5 音频片段淡化、不改 `prepare/poll/dispatch` / `SetAudioTrackState` / Limiter / VoiceClone，并以验收 #10（节目音轨 PCM 逐样本不变）兜底？
5. **@美术设计**：是否确认本刀 **零 UI 改动**，与 UI Batch 2（G6 `slide` 检查器、File LUT 透传、跨端只读面板）彻底零文件冲突？
6. **@跨端**：是否确认 `packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`，仅声明 Linux 本地实测、不宣称六端真机验收，且与 Batch 4（`studio_hw_codec_ports` / `studio_peer_ui`）零冲突？

---

## 8. 自审清单

| 检查项 | 核查结果 |
| --- | --- |
| 是否把已合入 `73b3cdda` 的 G1–G7 / File LUT / 多轨 / S3 / S4 / 队友已合入切片重列为待做缺口？ | **否**（§1.1 已核对） |
| 是否与四位队友在途工作（字幕 Slice 2、美术 UI Batch 2、跨端 Batch 4、音频下一批）重叠？ | **否**（§1.3 + 零 UI） |
| 是否重开音频片段淡化（G5）或修改 schema / `user_version=9` / `LICENSE.core` / `remainingAcceptance` / 冻结测试？ | **否**（§1.2 / §4 / §6） |
| 所有接口名、符号、拒绝码、C++ 配方键是否均已对照 `73b3cdda` 实码核实？ | **是**（已核对 `wipe_transition.dart`、`s2_program_effects.dart`、`studio_media_io.dart`、`studio_media.cpp`） |
| 是否存在 `TBD` / `TODO` / 模糊占位符？ | **无** |
| 是否诚实保持「仅 Linux 验证、未宣称整体一致或六端通过」口径？ | **是**（文首 + §5.2） |

---

## 9. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `dip-to-color-transition-compositor-plan-20261218.md` | 全文新增 | 无 | 基于 `73b3cdda` 只读盘点选定 G8 纯色过渡转场（`studio.fx/dipToColorTransition@1.0.0`）进入同一节目合成器；明确 3 元整数 `colorRgb`、两段式 BT.709 场景线性混合、双向互斥、管线次序与 Linux 11 项验收矩阵；纯文档零产品代码、零 UI、未推送 | 持续推进时间线预览↔导出一致性；遵循四步流程 Stage 1，送四家互审 |
