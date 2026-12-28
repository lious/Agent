# 候选规划：D4 专业调色与视频示波器（P-013、P-014 其余、P-015、P-016，R2）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R1 经四位审核均不通过，现修订为 **R2（待 4/4 复审）**
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-013、P-014（色轮以外的剩余部分）、P-015、P-016
- **双总清单归属**：组 B 第 1 项 PEC（调色结果须进入节目预览与导出；节目接线单列后续）；组 B 第 2 项美术设计与商业化 UI 工作台。

## 一、与色轮规划 R4 的关系

分通道 Lift / Gamma / Gain 色轮由 `candidate-color-wheels-capability-20261228-r4.md` 覆盖，**R4 已获字幕导出、音频、跨端、美术设计 4/4 通过，正在按 R4 编码**。本规划不改写 R4 已定的色轮公式、交互、还原规则与测试，只处理 P-014 中色轮以外的部分（HSL 饱和度/亮度、自定义亮度与 RGB 曲线），以及 P-013、P-015、P-016。

**与色轮 R4 共用文件的保护规则**：
- 本规划必须在 **色轮 R4 编码完成并核对落地之后** 再基于最新源码修改 `professional_workbench_panels.dart` 和 `professional_workbench_controller.dart`，禁止并行修改。
- R4 在 `professionalData['clips'][clipId]` 新增的 9 个分通道偏移键（`liftR`、`liftG`、`liftB`、`gammaR`、`gammaG`、`gammaB`、`gainR`、`gainG`、`gainB`）以及原有主值键（`lift`、`gamma`、`gain`）由 R4 全权定义；本规划新增的 LUT、曲线、HSL 键必须使用独立键名，写入时按单键增量更新（`c.set(key, value)`），**严禁整对象覆盖** `professionalData['clips'][clipId]`，防止冲掉 R4 字段。

## 二、现状（对照 `6c25c604` 源码）

### 共同落点

`gradedPixels` 只在 `professional_workbench_panels.dart` 的 `_color` 使用：示波器和调色页高 100 的分级缩略图。节目监视器和导出读取节目文档，不读取这份分级结果。调色页的三段 LUT、色轮、HSL、亮度曲线目前都不改变节目画面。

### P-013 三段 LUT — 部分

- 调色页三段 LUT 每段只有 `identity` 和 `warm`；`warm` 是写死的 `ColorLut1d` 映射（R×1.08、B×0.9），不是用户文件。
- `ProfessionalInspector` 已有宿主注入的 `fileLutCubeTextPicker`（透传链：`StudioDesktopShellApp` → `DesktopWorkbenchShell` → `ProfessionalInspector`），包内不引入 `dart:io`。
- 序列文件 LUT 通过 `applySequenceFileLut` 写入序列级 `fileLut`，`s1_program_compositor.dart` 在 native 采样后施加，但它不是三段 LUT 也没有强度。

### P-014 HSL / RGB 曲线 — 部分

- HSL 只有「HSL 色相偏移」（键 `hue`）一个滑条。
- 「亮度曲线」（键 `rgbCurve`）只有 `linear` 和 `contrast` 两个选项。没有可增删控制点的曲线编辑器，也没有分通道 RGB 曲线。

### P-015 示波器 — 部分

- 四种示波器可选，由 `VideoScopesAnalyzer` 对分级后的像素计算。
- `readPixels` 从 filmstrip 缓存读 `frameCount: 1`，缩到宽 64，取的是整个源的第一帧附近，不跟随播放头，也不对应当前片段的 `sourceInUs`。
- 没有真实像素时显示「未提供真实解码像素；不以参考帧伪造示波器」。Web 未注入 `filmstripCache`，走拒绝路径。

### P-016 HDR 色彩管理 — 部分，实屏资格受阻

- `HdrColorCapabilityPanel` 是数值 HDR 预览和 tone-map 确认，文件头写明不是 I-059 资格。没有 HDR 实屏、硬编或交付证据。

## 三、本规划范围

1. **P-013 三段 LUT（入口、复用与存储已定）**：
   - 每段（`inputLut`、`creativeLut`、`outputLut`）支持「选择 .cube 文件」和「粘贴 .cube 文本」两种方式，**优先复用宿主注入的 `fileLutCubeTextPicker` 端口**读取文本（包内不引入 `dart:io`）；同时保留页内多行文本粘贴框作为无文件选择器或手动粘贴时的替代入口。
   - 宿主未注入 `fileLutCubeTextPicker` 时（如 Web 或无桌面文件端口的宿主），「选择 .cube 文件」按钮禁用并显示「此平台未配置文件选择器，请在下方粘贴 .cube 文本」，粘贴框仍可解析合法 `.cube` 文本。
   - **存储位置**：解析并校验通过后，将规范化 LUT 数据（含名称、尺寸、表项或校验后的 `.cube` 文本）、旁路开关与强度（`0.0–1.0`）存入 `professionalData['clips'][clipId]` 的独立键（`inputLutData`/`creativeLutData`/`outputLutData`、`*Bypass`、`*Strength`），随工程保存与撤销恢复，不改动原有 `inputLut`/`creativeLut`/`outputLut` 预设键的旧工程兼容。导入失败显示具体解析错误原因，不回落到 `warm`。
2. **P-013 / P-014 节目接线（单独后续，不在本切片编码）**：
   - 本规划只定义后续节目接线顺序草案：源 → Input LUT → 色轮 → HSL/曲线 → Creative LUT → Output LUT → 字幕叠加。具体接入 `s1_program_compositor.dart` 须另立规划并单独送 4/4 审核。
3. **P-014 自定义亮度曲线与 RGB 分通道曲线（单调约束与存储已定）**：
   - 保留 `linear` / `contrast` 预设，增加可增删、拖动控制点的亮度曲线以及 R、G、B 三条单通道曲线；HSL 增加饱和度（`saturation`）与亮度（`lightness`）两个滑条。
   - **拖动越过相邻控制点的处理（保持单调）**：按横坐标 `x`（输入亮度/通道值，`[0, 1]`）排序；两端点 `x = 0` 与 `x = 1` 不可删除且横坐标固定。拖动中间控制点时，其 `x` 实时夹取在 `[前一点 x + 0.01, 后一点 x - 0.01]` 区间内，**不允许越过或与相邻控制点重合**；纵坐标 `y` 夹取在 `[0, 1]`。数值输入超出该范围时按同一边界夹取。插值采用保单调分段三次插值（Fritsch–Carlson / PCHIP），防止过冲。
   - **存储位置**：存于 `professionalData['clips'][clipId]` 的独立键 `lumaCurvePoints`、`redCurvePoints`、`greenCurvePoints`、`blueCurvePoints`（每项为有序 `[{x, y}]` 数组），缺省时回落到原有 `rgbCurve` 预设，不覆盖 R4 的 9 个色轮偏移键。每个控制点均提供 `x`、`y` 数值输入作为替代操作，一次拖动合成一步撤销。
4. **P-015 示波器**：采样改为当前播放头所在片段、按 `sourceInUs` 和片段内时间定位的真实帧；播放头移动后旧采样标为过期，不继续当作当前帧。仍是 CPU 缩略图采样，不写成 GPU 实时帧流。
5. **P-016**：只规划元数据贯通和 tone-map 明示；HDR 实屏与交付资格保持未验证。

## 四、平台差异（按端分别列明）

| 平台 | .cube 导入、曲线交互与示波器采样 | 诚实边界 |
| --- | --- | --- |
| 原生桌面（云端 Linux 实测；macOS / Windows 共用端口） | 宿主可注入 `fileLutCubeTextPicker` 选择本地 `.cube` 文件，也支持页内粘贴文本；原生 demo 注入 `filmstripCache` 可采真实帧。曲线支持鼠标拖动控制点与数值输入。 | 本轮仅在云端 Linux 验证，不写成 macOS / Windows 真机通过。 |
| Web（`apps/studio_web`） | 未注入 `fileLutCubeTextPicker` 时禁用文件选择按钮并提示原因，用户可在页内粘贴 `.cube` 文本；未注入 `filmstripCache`，示波器与缩略图继续走「未提供真实解码像素」拒绝路径。曲线与 HSL 参数仍可编辑和保存。 | 不宣称浏览器实测通过，不伪造示波器像素。 |
| 移动端触屏（iOS / Android 紧凑布局） | 曲线画布内开始的拖动（含纵向拖动）由曲线编辑器接管，不传递给外层 `SingleChildScrollView`；画布外纵向拖动仍滚动面板。控制点热区 ≥48×48dp，画布下方固定提供所选控制点的 `x`/`y` 数值输入及「添加点 / 删除点」按钮作为触屏替代。 | 390×844 / 844×390 Widget 测试不写成 iOS / Android 真机通过。 |

## 五、明确不做

- 不改写色轮 R4 已定的行为与存储键。
- 不在本切片改动 `s1_program_compositor.dart`，不把调色页缩略图写成节目画面。
- 不宣称 HDR 实屏、硬编或交付资格。

## 六、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. 节目接线若后续获批，另列 `packages/studio_document/lib/s1_program_compositor.dart`，须单独送审。
4. 新增定向测试；本规划文档。

**重叠文件先后顺序**：必须在 **色轮 R4 编码落地核对** 之后修改上述 1、2 两文件（第 2 顺位，在 D2/D3/D5/D6/D7 之前），且只做增量键写入，不触碰 R4 的 9 个分通道键。

## 七、测试矩阵

- **T1**：经 `fileLutCubeTextPicker` 或粘贴框导入合法 `.cube` 后对应段使用该 LUT；未注入 picker 时文件按钮禁用并提示；非法文本显示原因，不回落到 `warm`。
- **T2**：旁路某段后结果等于该段 identity；强度 0 等于旁路。
- **T3**：曲线增删控制点后输出单调，拖动中间点无法越过相邻点（保持 `0.01` 间距），端点保持；旧 `linear` / `contrast` 结果不变；不覆盖 R4 的 9 个色轮偏移键。
- **T4**：RGB 单通道曲线只改变该通道；曲线画布内纵向拖动不触发外层面板滚动，数值输入可改控制点。
- **T5**：播放头移动后，示波器采样标记为过期；重新采样取播放头对应帧。
- **T6**：无真实帧缓存（含 Web）时保持既有拒绝文案。
- **T7**：节目接线未获批前，调色页改动不改变节目帧；测试断言这一点。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
