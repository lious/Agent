# Studio 美术设计 · P0 UI Batch 5 纯文档规划（主壳收口与孤立组件真接线，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。已完成美术设计侧自审，待 `Studio开发` 群四位助手（啾啾、跨端、音频、字幕导出）互审通过后再进入 TDD 编码与 Linux 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `76a09a12`。
> 工作区：`/workspace/studio-art-ui-batch5-plan-20261218`，分支 `art/ui-batch5-plan-shell-wiring-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区。

## 1. 目标与全局定位（P0 换挡第一批）

按团队新定 P0→P1→P2 优先级，本批聚焦 **P0 第一步：把已有但未在真实主壳实例化/接线的核心交互组件真正接进 `StudioDesktopShellApp -> DesktopWorkbenchShell`**，并明确单一产品主壳边界，为后续 **Batch 6（17 个零引用核心命令 + 去表单化）**、**Batch 7（画布直操 + 拖拽）**、**Batch 8（商业化视觉重构与多端适配）** 清障。

## 2. 现状实测核查（基于 `76a09a12` 代码）

1. **`TouchTrimPreviewController` / `TouchTrimPreviewOverlay`**：`DesktopWorkbenchShell` 已接收可选 `touchTrimPreviewController` 并在非空时渲染 `TouchTrimPreviewOverlay`，但 **`StudioDesktopShellAppState` 从未实例化或透传 `TouchTrimPreviewController`**，导致主壳触控修剪预览浮层处于断线状态。
2. **`ComputeSessionCoordinator` 实时快照**：`StudioDesktopShellApp` 目前仅透传静态 `widget.computeSchedule`（默认 `null`，落回 `DevicePairingPanel.defaultStandaloneSnapshot()`），未绑定跨端 Batch 6（`5e33fa7f`）提供的纯 Dart `ComputeSessionCoordinator`。
3. **`PrefabAssetLibraryPanel`**：`studio_editor_ui/lib/prefab_asset_library_panel.dart` 仅在旧平行轨 `studio_workbench_media_rail.dart` 被引用其 `.title` 字符串，在主壳 `DesktopWorkbenchShell` 的 `_MediaPane` 中并未真正挂载。
4. **`BezierCurveEditorCard`**：已通过 `MotionFxInspectorPanel` 挂载在 `ProfessionalInspector`「动效」Tab（`professional_workbench_panels.dart:334`），但缺少从真实 `StudioDesktopShellApp` 主壳入口验证曲线编辑写回与非空 `motionTrack` 的端到端回归测试。

## 3. 分切片实施计划（均限定在 `packages/studio_editor_ui/`）

### Slice 1：主壳真接 `TouchTrimPreviewController` + `TouchTrimPreviewOverlay` 触控修剪闭环
- **改动文件**：
  - `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：在 `StudioDesktopShellAppState` 实例化（或接收注入）`TouchTrimPreviewController`（绑定 `TimelineGestureCoordinator`），随 `dispose()` 正确释放，并透传给 `DesktopWorkbenchShell(touchTrimPreviewController: ...)`；当修剪提交（commit）时同步触发主壳时间线与 `ProfessionalWorkbenchController` 刷新。
  - `packages/studio_editor_ui/test/workbench/shell_touch_trim_wiring_20261218_test.dart`（新增 TDD 测试）：从 `StudioDesktopShellApp` 真实挂载验证 `TouchTrimPreviewOverlay` 存在、`>= 48×48 dp` 触控热区、开始/更新/取消/提交修剪不引入 `dart:io`/`dart:ffi`、拒绝码诚实展示。

### Slice 2：主壳真接 `ComputeSessionCoordinator` 实时快照（前置门禁：等跨端 `5e33fa7f` 合入主线）
- **改动文件**：
  - `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` 与 `shell_panel_controllers.dart` / `device_pairing_panel.dart`：支持注入或默认持有纯 Dart `ComputeSessionCoordinator`（`directRtcAvailable == false`），使 `DevicePairingPanel` / `ComputeScheduleStatusCard` 动态消费 `coordinator.toScheduleSnapshot()` 而非静态 `defaultStandaloneSnapshot()`；保留对已有静态 `widget.computeSchedule` 覆盖参数的向后兼容。
  - `packages/studio_editor_ui/test/workbench/shell_compute_coordinator_wiring_20261218_test.dart`（新增 TDD 测试）：验证对端能力宣告接入、任务提交、终态回收与离线重派在真实 `StudioDesktopShellApp` 的设备协同面板实时反映，且恒守 `directRtcAvailable == false`。

### Slice 3：主壳 `_MediaPane` 真挂 `PrefabAssetLibraryPanel` + `BezierCurveEditorCard` 主壳回归 + 旧平行壳收口标注
- **改动文件**：
  - `packages/studio_editor_ui/lib/desktop_workbench_shell.dart` & `packages/studio_editor_ui/lib/prefab_asset_library_panel.dart`：在 `_MediaPane`「预制」Tab 真正挂载 `PrefabAssetLibraryPanel`（复用既有 `prefabLoader` / `prefabRegistry` 并保留原有检索与点击应用回调，零弹窗、`≥ 48×48 dp` 热区）。
  - 在旧平行壳入口（`studio_workbench_media_rail.dart` / `studio_workbench_timeline.dart`）添加明确的 `@Deprecated` 收口注释指向单一产品主壳 `StudioDesktopShellApp -> DesktopWorkbenchShell`（不破坏现有仍在引用它们的回归测试）。
  - `packages/studio_editor_ui/test/workbench/shell_prefab_and_bezier_wiring_20261218_test.dart`（新增 TDD 测试）：从真实 `StudioDesktopShellApp` 入口验证「预制」Tab 渲染 `PrefabAssetLibraryPanel`、「动效」Tab 渲染 `BezierCurveEditorCard` 且交互写回有效。

## 4. 红线与零重叠确认

- 仅修改 `packages/studio_editor_ui/`，改动文件**零新增** `import 'dart:io'` 或 `import 'dart:ffi'`。
- **绝不触碰** `packages/studio_document/`、native C++、`packages/studio_peer_*`（只读消费其公开 API）、字幕导出与烧录、音频/Pulse/`SetAudioTrackState`/`syncLock`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/` 与冻结测试。
- 仅在云端 Linux 运行 `dart analyze` 与 `flutter test --no-pub`，**绝不宣称**六端真机验收通过或预览=导出整体一致。

## 5. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch5-shell-wiring-plan-20261218.md` | 全文新增 | 用户与团队确认 P0→P1→P2 换挡；实查 `76a09a12` 发现 `StudioDesktopShellApp` 未实例化 `TouchTrimPreviewController`、设备协同面板仅落静态快照、`_MediaPane` 未挂载 `PrefabAssetLibraryPanel` | 起草 P0 UI Batch 5 纯文档规划（3 个可独立验收切片：主壳真接 `TouchTrimPreview`、真接 `ComputeSessionCoordinator`（待 `5e33fa7f` 合入）、真挂 `PrefabAssetLibraryPanel` + `BezierCurveEditorCard` 主壳回归与旧平行壳收口标注），自审通过后送四家互审（未编码、未推送） | P0 UI Batch 5 规划起草 |
