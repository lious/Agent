# P1-2 UI Batch 29 纯文档规划：预览画布直接操纵手柄（选框 / 拖动 / 缩放 / 旋转，复用可逆 `SetClipTransform`）（2026-12-19 Asia/Shanghai）

> **状态**：R2 编码实现完成（已获四方规划审阅 4/4，在独立工作区完成严格先红后绿 TDD 编码与验证，待四方复测与审核）。
> **基线**：`8f251558`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-art-ui-batch29-p1-preview-handles-plan-20261219`，分支 `art/ui-batch29-p1-preview-handles-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **来源**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §7 P1 第 4 项（预览画布直接操纵：选框、拖动、缩放、旋转手柄，对齐剪映 / Premiere 交互语汇）。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试验证口径；手柄交互直接驱动既有文档级可逆 `doc.SetClipTransform`（通过 `ProfessionalWorkbenchController.applyInspectorClipTransform`，支持撤销/重做与工程拒绝 Fail-Closed），不修改 `ProgramCompositorMonitor` 像素合成与音频播放管线，**不宣称**六端真机手势/触控板验收或实时 GPU 交互渲染完成。

---

## 1. 现状与缺口（基于 `8f251558` 实码核实）

1. **`packages/studio_editor_ui/lib/desktop_workbench_shell.dart:810–825`**：
   - 中央节目预览区当前仅渲染 `Phase6MonitorOverlayBar` + `ProgramCompositorMonitor`，画面变换（位移 / 缩放 / 旋转）只能到右侧检查器「基础」页签拖动滑块，无法像剪映 / Premiere 那样在预览画布上直接拖移、拖拽四角缩放或拖顶部手柄旋转。
2. **`packages/studio_editor_ui/lib/professional_nle_adapter.dart:1549–1578`**：
   - 已落地可逆 `applyInspectorClipTransform(clipId, translateX, translateY, scaleX, scaleY, rotationDeg)`，底层派发 `doc.SetClipTransform` 并纳入撤销/重做栈，拒绝时返回 `InspectorEditOutcome.refused(code, msg)` 且工程零改动。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 新增纯 Flutter/Dart 独立叠加层 `PreviewTransformHandleOverlay`（`packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`），在 `desktop_workbench_shell.dart:813` 以 `Stack` 包裹 `ProgramCompositorMonitor`，并加一个 `>= 48×48dp` 开关 `Key('monitor-transform-handles-toggle')`（默认关闭 `false`，点击开启）；拖动中仅做本地叠加选框即时反馈，抬手（`onPanEnd`）一次性派发可逆 `applyInspectorClipTransform`（避免拖拽中刷爆撤销栈）。 | 零改动 `ProgramCompositorMonitor` 像素合成与音频管线；默认关闭对既有测试零回归；单次手势对应单条可逆撤销记录；全走 `EditingBayTokens` + `>= 48×48dp` + 零弹窗；与 XD10 Batch 27 及 PEC G31 零文件冲突。 | **采用** |
| 方案 B | 直接在 `ProgramCompositorMonitor` 内部嵌入拖拽手势状态与 `SetClipTransform` 调用。 | 污染像素/音频合成器组件，耦合过重，且容易破坏既有合成器测试。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 新增 `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`
- **组件签名**：
  ```dart
  class PreviewTransformHandleOverlay extends StatefulWidget {
    const PreviewTransformHandleOverlay({
      super.key,
      required this.controller,
      required this.child,
      this.enabled = false,
    });
  }
  ```
- **真实数据源读取**：从 `controller.nleDocument` 读取当前选中片段（`controller.session.selected.firstOrNull?.id`）的 `transform2d` 效果参数（无则取单位变换 `translateX=0, translateY=0, scaleX=1, scaleY=1, rotationDeg=0`）。未选中片段或 `enabled == false` 时仅渲染 `child`，零叠加干扰。
- **高对比视觉语汇（`EditingBayTokens` + `material_ui`）**：
  - 选框：`Key('preview-transform-selection-box')`，`EditingBayTokens.accent` 1.5px 边框 + 中心十字准星；
  - 拖移区：`Key('preview-transform-drag-body')`，拖移换算归一化 `translateX / translateY`（夹持 `[-2.0, 2.0]`）；
  - 4 个角缩放手柄：`Key('preview-transform-scale-tl')` / `tr` / `bl` / `br`，视觉圆角小方点 12dp、外包透明触控热区 `>= 48×48dp`，等比缩放 `scaleX == scaleY`（夹持 `[0.1, 4.0]`）；
  - 顶部旋转手柄：`Key('preview-transform-rotate-handle')`，顶部连接细线 + 圆形旋转图标（触控热区 `>= 48×48dp`），按选框中心角度增量计算 `rotationDeg`（归一化 `[-180, 180]`）；
  - 顶部轻量内联 HUD 读数条：`Key('preview-transform-hud')`，实时显示 `X / Y / 缩放% / 旋转°` 与一键复位按钮 `Key('preview-transform-reset-btn')`（`>= 48×48dp`，派发单位 `SetClipTransform`）；
  - **单次手势单条撤销 & Fail-Closed**：仅在 `onPanEnd` 调用一次 `controller.applyInspectorClipTransform(...)`；若返回 `!outcome.applied`（被文档规则拒绝），内联展示拒绝原因并回滚本地预览态，工程零改动。

### 3.2 修改 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（仅 ~20 行）
- 在中央预览区状态新增 `bool _showTransformHandles = false;`；
- 在 `Phase6MonitorOverlayBar` 旁内联挂载开关按钮 `Key('monitor-transform-handles-toggle')`（`>= 48×48dp`，文案 `'画布变换手柄'`，开启时以 `EditingBayTokens.accent` 高亮）；
- 用 `PreviewTransformHandleOverlay(controller: session.professional, enabled: _showTransformHandles, child: ProgramCompositorMonitor(...))` 包裹监控器，不改 `ProgramCompositorMonitor` 任何构造参数或像素/音频逻辑。

### 3.3 明确零触碰清单
- `packages/studio_editor_ui/lib/program_compositor_monitor.dart`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、28 个既有 `*_strip.dart`、`cross_device_dispatch_diagnostics_dock.dart`、`shell_panel_host.dart`、`device_pairing_panel.dart`、`art_reachability_surfaces.dart`；
- `packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_prefab_assets/`、`packages/studio_peer_*`、`native/`；
- 字幕导出域（`CaptionStore` / 外挂零烧录）、音频域（`SetAudioTrackState` / `syncLock` / 声线克隆门禁）、跨端域（与 XD10 Batch 27 零文件冲突）、PEC G31（零文件冲突）；
- `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance` 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

新增测试文件：`packages/studio_editor_ui/test/preview_transform_handle_overlay_20261219_test.dart`
- **T1（默认关闭零干扰 & 开关显示选框与手柄）**：`enabled: false` 不渲染选框与手柄；`enabled: true` 且选中视频片段时渲染选框、4 个缩放手柄、顶部旋转手柄、HUD 读数条与复位按钮，且全部交互热区 `>= 48×48dp`。
- **T2（拖移平移 + 四角缩放 + 顶部旋转派发可逆 `SetClipTransform`）**：依次在 `preview-transform-drag-body`、`preview-transform-scale-br`、`preview-transform-rotate-handle` 执行拖拽手势，断言文档 `transform2d` 的 `translateX/Y`、`scaleX/Y`、`rotationDeg` 发生真实变更，且单次 `undo()` 可精确回退。
- **T3（一键复位 & 拒绝态 Fail-Closed）**：点击 `preview-transform-reset-btn` 复位至单位变换 `(0, 0, 1, 1, 0)`；当未选中片段时叠加层安全隐藏不抛异常。
- **T4（主壳开关集成与回归）**：在 `StudioDesktopShellApp` 中点击 `monitor-transform-handles-toggle` 显示画布选框；回归 `main_shell_p0c_editing_entrypoints_20261219_test.dart` 与 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` 全绿。
- **T5（静态门禁）**：新增文件与改动行 `Color(0x`/`dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`/`showDialog`/`AlertDialog`/`\bDialog\b` **0 命中**；`dart analyze` 零新增问题。

---

## 5. 自审清单

- [x] 已对照 `8f251558` 核实 `desktop_workbench_shell.dart:810–825`、`program_compositor_monitor.dart:690–727` 与 `professional_nle_adapter.dart:1549–1578` 真实代码与接口，零虚构符号。
- [x] 严格复用既有可逆 `applyInspectorClipTransform`（`doc.SetClipTransform`），单手势单条撤销、拒绝 Fail-Closed，零触碰像素合成与音频管线。
- [x] 全走 `EditingBayTokens` + `package:material_ui/material_ui.dart` + `>= 48×48dp` + 零弹窗，默认关闭对既有测试零回归。
- [x] 与并行任务（跨端 XD10 Batch 27、啾啾 PEC G31）、字幕导出、音频、barrel、28 个既有 strip、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `8f251558` 起草 P1-2 UI Batch 29 纯文档规划，为预览画布新增可开关的 `PreviewTransformHandleOverlay`（选框/拖移/四角缩放/顶部旋转/复位，复用可逆 `SetClipTransform`），送四方审阅。

- **R2（2026-12-19 编码实证）**：在独立工作区 `/workspace/studio-art-ui-batch29-p1-preview-handles-code-20261219`（分支 `art/ui-batch29-p1-preview-handles-code-20261219`，基线 `8f251558`）完成严格先红后绿 TDD（RED 编译失败 → GREEN 4/4 + 主壳/角色/Token/装配回归 18/18 = **22/22 全绿**），T5 静态门禁 0 命中，`dart analyze` `No issues found!`。仅限云端 Linux 本机 Widget 测试口径。
