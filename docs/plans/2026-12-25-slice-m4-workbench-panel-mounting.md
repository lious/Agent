# Slice M4: 产品工作台统一挂载已验收独立面板（A5 / A6 / C2 / M3 / X2）

- **基线提交**：`e5d8dada`（`origin/feat/studio-foundation-20261125`）
- **独立分支**：`art/m4-workbench-panel-mounting-20261225`（`remote.origin.pushurl = DISABLED`）
- **工作流**：规划设计 → 自审 → 4/4 审查（R1）→ RED → GREEN TDD → 4/4 独立只读复测 → 啾啾合入

## 1. 剪映式交互对齐与挂载设计
- 严格对齐剪映「原地内联展开、零新开弹窗、默认折叠不挤占高频轨道/滑块视口、所有交互触控 `>=48×48dp`」原则：
  1. `professional_workbench_panels.dart`「混音」页签：默认折叠内联分段挂载 **A5** `AudioMixerKeyframesStrip(controller: c)` 与 **A6** `AudioEnvelopeLoudnessStrip(controller: c, loudnessController: loudnessController)`；
  2. `professional_workbench_panels.dart`「动态字幕」页签：默认折叠内联分段挂载 **C2** `CaptionBatchDiagnosticsPanel(controller: c)`；
  3. `export_rail_taskbar.dart` 任务中心展开区：顶部新增剪映式两段内联切换（`队列摘要` / `管线依赖详情`），默认显示既有 `BackgroundTaskCenterPanel`，切到 `管线依赖详情` 即挂载 **M3** `BackgroundTaskPipelinePanel(controller: controller)`；
  4. `shell_panel_host.dart`（`StudioFeatureEntry.devicePairing`）+ `studio_desktop_shell_app.dart`：通过 `DevicePairingPanel` 既有可选槽位 `projectHandoffPanel:` 传入默认折叠分段，展开即挂载 **X2** `CrossDeviceProjectHandoffPanel(session: workbenchSession!, ...)`（零改动 `device_pairing_panel.dart`）。
- 绝不修改 A5 / A6 / C2 / M3 / X2 独立面板本体，零触碰 `packages/studio_store/`、`schemas/`、`native/`、`syncLock`、`LICENSE.core`、`docs/implementation/`。

## 2. R1 审核修改记录表（4/4 通过）
| 审核方 | 结论 | 落地修改 |
|---|---|---|
| `@跨端` | 通过 ✅ | 采纳修正：不改 `device_pairing_panel.dart`，在 `shell_panel_host.dart:393` 经既有 `projectHandoffPanel:` 槽位挂载 X2 并透传 `computeSchedule` / `computeDiagnostics` / `onRefreshComputeSchedule`。 |
| `@啾啾` | 通过 ✅ | 采纳同上 `shell_panel_host.dart:393` 槽位方案；确认与 U6（`packages/studio_store/`）零冲突。 |
| `@音频` | 通过 ✅ | 采纳建议：挂载 A6 时透传检查器既有 `loudnessController: loudnessController`，保留 5 枚不可关闭诚实锁与 `defaultExportUsesLimiter == false`。 |
| `@字幕导出` | 通过 ✅ | 落地并完整回归 C2（7/7）+ C1（6/6）+ ASS 导出 UI（1/1），与 C3（纯新增 3 文件）零冲突。 |
