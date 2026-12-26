# Slice M30 规划 R1：`MotionFxInspectorPanel` 剪映式深色动效/变速/蒙版/调节层检查器面板升级

> **分支与工作区**：`/workspace/studio-art-m30-motion-fx-inspector-dark-touch-20261226` · `art/m30-motion-fx-inspector-dark-touch-20261226` · 基线 `7a22b589`（`feat/studio-foundation-20261125`）  
> **状态**：**规划 R1（提请 4/4 只读审查，齐 4/4 前零编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境进行静态分析与串行 Flutter Widget 单测验证，**不宣称**物理真机验证、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或实时 GPU/AI 分割渲染管线。

---

## 一、双总清单完整保留（原样逐项核对，不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**：本切片为纯声明式检查器视图，透传 `onTrackChanged` 至 `BezierCurveEditorCard`，不改命令栈或逆操作矩阵。
2. **Agent 时间线路由**：本切片不触碰 Agent 路由或工具注册表。
3. **跨端工程互通与归档**：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档协议。
4. **后台任务中心**：本切片纯本地同步 UI 渲染，不引入阻塞任务或弹窗。
5. **全量测试**：本切片新增 M30 专属 T1–T5 并串行回归 `strip_editing_bay_tokens_conformance_20261219_test.dart` 及既有动效/曲线检查器单测；全量测试保持敞口。

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**：本切片明确保留底部诚实声明「数据/CPU 参考求值；尚未连接实时 GPU、默认预览及导出渲染管线。」，不宣称 PEC。
7. **美术设计与商业化 UI 工作台**（**本切片直接推进项**）：将 `MotionFxInspectorPanel`（关键帧贝塞尔曲线、曲线变速、蒙版栈与调节图层检查器）升级为剪映式高对比深色编辑台 `EditingBayTokens` 视觉层次与清晰分区卡片。
8. **音频/字幕/跨端三条专项线收口**：本切片零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore` 与跨端 XD10/直接 RTC 策略。
9. **六端全量可视化交互测试**：按用户指令暂缓至其他功能与 UI 收口后执行（每端独立 ≥10,000 用例）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与行为习惯对齐（原创视觉、洁净许可）

1. **深色编辑台容器与分层卡片**：
   - 外层采用 `Material(key: const Key('motion-fx-inspector-panel'), color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` 描边 + `cardRadius`。
   - 变速（`motion-fx-speed-ramp-card`）、蒙版（`motion-fx-mask-card`）、调节图层（`motion-fx-adjustment-card`）三张摘要卡片统一从默认亮色 `Card` 升级为 `Material(color: Color(EditingBayTokens.surfaceRaised), clipBehavior: Clip.antiAlias)` + `hairline` 描边 + `cardRadius`，分区标题采用 `textPrimary` 加粗，状态指标采用 `textSecondary`，并附高对比状态胶囊（已挂载 / 未挂载，使用 `statusOk` / `statusInfo` 语义色）。
2. **不可关闭诚实声明徽标**：
   - 保留原样诚实文案「数据/CPU 参考求值；尚未连接实时 GPU、默认预览及导出渲染管线。」，升级为 `motion-fx-honesty-badge`（`surfaceRaised` + `statusInfo` 描边 + `Semantics(liveRegion: true)`），原位可见且不可关闭。
3. **响应式窄栏防溢出与零弹窗**：
   - 全卡片使用 `Column(crossAxisAlignment: CrossAxisAlignment.stretch)` 与 `Wrap` 头部标签，确保 `240dp` 窄检查器、`390×844`、`844×390`、`1280×800` 四视口均零 `RenderFlex` 溢出，零弹窗。

---

## 三、严格变更范围与兼容性承诺（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`
   - **100% 保留** `MotionFxInspectorPanel` 构造签名（`track`、`onTrackChanged`、`speedRamp`、`masks`、`layers = const []`、`playhead = 0`、`videoTrackIndex = 0`）与全部既有展示文案及 `BezierCurveEditorCard` 透传。
   - **新增 Key**：`motion-fx-inspector-panel`、`motion-fx-speed-ramp-card`、`motion-fx-mask-card`、`motion-fx-adjustment-card`、`motion-fx-honesty-badge`。
   - **仅新增 import**：`package:studio_editor_ui/workbench_editing_bay_theme.dart`。
   - **红线承诺**：100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk`/`package:flutter/material.dart`，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`，不触碰 `studio_editor_ui.dart` 或 `workbench_editing_bay_theme.dart`。
2. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-m30-motion-fx-inspector-dark-touch.md`（本规划文档）

**零文件冲突核验**：与最新主线 `7a22b589` 及在途 **C21 / M29 / X24 / AG15** 严格零文件重叠。

---

## 四、TDD 测试矩阵（纯 RED → GREEN）

- **T1（深色容器、三张分组卡片与不可关闭诚实徽标）**：默认空参数渲染 `motion-fx-inspector-panel`（`Material(surface, antiAlias)`）、三张 `surfaceRaised` 卡片（`motion-fx-speed-ramp-card` / `motion-fx-mask-card` / `motion-fx-adjustment-card`）与 `motion-fx-honesty-badge`（含「数据/CPU 参考求值；尚未连接实时 GPU、默认预览及导出渲染管线。」），并显示「变速：未挂载曲线」。
- **T2（挂载变速曲线、蒙版栈与调节图层实时求值）**：传入真实 `SpeedRampCurve`、`MaskStack`、`AdjustmentLayerClip` 与 `playhead`/`videoTrackIndex`，验证三张卡片准确呈现重算时长、蒙版层数/形状与仅作用于下方视频轨的生效调节图层。
- **T3（`BezierCurveEditorCard` 透传与回调保留）**：传入 `KeyframeTrack` 与 `onTrackChanged`，验证 `BezierCurveEditorCard` 正常渲染且零弹窗。
- **T4（四视口零溢出）**：在 `240dp` 窄检查器、`390×844`、`844×390`、`1280×800` 下完整渲染空态与满载态，断言零 `RenderFlex` 溢出与零异常。
- **T5（静态红线守卫）**：过滤注释扫描 `lib/motion_fx_inspector_panel.dart`，确认导入 `workbench_editing_bay_theme.dart` 且零 Web-unsafe、零 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`。

---

## 五、文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `7a22b589` 初版规划提交，对齐剪映深色动效/变速/蒙版/调节层检查器与 3 文件边界，提请 4/4 只读审查 |

---

## 六、R2 编码实现与实跑证据（云端 Linux 口径）

- **4/4 规划审批完成**：啾啾 ✅ + 跨端 ✅ + 音频 ✅ + 字幕导出 ✅（基于 `af2713a3`）。
- **纯 RED 验证**：先新增 `test/motion_fx_inspector_panel_m30_20261226_test.dart`（不改 `lib/motion_fx_inspector_panel.dart`），串行运行返回 `+3 -2`（T1 / T5 按预期失败，`PURE_RED_EXIT_CODE=1`）。
- **GREEN 实跑证据**：
  - `flutter analyze --no-pub lib/motion_fx_inspector_panel.dart test/motion_fx_inspector_panel_m30_20261226_test.dart` → **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`：
    - `test/motion_fx_inspector_panel_m30_20261226_test.dart`（`5/5`）
    - `test/motion_fx_authoring_test.dart`（`9/9`）
    - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`3/3`）
    - 合计 → **`17/17 All tests passed!`**
  - 静态红线守卫：`M30_REDLINE: CLEAN`（100% Web-safe，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）。

| R2 | 2026-12-26 | 齐 4/4 后完成纯 RED（`+3 -2`）→ GREEN（`flutter analyze` 无问题，串行回归 `17/17 All tests passed!`），补录实跑证据，提请 4/4 代码复测 |
