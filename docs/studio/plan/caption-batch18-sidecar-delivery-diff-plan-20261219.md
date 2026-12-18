# Caption Batch 18 规划：外挂字幕交付信封与交付包跨版本只读对比器（Caption Sidecar Delivery Diff）

> **日期**：2026-12-19（Asia/Shanghai，UTC+8）
> **负责助手**：字幕导出
> **规划基线**：`f01e55a6`（`origin/feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-caption-batch18-plan-20261219` · `caption/batch18-sidecar-delivery-diff-plan-20261219`（`remote.origin.pushurl = DISABLED`，未推送）
> **提交性质**：纯文档规划（R1），零产品代码、零测试代码；待四家（啾啾、跨端、音频、美术设计）全票过审后再切独立编码工作区按先红后绿 TDD 落地。

---

## 1. 背景与目标

主线 `f01e55a6` 已合入外挂字幕交付链路三件套：
- Batch 15：`CaptionSidecarDeliveryManifest`（`caption_sidecar_delivery_manifest.dart`）
- Batch 16：`CaptionSidecarDeliveryPackage` + `verifyCaptionSidecarDeliveryPackage`（`caption_sidecar_delivery_package.dart`）
- Batch 17：`CaptionSidecarDeliveryEnvelope` + `encodeCaptionSidecarDeliveryEnvelope` + `decodeAndVerifyCaptionSidecarDeliveryEnvelope`（`caption_sidecar_delivery_envelope.dart`）

在用户反复微调字幕样式、字体回退、ASR 合并或二次导出外挂字幕时，调用方与后续 UI 需要一个纯 Dart Web-safe、无副作用、防篡改的**跨版本交付只读对比器**，对比基线（`baseline`）与候选（`candidate`）两份已校验外挂交付包或交付信封，精确报告格式增删、正文哈希漂移、阻断态变化（新阻断 / 解除阻断）及各格式告警码增量（如新增 `ASS_STYLE_FONT_NOT_RENDERED` 或 `ASS_OVERRIDE_DROPPED`），并签发确定性 `diffSha256`。

---

## 2. 方案对比

| 方案 | 设计要点 | 优点 | 缺点 / 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）**：在 `packages/studio_document/lib/` 新增独立只读模块 `caption_sidecar_delivery_diff.dart`，复用既有 `verifyCaptionSidecarDeliveryPackage`、`decodeAndVerifyCaptionSidecarDeliveryEnvelope` 与 `json_canonicalizer` | 零新依赖；纯函数 Fail-Closed；支持 `compareCaptionSidecarDeliveryPackages` 与 `compareCaptionSidecarDeliveryEnvelopes` 双入口；输出确定性 `diffSha256` 与 4 项不可伪造诚实锁 | 与 Batch 15–17 架构一致，Web-safe，不动 `CaptionStore`、schema v9 或 UI，便于后续 `studio_editor_ui` 直接只读消费 | **采纳** |
| **方案 B**：仅对比 `manifestSha256` 与 `packageSha256` 布尔相等 | 代码最短 | 无法区分是正文变更、告警码新增、还是某格式被新阻断，无法支撑回归门禁与审计展示 | 淘汰 |
| **方案 C**：在对比器内自动修复或重新导出差异格式 | 一步到位 | 违反只读审计边界，混入写副作用且破坏无状态校验契约 | 淘汰 |

---

## 3. 详细设计与边界

### 3.1 文件与依赖边界（后续编码阶段）
- 仅新增/改动 3 个 Dart 文件 + 更新本规划文档 R2：
  1. `packages/studio_document/lib/caption_sidecar_delivery_diff.dart`（新增，纯 Dart Web-safe，严禁 `dart:io`、`dart:ffi`、`package:flutter/`）
  2. `packages/studio_document/lib/studio_document.dart`（仅追加 `+1` 行 `export 'caption_sidecar_delivery_diff.dart';`）
  3. `packages/studio_document/test/caption_sidecar_delivery_diff_20261219_test.dart`（新增，先红后绿 TDD T1–T4）
- **零新依赖**（仅复用 `dart:convert`、`package:crypto/crypto.dart`、`package:json_canonicalizer/json_canonicalizer.dart` 与既有 `caption_sidecar_delivery_*.dart`）。
- **零触碰**：`schemas/project.schema.json`、SQLite `user_version = 9`、`CaptionStore`、`packages/studio_editor_ui/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、音频、C++/`native/`、`docs/implementation/` 及任何冻结测试。

### 3.2 数据结构与核心 API
1. `CaptionSidecarFormatDiff`：
   - `format`（`CaptionFormat`）
   - `baselineContentSha256`（`String?`）、`candidateContentSha256`（`String?`）
   - `baselineByteLength`（`int?`）、`candidateByteLength`（`int?`）
   - `addedWarningCodes`（`List<String>`，字典序去重）、`removedWarningCodes`（`List<String>`，字典序去重）
   - `contentChanged`（`bool`）
2. `CaptionSidecarDeliveryDiffReport`：
   - 固定 `schemaId = 'studio.captionSidecarDeliveryDiff.v1'`
   - `baselinePackageSha256`、`candidatePackageSha256`
   - `baselineManifestSha256`、`candidateManifestSha256`
   - `identical`（`bool`）
   - `isRegressionFree`（`bool`：仅当 `removedFormats.isEmpty && newlyBlockedFormats.isEmpty` 且所有已包含格式 `addedWarningCodes.isEmpty` 时为 `true`）
   - `addedFormats`、`removedFormats`、`contentChangedFormats`、`unchangedFormats`（`List<CaptionFormat>`，按 `CaptionFormat.values` 确定性排序）
   - `newlyBlockedFormats`、`unblockedFormats`、`stillBlockedFormats`（`List<CaptionFormat>`，按 `CaptionFormat.values` 确定性排序）
   - `formatDiffs`（`List<CaptionSidecarFormatDiff>`，按 `CaptionFormat.values` 确定性排序）
   - `diffJson`（canonical UTF-8 JSON）、`diffSha256`（64 位小写十六进制 SHA-256）
   - **4 项不可伪造诚实只读 getter**：
     - `neverBurnsInCaptions => true`（绝不把字幕或标记烧进 MP4 或预览帧）
     - `arbitraryAssLosslessClaimed => false`（绝不宣称任意 ASS 无损往返）
     - `asrNeverOverwritesManual => true`（ASR 永不覆盖手改字幕）
     - `verifiedOnLinuxOnly => true`（仅云端 Linux 纯 Dart 验证，不宣称六端真机验收）
3. 双入口 API（严格 Fail-Closed）：
   - `compareCaptionSidecarDeliveryPackages({required CaptionSidecarDeliveryPackage baseline, required CaptionSidecarDeliveryPackage candidate})`：入口对 `baseline` 与 `candidate` 均先跑 `verifyCaptionSidecarDeliveryPackage(...)`，任一不通过即抛 `ArgumentError`。
   - `compareCaptionSidecarDeliveryEnvelopes({required String baselineEnvelopeJson, required String candidateEnvelopeJson, String? expectedBaselineEnvelopeSha256, String? expectedCandidateEnvelopeSha256})`：入口分别走 `decodeAndVerifyCaptionSidecarDeliveryEnvelope(...)`，任一信封篡改、摘要失配、伪造诚实锁或 JSON 非法即抛 `ArgumentError`，通过后委托 `compareCaptionSidecarDeliveryPackages(...)`。

---

## 4. TDD 验收矩阵（先红后绿）

- **T1（同版本零漂移 + 确定性 `diffSha256`）**：真实从含 emoji / RTL / 多行 / 29.97fps 的字幕文档构建全量 3 格式交付包与信封，`compareCaptionSidecarDeliveryPackages` 与 `compareCaptionSidecarDeliveryEnvelopes` 均返回 `identical == true`、`isRegressionFree == true`、`unchangedFormats == [srt, vtt, ass]`、所有变更与新增告警为空、两入口产出完全相同的 `diffSha256`，且 4 项诚实锁恒真。
- **T2（无回归演进 vs 告警/阻断回归检出）**：
  - 演进场景（部分包解除 ASS 阻断并新增 `ass` 格式，无新增告警）：`addedFormats == [ass]`、`unblockedFormats == [ass]`、`isRegressionFree == true`；
  - 回归场景（全量包变为 ASS 被阻断，或 SRT/VTT/ASS 新增告警码、正文 SHA-256 漂移）：`removedFormats` / `newlyBlockedFormats` / `contentChangedFormats` / `addedWarningCodes` 精确命中且 `isRegressionFree == false`。
- **T3（包入口 Fail-Closed）**：向 `compareCaptionSidecarDeliveryPackages` 传入 `baseline` 或 `candidate` 中任一篡改正文/长度/`packageSha256` 的包，均抛 `ArgumentError`。
- **T4（信封入口 Fail-Closed）**：向 `compareCaptionSidecarDeliveryEnvelopes` 传入非法 JSON、错误 schema、伪造诚实锁、`expectedBaselineEnvelopeSha256` / `expectedCandidateEnvelopeSha256` 失配的信封，均抛 `ArgumentError`。

---

## 5. 自审清单

- [x] 纯文档 1 文件，零产品代码、零测试代码，基线为最新主线 `f01e55a6`，`remote.origin.pushurl = DISABLED`；
- [x] 严格限定 `packages/studio_document/`，零新依赖，纯 Dart Web-safe；
- [x] 不触碰 schema v9、`CaptionStore`、`studio_editor_ui`、音频、跨端、C++ 或任何冻结测试；
- [x] 诚实口径明确：绝不烧录 MP4/预览、不宣称任意 ASS 无损往返、ASR 永不覆盖手改、仅云端 Linux 本地纯 Dart 验证。

---

## 6. 修改记录

| 日期 | 轮次 | 涉及文档 / 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | R1 | `docs/studio/plan/caption-batch18-sidecar-delivery-diff-plan-20261219.md` 全文 | 无 | 基于最新主线 `f01e55a6` 起草 Caption Batch 18（外挂字幕交付信封与交付包跨版本只读对比器）纯文档规划，含方案对比、边界、TDD T1–T4 与自审清单 | 首次送审，提请四家互审 |
| 2026-12-19 | R2（4/4 过审后编码落地） | `docs/studio/plan/caption-batch18-sidecar-delivery-diff-plan-20261219.md` · `修改记录` + `packages/studio_document/` | 基线 `f01e55a6` 纯文档规划，待 4/4 过审后开码 | 基于最新主线 **`f01e55a6`** 完成编码落地（新增 `packages/studio_document/lib/caption_sidecar_delivery_diff.dart`、`studio_document.dart` `+1` 行 barrel 导出、新增 `caption_sidecar_delivery_diff_20261219_test.dart`）；完成先红后绿 TDD（4/4 全绿）、Web-safe 静态扫描 0 命中、`dart analyze` No issues found!、全量 `*caption*.dart` 814/814 全绿 | 4/4 规划过审后按流程编码测试 |
