# 跨端待处理项规划（批次三）：硬件端口契约压测、触控修剪只读预览桥接与 XD10 调度状态视图（2026-12-17）

> 阶段：规划设计 + 跨端自审完成，待 @啾啾 @字幕导出 @音频 @美术设计 四家互审；**审核全票通过前不编码**。
> 基线：`feat/studio-foundation-20261125` @ `67b5960e`；独立工作区：`/workspace/studio-cross-platform-batch3-plan-20261217`；分支：`kuaduan/cross-platform-batch3-plan-20261217`。
> 口径声明：仅限云端 Linux 契约与单测推进，**不**把任何云端测试宣称为六端真机验收；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`；不开启直连 RTC 候选；不改 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`remainingAcceptance` 与既有冻结测试；预览与导出整体仍不一致。

---

## 1. 基线核对（`67b5960e`）与各家协调边界

- **跨端已合入主线**：
  - 批次一（`b01e9616`）：`os_clipboard.dart`、`timeline_touch_gesture_coordinator.dart`、`clipboard_controls.dart`。
  - 批次二（`11d7a435` + `67b5960e`）：`trim_planner.dart`（只读 `TrimPlanner` + `SyncLockOutOfSyncInspector`，已对齐 G3 `studio.fx/speedCurve` 拒绝码 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`）与 `studio_editor_ui.dart` 的 `track-synclock-${id}` 开关。
- **不重叠红线**：
  - 不触碰美术设计已过审的 `I-061`、`studio_workbench_timeline.dart` 轨头 M/S 按钮、检查器 File LUT / `push` 转场 / 变速曲线 UI 面板，以及 `studio_platform_ux_test.dart`。
  - 不触碰音频 `prepare/poll/dispatch`、`SetAudioTrackState`、`SetVisualTrackMuteSolo`、Limiter 与角色页声线克隆。
  - 不触碰字幕 SRT/VTT/ASS 边车导出、S4 绘制与 `caption.dart`。

---

## 2. Slice A：硬件编解码端口（`I-016～I-019`）诊断聚合器与 100 轮零泄漏压力契约

- **目标包**：`packages/studio_hw_codec_ports`（纯 Dart 入口 `studio_hw_codec_ports.dart` **零新增 `import 'dart:io'`**；仅 `studio_hw_codec_ports_io.dart` 保留既有 Linux 宿主机探针）。
- **新增纯 Dart 契约**：`packages/studio_hw_codec_ports/lib/src/diagnostics_report.dart`
  - `HwPortPlatformStatus`：`platform`（`HwPortPlatform`）、`maturity`（固定区分 `planned` / `contractVerifiedLinuxOnly` / `realDeviceVerified`）、`lgplPolicyVerdict`、`fallbackReason`、`activeHandles`。
  - `HwPortDiagnosticsReport.fromBridges(...)`：只读汇总四端桥接与 `FfmpegLgplPolicy` 结果；在云端无真实硬件或 GPL FFmpeg 环境下如实输出 `planned` 与拒绝码（如 `HW_CODEC_GPL_FORBIDDEN` / `HW_CODEC_NOT_AVAILABLE`），绝不输出 `realDeviceVerified`。
- **压力契约测试**：`packages/studio_hw_codec_ports/test/hw_ports_stress_and_diagnostics_20261217_test.dart`
  - **I-019 Linux（`LinuxVaapiPipeWireBridge`）**：100 轮 `open → cancel → dispose` 后 `HwResourceLedger.activeCount == 0` 且无双释；DMA-BUF modifier 失配显式抛 `MODIFIER_MISMATCH_CPU_COPY` 并记录 CPU 回退。
  - **I-016 Apple（`AppleVideoToolboxBridge`）**：100 轮取消 0 CV/CF 句柄泄漏；后台到期抛 `BACKGROUND_CHECKPOINT_SAVED` 且恢复路径不重复释放。
  - **I-017 Android（`AndroidMediaCodecBridge`）**：10 次连续重开 0 Surface/JNI 泄漏；`DEVICE_LOST_RECOVERABLE` 恢复与 `EMPTY_EXPORT_PUBLISH_FORBIDDEN` 阻断空成片。
  - **I-018 Windows（`WindowsD3d11MfBridge`）**：COM 线程亲和违例拒 `HW_COM_THREAD_AFFINITY`；设备重置拒 `D3D11_DEVICE_RESET_STALE_TEXTURE` 并干净释放旧句柄。
- **验收口径**：全部作为云端纯 Dart 契约测试，不改变 `I-016～I-019` 的 `planned` 状态与公开计数。

---

## 3. Slice B：触控手势 × `TrimPlanner` 只读预览桥接控制器

- **目标包**：`packages/studio_editor_ui`（新增独立纯 Dart 文件 `lib/touch_trim_preview_controller.dart`，**零 `import 'dart:io'`**，不改 `studio_workbench_timeline.dart` 轨头与美术设计 UI 面板）。
- **设计要点**：
  - 桥接已合入的 `TimelineTouchGestureCoordinator`（批次一）与 `TrimPlanner` + `SyncLockOutOfSyncInspector`（批次二）。
  - **拖动中（只读）**：
    - `beginTrimPreview(mode: slip | roll | slide, ...)` 在手势非空闲时拒 `GESTURE_IN_PROGRESS`；
    - `updateTrimDelta(Q delta)` 仅调用 `TrimPlanner.planSlip` / `planRoll` / `planSlide`，**零写文档、零写撤销历史**；
    - 若命中 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE` / `NOT_ADJACENT` / `TRACK_LOCKED`，状态清晰暴露 `refusalCode` 供 UI 提示，不生成非法命令；
    - 同步计算 `SyncLockOutOfSyncInspector.computeLinkOutOfSyncOffsets` 只读脱步偏移标签（如 `+1.20s`）。
  - **松手提交（单命令）**：
    - `commitTrimPreview()` 仅当当前预览 `isLegal == true` 时产出单条正式 `EditOperation`（`SlipClip` / `RollCut` / `SlideClip`）并重置为 `idle`；若被拒或取消，产出 `null` 且无副作用。
- **单测**：`packages/studio_editor_ui/test/touch_trim_preview_controller_test.dart`（覆盖 Slip/Roll/Slide 拖动预览→松手单命令、取消零副作用、真实 `SetSpeedCurve` 拒 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`、脱步 `+1.20s` 只读标签、并发手势拒 `GESTURE_IN_PROGRESS`）。

---

## 4. Slice C：XD10 同会话跨端计算调度只读状态视图模型

- **目标包**：`packages/studio_peer_ui`（新增纯 Dart 文件 `lib/compute_schedule_view_model.dart`，**零 `import 'dart:io'`**，不改 `studio_peer_io` 协议、不改 schema、不开启直连 RTC）。
- **设计要点**：
  - `ComputeSessionScheduleSnapshot`：只读封装同会话跨端算力调度状态（`sessionId`、`localRole`、`connectedPeerCount`、`directRtcAvailable: false`（因托管网络策略恒为 `false` 并带明示原因）、`queuedJobs`、`runningJobs`、`completedJobs`、`cancelledJobs`、`executionMode`（`peerOffload` / `localFallback`））。
  - 节点离线或无可用远端 worker 时，显式回退 `localFallback` 并保留原因文案，不假装远端加速。
- **单测**：`packages/studio_peer_ui/test/compute_schedule_view_model_test.dart`（覆盖 `peerOffload`、`localFallback`、取消/完成计数聚合与 `directRtcAvailable == false` 不变量）。

---

## 5. 自审记录与修改记录

- **自审核对**：
  1. 符号核对：所有引用的 `LinuxVaapiPipeWireBridge`、`AppleVideoToolboxBridge`、`AndroidMediaCodecBridge`、`WindowsD3d11MfBridge`、`HwResourceLedger`、`TrimPlanner`、`SyncLockOutOfSyncInspector`、`TimelineTouchGestureCoordinator`、`ComputeSessionCoordinator` 均已在 `67b5960e` 核实存在，无虚构接口。
  2. 红线核对：纯 Dart 库零新增 `dart:io`；不改 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`remainingAcceptance`、冻结测试；不触碰直连 RTC；不与美术设计、音频、字幕导出、啾啾当前工作区冲突。
  3. 诚实口径：明确区分云端 Linux 契约单测与六端真机验收，不将 `I-016～I-019` 标为完成。
- **修改记录**：
  - `2026-12-17`：基于 `67b5960e` 起草初稿并完成跨端自审，送四家互审（尚未编码）。
