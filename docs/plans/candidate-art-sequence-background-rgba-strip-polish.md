# 候选规划 R1：SequenceBackgroundRgbaStrip 剪映式深色序列背景条与无障碍打磨

- **日期**：2026-12-28
- **负责助手**：`@美术设计`
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：候选草稿。纯文档，零 `.dart` 改动。未送审，齐 4/4 审查通过前不编码。
- **编号**：不使用 M40。M40 在另一个账号的记录里已经齐 4/4，原文未进入本仓库。

## 一、双总清单定位（原样保留）

- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **本切片推进项**：组 B 第 2 项（美术设计与商业化 UI 工作台）。打磨专业工作台「基础」页里的序列画布不透明背景色条。

## 二、现状（对照 `6c25c604` 源码）

目标文件：`packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`（405 行）。

- 挂载于 `professional_workbench_panels.dart` 的「基础」页，提交走 `SetSequenceBackgroundRgba` 可逆命令。
- 已使用 `EditingBayTokens`，并强制 `a = 1.0`，非法值在页内提示 `TIMELINE_BACKGROUND_UNSUPPORTED`，不打开弹窗。
- 既有 Key：`seq-bg-preset-<keyId>`（纯黑、影院深灰、纯白、绿幕、蓝幕）、`seq-bg-input-r`、`seq-bg-input-g`、`seq-bg-input-b`、`seq-bg-apply-btn`。
- 文件内没有 `Semantics`，也没有 `liveRegion`。
- 预设是 `InkWell`，没有按钮语义和选中语义。
- 校验失败提示没有 Key，也没有实时播报。
- 外层是 `Container`，不是 `Material(clipBehavior: Clip.antiAlias)`。
- `_previewColor` 在解析失败时返回 `Color(0xFF000000)`，注释写明这是默认不透明黑色画布的色块数据。打磨时保留这层数据色，不把它改成主题色。
- 预设和「应用背景色」已有 `minHeight: 48`。

## 三、打磨范围

1. 保留构造参数、`SetSequenceBackgroundRgba` 发射路径、五个预设和上述 Key。
2. 外层改为 `Material(clipBehavior: Clip.antiAlias)`，继续使用现有 `EditingBayTokens` 深色。
3. 给当前背景说明和校验失败提示补稳定 Key，并加 `Semantics(liveRegion: true)`。
4. 五个预设和「应用背景色」包上 `MergeSemantics + Semantics(button: true)`。预设在对应当前颜色时报告 `selected`。输入非法或无法提交时，「应用背景色」保持禁用并报告 `enabled: false`。
5. 继续拒绝透明背景，不增加 Alpha 滑条，不直接改工程 JSON。
6. 零新增 import。

## 四、文件边界

1. `packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`
2. `packages/studio_editor_ui/test/sequence_background_rgba_strip_candidate_20261228_test.dart`（新增，文件名待编号确定后改）
3. 本规划文档

不改 `professional_workbench_panels.dart`、文档命令实现和主题令牌文件。

## 五、测试矩阵

- **T1**：既有 Key 仍在。当前值说明和校验失败提示有 Key，且为 `liveRegion`。
- **T2**：五个预设和「应用背景色」有按钮语义。非法 RGB 时应用按钮禁用。
- **T3**：合法预设和自定义 RGB 仍发出原来的可逆 `SetSequenceBackgroundRgba`。透明或越界值仍提示 `TIMELINE_BACKGROUND_UNSUPPORTED`，不发射。
- **T4**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗，交互控件保持 `>=48×48dp`。
- **T5**：默认黑色色块仍是数据色。无弹窗，无 `dart:io`。
- **既有回归**：
  1. `packages/studio_editor_ui/test/workbench/sequence_background_rgba_strip_20261218_test.dart`
  2. `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、诚实边界

只限云端 Linux 静态检查和串行 Widget 单测。不宣称预览与导出一致，不宣称六端验收。
