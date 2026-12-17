# 视频 / 字幕轨 `mute` / `solo` · 规划（2026-12-17 Asia/Shanghai）

> 阶段：规划设计（仅文档，不改产品代码、不编码、不推送、不合入 `main`）。
> 基线：`feat/studio-foundation-20261125` = `1ddcc540`；工作区 `/workspace/studio-audio-plans-20261217`；分支 `audio/closed-items-plans-20261217`（push URL `DISABLED`）。
> **预览与导出仍然不一致。规划通过前，视频/字幕轨 `mute`/`solo` 仍在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`。**

## 1. 基线只读核对（`1ddcc540`）

1. **Schema 已具备字段**：`schemas/project.schema.json`（`packages/studio_document/lib/src/project_schema.dart` L1027–1068 / L2029–2075）中所有 `Track` 均已有布尔字段 `muted` 与 `solo`，**无需改 schema、不升 `user_version=9`**。
2. **准入拒绝点**：`packages/studio_document/lib/local_admission.dart` L197–201：对 `kind != 'audio'` 的轨道（`video` / `caption`），只要 `t['busId'] != null || t['muted'] != false || t['solo'] != false` 即拒绝 `FEATURE_NOT_IMPLEMENTED`。
3. **音频轨现有路径**：`SetAudioTrackState`（`packages/studio_document/lib/persistent_audio.dart` L37–50 / L268–281）仅处理 `kind == 'audio'` 轨；`audio_mix_recipe.dart` 与 `audio_bus.dart` 仅消费音频轨与音频总线。
4. **视频与字幕求值路径**：
   - 视频画面：`S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）与 `TimelineVideoGraph` / `s5_video_track_stack.dart` 负责单/多视频轨采样与 source-over 叠放。
   - 字幕绘制：`S1ProgramCompositor` 与 `encodeS1ProgramFrameSequence` 经 `captionEntriesFromProjectJson` 读取工程字幕并绘制。

## 2. 设计提案（请四方表决）

### Q1：写入命令与逆操作（不动 `SetAudioTrackState`，不动 `InversePatch` kind）
- 新增编辑命令，名称固定为 `SetVisualTrackMuteSolo(trackId, {required bool muted, required bool solo})`（统一文档与代码命名，不混用别名）：
  - 仅接受 `kind == 'video'` 或 `kind == 'caption'` 的轨道；对 `kind == 'audio'` 轨道拒绝（音频轨继续走既有 `SetAudioTrackState`，保证音频路径零回归）。
  - 检查目标轨道 `locked == true` 时拒绝 `FIELD_LOCKED`。
  - 走既有字段级逆操作记录（保存改前 `muted`/`solo`），支持单步撤销/重做，**不新增 `InversePatch` kind**，**不碰 `syncLock`**。

### Q2：准入层最小放开（`local_admission.dart`）
- 仅放开 `video` 与 `caption` 轨的 `muted` / `solo` 布尔值；继续对 `video`/`caption` 轨的 `busId != null` 拒绝 `FEATURE_NOT_IMPLEMENTED`。
- 多字幕轨（`captionTracks.length > 1`）与首槽非视频轨限制保持不变。
- 编码放开 `local_admission.dart` 前，先核对既有测试中是否有断言 `video`/`caption` `muted`/`solo` 拒 `FEATURE_NOT_IMPLEMENTED` 的用例，确认不触碰冻结测试并在代码审查说明中逐项记录。

### Q3：按轨种独立的 `mute` / `solo` 语义
- **独立域**：`video`、`caption`、`audio` 三类轨道各自独立计算 `solo` 集合，**互不串扰**（例如独奏一条视频轨不会静音音频轨或隐藏字幕轨；独奏音频轨也不隐藏视频轨）。
- **视频轨可见性（同序列 `video` 轨内）**：
  - 若同序列存在任意 `video` 轨 `solo == true`：仅 `solo == true && muted == false` 的视频轨参与画面采样与叠放。
  - 否则：所有 `muted == false` 的视频轨参与画面采样与叠放。
  - 若结果无任何可见视频轨：节目画布输出纯黑不透明帧（`opaqueBlackProgramRgba`），后续文件 LUT 与可见字幕仍按原顺序执行。
  - **`muted` 与 `solo` 同时为 `true` 时的优先级（请确认）**：提案采用 **`muted` 优先于 `solo`**（与音频总线 `audio_bus.dart` L428 `if (!bus.muted)` 行为一致：静音即不输出）。
- **字幕轨可见性（当前最多 1 条 `caption` 轨）**：
  - **无 `caption` 轨工程的向后兼容**：若序列 `tracks` 中未声明 `kind == 'caption'` 轨（既有测试与工程存在 `captions` 非空但无 `caption` 轨的情况），可见性判定**默认返回可见（`true`）**；仅当存在 `caption` 轨且该轨 `muted == true` 时才隐藏，避免破坏既有字幕契约测试。
  - `muted == true` 时，该字幕轨不参与节目帧字幕绘制（视为无可见字幕，不触发无字体 `S1_CAPTIONS_UNSUPPORTED` 拒绝）。
  - `muted == false`（无论 `solo` 为 `false` 还是 `true`）时正常参与节目帧字幕绘制。
  - **`S4_CAPTION_SNAPSHOT_MISMATCH` 联防**：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` L66/L72 的校验同步收口为「工程存在字幕 **且** 字幕轨可见」时才要求 `input.snapshot.captionEntries` 非空；既避免静音字幕轨过滤后误抛 `S4_CAPTION_SNAPSHOT_MISMATCH`，又保留可见字幕漏传保护。
  - **SRT / VTT / ASS 边车导出**：字幕轨隐藏过滤仅作用于节目帧合成/绘制入口（或通过显式 `visibleOnly` 参数控制），本切片**不**因字幕轨 `muted` 删除或过滤工程字幕数据，确保不误伤 SRT/VTT/ASS 边车导出的工程字幕读取（如字幕导出侧希望另加显式过滤开关，可后续另起小刀）。
- **视频轨内嵌音频（`includeEmbeddedAudioInProgramAudio`）**：
  - 提案：视频轨 `muted`/`solo` 本切片仅控制画面可见性，不改现有 `audio_mix_recipe.dart` / `audio_bus.dart` 混音规则（若需视频轨静音同步静音其内嵌音轨，请四方在评审中指明，我们再同步纳入 `audio_mix_recipe.dart`）。

### Q4：监视器与导出双出口一致
- 抽出纯 Dart 可见性判定函数（放 `packages/studio_document/lib/visual_track_visibility.dart`）：
  - `visibleVideoTrackIds(Map<String, dynamic> sequenceJson)`
  - `isCaptionTrackVisible(Map<String, dynamic> sequenceJson, [String? trackId])`（无 `caption` 轨时默认返回 `true`；存在 `caption` 轨且 `muted == true` 时返回 `false`）
- `S1NativeCpuFrameSource`（监视器与 `encodeS1ProgramFrameSequence` 共用）按 `visibleVideoTrackIds` 过滤参与叠放的视频轨，并在 L66/L72 结合 `isCaptionTrackVisible` 收口 `S4_CAPTION_SNAPSHOT_MISMATCH` 联防；节目帧字幕入口（`captionEntriesFromProjectJson(..., visibleOnly: true)` 或 `S1ProgramCompositor` 绘制入口）按 `isCaptionTrackVisible` 过滤隐藏字幕轨，保证同一交付帧上监视器 `preview_pixels` 与 `encodeS1` 预编码 YUV420 **0 差**，且不误伤边车导出。

### Q5：本切片边界与不做
- **不做** UI 轨头 M/S 按钮（先落纯文档/SDK/合成器切片，UI 入口另起小刀并与美术设计对齐）。
- **不改** `SetAudioTrackState`、`audio_bus.dart`、`prepare/poll/dispatch` / Pulse / Limiter / 声线克隆。
- **不打开** `syncLock`；不改 `schemas/project.schema.json`、`user_version=9`、冻结测试、`LICENSE.core`。
- 零新增 `dart:io`；不把 Linux 本地验收写成六端通过或预览与导出已完全一致。

## 3. 审核通过后的验收清单（仅限 Linux）

1. 文档与命令：`SetVisualTrackMuteSolo` 读写、锁定轨拒 `FIELD_LOCKED`、撤销/重做往返、`audio` 轨拒绝仍走 `SetAudioTrackState`；`local_admission` 放行 `video`/`caption` 的 `muted`/`solo` 且继续拒 `busId != null`。
2. 单/多视频轨：`muted` 隐藏单轨输出黑帧；多视频轨 `muted` 隐藏上层露出下层；`solo` 仅显示独奏轨；`muted && solo` 不输出；监视器 `preview_pixels` 与 `encodeS1` 预编码 YUV420 **0 差**，`-qp 0` **0/0/0**。
3. 字幕轨：`muted == true` 时有/无字体均不绘制且不报 `S1_CAPTIONS_UNSUPPORTED` / `S4_CAPTION_SNAPSHOT_MISMATCH`，监视器与导出 **0 差**；可见字幕漏传时仍报 `S4_CAPTION_SNAPSHOT_MISMATCH`；无 `caption` 轨但 `captions` 非空的旧工程默认可见不断契约；撤销恢复后（有字体）恢复绘制且 **0 差**；SRT/VTT/ASS 边车仍保留工程字幕。
4. 音频回归：视频/字幕轨 `mute`/`solo` 不影响音频轨导出音轨，`SetAudioTrackState` 既有测试全绿。

## 4. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应轮次 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `video-caption-track-mute-solo-plan-20261217.md` | 全文新增 | 无（视频/字幕轨 `mute`/`solo` 仅停留在准入拒 `FEATURE_NOT_IMPLEMENTED`） | 基于 `1ddcc540` 只读核对，起草视频/字幕轨 `mute`/`solo` 命令、准入、独立可见性语义与双出口一致规划，送四方审核；未编码、未推送 | 啾啾跟进待推进切片规划起草 |
| 2026-12-17 | `video-caption-track-mute-solo-plan-20261217.md` | §2 Q1/Q2/Q3/Q4、§3 项 3 | Q1 保留 `SetVideoOrCaptionTrackState`/`SetVisualTrackMuteSolo` 双名；Q3/Q4 未写明 `s1_native_cpu_frame_source.dart` L66/L72 `S4_CAPTION_SNAPSHOT_MISMATCH` 联防与无 `caption` 轨工程默认可见兼容，未写明 `local_admission` 既有测试核对与 `visibleOnly` 边界 | Q1 固定命令名为 `SetVisualTrackMuteSolo`；Q2 补充放开准入前核对既有测试且不动冻结测试；Q3/Q4 补齐 `S4_CAPTION_SNAPSHOT_MISMATCH` 仅在存在字幕且字幕轨可见时触发、无 `caption` 轨工程默认可见、字幕过滤仅限于节目帧入口或显式 `visibleOnly` 参数不误伤边车；§3 补齐对应验收项 | 四方第 1 轮评审意见（字幕导出 2 处字幕边界细节点 + 啾啾 3 条编码提醒） |
