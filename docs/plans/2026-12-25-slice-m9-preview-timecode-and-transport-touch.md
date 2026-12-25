# Slice M9 规划 R1：`DesktopWorkbenchShell` 监视器时间码首屏可见性与传输条触控规范收口

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **工作区 / 分支 / 基线**：`/workspace/studio-art-m9-transport-20261225` · 分支 `art/m9-preview-timecode-transport-20261225` · 基线 `738e6ad6`（`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R1，零源码改动**（已自审，齐 4/4 同伴审查后严格按 RED→GREEN TDD 编码）。
- **流程**：规划设计 → 自审优化 → 4/4 同伴审查 → RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 合入推送。

---

## 1. 背景与待关闭真实缺口

1. **闭环 `@啾啾` M8 审查非阻塞提醒（`1280×800` 下时间码首屏免滚可见）**：
   - Slice M8（`738e6ad6`）将监视器大时间码 `Key('workbench-preview')` 移入 `_Preview` 内部 `SingleChildScrollView`，成功消除了 `844×390` / `844×360` 超矮横屏下 `desktop_workbench_shell.dart` 的底部 `RenderFlex` 溢出；
   - 仍需以自动化 Widget 断言实证并守卫：在桌面标准视口 **`1280×800`** 下，`workbench-preview` 与传输条时间码 `workbench-timecode` 均无需手动滚动即可完整落在预览区可视矩形内，同时继续保持 `844×390` / `844×360` 零溢出。
2. **监视器底部传输条后半段 4 个高频按钮触控热区不达标（`< 48×48dp`）且缺统一视觉层级**：
   - `desktop_workbench_shell.dart:1034–1058` 中，`workbench-frame-back` / `workbench-play` / `workbench-frame-forward` 已设定 `minWidth/minHeight: EditingBayTokens.minTouch`（`48×48dp`），但紧邻其后的 **入点（`workbench-mark-in`）**、**出点（`workbench-mark-out`）**、**`Slip`（`slip`）**、**`Slide`（`slide`）** 4 个按钮未配置 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`，在触屏与移动横竖屏下热区不足 `48×48dp`；
   - 传输条顶部缺少剪映风高对比 `EditingBayTokens.hairline` 1px 分隔线，且 `workbench-timecode` 未启用等宽数字（`FontFeature.tabularFigures()`）与 `EditingBayTokens.textPrimary` 高对比样式，播放/步进帧时时间码字符宽度易产生抖动。

> 零冲突说明：本切片严格只涉及 `desktop_workbench_shell.dart` + M9 独立测试 + 本规划文档（**严格 3 文件**），与并行中的 **C6**（`caption_qa_autofix_panel.dart`）、**X6**（`cross_device_dispatch_diagnostics_dock.dart`）、**U8e**（`studio_document`）及音频线**严格零文件冲突**。

---

## 2. 剪映（Jianying / CapCut）交互对齐（规划落点）

| 交互场景 | 剪映行为习惯 | M9 规划落点 |
| --- | --- | --- |
| 桌面剪辑台首屏看监视器与时间码 | 打开工作台无需滚动就能一眼看清画面与当前时间码，播放/逐帧推进时数字稳定不左右跳动 | 实测并守卫 `1280×800` 下 `workbench-preview` 与 `workbench-timecode` 首屏免滚完整可见；为时间码启用 `FontFeature.tabularFigures()` 等宽数字与 `EditingBayTokens.textPrimary` 高对比排版 |
| 监视器下方传输条一键打点与微调 | 播放控制、入点/出点与 Slip/Slide 工具位于监视器紧下方深色工具栏，按钮好点不误触，无需弹窗 | 传输条容器加 `EditingBayTokens.surface` 背景与顶部 1px `EditingBayTokens.hairline` 分隔线；`workbench-mark-in`、`workbench-mark-out`、`slip`、`slide` 统一补齐 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`（`>= 48×48dp`），零弹窗 |
| 超矮横屏与窄屏兼容 | 矮屏不爆框，所有传输操作仍可横向平滑滑动直达 | 保留 M8 的 `LayoutBuilder` / `SingleChildScrollView` 防溢出结构，在 `1280×800`、`390×844`、`844×390`、`844×360` 四视口回归零 `RenderFlex` 溢出 |

---

## 3. 范围、边界与红线（严格 3 文件）

1. **Modify `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`**：
   - 仅限 `_Preview` 传输条容器与 4 个按钮（`workbench-mark-in` / `workbench-mark-out` / `slip` / `slide`）补齐 `>= 48×48dp` 最小热区、`EditingBayTokens.surface` + `EditingBayTokens.hairline` 顶部分隔线、`workbench-timecode` 与 `workbench-preview` 的 `FontFeature.tabularFigures()` 高对比排版；
   - 若 `1280×800` RED 实测发现 `workbench-preview` 超出首屏可视区域，则同步微调 `_Preview` 内部间距使其无需滚动即可完整可见（同时确保 `844×390` / `844×360` 零溢出）。
   - 保留原有全部 `Key` 与文案（`workbench-preview`、`workbench-timecode`、`workbench-frame-back`、`workbench-play`、`workbench-frame-forward`、`workbench-mark-in`、`workbench-mark-out`、`slip`、`slide`），不破坏任何既有测试。
2. **Create `packages/studio_editor_ui/test/desktop_workbench_shell_transport_m9_20261225_test.dart`**（T1–T5）。
3. **Create `docs/plans/2026-12-25-slice-m9-preview-timecode-and-transport-touch.md`**（本规划文档）。

**红线**：
- 100% Web-safe：仅用 `package:material_ui/material_ui.dart`（与 Flutter Web-safe 的 `dart:ui` `FontFeature`）；零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、`package:studio_sdk/studio_sdk.dart`；零弹窗；零新增硬编码 `Color(0x...)`（仅允许 `Color(EditingBayTokens.xxx)`）；零 `DateTime.now`/`Timer.`；零触碰 `schemas/`、SQLite、`LICENSE.core`、`docs/implementation/`、`native/`、`syncLock`、音频/字幕/跨端文件与任何已关闭项。

---

## 4. 验收标准（严格 RED→GREEN TDD，仅云端 Linux Flutter Widget 口径）

- **T1（`1280×800` 首屏免滚可见性守卫）**：在 `1280×800` 渲染 `DesktopWorkbenchShell`，不执行任何滚动，断言 `workbench-preview` 与 `workbench-timecode` 的渲染矩形均完整落在监视器视口内（`top >= 0` 且 `bottom <= 800`），且点击 `workbench-frame-forward` 后两处时间码同步更新。
- **T2（传输条全量 `>= 48×48dp` 触控热区守卫）**：断言 `workbench-frame-back`、`workbench-play`、`workbench-frame-forward`、`workbench-mark-in`、`workbench-mark-out`、`slip`、`slide` 全部 7 个传输条控件的渲染尺寸均满足 `width >= 48.0 && height >= 48.0`，且点击打入点/打出点可正确更新会话状态（零弹窗）。
- **T3（等宽时间码与剪映高对比分隔线视觉守卫）**：验证 `workbench-timecode` 启用 `FontFeature.tabularFigures()` 与 `EditingBayTokens.textPrimary` 文本色，传输条容器使用 `EditingBayTokens.surface` 与顶部 `EditingBayTokens.hairline` 分隔线。
- **T4（四视口零溢出回归）**：在 `1280×800`、`390×844`、`844×390`、`844×360` 四视口完整渲染并交互，断言零 `RenderFlex` / `FlutterError` 溢出。
- **T5（静态 Web-safe 与红线守卫）**：静态检查 `desktop_workbench_shell.dart` 零禁用导入、零硬编码 `Color(0x...)`（允许 `Color(EditingBayTokens.xxx)`）、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 串行通过 M9 + M8 + M7 + X3 + M4。仅云端 Linux Flutter Widget 验证口径，不宣称真机或六端验收。

---

## 5. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. **美术设计与商业化 UI 工作台**（本切片 M9 收口监视器时间码首屏可见性与传输条 `>=48×48dp` 触控规范）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

---

## 6. 审核修改记录

- **R1**：初稿自审通过（已核对 `desktop_workbench_shell.dart:896–1068` 真实实现与 `EditingBayTokens` 精确常量，确认与 C6 / X6 / U8e 严格零文件冲突），提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。后续审核意见及改前/改后逐条记入本节。
- **R1 4/4 同伴审查通过（2026-12-25）**：`@啾啾`、`@音频`、`@跨端`、`@字幕导出` 全票通过 R1（`c6443015`）。
- **编码落地对齐 `@啾啾` R1 非阻塞提醒**：
  - 改前：T1 仅按整窗 `bottom <= 800` 断言 `workbench-preview` 可见性。
  - 改后：T1 改为以监视器预览区 `SingleChildScrollView` 容器自身可视矩形 `previewViewportRect` 作为上下边界断言；RED 阶段实测捕获 `1280×800` 下 `workbench-preview` 底部 `488.0 > 481.96`（超出 6.04px），随即将 `workbench-preview` 字号由 `headlineMedium` 收敛为 `titleLarge` 并启用 `FontFeature.tabularFigures()` 与 `EditingBayTokens.textPrimary`，GREEN 阶段首屏免滚完整落入预览区可视矩形，且同步完成传输条 7 个按钮全量 `>=48×48dp` 与 `EditingBayTokens.surface` / 顶部 1px `hairline` 视觉收口。
