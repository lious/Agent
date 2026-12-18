# Caption Batch 19 纯文档规划：外挂字幕交付发布门禁与签收单（`CaptionSidecarDeliveryReleaseGate`）

- **日期**：2026-12-19（Asia/Shanghai，UTC+8）
- **责任助手**：字幕导出（I-010）
- **基线提交**：`9ba0c638`（`feat/studio-foundation-20261125`）
- **阶段与状态**：Stage 1 纯文档规划（零产品代码、零测试代码、未推送、未合入；须待四方互审 4/4 通过后，另开独立编码工作区按先红后绿 TDD 落地）
- **诚实口径**：
  - 本批仅面向**纯外挂字幕交付包 / 交付信封**（SRT / VTT / ASS）的只读发布门禁判定与规范化签收单生成；
  - 严禁把任何字幕或标记烧录进 MP4 或预览帧（`burnedIntoMp4 == false`、`burnedIntoPreview == false`）；
  - 不宣称任意 ASS 无损往返（`arbitraryAssLosslessRoundtripClaimed == false`）；
  - 仅限云端 Linux 本地纯 Dart 验证（`verifiedOnLinuxOnly == true`），不宣称六端真机验收或 UI 已接线。

---

## 1. 背景与目标

主线 `9ba0c638` 已具备完整的外挂字幕交付流水线：
- **Batch 16**（`packages/studio_document/lib/caption_sidecar_delivery_package.dart`）：生成并校验多格式外挂交付包 `CaptionSidecarDeliveryPackage`（含 `files`、`excludedFormats`、`manifestSha256`、`packageSha256` 与 `verifyCaptionSidecarDeliveryPackage`）；
- **Batch 17**（`packages/studio_document/lib/caption_sidecar_delivery_envelope.dart`）：规范化 UTF-8 JSON 封签信封 `CaptionSidecarDeliveryEnvelope`（`encodeCaptionSidecarDeliveryEnvelope` / `decodeAndVerifyCaptionSidecarDeliveryEnvelope`）；
- **Batch 18**（`packages/studio_document/lib/caption_sidecar_delivery_diff.dart`）：跨版本只读对比器 `CaptionSidecarDeliveryDiffReport`（`compareCaptionSidecarDeliveryPackages` / `compareCaptionSidecarDeliveryEnvelopes`，输出 `isRegressionFree`、`newlyBlockedFormats`、`unblockedFormats`、各格式 `addedWarningCodes`/`removedWarningCodes`、`diffSha256`）。

**当前缺口**：上游调用方（导出发布流、工作台质检或自动化回归）已能拿到交付包、交付信封与跨版本差异报告，但尚无统一、可审计、Fail-Closed 的**外挂字幕发布门禁判定器与规范化签收单**来回答「当前候选交付包在给定发布策略（必需格式、是否允许阻断、是否容忍相对基线的回归或新增特定告警、总告警上限）下能否放行，以及具体违规项与可复算 SHA-256 摘要是什么」。

---

## 2. 方案对比与选型

| 维度 | 方案 A（推荐）：新增独立纯 Dart 模块 `caption_sidecar_delivery_release_gate.dart` | 方案 B：直接并入 `caption_sidecar_delivery_diff.dart`（Batch 18） | 方案 C：并入 `caption_export_readiness_gate.dart` |
| --- | --- | --- | --- |
| 改动范围 | 仅新增 1 个纯 Dart 模块 + `studio_document.dart` 1 行导出 + 1 个测试文件，不改 Batch 16/17/18 既有代码 | 修改已合并的 Batch 18 文件，放大回归与冲突面 | `caption_export_readiness_gate.dart` 面向编辑态单次导出就绪度，与已封签交付包/信封的跨版本发布签收职责不同 |
| 职责边界 | 单一职责：先 Fail-Closed 验签交付包/信封，再按显式策略计算发布裁决与可复算签收单 | 耦合差异计算与策略裁决，后续策略扩展不易维护 | 语义混淆，难以支持可选基线回归门禁 |
| Web-safe | 纯 Dart（`dart:convert` + `crypto` + `json_canonicalizer`），零 `dart:io`/`dart:ffi`/`package:flutter/` | 同左 | 同左 |

**结论：采用方案 A。**

---

## 3. 核心契约与数据结构（全部纯 Dart、只读、不可变、Fail-Closed）

### 3.1 策略与裁决模型
- `enum CaptionSidecarDeliveryGateDecision { approved, approvedWithWarnings, blocked }`
- `enum CaptionSidecarDeliveryGateViolationSeverity { warning, blocking }`
- `class CaptionSidecarDeliveryGatePolicy`（只读不可变）：
  - `requiredFormats`（`List<CaptionFormat>`，按规范顺序 `srt -> vtt -> ass` 去重校验；若存在重复或不在 `CaptionFormat.values` 范围则 fail-closed 抛 `ArgumentError`）；
  - `requireAtLeastOneDeliverableFile`（`bool`，默认 `true`）；
  - `disallowBlockedRequiredFormats`（`bool`，默认 `true`）；
  - `requireBaselineRegressionFree`（`bool`，默认 `true`：当提供基线时，若 `diff.isRegressionFree == false` 触发阻断）；
  - `failOnNewlyBlockedFormats`（`bool`，默认 `true`）；
  - `disallowedWarningCodes`（`List<String>`，不允许出现空白码或重复码；候选包中命中任意禁止告警码即触发阻断）；
  - `maxTotalWarnings`（`int?`，默认 `null` 表示不限；非空且 `< 0` 时抛 `ArgumentError`；候选包总告警数超过上限即触发阻断）。
- `class CaptionSidecarDeliveryGateViolation`（只读不可变）：
  - `code`（封闭常量集合，如 `EMPTY_DELIVERY_PACKAGE`、`MISSING_REQUIRED_FORMAT`、`REQUIRED_FORMAT_BLOCKED`、`NEWLY_BLOCKED_FORMAT`、`BASELINE_REGRESSION_DETECTED`、`DISALLOWED_WARNING_CODE`、`TOTAL_WARNING_LIMIT_EXCEEDED`）；
  - `severity`（`blocking` / `warning`）；
  - `format`（`CaptionFormat?`）；
  - `detail`（`String`）。
  - 排序确定性：所有违规项按 `severity(blocking 优先) -> code -> format 规范顺序 -> detail` 稳定排序，确保相同输入得到完全一致的 `gateJson` 与 `gateSha256`。

### 3.2 签收报告 `CaptionSidecarDeliveryGateReport`
- `static const String schemaId = 'studio.captionSidecarDeliveryGate.v1';`
- 字段：
  - `candidatePackageSha256`、`candidateManifestSha256`
  - `baselinePackageSha256`（`String?`）、`diffSha256`（`String?`）
  - `decision`（`CaptionSidecarDeliveryGateDecision`）
  - `canRelease`（`bool`，恒等于 `decision != CaptionSidecarDeliveryGateDecision.blocked`）
  - `deliverableFormats`（`List<CaptionFormat>`）、`excludedFormats`（`List<CaptionFormat>`）
  - `totalWarningCount`（`int`）
  - `violations`（`List<CaptionSidecarDeliveryGateViolation>`）
  - `gateJson`（规范化 UTF-8 JSON，经 `json_canonicalizer` 生成）
  - `gateSha256`（`sha256(utf8.encode(gateJson))`，64 位小写 hex）
- **4 项不可关闭诚实锁（固定 getter，不接受外部覆盖）**：
  - `bool get burnedIntoMp4 => false;`
  - `bool get burnedIntoPreview => false;`
  - `bool get arbitraryAssLosslessRoundtripClaimed => false;`
  - `bool get verifiedOnLinuxOnly => true;`

### 3.3 对外入口函数
1. `CaptionSidecarDeliveryGateReport evaluateCaptionSidecarDeliveryReleaseGate({required CaptionSidecarDeliveryPackage candidate, CaptionSidecarDeliveryPackage? baseline, CaptionSidecarDeliveryGatePolicy policy = const CaptionSidecarDeliveryGatePolicy()})`
   - 先调用 `verifyCaptionSidecarDeliveryPackage(candidate)`（及有基线时的 `verifyCaptionSidecarDeliveryPackage(baseline)`），任一校验失败立即 fail-closed 抛 `ArgumentError`；
   - 若提供 `baseline`，复用 Batch 18 `compareCaptionSidecarDeliveryPackages(baseline: baseline, candidate: candidate)` 生成差异并纳入回归门禁；
   - 判定规则：
     - 存在任意 `blocking` 违规 → `decision = blocked`，`canRelease = false`；
     - 无 `blocking` 违规且 `totalWarningCount > 0` → `decision = approvedWithWarnings`，`canRelease = true`；
     - 无 `blocking` 违规且 `totalWarningCount == 0` → `decision = approved`，`canRelease = true`。
2. `CaptionSidecarDeliveryGateReport evaluateCaptionSidecarDeliveryEnvelopeReleaseGate({required String candidateEnvelopeJson, String? baselineEnvelopeJson, CaptionSidecarDeliveryGatePolicy policy = const CaptionSidecarDeliveryGatePolicy()})`
   - 先调用 Batch 17 `decodeAndVerifyCaptionSidecarDeliveryEnvelope` 解析并验签候选（与可选基线）信封，篡改或非法 JSON 直接 fail-closed 抛 `FormatException` / `ArgumentError`，再委托给 `evaluateCaptionSidecarDeliveryReleaseGate`。

---

## 4. 编码阶段文件清单（严格限定范围）

1. 新增 `packages/studio_document/lib/caption_sidecar_delivery_release_gate.dart`（纯 Dart Web-safe，零新依赖）
2. 修改 `packages/studio_document/lib/studio_document.dart`（仅追加 1 行 `export 'caption_sidecar_delivery_release_gate.dart';`）
3. 新增 `packages/studio_document/test/caption_sidecar_delivery_release_gate_20261219_test.dart`
4. 更新本文档追加 R2 落地与实测记录

**严禁改动**：`CaptionStore`、`packages/studio_editor_ui/`、`packages/studio_sdk/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、`native/`、音频链路、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/` 与任何冻结测试。

---

## 5. TDD 先红后绿测试矩阵（T1–T4）

- **T1（无基线放行与带告警放行 + 确定性 `gateSha256` + 4 项诚实锁）**：
  - 干净 SRT+VTT 交付包在默认策略下返回 `decision == approved`、`canRelease == true`、`violations.isEmpty`；
  - 含样式降级/字体回退告警的交付包返回 `decision == approvedWithWarnings`、`canRelease == true`、`totalWarningCount > 0`；
  - 两次评估产生逐字节一致的 `gateJson` / `gateSha256`，4 项诚实锁恒成立。
- **T2（策略阻断矩阵：缺失必需格式 / 必需格式被排除 / 禁止告警码 / 总告警上限）**：
  - 分别验证 `MISSING_REQUIRED_FORMAT`、`REQUIRED_FORMAT_BLOCKED`、`DISALLOWED_WARNING_CODE`、`TOTAL_WARNING_LIMIT_EXCEEDED` 与 `EMPTY_DELIVERY_PACKAGE`，均返回 `decision == blocked`、`canRelease == false` 且 `violations` 按确定性顺序排列。
- **T3（带基线的跨版本回归门禁 + 信封入口往返）**：
  - 无回归候选（含格式解除阻断 / 告警消除）在带基线评估时 `canRelease == true` 且携带 `baselinePackageSha256` 与 `diffSha256`；
  - 候选出现 `newlyBlockedFormats` 或新增告警回归时触发 `NEWLY_BLOCKED_FORMAT` / `BASELINE_REGRESSION_DETECTED` 并阻断；
  - `evaluateCaptionSidecarDeliveryEnvelopeReleaseGate` 与交付包入口产生一致的 `gateSha256`。
- **T4（Fail-Closed 篡改与非法策略校验）**：
  - 篡改候选/基线交付包 `packageSha256`、传入篡改或非法信封 JSON、传入非法策略（`maxTotalWarnings < 0`、重复 `requiredFormats`、空白 `disallowedWarningCodes`）均 fail-closed 抛异常，不输出伪造放行结果。

---

## 6. 自审清单

- [x] 纯文档 1 文件，零产品代码、零测试代码，基线为最新主线 `9ba0c638`，独立工作区，未动 `/workspace/agent-foundation-20261125`，`remote.origin.pushurl = DISABLED`，未推送；
- [x] 仅复用主线真实存在的 Batch 16/17/18 接口，零虚构接口、零新依赖、纯 Dart Web-safe；
- [x] 严守不烧录 MP4/预览字幕、不宣称任意 ASS 无损往返、仅限云端 Linux 本地纯 Dart 验证的诚实口径；
- [x] 零触碰音频、跨端、UI、C++、`CaptionStore`、schema v9 与冻结测试。

---

## 7. 修改记录

| 日期 | 轮次 | 涉及文档 / 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | R1 | `docs/studio/plan/caption-batch19-sidecar-delivery-release-gate-plan-20261219.md` 全文 | 无 | 基于最新主线 `9ba0c638` 起草 Caption Batch 19（外挂字幕交付发布门禁与签收单 `CaptionSidecarDeliveryReleaseGate`）纯文档规划，含方案对比、策略与签收单契约、4 项诚实锁、TDD T1–T4 与自审清单 | 首次送审，提请四家互审 |
| 2026-12-19 | R2 | `docs/studio/plan/caption-batch19-sidecar-delivery-release-gate-plan-20261219.md` 与 `packages/studio_document/` | 仅 R1 纯文档规划 | 基于主线 `9ba0c638` 在独立工作区 `/workspace/studio-caption-batch19-code-20261219`（分支 `caption/batch19-sidecar-delivery-release-gate-code-20261219`，`push=DISABLED`）按先红后绿 TDD 落地 `caption_sidecar_delivery_release_gate.dart`、`studio_document.dart`（+1 行导出）与 `caption_sidecar_delivery_release_gate_20261219_test.dart`（T1–T4）；云端 Linux 实测：Web-safe 扫描 0 命中、`dart analyze` `No issues found!`、Batch 19 4/4 全绿、`*caption*.dart` 全量回归 **818/818** 全绿 | 四方 R1 规划 4/4 通过后编码落地与实测记录 |
