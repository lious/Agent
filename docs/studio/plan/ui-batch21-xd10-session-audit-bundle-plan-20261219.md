# P0 UI Batch 21 纯文档规划：XD10 同会话跨端计算审计证据包与防篡改验签内联条（`CrossDeviceSessionAuditBundleStrip`）

- **日期**：2026-12-19（UTC+8）
- **责任助手**：美术设计
- **基线提交**：`33707d60`（`feat/studio-foundation-20261125`）
- **状态**：纯文档规划（待四方审核通过后方可基于最新主线另开独立编码分支实现）
- **目标能力**：将主线已落地的 XD10 Batch 21 同会话审计证据包组装与无状态验签引擎（`packages/studio_peer_ui/lib/compute_session_audit_bundle_builder.dart`）接入纯 Flutter 产品壳层内联工作台视图，在主编辑台内提供 **全证据链汇总、单工作负载明细展开、一键无状态验签（含 `bundleSha256` 摘要与不匹配原因）以及 JSON 证据包 Fail-Closed 校验导入**，零弹窗、零业务引擎重复实现。

---

## 一、现状与真实接入对象（严禁虚构接口）

主线 `33707d60` 已在 `packages/studio_peer_ui/lib/compute_session_audit_bundle_builder.dart` 提供纯 Dart Web-safe 审计包引擎：

1. **组装入口**：`ComputeSessionAuditBundleBuilder.build({required sessionId, multiWorkloadSchedule, required finalizationReceipts, drainPlans, checkpoints, resumePlans})` → `ComputeSessionAuditBundle`（`schemaId = 'studio.computeSessionAuditBundle.v1'`）；
2. **验签入口**：`ComputeSessionAuditBundleBuilder.verify(ComputeSessionAuditBundle bundle)` → `ComputeSessionAuditVerificationResult(valid, expectedBundleSha256, mismatchReasons)`；
3. **Fail-Closed 反序列化**：`ComputeSessionAuditBundle.fromJson(Map<String, Object?> json)`（校验 schema、三项诚实锁、SHA-256 格式、聚合计数、规范排序及封签 `bundleSha256`，任一异常抛 `FormatException`）；
4. **核心聚合状态与字段**：
   - `ComputeSessionAuditStatus`：`allReadyToCommit` / `inProgressOrRetryable` / `blockedRequiresIntervention`；
   - `ComputeSessionAuditWorkloadSummary`：`workloadId`、`kind`、`status`、`canCommitOutput`、`totalChunkCount`、`completedChunkCount`、`remoteCompletedChunkCount`、`localFallbackCompletedChunkCount`、`manifestSha256`；
   - 跨批次证据哈希链：`scheduleSha256`、`drainPlanSha256List`、`checkpointSha256List`、`resumePlanSha256List`、`bundleSha256`；
   - 聚合指标：`totalWorkloadCount`、`readyWorkloadCount`、`blockedWorkloadCount`、`totalRemoteCompletedChunks`、`totalLocalFallbackCompletedChunks`、`totalDrainedPeerCount`、`totalResumedChunkCount`；
   - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。

目前上述能力尚未接入 `packages/studio_editor_ui/` 壳层视图。

---

## 二、方案对比与选型

| 维度 | 方案 A（推荐）：独立纯 UI 内联审计条组件 `CrossDeviceSessionAuditBundleStrip` | 方案 B：直接并入 `CrossDeviceWorkloadCheckpointResumeStrip`（Batch 20） |
|---|---|---|
| 改动范围 | 仅新增 1 个独立子库文件 + 1 个 Widget 测试文件，不动 `studio_editor_ui.dart` barrel，不动 Batch 18/19/20 既有文件 | 改动已冻结验收的 Batch 20 文件，增大回归与合并冲突面 |
| 职责边界 | 会话级审计证据包汇总 + 验签 + JSON Fail-Closed 校验，职责单一清晰 | 混合单工作负载断点恢复与全会话审计验签，面板过长 |
| 触控与响应式 | 复用高对比暗色剪辑台视觉 token 与 `Wrap` 自适应头栏，全交互控件 `>= 48×48dp` | 同左 |

**采用方案 A**。

---

## 三、UI 信息架构、视觉层级与交互规范

### 3.1 新增文件清单（编码阶段严格限定）
- `packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`（独立子库，仅导入 `dart:convert`、`package:material_ui/material_ui.dart`、`package:studio_peer_ui/compute_session_audit_bundle_builder.dart` 及所需的 `studio_peer_ui` 纯 Dart 子库；严禁 `dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`package:flutter/material.dart`、`showDialog`/`AlertDialog`/`\bDialog\b`）
- `packages/studio_editor_ui/test/cross_device_session_audit_bundle_strip_20261219_test.dart`
- **严禁改动**：`packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、任何字幕/音频/跨端代码与冻结测试。

### 3.2 双构造入口与 Fail-Closed 策略
1. **默认构造 `CrossDeviceSessionAuditBundleStrip(...)`**：
   - 接收 `sessionId`、`finalizationReceipts`（以及可选 `multiWorkloadSchedule`、`drainPlans`、`checkpoints`、`resumePlans`）与可选回调 `onAuditVerified(ComputeSessionAuditVerificationResult)`、`onSelectWorkload(String workloadId)`；
   - 内部直接调用 `ComputeSessionAuditBundleBuilder.build(...)` 与 `ComputeSessionAuditBundleBuilder.verify(...)`，捕获 `ArgumentError` / `FormatException` 后 Fail-Closed 渲染内联阻断态卡片（key: `xd10_audit_bundle_error_card`），不崩溃、不隐藏错误、不编造摘要。
2. **JSON 校验导入构造 `CrossDeviceSessionAuditBundleStrip.fromBundleJson({required String rawBundleJson, ...})`**：
   - 内部执行 `jsonDecode` + 类型检查 + `ComputeSessionAuditBundle.fromJson(...)` + `ComputeSessionAuditBundleBuilder.verify(...)`；
   - 任何非法 JSON、错误 schema、伪造三项诚实锁、计数失配或 `bundleSha256` 篡改均 Fail-Closed 展示 `xd10_audit_bundle_error_card` 并明确列出原因。

### 3.3 剪辑台暗色视觉与控件层级（零弹窗、全内联）
- **色调 Token**：底板 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`、主文 `#F3F4F6`、次文 `#9CA3AF`、就绪绿 `#22C55E`、进行/可重试琥珀 `#F59E0B`、阻断红 `#EF4444`、信息天蓝 `#38BDF8`；
- **顶部状态与封签栏（`Wrap` 防窄屏溢出）**：
  - `sessionId` 标识、`auditStatus` 状态徽章（`allReadyToCommit` 绿 / `inProgressOrRetryable` 琥珀 / `blockedRequiresIntervention` 红）、验签状态徽章（`验签通过` / `验签失败`）及截断展示 `bundleSha256`（前 12 位 + 完整哈希内联展开开关）；
- **核心 KPI 概览带**：
  - 工作负载计数（就绪 / 总数 / 阻断）、分片完成来源（远端完成 vs 本地回退）、已排空节点数（`totalDrainedPeerCount`）、已恢复分片数（`totalResumedChunkCount`）；
- **跨批次哈希证据链内联折叠区**（`>= 48×48dp` 触控条）：
  - 内联展开/收起 `scheduleSha256`、`drainPlanSha256List`、`checkpointSha256List`、`resumePlanSha256List` 与完整 `bundleSha256`；
- **状态筛选芯片与工作负载明细列表**（所有筛选芯片与行操作 `>= 48×48dp`）：
  - 按 `全部` / `可提交` / `进行中` / `已阻断` 过滤 `workloadSummaries`；
  - 每行展示 `workloadId`、`kind`、`status`、`completed/total`（含远端/本地回退拆分）、`canCommitOutput` 标识与 `manifestSha256` 截断摘要，点击触发 `onSelectWorkload`；
- **底栏不可关闭诚实声明徽章（3 项强制常驻）**：
  1. `直接 RTC 不可用（托管网络策略）`（`directRtcAvailable == false`）
  2. `仅限云端 Linux 本机验证`（`verifiedOnLinuxOnly == true`）
  3. `未完成六端真机验收`（`sixPlatformHardwareVerified == false`）

---

## 四、TDD 先红后绿测试矩阵（T1–T3）

- **T1（正常组装 + 验签通过 + 状态筛选与哈希证据链内联展开 + 48dp 触控 + 三项诚实徽章）**：
  - 构造含多工作负载（1 个 `readyToCommit` + 1 个 `blockedRequiresIntervention`）、`drainPlans`、`checkpoints`、`resumePlans` 的真实 XD10 产物；
  - 断言 `auditStatus == blockedRequiresIntervention` 徽章、`验签通过` 徽章、KPI 计数精确、点击状态筛选芯片过滤明细、点击哈希证据链展开按钮显示完整 `bundleSha256`、所有交互控件尺寸 `>= 48×48dp`、三项诚实锁徽章完整可见、`onSelectWorkload` 回调触发。
- **T2（`fromBundleJson` 合法证据包往返渲染 + 篡改 `bundleSha256` / 伪造诚实锁 Fail-Closed）**：
  - 合法 `jsonEncode(bundle.toJson())` 正常渲染并验签通过；
  - 篡改 `bundleSha256` 或将 `directRtcAvailable` 改为 `true` 或输入非法 JSON 时，Fail-Closed 渲染 `xd10_audit_bundle_error_card` 且仍保留三项诚实声明，不崩溃。
- **T3（跨 `sessionId` 混入 / 空 `finalizationReceipts` Fail-Closed + 窄屏 360px 零溢出）**：
  - 空 `finalizationReceipts` 或跨 `sessionId` 的 `drainPlan` 触发 `ArgumentError` 后 Fail-Closed 渲染 `xd10_audit_bundle_error_card`；
  - 360×800 窄屏渲染零 `RenderFlex overflow` 异常。

---

## 五、红线与诚实口径

- 严禁触碰已关闭项（字幕烧录、直接 RTC 开关/绕过、官方 Limiter 门禁、`syncLock`、I-007 变速嵌套、平台端口、声线克隆、付费 API、大模型权重）；
- 严禁宣称六端真机或实网验收；所有测试仅代表云端 Linux 本机 Flutter/Dart Widget 测试通过；
- 本次规划仅提交 1 个文档文件，零产品代码、零测试代码、未推送。

---

## 六、修改记录（R1 规划 → R2 落地实证）

- **R1（2026-12-19，`31848d3a`）**：完成纯文档规划并获四方全票通过（啾啾、字幕导出、跨端、音频 4/4 ✅）。
- **R2（2026-12-19，基于最新主线 `9ba0c638` 独立分支落地）**：
  - 新增 `packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`（纯 Flutter/Dart，`package:material_ui/material_ui.dart`，双构造入口默认组装验签 + `.fromBundleJson` Fail-Closed 校验导入，内联跨批次哈希证据链展开、状态筛选芯片、全交互控件 `>= 48×48dp`、360px 窄屏 `Wrap` 零溢出、三项不可关闭诚实锁常驻）；
  - 新增 `packages/studio_editor_ui/test/cross_device_session_audit_bundle_strip_20261219_test.dart`（先红后绿 TDD T1–T3）；
  - 静态边界扫描（`dart:io|dart:ffi|package:studio_sdk|package:flutter/material.dart|showDialog|AlertDialog|\bDialog\b`）：**0 命中**；
  - `dart analyze` 新增 2 个 `.dart` 文件：**`No issues found!`**；
  - 云端 Linux 本机 `flutter test --no-pub test/cross_device_*.dart` 全量回归全部通过（仅限云端 Linux 本机 Flutter/Dart Widget 测试验证，不宣称六端真机或实网验收）。
