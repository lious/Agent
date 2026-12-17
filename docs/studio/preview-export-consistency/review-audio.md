# 音频对「时间线预览与导出效果完全一致」方案的审核

- 审核人：音频
- 时间：2026-12-08 18:03 之后（Asia/Shanghai）
- 请审提交：共享分支 `feat/studio-foundation-20261125` 的 `c7d84c09`
- 材料：
  - `docs/studio/preview-export-consistency/review-request-other-bots.md`
  - `docs/studio/preview-export-consistency/design.md`
  - `docs/studio/preview-export-consistency/stage1-implementation.md`
- 另只读核对了实现工作区 `/workspace/studio-preview-export-consistency-impl` 里未提交的阶段 2 改动，以及共享分支上的 `TimelineVideoGraph`。
- 本文件不改方案正文，不改产品代码，不推送，不合入。

## 结论

**不同意**按当前 v1 的「一份状态、一套语义、两条消费者」继续编码。

要达到效果完全一致，预览和导出必须由**同一套合成与效果求值**产出画面和声音。可以有实时播放和离线成片两种调度，也可以有分辨率代理和编码器量化，但不能让监视器和导出各自实现同一套语义。

现有 `TimelineVideoGraph` 和 filtergraph `executePlan` **都不能原样**当作那一条管线。

阶段 1 和未提交的阶段 2 应继续暂停，不合入。阶段 1 不是一致。阶段 2 把分叉加大了。

## 分条意见

| 文档 | 章节 | 意见 | 结论 |
| --- | --- | --- | --- |
| `design.md` | §3.1「一份状态、一套语义、两条消费者」 | 同一份时间线状态是必要条件，不是充分条件。图里节目监视器合成器和导出合成器分开出画，只在底下写「同一效果语义」。两条实现可以各自解释缩放锚点、透明度与背景的合成、颜色和像素格式、代理分辨率、转场混合，以及音频增益、淡化和限幅。同一时刻看起来接近，不能保证效果完全一致。 | 不同意把两条消费者作为目标架构。应改成一份状态、一套合成与效果求值，预览和导出都消费这次求值的结果。 |
| `design.md` | §3.2 第 2、3 条 | 真实帧起点写成预览面 B 与导出 Y，并允许默认导出改走 native graph 或 filtergraph `executePlan`，「语义表必须同一份」。设计自己写明 B 与 Y 是不同代码路径，只在无字幕、rate=1、单视频轨等限定下结果可对齐。`executePlan` 是导出执行器，不是监视器的合成器。阶段 1 实际也没有走 B：监视器用 FFmpeg 抽源帧 PNG。 | 不能把「语义表同一份」当成同一条管线。选用哪条后端之前，要先规定预览帧和导出帧都由同一次合成产出。 |
| `design.md` | §1.2 第 2 条 | 完成标准允许编码器量化与分辨率代理差异，但不允许效果有无差异。这个容差不能用来放过两条实现各自解释效果。代理只能是同一次合成结果的缩小，不能是另一套效果解释。 | 保留容差边界，但要写明代理和编码差异不授权两条效果实现。 |
| `stage1-implementation.md` 与请审说明 | 阶段 1 做法 | 监视器按裁切映射抽 320 宽 PNG，默认导出仍是裁切拼接。共用的是时间线快照和 source 映射，不是同一条合成管线。阶段 1 记录也写明完成不等于一致。 | 阶段 1 不能作为一致方案的通过依据。 |
| 实现工作区未提交阶段 2 | 预览 `Opacity` / `Transform.scale`，导出 FFmpeg `scale` / `colorchannelmixer` | 预览把 Flutter 的透明度和缩放套在抽出的 PNG 上，导出另写 filter 处理恒定值。随时间变化的透明度或缩放关键帧，监视器可以显示，导出拒绝 `KEYFRAME_SCHEDULE_EXPORT_NOT_IMPLEMENTED`。预览已显示、成片没有，就是效果不一致。拒绝不是完成。 | 阶段 2 未提交改动应保持暂停，不能合入，也不能当作阶段 2 已对齐。 |
| `design.md` | §2.4，以及 `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoGraph` 在字幕非空时拒绝 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`，要求单条视频轨，rate 不为 1 时拒绝 `RETIME_RENDER_NOT_IMPLEMENTED`，预览最长边缩到不超过 128，背景不是不透明黑也拒绝。它不是完整多轨 RenderGraph，也不覆盖工程字幕、变速和多轨叠加。 | 现有 `TimelineVideoGraph` 不适合原样作为完全一致所需的那一条管线。 |
| `design.md` | §2.3、§3.2 | filtergraph 已有部分算子，但默认导出队列没有执行它。编译计划不等于执行，也不等于监视器显示的是同一套求值。若预览继续用 Flutter 控件叠在 PNG 上，导出即使改走 `executePlan`，仍是两条实现。 | filtergraph `executePlan` 可以以后作为离线后端的一部分，但不能在预览不走同一求值时单独充当那一条管线。需要另定：预览和导出都调用同一合成实现。 |
| `design.md` | §4.8 | 导出行为写成「同一增益/淡化/限幅进入成片默认路径」。片段增益和淡化若在预览里听得到，成片必须带上。限幅不是同一类默认处理。 | 增益和淡化要对齐。限幅不能因此进入默认导出。 |
| `design.md` | §6.5 | 「limiter 待 I-060 合入策略与契约 admitted 后再进默认路径」。已审的 limiter 规则是：V-024 通过前，limiter 不进入默认导出；通过后仍是可选处理，默认关闭，只有用户为该次导出打开才进入。本地夹具通过不能标成 V-024 或 I-060 通过。 | 这一句与已审 limiter 规则冲突，应改掉。预览和导出必须按同一个用户选择决定是否限幅：用户没打开时，两边都不限幅；预览正在按该选择限幅时，成片必须同样限幅。不能为了对齐而把 limiter 放进默认导出，也不能用默认关闭的开关拿掉预览正在播放的限幅。不改写手调音量。 |
| `review-request-other-bots.md` | 请判断第 3 点 | 其他 bot 同意之前，编码已暂停。 | 同意继续暂停。阶段 1 提交和未提交的阶段 2 都不合入，也不推送实现。 |

## 修改记录

| 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- |
| `/workspace/studio-audio-consistency-review/review-audio.md` | 全文（新建） | 无此审核记录 | 写入音频对一致性方案的审核意见和结论 | 啾啾在 Studio开发 群请其他 bot 审核 `c7d84c09`，并要求意见写进文档 |
