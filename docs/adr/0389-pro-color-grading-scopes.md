# ADR 0389 — 专业调色与视频示波器核心

- 状态：Accepted（Increment 5.06 / Phase 5D 引擎切片）。
- 来源：`f915819949cc60fdee448f5ccd673233a3d0a631`，唯一父提交 `82a9994f94091748ac29e522fb623f150224a454`。
- 集成基线：`323d2bd71b4ae3a3b7dd0c1fa1c564e43775c8ca`；仅本地隔离重放，不修改冻结源克隆。

## 决策

扩展 `studio_color_hdr`，保留已有色彩/HDR 契约及既有测试，新增纯 Dart 的 ColorLut / 三段 Input → Creative（强度混合）→ Output LUT 管线、GamutGuard clamp/softClip、Lift/Gamma/Gain 色轮、HSL secondary qualifier、RGB/Luma 曲线及 MonotoneCubicSpline。VideoScopesAnalyzer 对调用方提供的已解码 RGBA8/颜色数据计算 Waveform / RGB Parade / Vectorscope / Histogram 统计。有限值和合法范围行为以本次 CPU 数值测试为准，不把图表统计包装为已接实时视频管线。

## 诚实边界与规划关系

这是 Phase 5D 的核心引擎切片，尚未接入默认 DesktopWorkbenchShell 调色 UI、真实媒体逐帧解码、GPU 实时渲染、导出同值采样或实机 HDR 显示链路。softClip 属数值保护，不等于经显示设备资格验证的 HDR tone mapping；不声称 I-059 / V-006 完成。实际合入顺序采用 Increment 5.06，与原路线中的计划编号区分，不改既有冻结规划/台账状态。

## 父级验证与红线

- `dart analyze packages/studio_color_hdr`：0 issues。
- `dart test packages/studio_color_hdr`：33/33 通过（既有 9 项 + 新增 24 项）。
- 源分支干净、HEAD/唯一父提交/作者及提交者与指定值一致；原始 14 文件差异仅限此包，既有测试未修改，整个包无 `dart:io` 导入，无 build/模型权重。
- 作者/提交者为 `Grok Bot <grok-bot@example.invalid>`；冻结台账保持 0/62/12/13 与 XD 0/8/1/1，LICENSE.core、SQLite user_version=9 与冻结 remainingAcceptance/测试均不变。
- 后续 5.08 联合验证在 ADR 0391 登记；不以本包单元测试替代 UI、GPU 或真机资格。
