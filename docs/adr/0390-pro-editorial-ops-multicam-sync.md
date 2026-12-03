# ADR 0390 — 专业修剪、结构编辑与多机位同步核心

- 状态：Accepted（Increment 5.07 / Phase 5B 引擎切片）。
- 来源：`6064ab11ca8f6e43c51b0c94f7c973170b315f87`，唯一父提交 `82a9994f94091748ac29e522fb623f150224a454`。
- 集成位置：Increment 5.06 / ADR 0389 之后；源克隆仅只读核验，不变基、不修改。

## 决策

在既有 NleEngine / NleOp 上追加 RippleTrimOp、RollEditOp、SlipClipOp、SlideClipOp、DetachAudioOp、RelinkAudioOp、SplitEditJLCutOp、CreateCompoundClipOp 与 DecomposeCompoundClipOp。复用已准入 NestResolver 的环与深度限制；非法范围、锁轨、邻接/碰撞等输入按显式拒绝处理。逆操作沿用 4.88 RestoreSlice，恢复前像与规范文档哈希；不宣称新操作已获得字段级 invert。批次在克隆 JSON 上执行，失败以 NLE_BATCH_ABORTED 保持原子性。

新增 MulticamAudioSync 对调用方已提供的 PCM 做有界时域归一化互相关，输出样本偏移与置信度；静音、过短、无相关采用确定性拒绝/无匹配结果，不伪造多机位解码或声学质量验收。

## 诚实边界与规划关系

这是提前独立交付的 Phase 5B 核心，不代表默认工作台专业修剪工具栏/快捷键/多机位 UI 已接通，也没有真实多轨媒体解码、播放同步、相机时钟漂移校正或最终导出渲染接线。NleEngine 的 I-005/I-007 完成声明与 I-004 attach、TrimPlanner/PlanGraph 开放标志仍保持 false，不改 studio_document 生产 schema 或既有冻结验收。实际增量采用 5.07，不将原规划编号错当产品完成状态。

## 父级验证与红线

- `dart analyze packages/studio_nle_ops`：0 issues。
- `dart test packages/studio_nle_ops`：35/35 通过（4.88 既有 9 项未改 + 新增 26 项）。
- 源分支、HEAD、唯一父提交、作者及提交者、干净状态均符合指定值。原始 9 文件仅涉及 NLE 包与证据，新库零 `dart:io`；新增测试读取既有 fixture 的 IO 不被误称为库的运行时 IO。
- 无 build/模型权重/既有冻结测试变更；LICENSE.core、SQLite user_version=9、87 项台账 0/62/12/13 与 XD 0/8/1/1 不变。
- 作者/提交者 `Grok Bot <grok-bot@example.invalid>`；后续联合验证登记于 ADR 0391，仅本地提交，不推送、不 amend、不合 main。
