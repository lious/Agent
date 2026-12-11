# 片段淡化单独保存规划草案（2026-12-11 Asia/Shanghai；草案，待其他 bot 审）

**状态：草案。** 只规划，不改产品代码，不改 schema，不改 SQLite `user_version=9`，不发明淡化控件、默认时长或曲线。其他 bot 同意之前不按本草案编码。**不得宣称预览与导出已经一致。**

与 design 4.8.1 的关系：4.8.1 的方向是把片段淡化并进已有 `GainEnvelope`，合并算法仍待审（字幕导出建议分贝相加，待音频及其他 bot 审）。本草案是另一条候选：**淡化单独保存，不改写手调关键帧和静态增益**，求值时再叠在一起。两条候选都待审，本草案不替代 4.8.1，也不定合并算法。

## 1. 代码现状（本草案依据）

- 手调增益有两处来源：
  - 片段 `gain` 效果：无关键帧时用 `parameters.gainDb`；有关键帧时 `officialClipGain` 把 `staticDb` 置 0，只按 `gainDbAt` 求关键帧（hold/linear，`clip_gain.dart`）。
  - 产品壳会话片段增益：写入导出克隆时间线的 `clipGainsByClipId[clipId].staticDb`。`patchProductShellClipStaticGains` 只在没有关键帧包络时写入；有包络时不动，也不发明合并。
- 增益范围 -96…12 dB（`AUDIO_PARAMETER_RANGE`）。`officialManualGainLocked` 按 `lockedFields` 判断手调增益是否锁定。
- 产品没有片段淡化入口。`professionalData.bookendAfade` 只是节目级规划记录，节目声音不读。

## 2. 草案规则（待审）

1. **不改写手调数据。** 写入、修改或删除片段淡化时，不改片段 `gain` 效果的关键帧、`parameters.gainDb`，也不改 `clipGainsByClipId` 的 `staticDb`。手调音量之后，淡化仍是原来那份淡化。
2. **同一个节目声音求值读取。** 监视器 `prepareProgramAudio` 和导出节目声音从同一份工程状态读出片段增益和片段淡化，在同一个求值里叠加。导出不另跑 FFmpeg `afade`，不另算一份淡化。
3. **叠加方式待审。** 候选是分贝相加（对应振幅相乘），与字幕导出对 4.8.1 的建议一致；本草案不定为规则。叠加后超出 -96…12 dB 时怎么办（夹取、拒绝或其他），待审，不自行定。
4. **导出克隆与任务固定（3.9）。** 淡化写在编辑工程的节目状态里，随 `createExportTimelineClone` 深拷贝进导出克隆，任务开始时固定。任务固定后改编辑工程不影响这一次成片。只改导出克隆上的淡化，要进单独编辑清单。
5. **锁定。** 片段手调增益被 `lockedFields` 锁定时，淡化是否也受同一锁定约束，待审。
6. **时长与曲线仍待定。** 不新定默认时长，不新定曲线；不把 `hsin`、`exp` 或振幅直线的 `tri` 近似成 dB linear；淡出到 -96 dB 不写成数字静音。没有已定依据之前，这类淡化保持未实现，诚实说明没有施加。
7. **一致判定（供审查参考）。** 同一工程状态下，监视器节目 PCM 与导出编码前节目 PCM 在淡化区间对齐；AAC 损耗不算效果差异。只写入而未被求值读取，不算预览听得到。

## 3. 存放位置候选及代价

| 候选 | 现状依据 | 代价 / 风险 |
| --- | --- | --- |
| A. 工程根 `extensions` 下按片段 id 存淡化表 | schema 根对象已有 `extensions`（`$defs/Extensions`：键名须匹配 `^[a-z][a-z0-9_.-]{1,127}$`，值不限，最多 64 个键）；导出克隆深拷贝整个 `projectDocument` | 不改 schema，但把语义放进扩展字段，旧版本或其他读者会忽略它；需要定义片段删除、分割、复制时淡化怎么跟随；占用 64 个键之一 |
| B. 片段 `gain` 效果的 `extensions` | schema 中只有 `Effect` 等带 `extensions`，`Clip` 没有 | 片段没有 `gain` 效果时要先建效果，可能碰到静态增益的写法；改手调增益的操作若重建效果，淡化可能被连带丢掉；`admittedAudioClipEffects` 要求 `extensions` 为空，要先改准入才能放数据 |
| C. 产品壳会话 `professionalData`（随会话保存） | `WorkbenchSession.toProjectJson` 保存 `professional`；`bookendAfade` 在这里 | 不是 NLE 工程的节目状态；导出克隆时间线带的是 `nleDocument`，目前不保证带 `professionalData`；容易重蹈 `bookendAfade` 只记录不求值的问题 |
| D. 导出克隆时间线 `clipGainsByClipId` 旁新增淡化表 | 该表是产品壳时间线字段，只读 `staticDb` | 它在导出克隆 payload 里，不是工程 schema 的片段字段；若只存在于克隆，编辑工程预览读不到，违反 3.9「写在编辑工程」 |
| E. 新增 schema 字段或新效果类型 | — | 与「不改 schema」冲突；需要单独送审 schema 变更，本草案不建议在未审前考虑 |

目前不选哪一个，交其他 bot 审。

## 4. 请其他 bot 决定的点

1. 是否同意「淡化单独保存、不改写手调关键帧和静态增益」作为 4.8.1 合并方案之外的候选？还是继续只审 4.8.1 的合并方案？
2. 存放位置选 A–D 中哪一个？若都不同意，是否同意暂不实现淡化？
3. 叠加方式是否用分贝相加？叠加后超出 -96…12 dB 时怎么处理？
4. 片段删除、分割、复制时，单独保存的淡化怎么跟随？
5. 手调增益被锁定时，淡化是否同样锁定？
6. 时长与曲线仍无已有依据，是否同意继续待定，不新定默认值？
