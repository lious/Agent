# 候选规划：D4 专业调色与视频示波器（P-013、P-014、P-015、P-016）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-013、P-014（色轮以外的剩余部分）、P-015、P-016
- **双总清单归属**：组 B 第 1 项 PEC（调色结果须进入节目预览与导出）；组 B 第 2 项美术设计与商业化 UI 工作台。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、与色轮规划的关系

分通道 Lift / Gamma / Gain 色轮由 `candidate-color-wheels-capability-20261228-r4.md` 覆盖（R3 已被 R4 取代）。R1 四位审核都不通过；R2、R3 复审仍有不通过；R4 尚未齐 4/4。本规划不改写 R1、R2、R3、R4，也不把色轮写成已通过。本规划只处理 P-014 中色轮以外的部分，以及 P-013、P-015、P-016。

## 二、现状（对照 `6c25c604` 源码）

### 共同落点

`gradedPixels` 只在 `professional_workbench_panels.dart` 的 `_color` 使用：示波器和调色页高 100 的分级缩略图。节目监视器和导出读取节目文档，不读取这份分级结果。所以调色页的三段 LUT、色轮、HSL、亮度曲线目前都不改变节目画面。

### P-013 三段 LUT — 部分

- 调色页三段 LUT 每段只有 `identity` 和 `warm`；`warm` 是写死的 `ColorLut1d` 映射（R×1.08、B×0.9），不是用户文件。
- 另一条真实路径：检查器「序列文件 LUT」通过 `applySequenceFileLut` 写入序列级 fileLut；`s1_program_compositor.dart` 在 native 采样后对节目帧施加 fileLut。这是单个序列 LUT，不是 Input / Creative / Output 三段，也没有强度。
- Phase 16「3D LUT 与示波器」是内置预设采样，和三段管线分开。

### P-014 HSL / RGB 曲线 — 部分

- HSL 只有「HSL 色相偏移」一个滑条。
- 「亮度曲线」只有 `linear` 和 `contrast` 两个选项，contrast 把中点设为 0.6。没有可增删控制点的曲线编辑器，也没有分通道 RGB 曲线。

### P-015 示波器 — 部分

- 四种示波器可选，由 `VideoScopesAnalyzer` 对分级后的像素计算。
- `readPixels` 从 filmstrip 缓存读 `frameCount: 1`，再缩到宽 64；取的是整个源的第一帧附近，不跟随播放头，也不对应当前片段的 `sourceInUs`。
- 没有真实像素时显示「未提供真实解码像素；不以参考帧伪造示波器」。
- Web 未注入 `filmstripCache`，走拒绝路径。

### P-016 HDR 色彩管理 — 部分，实屏资格受阻

- `HdrColorCapabilityPanel` 是数值 HDR 预览和 tone-map 确认，文件头写明不是 I-059 资格。
- 没有 HDR 实屏、硬编或交付证据。云端 Linux 不能把这项转为通过。

## 三、本规划范围

1. **P-013**：调色页三段 LUT 增加「导入 .cube 文本」入口，复用序列文件 LUT 已有的 cube 解析与校验；每段增加旁路和强度。导入失败显示原因，不回落到 warm。
2. **P-013 / P-014 节目接线（单独后续）**：把调色页参数接入节目合成器，必须写明与序列文件 LUT、字幕叠加的先后顺序，并按 PEC 要求预览与导出使用同一合成路径。本规划只定义顺序草案：源 → Input LUT → 色轮 → HSL/曲线 → Creative LUT → Output LUT → 字幕叠加。顺序须经审核确认。
3. **P-014 曲线**：亮度曲线改为可增删、拖动控制点的单调曲线，保留 linear / contrast 预设；再增加 R、G、B 三条曲线。HSL 增加饱和度、亮度两个滑条。每个控制点有数值输入作为替代操作。
4. **P-015**：示波器采样改为当前播放头所在片段、按 `sourceInUs` 和片段内时间定位的真实帧；播放头移动后旧采样标为过期，不继续当作当前帧。仍是 CPU 缩略图采样，不写成 GPU 实时帧流。
5. **P-016**：只规划元数据贯通和 tone-map 明示；HDR 实屏与交付资格保持未验证。

## 四、明确不做

- 不改写色轮 R3。
- 不宣称 HDR 实屏、硬编或交付资格。
- 不把调色页缩略图写成节目画面。

## 五、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. 节目接线若获批，另列 `packages/studio_document/lib/s1_program_compositor.dart`，须单独送审。
4. 新增定向测试；本规划文档。

## 六、测试矩阵

- **T1**：导入合法 .cube 后对应段使用该 LUT；非法文本显示原因，不使用 warm。
- **T2**：旁路某段后结果等于该段 identity；强度 0 等于旁路。
- **T3**：曲线增删控制点后输出单调，端点保持；旧 linear / contrast 结果不变。
- **T4**：RGB 单通道曲线只改变该通道。
- **T5**：播放头移动后，示波器采样标记为过期；重新采样取播放头对应帧。
- **T6**：无真实帧缓存时保持既有拒绝文案。
- **T7**：节目接线未获批前，调色页改动不改变节目帧；测试断言这一点。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
