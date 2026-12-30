# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 2 — 嵌套序列预览与导出渲染投影（G8，R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `3e2c40388961072a3aa4de6b64955f60e52acc05`（Step 1 已按 R3 `9847512e` 完成并推送：`c2877b72`..`4c9a5eb5`，台账 `3e2c4038`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按 `3e2c4038` 核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`UI` = `packages/studio_editor_ui/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`，`TEST` = `packages/studio_editor_ui/test`。
- **需求来源**：Step 1 R3（`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md:§2.2`）将 G8（复合/嵌套片段的预览与导出渲染）明确留给 Step 2；同时对齐组 B「时间线预览与导出一致 PEC」。
- **核查环境说明**：所有只读探针在 `/workspace/i007-step2-audit` 的 `git archive` 副本中运行，`/tmp/agent-repo` 保持干净；本机无 `libstudio_media.so`，因此原生编码/播放链路为源码核对，文档层与纯采样投影已实测复现。

---

## 一、现状核查（按 `3e2c4038`）

### 1.1 嵌套片段在预览与导出链路上的 4 处断裂点

| # | 位置 | 现状失败 | 根因 |
| --- | --- | --- | --- |
| R1（视频单轨采样图） | `DOC/timeline_graph.dart:63, 116-127` | 含复合片段（单层、A→B→C 多层、双片段复合）的工程已通过 `requireLocalEditingWritable`，但构造 `TimelineVideoGraph` 直接抛 `REF_NOT_FOUND`。 | 只读 `sequences[0]` 并用 `source['id']` 查 `assets`；`source.kind == 'sequence'` 不在 `assets` 中。同时单层 `clipSourceOffsetAt`（`DOC/retime.dart:221-243`）与 `clipOpacityQ16` / `clipTransform2d`（`DOC/effect_registry.dart:9, 278`）未做跨层复合。 |
| R2（多视频轨预览/合成） | `DOC/s5_video_track_stack.dart:137-156`（由 `SDK/s1_native_cpu_frame_source.dart:604-650` 调用） | 根序列含多条视频轨且工程存在子序列时，`projectJsonWithSingleVideoTrack` 在进入图构造前即报 `DUPLICATE_ID at /sequences/tracks`。 | `projectJsonWithSingleVideoTrack` 遍历了 `d['sequences']` 中**全部**序列并把根序列保留的那条 `videoTrack` 写入每个子序列，导致跨序列轨道 ID 重复。 |
| R3（节目音频评估与播放/导出） | `DOC/program_audio_contributions.dart:31-88`、`DOC/product_shell_program_audio.dart:70-75`、`SDK/product_shell_program_audio_evaluator.dart:83, 135-138`、`SDK/studio_sdk.dart:5373, 5757` | 带内嵌音轨的视频复合片段、纯音频复合片段、音视频复合片段均在评估时抛 `ASSET_MISSING`。 | `collectProgramAudioContributions` 原样产出 `source.kind == 'sequence'` 的嵌套片段；评估器只读 `sequences.first` 并直接查 `assets[assetId]`。 |
| R4（导出片段探测循环） | `SDK/studio_sdk.dart:5775-5799`（尤其 `5786-5789`） | 多视频轨导出（`videoGraph == null`）遇到嵌套片段时，`assets[clip['source']['id']]` 为 `null`，第 `5789` 行 `a as Map` 会直接抛未受控 `TypeError` 而非 `StudioException`。 | 导出循环假定每条轨道上的片段来源都直接是 `assets` 条目。 |

### 1.2 字幕与诚实门边界核查

- **字幕（无需改动产品代码）**：`DOC/local_admission.dart:283-285, 304-306` 与 `DOC/validator.dart:377` 已约束字幕仅存于根字幕轨（子序列内不可含字幕），预览与导出均在视频合成后由 `DOC/caption_s1_compose.dart:187-191` 从根工程叠绘。本步仅补回归测试验证根字幕正常叠绘在嵌套画面之上。
- **必须保持不动的诚实门**：
  - `DOC/speed_mapping_display.dart:16, 51, 52, 151-153`：`SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened => false`、`inChildPersistOpened => false`、`refuseNestRuntime()`。
  - `DOC/track_edit_availability_display.dart:57`：`nestRuntimeOpened => false`。
  - 对应冻结测试与证据契约：`DOCTEST/nle/retime/speed_mapping_display_test.dart`、`DOCTEST/nle/track_edit_availability_display_test.dart`、`tools/tests/test_s4_speed_mapping_display.py`、`docs/implementation/evidence/s4-speed-mapping-display-v1/contract.json`、`TEST/workbench/group_b_i007_speed_nesting_step1_20261230_test.dart`。
  - **本步不翻转上述标志**：Step 2 仅闭合**在线固定版本（live pin）**嵌套序列的纯文档投影与预览/导出编译一致性（PEC）；历史保留版本（`retainedSources` 快照字节）渲染、本机原生媒体库实机验收（`libstudio_media.so`）与 V-003 播放资格仍未闭合，因此诚实门保持 `false`。

---

## 二、Step 2 范围

### 2.1 本步交付

1. **修复多视频轨拆轨破坏子序列的缺陷（修 R2）**：`projectJsonWithSingleVideoTrack` 仅替换根序列的视频轨，完整保留所有非根子序列及其效果归属。
2. **新增纯文档层只读嵌套渲染投影 `DOC/nest_render_projection.dart`（修 R1、R3、R4 的共享核心）**：
   - 不写文档、不触发撤销；预览与导出共用同一解析函数，保证 PEC 一致。
   - **在线引脚校验**：嵌套片段指向当前 `sequences` 中版本一致的子序列方可展开；指向 `retainedSources` 历史版本时明确抛 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`（绝不静默改播新版）；版本缺失报 `SOURCE_VERSION_MISSING`；环报 `NEST_CYCLE`、深度 > 8 报 `NEST_DEPTH`；有转场接触嵌套片段时报 `UNSUPPORTED_EDIT_TECHNIQUE`。
   - **视频跨层投影**：支持单层、A→B→C 多层、共享子序列、子序列多视频轨叠层、嵌套片段自身与子片段的常速/分段/变速曲线复合时间映射、裁短嵌套（`sourceRange.start > 0`），并复合透明度（Q16 乘法）与 2D 变换（仿射复合）。
   - **音频跨层投影**：支持纯音频、内嵌音频、音视频复合片段，逐层遵守轨道 `muted` / `solo` 与片段 `enabled` / `muted`，把子片段区间精确映射回根时间线并计算复合速率（含线性和单调变速曲线精确逆映射），产出叶子素材音频段。
3. **接入 `TimelineVideoGraph`、`S1NativeCpuFrameSource`、`ProductShellProgramAudioEvaluator` 与 `StudioWorkspace.exportVideo`**：
   - 对不含嵌套片段的工程，视频采样与音频段输出与现状**逐值一致**。
   - 预览与导出对含在线嵌套片段的工程消费同一套叶子视频层与叶子音频段，彻底消除 `REF_NOT_FOUND`、`DUPLICATE_ID`、`ASSET_MISSING` 与 `as Map` 的 `TypeError`。

### 2.2 留给 Step 3 及以后

- 历史引脚（`retainedSources`）经由已校验快照字节的离线/历史画面与音频渲染。
- 原生 `libstudio_media.so` 真机预览与 MP4 导出端到端像素/PCM 校验，以及据此评审是否开启 `nestRuntimeOpened` / 调整 `s4-speed-mapping-display-v1` 证据契约。
- `DOC/audio_mix_recipe.dart:19-22`（当前在 `lib/` 下无调用方）的多序列混音配方支持。
- 嵌套片段上的转场渲染（当前编辑层已由 `TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL` 禁止）。

---

## 三、目标设计

### 3.1 修复 `projectJsonWithSingleVideoTrack`（`DOC/s5_video_track_stack.dart:137-156`）

- 确定根序列 ID：`rootId = d['rootSequenceId'] as String?`（缺失时按 `sequences.first['id']`）。
- 仅当 `seq['id'] == rootId` 时替换视频轨为 `[videoTrack]`；其余子序列的 `tracks` 原样深拷贝保留，避免产生 `DUPLICATE_ID at /sequences/tracks`。
- 既有的 `keptClipIds` 扫描已遍历全部 `sequences`，因此子序列内片段拥有的效果（如变速曲线、调色、透明度）自动保留，不会触发 `/effects/owner` 的 `REF_NOT_FOUND`。

### 3.2 新增 `DOC/nest_render_projection.dart`（并由 `DOC/studio_document.dart` 导出）

新增导出常量：
```dart
const nestHistoricalPinRenderUnsupported =
    'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED';
```

提供四个纯只读 API：

1. **`validateNestedClipForRender(Map<String, dynamic> d, Map clip, {required bool allowSourceCanvasMismatch, required Map<String, Map> assetsById, required Map canvas})`**
   - 校验目标嵌套片段及其子序列 DAG：
     - 查 `sequencesById[source['id']]`：不存在抛 `REF_NOT_FOUND`；
     - `child['version'] != source['version']`：若在 `d['retainedSources']` 中抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`，否则抛 `StudioException('SOURCE_VERSION_MISSING', source['version'])`；
     - 用分支独立的 `visited` 集合与 `depth` 计数检测环（`NEST_CYCLE`）与深度 > 8（`NEST_DEPTH`）；
     - 若 `d['transitions']` 中存在 `leftClipId == clipId || rightClipId == clipId`（或 luma wipe 指向该嵌套片段），抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', clipId)`；
     - 校验自身 `timeMap`（有变速曲线走 `speedCurveMapForClip`，否则 `RetimeMap.fromClipTimeMap`）；
     - 递归校验子序列内所有启用片段的叶素材/流与画布约束（受 `allowSourceCanvasMismatch` 控制）。

2. **`resolveNestedVideoLayersAt(Map<String, dynamic> d, Q rootTime, {String? onlyRootVideoTrackId}) -> List<ResolvedNestedVideoLayer>`**
   - 按底层到顶层顺序遍历根序列可见视频轨（若指定 `onlyRootVideoTrackId` 则仅遍历该轨），忽略 `enabled == false` 片段。
   - 命中普通素材片段：产出 1 个 `ResolvedNestedVideoLayer`（含 `assetId`、`streamId`、`sourceTime`、`clipId`、`pathClipIds`、`opacityQ16`、`transform2d`、`rasterEffects`、`isStillImage`）。
   - 命中嵌套片段（`source['kind'] == 'sequence'`）：
     - 先执行在线引脚 / 环 / 深度校验；
     - 计算 `childTime = Q.fromJson(clip['sourceRange']['start']) + clipSourceOffsetAt(d, clip, rootTime - clipStart)`；
     - 若 `childTime < Q.of(0) || childTime >= childDuration`，本层无画面（返回空列表）；
     - 递归解析子序列全部可见视频轨（底 → 顶），对每个子叶层执行复合：
       - `composedOpacityQ16 = ((parentOpacityQ16 * childOpacityQ16) + 32768) >> 16`（Q16 定点乘法，全透明 0、不透明 65536）；
       - `composedTransform2d = composeTransform2d(parentTransform2d, childTransform2d)`（标准 2D 仿射复合，缺失按单位变换）；
       - `pathClipIds = [clipId, ...childLayer.pathClipIds]`；
       - 保留叶片段自身 `rasterEffects`；若嵌套片段自身挂有非 opacity/transform 的光栅效果，在 Step 2 暂不静默丢弃：明确记录在 `nestedClipRasterEffects` 供合成器按序应用或若不支持则显式拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`。
   - **零回归保证**：不含嵌套片段的工程对任意 `rootTime` 产出与既有单层采样逐值一致的叶层。

3. **`resolveNestedProgramAudioContributions(Map<String, dynamic> d, {required bool includeEmbeddedAudioInProgramAudio}) -> List<ResolvedNestedAudioContribution>`**
   - 对根序列调用既有 `collectProgramAudioContributions`，保留全部 `AUDIO_SOURCE_MODE_AMBIGUOUS` / `muted` / `solo` 规则。
   - 普通素材贡献：原样封装为 1 条 `ResolvedNestedAudioContribution`（时间区间与速率与现状完全一致）。
   - 嵌套片段贡献（`source['kind'] == 'sequence'`）：
     - 执行在线引脚 / 环 / 深度 / 转场校验；
     - 在子序列内按同源模式收集子贡献：`embeddedFromVideo == true` 时收集子序列视频轨内嵌音，`embeddedFromVideo == false` 时收集子序列音频轨（逐层遵守子序列自身的 `muted` / `solo` / 片段 `enabled` / `muted`）；
     - 取子片段在子序列中的区间 `[childStart, childEnd)` 与嵌套片段源窗口 `[nestSrcStart, nestSrcEnd)` 的交集 `[ovStart, ovEnd)`（无交集跳过）；
     - 将 `[ovStart, ovEnd)` 映射回父时间线 `[parentT0, parentT1)`：
       - 若嵌套片段为线性常速 `r`：`parentT0 = nestStart + (ovStart - nestSrcStart) / r`，`parentT1 = nestStart + (ovEnd - nestSrcStart) / r`；
       - 若嵌套片段挂变速曲线 `curve`（或分段单调 `RetimeMap`）：用精确有理数 `Q` 单调逆函数 `timelineOffsetAtSource(ovStart - nestSrcStart)` / `timelineOffsetAtSource(ovEnd - nestSrcStart)` 求出 `[parentT0, parentT1)`；
     - 计算叶子素材源窗口 `[leafSrcStart, leafSrcEnd)`（按子片段自身 `clipSourceOffsetAt` 裁剪交集）与有效平均速率 `effectiveRate = (leafSrcEnd - leafSrcStart) / (parentT1 - parentT0)`；
     - 递归支持 A→B→C 多层嵌套与共享子序列（分支独立 `visited`）。
     - **零回归保证**：不含嵌套片段的工程产出与既有 `collectProgramAudioContributions` 逐条逐字段一致。

4. **`resolveNestedExportAssetRefs(Map<String, dynamic> d) -> List<ResolvedNestedExportLeaf>`**
   - 为 `SDK/studio_sdk.dart:5775-5799` 的导出素材探测循环提供扁平化后的叶素材列表，彻底取代直接对 `clip['source']['id']` 做 `assets[...] as Map`。

### 3.3 接入视频、音频与导出链路（保证 PEC）

1. **`DOC/timeline_graph.dart`**：
   - 构造函数（`116-146`）：遇到 `source['kind'] == 'sequence'` 调用 `validateNestedClipForRender`，不再抛 `REF_NOT_FOUND`。
   - 采样路径（`237-256, 889-910`）：命中嵌套片段时调用 `resolveNestedVideoLayersAt(_document, time, onlyRootVideoTrackId: trackId)`：
     - 0 个叶层 → 返回空/透明采样；
     - 1 个叶层 → 返回叶素材 `TimelineSamplePoint`（携带叶 `assetId`、`streamId`、复合 `sourceTime`）；
     - 多于 1 个叶层（子序列多视频轨叠层）→ 由 `TimelineVideoGraph.sampleLayersAt(time)` 返回完整底→顶叶层列表，供 `S1NativeCpuFrameSource` 逐层叠绘（`sampleAt` 单层入口仅在单叶层时返回该叶层，多叶层场景统一走 `sampleLayersAt`）。
2. **`SDK/s1_native_cpu_frame_source.dart`**：
   - 预览与 `encodeS1ProgramFrameSequence` / `exportVideo` 共享的采样分支改用 `resolveNestedVideoLayersAt` / `sampleLayersAt`，按底→顶顺序解码叶素材并应用复合 `opacityQ16` 与 `transform2d`。
   - 多视频轨根序列经修复后的 `projectJsonWithSingleVideoTrack` 不再报 `DUPLICATE_ID`。
3. **`SDK/product_shell_program_audio_evaluator.dart`**：
   - 第 `84-160` 行改用 `resolveNestedProgramAudioContributions` 产出叶子音频贡献，所有 `assetId` 均保证指向真实 `assets` 条目（零 `ASSET_MISSING`），48kHz 采样边界仍沿用既有 `sampleIndex(..., 48000, Rounding.tiesToEven)`。
4. **`SDK/studio_sdk.dart`（`5373, 5757, 5775-5799`）**：
   - 播放音频与导出音频统一通过 `resolveNestedProgramAudioContributions` 判定 `renderAudio` 与音频段；
   - 导出循环 `5775-5799` 遇到 `source['kind'] == 'sequence'` 时不再执行 `assets[id] as Map`，改由 `resolveNestedExportAssetRefs` 校验/探测叶子素材，消除 `TypeError`；
   - `SDK/resource_preservation.dart:142, 173` 因 `TimelineVideoGraph` 已接纳在线嵌套并拒绝历史引脚，保持自动对齐，无需特殊旁路。

### 3.4 不变量

- 不修改任何文档 schema、`user_version`、`EditOperation` 或 `u3` 白名单。
- 不修改 `open_nested.dart` 或字幕渲染代码。
- 不翻转 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。
- `DOC/nest_render_projection.dart` 及所有 `studio_document` 文件不导入 `dart:io`，保持 100% Web 可编译。

---

## 四、修改文件清单（仅编码阶段修改）

1. 新增 `packages/studio_document/lib/nest_render_projection.dart`（并在 `packages/studio_document/lib/studio_document.dart` 导出）。
2. `packages/studio_document/lib/s5_video_track_stack.dart`：`projectJsonWithSingleVideoTrack` 仅替换根序列视频轨，保留所有子序列。
3. `packages/studio_document/lib/timeline_graph.dart`：接纳在线嵌套片段校验与跨层采样（含 `sampleLayersAt`）。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：预览与导出合成接入 `resolveNestedVideoLayersAt` / `sampleLayersAt` 多层叠绘与复合透明度/变换。
5. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`：改用 `resolveNestedProgramAudioContributions` 展开叶子音频段。
6. `packages/studio_sdk/lib/studio_sdk.dart`：播放音频、导出音频与导出素材探测循环接入嵌套投影，消除 `ASSET_MISSING` 与 `as Map` `TypeError`。
7. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step2_nest_render_projection_20261230_test.dart`（覆盖 T1–T8 文档层与 PEC 投影）。
8. 新增 `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（覆盖无原生库可运行的 SDK 音频/导出路径单元测试，无需 `libstudio_media.so`）。

既有测试一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（单层在线复合视频采样与零回归）**：单层复合片段通过 `TimelineVideoGraph` 校验与 `sampleAt` / `sampleLayersAt`，零 `REF_NOT_FOUND`；不含嵌套片段的工程采样结果与修改前逐值一致。
- **T2（A→B→C 多层嵌套与共享子序列）**：3 层嵌套与同一子序列被 2 个父级嵌套片段共享时，均准确解析到叶素材 ID 与精确复合源时间，共享子序列不误报 `NEST_CYCLE`。
- **T3（常速 2x/0.5x 与裁短嵌套 `sourceRange.start > 0`）**：嵌套片段常速 2x、0.5x 与裁短起点 > 0 的复合源时间与等价平铺时间线逐点一致；超界返回透明空层。
- **T4（变速曲线跨层复合）**：嵌套片段自身挂曲线、子片段挂曲线、以及「父常速 × 子曲线 / 父曲线 × 子常速」复合映射结果与直接数学解析值逐点一致。
- **T5（节目音频跨层展开与 mute/solo）**：纯音频、内嵌音频、音视频复合片段经 `resolveNestedProgramAudioContributions` 展开为叶素材音频段，零 `ASSET_MISSING`；覆盖父/子两级 `muted` / `solo` / 片段 `enabled == false`、变速曲线精确逆映射时间窗、以及预览与导出消费同一组音频段（PEC）。
- **T6（多视频轨拆轨与子序列多轨叠层）**：含 2 条根视频轨 + 复合片段的工程调用 `projectJsonWithSingleVideoTrack` 不再报 `DUPLICATE_ID`；子序列含 2 条视频轨时 `resolveNestedVideoLayersAt` 按底→顶顺序返回 2 个叶层并正确复合 Q16 透明度与 2D 变换。
- **T7（历史引脚、环、深度 > 8、转场与根字幕）**：历史引脚（`retainedSources`）明确报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`（不静默改播新版）；环报 `NEST_CYCLE`、深度 > 8 报 `NEST_DEPTH`；转场接触嵌套片段报 `UNSUPPORTED_EDIT_TECHNIQUE`；根字幕轨在含复合片段工程中仍由 `captionEntriesFromProjectJson` 正常产出。
- **T8（PEC、诚实门、回归与静态检查）**：
  - 预览采样与导出采样调用同一投影，叶层与音频段逐值一致；
  - `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变；
  - 原样重跑 Step 1 全部文档回归（`DOCTEST/nle/compound/` 5 文件、`DOCTEST/nle/retime/` 2 文件、`DOCTEST/nle/track_edit_availability_display_test.dart`、`DOCTEST/preview_export_consistency/` 全部相关测试、`DOCTEST/undo_redo/u3_missing_operations_and_exhaustiveness_20261224_test.dart`）及 `SDKTEST/nested_writeback_no_blob_test.dart`、`TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）；
  - `flutter analyze` 对全部修改与新增文件 0 问题；`studio_document` 新增文件不导入 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；产品代码未修改，未推送，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，本步不宣称原生端到端 MP4 像素编码或 V-003 真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
