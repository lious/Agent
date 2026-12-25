# Slice M18 规划 R1：`Nerf3dgsL1InspectionPanel` 深色编辑台层级、L0/L1/L2 语义分级与全平台 48dp 触控规范化

> **状态**：Plan R1（纯规划提交，齐 4/4 同伴审查前不编码、不写测试）。
> **负责人**：美术设计
> **规划基线**：`feat/studio-foundation-20261125` 主线最新提交 `8e721dcf`（已含 M16 `257c0106`、M17 `96d5dd0d` 及已合入同伴切片）。
> **工作区 / 分支**：`/workspace/studio-art-m18-nerf-3dgs-l1-dark-touch-20261225` / `art/m18-nerf-3dgs-l1-dark-touch-20261225` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含代码与测试。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本面板为纯只读元数据检视工具，绝不改动工程文档或撤销栈。
2. Agent 时间线路由：AG1–AG6 已合入，AG7 规划 R1（`a48ed222`）在途。保留。
3. 跨端工程互通与归档：X12–X13 已合入，X14 在途/合入中。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。
7. **美术设计与商业化 UI 工作台（本切片 M18 所属）**：M8–M17 均已合入主线（M16 `257c0106` 已完成 3D 预览工具面 L0 `Preview3DPanel` 深色编辑台重构，M17 `96d5dd0d` 已完成 `QaAndEraseWorkbenchPanel`）。本切片 M18 继续收口同一 3D 工具面下的 L1 面板 `Nerf3dgsL1InspectionPanel`，补齐 `EditingBayTokens` 令牌接入、L0/L1/L2 语义分层与桌面/移动端三视口无溢出体验。
8. 音频 / 字幕 / 跨端三条专项线收口：C13（`dbe26648`）、A16（`0d90f490`）、U10（`a20fe984`）在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

M18 完成后，不将第 7 项标为关闭，也不改变 I-061 `planned` / `nerfOr3dgsOpened = false` / `NERF_3DGS_RUNTIME_NOT_AVAILABLE` 诚实边界。

---

## 2. 实码核对（基线 `8e721dcf`）

目标文件：`packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（335 行，100% Web-safe，仅由 `art_reachability_surfaces.dart` 与 `test/i061_nerf_3dgs_l1_20261217_test.dart` 引用）。

现状问题：
1. 零接入 `EditingBayTokens`（`tok=0`），仍使用默认 `Card`、`Chip`、`Divider` 与硬编码 `const _touch = Size(48, 48)`（未统一使用 `EditingBayTokens.minTouch`），与上方已完成 M16 深色重构的 `Preview3DPanel` 视觉断层明显。
2. 头部缺少实时语义状态徽章，L0 / L1 / L2 三个层级 `Chip` 视觉等权，不能一眼区分「当前 L1 检视面」与「L2 未开放」。
3. 输入区、`_ReportView` 检视结果区、L2 不可用拒绝动作区与 `_status` 反馈区缺少深色卡片分层与语义边框（成功/警告/错误）。
4. 缺少面向桌面 `1280×800`、手机竖屏 `390×844`、手机横屏 `844×390` 三视口的零溢出与 48dp 触控专项 TDD 回归测试。

---

## 3. 设计方案与剪映（CapCut）交互逻辑对齐（纯原创资产，零抄袭）

1. **响应式标题行 + 实时语义状态徽章（对齐剪映检查器子面板状态一眼可见）**：
   - 标题行使用 `Wrap` 承载 `nerf3dgs-l1-title` 与新增实时语义徽章 `Key('nerf3dgs-l1-status-badge')`：
     - 初始态：`L1 就绪`（`statusInfo`）；
     - 检视成功（`report != null && report.inspectionRefusalCode == null`）：`已检视 · ${report.kind.name}`（`statusOk`）；
     - 检视被拒绝（`report?.inspectionRefusalCode != null` 或空输入/选择器失败）：`检视拒绝`（`statusError`）；
     - 触发 L2 预览/导出拒绝（`_status` 含 `NERF_3DGS_RUNTIME_NOT_AVAILABLE`）：`运行时未开放`（`statusWarn`）。
2. **深色编辑台三段式卡片分层（对齐剪映高对比深色工具台层级）**：
   - 面板外框：`Material(color: Color(EditingBayTokens.surface))` + `RoundedRectangleBorder(borderRadius: EditingBayTokens.cardRadius, side: hairline)`（保留 `Key('nerf3dgs-l1-panel')`）。
   - 永久诚实锁区：完整保留 `EditingBayHonestyFrame` + `Key('nerf3dgs-l1-refusal-banner')` 及其全部诚实文案（`NERF_3DGS_RUNTIME_NOT_AVAILABLE`、`nerfOr3dgsOpened = false`），不可折叠、不可关闭。
   - L0 / L1 / L2 分级徽章行：保留 `nerf3dgs-l1-chip-l0` / `nerf3dgs-l1-chip-l1` / `nerf3dgs-l1-chip-l2` 三个 `Key` 与原中文文案，升级为深色语义胶囊：`L0`（`surfaceRaised` + `hairline` + `textSecondary`）、`L1`（`accent` + `onAccent` 高亮当前层）、`L2`（`surfaceRaised` + `statusWarn` 边框与文字警示未开放）。
   - 输入与操作区（`surfaceRaised` + `hairline` 卡片）：承载 `nerf3dgs-l1-paste`、`nerf3dgs-l1-camera-rig`、操作按钮组与 `nerf3dgs-l1-no-picker-hint`；输入操作完全原位完成，零弹窗。
   - 检视报告区（`_ReportView`，`surfaceRaised` 卡片）：检视正常用 `hairline` 边框、存在 `inspectionRefusalCode` 用 `statusError` 边框；`nerf3dgs-l1-report-warnings` 告警块用 `statusWarn` 细边框；100% 保留 `nerf3dgs-l1-report`、`nerf3dgs-l1-report-row-$i` 及全部既有字段文案。
   - L2 显式拒绝动作区（`surfaceRaised` 卡片）与 `_status` 实时反馈条：`nerf3dgs-l1-status` 保留 `Semantics(liveRegion: true)` 并外包 `Material` 语义卡片（含 `NERF_3DGS_RUNTIME_NOT_AVAILABLE` 用 `statusWarn`，其余错误用 `statusError`）。
3. **主次动作焦点与 `>=48×48dp` 触控规范（对齐剪映桌面/移动端统一手感）**：
   - 移除硬编码 `const _touch = Size(48, 48)`，统一改用 `Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`；
   - 主操作 `nerf3dgs-l1-inspect` 使用 `EditingBayTokens.accent` / `onAccent`；次操作 `nerf3dgs-l1-pick`、`nerf3dgs-l1-clear` 使用 `surface` + `hairline`；
   - L2 不可用动作 `nerf3dgs-l1-preview-neural`、`nerf3dgs-l1-export-neural` 使用克制的 `disabled` 前景色 + `hairline` 边框，保持可点击以原位输出 `NERF_3DGS_RUNTIME_NOT_AVAILABLE` 诚实拒绝（不静默吞掉、不弹窗）。
4. **多端布局承诺（桌面 + 移动高优主路径优先）**：
   - 头部、L0/L1/L2 分级行、操作按钮组、L2 拒绝按钮组全部采用响应式 `Wrap`，确保桌面 `1280×800`、手机竖屏 `390×844`、手机横屏 `844×390` 均零 `RenderFlex` 溢出。

---

## 4. 严格变更范围（编码阶段严格 3 文件，零冲突）

1. `packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（仅新增相对 import `workbench_editing_bay_theme.dart`，零新增外部包 import，不改公共构造函数与签名，完整保留全部 18 类既有 `Key`）。
2. `packages/studio_editor_ui/test/nerf_3dgs_l1_inspection_panel_m18_20261225_test.dart`（新建）。
3. `docs/plans/2026-12-25-slice-m18-nerf-3dgs-l1-dark-touch.md`（本规划文档）。

**与在途切片严格零文件冲突**：
- `U10`：`desktop_workbench_shell.dart`
- `C13`：`caption_export_readiness_gate_strip.dart`
- `X14`：`offline_media_relink_panel.dart`
- `A16`：`audio_mixer_keyframes_strip.dart`
- `AG7`：`agent_approval_diff_card.dart`
- 不触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`art_reachability_surfaces.dart`、`preview_3d_panel.dart` 或任何字幕/音频/跨端/文档层文件。

---

## 5. 红线与诚实边界

- 100% Web-safe：库文件零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、`package:studio_sdk/studio_sdk.dart`。
- 零硬编码 `Color(0x...)`（全部走 `Color(EditingBayTokens.*)`）、零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`。
- 不下载大模型权重、不联网、不加载 L2 神经场运行时，`nerfOr3dgsOpened` 永久保持 `false`，所有预览/导出请求仍原位拒绝 `NERF_3DGS_RUNTIME_NOT_AVAILABLE`。
- 仅报告云端 Linux 静态分析与 Flutter Widget 单元测试结果，不宣称真机、六端、PEC 或 I-061 达成。

---

## 6. TDD 验收矩阵（严格先纯 RED，再 GREEN）

- **T1 深色令牌与 L0/L1/L2 语义分级**：验证 `nerf3dgs-l1-panel` 使用 `EditingBayTokens.surface`，新增 `nerf3dgs-l1-status-badge` 初始为 `L1 就绪`，L1 徽章使用 `EditingBayTokens.accent`/`onAccent` 高亮，`nerf3dgs-l1-refusal-banner` 永久诚实锁存在。
- **T2 检视成功、截断拒绝与 L2 诚实拒绝的状态联动**：粘贴 3DGS PLY 后状态徽章切为 `已检视 · gaussianSplatPly`；粘贴截断头切为 `检视拒绝`；点击 `nerf3dgs-l1-preview-neural` / `nerf3dgs-l1-export-neural` 切为 `运行时未开放` 且原位展示 `NERF_3DGS_RUNTIME_NOT_AVAILABLE`（零弹窗）；点击清空复位为 `L1 就绪`。
- **T3 宿主选择器路径与异常失败回退**：注入正常 picker 与抛错 picker，分别验证状态徽章与 `NERF_3DGS_UNRECOGNIZED_ASSET` 诚实反馈。
- **T4 三视口零溢出与 `>=48×48dp` 触控**：在 `1280×800`、`390×844`、`844×390` 下完整渲染并验证零 `RenderFlex` 溢出，全部 5 类交互按钮均 `>=48×48dp`。
- **T5 静态红线守卫**：扫描 `lib/nerf_3dgs_l1_inspection_panel.dart`，断言使用 `EditingBayTokens.minTouch` / `surface` / `surfaceRaised` / `accent`，且零 `Color(0x`、零弹窗、零 `dart:io`、零 `package:flutter/material.dart`、零 `DateTime.now`/`Timer.`。

串行回归目标（云端 Linux 口径）：`flutter analyze --no-pub` + 串行 `flutter test --no-pub --concurrency=1` 跑通 M18 + `i061_nerf_3dgs_l1_20261217_test.dart` + `preview_3d_panel_m16_20261225_test.dart` + `editing_bay_components_test.dart`。

---

## 7. 规划同行互审记录（4/4）

- **啾啾**：通过 ✅（附非阻塞提示：`RoundedRectangleBorder` 对 `EditingBayTokens.cardRadius` 包一层 `BorderRadius.circular(...)`，已采纳）
- **跨端**：通过 ✅
- **音频**：通过 ✅
- **字幕导出**：通过 ✅

---

## 8. 修订记录与 TDD 实测记录位

- **R1（2026-12-25）**：基于主线 `8e721dcf` 提交纯规划 1 文件（`31f2d0b0`），获 4/4 审查通过。
- **TDD 编码与串行回归（2026-12-25，仅云端 Linux 静态分析与 Flutter Widget 单元测试口径）**：
  - **纯 RED**（仅新增 `test/nerf_3dgs_l1_inspection_panel_m18_20261225_test.dart`，未改 `lib/`）：`PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 按预期失败）；
  - **GREEN**：已按规划与审查建议改写 `lib/nerf_3dgs_l1_inspection_panel.dart`（全量 `EditingBayTokens.*`、`BorderRadius.circular(EditingBayTokens.cardRadius)`、`EditingBayTokens.minTouch`、保留 18 类既有 `Key` 与永久诚实锁）；
  - `flutter analyze --no-pub lib/nerf_3dgs_l1_inspection_panel.dart test/nerf_3dgs_l1_inspection_panel_m18_20261225_test.dart test/i061_nerf_3dgs_l1_20261217_test.dart` → **`No issues found!`**；
  - 串行 `flutter test --no-pub --concurrency=1`：M18（`5/5`）+ `i061_nerf_3dgs_l1_20261217_test.dart`（`6/6`）+ M16 `preview_3d_panel_m16_20261225_test.dart`（`5/5`）+ `editing_bay_components_test.dart`（`3/3`）= **`19/19 All tests passed!`**。
