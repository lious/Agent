# 候选规划：D5 专业音频混音与后期（P-017、P-018、P-019、P-020）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-017、P-018、P-019、P-020
- **双总清单归属**：组 B 第 3 项音频专项线收口；组 B 第 1 项 PEC（混音、闪避、响度须在预览与导出一致）；组 A 第 1 项 Undo/Redo。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-017 多轨 Mixer、总线、自动化 — 部分

- 「混音」页标题：「源 PCM 通道试听求值（非完整时间线离线混音，尚未连接设备输出）」。
- `mix()` 对每条音轨只取该轨第一个已有 PCM 的片段：「Explicit bounded per-strip audition: selected/source PCM, not a timeline render.」没有按时间线位置对齐，也没有总线层级界面。
- 每轨有推子 dB 和声像滑条，写入 `data['mixer']`。音量关键帧在检查器 `InspectorAudioGainKeyframeControls` 另有入口；混音页没有自动化曲线编辑。
- 轨道 Mute/Solo 已通过 `setTrackMuteSolo` 写入，可撤销。

### P-018 EQ / 压缩 / 降噪 — 部分

- 混音页每轨 eq、compressor、gate 是开关，打开时使用默认参数的 `ThreeBandParametricEq`、`DynamicsCompressor`、`NoiseGate`，不能调频段、阈值或比率。
- Phase 13「音频动态效果链」是 `AudioFxChainPlanner`，文案写「演示规划器，不在工作台内启动 FFmpeg」，只编译滤镜图字符串。
- 降噪：NoiseGate 不等于降噪。Phase 26「视频降噪」是画面降噪规划。没有音频降噪处理结果进入节目声音的证据。

### P-019 Auto-Ducking 与 Beat Markers — 部分

- 混音页「自动闪避（双路 PCM）」开关走真实 `AutoDuckingProcessor`，需要两路真实 PCM。
- Phase 15「音频侧链闪避」使用固定 `musicDurationSec = 6.0` 和固定语音区间 1.5–3.5 秒，并用固定响度数值做审计，是演示规划。
- 「节拍踩点检测 → 时间线标记」`detectBeats` 使用所选片段真实 PCM，按 `sourceInUs` 和 `rate` 映射到时间线，写入会话标记，可撤销。无 PCM 时「未生成 PCM，未创建任何节拍标记」。检测结果直接写入，没有先提案再确认，也没有置信度显示。

### P-020 LUFS 标准化 / true-peak — 部分

- 节目声音有可选 true-peak limiter：`ProgramLimiterChoice` 只有 `enabled`，`program_limiter_after_bus_mix.dart` 写明默认关闭，不宣称 V-024 或 I-060。
- 没有在节目导出路径找到两遍 LUFS 标准化（`Normalizer`）的接线。`AudioLoudnessLimiterPanel` 文件头写明是代码层 DSP 预览，不在默认导出路径启用。

## 二、本规划范围

1. **P-017 时间线混音**：新增按时间线位置对齐的离线混音求值，逐轨合并该轨全部片段，考虑 `startUs`、`sourceInUs`、`rate`、静音；保留现有试听求值并标明「试听」。输出标明未连接设备播放。
2. **P-017 自动化**：混音页显示所选轨的音量自动化，复用检查器增益关键帧数据，不另建一份。
3. **P-018 参数**：EQ 三段频率、增益、Q，压缩器阈值、比率、启动、释放，门限阈值可调；参数写入 professional 数据，可撤销。
4. **P-018 降噪**：音频降噪在没有可用后端和质量证据前只显示不可用原因，不显示已处理。
5. **P-019 提案确认**：节拍检测结果先显示为候选，用户确认后写入标记，可删除单个候选；显示检测置信度（若检测器提供）。Phase 15 演示闪避标明演示，或改为读取真实语音区间。
6. **P-020**：规划两遍 LUFS 分析：第一遍测量节目混音积分响度，第二遍施加增益并经 true-peak limiter，输出后重新测量。目标值由用户选择，默认不开启。手工增益保留。

## 三、明确不做

- 不宣称设备播放、听感资格、响度标准认证。
- 不把演示规划器的滤镜图写成已处理音频。
- 不默认开启 limiter 或标准化。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 13、15 区域标识）
4. 节目声音接线若获批，另列 `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`，须单独送审并与 PEC 音频口径核对。
5. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：两轨片段起始时间不同，时间线混音结果在对应时间出现各自声音；试听路径结果不变。
- **T2**：EQ 增益改变后频响按设定变化；旁路等于未处理。
- **T3**：压缩器阈值改变后输出包络变化。
- **T4**：节拍候选未确认前不写入标记；确认后写入，撤销恢复。
- **T5**：无 PCM 时不生成节拍候选。
- **T6**：标准化默认关闭；开启后输出重新测量的积分响度接近目标，true-peak 不超过上限（沿用既有 DSP 容差）。
- **T7**：音频降噪无后端时显示不可用，不显示已处理。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
