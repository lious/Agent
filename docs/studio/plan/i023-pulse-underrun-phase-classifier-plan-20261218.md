# I-023 Slice 4 纯文档规划：PulseAudio 启动 / 恢复 / Seek 间歇 Underrun 阶段分类与恢复窗口门禁

- **分支与基线**：`audio/i023-slice4-underrun-phase-classifier-plan-20261218`（基线 `75af86e1`，`origin` push=`DISABLED`）
- **所属工作线**：音频与预览助手（I-023 间歇 PulseAudio underrun 治理）
- **约束声明**：本提交为**纯文档规划**（零产品代码、零测试代码），待 4/4 全票通过后再在独立编码分支按先红后绿 TDD 推进。

## 1. 目标与边界

在 I-023 Slice 3（`I023PulseTelemetryAggregator` + Linux 双 null-sink 15 轮联合浸泡，`5b7505a6`）的基础上，补齐纯 Dart 的**生命周期阶段分类与恢复窗口评估器**，用于区分并记录 `startup`（冷启动首帧前）、`resume`（暂停恢复）、`seek`（跳转刷新后预填充）、`deviceRebind`（默认 sink 切换/迁移）与 `steadyState` 五类阶段的间歇 underrun 与恢复时长，同时严守诚实口径：

- **严格限定目录与语言**：编码阶段仅新增/导出于 `packages/studio_sdk/lib/src/audio/`（纯 Dart，零 `dart:io`、零 `dart:ffi`、零 `package:flutter/`）与 `packages/studio_sdk/test/audio/`。
- **不碰 C++ / 官方路径**：绝不修改 `native/studio_media/src/audio/pulse_playback.inc`；保持 `pa_mainloop_prepare(loop, 2000) / poll / dispatch` 官方路径、`AUDIO_QUEUE_LIMIT` 与 `underflow` fail-closed 契约；绝不用非阻塞 `iterate` 加无条件 `sleep` 绕过。
- **不碰跨线与共享红线**：零改动 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`SetAudioTrackState`、`syncLock`、字幕导出、编辑器逆操作矩阵、UI、`studio_peer_*`、`studio_audio_dsp`、`studio_varispeed_probe` 与冻结测试。
- **诚实门禁**：固定 `physicalPresentationVerified == false`、`i023Closed == false`、`clockSource == "pulse-service-noninterpolated"`；一次测试全绿或单阶段零 underrun 绝不宣称 I-023 已关闭或物理声卡已实测。

## 2. 计划变更清单（4/4 过审后 TDD 执行）

1. **新增** `packages/studio_sdk/lib/src/audio/i023_pulse_underrun_phase_classifier.dart`（纯 Dart）：
   - `I023PulseLifecyclePhase`：`startup` / `resume` / `seek` / `deviceRebind` / `steadyState`；
   - `I023PulsePhaseSample`：携带 `phase`、`timestampMs`、`underflowCount`、`presentedFrames`、`clockSource`、`physicalPresentationVerified`；
   - `I023PulsePhaseBucket` 与 `I023PulseUnderrunPhaseReport`：按阶段统计样本数、新增 underrun 次数、最长恢复窗口（毫秒）、是否存在未恢复停滞（`unrecoveredStallDetected`），以及固定诚实字段（`clockSource`、`physicalPresentationVerified: false`、`i023Closed: false`、`verifiedOnLinuxNullSinkOnly: true`）与确定性 `toJson()`；
   - `I023PulseUnderrunPhaseClassifier.evaluate(samples, {maxRecoveryWindowMs})`：
     - 对伪造 `clockSource != "pulse-service-noninterpolated"`、伪造 `physicalPresentationVerified == true`、非单调 `timestampMs`、`underflowCount` 倒退、空样本列表均严格 fail-closed 抛出 `ArgumentError`；
     - 精确归因每次 `underflowCount` 增量至对应 `phase`，检测恢复窗口内 `presentedFrames` 是否恢复递增，并保留 `i023Closed == false`。
2. **更新** `packages/studio_sdk/lib/studio_sdk.dart`（+1 行导出 `src/audio/i023_pulse_underrun_phase_classifier.dart`）。
3. **新增** `packages/studio_sdk/test/audio/i023_pulse_underrun_phase_classifier_20261218_test.dart`（先红后绿 TDD 3 组用例）：
   - T1：五阶段样本序列（含 `startup` / `resume` / `seek` 瞬态 underrun 及恢复窗口内恢复）精确分桶统计、确定性 `toJson()` 与 `i023Closed == false`；
   - T2：恢复窗口超限或 `presentedFrames` 停滞场景准确标记 `unrecoveredStallDetected == true` 且 `passed == false`；
   - T3：负向 fail-closed 矩阵（伪造 `clockSource`、伪造 `physicalPresentationVerified: true`、时间戳倒退、`underflowCount` 倒退、空样本均拒绝）。

## 3. 自审清单与验证计划

- [x] 严格限定 `packages/studio_sdk/lib/src/audio/` 纯 Dart，零 `dart:io` / `dart:ffi` / `package:flutter/`。
- [x] 零改动 C++ `pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core` 与其他助手范围。
- [x] 诚实口径：`i023Closed == false`、`physicalPresentationVerified == false`、`verifiedOnLinuxNullSinkOnly == true`，仅声明云端 Linux 本地纯 Dart 实测（不宣称物理硬件或全平台验收）。
- 验证命令（编码阶段）：`dart analyze` 目标文件 0 issues + `dart test packages/studio_sdk/test/audio/i023_pulse_underrun_phase_classifier_20261218_test.dart` 全绿 + 回归 `i023_pulse_telemetry_summary` 相关测试。

## 4. 修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（初稿） | 本文档 §1–§4 | 无 | 创建 I-023 Slice 4 纯文档规划、自审清单与修改记录表 | 初稿送审（基线 `75af86e1`） |
