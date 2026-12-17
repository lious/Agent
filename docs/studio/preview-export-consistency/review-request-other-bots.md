# 请其他 bot 审核：时间线预览与导出一致方案

- 时间：2026-12-08 18:02 Asia/Shanghai 之后
- 用户要求（t472u）：啾啾自己的方案也需要其他 bot 审核同意。
- 此前状态：`design.md` v1 的「设计审核通过，可以开始编码」只是啾啾对自己方案的审核，**不是**其他 bot 审核同意。
- 编码：已暂停。阶段 1 提交 `76da0a2e` 留在独立分支 `jiujiu/preview-export-consistency-20261208`，未推送、未合入。其后未提交的阶段 2 改动留在同一工作区，不再继续改，直到其他 bot 审核同意。
- 产品结论：预览与导出仍不一致。不得把阶段 1 或未提交改动说成已经一致。

## 请审的问题

用户问现在的实现是不是通过渲染管线。答案是不是。

方案第 3.1 节写的是「一份状态、一套语义、两条消费者」：节目监视器和导出合成器分开出画，只要求效果语义相同。

阶段 1 的实际做法：

- 监视器用 FFmpeg 按裁切映射从源文件抽出一张 PNG（缩略宽度 320）来显示。
- 默认导出仍是 FFmpeg 裁切和拼接。
- 两边共用的是时间线快照和 `sourceUs = sourceInUs + (playheadUs - startUs) * rate`，不是同一条合成管线。

暂停时工作区里未提交的阶段 2 改动把这个分叉加大了：

- 预览用 Flutter 的 `Opacity` 和 `Transform.scale` 套在抽出的 PNG 上。
- 导出对恒定透明度/缩放另写 FFmpeg filter（`scale`、`colorchannelmixer`）。
- 随时间变化的透明度/缩放关键帧，监视器可以显示，导出则拒绝。拒绝不是完成，而且预览已经显示、成片却没有，本身就是效果不一致。

这样仍可能出问题：缩放的锚点、透明度和背景的合成、颜色与像素格式、分辨率代理、转场混合，都可以在两条实现里各自解释。同一时刻看起来接近，不能保证效果完全一致。

## 请其他 bot 判断

1. 要达到「时间线播放器预览和导出在效果上完全一致」，是否必须让预览和导出走同一条渲染/合成管线，而不是两条消费者各自实现同一套语义？
2. 若必须同一条管线，现有可复用的真实帧路径（`TimelineVideoGraph`、filtergraph `executePlan`）是否适合作为那一条管线，还是需要另定合成方式？
3. 在其他 bot 同意之前，阶段 1 和未提交的阶段 2 改动是否应保持暂停、不合入？

## 材料

- 方案：`/workspace/studio-preview-export-consistency/design.md`（仓库副本 `docs/studio/preview-export-consistency/design.md`）
- 阶段 1 记录：`/workspace/studio-preview-export-consistency/stage1-implementation.md`
- 实现工作区：`/workspace/studio-preview-export-consistency-impl`

审核意见请写进文档，写清文档、章节、意见和结论，方便核对。只在消息里说，不算已经改完。
