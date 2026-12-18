# P0 UI Batch 16 纯文档规划：多格式外挂字幕导出准入门禁条 + 外挂字幕交付清单条（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`93f21eb2`**（已含字幕导出 Batch 14 `16379669`、字幕导出 Batch 15 `5feded23`、美术设计 P0 UI Batch 15 `648bddff`、啾啾 PEC G20 `93f21eb2`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch16-plan-20261218` · `art/ui-batch16-caption-readiness-and-delivery-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart/Flutter Widget 验证，不宣称六端真机验收或实网联调；不触碰 `CaptionStore`、C++、`studio_sdk.dart` barrel、音频、跨端、schema v9；恒守绝不将字幕烧录进 MP4 或预览帧、绝不宣称任意 ASS 无损往返、ASR 绝不覆盖手改。

---

## 1. 背景与目标（逐项对照 `93f21eb2` 实码）

字幕导出侧已在主线落地两套纯 Dart Web-safe 外挂字幕门禁与交付模型，目前在 `packages/studio_editor_ui/lib/` 尚未接入工作台 UI：

1. **字幕导出 Batch 14：`packages/studio_document/lib/caption_export_readiness_gate.dart`**
   - 真实导出符号：`CaptionExportFormatVerdict`（`ready` / `readyWithWarnings` / `blocked`）、`CaptionExportFormatReadiness`、`CaptionExportReadinessGateReport`（`schema = 'studio.captionExportReadinessGate.v1'`）、`evaluateCaptionExportReadinessGate({required String label, required CaptionStyleSubsetAuditReport styleAudit, required CaptionFpsQuantizationAuditReport fpsAudit, CaptionOverlapConflictAuditReport? overlapAudit, bool blockOnOverlapConflicts = true})`。
   - 诚实不变量：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`。
2. **字幕导出 Batch 15：`packages/studio_document/lib/caption_sidecar_delivery_manifest.dart`**
   - 真实导出符号：`CaptionSidecarDeliveryVerdict`（`ready` / `readyWithWarnings` / `blocked`）、`CaptionSidecarDeliveryEntry`、`CaptionSidecarDeliveryManifest`（`schema = 'studio.captionSidecarDeliveryManifest.v1'`）、`buildCaptionSidecarDeliveryManifest({required String deliveryLabel, required CaptionExportReadinessGateReport readinessGate, List<BilingualCaptionSidecarAuditReport> bilingualAudits = const [], CaptionAsrFieldMergePlan? asrMergePlan})`。
   - 诚实不变量：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`；全格式被阻塞时 `manifestSha256 == null`。

---

## 2. 计划新增文件（编码阶段严格限定 `packages/studio_editor_ui/`）

1. **`packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`**
   - **定位**：高对比深色工作台内联面板条（底色 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`），零弹窗、零 `dart:io` / `dart:ffi` / `package:studio_sdk/studio_sdk.dart`。
   - **交互与控件（全触控热区 `>= 48×48dp`）**：
     - 顶部摘要卡：展示 `label`、`allRequestedFormatsExportable`、`readyFormats` / `warningFormats` / `blockedFormats` 计数与 64 位 `readinessSha256`；
     - 内联 `blockOnOverlapConflicts` 开关控件（`>= 48×48dp`）：切换后即时调用 `evaluateCaptionExportReadinessGate` 重算并回调可选 `onReportChanged`；
     - 内联格式判定筛选芯片（`全部` / `可导出` / `含警告` / `已阻塞`，`>= 48×48dp`）；
     - 逐格式（`SRT` / `WebVTT` / `ASS`）就绪卡片：展示 `verdict`、`canExport`、`styleReady`、`quantizationReady`、`overlapClean`、`warnings`、`blockingIssues`；
     - 4 枚不可关闭诚实口径铭牌：绝不烧录字幕、不宣称任意 ASS 无损、ASR 绝不覆盖手改、仅云端 Linux 验证。
     - 零 `CaptionStore` 写入、零字幕烧录入口。

2. **`packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart`**
   - **定位**：纯只读外挂字幕交付清单内联面板条（深色工作台 `#12151C` / `#1B202B` / `#2B3344`），零弹窗、零 `Switch` / `Checkbox` / `Slider` 写控件、零 `CaptionStore` 写入、零烧录/MP4 操作。
   - **交互与展示（筛选芯片 `>= 48×48dp`）**：
     - 顶部交付摘要卡：展示 `deliveryLabel`、`allRequestedDeliverable`、`deliverableFormats` / `blockedFormats` 计数、`sourceReadinessSha256` 以及 `manifestSha256`（全部格式阻塞时诚实显示 `null / 未签发`）；
     - 内联筛选芯片（`全部` / `可交付` / `含警告` / `已阻塞`，`>= 48×48dp`）；
     - 逐格式（`SRT` / `WebVTT` / `ASS`）交付卡片：展示 `verdict`、`deliverable`、`warningCodes`、`blockingIssues`、`bilingualAudited`、`hasRtl`、`hasEmoji`、`fallbackFontUsed`、`asrProtectionApplied`、`protectedManualFieldCount`；
     - 4 枚不可关闭诚实口径铭牌：绝不烧录字幕、不宣称任意 ASS 无损、ASR 绝不覆盖手改、仅云端 Linux 验证。

3. **Widget TDD 测试（先红后绿）**
   - `packages/studio_editor_ui/test/caption_export_readiness_gate_strip_20261218_test.dart`（T1–T3）：
     - T1：渲染三格式（SRT / WebVTT / ASS）就绪状态、64 位 `readinessSha256` 与 4 枚不可关闭诚实铭牌；
     - T2：切换内联 `blockOnOverlapConflicts` 开关后动态重算并更新 `blocked` / `readyWithWarnings` 判定与 `readinessSha256`；
     - T3：内联筛选芯片过滤及全控件 `>= 48×48dp` 触控热区断言。
   - `packages/studio_editor_ui/test/caption_sidecar_delivery_manifest_strip_20261218_test.dart`（T1–T3）：
     - T1：渲染三格式交付清单、RTL/Emoji/回退字体/双语审计/ASR 保护字段计数、64 位 `manifestSha256` 与 4 枚不可关闭诚实铭牌；
     - T2：当 ASR 保护未就绪导致全格式阻塞时，诚实展示全阻塞态与 `manifestSha256 == null`（未签发）；
     - T3：内联筛选芯片过滤、全控件 `>= 48×48dp` 触控热区断言及零 `Switch`/`Checkbox`/`Slider` 只读守卫。

---

## 3. 全局红线与验证计划

- **零触碰**：不动 `studio_document`、`studio_sdk`、`studio_peer_ui`、`studio_peer_io`、音频、C++、`schemas/project.schema.json`、SQLite `user_version=9`、`studio_editor_ui.dart` barrel（保持按需直引避免引入冲突）。
- **静态扫描**：`rg -n "dart:io|dart:ffi|package:studio_sdk/studio_sdk.dart|showDialog|AlertDialog|\bDialog\b"` 扫描新增产品文件 **0 命中**；`rg -n "Switch|Checkbox|Slider"` 扫描 `caption_sidecar_delivery_manifest_strip.dart` **0 命中**；`dart analyze` **No issues found!**。
- **TDD 验证**：先跑测试确认编译跑红（RED），再落产品实现并运行 `flutter test --no-pub` 确认 6/6 全绿（GREEN）。

---

## 4. 修改记录

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-18 | R1 | 基于主线 `93f21eb2` 起草 P0 UI Batch 16 纯文档规划，对齐 `caption_export_readiness_gate.dart` 与 `caption_sidecar_delivery_manifest.dart` 实码签名，提交四家互审。 |
| 2026-12-18 | R2 | 获 4/4 全票过审后基于主线 `90e79d56` 完成先红后绿 TDD 编码（`caption_export_readiness_gate_strip.dart`、`caption_sidecar_delivery_manifest_strip.dart` 与 6 条 Widget 测试），通过静态扫描、`dart analyze` 与云端 Linux `flutter test --no-pub` 6/6 全绿。 |
