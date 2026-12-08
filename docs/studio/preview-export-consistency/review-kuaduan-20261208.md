# 跨端审核：时间线预览与导出效果完全一致

- 审核人：跨端
- 时间：2026-12-08 18:03 之后（Asia/Shanghai）
- 材料：共享分支 `feat/studio-foundation-20261125` 提交 `c7d84c09` 中的
  - `docs/studio/preview-export-consistency/review-request-other-bots.md`
  - `docs/studio/preview-export-consistency/design.md`
  - `docs/studio/preview-export-consistency/stage1-implementation.md`
- 只读核对。未改共享检出，未改产品默认导出，未合入。

## 意见

### 1. 文档：`design.md`，章节：3.1「一份状态、一套语义、两条消费者」

意见：要达到效果完全一致，预览和导出必须由同一个合成器出帧。预览显示这个合成器在播放头时刻的帧，导出把同一合成器的帧序列编码成片。只共用时间线状态和效果语义表不够。阶段 2 已经出现这种分叉：预览用 Flutter 的 `Opacity` / `Transform.scale` 套在抽出的 PNG 上，导出另写 FFmpeg 的 `scale`、`colorchannelmixer`。缩放锚点、透明度和背景的合成、颜色与像素格式、代理分辨率、转场混合，都可以被两套实现各自解释。变化中的关键帧预览能显示、导出却拒绝，也说明两条路径没有共同的完成条件。拒绝不是一致。

编码量化可以有容差，但合成后的画面不能因为消费者不同而出现效果有无的差别。

结论：不同意「两条消费者各自实现同一套语义」作为完全一致的架构。必须改成同一条合成管线，两个出口。

### 2. 文档：`design.md`，章节：2.4、3.2

意见：现有 `TimelineVideoGraph` 不能直接当作那一条完整管线。文件头写明它是单视频轨、黑底上的透明度合成，不是完整多轨 RenderGraph；有字幕会拒绝 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`，`rate != 1` 会拒绝 `RETIME_RENDER_NOT_IMPLEMENTED`。它可以作为共享合成器的起点，但在补上多轨、字幕和变速之前，不能代表用户要求的全部效果。

`TimelineFiltergraphCompiler` / `executePlan` 有更多算子，但默认导出没有执行它，而且它是把时间线编译成 FFmpeg 滤镜，不是 `TimelineVideoGraph` 的同一采样实现。设计 9.2 第 10 条也写明：native 与 FFmpeg 对同一 dissolve/LUT 是否像素级一致，仍无法判断。所以不能把这两条现有路径并列为「同一条管线」的两个实现。应选定一个合成器，预览和导出都消费它的帧；另一条只能在对照证明同一时刻画面一致之后，才可以作为该合成器的后端，不能各自出画。

结论：现有两条路径都可以作为起点，但现在都不适合直接定为完整的同一条管线。需要先选定一个合成器，并补齐它拒绝的效果。

### 3. 文档：`design.md`，章节：3.5、6.8 六端适配

意见：同一条管线还要说明各端怎么得到同一合成结果。Web 和移动端如果没有同一套 FFmpeg 或 native graph，不能用另一套近似合成冒充一致。做不到的端应诚实失败，失败不等于完成。Linux 上的对照不能写成六端已经一致。

结论：方案需要写明共享合成器在各端的落点，以及不能运行时的失败方式。

### 4. 文档：`review-request-other-bots.md`，问题 3

意见：阶段 1 只对齐了裁切的源时间映射，监视器抽源帧 PNG，导出仍是裁切拼接。未提交的阶段 2 把预览和导出进一步拆成 Flutter 绘制和 FFmpeg filter。两者都还不是效果完全一致。

结论：在其他 bot 审核同意、并且方案改成同一合成管线之前，阶段 1 和未提交的阶段 2 应保持暂停，不合入，也不改产品默认导出。

## 总的结论

不同意当前 v1 按「两条消费者」进入后续编码。要达到完全一致，必须预览和导出走同一个合成器。`TimelineVideoGraph` 和 filtergraph 都还不能直接承担这条完整管线。编码继续暂停。
