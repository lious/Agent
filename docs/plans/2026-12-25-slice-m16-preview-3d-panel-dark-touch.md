# Slice M16 Plan R1: Preview3DPanel 深色分层、响应式视口、相机 Redo 接入与 >=48×48dp 触控热区

> **日期**：2026-12-25（Asia/Shanghai, UTC+8）  
> **负责线**：美术设计（商业化暗色剪辑台 UI 工作台与全端触控交互收口）  
> **工作区 / 分支 / 基线**：`/workspace/studio-art-m16-preview-3d-panel-20261225` · `art/m16-preview-3d-panel-dark-touch-20261225` · 基线 `f53d96d5`（`origin push=DISABLED`）  
> **阶段门禁**：纯规划 R1；须 4/4 同伴审查通过（含 `@啾啾`）后方可按严格 RED → GREEN TDD 编码。

---

## 1. 背景与目标

`packages/studio_editor_ui/lib/preview_3d_panel.dart` 是工作台 glTF / 3D 软件线框预览面板（已采用 `EditingBayTheme.wrap`，100% Web-safe），当前在桌面/移动端商业化暗色剪辑台体验上存在 4 项可独立收口的缺口：

1. **全量按钮触控热区不足**：面板内现有 11 个操作按钮（3 枚夹具加载/校验按钮 + 8 枚相机轨道/重置/撤销按钮）均为裸 `OutlinedButton`，未约束 `EditingBayTokens.minTouch`（`>=48×48dp`），且缺少 `runSpacing`，移动端折行拥挤。
2. **既有控制器能力未接到 UI**：`EditorPreview3DController` 已实现 `canRedo` 与 `redoCamera()`（第 26、83–86 行），但面板仅渲染了 `Undo camera` 未接入 `Redo camera`（按李帅 2026-12-11 指示：已在别处实现的能力应直接接到产品壳页面）。
3. **深色分层、主操作引导与状态可读性不足**：折叠态/展开态头部缺少实时状态摘要徽章；`preview-3d-stats` 与 `preview-3d-error` 为裸 `ListTile`，缺少 `EditingBayTokens` 语义边框卡片分层；未加载模型时主动作 `Load unit cube` 未以 `EditingBayTokens.accent`/`onAccent` 高亮引导。
4. **3D 视口在窄屏/横屏下缺少响应式边框约束**：`preview-3d-viewport` 当前写死 `SizedBox(width: 320, height: 240)`，缺少暗色语义视口框与窄屏自适应约束。

**核心目标**：在 **零新增 import、100% Web-safe、100% 保留全部既有 16 个 `Key` 与全部永久诚实锁**的前提下，将 `Preview3DPanel` 升级至商业化暗色剪辑台分层与全端 `>=48×48dp` 触控标准，并直接补接已实现的 `Redo camera` 按钮。

---

## 2. 本切片方案（严格 3 文件，零新增 import，100% Web-safe）

### 文件清单（编码阶段严格 3 文件）
1. **Modify** `packages/studio_editor_ui/lib/preview_3d_panel.dart`
2. **Create** `packages/studio_editor_ui/test/preview_3d_panel_m16_20261225_test.dart`
3. **Modify** `docs/plans/2026-12-25-slice-m16-preview-3d-panel-dark-touch.md`（§8 补录审查与 TDD 实跑记录）

### 具体设计
1. **头部实时状态摘要徽章（`Key('preview-3d-status-badge')`）**：
   - 在 `ExpansionTile.title` 内使用响应式 `Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center)` 呈现原标题 `glTF / 3D preview` 与状态徽章 `Key('preview-3d-status-badge')`：
     - 未加载时：`Idle · Wireframe`（`EditingBayTokens.surfaceRaised` + `hairline` 边框 + `textSecondary`）；
     - 准入成功时：`Admitted · <N> tris`（`statusOk` 语义边框与高亮文案）；
     - 校验拒绝时：`Refused`（`statusError` 语义边框与告警文案）。
2. **暗色语义视口框与响应式约束（保留 `Key('preview-3d-viewport')`）**：
   - 外层包裹 `Material`（`EditingBayTokens.surface` + `cardRadius` + 语义边框：准入 `statusOk` / 拒绝 `statusError` / 待命 `hairline`），内部使用 `ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320))` + `AspectRatio(aspectRatio: 4 / 3)` 包裹 `SizedBox(key: const Key('preview-3d-viewport'), child: CustomPaint(...))`，在桌面保持 `320×240`、在窄屏自适应缩放且零溢出。
3. **语义分层结果卡片（`Material` 包裹 `ListTile`）**：
   - `Key('preview-3d-stats')` 使用 `Material`（`EditingBayTokens.surface` + `statusOk` 边框）包裹原 `ListTile`，完整保留 `Nodes X, vertices Y, triangles Z` 与 `networkRequestCount`/警告文案；
   - `Key('preview-3d-error')` 使用 `Material`（`EditingBayTokens.surface` + `statusError` 边框）包裹原 `ListTile`，完整保留 `load.refusalCode ?? 'GLTF_NOT_ADMITTED'`。
4. **分组操作区 + `>=48×48dp` 触控热区 + 动态主操作高亮 + 补接 `Redo camera`**：
   - 所有 12 枚按钮统一约束 `minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 且外层使用 `Wrap(spacing: 8, runSpacing: 8)`：
     - **夹具与校验区（`EditingBayTokens.surfaceRaised` 卡片）**：`preview-3d-load-cube`、`preview-3d-load-extension`、`preview-3d-load-external`；当尚未准入模型（`load == null || !load.admitted`）时，`preview-3d-load-cube` 使用 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景作为主操作引导，准入后回归次要按钮样式。
     - **相机轨道与历史区（`EditingBayTokens.surfaceRaised` 卡片）**：原 8 枚相机按钮（`preview-3d-yaw-left`、`preview-3d-yaw-right`、`preview-3d-pitch-up`、`preview-3d-pitch-down`、`preview-3d-zoom-in`、`preview-3d-zoom-out`、`preview-3d-reset`、`preview-3d-undo`）+ 新增接入 `Key('preview-3d-redo')`（`Redo camera`，`onPressed: controller.canRedo ? controller.redoCamera : null`）。
5. **永久诚实锁 100% 保留**：
   - 保留 `EditingBayHonestyFrame` + `Key('i061-honesty-badge')` 全部原样文案，不可关闭、不可弱化；
   - 不改动 `EditorPreview3DController` 与 `Preview3DAdapter` 的任何诚实锁语义（`i061Claimed=false`、`v026Claimed=false`、`gpuPbrRendererQualified=false`、`externalFetchPerformed=false`、`networkRequestCount=0`）。

---

## 3. 剪映（CapCut）交互对齐要点

- **高对比深色剪辑台层次**：视口画布（`canvas`）、语义卡片（`surface`）、操作分组面板（`surfaceRaised`）与 1px 分隔线（`hairline`）形成清晰三层暗色层级，所有正文与按钮文案满足 WCAG AA 对比度。
- **主动作聚光 + 零弹窗原位反馈**：待命态以 `accent`/`onAccent` 引导点击 `Load unit cube`，加载统计、扩展拒绝、外链拒绝、相机撤销/重做全部原位即时反馈，严禁 `showDialog`/`AlertDialog`/`showModalBottomSheet`。
- **桌面/移动端全触控一致**：12 枚交互按钮全部 `>=48×48dp` 并用 `Wrap` 自动折行，在 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出。

---

## 4. 两组总清单（并行保留，不互相顶替）

- **第一组（2026-12-18 五项）**：1. Undo/Redo、2. Agent 时间线路由、3. 跨端工程互通与归档、4. 后台任务中心、5. 全量测试。
- **第二组（其余总规划）**：6. 时间线预览与导出一致 PEC、7. **美术设计与商业化 UI 工作台（本切片推进项）**、8. 音频/字幕/跨端三条专项线收口、9. 六端全量可视化交互测试。

---

## 5. 红线与零冲突边界

- **严格零冲突**：仅触及上述 3 个文件；不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`CaptionStore`、任何音频/字幕/跨端/Agent 文件，与最新主线 `f53d96d5` 及在途 **X12**（`streaming_archive_panel.dart`）、**AG5**（`agent_approval_diff_card.dart`）严格**零文件冲突**。
- **Web-safe 与纯 UI 边界**：零新增 import；零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`/`syncLock`。
- **诚实口径**：仅报告云端 Linux Flutter 静态检查与 Widget 测试口径，不宣称 I-061/V-026 达标、不宣称 GPU PBR 渲染或六端真机验收通过。

---

## 6. TDD 验收测试矩阵（`preview_3d_panel_m16_20261225_test.dart`）

先在未改实现代码时运行新测试确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现至 GREEN：

- **T1（状态摘要徽章 + 动态主操作高亮 + 语义卡片与诚实锁保留）**：初始态验证 `preview-3d-status-badge` 显示 `Idle` 且 `preview-3d-load-cube` 使用 `EditingBayTokens.accent`/`onAccent` 高亮、`i061-honesty-badge` 完整可见；加载 unit cube 后状态徽章更新为 `Admitted` 且出现 `preview-3d-stats`；触发 required extension / external URI 拒绝后状态徽章更新为 `Refused` 且 `networkRequestCount == 0`。
- **T2（补接 `Redo camera` 按钮与相机历史闭环）**：加载 unit cube 后执行 `Yaw +`，验证 `preview-3d-undo` 可用、`preview-3d-redo` 禁用；点击 `preview-3d-undo` 后 `preview-3d-redo` 启用；点击 `preview-3d-redo` 恢复相机帧且无异常。
- **T3（全量 12 枚按钮 `>=48×48dp` 触控热区）**：断言 3 枚夹具按钮 + 9 枚相机/历史按钮渲染尺寸全部满足 `width >= 48 && height >= 48`。
- **T4（三视口零溢出：`1280×800` / `390×844` / `844×390`）**：展开态在三视口下零 `RenderFlex` 溢出，且 `preview-3d-viewport` 与全部按钮正常渲染、零弹窗。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释行扫描 `preview_3d_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`/`syncLock`。

**回归套件（串行 `--concurrency=1`）**：
- `test/preview_3d_panel_m16_20261225_test.dart`
- `test/preview_3d_panel_test.dart`
- `test/workbench/editing_bay/editing_bay_components_test.dart`

---

## 7. 自审记录（提交 R1 前）

- 已核对 `preview_3d_panel.dart` 与 `preview_3d_panel_test.dart` 全文：全部 16 个既有 `Key` 与文案断言 100% 保持兼容；`EditorPreview3DController.canRedo` / `redoCamera()` 已在源码中实现，本次直接补接 UI 按钮。
- 已核对 `EditingBayTokens` 实码常量（`canvas`、`surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`、`statusInfo`、`minTouch`、`cardRadius`），零虚构 token；卡片统一使用 `Material` 包裹 `ListTile` 避免 ink 断言问题。
- 已核对与最新主线 `f53d96d5` 及在途 X12 / AG5 严格零文件冲突，两组总清单完整保留。

---

## 8. 审查与 TDD 执行记录

- **R1 规划审查（`f8032fbf`）**：4/4 通过（`@啾啾`、`@音频`、`@字幕导出`、`@跨端`）；采纳 `@啾啾` 提示，视口采用 `maxWidth: 320` + `4:3` 比例约束并保持 `preview_3d_panel_test.dart` 全绿。
- **RED 阶段**：未改动 `lib/preview_3d_panel.dart` 前先跑 `test/preview_3d_panel_m16_20261225_test.dart`，确认纯 RED（`PURE_RED_EXIT_CODE=1`，`+2 -3`）。
- **GREEN 阶段（仅云端 Linux Flutter 静态检查与 Widget 单元测试口径）**：
  - `flutter analyze --no-pub lib/preview_3d_panel.dart test/preview_3d_panel_m16_20261225_test.dart` → **`No issues found!`**；
  - 串行回归（`--concurrency=1`）：M16（`5/5`）+ `preview_3d_panel_test.dart`（`4/4`）+ `workbench/editing_bay/editing_bay_components_test.dart`（`3/3`）= **`12/12 All tests passed!`**。
