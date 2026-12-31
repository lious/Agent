# 组 B #1（PEC）兼组 B #3 音频：`audioEqualPower` 音频等功率交叉淡化在节目音频预览与桌面离线导出的双端对齐（R2）

- **状态**：R2 规划稿（回应跨端 R1 2 项必改与音频/跨端非阻塞建议；待字幕导出、音频、跨端、美术设计 **4/4 审核同意**后方可编码）
- **目标分支**：`feat/studio-foundation-20261125`（严禁合入 `main`）
- **基线提交**：`origin/feat/studio-foundation-20261125` = `f71c2ac69142f0c997a79f0022824180eaea9600`（父提交 `05148487`，新增 R1 规划稿）；`origin/main` = `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。修订前已 `git fetch`，`/tmp/agent-repo` 工作树保持只读、未改动。
- **规划文件路径**：`docs/plans/2026-12-31-group-b-pec-audio-equal-power-crossfade-r2.md`（草稿暂存 `/workspace/agent-planning-drafts/2026-12-31-group-b-pec-audio-equal-power-crossfade-r2.md`）
- **跨账号零重叠核验**（只读核对 `05148487` 的 `docs/plans/HANDOFF.md`）：
  - 啾啾本账号：无进行中独占文件；台账写明下一步「优先评估 `audioEqualPower` 音频等功率交叉淡化或嵌套/上轨 PEC 收口」。
  - 另一账号 / 其他 Bot 未完成项：i18n 第二刀 R2（`media_settings_catalog.dart`、`workbench_catalog.dart`、`media_bin_panel.dart`、`project_asset_lifecycle_controls.dart`、`settings_capability_center.dart`）、Slice M49（`studio_desktop_shell_app.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`）、Slice A38（`inspector_audio_gain_keyframe_controls.dart`）、Slice C40（`caption_batch_diagnostics_panel.dart`）、Slice X40 R3（`compute_live_failover_runner.dart`）。
  - 组 A #4 已合入（`d937cbe5` → `e489dd65`），`professional_workbench_controller.dart` 当前无活跃认领；本切片仍**不改**该文件（见 §2.2 混音页后续项）。
  - 本切片计划改动文件与上述全部活跃认领**零重叠**，也不触碰 CapCut UI polish、快捷键、预览画布交互、i18n 文件。
- **依赖与平台守卫**：零 `pubspec.yaml` 改动、零新增依赖、Web 安全包（`studio_document`）零新增 `dart:io`；不改 native/wasm 源码与构建；不需要 `libstudio_media.so` 即可在本机以纯 Dart 单测验证核心数学（PCM 映射函数已对测试暴露）。

---

## R2 修订说明（回应 R1 审核意见）

R1（`f71c2ac6`）获美术设计、字幕导出、音频 3/4 同意，跨端指出 **2 项必改**，音频与跨端另附非阻塞建议，R2 逐项闭合：
1. **（必改 #1，跨端）`studio_sdk.dart:4997-5012` `adoptPreservedResources` 显式跳过 `audioEqualPower`**：原代码遍历所有启用转场并直接解引用 `point.secondary!`，放行 `audioEqualPower` 且视频图跳过后会抛空指针异常。R2 在 §3.2 明确将 `:4998` 改为 `if (t['enabled'] != true || t['kind'] != 'dissolve') continue;`，并纳入 T2/T6 回归验证。
2. **（必改 #2，跨端）更正 §1.1 手柄校验事实并明确文档层与运行时分层边界**：实查 `studio_document.dart:193-196` → `validator.dart:435-442` → `project_semantics.dart:338-364`，`ProjectDocument.fromJson` 与 `SetDissolve` 会严格按**正向**手柄做语义校验。R2 采纳方案二：更正 §1.1 事实，并在 §3.5(7) 明确披露文档语义层仍要求正向手柄足够（`_clipRetimeByClipId` 为产品壳扩展，不侵入 `project_semantics.dart`）；运行时音频规划器对 `pecReverse` 额外校验镜像手柄（不足仍抛 `TRANSITION_HANDLE_MISSING`）、对 `pecFreeze` 跳过运行时媒体手柄校验（在 T3 同时验证两层边界）。
3. **（采纳非阻塞建议，音频/跨端）**：
   - `transition_conflicts.dart:294`：对 `audioEqualPower` 同步允许 `track['muted'] == true`，与 `local_admission.dart` 准入保持一致；
   - `applyAudioEqualPowerCrossfadeStereoPcm`：增加 `windowStart >= destStart && windowEnd <= destStart + destFrames` 边界校验（违背抛 `TRANSITION_RANGE`），并返回新 `Float32List` 不原地修改入参；
   - `studio_sdk.dart:4443-4446`（`_requireTransformAdapter`）：仅当 `transitions` 含 `kind == 'dissolve'` 时要求视频能力 `linearDissolveV1`；
   - §2.2 明确记录已知边界：播放中修改转场参数不会触发 `program_compositor_monitor.dart:163-190, 729-739` 自动重新准备节目音频（本切片不改 UI）。

---

## §1 现状盘点（精确文件与行号，只读实查 `05148487`）

### 1.1 文档模型已定义 `audioEqualPower`，但本地准入一律拒绝
- `packages/studio_document/lib/src/project_schema.dart:1856-1861`：`transitions[].kind` 枚举为 `dissolve` / `audioEqualPower`；`:1865-1870` `missingHandlePolicy` 为 `reject` / `freeze`。
- `packages/studio_document/lib/project_semantics.dart:322-325`：`audioEqualPower` 必须位于音频轨，`dissolve` 必须位于视频轨，否则 `TRANSITION_TRACK_MISMATCH`；`:338-364` `missingHandlePolicy == 'reject'` 时校验左腿尾部余量 `after * rate` 与右腿头部余量 `before * rate`，不足记 `TRANSITION_HANDLE_MISSING`（`ProjectDocument.fromJson` 经 `studio_document.dart:193-196` → `validator.dart:435-442` → `project_semantics.dart:338-364` 会严格按**正向**手柄拒绝不足文档，`SetDissolve` 同理；而 `_clipRetimeByClipId` 倒放/定格属于产品壳扩展，因此运行时规划器仍必须按实际方向自行校验并 Fail-Closed）。
- `packages/studio_document/lib/local_admission.dart:429-469` `requireDissolveProfile`：
  - `:442-446` 要求 `kind == 'dissolve'`、`curve == 'linear'`、`missingHandlePolicy == 'reject'`，否则 `TRANSITION_PROFILE_UNSUPPORTED`；
  - `:447-450` 要求轨道为未静音视频轨；
  - `:451-460` 要求两端为启用的 asset 片段、线性 `timeMap` 且 `rate == 1`、无启用 `speedCurve`。
  - `requireLocalEditingWritable`（`:85`）调用它，因此任何含 `audioEqualPower` 的工程在编辑、`TimelineVideoGraph` 构造（`timeline_graph.dart:104`）、SDK `playTimeline`（`studio_sdk.dart:5607`）与 `exportVideo`（`:5889`）处均被拒绝。
- `packages/studio_document/lib/transition_conflicts.dart:278` `removable = kind == 'dissolve'`；`:286-291` 把 `audioEqualPower` 一律记为 `profile` 冲突；`:493-516` `removeTransitionsById` 对非 `dissolve` 抛 `TRANSITION_PROFILE_UNSUPPORTED`。

### 1.2 渲染端完全不读取 `audioEqualPower`
- `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:71-266` `prepareProgramAudio`：节目监视器播放（`program_compositor_monitor.dart:782`）与专业工作台桌面导出节目音频（`professional_workbench_controller.dart:6087`、`:6250`）共用此入口。它**不**调用 `requireLocalEditingWritable`，逐贡献生成 segment（`:172-192` 内嵌音频、`:213-233` 持久音频轨），segment 的 `destStart`/`sampleCount` 只覆盖片段自身时间线范围，完全忽略 `transitions[]`。
- `packages/studio_sdk/lib/studio_sdk.dart`：Foundation `playTimeline` 在 `:5642-5738` 自行拼 segment；`exportVideo` 在 `:5986-6075` 自行拼 `audioSegments`。两者同样忽略 `transitions[]`，且不携带 `pecAudioRetime`（倒放/定格是产品壳 sidecar，仅评估器路径支持）。
- `packages/studio_media/lib/audio_pipeline.dart:453-564` `_prepareAudio` 解码并调用 `mapProgramAudioSegmentStereoPcm`（`:43-199`，含变速、WSOLA 保调、`:191-197` 倒放/定格）；随后快路径 `mixOverlappingAudioSegmentsToSink`（`audio_mix_recipe.dart:371+`）或混音台路径 `mixProgramAudioSegmentsWithMixerToSink`（`:213+`）。混音台路径 `:403` 以 `local = t - destStart` 评估 `audioGainCurve`。
- `native/studio_media/src/audio_io.inc:33-113` `decode_audio`：先把输出整体写成静音（`:110-113`），越界或负 `startSample` 区域保持静音。因此**余量不足时若不主动检查，会静默以静音充当手柄**，必须 Fail-Closed。

### 1.3 视频图会把音频轨转场误当视频叠化
- `packages/studio_document/lib/timeline_graph.dart:386-390`（`compileDissolves` 边界）与 `:720-739`（`sample`）遍历全部 `transitions[]`，不检查 `kind`；`:725-726` 用 `_items.singleWhere` 在视频轨片段中查找左右腿。一旦准入放行 `audioEqualPower`，其左右腿是音频片段，`singleWhere` 会抛 `StateError`。
- `packages/studio_document/lib/s2_program_effects.dart:19` `s2AdmittedTransitionKinds = {'dissolve'}`；`:135-138` 收集全部 `transitions[].kind`；`exportVideo` 在 `studio_sdk.dart:5895` 调用，放行本地准入后会改抛 `S2_TRANSITION_KIND_UNSUPPORTED`。

### 1.4 现有分歧结论
- 含 `audioEqualPower` 的工程：视频预览/导出与 SDK 播放/导出以 `TRANSITION_PROFILE_UNSUPPORTED` 拒绝；节目监视器音频与工作台导出节目音频却**静默按硬切**渲染（不经准入）。这是真实的预览/导出与画面/声音不一致，且工程无法编辑。
- 混音页 `_evaluateTimelineMixCore`（`professional_workbench_controller.dart:3337+`）不读取 `transitions[]`（全文件仅 `:8370`、`:8690` 出现局部变量名 `transitions`，与文档转场无关）。

### 1.5 写入入口
- `packages/studio_document/lib/edit_algebra.dart:1618-1724` `_dissolveEdit`：`SetDissolve` 总是写 `'kind': 'dissolve'`（`:1714`），音频轨上写入后被准入拒绝。
- 检视器 `professional_nle_adapter.dart:3563-3593` `applyInspectorDissolve` 调用 `SetDissolve`；`:3552-3561` `dissolveForLeftClip` 按 `leftClipId` 匹配任意 `transitions[]` 项；`:3596-3608` `removeInspectorDissolve` 调用 `RemoveDissolve`，后者按 id 删除、不检查 kind（`:1627-1646`）。因此只要 `SetDissolve` 在音频轨上写 `audioEqualPower`，现有检视器即可写入与移除，无需改 UI 文件。

---

## §2 目标、非目标、依赖与边界

### 2.1 目标（In Scope）
1. 本地准入放行合法的 `audioEqualPower`（音频轨、线性 1x、无启用 `speedCurve`、`curve == 'linear'`、`missingHandlePolicy == 'reject'`），使含该转场的工程可编辑、可预览、可导出。
2. 节目音频三条 prepareAudio 拼段路径（产品壳评估器、SDK `playTimeline`、SDK `exportVideo`）对同一 `audioEqualPower` 生成**逐样本一致**的等功率交叉淡化：左腿 `cos(π/2·p)`、右腿 `sin(π/2·p)`，并按手柄把片段延伸到转场窗口。
3. 倒放片段按源方向镜像取手柄；定格片段的延伸区为静音；`audio.gainDb` 曲线、增益自动化、静态增益、轨道推子/声像与交叉淡化正交相乘。
4. 手柄不足、畸形配置、非线性变速一律 Fail-Closed，禁止 native 静音填充冒充手柄。
5. 提供写入路径：`SetDissolve` 作用于音频轨相邻片段时写入 `kind: 'audioEqualPower'`；`RemoveDissolve` 可删除。
6. 视频图与 S2 准入忽略/放行 `audioEqualPower`，视频画面逐字节不变。

### 2.2 明确非目标（Out of Scope，保持 Fail-Closed 或后续切片）
- **混音页离线混音与两遍 LUFS**（`professional_workbench_controller.dart`）：本切片不改。落地后混音页仍按硬切求值，与节目音频出现新的分歧；列为紧随其后的独立后续切片（控制器当前无活跃认领，可在本切片合入后立即规划）。规划与交付说明必须如实标注，不得宣称混音页已对齐。
- `missingHandlePolicy == 'freeze'`：继续 `TRANSITION_PROFILE_UNSUPPORTED`。
- 参与片段为 `piecewise`、非 1x 线性速率或挂启用 `speedCurve`：继续 `TRANSITION_PROFILE_UNSUPPORTED`（与视频叠化准入一致）。
- 嵌套序列内部或触及嵌套片段的 `audioEqualPower`：保持 `NEST_TRANSITION_UNSUPPORTED`（`nest_render_projection.dart:377-385`）。
- 视频叠化/其他原生转场不自动给链接音频加交叉淡化（`luma_wipe_test.dart:281` 既有约定不变）。
- Web 端节目音频、`audioEqualPowerVisual` 展示项（`effect_availability_display.dart:147`，保持 refused）、Phase 24「编辑切点音频交叉淡化」规划面板（仅规划、不渲染，不改）。
- 不改任何 UI 文案、Widget Key、布局（检视器成功提示仍为「已写入交叉叠化转场」，列为非阻塞文案后续）。
- 已知边界：播放中修改转场参数不会触发 `program_compositor_monitor.dart:163-190, 729-739` 重新准备节目音频（本切片不改 UI 监听逻辑）。

### 2.3 依赖与平台
- 纯 Dart；`studio_document` 新文件不引入 `dart:io`。
- 核心 PCM 处理放在 `studio_media` 的 `audio_pipeline.dart`（已是 `dart:io` 桌面库），不影响 Web 包。

---

## §3 精确技术设计

### 3.1 准入放行（`local_admission.dart:429-469`）
对每个 `t`：
- 若 `t['kind'] == 'audioEqualPower'`：要求 `curve == 'linear'`、`missingHandlePolicy == 'reject'`；轨道存在、`kind == 'audio'`（**不**因 `muted` 拒绝，静音轨本就不参与混音）；两端片段存在、`source.kind == 'asset'`、`enabled == true`、线性 `timeMap` 且 `rate == 1`、无启用 `speedCurve`。否则 `TRANSITION_PROFILE_UNSUPPORTED`。帧网格检查 `:462-467` 不变。
- `dissolve` 分支逐字保持现状（含静音视频轨拒绝）。
- 重复 pair 检查 `:439-441` 不变。

### 3.2 视频图、S2 准入与 SDK 视频转场遍历点
- `timeline_graph.dart:386` 与 `:720` 循环首行增加 `if (t['kind'] != 'dissolve') continue;`。`compileDissolves` `:692` 的 `singleWhere` 只在 `point.secondary` 来自视频叠化时执行，无需改。
- `s2_program_effects.dart:135-138` 收集 kinds 时排除 `'audioEqualPower'`。
- **`studio_sdk.dart:4997-5012`（`adoptPreservedResources`，R2 必改）**：循环首行改为 `if (t['enabled'] != true || t['kind'] != 'dissolve') continue;`，避免对合法 `audioEqualPower` 采样视频图后解引用 `point.secondary!` 抛空指针错误（或命中同时间点视频转场）。
- **`studio_sdk.dart:4443-4446`（`_requireTransformAdapter`，R2 非阻塞收口）**：改为 `(document.toJson()['transitions'] as List).any((t) => t['kind'] == 'dissolve')` 才要求视频能力 `linearDissolveV1`，避免仅含音频转场的工程被视频叠化能力位误拦。

### 3.3 冲突扫描（`transition_conflicts.dart`）
- `:286-291`：`audioEqualPower` 不再因 kind 本身记 `profile`；仅当 `curve != 'linear'`、`missingHandlePolicy != 'reject'`、轨道非音频（**允许** `track['muted'] == true`，与 `local_admission.dart` 准入一致）、或片段非线性/非 1x/挂曲线时记 `profile`。
- `removable` 保持 `kind == 'dissolve'`，`removeTransitionsById` 对 `audioEqualPower` 仍抛 `TRANSITION_PROFILE_UNSUPPORTED`，从而变速冲突时 UI 不提供「移除冲突转场并变速」按钮（`professional_nle_adapter.dart:876` 要求全部 `removable`），保持既有 UI 测试语义。用户仍可通过检视器 `RemoveDissolve` 删除。

### 3.4 写入（`edit_algebra.dart:1647-1718`）
- `SetDissolve`：根据左腿所在轨道 `kind`，音频轨写 `'kind': 'audioEqualPower'`，视频轨保持 `'dissolve'`。`:1674-1685` 的非线性/曲线前置拒绝保留并同样适用于音频。
- 结果经 `ProjectDocument.fromJson` 与 `requireLocalEditingWritable`（`:1721-1722`），语义校验负责相邻、范围、轨道匹配、窗口重叠。
- `RemoveDissolve` 不变。

### 3.5 共享纯 Dart 规划器（新增 `packages/studio_document/lib/audio_equal_power_transition.dart`，由 `studio_document.dart` 导出）
输入：文档 JSON、贡献列表（`leafClipId`、`rootTrackId`、`rootStart`、`rootDuration`、`leafSourceStart`、`leafSourceDuration`、`isNested`、`embeddedFromVideo`）、每个贡献的 `reverse` 标志（评估器取 `pecAudioRetime == 'reverse'`；SDK 路径恒 false）、`freeze` 标志。
输出：按贡献索引给出 `AudioEqualPowerSegmentPlan`：头部延伸 `headExt`、尾部延伸 `tailExt`（时间）、以及该贡献参与的窗口列表 `[{windowStart, windowEnd, role: left|right}]`。

规则：
1. 仅考虑 `enabled == true` 且 `kind == 'audioEqualPower'` 的转场。
2. 渲染端复核配置：`curve != 'linear'` 或 `missingHandlePolicy != 'reject'` → `TRANSITION_PROFILE_UNSUPPORTED`；两端不在同一音频轨、不相邻或引用缺失 → `TRANSITION_NOT_ADJACENT`；`before`/`after` 非法 → `TRANSITION_RANGE`。这样绕过准入的产品壳路径同样 Fail-Closed。
3. 若左腿或右腿没有对应贡献（被静音、禁用、solo 排除、clip mute），该转场不生效，双方保持硬切。
4. 若任一参与贡献 `isNested` 或 `embeddedFromVideo` → `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_TRANSITION_UNSUPPORTED`。
5. 参与片段若 `piecewise`、非 1x 或挂启用 `speedCurve` → `TRANSITION_PROFILE_UNSUPPORTED`。
6. 右腿头部延伸 `headExt = before`；左腿尾部延伸 `tailExt = after`。同一片段可同时是前一转场的右腿和后一转场的左腿（语义保证窗口不重叠）。
7. **手柄可用性**（非定格片段，速率 1）：
   - 正向：右腿需 `sourceRange.start >= before`；左腿需 `streamDuration - sourceRange.start - sourceRange.duration >= after`。
   - 倒放：源方向镜像。右腿头部（时间线更早）对应源更晚，需 `streamDuration - sourceRange.start - sourceRange.duration >= before`；左腿尾部（时间线更晚）对应源更早，需 `sourceRange.start >= after`。
   - 不足 → `TRANSITION_HANDLE_MISSING`。`streamDuration` 取文档资产中 `source.streamId` 对应 stream 的 `duration`；缺失或不可解析 → `TRANSITION_HANDLE_MISSING`。
   - 定格片段输出静音，不需要介质手柄，跳过运行时介质手柄检查。
   - **分层边界明确披露（R2）**：文档语义层 `project_semantics.dart:338-364`（被 `ProjectDocument.fromJson` 与 `SetDissolve` 调用）不读取产品壳 `_clipRetimeByClipId`，仍统一要求正向手柄充足；运行时规划器在此基础上对 `pecReverse` 额外校验镜像方向手柄（不足仍抛 `TRANSITION_HANDLE_MISSING`），对 `pecFreeze` 跳过运行时解码手柄校验。

### 3.6 拼段改写（三处调用点）
对有计划的贡献，在写入 segment 前：
- `newStart = rootStart - headExt`，`newEnd = rootStart + rootDuration + tailExt`。
- `destStart = sampleIndex(newStart, 48000, tiesToEven)`，`sampleCount = sampleIndex(newEnd, 48000, tiesToEven) - destStart`。
- `decodeSampleCount` 改为与 `sampleCount` 相同（速率恒为 1，源时长等于时间线时长）。
- `startSample`：正向减去 `sampleIndex(headExt)` 对应的源偏移；倒放减去尾部延伸对应的源偏移（见 §3.5 镜像关系）。精确写法：正向 `startSample -= origDestStart - destStart`；倒放 `startSample -= sampleIndex(newEnd) - origEnd`。
- `clipStart`、`sourceStart` 保持原值（增益自动化按时间线时间求值，不受影响）。
- 写入 `pecAudioEqualPower: { 'windows': [ { 'startSample': sampleIndex(windowStart), 'endSample': sampleIndex(windowEnd), 'role': 'left'|'right' } ], 'curveOriginSample': origDestStart, 'curveEndSample': origEnd }`。
- 延伸后若 `destStart < 0` 或 `destStart + sampleCount > 节目 sampleCount`：按节目范围裁剪会破坏窗口对齐，改为 Fail-Closed `AUDIO_SEGMENT_RANGE`（正常工程中转场窗口位于相邻片段内部，不会越界）。
- 无 `audioEqualPower` 的工程：规划器返回空计划，segment 字段逐字不变。

### 3.7 PCM 施加（`audio_pipeline.dart`）
在 `_prepareAudio` `:551` `mapProgramAudioSegmentStereoPcm(...)` 返回之后（变速映射、WSOLA、倒放/定格均已完成，倒放已把延伸缓冲整体反转为时间线顺序），调用新增纯函数：

```dart
Float32List applyAudioEqualPowerCrossfadeStereoPcm(
  Float32List pcm, {
  required int destStart,
  required int destFrames,
  required Object? plan,
  int sampleRate = 48000,
});
```

- `plan == null` 原样返回。
- 校验结构，非法 → `TRANSITION_PROFILE_UNSUPPORTED`；`pcm.length < destFrames * 2` → `AUDIO_PCM_INVALID`。
- 对每个窗口、每个绝对样本 `s`（`windowStart <= s < windowEnd`）：
  - `p = (s - windowStart) / (windowEnd - windowStart)`（双精度，落在 `[0, 1)`）；
  - `role == 'left'` → `g = cos(π/2 · p)`；`role == 'right'` → `g = sin(π/2 · p)`；
  - 窗口外：属于片段本体或另一端延伸区，`g = 1`。
  - 返回**新分配的 `Float32List`**（复制输入后对窗口内对应帧的 L/R 同乘 `g`，不原地修改入参缓冲）。
- `windowEnd <= windowStart`（取整后窗口为空）或 `windowStart < destStart || windowEnd > destStart + destFrames`（窗口越出段范围）→ `TRANSITION_RANGE`。
- 恒等式：同一 `s` 上左右腿 `gL² + gR² = 1`，不相关信号功率保持恒定；`p = 0.5` 时两腿各 `-3.0103 dB`。

### 3.8 `audio.gainDb` 曲线补偿
混音台路径 `:403` 用 `local = t - destStart` 评估片段本地 `audioGainCurve`。头部延伸会改变 `destStart`，因此当 segment 含 `pecAudioEqualPower` 时：
- `curveTime = (t - curveOriginSample) / 48000`，并夹紧到 `[0, (curveEndSample - curveOriginSample) / 48000]`，即手柄区沿用片段首/末关键帧值。
- 无该字段时逐字保持 `local / 48000.0`。
- 增益自动化 `automation.atTimeline` 使用绝对时间线 `t` 与原 `clipStart`，无需修改。
- 交叉淡化在混音前乘入 PCM，之后的静态增益、自动化、曲线、推子、声像、总线、限制器、两遍 LUFS 都是线性后级，故正交。

### 3.9 倒放、定格、保调正交性
- 倒放：延伸后的源窗口为 `[S0 - tailExt, S0 + D + headExt)`（倒放时头部对应源更晚），解码后整体反转，手柄落在正确的时间线一侧；增益按时间线窗口施加，与方向无关。
- 定格：`pecAudioRetime == 'silence'` 输出全零，交叉淡化后仍为零。
- 保调：参与片段速率恒为 1，WSOLA 不改变时长；允许 `preservePitch == true`。

### 3.10 不变量
- 不含 `audioEqualPower` 的工程：三条路径 segment 与 PCM 逐样本不变。
- 视频画面：`audioEqualPower` 不进入视频采样，画面与无该转场时一致。
- 预览与导出：产品壳监视器与工作台导出共用评估器；SDK 播放与 SDK 导出共用同一规划器与同一 PCM 函数。

---

## §4 Fail-Closed 守卫矩阵

| 场景 | 位置 | 错误码 | 处理 |
| --- | --- | --- | --- |
| `audioEqualPower` 在非音频轨 | 语义 / 准入 | `TRANSITION_TRACK_MISMATCH` / `TRANSITION_PROFILE_UNSUPPORTED` | 保持 |
| `missingHandlePolicy == 'freeze'` | 准入 + 规划器 | `TRANSITION_PROFILE_UNSUPPORTED` | 保持拒绝 |
| `curve != 'linear'` | 准入 + 规划器 | `TRANSITION_PROFILE_UNSUPPORTED` | 保持拒绝 |
| 参与片段 piecewise / 非 1x / 启用 speedCurve | 准入 + 规划器 | `TRANSITION_PROFILE_UNSUPPORTED` | 保持拒绝 |
| 手柄不足（含倒放镜像方向） | 规划器 | `TRANSITION_HANDLE_MISSING` | 新增渲染端检查，禁止静音填充 |
| 不相邻 / 引用缺失 | 规划器 | `TRANSITION_NOT_ADJACENT` | 新增 |
| 窗口非法或取整后为空 | 规划器 / PCM 函数 | `TRANSITION_RANGE` | 新增 |
| 触及嵌套或内嵌视频音频贡献 | 规划器 | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_TRANSITION_UNSUPPORTED` | 保持 |
| 延伸后越出节目范围 | 拼段 | `AUDIO_SEGMENT_RANGE` | 新增 |
| `pecAudioEqualPower` 结构畸形 | PCM 函数 | `TRANSITION_PROFILE_UNSUPPORTED` | 新增 |
| 一端被静音/禁用/solo 排除 | 规划器 | 无错误 | 该转场不生效，保持硬切 |
| `removeTransitionsById` 指定 `audioEqualPower` | `transition_conflicts.dart` | `TRANSITION_PROFILE_UNSUPPORTED` | 保持不可批量移除 |

---

## §5 UI 诚实文案与既有测试断言同步清单

### 5.1 UI 文案
- 全仓检索 `audioEqualPower`、`等功率`、`音频交叉淡化`、`音频转场`、`TRANSITION_PROFILE_UNSUPPORTED`：UI 中没有声称「音频等功率转场未接入节目音频」的诚实横幅或徽章。
- `professional_nle_adapter.dart:2785-2786` 拒绝文案「交叉叠化转场不被支持：仅支持 1 倍线性速率且未挂变速曲线的视频片段」对音频轨非线性拒绝仍基本成立；成功文案「已写入交叉叠化转场」（`:3590`）不改，列为非阻塞后续。
- Phase 24 面板（`phase6_workbench_panels.dart:3592`）写明「未运行 FFmpeg」，与本切片无关，不改。
- `u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 不涉及本错误码语义变化，纳入回归。

### 5.2 既有测试（全仓检索结果）
| 文件 | 现状断言 | 同步方式 |
| --- | --- | --- |
| `packages/studio_document/test/group_b_auto_close_move_mode_20261230_test.dart:575-607` | 含合法 `audioEqualPower` 的工程执行 close 被 `TRANSITION_PROFILE_UNSUPPORTED` 拒绝、零写入 | 改为：合法 `audioEqualPower` 不再因 profile 被准入拒绝；若 close 因其他原因拒绝，断言其真实错误码；另加一条 `freeze` 策略仍拒绝的用例 |
| `packages/studio_document/test/group_b_retime_transition_handle_20261230_test.dart:212-240` | `audioEqualPower` 被扫描为冲突、`removable == false`、含 `profile` 原因；`removeTransitionsById` 抛 `TRANSITION_PROFILE_UNSUPPORTED` | 合法 1x 夹具不再产生冲突：改为断言冲突为空；另构造 2x 夹具断言仍为 `profile` 冲突、`removable == false`；`removeTransitionsById` 仍拒绝的断言保留 |
| `packages/studio_editor_ui/test/workbench/group_b_retime_transition_handle_20261230_test.dart:321-356` | 2.0x 音频 `audioEqualPower` 非可移除、无移除按钮 | 预期不变（`removable` 保持 false），回归确认 |
| `packages/studio_document/test/luma_wipe_test.dart:281-323` | 亮度擦除不自动引入 `audioEqualPower` | 不变，回归 |
| `packages/studio_document/test/effects/effect_availability_display_test.dart:70-73` | `audioEqualPowerVisual` 不可用 | 不变，回归 |
| `packages/studio_sdk/test/preview_export_consistency/speed_curve_compositor_and_audio_pec_20261217_test.dart:469-484` | 变速曲线片段 `setDissolve` 拒绝 | 不变（视频叠化），回归 |
| `apps/studio_web/test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart:947-951` | 禁用片段叠化 `TRANSITION_PROFILE_UNSUPPORTED` | 不变，回归 |
| `packages/studio_contracts/test/commercial_distinct_exc_refuse_linux_test.dart:1818-1821` | 错误码字符串存在 | 不变 |
| S2 `S2_TRANSITION_KIND_UNSUPPORTED` 系列测试 | 针对 `dipToColor`/`wipe` 等非法 kind | 不变，回归 |

---

## §6 验证矩阵（T1–T9）

- **T1 准入与写入**（`studio_document` 新测试）：合法 `audioEqualPower` 通过 `requireLocalEditingWritable`；`SetDissolve` 在音频轨写 `audioEqualPower`、视频轨仍写 `dissolve`；`RemoveDissolve` 删除；`freeze`、piecewise、2x、speedCurve、非音频轨仍 `TRANSITION_PROFILE_UNSUPPORTED`；冲突扫描对合法项为空、对 2x 项为不可移除 profile 冲突。
- **T2 视频图、S2 与 SDK 遍历点不受影响**：含 `audioEqualPower` 的单视频轨工程 `TimelineVideoGraph.sample` / `compileDissolves` 不抛错且与删除该转场后的配方逐字段相等；`admitS2ProgramEffectsFromProjectJson` 放行；`adoptPreservedResources` 跳过 `audioEqualPower` 不抛空指针；仅含 `audioEqualPower` 的工程不要求 `linearDissolveV1`。
- **T3 规划器数学与两层手柄边界**：正向与倒放的头/尾延伸、`destStart`/`sampleCount`/`startSample` 期望值；非零 `sourceIn`；正向手柄不足被 `fromJson` 拒绝、倒放镜像手柄不足被运行时规划器以 `TRANSITION_HANDLE_MISSING` 拒绝；手柄恰好足够与差 1 个采样；一端静音时不生效（且静音轨不产生伪冲突）；嵌套拒绝。
- **T4 PCM 等功率**（`studio_media`，直接调用 `applyAudioEqualPowerCrossfadeStereoPcm`，无需 native）：左右腿常量信号在窗口内逐样本等于 `cos`/`sin` 参考值（误差 ≤ 1e-6），功率和为 1；窗口外增益 1；立体声 L/R 不互换；不原地改写入参缓冲；窗口越出段范围抛 `TRANSITION_RANGE`；畸形计划 Fail-Closed。
- **T5 正交性**：倒放后施加（先反转再按时间线窗口加窗）；定格静音保持零；`preservePitch == true` 且速率 1；`audio.gainDb` 曲线在头部延伸后仍按原片段本地时间求值并在手柄区夹紧；静态增益与自动化相乘。
- **T6 预览 == 导出**：同一文档分别经评估器拼段逻辑与 SDK 播放/导出拼段逻辑生成的 segment（去除 `path`）逐字段相等，且经同一 PCM 函数后逐样本相等。以纯函数/可注入方式测试，不依赖 `libstudio_media.so`；若某路径必须 native 解码，如实标注未做端到端 PCM 比对。
- **T7 回归**：§5.2 全部文件；`studio_media` 音频 PCM 测试（`clip_retime_audio_pcm_20261231_test.dart`、`clip_preserve_pitch_audio_pcm_20261231_test.dart`、`group_b_audio_pipeline_mixer_test.dart`）；`studio_editor_ui` 混音 varispeed 测试；`u3` 守卫 12/12。
- **T8 Web**：`flutter test --platform chrome` 运行 Web 守卫与 `group_b_audio_pec_20261228_test.dart`（wasm compositor 零 `dart:io`），确认 `studio_document` 新文件不引入 `dart:io`。
- **T9 静态分析**：`dart analyze` / `flutter analyze` 对改动包 0 新增问题。

---

## §7 改动文件与回滚

### 7.1 文件清单
1. `packages/studio_document/lib/local_admission.dart`（准入放行）
2. `packages/studio_document/lib/timeline_graph.dart`（跳过非 dissolve）
3. `packages/studio_document/lib/s2_program_effects.dart`（S2 放行 `audioEqualPower`）
4. `packages/studio_document/lib/transition_conflicts.dart`（冲突扫描）
5. `packages/studio_document/lib/edit_algebra.dart`（音频轨 `SetDissolve` 写 `audioEqualPower`）
6. `packages/studio_document/lib/audio_equal_power_transition.dart`（新增共享规划器）
7. `packages/studio_document/lib/studio_document.dart`（导出新文件）
8. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`（拼段改写）
9. `packages/studio_sdk/lib/studio_sdk.dart`（`playTimeline`/`exportVideo` 拼段改写、`adoptPreservedResources:4998` 跳过非 `dissolve`、`_requireTransformAdapter:4443` 仅对 `dissolve` 校验 `linearDissolveV1`）
10. `packages/studio_media/lib/audio_pipeline.dart`（PCM 施加与曲线补偿）
11. 新增测试：`packages/studio_document/test/group_b_pec_audio_equal_power_admission_20261231_test.dart`、`packages/studio_media/test/group_b_pec_audio_equal_power_pcm_20261231_test.dart`、`packages/studio_sdk/test/preview_export_consistency/group_b_pec_audio_equal_power_program_audio_20261231_test.dart`
12. 同步既有测试：`group_b_auto_close_move_mode_20261230_test.dart`、`group_b_retime_transition_handle_20261230_test.dart`（document）

不改：`professional_workbench_controller.dart`、任何 UI 面板、`pubspec.yaml`、native/wasm。

### 7.2 回滚
- 每个文件独立提交；回滚时按提交逆序 `git revert`，先测试后实现。
- 新增文件直接删除并移除导出。
- 回滚后 `audioEqualPower` 恢复为本地准入一律 `TRANSITION_PROFILE_UNSUPPORTED`，节目音频恢复硬切。
