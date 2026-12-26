# Slice M32 规划 R1：`LiveTransitionPreviewControls` 剪映式深色转场预览控制与无障碍触控升级

> **负责人**：美术设计助手  
> **独立工作区 / 分支**：`/workspace/studio-art-m32-live-transition-preview-dark-touch-20261226` · `art/m32-live-transition-preview-dark-touch-20261226`  
> **基线提交**：`ae9b6665`（`feat/studio-foundation-20261125`，已含 AG15 `3ef372bb`、M30 `ae9b6665`）  
> **推送保护**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为转场预览控件深色视觉与触控升级，不修改编辑器命令栈与逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或工具注册表）
3. **跨端工程互通与归档**（保留：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：本切片原位同步预览控制与播放/复位，不引入阻塞弹窗）
5. **全量测试**（保留：本切片新增 M32 专属 T1–T5，并串行回归 `live_transition_preview` 既有测试与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（**本切片 M32 直接推进桌面/移动主路径工作台转场实时预览控制（叠化 `dissolve` / 亮度遮罩 `incomingLuma`）的剪映式高对比深色视觉与 `>=48×48dp` 触控升级**）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：本切片零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore` 及 XD10/跨端协议）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`LiveTransitionPreviewControls`（`packages/studio_editor_ui/lib/live_transition_preview.dart`，277 行）负责工作台实时转场过程预览控制（`dissolve` / `incomingLuma`、进度滑块、播放/暂停与复位、亮度柔边 `Softness` 与反相 `Invert luma`）。对照主线 `ae9b6665` 源码存在四项高优先级视觉与触控缺口：

1. **缺少剪映深色编辑台分层**：当前为裸 `Column`，未包裹 `EditingBayTokens.surface` 外框与 `surfaceRaised` 分区卡片，缺少 `hairline` 描边与 `cardRadius` 统一圆角。
2. **交互控件使用 `VisualDensity.compact` 且触控不足 `48×48dp`**：`ChoiceChip`、`FilterChip` 与固定 `Row` 里的 `TextButton`（`Play`/`Reset`）在桌面窄侧栏与移动端触控偏小，且固定 `Row` 在 `240dp` 窄面板下易挤压。
3. **缺少播放状态实时语义徽标与不可关闭诚实边界提示**：未在界面上以 `Semantics(liveRegion: true)` 清晰标示当前转场类型与「仅限已准入叠化 / 亮度转场；未准入技法原样拒绝、不静默回退」诚实约束。
4. **源码顶部注释含敏感字面量**：第 2 行注释含易触发静态守卫误报的字面量，本次一并改写为清晰中文/英文无误报描述。

### 剪映（CapCut / Jianying）视觉与交互层级对齐（100% 原创资产与 Token）
- **高对比深色编辑台分层**：外层使用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` + `cardRadius`，内层分为转场技法选择卡、进度与播控卡、亮度遮罩参数卡（仅 `incomingLuma` 时显示）与底部不可关闭诚实徽标，全部使用 `EditingBayTokens`，零硬编码 `Color(0x...)`。
- **响应式 `Wrap` 与 `>=48×48dp` 触控**：技法切换、播控按钮、滑块行与反相开关均显式约束 `minWidth/minHeight >= EditingBayTokens.minTouch`（`48dp`），在 `240dp` 窄侧栏及三视口（`390×844` / `844×390` / `1280×800`）下零 `RenderFlex` 溢出；零弹窗。

---

## 2. 详细设计（100% 向后兼容既有构造签名、Key 与 Ticker 行为）

- **100% 保留项**：
  - `LiveTransitionPreviewCanvas`、`LiveTransitionPreviewPainter`、`LiveTransitionPreviewControls({super.key, required this.controller})`、`LiveTransitionPreviewTicker` 构造签名与全部逻辑不变。
  - 全部既有 Key 与核心文案 100% 保留：`live-transition-preview-canvas`、`live-transition-kind-dissolve`、`live-transition-kind-incomingLuma`、`live-transition-progress-label`、`live-transition-progress`、`live-transition-play`、`live-transition-reset`、`live-transition-softness-label`、`live-transition-softness`、`live-transition-invert`。
- **新增稳定 Key 与深色视觉升级**：
  - `Key('live-transition-controls-panel')`：外层 `Material(surface)` + `hairline` + `cardRadius`。
  - `Key('live-transition-kind-card')`：转场技法 `surfaceRaised` 卡片（`Wrap` 标题 + 当前状态胶囊 + `>=48dp` `ChoiceChip`）。
  - `Key('live-transition-playback-card')`：进度与播控 `surfaceRaised` 卡片（`Wrap` 进度标签 + `>=48dp` 进度滑块 + `Wrap` `>=48×48dp` `Play`/`Pause` 与 `Reset` 按钮）。
  - `Key('live-transition-luma-card')`：`incomingLuma` 专属 `surfaceRaised` 参数卡（`Softness` 滑块行 `>=48dp` + `Invert luma` `>=48dp` `FilterChip`）。
  - `Key('live-transition-honesty-badge')`：不可关闭诚实徽标（`Semantics(liveRegion: true)` + `surfaceRaised` + `statusInfo` 描边，声明仅限已准入叠化 / 亮度转场过程预览，未准入技法显式拒绝且不静默回退）。

---

## 3. 严格变更范围与零冲突核对（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/live_transition_preview.dart`（仅新增 `package:studio_editor_ui/workbench_editing_bay_theme.dart` 导入；100% Web-safe，零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`）
2. `packages/studio_editor_ui/test/live_transition_preview_m32_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-m32-live-transition-preview-dark-touch.md`（本规划文档，R2 补录审批与纯 RED → GREEN 证据）

**零文件冲突核验**：与最新主线 `ae9b6665` 及在途 **M31 / C22 / C23 / X25 / AG16** 严格零文件重叠；不触碰 `studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、音频/字幕/跨端协议或 `schemas/project.schema.json`。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（深色面板层级、既有 Key 保真与不可关闭诚实徽标）**：验证 `live-transition-controls-panel` 使用 `EditingBayTokens.surface`，`kind/playback` 卡片使用 `surfaceRaised`，`live-transition-honesty-badge` 带 `Semantics(liveRegion: true)`，且默认 `dissolve` 隐藏 `live-transition-luma-card`。
- **T2（`incomingLuma` 切换、柔边/反相/进度与播控交互保真）**：点击 `live-transition-kind-incomingLuma` 展示 `live-transition-luma-card`，交互 `Softness`、`Invert luma`、`Progress`、`Play`/`Pause`、`Reset` 准确写回 `StudioWorkbenchController`，无弹窗。
- **T3（`LiveTransitionPreviewCanvas` 渲染无异常）**：验证 `dissolve` 与 `incomingLuma` 预览画布正常挂载。
- **T4（四视口 `240dp` / `390×844` / `844×390` / `1280×800` 零溢出与 `>=48×48dp` 触控目标）**：在 `incomingLuma` 全量展开态下断言零 `RenderFlex` 溢出，所有交互控件高度/尺寸满足 `>= 48dp`。
- **T5（静态红线守卫）**：扫描 `lib/live_transition_preview.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`。

---

## 5. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `ae9b6665` 撰写 Slice M32 规划初稿：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、T1–T5 矩阵与严格 3 文件边界，完成自审清零，提请 4/4 只读审查 |
| R2 | 2026-12-26 | 补录 4/4 规划审批（啾啾/音频/字幕导出/跨端）、纯 RED（`+1 -4`，`PURE_RED_EXIT_CODE=1`）、GREEN 实现、`flutter analyze --no-pub`（`No issues found!`）与串行回归 `14/14 All tests passed!`（M32 `5` + M22 `5` + `task7_center_preview_no_prefab_schematic_test` `1` + EditingBayTokens `3`），提请 4/4 代码复测 |
