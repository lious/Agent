# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 3 — 历史引脚快照渲染与离屏组透明度合成（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2（已闭合四方 R1 全部必改项与非阻塞校准），待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
  - Step 3 R1：`docs/plans/group-b-i007-speed-compound-nesting-step3-20261230.md`（`19a553bc`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `19a553bc1d9aa03dcf77555dc331e64790c73c21`（产品代码与 `b264d5d27aa73c8798d88617b28352fc85b89b56` 一致）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`STORE` = `packages/studio_store/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层投影、快照解析与离屏组透明度纯 Dart 像素合成均可在本机实测；不宣称原生 MP4 像素编码或真机播放验收。

---

## 一、R1 四方意见闭合对照表

1. **共享子序列同 `clipId` 透明度组误合并（美术设计 #1）**：`NestedOpacityGroup` 改为完整嵌套路径键 `groupKey`（外→内 `pathClipIds.join('/')`，如 `N1/N_inner` vs `N2/N_inner`）作为公共前缀匹配键，防止共享子序列的两个 100% 嵌套实例错误合并到同一离屏缓冲；T4/T6 补回归用例。
2. **单层历史引脚视频叶绕过 `_composeNestedVideoLayers`（美术设计 #2、跨端 #1、音频 #1、字幕导出 #1）**：`_previewTimelineDocument`（`SDK/studio_sdk.dart:3834-3863`）与单轨播放（`:789-835`）在 `layers.length == 1 && !layers.first.isBackground` 时若 `sourceDocumentJson != null`，同样将 `layerDoc = ProjectDocument.fromJson(sourceDocumentJson)` 同时作为 `document` 与 `assetDocument` 传入 `previewAssetSource`、`_applyStillAlphaIfAny`、`_applyClipMaskIfAny`（仅 `_fitPreviewFrameToSequenceCanvas` 保留外层根序列画布 `document`）；`_composeNestedVideoLayers`（`:3936-4012`）同理将两参均切至 `layerDoc`。
3. **构造阶段 `validateNestedClipForRender` 误用在线 `assetsById`（跨端 #3、字幕导出 #2）**：`validateNestedClipForRender`（`DOC/nest_render_projection.dart:546, 573-581`）进入历史快照子树后，改用快照自身的 `assets` 构造叶素材查找表，不再使用调用方传入的在线 `assetsById`。
4. **音频、导出与资源接管叶素材查询切用 `sourceDocumentJson`（跨端 #2、音频 #2、字幕导出 #3）**：显式点名 `playTimeline`（`SDK/studio_sdk.dart:5621-5625`）、`exportVideo` 音频段（`:5960, 5969-5975`）与视频叶探测（`:6064-6069`）、`adoptPreservedResources`（`:4900-4907`）及 `NativeProductShellProgramAudioEvaluator`（`SDK/product_shell_program_audio_evaluator.dart:112-128`）：当 `sourceDocumentJson != null` 时一律优先从 `sourceDocumentJson['assets']` 读取叶素材与流元数据（包括在线素材未删但已改的场景，防止历史引脚漂移）。
5. **`NativeProductShellProgramAudioEvaluator` 获取 `snapshotBytes` 的途径（音频 #3、跨端/字幕导出提醒）**：保留 `prepareProgramAudio` 签名不变（零调用方改动），新增可选构造参数 `Map<String, List<int>>? snapshotBytes`（默认 `null`）；运行时若未注入且 `resolveBlobFile != null` 且 `projectDocument['retainedSources']` 非空，则从 `projectDocument['blobs']` 中 `role == 'snapshot'` 项经 `resolveBlobFile(hash)` 读取字节构造映射（无 `retainedSources` 时返回 `null`）。`S1NativeCpuFrameSource` 同理新增可选构造参数 `snapshotBytes`（默认 `null`）。
6. **快照子树上下文切换补全 `transitions` 与 `_clipAudioGainCurvesByClipId`（音频 #4）**：进入快照子树时整份文档切换为快照 JSON（涵盖 `sequences`、`retainedSources`、`effects`、`assets`、`transitions`，且不继承外层准备拷贝注入的 `_clipAudioGainCurvesByClipId`，避免实时转场或同 `clipId` 实时增益曲线误杀/漏拒历史引脚）。
7. **精确错误码、参数序与类名校准（跨端 #4/#5、美术设计/音频/字幕导出提醒）**：
   - `snapshotBytes == null` 时历史引脚精确抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`（即 `code == 'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED'`，与 Step 2 逐字一致）；在线子序列缺失且 `snapshotBytes == null` 保持 `REF_NOT_FOUND`；`snapshotBytes != null` 时即使在线子序列已删除也查 `retainedSources`，且快照内找不到匹配 `id+version` 序列时按 `open_nested.dart:107-111` 抛 `SOURCE_VERSION_MISSING`；
   - `loadDeclaredSnapshotBytes(BlobStore blobs, ProjectDocument document)`（`STORE/blob_store.dart:566-568`）按真实参数序调用；
   - 导出叶类名按真实类名 `ResolvedNestedExportLeaf`（`DOC/nest_render_projection.dart:97`）；
   - `composeNestedRgbaLayerStack` 自带纯 Dart 直通 alpha source-over 辅助函数（放在 `SDK/s1_native_cpu_frame_source.dart`），不反向依赖 `studio_sdk.dart`；
   - `nest_render_projection.dart:768-786` 向上重建层对象时显式保留 `groupStack` 与 `sourceDocumentJson`。

---

## 二、范围与非目标

### 本切片范围（Step 3A：历史引脚快照渲染 + 离屏组透明度合成）
1. **历史引脚快照渲染投影（视频、节目音频、导出资产叶、资源接管统一支持）**：
   - 为 `resolveNestedVideoLayersAt`、`resolveNestedProgramAudioContributions`、`resolveNestedExportAssetRefs`、`validateNestedClipForRender` 与 `TimelineVideoGraph` 新增可选参数 `Map<String, List<int>>? snapshotBytes`（**默认 `null`**）：
     - `snapshotBytes == null` 时严格保持 Step 2 行为（在线序列版本不符抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`，在线序列缺失抛 `REF_NOT_FOUND`，既有 Step 2 测试零破坏）；
     - `snapshotBytes != null` 时，若在线序列不存在或 `liveSeq['version'] != pinnedVersion`，在当前文档的 `retainedSources` 中按 `open_nested.dart:60-120` 完全一致的校验顺序解析快照文档，并将该子树全部查找上下文切换为快照文档（包含嵌套片段自身 `opacity`/`transform2d`/`timeMap` 仍取自包含该嵌套片段的当前文档，支持快照内再嵌套历史引脚）。
   - `ResolvedNestedVideoLayer`、`TimelineVideoPoint`、`ResolvedNestedAudioContribution`、`ResolvedNestedExportLeaf` 均新增可选 `Map<String, dynamic>? sourceDocumentJson`（在线叶为 `null`，历史引脚叶指向解析后的快照 JSON）。
2. **离屏组透明度合成（解除桌面/Dart 路径 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`）**：
   - 为 `resolveNestedVideoLayersAt` 与 `TimelineVideoGraph` 新增可选参数 `bool allowOffscreenGroupOpacity = false`（**默认 `false`**，保持既有 Step 2 测试与 Web 路径零破坏）；
   - `allowOffscreenGroupOpacity == true` 时，当 `parentOpacityQ16 < 65536 && subLayers.length > 1`，向该子树每条产出层的 `groupStack` 前置 `NestedOpacityGroup(groupKey: pathClipIds.join('/'), clipId: nestClipId, opacityQ16: parentOpacityQ16)`，不再将 `parentOpacityQ16` 乘入单个子层；单层子序列保持 `groupStack` 不新增与原逐层乘法。
   - 在 `SDK/s1_native_cpu_frame_source.dart` 导出自包含纯 Dart 离屏合成器 `composeNestedRgbaLayerStack`，由 `_composeNestedVideoLayers` 调用；`_previewTimelineDocument`、单轨播放与 `S1NativeCpuFrameSource` 构造 `TimelineVideoGraph` 时开启 `allowOffscreenGroupOpacity: true`。
   - **Web 保持诚实**：`apps/studio_web/lib/wasm_program_compositor.dart` 不改，仍保持 `allowOffscreenGroupOpacity: false` 与 `layers.length > 1` 显式拒绝 `WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED`。

### 非目标（留给后续切片）
- 不开放嵌套片段自身光栅/调色/遮罩效果（`NEST_CLIP_EFFECT_UNSUPPORTED`）、快照级效果（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）、切变（`NEST_TRANSFORM_SHEAR`）或嵌套音频变速曲线/增益自动化（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）。
- 不修改 `apps/studio_web/lib/wasm_program_compositor.dart`、`open_nested.dart`、`apps/studio_demo/**`、schema、`u3` 白名单或任何既有测试文件。
- 不翻转诚实门 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。

---

## 三、目标设计

### 3.1 `DOC/nest_render_projection.dart`
1. **值对象 `NestedOpacityGroup`**：
   - `const NestedOpacityGroup({required this.groupKey, required this.clipId, required this.opacityQ16})`（值相等与 `hashCode` 按 `groupKey`、`clipId`、`opacityQ16`）。
   - `groupKey` 为从根嵌套到该层嵌套的有序 `clipId` 路径拼接 `pathClipIds.join('/')`（如 `N1/N_inner` vs `N2/N_inner`）。
2. **输出类型扩展**：
   - `ResolvedNestedVideoLayer` 新增可选 `this.groupStack = const []`、`this.sourceDocumentJson`；
   - `ResolvedNestedAudioContribution` 新增可选 `this.sourceDocumentJson`；
   - `ResolvedNestedExportLeaf`（`:97`）新增可选 `this.sourceDocumentJson`。
3. **历史引脚解析 `_resolveChildSequence(d, seqId, pinnedVersion, {required String clipId, Map<String, List<int>>? snapshotBytes, Map<String, Map<String, dynamic>>? snapshotCache})`**：
   - 若 `d['sequences']` 含 `id == seqId` 且 `liveSeq['version'] == pinnedVersion` → 返回 `(doc: d, sequence: liveSeq, fromSnapshot: false)`；
   - 若 `snapshotBytes == null` → 保持 Step 2 精确逻辑：在线序列缺失抛 `REF_NOT_FOUND`，版本不符抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`；
   - 若 `snapshotBytes != null` → 在当前文档 `d['retainedSources']` 查找唯一匹配 `kind == 'sequence' && id == seqId && version == pinnedVersion`（否则抛 `SOURCE_VERSION_MISSING`），按 `open_nested.dart:78-115` 同序校验：`snapshotBytes[hash]` 缺失抛 `RESOURCE_BYTES_MISSING`、字节数 `> 1048576` 抛 `RETAINED_CLOSURE_LIMIT`、SHA-256 不符抛 `BLOB_HASH_MISMATCH`、严格 JSON 解码失败抛 `RETAINED_SNAPSHOT_INVALID`、`origin` 不符抛 `RETAINED_ORIGIN_MISMATCH`；`ProjectDocument.fromJson` 校验后（按 `hash` 缓存于当次投影 `snapshotCache`）查找 `id == seqId && version == pinnedVersion` 的序列（缺失抛 `SOURCE_VERSION_MISSING`），返回 `(doc: snapJson, sequence: snapSeq, fromSnapshot: true)`。
4. **快照子树上下文切换**：
   - 进入快照子树时，递归参数 `d` 切换为 `snapJson`（自然切换 `sequences`、`retainedSources`、`effects`、`assets`、`transitions`，且 `snapJson` 不含根文档的 `_clipAudioGainCurvesByClipId`）；
   - `validateNestedClipForRender` 在进入快照子树时，使用从 `snapJson['assets']` 重建的 `assetsById` 校验叶素材，不再用调用方传入的在线 `assetsById`；
   - 在叶层构造与 `nest_render_projection.dart:768-786` 向上合并变换/透明度重建层对象时，显式保留 `sourceDocumentJson`（历史子树内叶层携带对应快照 `snapJson`，若快照内再嵌套历史引脚则保留最内层叶所在的快照 `snapJson`）与 `groupStack`。
5. **组透明度投影**：
   - 递归携带当前路径 `List<String> nestPathClipIds`；
   - 当 `parentOpacityQ16 < 65536 && subLayers.length > 1`：
     - `!allowOffscreenGroupOpacity` → 抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；
     - `allowOffscreenGroupOpacity` → 递归子层传 `effectiveParentOpacityQ16 = 65536`，并为该子树每条产出层的 `groupStack` 前置 `NestedOpacityGroup(groupKey: nestPathClipIds.join('/'), clipId: nestClipId, opacityQ16: parentOpacityQ16)`；
   - 当 `subLayers.length == 1` → 保持原逐层乘法，不追加组栈项。

### 3.2 `DOC/timeline_graph.dart`
- `TimelineVideoPoint` 新增可选命名字段 `this.groupStack = const []`、`this.sourceDocumentJson`（保持所有位置参数 100% 向后兼容）。
- `TimelineVideoGraph` 构造函数新增可选命名参数 `Map<String, List<int>>? snapshotBytes`、`bool allowOffscreenGroupOpacity = false`，并在构造期 `validateNestedClipForRender`、`sampleLayersAt`、`sampleFrame` 中透传。

### 3.3 `SDK/s1_native_cpu_frame_source.dart`、`SDK/product_shell_program_audio_evaluator.dart`、`SDK/studio_sdk.dart`
1. **纯 Dart 离屏组透明度合成器 `composeNestedRgbaLayerStack`**（导出于 `SDK/s1_native_cpu_frame_source.dart`，自带纯 Dart `_composeStraightAlphaOverRgba`，无 `dart:io`、无循环依赖）：
   - `class NestedRenderedRgbaLayer { const NestedRenderedRgbaLayer({required this.rgba, this.groupStack = const []}); ... }`；
   - 维护栈 `List<({NestedOpacityGroup group, Uint8List buffer})>`，底为 `canvas`（`layerCoverage ? transparent : opaqueBlack`）；
   - 遍历 `layers`：按 `groupKey` 计算当前层 `groupStack` 与活跃栈的最长公共前缀 `common`；
   - 深度 `> common` 的活跃组由内而外弹出：alpha 缩放 `a = ((a * group.opacityQ16) + 32768) >> 16`，再以直通 alpha source-over 合成回父缓冲；
   - 深度 `>= common` 的新组压入透明缓冲 `Uint8List(width * height * 4)`；将当前层合成到栈顶缓冲（栈空则合成到 `canvas`）；末尾将栈中剩余组由内而外全部闭合。
2. **视频单层与多层路径历史叶文档切换（`SDK/studio_sdk.dart`）**：
   - 新增私有辅助 `_loadSnapshotBytesFor(ProjectDocument doc)`：仅当 `_blobs != null` 且 `(doc.toJson()['retainedSources'] as List?)?.isNotEmpty == true` 时调用 `loadDeclaredSnapshotBytes(_blobs!, doc)`，否则返回 `null`（绝不返回 `{}` 误触发 `SOURCE_VERSION_MISSING`）；
   - **单层快路径**：`_previewTimelineDocument`（`:3834-3863`）与单轨播放（`:789-835`）在 `layers.length == 1 && !layers.first.isBackground` 时，若 `layers.first.sourceDocumentJson != null`，构造 `layerDoc = ProjectDocument.fromJson(layers.first.sourceDocumentJson!)`，传入 `previewAssetSource(..., assetDocument: layerDoc)`、`_applyStillAlphaIfAny(layerDoc, layerDoc, ...)` 与 `_applyClipMaskIfAny(layerDoc, ..., assetDocument: layerDoc)`（`_fitPreviewFrameToSequenceCanvas` 仍使用外层根序列画布 `document`）；
   - **多层路径**：`_composeNestedVideoLayers`（`:3936-4012`）同理对每条携带 `sourceDocumentJson != null` 的层将 `document` 与 `assetDocument` 两参均切至缓存后的 `layerDoc`，再交由 `composeNestedRgbaLayerStack` 合成。
   - `_previewTimelineDocument`、单轨播放与 `S1NativeCpuFrameSource`（`:176, 683`，新增可选构造参数 `snapshotBytes`）均开启 `allowOffscreenGroupOpacity: true` 并透传 `snapshotBytes`。
3. **音频、导出与资源接管叶素材查询（`SDK/studio_sdk.dart` & `SDK/product_shell_program_audio_evaluator.dart`）**：
   - `playTimeline`（`:5621-5625`）、`exportVideo` 音频段（`:5960, 5969-5975`）与视频叶探测（`:6064-6069`）、`adoptPreservedResources`（`:4900-4907`）均透传 `_loadSnapshotBytesFor(doc)`；当 `contribution.sourceDocumentJson != null` 或 `leaf.sourceDocumentJson != null` 时，一律优先从 `sourceDocumentJson['assets']` 查找叶素材记录与流元数据；
   - `NativeProductShellProgramAudioEvaluator`（`SDK/product_shell_program_audio_evaluator.dart`）：新增可选构造参数 `Map<String, List<int>>? snapshotBytes`（默认 `null`）；未注入时若 `resolveBlobFile != null` 且 `projectDocument['retainedSources']` 非空，则读取 `projectDocument['blobs']` 中 `role == 'snapshot'` 对应本地文件字节构造 `snapshotBytes`（无 `retainedSources` 时传 `null`）；在 `:112-128` 查叶素材时若 `contribution.sourceDocumentJson != null` 改从 `contribution.sourceDocumentJson!['assets']` 查找。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`
2. `packages/studio_document/lib/timeline_graph.dart`
3. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
4. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`
5. `packages/studio_sdk/lib/studio_sdk.dart`
6. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step3_hist_pin_group_opacity_20261230_test.dart`（覆盖 T1–T5）
7. 新增 `packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`（覆盖 T6–T7）

既有测试文件与 `apps/studio_demo/**` 一律不改，既有测试原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（历史引脚视频/音频投影与在线渲染一致）**：`snapshotBytes != null` 时 `TimelineVideoGraph` 与 `resolveNestedProgramAudioContributions` 产出叶素材与源时间与旧版一致且不随在线子序列改动/删除漂移；`snapshotBytes == null` 时版本不符仍精确抛 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，在线序列缺失仍抛 `REF_NOT_FOUND`。
- **T2（历史引脚异常校验 + 嵌套历史引脚 + 上下文隔离）**：覆盖 `SOURCE_VERSION_MISSING`（缺 `retainedSources` 及快照内缺匹配 `id+version`）、`RESOURCE_BYTES_MISSING`、`RETAINED_CLOSURE_LIMIT`、`BLOB_HASH_MISMATCH`、`RETAINED_SNAPSHOT_INVALID`、`RETAINED_ORIGIN_MISMATCH`；快照内含第二层历史引脚可从同一 `snapshotBytes` 解析；验证快照内 `transitions` 仍被拒绝且外层同 `clipId` 的 `_clipAudioGainCurvesByClipId` 与实时转场不误杀历史引脚。
- **T3（历史引脚仅存于快照或在线已改的素材/效果）**：在线工程删除或修改旧叶素材后，`TimelineVideoGraph` 建图校验、`sampleLayersAt`、`resolveNestedProgramAudioContributions` 与 `resolveNestedExportAssetRefs`（`ResolvedNestedExportLeaf`）均通过快照 `assets` 成功解析旧素材，零误报 `REF_NOT_FOUND` / `ASSET_MISSING`。
- **T4（组透明度投影 `groupStack` 与共享子序列实例隔离）**：`allowOffscreenGroupOpacity: true` 时父 50% 叠加多层输出 `groupStack = [NestedOpacityGroup(groupKey: parentId, clipId: parentId, opacityQ16: 32768)]` 且各层 `opacityQ16 == 65536`；2 级嵌套携带 2 级有序 `groupKey`；共享同一子序列 `ChildC` 的两个 100% 嵌套实例 `N1`、`N2`（内含 50% 嵌套 `N_inner`）产出不同 `groupKey`（`N1/N_inner` vs `N2/N_inner`）；单层子序列不建组栈；`allowOffscreenGroupOpacity: false` 仍抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`。
- **T5（历史引脚 + 离屏组透明度 + 变速曲线组合 + 零写回）**：组合生效，输入 `ProjectDocument` 哈希零变化。
- **T6（SDK 纯 Dart 离屏组透明度像素合成 + 共享子序列实例不合并）**：直接测 `composeNestedRgbaLayerStack`：
  - 红底 + 蓝叶在 50% 组下合成到不透明黑底为 `[0, 0, 128, 255]`（精确 50%，非 75% 的 `191`）；
  - `layerCoverage: true` 为 `[0, 0, 255, 128]`；
  - 2 级嵌套（50% × 50%）为精确 25%（`64`）；
  - 共享子序列实例 `N1/N_inner`（50%）与 `N2/N_inner`（50%）独立闭合，合成到不透明黑底为精确 75%（`191`），绝不合并为 50%。
- **T7（SDK 历史引脚单叶/多叶/音频评估器与 `resolveBlobFile`）**：覆盖历史引脚单叶层（`layers.length == 1 && !isBackground`）经快照 `assets` 解析不报 `ASSET_NOT_FOUND`；覆盖 `NativeProductShellProgramAudioEvaluator` 通过 `resolveBlobFile` 与显式 `snapshotBytes` 两条路径在在线素材已删/已改时准确读取快照素材并保持 PEC 一致；覆盖 `S1NativeCpuFrameSource` 开启 `allowOffscreenGroupOpacity: true` 不误拒多层组透明度。
- **T8（全量回归、诚实门与静态检查）**：原样重跑 Step 1 & Step 2 全部测试（含 `nle/compound/`、`preview_export_consistency/`、`group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`nested_writeback_no_blob_test.dart`、`u3` 守卫 0 新增违规）；`flutter analyze` 对全部 7 个文件 0 问题；`studio_document` 零 `dart:io`；诚实门不变。

---

## 六、诚实边界与流程守则

- 本稿为 R2，只读修订规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生端到端 MP4 像素编码或真机播放验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
