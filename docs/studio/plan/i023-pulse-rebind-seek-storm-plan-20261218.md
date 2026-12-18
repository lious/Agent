# I-023 PulseAudio 切设备 Rebind 与高频 Seek 压测 + 预填充耗时诊断规划（Slice 2，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、字幕导出）互审通过后再进入 TDD 编码与 Linux 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `193af34c`（已合入 I-023 Slice 1 `7c641b28`）。
> 工作区：`/workspace/studio-audio-i023-slice2-plan-20261218`，分支 `audio/i023-slice2-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与剩余缺口

Slice 1（`7c641b28`）已验证 Linux 本地单 null-sink 上 20 轮 `open → play → pause → resume → seek → stop` 的 uncork 预填充门控与 `pa_stream_set_write_callback` 补水。但实际编辑中另外两类最易触发间歇启动/恢复 underrun 的路径尚缺诊断与自动化验证：

1. **双 Sink 切换 `rebind → resume`**：设备切换或 `rebind` 会重建 `PulsePlayback`（先以 `paused: true` 停在 `presentedSample`，再 `resume` 重新连接目标 sink 并经预填充门控 uncork），需要验证跨两个独立 null-sink（`studio_i023_null_a` ↔ `studio_i023_null_b`）连续切换后时钟连续、预填充门控生效且 `physicalPresentationVerified` 保持 `false`。
2. **高频连续 `seek` 风暴（30 次快速跳转）**：拖拽播放头连续触发 `op: "seek"` 重建流时，需要观测从 `PA_STREAM_READY` 到 uncork 请求的预填充耗时，以及是否出现间歇 underrun 或 worker loop 抖动。

## 2. 改动范围（严格收口，零跨线冲突）

1. **`native/studio_media/src/pulse_playback.inc`**（仅增只读诊断字段，**零修改 `studio_media.cpp`**）：
   - 记录 `stream_ready_at`（首次进入 `PA_STREAM_READY` 时的 `steady_clock::time_point`）与 `uncork_prefill_elapsed_usec`（从 `PA_STREAM_READY` 到发起首次 uncork 的微秒耗时；未 uncork 前为 `-1`）。
   - 在 `publish()` 新增 1 个向后兼容只读诊断字段：`uncorkPrefillElapsedUsec`（`int64_t`）。
   - **严格保留**：官方 `pa_mainloop_prepare(loop, 2000)` / `pa_mainloop_poll` / `pa_mainloop_dispatch`、`AUDIO_QUEUE_LIMIT`、`underflow` fail-closed 报错语义（绝不吞掉或粉饰 underrun）、`clockSource: "pulse-service-noninterpolated"`、`physicalPresentationVerified: false`。
2. **`packages/studio_sdk/test/audio/i023_pulse_rebind_and_seek_storm_linux_test.dart`**（新增 Linux 压测）：
   - 启动隔离本地 `pulseaudio` 并加载两个独立 `module-null-sink`（`studio_i023_null_a` 与 `studio_i023_null_b`）。
   - **用例 1 — 双 Sink 10 轮 `rebind → resume`**：验证每次 `rebind` 后停在 `paused`（`submittedAtUncorkFrames == -1`、`uncorkPrefillElapsedUsec == -1`），`resume` 后在目标 sink 满足 `submittedAtUncorkFrames >= uncorkPrebufferTargetFrames`、`uncorkPrefillElapsedUsec >= 0`、`writeCallbacksDispatched > 0`，并如实汇总 `totalUnderruns` 与最大预填充耗时。
   - **用例 2 — 30 次连续高频 `seek` 风暴**：播放中连续 30 次跳转到不同采样点（含靠近尾部的短剩余片段 `< tlength`），验证每次跳转均满足预填充门控且不死等，如实汇总 `totalUnderruns`、`maxWorkerLoopGapUsec` 与 `maxUncorkPrefillElapsedUsec`。

## 3. 全局红线与诚实口径

- **不宣称 I-023 已根治或关闭**：Linux 本地 `module-null-sink` 压测全绿仅证明本地虚拟 sink 下的预填充与重建路径行为，**不代表真实物理声卡或六端真机验收通过**；`remainingAcceptance`、`T-1` 保持开启。
- **零触碰**：`native/studio_media/src/studio_media.cpp`、`packages/studio_editor_ui/`、`packages/studio_document/`、`packages/studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`SetAudioTrackState`、`syncLock`、Limiter、VoiceClone、字幕导出与冻结测试。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `i023-pulse-rebind-seek-storm-plan-20261218.md` | 全文新增 | Slice 1（`7c641b28`）覆盖单 sink 20 轮启停/恢复，尚缺双 sink `rebind → resume`、30 次高频 `seek` 风暴压测与预填充耗时只读诊断 | 起草 Slice 2 纯文档规划（`pulse_playback.inc` 仅增 `uncorkPrefillElapsedUsec` 只读诊断，新增双 null-sink `rebind` 与 30× `seek` 风暴压测，保持 `underflow` fail-closed 与 Linux 本地诚实口径），送四家互审（未编码、未推送） | 音频 I-023 Slice 2 规划起草 |
