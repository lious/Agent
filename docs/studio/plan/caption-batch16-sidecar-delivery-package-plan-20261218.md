# Studio 字幕导出 Batch 16 纯文档规划：清单门控外挂字幕交付包组装器与完整性校验器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，未推送、未合入**）。待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新主线另开编码工作区按先红后绿 TDD 实现。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`cb249131`**（已合入字幕导出 Batch 14 `16379669`、字幕导出 Batch 15 `5feded23` 及美术设计 P0 UI Batch 16 `cb249131`，零未合入前置依赖）。
> **工作区 / 分支**：`/workspace/studio-caption-batch16-plan-20261218` · `caption/batch16-sidecar-delivery-package-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_document/` 新增 1 个纯 Dart Web-safe 独立子库、在 `packages/studio_document/lib/studio_document.dart` 增加 1 行导出、新增 1 份纯 Dart TDD 单测。**零新依赖（复用既有 `package:crypto/crypto.dart` 与 `json_canonicalizer.dart`），零触碰 `CaptionStore`、UI、音频、跨端、C++、`schemas/project.schema.json` 与 SQLite `user_version = 9`**。
> **诚实口径**：本批仅在云端 Linux 本地通过纯 Dart 静态检查与单元测试验证，**绝不宣称六端真机验收或预览与导出整体一致；恒守绝不将字幕烧录进 MP4 或预览帧（`neverBurnsInCaptions == true`）、绝不宣称任意 ASS 无损往返（`arbitraryAssLosslessClaimed == false`）、ASR 绝不覆盖用户手改字段（`asrNeverOverwritesManual == true`）、仅云端 Linux 验证（`verifiedOnLinuxOnly == true`）**。

---

## 1. 背景、缺口与方案对比（对照 `cb249131` 实码）

在 `cb249131` 主线上，字幕导出链路已具备：
- `caption_sidecar_bundle.dart`：`CaptionSidecarBundleResult` 与 `CaptionSidecarBundleEntry`，负责生成多格式外挂字幕（SRT / WebVTT / ASS）的 `CaptionExport` 文本与预检报告；
- `caption_sidecar_delivery_manifest.dart`（Batch 15）：`CaptionSidecarDeliveryManifest` 与 `CaptionSidecarDeliveryEntry`，综合门禁、双语/RTL/Emoji/回退字体审计与 ASR 手改保护计划，裁定每个格式是否可交付（`deliverable`）并签发 64 位 `manifestSha256`（全格式阻塞时为 `null`）。

**当前真实缺口**：`CaptionSidecarBundleResult` 目前直接输出所有未在 preflight 失败的导出文本，尚未与 Batch 15 `CaptionSidecarDeliveryManifest` 联动形成**清单门控的最终交付包**与**逐文件 SHA-256 完整性校验闭环**。若下游（Web 下载 / 桌面落盘 / 跨端任务打包）直接取用 `CaptionSidecarBundleResult`，可能误将已被门禁或 ASR 保护阻塞的格式发出，且缺少统一的交付文件命名、UTF-8 字节长度、单文件 SHA-256 及整包摘要防篡改校验。

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_document/lib/` 新增纯 Dart Web-safe `caption_sidecar_delivery_package.dart`（`assembleCaptionSidecarDeliveryPackage` + `verifyCaptionSidecarDeliveryPackage`），消费既有 `CaptionSidecarDeliveryManifest` 与 `CaptionSidecarBundleResult`，严格只打包 `deliverable == true` 的外挂字幕文件，显式记录被拦截格式及阻塞原因，计算逐文件 UTF-8 `sha256` 与整包 `packageSha256`，并提供无副作用的完整性复验函数 | 与 Batch 14/15/既有 `CaptionSidecarBundleResult` 100% 正交、零新依赖、Web/桌面/移动端纯 Dart 通用、绝不修改既有 API 或 `CaptionStore` | **采用** |
| 方案 B | 直接改造 `caption_sidecar_bundle.dart` 的 `exportCaptionSidecarBundle` 签名强绑 `CaptionSidecarDeliveryManifest` | 破坏既有单测与所有已合入调用方签名，扩大回归面 | 否决 |
| 方案 C | 使用 `dart:io` 直接在盒内写 ZIP/目录文件 | 破坏 Web-safe 纯 Dart 约束（`dart:io` 在 Web 不可用），且无法在纯模型层复用 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `cb249131`）

### 2.1 输入契约（严格对齐实码）
1. `String baseFileName`：外挂字幕交付文件基名（trim 后非空，仅允许 `[A-Za-z0-9._-]` 且不得包含路径分隔符 `/` `\` 或 `..`，防止路径穿越；按格式生成 `<baseFileName>.srt` / `<baseFileName>.vtt` / `<baseFileName>.ass`）。
2. `CaptionSidecarDeliveryManifest manifest`（`caption_sidecar_delivery_manifest.dart`）：读取 `deliveryLabel`、`sourceReadinessSha256`、`entries`、`deliverableFormats`、`blockedFormats`、`manifestSha256`。
3. `CaptionSidecarBundleResult bundle`（`caption_sidecar_bundle.dart`）：读取 `entries`（`Map<CaptionFormat, CaptionSidecarBundleEntry>`，内含 `export?.text` 与 `export?.warnings`）。

### 2.2 核心公开类型与函数（`packages/studio_document/lib/caption_sidecar_delivery_package.dart`）
1. `final class CaptionSidecarPackagedFile`（单个已封装外挂字幕文件）：
   - `CaptionFormat format`（`srt` / `vtt` / `ass`）
   - `String fileName`（确定性 `<baseFileName>.<ext>`，扩展名固定 `srt` / `vtt` / `ass`）
   - `CaptionSidecarDeliveryVerdict verdict`（仅 `ready` 或 `readyWithWarnings`，绝不包含 `blocked`）
   - `String content`（UTF-8 外挂字幕纯文本，绝不烧录）
   - `int byteLength`（`utf8.encode(content).length`）
   - `String contentSha256`（64 位小写十六进制 SHA-256）
   - `List<String> warningCodes`（按字典序去重合并清单 `warningCodes` 与 `bundle.entries[format].export.warnings`）
   - `Map<String, Object?> toJson()`
2. `final class CaptionSidecarExcludedFormat`（被门禁拦截而未打包的格式记录）：
   - `CaptionFormat format`
   - `List<String> blockingIssues`（有序不可变副本）
   - `Map<String, Object?> toJson()`
3. `final class CaptionSidecarDeliveryPackage`（`schema = 'studio.captionSidecarDeliveryPackage.v1'`）：
   - `String deliveryLabel`
   - `String baseFileName`
   - `String manifestSha256`（64 位小写十六进制，强绑定 Batch 15 清单）
   - `String sourceReadinessSha256`（64 位小写十六进制，强绑定 Batch 14 门禁）
   - `List<CaptionSidecarPackagedFile> includedFiles`（按固定 `[srt, vtt, ass]` 序排列的不可变列表，至少 1 项）
   - `List<CaptionSidecarExcludedFormat> excludedFormats`（按固定 `[srt, vtt, ass]` 序排列的不可变列表）
   - `String packageSha256`（64 位小写十六进制，基于 `canonicalize(...)` 计算的整包确定性摘要）
   - 4 项不可覆盖诚实不变量：
     - `bool get neverBurnsInCaptions => true;`
     - `bool get arbitraryAssLosslessClaimed => false;`
     - `bool get asrNeverOverwritesManual => true;`
     - `bool get verifiedOnLinuxOnly => true;`
   - `Map<String, Object?> toJson()`
4. `final class CaptionSidecarPackageVerificationResult`（`schema = 'studio.captionSidecarPackageVerification.v1'`）：
   - `bool valid`
   - `String expectedPackageSha256`
   - `List<String> mismatchReasons`（`valid == true` 时为空列表；发现单文件 `byteLength`/`contentSha256` 不符、包含 `blocked` 裁定、格式乱序/重复、文件名为非法路径或 `packageSha256` 被篡改时逐项列出稳定错误码）
   - `Map<String, Object?> toJson()`
5. 顶层函数：
   - `CaptionSidecarDeliveryPackage assembleCaptionSidecarDeliveryPackage({ required String baseFileName, required CaptionSidecarDeliveryManifest manifest, required CaptionSidecarBundleResult bundle })`
   - `CaptionSidecarPackageVerificationResult verifyCaptionSidecarDeliveryPackage(CaptionSidecarDeliveryPackage package)`

### 2.3 Fail-Closed 校验规则（抛出 `ArgumentError`）
- `baseFileName` 空白、含 `/` `\` `..` 或非 `[A-Za-z0-9._-]` 字符 → 抛 `ArgumentError`；
- `manifest.manifestSha256 == null` 或 `manifest.deliverableFormats.isEmpty`（全格式阻塞不可封装交付包）→ 抛 `ArgumentError`；
- `manifest.manifestSha256` 或 `manifest.sourceReadinessSha256` 非 64 位小写十六进制 → 抛 `ArgumentError`；
- 对任一 `manifest.entries` 中 `deliverable == true` 的格式，若 `bundle.entries[format]` 缺失或 `bundle.entries[format]!.export == null` → 抛 `ArgumentError`（绝不静默跳过应交付格式或伪造空文本）。

---

## 3. 计划改动文件与 TDD 验收矩阵（编码阶段先红后绿）

- 新增产品文件：`packages/studio_document/lib/caption_sidecar_delivery_package.dart`（纯 Dart Web-safe，零 `dart:io` / `dart:ffi` / `package:flutter/`）。
- 导出文件：`packages/studio_document/lib/studio_document.dart`（仅新增 1 行 `export 'caption_sidecar_delivery_package.dart';`）。
- 新增单测文件：`packages/studio_document/test/caption_sidecar_delivery_package_20261218_test.dart`（T1–T4）：
  - **T1（三格式全可交付封装 + 确定性 SHA-256 + 完整性复验通过 + 4 项诚实不变量）**：基于真实 `evaluateCaptionExportReadinessGate` → `buildCaptionSidecarDeliveryManifest` → `exportCaptionSidecarBundle` 组装交付包，验证 `[srt, vtt, ass]` 顺序、文件名、UTF-8 `byteLength`、`contentSha256`、64 位 `packageSha256` 重复可复现、`verifyCaptionSidecarDeliveryPackage` 返回 `valid == true` 及 4 项诚实不变量。
  - **T2（部分格式阻塞隔离）**：当 ASS 被阻塞而 SRT/WebVTT 可交付时，验证 `includedFiles` 严格仅含 SRT 与 WebVTT（绝不泄露 ASS 文本），`excludedFormats` 记录 ASS 及阻塞原因，且 `verifyCaptionSidecarDeliveryPackage` 返回 `valid == true`。
  - **T3（防篡改完整性校验）**：对已签发交付包分别模拟篡改单文件 `content`、`byteLength`、`contentSha256` 或整包 `packageSha256`，验证 `verifyCaptionSidecarDeliveryPackage` 均精准返回 `valid == false` 并列出对应 `mismatchReasons`。
  - **T4（Fail-Closed 准入矩阵）**：全阻塞清单（`manifestSha256 == null`）、非法/路径穿越 `baseFileName`（如 `../evil`、`a/b`、空白）、以及可交付格式在 `bundle` 中缺少 `export` 时均 fail-closed 抛 `ArgumentError`。
- **云端 Linux 实测命令（编码阶段必跑）**：
  - `rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/caption_sidecar_delivery_package.dart`（0 命中）；
  - `dart analyze packages/studio_document/lib/caption_sidecar_delivery_package.dart packages/studio_document/lib/studio_document.dart packages/studio_document/test/caption_sidecar_delivery_package_20261218_test.dart`（`No issues found!`）；
  - 仓库根目录跑 `dart test packages/studio_document/test/caption_sidecar_delivery_package_20261218_test.dart` 与全量 `dart test packages/studio_document/test/*caption*.dart` 全绿。

---

## 4. 自审清单与修改记录

- [x] 已对照 `cb249131` 实码核对 `CaptionSidecarDeliveryManifest`、`CaptionSidecarDeliveryEntry`、`CaptionSidecarDeliveryVerdict`、`CaptionSidecarBundleResult`、`CaptionSidecarBundleEntry` 与 `CaptionExport` 全部字段与签名；
- [x] 纯 Dart Web-safe、复用既有 `crypto` 与 `json_canonicalizer` 零新依赖，绝不烧录字幕进 MP4/预览帧、不宣称任意 ASS 无损、ASR 绝不覆盖手改；
- [x] 零触碰 `CaptionStore`、UI、音频、跨端、C++ 与 schema v9；
- [x] 本提交仅 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch16-sidecar-delivery-package-plan-20261218.md` | 全文新增（R1） | `cb249131` 已有外挂字幕多格式导出 `CaptionSidecarBundleResult` 与 Batch 15 交付清单 `CaptionSidecarDeliveryManifest`，但缺少清单门控交付包封装与逐文件/整包 SHA-256 完整性校验闭环 | 基于 `cb249131` 起草 Batch 16 纯文档规划（`assembleCaptionSidecarDeliveryPackage`、`verifyCaptionSidecarDeliveryPackage`、`CaptionSidecarDeliveryPackage`、fail-closed 矩阵、T1–T4 TDD 用例与 4 项诚实不变量，纯文档、零代码、未推送） | 补齐 I-010 外挂字幕清单门控交付封装与防篡改校验闭环；四步流程 Stage 1 送四家互审 |
| 2026-12-19 | R2（4/4 过审后编码落地） | `docs/studio/plan/caption-batch16-sidecar-delivery-package-plan-20261218.md` · `修改记录` + `packages/studio_document/` | 原基线 `cb249131` 纯文档规划，待 4/4 过审后开码 | 基于最新主线 **`4bb0fe7f`** 完成编码实现（新增 `packages/studio_document/lib/caption_sidecar_delivery_package.dart`、barrel `+1` 行导出、新增 `caption_sidecar_delivery_package_20261218_test.dart`）；按啾啾非阻塞意见明确使用 `package:json_canonicalizer/json_canonicalizer.dart`（`canonicalize(...)`）；完成先红后绿 TDD（4/4 全绿）、Web-safe 静态扫描 0 命中、`dart analyze` No issues found!、全量 `*caption*.dart` 806/806 全绿 | 4/4 规划过审与啾啾 R1 非阻塞意见 |
