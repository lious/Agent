# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 3 — 历史引脚快照渲染与离屏组透明度合成（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前序基线**：
  - Step 1：`docs/plans/group-b-i007-speed-compound-nesting-step1-20261230-r3.md`（已落地 `3e2c4038`）
  - Step 2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r6.md`（已落地 `97f09b6f`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `b264d5d27aa73c8798d88617b28352fc85b89b56`。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`STORE` = `packages/studio_store/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`。
- **环境说明**：本机无 `libstudio_media.so`，文档层投影、快照解析与离屏组透明度纯 Dart 像素合成均可在本机实测；不宣称原生 MP4 像素编码或真机播放验收。

---

## 一、现状核查（按 `b264d5d2` 只读审计）

1. **历史引脚（`retainedSources`）在渲染投影中被统一拒绝**：
   - `_retainSequenceDefinition`（`DOC/nest_edit.dart:791-825, 999-1007`）将修改前整份工程保存为 `before.canonicalJson` 快照 blob（`role: 'snapshot'`，`packagePath: 'snapshots/<hash>'`），并在 `retainedSources` 登记 `{kind, id, version, definitionBlobHash, dependencyBlobHashes}`（无内联 JSON，`schemas/project.schema.json:3830-3855`）。
   - `DOC/open_nested.dart:60-120` 已有完整历史引脚解析与 6 项校验（`SOURCE_VERSION_MISSING`、`RESOURCE_BYTES_MISSING`、1 MiB `RETAINED_CLOSURE_LIMIT`、`BLOB_HASH_MISMATCH`、`RETAINED_SNAPSHOT_INVALID`、`RETAINED_ORIGIN_MISMATCH`）；原生侧 `STORE/blob_store.dart:566-586` 已提供 `loadDeclaredSnapshotBytes(doc, blobStore)`，`SDK/studio_sdk.dart:92, 114` 持有 `BlobStore? _blobs`。
   - 当前 `DOC/nest_render_projection.dart:174-202`（`_resolveOnlineChildSequence`）在视频、画布校验、音频、导出资产 ref 四处（`:546, 681, 893, 1002, 1080`）遇到 `version != liveVersion` 一律抛 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`。
2. **父嵌套片段透明度 `< 1` 叠加多层子序列被统一拒绝**：
   - `DOC/nest_render_projection.dart:757-766` 对 `parentOpacityQ16 < 65536 && subLayers.length > 1` 抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`，因逐层乘透明度会把两层不透明 50% 叠成 75%（`1 - 0.5×0.5`）。
   - `SDK/studio_sdk.dart:3936-4012` 的 `_composeNestedVideoLayers` 已用 Dart 逐层底→顶做直通 alpha source-over 合成，具备引入离屏透明 RGBA 缓冲栈实现精确组透明度的条件。

---

## 二、范围与非目标

### 本切片范围（Step 3A：历史引脚快照渲染 + 离屏组透明度合成）
1. **历史引脚快照渲染投影（视频、节目音频、导出资产 ref 统一支持）**：
   - 为 `resolveNestedVideoLayersAt`、`resolveNestedProgramAudioContributions`、`resolveNestedExportAssetRefs`、`validateNestedClipForRender` 与 `TimelineVideoGraph` 新增可选参数 `Map<String, List<int>>? snapshotBytes`（**默认 `null`**）：
     - `snapshotBytes == null` 时严格保持 Step 2 行为（历史引脚抛 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，既有 Step 2 测试零破坏）；
     - `snapshotBytes != null` 时，按与 `DOC/open_nested.dart:60-120` 完全一致的校验顺序与错误码解析 `retainedSources` 快照文档，并将该子树的查找上下文（`sequences`、`retainedSources`、`effects`、`assets`）切换至快照文档（父嵌套片段自身的 `opacity`/`transform2d`/`timeMap` 仍取自外层文档）；快照内部的嵌套历史引脚复用同一 `snapshotBytes` 映射。
   - 在 `ResolvedNestedVideoLayer` / `TimelineVideoPoint` 与 `ResolvedNestedAudioContribution` 上增加可选 `Map<String, dynamic>? sourceDocumentJson`（仅历史引脚叶层非空，在线层为 `null`），使 `_composeNestedVideoLayers` 与音频段构建在叶素材/效果仅存于历史快照时从快照文档读取，不误报 `ASSET_MISSING`。
   - `StudioWorkspace`（`SDK/studio_sdk.dart`）、`S1NativeCpuFrameSource` 与 `ProductShellProgramAudioEvaluator` 透传 `snapshotBytes`（当 `_blobs != null` 且工程 `retainedSources` 非空时调用 `loadDeclaredSnapshotBytes`）。
2. **离屏组透明度合成（解除桌面/Dart 路径 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`）**：
   - 为 `resolveNestedVideoLayersAt` 与 `TimelineVideoGraph` 新增可选参数 `bool allowOffscreenGroupOpacity = false`（**默认 `false`**，保持既有 Step 2 测试与 Web 路径零破坏）：
     - `allowOffscreenGroupOpacity == false` 时保持原拒绝 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；
     - `allowOffscreenGroupOpacity == true` 时，当某层嵌套片段 `parentOpacityQ16 < 65536` 且子层数 `> 1`，不再将其 `parentOpacityQ16` 乘入各子层，改为向子层 `groupStack`（外→内 `List<NestedOpacityGroup>`，含 `clipId` 与 `opacityQ16`）追加一组记录（单层子序列仍沿用原逐层乘法，输出逐值不变）。
   - 提取纯 Dart 可单测函数 `composeNestedRgbaLayerStack({required int width, required int height, required List<NestedRenderedRgbaLayer> layers, required bool layerCoverage})`（由 `_composeNestedVideoLayers` 调用）：维护离屏透明 RGBA 缓冲栈——进入新 `NestedOpacityGroup` 时压栈透明缓冲，离开时将栈顶缓冲 alpha 乘以 `group.opacityQ16`（`((a * op) + 32768) >> 16`）再以直通 alpha source-over 合成回父缓冲；支持多层嵌套组由内而外闭合。
   - `_previewTimelineDocument`、单轨播放与 `S1NativeCpuFrameSource` 构造 `TimelineVideoGraph` 时开启 `allowOffscreenGroupOpacity: true`。
   - **Web 保持诚实**：`apps/studio_web/lib/wasm_program_compositor.dart` 不改，仍保持 `allowOffscreenGroupOpacity: false` 与 `layers.length > 1` 显式拒绝 `WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED`。

### 非目标（留给后续切片）
- 不开放嵌套片段自身光栅/调色/遮罩效果（`NEST_CLIP_EFFECT_UNSUPPORTED`）、快照级效果（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）、切变（`NEST_TRANSFORM_SHEAR`）或嵌套音频变速曲线/增益自动化（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`）。
- 不修改 `apps/studio_web/lib/wasm_program_compositor.dart`、`open_nested.dart`、schema、`u3` 白名单或任何既有测试文件。
- 不翻转诚实门 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。

---

## 三、目标设计

### 3.1 `DOC/nest_render_projection.dart`
1. **新增值对象 `NestedOpacityGroup`**：`const NestedOpacityGroup({required this.clipId, required this.opacityQ16})`（支持值相等）。
2. **`ResolvedNestedVideoLayer` 新增可选字段**：
   - `final List<NestedOpacityGroup> groupStack;`（默认 `const []`，外→内有序）；
   - `final Map<String, dynamic>? sourceDocumentJson;`（在线层为 `null`，历史引脚叶层指向对应解析后的快照 JSON）。
3. **`ResolvedNestedAudioContribution` 新增可选字段**：
   - `final Map<String, dynamic>? sourceDocumentJson;`（历史引脚叶音频指向快照 JSON，在线层为 `null`）。
4. **历史引脚解析 `_resolveChildSequence(d, seqId, pinnedVersion, {Map<String, List<int>>? snapshotBytes})`**：
   - 若在线序列存在且 `liveSeq['version'] == pinnedVersion` → 返回 `(doc: d, sequence: liveSeq, fromSnapshot: false)`；
   - 若 `snapshotBytes == null` → 抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，与 Step 2 逐字一致）；
   - 若 `snapshotBytes != null` → 在 `d['retainedSources']` 查找 `kind == 'sequence' && id == seqId && version == pinnedVersion`（须唯一，否则抛 `SOURCE_VERSION_MISSING`），按 `open_nested.dart:78-115` 同序校验：`snapshotBytes[hash]` 缺失抛 `RESOURCE_BYTES_MISSING`、字节数 `> 1048576` 抛 `RETAINED_CLOSURE_LIMIT`、SHA-256 不符抛 `BLOB_HASH_MISMATCH`、严格 JSON 解码失败抛 `RETAINED_SNAPSHOT_INVALID`、`origin` 不符抛 `RETAINED_ORIGIN_MISMATCH`；`ProjectDocument.fromJson` 校验后取匹配 `id` + `version` 的序列，返回 `(doc: snapJson, sequence: snapSeq, fromSnapshot: true)`；对同一次投影内的 `(hash)` 做内存缓存避免重复解析 JSON。
5. **组透明度投影**：
   - `resolveNestedVideoLayersAt(..., {Map<String, List<int>>? snapshotBytes, bool allowOffscreenGroupOpacity = false})`；
   - 当 `parentOpacityQ16 < 65536 && subLayers.length > 1`：
     - 若 `!allowOffscreenGroupOpacity` → 抛 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；
     - 若 `allowOffscreenGroupOpacity` → 递归子层时传 `effectiveParentOpacityQ16 = 65536`（不乘入子层），并给该子树每条产出层的 `groupStack` 前置 `NestedOpacityGroup(clipId: nestClipId, opacityQ16: parentOpacityQ16)`；
   - 当 `subLayers.length == 1` → 仍直接按 Step 2 乘入单层 `opacityQ16`（不建离屏组，零额外分配）。
   - `resolveNestedExportAssetRefs(d, {String? onlyNestClipId, Map<String, List<int>>? snapshotBytes})` 与 `resolveNestedProgramAudioContributions(d, {Map<String, List<int>>? snapshotBytes})` 同步透传 `snapshotBytes`；`NestedExportAssetRef` 新增可选 `sourceDocumentJson` 供 `adoptPreservedResources` 与 `exportVideo` 探测历史叶素材。

### 3.2 `DOC/timeline_graph.dart`
- `TimelineVideoPoint` 新增可选命名字段 `this.groupStack = const []`、`this.sourceDocumentJson`（保持位置参数 100% 向后兼容）。
- `TimelineVideoGraph` 构造函数新增可选命名参数 `Map<String, List<int>>? snapshotBytes`、`bool allowOffscreenGroupOpacity = false`，并在构造校验、`sampleLayersAt`、`sampleFrame` 中透传至 `nest_render_projection.dart`。

### 3.3 `SDK/studio_sdk.dart`、`SDK/s1_native_cpu_frame_source.dart`、`SDK/product_shell_program_audio_evaluator.dart`
1. **纯 Dart 离屏组透明度合成器 `composeNestedRgbaLayerStack`**（导出于 `SDK/s1_native_cpu_frame_source.dart` 或 `SDK/studio_sdk.dart`，不依赖 `dart:io` / 原生库）：
   - 维护栈 `List<({NestedOpacityGroup group, Uint8List buffer})>`，底为 `canvas`（`layerCoverage ? transparent : opaqueBlack`）；
   - 遍历 `layers`：计算当前层 `layer.groupStack` 与活跃栈的最长公共前缀 `common`（按 `clipId`）；
   - 将深度 `> common` 的活跃组从栈顶由内而外弹出：缩放该组 `buffer` 的 alpha 通道 `a = ((a * group.opacityQ16) + 32768) >> 16`，再 `_composeStraightAlphaOver(parentBuffer, buffer)`；
   - 将 `layer.groupStack` 中深度 `>= common` 的新组依次压栈（分配透明 `Uint8List(width * height * 4)`）；
   - 将当前层 RGBA 合成到栈顶缓冲（栈空则合成到 `canvas`）；
   - 循环结束后将栈中剩余组由内而外全部弹出并合成回 `canvas`。
   - **数学验证**：子序列背景层 `[255, 0, 0, 255]` + 叶层 `[0, 0, 255, 255]` 置于 `opacity = 0.5`（`32768`）父嵌套组，先在透明组缓冲合成为 `[0, 0, 255, 255]`，退组时 alpha 缩放为 `128`（50%），叠到不透明黑底得 `[0, 0, 128, 255]`（50% 覆盖），而非逐层乘法的 `191`（75%）。
2. **`_composeNestedVideoLayers`（`SDK/studio_sdk.dart:3936`）**：
   - 每个叶层若 `layer.sourceDocumentJson != null`，构造/缓存对应的 `ProjectDocument` 传入 `previewAssetSource`、`_applyStillAlphaIfAny`、`_applyClipMaskIfAny`；
   - 解码各层 RGBA 后交由 `composeNestedRgbaLayerStack` 合成。
3. **快照字节透传**：
   - `StudioWorkspace` 新增私有 `_loadSnapshotBytesFor(ProjectDocument doc)`：仅当 `_blobs != null` 且 `retainedSources` 非空时调用 `loadDeclaredSnapshotBytes(doc, _blobs!)`，否则返回 `null`；
   - 在 `_previewTimelineDocument`、单轨播放、`adoptPreservedResources`、`playTimeline`、`exportVideo` 及 `S1NativeCpuFrameSource` / `ProductShellProgramAudioEvaluator` 构造处透传 `snapshotBytes` 与 `allowOffscreenGroupOpacity: true`。

---

## 四、修改文件清单（仅编码阶段修改）

1. `packages/studio_document/lib/nest_render_projection.dart`：新增 `NestedOpacityGroup`、历史引脚 `snapshotBytes` 解析（复用 `open_nested` 同序校验 + 内存缓存）、`allowOffscreenGroupOpacity` 组栈投影、`sourceDocumentJson` 字段。
2. `packages/studio_document/lib/timeline_graph.dart`：`TimelineVideoPoint` 补 `groupStack`/`sourceDocumentJson`；`TimelineVideoGraph` 接纳可选 `snapshotBytes` 与 `allowOffscreenGroupOpacity`。
3. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：导出纯 Dart `NestedRenderedRgbaLayer` 与 `composeNestedRgbaLayerStack`；透传 `snapshotBytes` 与 `allowOffscreenGroupOpacity: true`。
4. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`：透传可选 `snapshotBytes` 并在 `nestedAudioSegmentFields` 中对历史引脚叶片段使用 `sourceDocumentJson`。
5. `packages/studio_sdk/lib/studio_sdk.dart`：`_loadSnapshotBytesFor`、`_composeNestedVideoLayers` 接入 `composeNestedRgbaLayerStack` 与 `sourceDocumentJson`；预览/播放/导出/`adoptPreservedResources` 透传 `snapshotBytes` 与 `allowOffscreenGroupOpacity: true`。
6. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step3_hist_pin_group_opacity_20261230_test.dart`（覆盖 T1–T5 文档层）。
7. 新增 `packages/studio_sdk/test/group_b_i007_step3_offscreen_group_opacity_sdk_20261230_test.dart`（覆盖 T6–T7 纯 Dart 离屏组透明度像素合成与历史引脚音频 PEC）。

既有测试文件一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（历史引脚视频与音频投影与在线渲染一致）**：构造保留旧版子序列快照的 `retainedSources` + `snapshotBytes`，验证 `TimelineVideoGraph(..., snapshotBytes: ...)` 的 `sampleLayersAt` 与 `resolveNestedProgramAudioContributions(..., snapshotBytes: ...)` 产出叶素材与源时间与旧版在线渲染逐值一致，且不随新版在线子序列改动漂移；`snapshotBytes == null` 时仍报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`。
- **T2（历史引脚 6 项异常校验 + 嵌套历史引脚）**：缺失 `retainedSources` 报 `SOURCE_VERSION_MISSING`；缺字节报 `RESOURCE_BYTES_MISSING`；超 1 MiB 报 `RETAINED_CLOSURE_LIMIT`；哈希不符报 `BLOB_HASH_MISMATCH`；非法 JSON 报 `RETAINED_SNAPSHOT_INVALID`；`origin` 不符报 `RETAINED_ORIGIN_MISMATCH`；快照内含第二层历史引脚可从同一 `snapshotBytes` 正常解析。
- **T3（历史引脚仅存于快照的素材与效果）**：新版在线工程删除旧叶素材后，历史引脚的 `ResolvedNestedVideoLayer.sourceDocumentJson`、`ResolvedNestedAudioContribution.sourceDocumentJson` 与 `resolveNestedExportAssetRefs` 均能正确解析旧素材与效果。
- **T4（组透明度投影 `groupStack`）**：`allowOffscreenGroupOpacity: true` 时，父透明度 50% 叠加「不透明背景层 + 叶层」不再报错，两层 `opacityQ16 == 65536` 且均携带 `groupStack = [NestedOpacityGroup(clipId: parentId, opacityQ16: 32768)]`；2 层嵌套（外 50% × 内 50%）携带 2 级有序 `groupStack`；单层子序列保持 `groupStack.isEmpty` 与原逐层乘法；`allowOffscreenGroupOpacity: false` 仍报 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`。
- **T5（历史引脚 + 离屏组透明度 + 变速曲线组合 + 零写回）**：历史引脚嵌套带 50% 透明度与视频变速曲线同时生效，输入 `ProjectDocument` 哈希零变化。
- **T6（SDK 纯 Dart 离屏组透明度像素合成精度）**：在 `SDKTEST` 直接调用 `composeNestedRgbaLayerStack`：
  - 两层全不透明画面（红底 + 蓝叶）在 50% 组下合成到不透明黑底，像素为 `[0, 0, 128, 255]`（精确 50%，绝非 75% 的 `191`）；
  - `layerCoverage: true` 时输出透明底 `[0, 0, 255, 128]`；
  - 2 级嵌套组（外 50% × 内 50%）由内而外闭合，像素为精确 25%（`64`）。
- **T7（SDK 历史引脚音频 PEC 一致性）**：在 `SDKTEST` 验证带 `snapshotBytes` 的历史引脚工程经 `ProductShellProgramAudioEvaluator` 产出与文档层一致的音频段，且 `S1NativeCpuFrameSource` 开启 `allowOffscreenGroupOpacity: true` 不误拒多层组透明度。
- **T8（全量回归、诚实门与静态检查）**：原样重跑 Step 1 & Step 2 全部测试（含 `nle/compound/`、`preview_export_consistency/`、`group_b_i007_step2_nest_render_sdk_20261230_test.dart`、`nested_writeback_no_blob_test.dart`、`u3` 守卫 0 新增违规）；`flutter analyze` 对全部 7 个修改/新增文件 0 问题；`studio_document` 零 `dart:io`；诚实门保持不变。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读审计并起草规划；产品代码未修改，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，不宣称原生端到端 MP4 像素编码或真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
