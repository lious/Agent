# 候选规划 R1：调色页补齐分通道 Lift / Gamma / Gain 色轮

- **日期**：2026-12-28
- **负责助手**：`@美术设计`（调色能力），送字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：候选草稿。纯文档，零 `.dart` 改动。未送审，齐 4/4 审查通过前不编码。
- **编号**：不使用 C31、M40、X34。这三份原文不在本仓库。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」。

## 一、为什么不是上一批界面打磨

上一批本地候选只补实时字幕叠加、序列背景色条、交接向导的播报和深色表面。那些是界面打磨，不是剪映能力对齐。本候选改做能力缺口。

对照 `docs/studio/plan/pro-nle-capability-alignment-v1.md`：

- P-014 要求 Lift/Gamma/Gain 色轮，以及 HSL/RGB 曲线。
- P-013 要求 Input / Creative / Output 三段 LUT 管线。
- P-015 要求 Waveform / Parade / Vectorscope / Histogram。

## 二、现状（对照 `6c25c604` 源码）

调色页在 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 的 `_color`：

- 三段 LUT 每段只有 `identity` 和 `warm` 两个选项。
- Lift、Gamma、Gain 各只有一个滑条。
- HSL 只有色相偏移滑条。亮度曲线只有 `linear` 和 `contrast`。
- 示波器要先点「采样真实抽取帧」。没有真实像素时显示「未提供真实解码像素；不以参考帧伪造示波器」。

`packages/studio_editor_ui/lib/professional_workbench_controller.dart`：

- `readPixels` 从 filmstrip 缓存读 `frameCount: 1`，再缩到宽 64。没有缓存时提示「无真实帧缓存；不以参考帧伪造像素示波器」。
- `gradedPixels` 构造 `color.ColorWheelsNode`，但 lift、gamma、gain 都把同一个标量复制到 R、G、B。因此现在不能分别调三个通道。
- 三段 LUT 的 `warm` 是写死的 `ColorLut1d` 映射，不是用户 `.cube`。
- `scopes` 在已有分级像素上用 `VideoScopesAnalyzer` 计算四种示波器。

时间线胶片条在有缓存帧时标「真实抽取帧」，否则标「参考帧瓦片（非解码帧）」。

## 三、本切片范围

只推进 P-014 里的分通道色轮，不把 P-013、P-015 一并宣称完成。

1. 调色页为 Lift、Gamma、Gain 各提供 R、G、B 三个可调值。保留现有三个总滑条，作为三通道一起改的入口，避免拆掉已有操作。
2. `gradedPixels` 按通道分别写入 `ColorWheelsNode`，不再把一个标量复制到三个通道。三通道相等时，结果必须与现在的标量路径一致。
3. 每个通道保留数值输入或滑条，作为色轮拖动之外的替代操作。一次调整对应一步可撤销编辑；若当前参数只存在于面板状态、没有进入工程命令，规划审核时先核对，不得假装已经写入工程历史。
4. 不新增弹窗。不把参考帧画成示波器。不宣称预览与导出一致，不宣称 HDR 实屏资格。
5. 三段 LUT 仍只有 identity / warm 的限制，本切片不改。示波器仍是点选采样后的 64 宽缩略图像素，本切片不改成跟随播放头的实时帧流。

## 四、明确不做

- 不接入用户 `.cube` 到三段 LUT。
- 不做完整 RGB 曲线编辑器。
- 不改 Agent 时间线路由。AG20 之后仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback` 继续暂缓，不伪造载荷。
- 不启动已暂停的全量测试和六端可视化测试。
- 不合入 `main`，不提交，不推送。

## 五、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. 新增定向测试，文件名待编号确定后定。
4. 本规划文档。

## 六、测试矩阵

- **T1**：Lift、Gamma、Gain 可以分别设置 R、G、B。三通道相同的输入，分级像素与改前标量路径逐字节一致。
- **T2**：只改一个通道时，另外两个通道的分级结果不变。
- **T3**：没有真实帧缓存时，仍显示既有拒绝文案，不出现伪造示波器。
- **T4**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗。
- **T5**：不宣称 PEC、HDR 资格或六端验收。

## 七、诚实边界

只限云端 Linux 静态检查和串行 Widget 单测。本文件是待审规划，不是已实现能力。
