# P0 UI Batch 22 纯文档规划：XD10 同会话审计交接信封与单调安全对比内联条（`CrossDeviceAuditHandoffComparatorStrip`）

- **日期**：2026-12-19（UTC+8）
- **责任助手**：美术设计
- **基线提交**：`e702aa61`（`feat/studio-foundation-20261125`）
- **状态**：纯文档规划（待四方审核通过后方可基于最新主线另开独立编码分支实现）
- **目标能力**：将主线已落地的 XD10 Batch 22 同会话审计信封与单调交接对比引擎（`packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart`）接入纯 Flutter 产品壳层内联工作台视图，在主编辑台内提供 **基线 vs 候选审计包/信封双入口 Fail-Closed 验签对比、单调安全裁决（`isMonotonicSafe`）、进展/回退/清单漂移/增删工作负载分类筛选与三项不可关闭诚实锁**，零弹窗、零业务引擎重复实现。

---

## 一、现状与真实接入对象（严禁虚构接口）

主线 `e702aa61` 已在 `packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart` 提供纯 Dart Web-safe 对比引擎：

1. **信封编解码**：
   - `ComputeSessionAuditHandoffComparator.encodeEnvelope(ComputeSessionAuditBundle bundle)` → `ComputeSessionAuditEnvelope`（`schemaId = 'studio.computeSessionAuditEnvelope.v1'`、`envelopeJson`、`envelopeByteLength`、`envelopeSha256`）；
   - `ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(String envelopeJson, {String? expectedEnvelopeSha256, String? expectedBundleSha256})` → Fail-Closed 校验，异常抛 `FormatException`。
2. **单调交接对比**：
   - `ComputeSessionAuditHandoffComparator.compare({required ComputeSessionAuditBundle baseline, required ComputeSessionAuditBundle candidate})` → `ComputeSessionAuditHandoffComparison`（`schemaId = 'studio.computeSessionAuditHandoffComparison.v1'`）；
   - 核心字段：`sessionId`、`baselineBundleSha256`、`candidateBundleSha256`、`identical`、`baselineStatus`、`candidateStatus`、`addedWorkloadIds`、`removedWorkloadIds`、`progressedWorkloadIds`、`regressedWorkloadIds`、`manifestDigestDriftWorkloadIds`、`deltaReadyWorkloadCount`、`deltaBlockedWorkloadCount`、`deltaRemoteCompletedChunks`、`deltaLocalFallbackCompletedChunks`、`isMonotonicSafe`、`comparisonSha256`；
   - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。

目前上述能力尚未接入 `packages/studio_editor_ui/` 壳层视图。

---

## 二、方案对比与选型

| 维度 | 方案 A（推荐）：独立纯 UI 内联对比条 `CrossDeviceAuditHandoffComparatorStrip` | 方案 B：直接扩展 Batch 21 `CrossDeviceSessionAuditBundleStrip` |
|---|---|---|
| 改动范围 | 仅新增 1 个独立子库 + 1 个 Widget 测试，不动 `studio_editor_ui.dart` barrel 与既有 Batch 15–21 | 改动已合入的 Batch 21，增加回归与冲突风险 |
| 职责边界 | 单会话双版本交接对比与单调安全门禁展示，与 Batch 21 单包总览清晰解耦 | 单包总览与双包对比混叠，窄屏过长 |

**采用方案 A**。

---

## 三、UI 信息架构、视觉层级与交互规范

### 3.1 新增文件清单（编码阶段严格限定）
- `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart`（独立子库，仅用 `package:material_ui/material_ui.dart` 与 `studio_peer_ui` 纯 Dart 子库；严禁 `dart:io`、`dart:ffi`、`package:studio_sdk`、`package:flutter/material.dart`、`showDialog`/`AlertDialog`/`\bDialog\b`）
- `packages/studio_editor_ui/test/cross_device_audit_handoff_comparator_strip_20261219_test.dart`
- **严禁改动**：`studio_editor_ui.dart` barrel、`studio_peer_ui`/`studio_peer_io`/`studio_document`/`studio_sdk`/`native/`、schema v9、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与任何冻结测试。

### 3.2 双构造入口与 Fail-Closed 策略
1. **默认构造 `CrossDeviceAuditHandoffComparatorStrip({required baseline, required candidate, onComparisonReady, onSelectWorkload})`**:
   - 直接调用 `ComputeSessionAuditHandoffComparator.compare(baseline: baseline, candidate: candidate)`；
   - 捕获 `ArgumentError` / `FormatException` 后 Fail-Closed 渲染内联阻断卡片（key: `xd10_handoff_comparator_error_card`）。
2. **双信封 JSON 入口 `CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair({required baselineEnvelopeJson, required candidateEnvelopeJson, expectedBaselineEnvelopeSha256, expectedCandidateEnvelopeSha256, onComparisonReady, onSelectWorkload})`**:
   - 先分别执行 `ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(...)`，再执行 `compare(...)`；
   - 任一信封 JSON 损坏、schema 不符、诚实锁伪造、摘要失配或跨 `sessionId` 混用均 Fail-Closed 渲染 `xd10_handoff_comparator_error_card`。

### 3.3 暗色剪辑台视觉与内联交互（零弹窗）
- **视觉 Token**：延续高对比深色剪辑台（`#12151C` 底板、`#1B202B` 卡片、`#2B3344` 描边、`#F3F4F6` 主文、`#9CA3AF` 次文、`#22C55E` 绿、`#F59E0B` 琥珀、`#EF4444` 红、`#38BDF8` 天蓝）；
- **顶部裁决栏（`Wrap` 防 360px 窄屏溢出）**：`sessionId`、`isMonotonicSafe` 徽章（`单调安全` 绿 / `存在回退或漂移` 红）、`identical` 标识（`完全一致` / `有变更`）、基线→候选 `auditStatus` 跃迁标签；
- **增量 KPI 带**：`Δ就绪负载`、`Δ阻断负载`、`Δ远端分片`、`Δ本地回退分片`（显式正负号）；
- **哈希摘要内联展开条（`>= 48×48dp`）**：展开/收起完整 `comparisonSha256`、`baselineBundleSha256`、`candidateBundleSha256`；
- **五类变更筛选芯片（`>= 48×48dp`）**：`全部变更` / `推进`（`progressedWorkloadIds`） / `回退`（`regressedWorkloadIds`） / `清单漂移`（`manifestDigestDriftWorkloadIds`） / `增删`（`addedWorkloadIds` + `removedWorkloadIds`），点击工作负载项触发 `onSelectWorkload`；
- **三项不可关闭诚实锁徽章常驻**：`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`。

---

## 四、TDD 先红后绿测试矩阵（T1–T3）

- **T1（单调安全推进对比 + 哈希内联展开 + 分类筛选 + `>= 48×48dp` 触控 + 回调 + 三项诚实徽章）**；
- **T2（`fromEnvelopeJsonPair` 合法双信封对比含回退/漂移识别 + 篡改 `envelopeSha256` 或伪造诚实锁 Fail-Closed 渲染 `xd10_handoff_comparator_error_card`）**；
- **T3（跨 `sessionId` 双包 Fail-Closed 阻断 + 360×800 窄屏零 `RenderFlex overflow` 异常）**。

---

## 五、红线与诚实口径

- 严禁触碰已关闭项（字幕烧录、直接 RTC 开关/绕过、官方 Limiter 门禁、`syncLock`、I-007 变速嵌套、平台端口、声线克隆、付费 API、大模型权重）；
- 严禁宣称六端真机或实网验收；本次规划仅提交 1 个文档文件，零产品代码、零测试代码、未推送。

---

## 六、修改记录

- **R1（2026-12-19）**：基于主线 `e702aa61` 完成纯文档规划与接口核对，送四方审核。
- **R2（2026-12-19，基于最新主线 `a0bcb7cb` 独立分支落地）**：
  - 新增 `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart`（纯 Flutter/Dart，`package:material_ui/material_ui.dart`，直接导入 `compute_session_audit_handoff_comparator.dart`，`.fromEnvelopeJsonPair` 传递 `decoded.bundle` 给 `compare`，双入口同时捕获 `ArgumentError` 与 `FormatException` 并 Fail-Closed 渲染 `xd10_handoff_comparator_error_card`）；
  - 新增 `packages/studio_editor_ui/test/cross_device_audit_handoff_comparator_strip_20261219_test.dart`（先红后绿 TDD T1–T3）；
  - 静态边界扫描 **0 命中**，`dart analyze` 2 文件 **`No issues found!`**，`flutter test --no-pub test/cross_device_*.dart` **18/18 全部通过**（仅限云端 Linux 本机 Flutter/Dart Widget 验证，直接 RTC 仍不可用，不宣称六端真机验收）。
