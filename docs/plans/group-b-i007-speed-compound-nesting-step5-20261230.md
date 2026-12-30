# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 5 — 恒速嵌套片段音频增益关键帧与音量淡入淡出投影（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
  - Step 3：`docs/plans/group-b-i007-speed-compound-nesting-step3-20261230-r2.md`（已落地 `4d03e307`）
  - Step 4：`docs/plans/group-b-i007-speed-compound-nesting-step4-20261230-r2.md`（已落地 `eea4d3e9`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `eea4d3e95c0e6d78c518775a7b6651bae2ace682`。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层音频包络合并投影、纯 Dart `mix48k` 48 kHz PCM 混音验证与 SDK 音频段构造均可在本机实测；不宣称原生解码/MP4 封装端到端验收。

---

## 一、现状核查（按 `eea4d3e9` 只读审计）

1. **恒速嵌套内带音量关键帧/淡入淡出被一刀切拒绝**：
   - `DOC/nest_render_projection.dart`（`:501-575`）对嵌套链路（父嵌套或子叶）中任意已启用的带关键帧 `gain` 效果统一抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED')`，且 `ResolvedNestedAudioContribution`（`:86-120`）与 `nestedAudioSegmentFields`（`:160-178`）仅输出静态 `gainDb`，不含 `automation` 字段。
   - 这导致剪映高频场景「将带音量关键帧或淡入淡出的音频打包为复合片段，或给恒速复合片段整体做音量淡入淡出」无法播放或导出。
2. **既有管线与测试约束**：
   - 音频段标准 `automation` 格式（`DOC/audio_mix_recipe.dart:75-139`）为 `{'points': [{'time': {'n': ..., 'd': ...}, 'db': double, 'interpolation': 'hold'|'linear'}]}`；`playTimeline`（`SDK/studio_sdk.dart:5694, 5734`）、`exportVideo`（`:6057, 6083`）与 `NativeProductShellProgramAudioEvaluator`（`SDK/product_shell_program_audio_evaluator.dart:194, 233`）全部直接展开 `nestedAudioSegmentFields` 并共用同一 `audio_pipeline` / `mix48k` 消费路径，无任何环节拒绝嵌套段携带 `automation`。
   - **关键 PEC 差异**：`DOC/audio_bus.dart:445-464`（`mix48k` 快路径）将静态 `gainDb` 振幅与 `automation` 振幅直接相乘且不钳位总和，而 `packages/studio_media/lib/audio_pipeline.dart:177-208`（DSP 路径）将二者 dB 相加后钳位至 `[-96.0, 12.0]`。因此，与 `officialClipGain`（`DOC/clip_gain.dart:180-207`）一致，**含关键帧的嵌套段必须以 `gainDb: 0.0` 输出，并将跨层相加且已钳位至 `[-96.0, 12.0]` 的包络放入 `automation`**，确保快路径与 DSP 路径 100% PEC 一致。
   - **既有 Step 2 测试兼容**：`DOCTEST/nle/compound/group_b_i007_step2_nest_render_projection_20261230_test.dart:689-765` 不带额外参数调用 `resolveNestedProgramAudioContributions(d)` 并断言 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`。沿用 Step 3 的 `allowOffscreenGroupOpacity = false` 兼容模式，本切片新增可选命名参数 `bool allowGainAutomation = false`（默认 `false` 保持 Step 2 测试零改动通过；SDK 播放、导出与产品壳音频评估器传 `allowGainAutomation: true`）。

---

## 二、范围与非目标

### 本切片范围（Step 5：恒速嵌套片段文档 `gain` 关键帧与跨层音量包络投影）
1. **向后兼容的开关 `allowGainAutomation = false`**：
   - `resolveNestedProgramAudioContributions(d, {Map<String, List<int>>? snapshotBytes, bool allowGainAutomation = false})` 与 `resolveNestedExportAssetRefs(d, {String? onlyNestClipId, Map<String, List<int>>? snapshotBytes, bool allowGainAutomation = false})` 新增可选参数 `allowGainAutomation`（默认 `false`）；
   - `allowGainAutomation == false` 时严格保持 Step 2 行为（有关键帧 `gain` 抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）；
   - `allowGainAutomation == true` 时放行恒速（线性正倍率）嵌套片段与子叶片段上的文档 `gain` 关键帧，并执行跨层 dB 相加、精确钳位与时间映射；
   - `playTimeline`（`SDK/studio_sdk.dart:5607`）、`exportVideo`（`:5983, 6092`）与 `NativeProductShellProgramAudioEvaluator`（`SDK/product_shell_program_audio_evaluator.dart:91`）均传入 `allowGainAutomation: true`。
2. **跨层增益包络合并、时间映射与精确钳位**：
   - `ResolvedNestedAudioContribution` 新增可选 `final Map<String, dynamic>? automation`（纯静态链路为 `null` 且保持原 `gainDb`；任一层含已启用关键帧 `gain` 时 `gainDb = 0.0`、`automation = {'points': [...]}`）；
   - `nestedAudioSegmentFields` 在 `c.automation != null` 时输出 `'automation': c.automation`；
   - **祖先倍率时间映射**：第 `k` 层片段自身 `gain` 关键帧处于该层 `clip-local` 时间；映射到输出段相对 `rootStart`（`clipStart`，`sourceAnchored: false`）的时间为 `tSeg = (layerClipStart + layerLocalTime - ovStartInLayerSeq) / ancestorRate`（只除以其**祖先**倍率乘积 `ancestorRate`，不除自身倍率；裁切窗口起止自动插值）；
   - **精确区间钳位与混合 `hold`/`linear`**：在所有层断点合并并严格升序排序后的每个子区间 `[t_i, t_{i+1}]` 内，若线性总和穿越 `-96.0` 或 `12.0` dB，在穿越点插入严格位于 `(t_i, t_{i+1})` 内的有理断点；若线性区间右端存在来自 `hold` 层的阶跃跳变（`leftLimit != rightLimit`），在 `t_{i+1} - 1/48000`（若 `> t_i`）插入 `hold` 辅助点，确保 48 kHz 采样网格上逐样本精确；
   - **关键帧校验**：复用 `DOC/clip_gain.dart` 的 `validatedGainPoints(e, clip)`（自动返回排序副本，校验 `<= 256`、`param == 'gainDb'`、`easing == null`、`hold`/`linear`、`-96..12`、`KEYFRAME_NOT_ON_SAMPLE`、唯一时间戳）；禁用 `gain`（`enabled == false`）贡献 `0 dB` 且不触发自动化；同一片段多条已启用 `gain` 按层内相加处理（不破坏既有静态双 gain 兼容）。

### 非目标（留给后续切片）
- 不放行嵌套音频变速曲线（`studio.fx/speedCurve`）、分段变速（`piecewise`）、倒放或零倍率（仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）。
- 不放行产品壳临时注入曲线 `_clipAudioGainCurvesByClipId`（仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`，并保持 Step 3 历史引脚快照隔离语义）。
- 不修改 `DOC/audio_bus.dart`、`DOC/audio_mix_recipe.dart`、`DOC/clip_gain.dart`、`packages/studio_media/**`、schema、`u3` 白名单或任何既有测试文件。
- 不翻转诚实门 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。

---

## 三、目标设计

### 3.1 `DOC/nest_render_projection.dart`
1. **数据扩展**：
   - `ResolvedNestedAudioContribution` 新增 `final Map<String, dynamic>? automation;`（默认 `null`）；
   - `nestedAudioSegmentFields` 对嵌套贡献在 `c.automation != null` 时写入 `'automation': c.automation`。
2. **层增益曲线模型 `_LayeredGainSpec`（私有）**：
   - 每进入一层嵌套或到达叶片段，收集该片段的 `gain` 效果：仍先检查 `d['_clipAudioGainCurvesByClipId'][clip['id']] != null`（有则拒）；禁用效果跳过；无关键帧效果累加为该层常量 `staticDb`；有关键帧效果在 `allowGainAutomation == false` 时抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`，在 `allowGainAutomation == true` 时调用 `validatedGainPoints(e, clip)`（已排序）并记录 `(points, layerClipStart, ovStartInLayerSeq, ancestorRate)`。
3. **跨层包络合成 `_composeNestedGainAutomation(List<_LayeredGainSpec> layers, Q rootDur)`**：
   - 若所有层均无关键帧 → 返回 `(gainDb: totalStaticDb.clamp(-96.0, 12.0), automation: null)`（与 Step 2 逐位一致）；
   - 否则收集断点集合 `T`：`Q.of(0)`、`rootDur`，及各层关键帧映射后满足 `0 < tSeg < rootDur` 的所有 `tSeg`，去重并严格升序排序；
   - 对每个子区间 `[t_i, t_{i+1}]`：计算总和在 `t_i+` 的右极限 `y0`、在 `t_{i+1}-` 的左极限 `y1` 及在 `t_{i+1}+` 的右极限 `yRight`；判断该区间是否全为 `hold`（或 `y0 == y1`）：
     - 若为线性区间且 `y0 != y1`：按序检查是否严格穿越 `-96.0` / `12.0`，计算交点比例 `r = (limit - y0) / (y1 - y0)`，以微秒/百万分比精度生成严格满足 `t_i < tCross < t_{i+1}` 的 `Q` 断点并记录钳位值 `limit`；
     - 若为线性区间且 `y1 != yRight`（右端存在 `hold` 跳变）：令 `tPre = t_{i+1} - Q(1, 48000)`，若 `tPre > lastEmittedTime` 则在 `tPre` 插入 `(db: clamp(y1), interpolation: 'hold')`；
   - 末尾补 `rootDur` 处断点 `(db: clamp(yEnd), interpolation: 'hold')`，并做最终严格递增时间校验，输出 `gainDb: 0.0` 与 `automation: {'points': [...]}`。
4. **`_validateAudioNestEffects` 与 `resolveNestedExportAssetRefs`**：
   - 均新增 `{bool allowGainAutomation = false}`，当 `allowGainAutomation == true` 时对已启用带关键帧 `gain` 改调 `validatedGainPoints(e, clip)` 校验而非拒绝；`studio.fx/speedCurve` 仍拒。

### 3.2 `SDK/studio_sdk.dart` & `SDK/product_shell_program_audio_evaluator.dart`
- 仅在以下 4 处显式传入 `allowGainAutomation: true`：
  1. `SDK/studio_sdk.dart:5607`（`playTimeline` 调用 `resolveNestedProgramAudioContributions`）；
  2. `SDK/studio_sdk.dart:5983`（`exportVideo` 调用 `resolveNestedProgramAudioContributions`）；
  3. `SDK/studio_sdk.dart:6092`（`exportVideo` 调用 `resolveNestedExportAssetRefs`）；
  4. `SDK/product_shell_program_audio_evaluator.dart:91`（`prepareProgramAudio` 调用 `resolveNestedProgramAudioContributions`）。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`
2. `packages/studio_sdk/lib/studio_sdk.dart`
3. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`
4. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step5_nest_audio_gain_automation_20261230_test.dart`（覆盖 T1–T5 与纯 Dart `mix48k` 混音校验）
5. 新增 `packages/studio_sdk/test/group_b_i007_step5_nest_audio_gain_sdk_20261230_test.dart`（覆盖 T6 SDK 评估器/导出叶/历史引脚自动化）

既有测试文件与 `audio_bus.dart` / `audio_mix_recipe.dart` / `clip_gain.dart` 一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T7）

- **T1（基础单层/多层淡入淡出与时间倍率映射）**：
  - 1× 嵌套内叶片段淡入（0s→-24 dB、2s→0 dB）产出 `gainDb == 0.0` 与精确 `automation`；
  - 2× 根嵌套（自身关键帧 0s→0 dB、1s→-6 dB）包裹叶片段（叶自身关键帧 0s→0 dB、2s→-6 dB）：验证根嵌套关键帧保持在 `1s`，叶关键帧按祖先倍率 `2` 映射到 `1s`，合并结果在 `0s` 为 `0 dB`、`1s` 为 `-12 dB`；
  - 验证乱序存储的关键帧与有序输入结果逐值一致；默认 `allowGainAutomation: false` 仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`。
- **T2（裁切窗口、混合 `hold`/`linear` 与精确限幅穿越）**：
  - 嵌套裁切取子序列 `[1s, 3s]` 中段，验证段起止边界准确插值、偏移归零至 `[0, 2s]`；
  - 混合 `hold`（0s→0 dB，1s→-6 dB）+ `linear`（0s→0 dB，1s→-12 dB）：验证在 `t = 0.5s` 精确为 `-6 dB`，在 `1s - 1/48000` 保持线性斜率（约 `-12 dB`），在 `1s` 精确跳至 `-18 dB`；
  - 限幅穿越：父 `+8 dB` 静态 + 子 `0s→0 dB` 到 `2s→+12 dB` 线性爬坡，验证在 `t = 0.666...s`（总和达 `+12 dB` 处）插入穿越断点且后续钳平在 `+12 dB`，绝不错误拉成 `0s→+8` 到 `2s→+12` 的单段斜线；负向穿越 `-96 dB` 同理。
- **T3（纯 Dart `mix48k` 48 kHz PCM 混音实测）**：将 `nestedAudioSegmentFields` 输出直接送入 `parseMixRecipe` / `mix48k`（`DOC/audio_bus.dart`），验证 1× 淡入、2× 跨层合成与 `+12 dB` 限幅穿越在对应采样点的 PCM 振幅与解析公式逐样本吻合（误差 `< 1e-4`）。
- **T4（历史引脚快照 + 校验拒绝边界）**：历史引脚快照内含增益关键帧在 `snapshotBytes != null && allowGainAutomation: true` 下正常投影且输入 `ProjectDocument` 哈希零变化；非法关键帧抛 `KEYFRAME_NOT_ON_SAMPLE` / `AUDIO_PARAMETER_RANGE` / `GAIN_KEYFRAME_LIMIT`；`speedCurve`、`piecewise`、`_clipAudioGainCurvesByClipId` 仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`；禁用 `gain` 贡献 `0 dB` 且不触发自动化。
- **T5（`resolveNestedExportAssetRefs` 与 `allowGainAutomation`）**：音频轨嵌套含关键帧 `gain` 在 `allowGainAutomation: false` 仍拒、在 `allowGainAutomation: true` 通过并产出正确导出叶。
- **T6（SDK 产品壳音频评估器与历史引脚集成）**：在 `SDKTEST` 验证 `NativeProductShellProgramAudioEvaluator`（含在线与历史引脚）对恒速嵌套增益关键帧不再抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`，并验证 `nestedAudioSegmentFields` 与 `audio_mix_recipe` 端到端对齐。
- **T7（全量回归、诚实门与静态检查）**：原样重跑 `packages/studio_document/test/nle/compound/`（含 Step 2 `:689-765` 既有测试零改动通过）、`packages/studio_document/test/preview_export_consistency/`、`packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step4_nest_keyframe_sdk_20261230_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`、`u3` 守卫（0 新增违规）；`flutter analyze` 5 文件 0 问题；`studio_document` 零 `dart:io`；诚实门保持不变。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读审计并起草规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生解码/MP4 封装端到端已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
