# 音频对「时间线预览与导出效果完全一致」方案 v4 的审核

- 审核人：音频
- 时间：2026-12-10 11:52 之后（Asia/Shanghai）
- 请审材料：共享分支 `feat/studio-foundation-20261125`，v4 正文提交 `28f2efbc`。送审记录在 `9d128c75`。其后 `d2a66d82`、`be3a8c03` 只记入字幕导出的 v4 审核，v4 的音频正文没有改动。
  - `docs/studio/preview-export-consistency/design.md`
  - `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`
  - `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`
- 只读核对：`packages/studio_sdk/lib/studio_sdk.dart` 的 `playTimeline` 与导出音频段，`packages/studio_editor_ui/lib/studio_editor_ui.dart` 的导出内嵌音频选项，`packages/studio_document/lib/clip_gain.dart`，`packages/studio_document/lib/audio_mix_recipe.dart`，`packages/studio_media/lib/audio_pipeline.dart`
- 本文件不改方案正文，不改共享检出，不推送，不合入。

## 结论

**不同意 v4 按现在的文字进入编码。**

音频在 v3 提的两处已经写进 v4，这两处可以同意：

- 同一个音频求值要施加 `officialClipGain` 的静态增益和音量关键帧包络；导出快照和导出克隆固定导出开始时的这份包络。
- 片段数上限 128（`AUDIO_SEGMENT_LIMIT`）列入补齐；未做到前诚实失败，失败不算完成。

导出克隆的数据独立性和可以单独编辑，从声音看也可以同意。克隆生成后，编辑工程不改这份克隆；在克隆上单独改增益或音量关键帧，只改这份克隆，并且要列入单独编辑清单。克隆不是第二条合成路径。删除指定付费片段后留空、不前移，音频在 v3 已同意，v4 记为四份 v3 审核确认。

还要补一处，v4 正文、按 `brainstorming` 整理的设计稿和实施计划都没有写：

**导出界面有一个只作用于这一次导出的内嵌音频选项。** `packages/studio_editor_ui/lib/studio_editor_ui.dart` 的 `export-embedded-audio` 文案是 “Explicitly include embedded audio of selected video clips in THIS export (not restored automatically)”。它是界面状态 `_includeEmbeddedAudio`，默认 `false`，传给 `exportVideo`。勾上后，导出在视频轨片段上把该素材的内嵌音频流加入 `audioSegments`。Foundation 的 `playTimeline` 只收集 `kind == 'audio'` 的轨道。工程里没有持久音频轨时，这个选项可以把视频片段的内嵌声音加进成片，而播放准备没有对应的这段声音。这是「成片有、预览无」。它不是导出克隆上的单独编辑，v4 的单独编辑清单也没有覆盖这个导出选项。

要写清：视频片段的内嵌声音若进入节目声音，必须由同一个音频求值产出，预览播放和导出编码都用这一份。这个只作用于导出的选项不能让成片多出预览没有播放的声音。未写清之前，不能把它当成允许的合成后差异。

这不等于产品预览与导出已经一致。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。不合入 main。

## 分条意见

| 文档 | 章节 | 意见 | 结论 |
| --- | --- | --- | --- |
| `design.md` | §2.9、§3.2、§3.3、§4.8、§6.6 | 已按音频 v3 写入：同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络（`hold` / `linear`）；片段数上限 128 列入补齐。源码核对仍成立：`_prepareAudio` 构造 `PcmInput` 时不传增益或自动化，也没有调用 `compileOfficialMixInputs`；片段数上限在 `audio_pipeline.dart`。 | 这两处可以同意。起点仍不是完整的节目声音。 |
| `design.md` | §3.9 第 2 条 | 导出开始时的快照和导出克隆固定 `officialClipGain` 的静态增益和音量关键帧包络。克隆生成后在编辑工程里改音量，不改变这份克隆；在克隆上单独编辑增益或包络，只改克隆。 | 可以同意。 |
| `design.md` | §1.1、§3.9 第 1、4、5、6 条 | 导出克隆是独立的时间线数据副本，可以单独编辑。「只读」只说明导出任务从克隆取数据。删除指定付费资源是单独编辑的一种。一致的对照按克隆是否被单独编辑分开写。 | 从声音看可以同意。单独编辑清单要能列出克隆上对声音的单独编辑。 |
| `design.md`、设计稿、实施计划 | 全文未写导出内嵌音频选项 | 产品壳导出有 `export-embedded-audio`，只作用于这一次导出，默认关闭。`playTimeline` 只收集音频轨。勾选后，成片可以带上播放没有准备的视频内嵌声音。 | 不同意按现在的文字进入编码。要写明内嵌声音只能由同一个音频求值产出，两个出口用这一份；这个导出选项不能让成片多出预览没有的声音。 |
| `design.md` | §4.8 limiter 规则 | V-024 通过前不进默认导出；通过后可选、默认关闭；同一个用户选择；用户打开时在同一个音频求值里、总线混音之后施加。 | 可以同意。 |
| 实施计划 | Task 9 | 暂停项包含音量关键帧包络、重叠片段、单次 120 秒、片段数上限 128、limiter。没有内嵌音频选项。 | 与正文一样漏了这一处。编码继续暂停。 |

## 修改记录

| 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- |
| `/workspace/studio-audio-consistency-review/review-audio-v4.md` | 全文（新建） | 无此审核记录 | 写入音频对一致性方案 v4 的审核：音频 v3 的音量关键帧和片段数上限 128 已写入，可以同意；导出克隆数据独立可以同意；导出界面只作用于这一次导出的内嵌音频选项未写入，可能造成成片有、预览无，不同意按现在的文字进入编码 | 啾啾请其他 bot 再审 v4；用户问其他人有没有在做审核 |
