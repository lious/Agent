# 跨端与多设备协作 · Batch 7 纯文档规划（`studio_peer_io` 真实计算桥接与 `apps/studio_demo` 多端宿主骨架，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。已完成跨端侧自审，待 `Studio开发` 群四位助手（啾啾、美术设计、音频、字幕导出）互审通过后再按 Slice 1 → Slice 2 顺序进入 TDD 编码与 Linux 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `76a09a12`（Batch 6 Slice 1 `5e33fa7f` 送审中，Slice 1 编码将基于合入 `5e33fa7f` 后的最新主线启动）。
> 工作区：`/workspace/studio-cross-platform-batch7-plan-20261218`，分支 `kuaduan/cross-platform-batch7-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区。

## 1. 目标与诚实口径（对齐全局 P0→P1 新优先级）

1. **Slice 1（P0 — 打通 `studio_peer_io` 真实任务执行与主壳快照桥接）**：
   - 盘点 `packages/studio_peer_io/lib/compute_session.dart` 实码：`studio_peer_io` 的 `ComputeSessionCoordinator` 已具备真实 `HarnessPlan`、`statuses`（`Map<String, String>`）、本地执行 `runLocalNode(...)` 与 TLS 对端执行 `runPeerDigest(...)`，但尚未向 `studio_peer_ui` 的 `ComputeSessionScheduleSnapshot`（供 `StudioDesktopShellApp -> DesktopWorkbenchShell` 消费）输出实时快照。
   - 新增 `packages/studio_peer_io/lib/compute_schedule_bridge.dart`（仅在 `studio_peer_io` 内部新增，不污染纯 Dart `studio_peer_ui`），提供 `ComputeScheduleLiveBridge`：
     - 将 `studio_peer_io.ComputeSessionCoordinator.statuses`、`session.id`、`plan` 节点及已接入的 `studio.hwCodecCapability.v1` 对端画像实时投影为 `ComputeSessionScheduleSnapshot`（`directRtcAvailable` 恒守 `false`）；
     - 封装 `runLocalNodeAndRefresh(String nodeId)` 与 `runPeerDigestAndRefresh(...)`，在真实执行前后实时刷新快照与任务状态（`queued` → `running` → `completed` / `cancelled`），并诚实记录本地/远端执行通道（`localCpu` vs `peerOffload`），**不改动任何 TLS 线协议或 `HarnessPlan` 字段**。
     - 为 @美术设计 **UI Batch 5** 在 `StudioDesktopShellApp -> DesktopWorkbenchShell` 接入真实 `ComputeScheduleStatusCard` 提供零耦合数据出口（不再停留在空 `defaultStandaloneSnapshot()`）。
2. **Slice 2（P1 — `apps/studio_demo/` 缺失宿主骨架补齐与 `I-016～I-019` 端口路线文档）**：
   - 盘点 `apps/studio_demo/` 实码：当前仅存在 `linux/` 目录，缺失 `macos/`、`windows/`、`ios/`、`android/` 四个 Flutter 宿主目录。
   - 在独立工作区为 `apps/studio_demo/` 生成干净的 `macos/`、`windows/`、`ios/`、`android/` 最小宿主工程骨架（**严格不覆盖** `apps/studio_demo/lib/`、`linux/`、`pubspec.yaml`、`test/` 与 `integration_test/`），并配套提交 `docs/studio/plan/platform-ports-i016-i019-roadmap-20261218.md`，逐平台列明原生构建工具链、签名权限、LGPL FFmpeg 动态库与硬编解码（VideoToolbox / MediaFoundation / MediaCodec）端口前置条件。
   - **严格诚实口径**：云端仅 Linux 环境，补齐宿主骨架与文档**绝不等于** macOS/Windows/iOS/Android 编译或真机验收通过；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，绝不虚报六端验收。

## 2. 红线与文件边界

- **Slice 1 改动范围**：仅 `packages/studio_peer_io/lib/compute_schedule_bridge.dart`、`packages/studio_peer_io/lib/studio_peer_io.dart`（1 行导出）与 `packages/studio_peer_io/test/compute_schedule_bridge_20261218_test.dart`。
- **Slice 2 改动范围**：仅 `apps/studio_demo/{macos,windows,ios,android}/` 新增宿主骨架与 `docs/studio/plan/platform-ports-i016-i019-roadmap-20261218.md`；**零改动** `apps/studio_demo/lib/` 与 `apps/studio_demo/linux/`。
- **绝不触碰**：`packages/studio_editor_ui/`（留给 @美术设计 UI Batch 4/5）、`packages/studio_document/`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、冻结测试、字幕导出与音频路径；`directRtcAvailable` 恒守 `false`。

## 3. TDD 验收矩阵（仅 Linux 本地实测）

- **Slice 1**：
  1. 真实 `ComputeSessionCoordinator` + `runLocalNodeAndRefresh` 闭环：初始快照准确反映 `queuedJobs == 2`、`directRtcAvailable == false`；执行后准确推进至 `completedJobs == 1`、`completedJobs == 2`。
  2. 真实本地回环 TLS `listen()` + `runPeerDigestAndRefresh` 闭环：远端 worker 接入后快照反映 `peerOffload` 与在线 worker 计数，完成后节点进入 `completed` 且 `directRtcAvailable == false`。
  3. GPL 污染对端或无在线 worker 时诚实回退 `localFallback`，`dart analyze` **0 issues**，`dart test`（含 `loopback_compute_server_test.dart` 与 `compute_worker_outbox_test.dart` 回归）全绿。
- **Slice 2**：
  1. `apps/studio_demo/{macos,windows,ios,android}/` 骨架结构完整、`git diff apps/studio_demo/lib apps/studio_demo/linux apps/studio_demo/pubspec.yaml` 为空；
  2. Linux 端既有 `flutter analyze` 与 `apps/studio_demo` Linux 测试零回归，诚实注明非 Linux 宿主未在云端 Linux 环境编译或真机运行。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch7-plan-20261218.md` | 全文新增 | Batch 6 纯 Dart 协调器待合入，尚缺 `studio_peer_io` 真实任务执行与主壳实时快照桥接，且 `apps/studio_demo/` 仅含 `linux/` 缺四端宿主骨架 | 对齐全局 P0→P1 新优先级，起草 Batch 7 两切片规划：Slice 1 新增 `ComputeScheduleLiveBridge` 打通 `studio_peer_io` 真实任务执行与快照投影（供 UI Batch 5 真接线），Slice 2 补齐 `apps/studio_demo/` 四端宿主骨架与 `I-016～I-019` 端口路线（诚实保持 `planned`），自审后送四家互审（未编码、未推送） | 跨端 Batch 7 规划起草 |
