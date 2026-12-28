# 候选规划：D5 专业音频混音与后期（P-017、P-018、P-019、P-020，R4）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R3 复审中美术设计不通过，现修订为 **R4（待 4/4 复审）**。R3 已被 R4 取代。
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-017（不含总线，且结果只落在混音页）、P-018、P-019、P-020
- **双总清单归属**：组 B 第 3 项音频专项线收口；组 B 第 1 项 PEC（本切片结果不进入节目声音与导出，节目声音接线单独送审，不把 P-017 或 PEC 写成由本切片收口）；组 A 第 1 项 Undo/Redo。

## 一、现状（对照 `6c25c604` 源码）

### P-017 多轨 Mixer、总线、自动化 — 部分

- 「混音」页标题：「源 PCM 通道试听求值（非完整时间线离线混音，尚未连接设备输出）」。
- `mix()`（`professional_workbench_controller.dart:1541（基线 6c25c604）`）对每条音轨只取该轨第一个已有 PCM 的片段，不按时间线位置对齐，也没有总线层级界面。
- **增益关系（源码核实）**：混音页推子写入 `data['mixer'][trackId]['gain']`，`mix()` 读该值并缺省回落至 `t.gainDb`；而节目音频求值与指纹（`studio_sdk.dart` 的 `SetClipGain` / `SetMasterAudio`、`program_audio_contributions.dart`）读取的是文档轨道 `gainDb` 与片段 `gainDb`，**没有读取 `data['mixer']`**。
- **独奏规则（源码核实）**：`program_audio_contributions.dart:50-55`（注释写明对齐产品会话 `trackAudible`）：静音优先；当任一轨 `solo == true` 时，只有 `solo == true && muted != true` 的轨可听（静音的独奏轨不可听，但其 `solo` 标记仍会使非独奏轨不可听）。
- **混音条与轨道头不一致（源码核实）**：`audio_mixer_keyframes_strip.dart:8-10, 395-397` 对视频/字幕轨静音与独奏仍返回 `FEATURE_NOT_IMPLEMENTED`，而轨道头 `setTrackMuteSolo` 已支持。

### P-018 EQ / 压缩 / 降噪 — 部分

- 混音页每轨 `eq`、`compressor`、`gate` 仅是开关，使用默认参数，不能调频段、阈值或比率。
- Phase 13「音频动态效果链」是 `AudioFxChainPlanner` 演示规划器，只编译滤镜图字符串。无音频降噪处理结果进入节目声音。

### P-019 Auto-Ducking 与 Beat Markers — 部分

- 混音页「自动闪避（双路 PCM）」开关走真实 `AutoDuckingProcessor`，需两路真实 PCM。
- Phase 15「音频侧链闪避」使用固定 `musicDurationSec = 6.0`、固定语音区间 1.5–3.5 秒及固定响度数值，是演示规划。
- 「节拍踩点检测 → 时间线标记」`detectBeats` 使用真实 PCM 直接写入会话标记，无先提案再确认流程。

### P-020 LUFS 标准化 / true-peak — 部分

- 节目声音有可选 true-peak limiter（`ProgramLimiterChoice`，默认关闭，不宣称 V-024 或 I-060）。
- `professional_workbench_controller.dart:7081（基线 6c25c604）` 的 `planLoudnessConform` 使用写死的 `_phase21ConformInput()`（`integratedLufs: -9.5`、`shortTermLufs: -9.4`、`truePeakDbTp: -0.2`）并经 `commitProfessional` 写入撤销历史，不是真实 PCM 测量。未在默认导出路径接入两遍 LUFS 标准化。

## 二、本规划范围

1. **P-017 时间线混音（结果落点、规则与纳入项已定）**：
   - 新增按时间线位置对齐的离线混音求值，逐轨合并该轨全部有 PCM 的音频片段，按 `startUs`、`sourceInUs`、`durationUs`、`rate` 对齐叠加；保留现有单片段试听求值并标明「试听」。
   - **结果落点（已定）**：本次新增的时间线离线混音结果**只显示在混音页内**（展示合并时长、峰值电平、RMS、积分响度与可听轨清单，并标明「仅混音页离线求值，未连接设备播放，未进入节目预览与导出」）。**不进入节目预览与导出**；因此**不把 P-017 或 PEC 写成由本切片收口**，节目声音接线单独规划并送 4/4 审核。
   - **独奏规则（已定）**：严格沿用 `trackAudible`（`program_audio_contributions.dart:50-55`）：静音优先；任一轨独奏时，只有独奏且未静音的轨可听；静音的独奏轨本身不输出，但仍使非独奏轨不可听。
   - **增益关系（R4 已定）**：本次混音页离线求值中，轨级推子读取 `data['mixer'][trackId]['gain']`（缺省回落至轨道 `t.gainDb`），再与该片段按下列规则得到的片段增益做 dB 相加。
     - 会话片段 `gainDb` 存在，并且会保存。`workbench_session.dart` 的 `toProjectJson()` 在 `clips` 里写入 `'gainDb': c.gainDb`（基线 `6c25c604` 约第 2452 行）。导出克隆把它钉进 `clipGainsByClipId[clipId].staticDb`。R3 写「该字段不在工程片段 JSON 里」不成立，本版删除该理由。
     - 文档片段增益在该片段 gain 效果的 `parameters.gainDb`。同一效果的 `keyframes` 是该片段自己的文档增益关键帧。
     - 两者不相加。混音页离线求值沿用节目音频准备副本 `patchProductShellClipStaticGains` 的同一对应关系：
       - 该片段没有 gain 效果，或 gain 效果的 `keyframes` 为空：片段静态增益取会话片段 `gainDb`。准备副本会把这个值写入 gain 效果的 `parameters.gainDb`。会话值为 0 且原本没有 gain 效果时，结果为 0 dB。
       - 该片段 gain 效果的 `keyframes` 非空：保留该片段自己的文档增益关键帧，不把会话片段 `gainDb` 并进去。
     - 界面明示 `data['mixer']` 仅作用于混音页求值，不改写节目音频文档的轨道/片段增益，也不改写会话片段 `gainDb`。
   - **各项是否进入本次求值（逐项明确）**：
     - **进入本次求值**：轨级声像（`pan`）、EQ（参数化 3 段）、压缩（`compressor`）、门限（`gate`）、双路自动闪避（`ducking`）、以及音量自动化：所选轨上每个音频片段使用它自己的文档增益关键帧，按片段内时间对齐到时间线；插值沿用该关键帧已存的 `linear` 或 `hold`，与节目音频的自动化一致，不另做曲线插值。一条轨有多个片段时，各片段只在自己的区间内生效。
     - **不进入本次求值**：视频轨自带声音（`embedded audio`）不自动并入（与当前 `includeEmbeddedAudioInProgramAudio: false` 口径一致）；若后续开放视频轨自带声音，另行规划。
   - **总线（已定）**：本切片**不做总线**（Bus 层级路由与总线效果链另列后续规划，不宣称 P-017 总线已完成）。
   - **混音条与轨道头统一（已定）**：`audio_mixer_keyframes_strip.dart` 对视频/字幕轨静音与独奏改为调用与轨道头同一条命令 `setTrackMuteSolo`，不再返回 `FEATURE_NOT_IMPLEMENTED`，撤销语义与轨道头一致。
2. **P-017 自动化**：混音页展示所选轨上各音频片段自己的文档增益关键帧，直接复用检查器 `InspectorAudioGainKeyframeControls` 的数据，不另建一份。时间按片段内时间对齐，插值只用已存的 `linear` 或 `hold`。
3. **P-018 参数与降噪**：EQ 三段频率/增益/Q、压缩器阈值/比率/启动/释放、门限阈值可调，写入 `data['mixer']`，可撤销。音频降噪在无可用后端前只显示不可用原因，不显示已处理。
4. **P-019 提案确认与演示标识（二选一已定）**：
   - 节拍检测结果先展示为页内候选列表（显示时间点与置信度，支持删除单个候选），用户确认后经单条可撤销命令写入标记。
   - **Phase 15 演示闪避（已定）**：明确标明为「演示规划（固定 6.0 秒示例与 1.5–3.5 秒语音区间，不读取真实片段 PCM）」，**不**改为读取真实语音区间，且不写入撤销历史。
5. **P-020 两遍 LUFS 与演示测量处理（已定）**：
   - 现有 `planLoudnessConform` 的固定 `-9.5 LUFS` 明确标明为「演示测量预设（非真实 PCM 响度）」，**不再调用 `commitProfessional` 写入撤销历史**，不把其结果当成真实响度。
   - 本切片在混音页新增针对**本页时间线离线混音 PCM** 的真实两遍 LUFS 分析（第一遍测离线混音积分响度，第二遍施加增益并经 true-peak limiter 后重测），目标值由用户选择，默认关闭，保留手工增益。明确声明：该两遍测量尚未接入节目声音导出路径，接入前不宣称 P-020 或响度交付完成。

## 三、平台差异（PCM 加载器与离线混音表现）

| 平台 | `pcmLoader` 真实 PCM 获取能力 | 取不到 PCM 时的表现 |
| --- | --- | --- |
| 原生 demo（云端 Linux 实测；macOS / Windows 共用端口） | 支持注入本地 `pcmLoader` 解码音频片段为真实 `AudioBuffer`，可运行时间线离线混音、双路闪避、节拍候选与混音页两遍 LUFS 分析。 | 片段未加载 PCM 或解码失败时，混音页提示「无 PCM 解码委托；峰值缓存不能还原真实 PCM」，不生成伪造波形、不生成节拍候选、不输出虚假响度数值。 |
| Web（`apps/studio_web`） | 未注入桌面本地 `pcmLoader`（无 `dart:io` / 本地 FFmpeg 解码器），无法从本地文件路径读取真实 PCM。 | 时间线混音提示「当前平台未注入 PCM 解码加载器，无法执行离线混音」；节拍检测禁用并提示「未生成 PCM，未创建任何节拍候选」；推子、EQ/压缩参数仍可编辑并随工程保存。 |
| iOS / Android（移动端） | 尚未注入移动端 PCM 解码器，且无真机验证。 | 同未注入 `pcmLoader` 的诚实拒绝文案；布局尺寸测试不写成真机通过。 |

## 四、明确不做

- 不做总线（Bus）路由与总线效果链（另列后续规划）。
- 不把混音页离线求值接入节目预览与导出（另列规划并单独送审）。
- 不宣称设备播放、听感资格、响度标准认证或 PEC 音频完成。
- 不默认开启 limiter 或标准化。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`（统一视频/字幕轨静音与独奏到 `setTrackMuteSolo`）
4. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 13、15 演示标识）
5. 节目声音接线若后续获批，另列 `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`，须单独送审。
6. 新增定向测试；本规划文档。

**重叠文件先后顺序**：
- `professional_workbench_panels.dart`、`professional_workbench_controller.dart`：在 **色轮 R4 → D4-r2 → D2-r2 → D3-r2** 之后修改（第 5 顺位），严禁与色轮 R4 或其他域草稿并行修改。
- `phase6_workbench_panels.dart`：在 **D2-r2 → D3-r2** 之后、**D6-r2** 之前修改（第 3 顺位）。

## 六、测试矩阵

- **T1**：两轨片段起始时间不同，时间线混音页求值结果在对应时间出现各自声音；试听路径结果不变；不改变节目音频输出。
- **T2**：独奏与静音组合严格匹配 `trackAudible`（含静音的独奏轨不输出且屏蔽非独奏轨）；`audio_mixer_keyframes_strip` 对视频/字幕轨静音独奏走 `setTrackMuteSolo`，不再返回 `FEATURE_NOT_IMPLEMENTED`。
- **T3**：`data['mixer']` 推子与按第 43 行规则得到的片段增益叠加，生效于混音页求值。没有 gain 效果或 `keyframes` 为空时，断言片段静态增益等于会话片段 `gainDb`，而不是另读一份未对应的文档静态值。`keyframes` 非空时，断言使用该片段自己的文档增益关键帧，会话片段 `gainDb` 不并入。不覆写节目音频文档的增益，也不改写会话片段 `gainDb`。视频轨自带声音不自动并入。
- **T4**：EQ、压缩、门限参数及音量自动化生效；旁路等于未处理。
- **T5**：节拍候选未确认前不写入标记，确认后单步写入可撤销；无 `pcmLoader`（含 Web）时不生成候选并显示拒绝文案。
- **T6**：混音页两遍 LUFS 默认关闭，开启后作用于离线混音 PCM 且 true-peak 不超上限；Phase 15 演示闪避与 `planLoudnessConform` 演示预设标明演示且不写入撤销历史。
- **T7**：音频降噪无后端时显示不可用，不显示已处理。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
