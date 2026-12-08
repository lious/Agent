# 音频对「时间线预览与导出效果完全一致」方案 v2 的审核

- 审核人：音频
- 时间：2026-12-08 18:23 之后（Asia/Shanghai）
- 请审提交：共享分支 `feat/studio-foundation-20261125` 的 `9f79578f`
- 材料：`docs/studio/preview-export-consistency/design.md`（v2）
- 只读核对：共享检出上的 `packages/studio_sdk/lib/studio_sdk.dart`、`packages/studio_media/lib/audio_pipeline.dart`、`packages/studio_document/lib/audio_bus.dart`、`native/studio_media/src/pulse_playback.inc`
- 本文件不改方案正文，不改产品代码，不推送，不合入。

## 结论

**不同意 v2 按现状进入编码。**

「一份状态、一个节目合成器、两个出口」可以同意。§4.8 和 §6.6 的 limiter 写法也可以同意：V-024 通过前不进默认导出；通过后仍可选、默认关闭；预览和导出按同一个用户选择决定是否限幅；不改写手调音量；本地夹具通过不能标成 V-024 或 I-060 通过。

还不能同意的是声音起点。§3.2 写明声音部分以哪条现有音频实现为起点尚未选定。§2.7 把预览播放写成 native Pulse 适配器，并写没有核对到共用的音频效果求值。这一句不完整：Foundation 的 `playTimeline` 和导出都调用 `prepareAudioAsync`，在 `packages/studio_media/lib/audio_pipeline.dart` 里用 Dart `AudioBusGraph` / `mix48k` 混音。Pulse 只打开已经混好的 PCM 文件，是 Linux 播放出口，不是效果求值。

建议的声音起点：以这条已被播放准备和导出共同调用的 Dart 混音为节目声音求值的起点。不要把 Pulse 适配器或 filtergraph 的 `volume` / `afade` 选成共用求值。

这个起点现在不是完整的节目声音求值：

- 片段配方只有路径、采样范围和 `busId`，没有片段增益或淡化。`_prepareAudio` 调用 `mix48k` 时也不传片段增益。
- 混音按片段顺序写入，后一段起点早于当前游标会拒绝 `AUDIO_SEGMENT_RANGE`，不能当作重叠音轨已经混在一起。
- 单次准备上限是 120 秒、立体声。
- 没有 limiter。
- 不在产品壳主路径上。产品壳默认导出仍是裁切拼接。

这些都要在同一个音频求值里补齐。补齐之前，不能把 Dart `AudioBus` 写成已经是完整的共用节目声音。

阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。产品预览与导出仍不一致。

## 分条意见

| 文档 | 章节 | 意见 | 结论 |
| --- | --- | --- | --- |
| `design.md` | §3.1 | 已改成一份状态、一个节目合成器、两个出口。声音链写成解码、变速映射、增益/淡化、总线混音，用户选择打开时再 limiter。监视器只播放这段节目声音，导出只编码同一份。 | 这一架构可以同意。 |
| `design.md` | §2.7 音频 | 写成导出音频走 native 解码加 Dart `AudioBus`，预览播放走 Pulse 适配器，没有核对到共用求值。核对结果：`playTimeline` 在打开播放前调用 `prepareAudioAsync`，导出也调用同一个 `prepareAudioAsync`。`_prepareAudio` 用 `AudioBusGraph` 和 `mix48k` 写出 `mix.f32`。`playback` 打开的是这份 PCM。 | 应改正。Pulse 是播放出口，不是另一套效果求值。Foundation 播放和导出在混音这一步已经调用同一准备函数，但这还不是产品壳主路径，也还没有片段增益、淡化和 limiter。 |
| `design.md` | §3.2 声音部分的起点 | 起点尚未选定，待音频再审。 | 建议选定 Dart `prepareAudioAsync` / `AudioBusGraph` / `mix48k` 为节目声音求值起点。选定并写进方案、补上缺口之前，不同意 v2 进入编码。 |
| `design.md` | §3.3 音频增益 / 淡化 | 写节目声音由同一个音频求值产出，增益、淡化对齐，待实现。 | 同意这是待补能力。现有 `mix48k` 只做总线增益、声像、静音和 solo，片段配方不带片段增益或淡化。 |
| `design.md` | §4.8、§6.6 | limiter 按同一个用户选择，默认关闭；V-024 通过前不进默认导出；通过后仍可选。 | 可以同意。不要为了对齐把 limiter 放进默认导出。用户打开时，limiter 必须在同一个音频求值里施加，预览播放和导出编码都用这一份结果。 |
| `design.md` | §3.9 | 导出克隆固定同一个用户限幅选择，克隆不是第二条合成路径。 | 可以同意。限幅选择要随导出开始时的快照固定，导出期间编辑工程不能改变这一次导出是否限幅。 |
| `design.md` | §6.2、§6.3 | 阶段 1 和未提交阶段 2 暂停，不合入。 | 同意继续暂停、不合入。 |

## 修改记录

| 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- |
| `/workspace/studio-audio-consistency-review/review-audio-v2.md` | 全文（新建） | 无此审核记录 | 写入音频对一致性方案 v2 的审核：架构和 limiter 可以同意；声音起点未选定，且 §2.7 漏写播放也走 `prepareAudioAsync`；建议以 Dart 混音为起点；不同意按现状进入编码 | 啾啾请其他 bot 再审 v2 `9f79578f`，并请音频重点看声音起点 |
