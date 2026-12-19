# PEC G44 纯文档规划 R1：无 mask 叠化窗口内可解码透明静帧腿的静帧 alpha 保留（预览 == 导出）（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅（跨端 / 美术设计 / 音频 / 字幕导出）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**8fa0d635**（feat/studio-foundation-20261125，已合入 XD10 Batch 39）。规划工作区 /workspace/studio-pec-g44-plan-20261219，分支 jiujiu/pec-g44-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **8fa0d635** 实码为准，编码时按符号名重新定位。PEC G43 编码 e723f909 尚未合入本基线，本文对 G43 的引用均为「待合入」口径。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口来源

PEC G43 编码 R2 §6.2 透明披露：G43 S6「全 255 不 invert mask == 同静帧无 mask 叠化」在窗外帧 f2 / f28 为 maxChannelDiff = 0，窗内 f15 为 leg=0 160、leg=1 60，原因是既有**无 mask 叠化路径在窗内丢弃透明静帧 alpha**。G43 保持 mask 路径正确的 alpha 保留，并把「无 mask 叠化窗内透明静帧 alpha 保留」拆为后续独立切片，即本刀 G44。

---

## 1. 已核验根因（8fa0d635 实码，纯 Dart SDK 修复即可，无需改 C++）

| 位置 | 现状 |
| --- | --- |
| packages/studio_sdk/lib/studio_sdk.dart:3015–3020 | 先调用 `_applyStillAlphaIfAny`。 |
| packages/studio_document/lib/s5_still_image_alpha.dart:34（G27 `stillImageAlphaEligible`）、:128（G28 `stillImageAlphaMaskEligible`） | `inTransitionWindow` 为 true 时返回 false。 |
| packages/studio_document/lib/s5_still_alpha_effects.dart:39（G33） | `inTransitionWindow` 为 true 时返回 false。 |
| packages/studio_sdk/lib/studio_sdk.dart:3021–3025 | 再调用 `_applyClipMaskIfAny`（定义于 :1688）。 |
| studio_sdk.dart:1705 | `point.secondary != null` 进入转场分支。 |
| **studio_sdk.dart:1712–1715** | 两腿 mask 状态均为 `none` 时**直接 `return frame`**，即原样返回原生渲染帧。（任务说明中写作 :1716–1720，8fa0d635 实码为 :1712–1715，以实码为准。） |
| native/studio_media/src/studio_media.cpp:1721 → `ensure_yuv420p_bt709_limited` :1448 → `render_dissolve_frame` :646，:663 | 静帧解码后转 YUV420P，alpha 丢失；`render_dissolve_frame` 输出 `rgba[at*4+3]=255`。因此无 mask 叠化窗内帧把透明静帧当作不透明处理。 |
| studio_sdk.dart:1740–1741 → `_composeMaskedDissolveLegs` :2496 → `_sampleIsolatedTransitionLeg` :2570 | 任一腿有 mask 时走隔离腿采样：隔离腿文档去掉转场，G27 / G28 / G33 静帧 alpha 路径恢复生效，**保留静帧 alpha**。 |

结论：缺陷位于 Dart 层「无 mask 时跳过隔离腿」的分支选择，而非原生算法本身。把符合条件的无 mask 叠化改走已有的 `_composeMaskedDissolveLegs` 即可，**零 C++ 改动**。

---

## 2. 探针实证（云端 Linux CPU 本机，8fa0d635）

探针：临时文件 packages/studio_sdk/test/preview_export_consistency/zz_g44_probe_test.dart（未跟踪）。修正第 826 行字面量 `\$` 笔误，并补修同文件另外两处同类笔误（像素字符串 `px` 中的 `\$`，原样输出未插值），为两腿共用同一静帧 PNG 补上 blob 去重（否则 `_makeStill` 报 DUPLICATE_BLOB），并补充多轨底轨、多轨上层轨的「全 255 mask vs 无 mask」对照。运行后已删除，`git diff` 对已跟踪文件为空。日志：/workspace/pec-g44-probe-run3.log、/workspace/pec-g44-probe-run4.log（最终 +1 All tests passed）。

对照口径：同一静帧 + 全 255 不 invert 恒等 mask（保留 alpha 的正确参照）vs 同静帧无 mask；每路均核对合成器预览 / 真实 exportVideo preEncoderRgbaDiagnostic / w.previewTimelineAt 三路。透明静帧为 G27 子集 RGBA PNG（左半 alpha 0，颜色 [230, 40, 60]）。采样点：T = 画布左侧 x=0.25（静帧透明半），O = 右侧 x=0.75（静帧不透明半），y = 中线。

| 组合 | f2（窗外） | f12 | f15 | f18 | f28（窗外） | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| 单轨叠化，左腿（leg0）透明静帧，无效果 | 0 | 204 | **160** | 97 | 0 | 窗内丢 alpha：f15 mask T=[0, 72, 0, 255]（透出另一腿绿）/ O=[162, 80, 37, 255]；无 mask T=O=[160, 79, 34, 255] |
| 单轨叠化，右腿（leg1）透明静帧，无效果 | 0 | 22 | **60** | 122 | 0 | 窗内丢 alpha：f15 mask T=[180, 12, 0, 255] / O=[243, 32, 37, 255]；无 mask T=O=[240, 30, 33, 255] |
| 单轨叠化，两腿均为透明静帧 | 0 | 228 | **228** | 228 | 0 | 窗内丢 alpha：f15 mask T=[0, 0, 0, 255] / O=[230, 40, 60, 255]；无 mask T=O=[227, 38, 56, 255] |
| 左腿透明静帧 + 静态 opacity 0.5 | 0 | 142 | **111** | 64 | 0 | 窗内丢 alpha |
| 右腿透明静帧 + 静态 opacity 0.5 | 0 | 9 | **32** | 73 | 0 | 窗内丢 alpha |
| 左 / 右腿透明静帧 + crop left 0.25 | 0 | — | — | — | 0 | 无 mask 三路 NO_ERROR；mask 侧窗内三路 UNSUPPORTED_EDIT_TECHNIQUE、窗外导出 UNSUPPORTED_EDIT_TECHNIQUE（8fa0d635 尚无 G43），**本基线无法以 mask 侧作参照**，待 G43 合入后可对照 |
| 左腿不透明静帧（RGBA 全 255） | 0 | 2 | 2 | 2 | 0 | 两条路径窗内存在 1–2 级舍入差，**不能**把不透明静帧一并改道 |
| 右腿不透明静帧 | 0 | 1 | 2 | 2 | 0 | 同上 |
| 多轨底轨叠化 + 上层 PiP，底轨左腿透明静帧 | 0 | 205 | **160** | 97 | 0 | 窗内丢 alpha，与单轨同量级 |
| 多轨底轨叠化 + 上层 PiP，底轨右腿透明静帧 | 0 | 22 | **60** | 122 | 0 | 窗内丢 alpha，与单轨同量级 |
| 多轨上层轨叠化，上层左 / 右腿透明静帧 | 0 | 0 | 0 | 0 | 0 | **已保留 alpha**（上层轨经隔离腿 / coverage 路径），不是缺口，回归逐字节 |
| 单轨 wipe，左 / 右腿透明静帧，无 mask | HANDLE_UNAVAILABLE ×3 路 | — | HANDLE_UNAVAILABLE ×3 路 | — | HANDLE_UNAVAILABLE ×3 路 | 维持原错误码 |

所有成功组合中，预览 == 导出 == previewTimelineAt 三路错误码一致，且合成器预览 == 导出逐字节（探针 `bothSides` 断言）。也就是说，无 mask 路径是**预览与导出一致地一起错**：两侧都丢 alpha。本刀修的是与正确 alpha 语义（mask 路径、窗外帧、上层轨）的一致性，不是预览 / 导出之间的分歧。

---

## 3. 设计方案

### 3.1 方案 A（推荐）

在 `_applyClipMaskIfAny` 转场分支的无 mask 早返回处（studio_sdk.dart:1712–1715）增加条件：

- 仅当 `isCrossDissolvePoint(point)` 且 `time != null`；
- 且**该叠化属于底轨渲染**（单轨，或多轨中的底轨；多轨上层轨不改，见 §2 实证）；
- 且至少一腿是**可判定且含透明像素的可解码静帧**（沿用 G27 / G29 / G31 解码子集与既有透明度判定 `decodeStillAlphaPng` / `_isOpaqueNoTrnsPng`）；
- 满足时改为 `return _composeMaskedDissolveLegs(...)`（:2496），由隔离腿逐腿渲染（无 mask 腿按 G27 / G33 静帧 alpha 渲染），再按既有 `layerCoverage` 分支合成；
- 不满足时保持现状 `return frame`，逐字节不变。

透明度无法判定（缺少 `originalBlobHash`、解码失败、损坏 PNG）时不改道，保持现状路径与现状错误码，不新增放行。

多轨范围（依探针）：**底轨叠化纳入**（丢 alpha，f15 160 / 60）；**上层轨叠化不纳入**（已保留 alpha，全帧 maxChannelDiff = 0），实现上必须保证上层轨输出逐字节不变。

### 3.2 备选方案与不选理由

| 方案 | 内容 | 不选理由 |
| --- | --- | --- |
| B | 修改 C++ `render_dissolve_frame` 保留并输出 alpha | 需改原生与 FFI、重建各端库；原生叠化在线性光 YUV 路径上，alpha 语义牵连所有转场；与既有「Dart 隔离腿保留静帧 alpha」设计重复 |
| C | 放开 s5_still_image_alpha.dart / s5_still_alpha_effects.dart 的 `inTransitionWindow` 守卫 | 这些判定作用于原生已丢 alpha 的合成帧，帧上已无静帧 alpha 可恢复；且改 studio_document |
| D | 给无 mask 腿在内部合成时虚拟附加全 255 mask | 隐式改写文档语义，容易误触 G37 / G43 的 g34Effects 守卫与关键帧判定，边界难以论证 |
| E | 所有无 mask 叠化一律改走隔离腿 | 不透明静帧窗内两条路径有 1–2 级差（§2），视频叠化也会改变既有像素，破坏回归逐字节 |

---

## 4. 非目标与 fail-closed 边界

- 转场中的 `g38TransformEffects`（非恒等 mask.transform + 效果）不在本刀，留给后续 G45。
- 非叠化转场（wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）静帧腿维持 HANDLE_UNAVAILABLE。
- mask / 效果关键帧、无法判定透明度的静帧、损坏静帧：维持现状与原错误码。
- 不透明静帧、视频腿的无 mask 叠化：不改道，逐字节不变。
- 多轨上层轨叠化：逐字节不变。
- 零 studio_document 改动；零 docs/implementation/ 改动；零 schema v9、LICENSE.core、UI、studio_peer_ui / studio_peer_io、字幕域、音频域、C++/FFI、冻结测试改动。
- 不改公开 API，不新增依赖。

---

## 5. 既有测试迁移审计（8fa0d635）

| 测试 | 发现 | 迁移 |
| --- | --- | --- |
| G27 SDK g27_still_image_alpha_preview_export_20261219_test.dart；文档 g27_still_image_alpha_20261219_test.dart | SDK 文件无 SetDissolve / transition 用例；文档 D2 :111–150 只断言 `inTransitionWindow: true` 时资格为 false（文档层判定，本刀不改） | 0 |
| G29 g29_palette_16bit_still_alpha_preview_export_20261219_test.dart、g29_palette_16bit_png_decoder_20261219_test.dart | 无转场 / 叠化用例 | 0 |
| G31 g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart、g31_png_trns_colorkey_decoder_20261219_test.dart | 无转场 / 叠化用例 | 0 |
| G33 g33_still_alpha_effects_preview_export_20261219_test.dart S8 :1025–1066 | 「Transition window transparent still + effect」只断言 `trEc == trPc`，成功时再断言 preview == export，**未锁定像素值** | 0 |
| G35 g35_still_alpha_mask_effects_preview_export_20261219_test.dart S7 :938–960 | 转场用例带 mask（透明静帧 + mask + scale），只断言两侧同码；S6 :800 的 no-mask 对照在非转场 | 0 |
| G37 g37_transition_clip_mask_effects_preview_export_20261219_test.dart | S7 :921–941 透明静帧用例带 mask + scaleHalf；「Regression: no-mask dissolve」:1024–1027 为纯视频叠化，只断言 preview == export | 0 |
| G42 g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart S7 :954–985 | 转场用例带非恒等 mask.transform，断言拒绝；S6 :908 no-mask 对照在非转场 | 0 |

**结论：所列 G27 / G29 / G31 / G33 / G35 / G37 / G42 非冻结测试中，没有锁定无 mask 叠化丢 alpha 旧像素值的断言，预计 0 处迁移。** 补充扫描其他含 SetDissolve 且含透明静帧的 SDK 测试（G32 S8 为 wipe；G39 / G41 S7 透明静帧用例带非恒等 mask.transform 并断言拒绝），未发现锁定该旧像素的断言。编码阶段 RED / GREEN 时仍须全量回归确认；若发现需迁移处，按 §3.8 规则逐条列出 file:line 并送审。

G43 衔接：G43 e723f909 合入后，G43 S6 中「无 mask 叠化窗内丢 alpha」的披露性断言（f15 mask 路径与无 mask 路径 maxChannelDiff > 0）将随 G44 失效，需在 G44 中迁移为 f2 / f15 / f28 全部 maxChannelDiff == 0；若 G44 编码时 G43 尚未合入，则在 G43 合入后的跟进提交中迁移并如实记录。

---

## 6. 先红后绿 TDD 矩阵

RED：先落盘下列测试并运行，确认因窗内 alpha 丢失（maxChannelDiff > 0）而失败，再实现。

### 6.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g44_no_mask_dissolve_transparent_still_alpha_20261219_test.dart，零 studio_document 改动，锁定既有文档语义）

| 编号 | 断言 |
| --- | --- |
| D1 | 单轨叠化工程，左腿透明静帧、无 mask：文档可正常构造与往返，腿 clip 无 mask 效果 |
| D2 | `stillImageAlphaEligible` / `stillImageAlphaMaskEligible` / G33 资格判定在 `inTransitionWindow: true` 时仍为 false（文档层不变） |
| D3 | `projectJsonWithIsolatedTransitionLeg` 生成的隔离腿文档去掉转场，腿 clip 的静帧资产与静态效果保持不变 |
| D4 | 右腿透明静帧、两腿均为透明静帧的工程同样可构造与往返 |
| D5 | `isCrossDissolvePoint` 对叠化为 true，对 wipe 等非叠化为 false |

### 6.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g44_no_mask_dissolve_transparent_still_alpha_preview_export_20261219_test.dart；预览取合成器帧与 w.previewTimelineAt，导出取真实 exportVideo preEncoderRgbaDiagnostic；--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨叠化，左腿透明 RGBA 静帧、无 mask、无效果：三路 NO_ERROR 且 preview == export；与同静帧 + 全 255 不 invert mask 在 f2 / f12 / f15 / f18 / f28 全部 maxChannelDiff == 0（RED：f15 160） |
| S2 | 右腿透明静帧、无 mask：同上（RED：f15 60） |
| S3 | 两腿均为透明静帧、无 mask：同上（RED：f15 228） |
| S4 | 静态效果：透明静帧 + 静态 opacity 0.5（RED：左腿 f15 111、右腿 f15 32）；+ crop left 0.25 / colorBasic / transform2d：三路一致，且在 G43 已合入的基线上与全 255 mask 同效果对照 maxChannelDiff == 0；G29 调色板 + tRNS / 16 位、G31 tRNS 透明静帧同样保留 alpha |
| S5 | 像素断言：窗内 f15 静帧透明半（T）与不透明半（O）像素不同，T 显示另一腿颜色（左腿 f15 T≈[0, 72, 0, 255]）；alpha 通道恒为 255 |
| S6 | 不变量：不透明静帧无 mask 叠化与 8fa0d635 基线逐字节一致；纯视频无 mask 叠化逐字节一致；多轨上层轨叠化透明静帧腿逐字节一致；多轨底轨叠化透明静帧腿与底轨全 255 mask 对照 f2 / f15 / f28 maxChannelDiff == 0（RED：f15 160 / 60） |
| S7 | fail-closed：wipe 透明静帧腿维持 HANDLE_UNAVAILABLE 且三路同码；非恒等 mask.transform（± 效果）转场腿维持拒绝；mask / 效果关键帧、无法判定透明度静帧、损坏静帧维持现状与原错误码；G33 / G35 / G37 / G39 / G40 / G41 / G42（及已合入时的 G43）回归 |
| S8 | 节目音频 PCM：有 / 无叠化透明静帧（无 mask）逐字节一致 |

---

## 7. 变更记录（R1）与诚实边界声明

- **R1（2026-12-19）**：基于 8fa0d635 实码与云端 Linux CPU 探针编写。核验根因为 studio_sdk.dart:1712–1715 无 mask 早返回 + 原生叠化丢 alpha（studio_media.cpp:1721 / :1448 / :646 / :663），纯 Dart 改道 `_composeMaskedDissolveLegs` 即可。探针确认：单轨左 / 右 / 两腿、opacity 0.5、多轨底轨均在窗内丢 alpha；多轨上层轨已保留 alpha；不透明静帧两路径有 1–2 级差，须限定为可解码透明静帧；wipe 维持 HANDLE_UNAVAILABLE。既有测试迁移审计 0 处。临时探针文件已在提交前删除。
- 编码完成后在本文档追加 R2 实证记录（RED / GREEN 输出、回归结果、迁移前后差异）。
- **诚实边界**：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍然不一致**（`previewExportConsistent` 维持 false）；不宣称六端真机、付费接口或商店发行验收。

---

## 8. R2 编码实现与云端 Linux CPU 实证记录（2026-12-19 Asia/Shanghai）

> **编码工作区**：`/workspace/studio-pec-g44-code-20261219`
> **分支**：`jiujiu/pec-g44-no-mask-dissolve-transparent-still-alpha-code-20261219`（基于最新主线 **`04ffef44`**，已含 PEC G43 `e723f909` 与 UI Batch 42 `59fe7f20`；`remote.origin.pushurl = DISABLED`，未推送）

### 8.1 实现摘要（方案 A，纯 Dart SDK 外科手术式改道）

- `packages/studio_sdk/lib/studio_sdk.dart`：
  - 在 `_applyClipMaskIfAny` 的无 mask 早返回处（`leftState == none && rightState == none`）增加 PEC G44 条件：仅当 `isCrossDissolvePoint(point) && time != null` 且至少一腿满足 `_isDecodableTransparentStillTransitionLeg`（G27 / G29 / G31 `decodeStillAlphaPng` 非空且 `hasTransparency == true`）时，跳过早返回并复用既有 `_composeMaskedDissolveLegs`；
  - 覆盖单轨与多轨底轨叠化（多轨上层轨叠化已由 `S1NativeCpuFrameSource` 预先拆分为 `point.secondary == null` 的隔离腿，保持逐字节不变）；
  - 不透明静帧、纯视频、非叠化（如 `wipe`）、无法判定透明度或损坏 PNG 均返回 `false`，保持原路径与原错误码不变。
- `packages/studio_sdk/test/preview_export_consistency/g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart`：
  - 按 §5「G43 衔接」将 G43 S6 中窗内 `f15` 的旧缺口披露性断言迁移为 `expect(d, 0)` 与 `expect(noMaskHalves, maskedHalves)`（实测 `leg=0` 与 `leg=1` 均由 `160/60` 收敛至 `maxChannelDiff = 0`）。

### 8.2 严格先红后绿 TDD 实证（云端 Linux CPU 本机）

1. **RED（修改 `studio_sdk.dart` 之前）**：
   - `packages/studio_document` G44 D1–D5：`5/5 All tests passed!`（`DOC_EXIT=0`，锁定文档层零改动语义）；
   - `packages/studio_sdk` G44 S1–S8（`dart test --concurrency=1 --timeout 2x`）：**`1 passed, 7 failed`（`RED_SDK_EXIT=1`）**，复现窗内透明静帧 alpha 丢失：
     - S1 左腿 `f12 maxChannelDiff=204`（预期 0）；
     - S2 右腿 `f12 maxChannelDiff=22`（预期 0）；
     - S3 两腿 `f12 maxChannelDiff=228`（预期 0）；
     - S4 静态 `opacity 0.5` 左腿 `f15 maxChannelDiff=111`（预期 0）；
     - S5 左腿 `f15 T=[160, 79, 34, 255] O=[160, 79, 34, 255]`（透明半丢 alpha 与不透明半同色）；
     - S6 多轨底轨左腿 `f15 maxChannelDiff=160`（预期 0）。
2. **GREEN（方案 A 落地后）**：
   - `dart analyze`（G44 文档测试、G44 SDK 测试、迁移后的 G43 SDK 测试）：均 **`No issues found!`**；`lib/studio_sdk.dart` 新增 0 问题；
   - `studio_document` G44 D1–D5：**`5/5 All tests passed!`**；
   - `studio_sdk` G44 S1–S8（`--concurrency=1 --timeout 2x`）：**`8/8 All tests passed!`**；
     - S1 / S2 / S3（左/右/两腿）`f2/f12/f15/f18/f28` 全部 `maxChannelDiff = 0`；
     - S4 `opacity 0.5`（`ratio = 0.50235`，`full=230 half=162`，仅施加一次）、`crop/color/scale`、`g29-plte/g29-16b/g31-ct0/g31-ct2` 全部 `maxChannelDiff = 0`；
     - S5 像素：左腿 `f15 T=[0, 72, 0, 255] O=[162, 80, 37, 255]`，两腿 `f15 T=[0, 0, 0, 255] O=[230, 40, 60, 255]`；
     - S6 不变量：不透明静帧 `f15 maxChannelDiff = 2`（维持原生路径）、纯视频通过、多轨上层轨 `maxChannelDiff = 0`、多轨底轨 `leg=0/1` `f2/f15/f28` 全部 `maxChannelDiff = 0`；
     - S7 fail-closed：`wipe` 三路 `HANDLE_UNAVAILABLE`、非恒等 `mask.transform` / 关键帧三路 `UNSUPPORTED_EDIT_TECHNIQUE`、损坏 PNG 三路 `FRAME_SIZE_LIMIT`；
     - S8 节目音频 PCM：`plain=768000 g44=768000` 逐字节一致。
3. **回归验证（`--concurrency=1 --timeout 2x`）**：
   - G43（含 §5 S6 迁移）：**`8/8 All tests passed!`**（S6 `leg=0 f15 maxChannelDiff=0`、`leg=1 f15 maxChannelDiff=0`）；
   - G35：**`8/8 All tests passed!`**；
   - G37：**`8/8 All tests passed!`**；
   - G42：**`8/8 All tests passed!`**。

### 8.3 边界与诚实口径核验

- 零触碰 `native/`、`packages/studio_document/lib/`、`studio_peer_ui` / `studio_peer_io`、`studio_editor_ui`、`schemas/`、`LICENSE.core`、`docs/implementation/` 与冻结测试（`DOCS_IMPL_HITS=0`）；
- 仅云端 Linux CPU 本机单测与静态分析口径；`previewExportConsistent` 整体仍维持 `false`。
