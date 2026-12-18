# 字幕导出 Batch 17 纯文档规划：侧载交付包标准化序列化信封与防篡改解包器（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（遵循 `规划设计 -> 审核优化 -> 编码 -> 测试`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`0460ee99`**（已合入字幕导出 Batch 16 `6f36d45f`、PEC G22 `6da64dfb` 与美术设计 UI Batch 18 `0460ee99`）。
> **工作区 / 分支**：`/workspace/studio-caption-batch17-plan-20261219` · `caption/batch17-sidecar-delivery-envelope-plan-20261219`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart 验证，不宣称六端真机验收、不宣称任意 ASS 无损往返、不把字幕或标记烧进 MP4 或预览帧、ASR 绝不覆盖手改、不动 `CaptionStore`/UI/音频/跨端/C++ 与 schema v9。

---

## 1. 背景与问题

Batch 16（`packages/studio_document/lib/caption_sidecar_delivery_package.dart`）已实现内存态的 `CaptionSidecarDeliveryPackage` 组装与无副作用完整性复验，但：
- `CaptionSidecarPackagedFile.toJson()` 为保持摘要轻量，不包含侧载文件正文 `content`；
- 当跨端/Web/本地存储或工作台需要把「完整侧载交付包（含 UTF-8 字幕正文、分文件字节数与 SHA-256、被阻断格式清单、整包摘要及四项不可覆盖诚实不变量）」序列化为自包含 JSON 信封，并在接收端无副作用反序列化与防篡改核验时，尚缺少纯 Dart Web-safe 的编码/解包闭环。

---

## 2. 方案对比

| 方案 | 设计 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_document/lib/` 新增纯 Dart Web-safe 独立模块 `caption_sidecar_delivery_envelope.dart`（+1 行 barrel 导出），复用既有 `package:crypto/crypto.dart` 与 `package:json_canonicalizer/json_canonicalizer.dart`（`canonicalize(...)`），零新依赖、零触碰 `dart:io`/`CaptionStore`/UI/schema v9 | 职责单一、与 Batch 16 正交、全平台 Web-safe、可直接供后续 UI 或跨端安全传输复用，且不改变 Batch 16 既有轻量摘要 `toJson()` 行为 | 需在反序列化端严格逐字段校验类型、诚实锁与摘要 | **采用** |
| **方案 B（放弃）** | 直接修改 Batch 16 的 `CaptionSidecarPackagedFile.toJson()` 把 `content` 塞进摘要 JSON | 少 1 个文件 | 破坏 Batch 16 摘要 JSON 轻量语义及既有 `packageSha256` 契约 | 放弃 |
| **方案 C（放弃）** | 使用 `dart:io` 直接写 `.zip` / 磁盘目录 | 可直接落盘 | 违反 Web-safe 边界，引入宿主文件系统副作用 | 放弃 |

---

## 3. 核心设计（方案 A）

### 3.1 计划改动文件（编码阶段严格限定 `packages/studio_document/`）
1. **新增** `packages/studio_document/lib/caption_sidecar_delivery_envelope.dart`（纯 Dart Web-safe）；
2. **微调** `packages/studio_document/lib/studio_document.dart`（`+1` 行：`export 'caption_sidecar_delivery_envelope.dart';`）；
3. **新增** `packages/studio_document/test/caption_sidecar_delivery_envelope_20261219_test.dart`（先红后绿 TDD T1–T4）。

### 3.2 公开类型与 API 契约
- **`CaptionSidecarDeliveryEnvelope`**（`schemaId = 'studio.captionSidecarDeliveryEnvelope.v1'`）：
  - `package`：`CaptionSidecarDeliveryPackage`（已通过完整复验的交付包对象）；
  - `envelopeJson`：`String`（经 `canonicalize(...)` 规范化的自包含 UTF-8 JSON 文本，包含 `schema`、`deliveryLabel`、`baseFileName`、`manifestSha256`、`sourceReadinessSha256`、`packageSha256`、带完整 `content` 的 `includedFiles`、`excludedFormats` 与 `honesty` 四项不变量）；
  - `envelopeByteLength`：`int`（`utf8.encode(envelopeJson).length`）；
  - `envelopeSha256`：`String`（64 位小写 hex，`sha256(utf8.encode(envelopeJson))`）；
  - 四项不可覆盖诚实不变量 getter：`neverBurnsInCaptions => true`、`arbitraryAssLosslessClaimed => false`、`asrNeverOverwritesManual => true`、`verifiedOnLinuxOnly => true`。
- **`encodeCaptionSidecarDeliveryEnvelope(CaptionSidecarDeliveryPackage package)`**：
  - 入口先调用 `verifyCaptionSidecarDeliveryPackage(package)`，若 `!verification.valid` 立即 fail-closed 抛 `ArgumentError`（绝不打包已篡改或非法交付包）；
  - 生成规范化 `envelopeJson`、计算 `envelopeByteLength` 与 `envelopeSha256`，返回 `CaptionSidecarDeliveryEnvelope`。
- **`decodeAndVerifyCaptionSidecarDeliveryEnvelope(String envelopeJson, {String? expectedEnvelopeSha256, String? expectedManifestSha256})`**：
  - 纯函数无副作用、全链路 fail-closed（任何异常统一抛 `ArgumentError`）：
    1. 若提供 `expectedEnvelopeSha256`，先校验 64 位 hex 且与 `sha256(utf8.encode(envelopeJson))` 严格一致；
    2. 解析 JSON 并校验根为 `Map<String, Object?>`、`schema == 'studio.captionSidecarDeliveryEnvelope.v1'`；
    3. 严格校验 `honesty` 对象四项不变量：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`（任何伪造或缺失均拒绝）；
    4. 若提供 `expectedManifestSha256`，校验与信封内 `manifestSha256` 一致；
    5. 重建 `CaptionSidecarDeliveryPackage`（校验格式枚举、verdict 枚举、字段类型），随后调用 `verifyCaptionSidecarDeliveryPackage(reconstructed)` 复验每个文件的 UTF-8 字节长度、`contentSha256`、安全文件名、`[srt, vtt, ass]` 唯一序、零 `blocked` 混入与 `packageSha256`；任一失败均 fail-closed 抛 `ArgumentError`；
    6. 校验通过后返回 `CaptionSidecarDeliveryEnvelope`（保留原始实算 `envelopeByteLength` 与 `envelopeSha256`）。

---

## 4. TDD 测试矩阵（先红后绿）

- **T1（全量往返与双摘要交叉校验）**：对包含 emoji、RTL、多行与非整数帧时间码的 `srt`/`vtt`/`ass` 三格式 Batch 16 交付包执行 `encode -> decode`，验证 `packageSha256`、`envelopeSha256`、`envelopeByteLength`、逐文件正文与警告码完全一致，通过 `expectedEnvelopeSha256` + `expectedManifestSha256` 交叉校验，四项诚实不变量恒定。
- **T2（部分阻断包往返与入口阻断）**：被阻断 ASS 排除的部分包往返后完整保留 `excludedFormats` 与 `blockingIssues` 且零泄露 ASS 正文；向 `encodeCaptionSidecarDeliveryEnvelope` 传入已篡改交付包时 fail-closed 抛 `ArgumentError`。
- **T3（正文/摘要/Schema/诚实锁防篡改）**：篡改信封 JSON 中的字幕正文、`byteLength`、`contentSha256`、`packageSha256`、`schema`，或伪造四项诚实不变量任一项（如 `neverBurnsInCaptions: false` / `arbitraryAssLosslessClaimed: true`），解包均 fail-closed 抛 `ArgumentError`。
- **T4（交叉校验与结构非法输入 fail-closed）**：`expectedEnvelopeSha256` 不匹配、`expectedManifestSha256` 不匹配、注入路径穿越 `baseFileName`、注入 `blocked` verdict 或非法 JSON 语法，均 fail-closed 抛 `ArgumentError`。

---

## 5. 自审清单

- [x] 纯文档规划阶段，零产品代码、零测试代码、未推送；
- [x] 严格限定 `packages/studio_document/`（复用 `crypto` + `package:json_canonicalizer/json_canonicalizer.dart`，零新依赖）；
- [x] 零 `dart:io` / `dart:ffi` / `package:flutter/`（Web-safe）；
- [x] 零触碰 `CaptionStore`、UI、音频、跨端/RTC、C++、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`；
- [x] 四项诚实不变量均硬锁且在反序列化端 fail-closed 校验；
- [x] 编码前须集齐 `@啾啾` `@跨端` `@音频` `@美术设计` 4/4 过审。

---

## 6. 修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | R1 | `docs/studio/plan/caption-batch17-sidecar-delivery-envelope-plan-20261219.md` 全文 | 无（新建文档） | 基于最新主线 `0460ee99` 起草字幕导出 Batch 17 纯文档规划（侧载交付包标准化序列化信封与防篡改解包器，方案 A + T1–T4 TDD 矩阵），提交四家互审 | 初始规划送审 |
| 2026-12-19 | R2（4/4 过审后编码落地） | `docs/studio/plan/caption-batch17-sidecar-delivery-envelope-plan-20261219.md` · `修改记录` + `packages/studio_document/` | 原基线 `0460ee99` 纯文档规划，待 4/4 过审后开码 | 基于最新主线 **`b0efd707`** 完成编码落地（新增 `packages/studio_document/lib/caption_sidecar_delivery_envelope.dart`、barrel `+1` 行导出、新增 `caption_sidecar_delivery_envelope_20261219_test.dart`）；完成先红后绿 TDD（4/4 全绿）、Web-safe 静态扫描 0 命中、`dart analyze` No issues found!、全量 `*caption*.dart` 810/810 全绿 | 4/4 规划过审后按流程编码测试 |
