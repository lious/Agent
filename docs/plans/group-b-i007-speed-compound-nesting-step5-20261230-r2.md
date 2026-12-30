# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 5 — 恒速嵌套片段音频增益关键帧与音量淡入淡出投影（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2（已闭合四方 R1 全部必改项与非阻塞校准），待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
  - Step 3：`docs/plans/group-b-i007-speed-compound-nesting-step3-20261230-r2.md`（已落地 `4d03e307`）
  - Step 4：`docs/plans/group-b-i007-speed-compound-nesting-step4-20261230-r2.md`（已落地 `eea4d3e9`）
  - Step 5 R1：`docs/plans/group-b-i007-speed-compound-nesting-step5-20261230.md`（`a9eec55f`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `a9eec55f492884c58a536a9551f7ef160a22c0fd`（产品代码与 `eea4d3e95c0e6d78c518775a7b6651bae2ace682` 一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层音频包络合并投影、纯 Dart `mix48k` 48 kHz PCM 混音验证与 SDK 音频段构造均可在本机实测；不宣称原生解码/MP4 封装端到端验收。

---

## 一、R1 四方意见闭合对照表

1. **`hold` 跳变辅助点位置、求值与退化规则（音频 #1、字幕导出 #1、跨端 #1）**：
   - 不再使用固定 `t_{i+1} - 1/48000` 或写入右端左极限 `y1`；改为按该输出段 `rootStart` 对齐的全局 48 kHz 采样网格计算严格早于区间右端 `b` 的最后一个采样点：`tLastSampleRel = Q(ceil((rootStart + b) * 48000) - 1, 48000) - rootStart`；
   - 若 `a < tLastSampleRel < b`，在 `tPre = tLastSampleRel` 处写入**该点自身精确求值** `clamp(s(tPre))` 且出向标 `'hold'`（左端 `a` 出向标 `'linear'`）；
   - 若 `tLastSampleRel <= a`（`(a, b)` 内无任何 48 kHz 采样点），左端 `a` 出向直接退化为 `'hold'`，全 48 kHz 网格逐样本零误差；T2 补非 1× 倍率偏离网格与短于 1 采样区间的回归用例并写明精确期望值。
2. **逐点出向 `interpolation` 明确定义（音频 #2）**：
   - 对切割限幅穿越后的每个子区间 `[a, b]`：平台/`hold` 区间（`va == vb` 或区间内全部层均为 `hold`）左端 `a` 出向标 `'hold'`；非平台线性且无右端跳变（`vb == vRight`）左端 `a` 出向标 `'linear'`；非平台线性且有右端跳变按 #1 规则处理；末尾 `rootDur` 点标 `'hold'`。
3. **限幅穿越断点改用精确有理数 `Q` 并保序防碰撞（音频 #3、跨端 #3、字幕导出提醒）**：
   - 不再四舍五入到微秒；通过 IEEE-754 精确二进制有理化 `_rationalFromDouble(double x)` 计算 `rQ = _rationalFromDouble(limit - y0) / _rationalFromDouble(y1 - y0)`，得精确有理穿越点 `tCross = t_i + (t_{i+1} - t_i) * rQ`（满足严格 `t_i < tCross < t_{i+1}`）；
   - 同一子区间同时穿越 `-96.0` 与 `+12.0` 时按时间严格升序插入两个穿越点，切割出「钳平 `hold` → 线性 `linear` → 钳平 `hold`」三段；合并辅助点后做严格升序去重校验，彻底杜绝 `GAIN_TIME_ORDER`；T2 补紧邻断点的穿越用例。
4. **每层时间映射原点按单个输出音频段 `rootStart` 定义（音频 #4、跨端 #2）**：
   - 明确 `segStartInLayerSeq` 为「该单个输出叶段的 `contribution.rootStart` 逐层向下映射回第 `k` 层所在序列的时间」（根层 `segStartInLayerSeq_0 = leafRootStart`；子层 `segStartInLayerSeq_{k+1} = parentSrcStart + (segStartInLayerSeq_k - parentClipStart) * parentClipRate`），绝不取祖先自身重叠起点 `windowStartInSeq`；T1/T2 补「祖先带关键帧 + 子序列内晚启动/多段子叶」用例。
5. **非阻塞校准（音频/字幕导出/跨端提醒）**：
   - 补全 `resolveNestedProgramAudioContributions` 必填具名参数 `required bool includeEmbeddedAudioInProgramAudio`（`:1081`）；
   - 明确带关键帧的 `gain` 效果忽略 `parameters.gainDb`（与 `officialClipGain` 一致，`clip_gain.dart:189-206`）；
   - 明确单片段多条已启用 `gain` 保持 `_readStaticGainDbDirect`（`:557-573`）的既有累加语义；多层合并输出点数可超过 256（消费端无上限）；
   - T4 补测 `KEYFRAME_OUT_OF_RANGE`、`DUPLICATE_KEYFRAME` 及 `easing != null`；T5 明确测音频轨嵌套片段挂关键帧 `gain`；T6 同步核对 `playTimeline` / `exportVideo` 共用的 `nestedAudioSegmentFields` 输出。

---

## 二、范围与非目标

### 本切片范围（Step 5：恒速嵌套片段文档 `gain` 关键帧与跨层音量包络投影）
1. **向后兼容的开关 `allowGainAutomation = false`**：
   - `resolveNestedProgramAudioContributions(d, {required bool includeEmbeddedAudioInProgramAudio, Map<String, List<int>>? snapshotBytes, bool allowGainAutomation = false})` 与 `resolveNestedExportAssetRefs(d, {String? onlyNestClipId, Map<String, List<int>>? snapshotBytes, bool allowGainAutomation = false})` 新增可选参数 `allowGainAutomation`（默认 `false`，保持 Step 2 既有测试 `:689-765` 零改动通过）；
   - `playTimeline`（`SDK/studio_sdk.dart:5607`）、`exportVideo`（`:5983, 6092`）与 `NativeProductShellProgramAudioEvaluator`（`SDK/product_shell_program_audio_evaluator.dart:91`）均传入 `allowGainAutomation: true`。
2. **跨层增益包络合并、单段原点映射与精确钳位**：
   - `ResolvedNestedAudioContribution` 新增可选 `final Map<String, dynamic>? automation`（纯静态链路为 `null` 且保持原 `gainDb`；任一层含已启用关键帧 `gain` 时 `gainDb = 0.0`、`automation = {'points': [...]}`，保证 `mix48k` 与 `audio_pipeline` DSP 路径 100% PEC 一致）；
   - `nestedAudioSegmentFields` 在 `c.automation != null` 时输出 `'automation': c.automation`；
   - 第 `k` 层关键帧映射到该叶段相对 `contribution.rootStart`（`sourceAnchored: false`）的时间为 `tSeg = (layerClipStart + layerLocalTime - segStartInLayerSeq_k) / ancestorRate_k`（只除以祖先倍率乘积 `ancestorRate_k`，不除自身倍率）；
   - 复用 `DOC/clip_gain.dart` 的 `validatedGainPoints(e, clip)`（自动返回排序副本，忽略 `parameters.gainDb`）；禁用 `gain`（`enabled == false`）贡献 `0 dB` 且不触发自动化；单片段多条已启用 `gain` 沿用既有累加语义。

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
   - `nestedAudioSegmentFields` 在 `c.automation != null` 时写入 `'automation': c.automation`。
2. **层增益规格与单段原点追踪**：
   - 递归栈保存每层 `(layerClipStart, layerSrcStart, layerClipRate, ancestorRate, staticDb, List<List<Map>> sortedGainEnvelopes)`；
   - 每层读取该片段 `gain` 效果前先检查 `curDoc['_clipAudioGainCurvesByClipId'][clip['id']] != null`（有则拒）；禁用项跳过；无关键帧项累加到 `staticDb`；有关键帧项在 `allowGainAutomation == false` 时抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`，在 `allowGainAutomation == true` 时调用 `validatedGainPoints(e, clip)`（仅取关键帧值、不叠加 `parameters.gainDb`）；
   - 到达叶片段产出单条 `leafRootStart` / `rootDur` 时，从根到叶递推计算每层的 `segStartInLayerSeq_k`：根层为 `leafRootStart`，下一层为 `parentSrcStart + (segStartInLayerSeq_k - parentClipStart) * parentClipRate`。
3. **跨层包络合成 `_composeNestedGainAutomation(layers, leafRootStart, rootDur)`**：
   - 若所有层 `sortedGainEnvelopes` 均为空 → 返回 `(gainDb: totalStaticDb.clamp(-96.0, 12.0), automation: null)`；
   - 收集断点集合 `T`：`Q.of(0)`、`rootDur`，及各层关键帧映射后满足 `0 < tSeg < rootDur` 的所有 `tSeg`，去重并严格升序排序；
   - 对每个原始区间 `[t_i, t_{i+1}]`：求 `y0 = s(t_i+)`、`y1 = s(t_{i+1}-)`、`yRight = s(t_{i+1}+)` 与区间是否全为 `hold`；
     - 若为非 `hold` 且 `y0 != y1`：用 `_rationalFromDouble` 精确求 `-96.0` 与 `+12.0` 的严格内部穿越点（若双穿越按升序排列），将 `[t_i, t_{i+1}]` 拆分为若干子区间 `[a, b]`；
     - 对每个子区间 `[a, b]`（末端右极限为 `vRight`：内部穿越点处连续 `vb == vRight`，原区间末点 `b == t_{i+1}` 处为 `clamp(yRight)`）：
       - 平台/`hold` 子区间（`va == vb` 或全 `hold`）：发射 `(a, va, 'hold')`；
       - 非平台线性且 `vb == vRight`：发射 `(a, va, 'linear')`；
       - 非平台线性且 `vb != vRight`：算 `tLastSampleRel = Q(ceil((leafRootStart + b) * 48000) - 1, 48000) - leafRootStart`；若 `a < tLastSampleRel < b`，发射 `(a, va, 'linear')` 与 `(tLastSampleRel, clamp(s(tLastSampleRel)), 'hold')`；否则退化发射 `(a, va, 'hold')`；
   - 末尾发射 `(rootDur, clamp(s(rootDur)), 'hold')`，最终校验所有点严格时间递增且 `db ∈ [-96.0, 12.0]`，返回 `(gainDb: 0.0, automation: {'points': [...]})`（多层合并点数允许超过 256）。
4. **`_validateAudioNestEffects` 与 `resolveNestedExportAssetRefs`**：
   - 均新增 `{bool allowGainAutomation = false}`；`allowGainAutomation == true` 时对已启用带关键帧 `gain` 调用 `validatedGainPoints(e, clip)` 校验而非拒绝；`studio.fx/speedCurve` 仍拒。

### 3.2 `SDK/studio_sdk.dart` & `SDK/product_shell_program_audio_evaluator.dart`
- 仅在以下 4 处显式传入 `allowGainAutomation: true`：
  1. `SDK/studio_sdk.dart:5607`（`playTimeline`）；
  2. `SDK/studio_sdk.dart:5983`（`exportVideo` 音频贡献）；
  3. `SDK/studio_sdk.dart:6092`（`exportVideo` `resolveNestedExportAssetRefs`）；
  4. `SDK/product_shell_program_audio_evaluator.dart:91`（`prepareProgramAudio`）。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`
2. `packages/studio_sdk/lib/studio_sdk.dart`
3. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`
4. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step5_nest_audio_gain_automation_20261230_test.dart`（覆盖 T1–T5）
5. 新增 `packages/studio_sdk/test/group_b_i007_step5_nest_audio_gain_sdk_20261230_test.dart`（覆盖 T6）

既有测试文件与 `audio_bus.dart` / `audio_mix_recipe.dart` / `clip_gain.dart` 一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T7）

- **T1（基础淡入淡出、倍率映射、乱序关键帧与晚启动/多段子叶）**：
  - 1× 嵌套叶淡入（0s→-24 dB、2s→0 dB）产出 `gainDb == 0.0` + 精确 `automation`；乱序输入与有序输入逐值一致；
  - 2× 根嵌套（0s→0 dB、1s→-6 dB）包裹叶（0s→0 dB、2s→-6 dB）合并在 0s 为 `0 dB`、1s 为 `-12 dB`；
  - 祖先带关键帧（`3s` 处 `-6 dB`）+ 子序列窗口 `[0, 4]` 内晚启动叶片段 2（位于 `[2, 4]`，`leafRootStart = 2s`）：验证叶片段 2 的祖先关键帧精确落在 `tSeg = 1s`（绝非 `3s`）；
  - 默认 `allowGainAutomation: false` 仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`。
- **T2（裁切窗口、混合 `hold`/`linear`、非 1× 偏离网格跳变与精确双限幅穿越）**：
  - 嵌套裁切取子序列 `[1s, 3s]` 中段，起止边界精确插值且偏移归零至 `[0, 2s]`；
  - 混合 `hold`（0s→0 dB，1s→-6 dB）+ `linear`（0s→0 dB，1s→-12 dB）：`t = 0.5s` 为精确 `-6.0 dB`，`t = 1s - 1/48000`（样本 `47999`）为精确 `-12.0 * 47999 / 48000 = -11.99975 dB`，`t = 1s`（样本 `48000`）精确跳至 `-18.0 dB`；
  - 非 1× 偏离网格与短于 1 采样区间：2× 嵌套下断点映射到 `0.5/48000` 与 `1.5/48000`，验证采样 `1/48000` 精确取线性斜坡在 `1/48000` 的值（不被拉向跳变右值）；区间 `[0.2/48000, 0.8/48000]` 无内部采样点时左端退化 `hold` 不报错且采样零误差；
  - 限幅穿越：父 `+8 dB` 静态 + 子 `0s→0 dB` 至 `2s→+12 dB` 线性爬坡在精确 `t = 2/3 s` 插入 `+12.0 dB` 穿越点并钳平；同步测单区间双穿越（`-96.0` 与 `+12.0`）及紧邻断点穿越均满足严格时间递增（零 `GAIN_TIME_ORDER`）。
- **T3（纯 Dart `mix48k` 48 kHz PCM 混音实测）**：将 `nestedAudioSegmentFields` 输出直接送入 `parseMixRecipe` / `mix48k`（`DOC/audio_bus.dart`），验证 1× 淡入、2× 跨层合成、`+12 dB` 限幅穿越与偏离网格 `hold` 跳变在对应采样点的 PCM 振幅与解析公式逐样本吻合（误差 `< 1e-4`）。
- **T4（历史引脚快照 + 校验拒绝边界）**：历史引脚快照内含增益关键帧在 `snapshotBytes != null && allowGainAutomation: true` 下正常投影且输入 `ProjectDocument` 哈希零变化；覆盖 `KEYFRAME_NOT_ON_SAMPLE`、`KEYFRAME_OUT_OF_RANGE`、`DUPLICATE_KEYFRAME`、`AUDIO_PARAMETER_RANGE`、`GAIN_KEYFRAME_LIMIT` 与 `easing != null` 拒绝；`speedCurve`、`piecewise`、`_clipAudioGainCurvesByClipId` 仍抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`；禁用 `gain` 贡献 `0 dB` 且不触发自动化；带关键帧 `gain` 忽略 `parameters.gainDb`。
- **T5（`resolveNestedExportAssetRefs` 与 `allowGainAutomation`）**：音频轨嵌套片段自身挂关键帧 `gain` 时，`allowGainAutomation: false` 仍拒、`allowGainAutomation: true` 通过并产出正确导出叶。
- **T6（SDK 产品壳音频评估器、段字段与历史引脚集成）**：在 `SDKTEST` 验证 `NativeProductShellProgramAudioEvaluator`（在线与历史引脚）对恒速嵌套增益关键帧不再抛 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`，并核对 `playTimeline` / `exportVideo` 共用的 `nestedAudioSegmentFields` 产出 `gainDb == 0.0` 与正确 `automation`。
- **T7（全量回归、诚实门与静态检查）**：原样重跑 `packages/studio_document/test/nle/compound/`（含 Step 2 `:689-765` 既有测试零改动通过）、`packages/studio_document/test/preview_export_consistency/`、`packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`、`packages/studio_sdk/test/group_b_i007_step4_nest_keyframe_sdk_20261230_test.dart`、`packages/studio_sdk/test/nested_writeback_no_blob_test.dart`、`u3` 守卫（0 新增违规）；`flutter analyze` 5 文件 0 问题；`studio_document` 零 `dart:io`；诚实门不变。

---

## 六、诚实边界与流程守则

- 本稿为 R2，只读修订规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生解码/MP4 封装端到端已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
