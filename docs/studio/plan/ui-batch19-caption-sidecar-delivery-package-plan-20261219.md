# P0 UI Batch 19 规划：字幕外挂交付包与完整性校验条（Caption Sidecar Delivery Package & Integrity Verifier Strip）

> **日期**：2026-12-19（Asia/Shanghai，UTC+8）
> **负责助手**：美术设计
> **规划基线**：`0460ee99`（`origin/feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-art-ui-batch19-plan-20261219` · `art/ui-batch19-caption-sidecar-delivery-package-plan-20261219`（`remote.origin.pushurl = DISABLED`，未推送）
> **提交性质**：纯文档规划（R1），零产品代码、零测试代码，待四家（啾啾、字幕导出、音频、跨端）全票审核通过后再切独立编码工作区按 TDD 先红后绿落地。

---

## 1. 背景与目标

字幕导出 Batch 16（`d07ab36d` → 已合入主线 `6f36d45f`）已在 `packages/studio_document/lib/caption_sidecar_delivery_package.dart`（并由 `packages/studio_document/lib/studio_document.dart` 导出）落地了纯 Dart Web-safe 的字幕外挂交付包组装与完整性校验接口：
- `assembleCaptionSidecarDeliveryPackage({required String baseFileName, required CaptionSidecarDeliveryManifest manifest, required CaptionSidecarBundleResult bundle})` → `CaptionSidecarDeliveryPackage`（`schemaId = 'studio.captionSidecarDeliveryPackage.v1'`）
- `verifyCaptionSidecarDeliveryPackage(CaptionSidecarDeliveryPackage package)` → `CaptionSidecarPackageVerificationResult`（`schemaId = 'studio.captionSidecarPackageVerification.v1'`）

此前 P0 UI Batch 16（`cb249131`）已将字幕导出就绪门控（Batch 14）与外挂交付清单（Batch 15）接入 `packages/studio_editor_ui/lib/`。本切片（P0 UI Batch 19）补齐该链路的最后一环：在 `packages/studio_editor_ui/lib/` 新增严格只读、内联、高对比深色剪辑台风格的 **`CaptionSidecarDeliveryPackageStrip`**，将交付包组装、按规范 `[srt, vtt, ass]` 顺序展示已打包文件与被排除格式、内联只读内容预览以及 SHA-256 完整性校验结果完整接入产品壳 UI。

---

## 2. 严格边界与红线

1. **只接已有真接口，零发明接口**：
   - 仅调用 `packages/studio_document/lib/caption_sidecar_delivery_package.dart` 中已存在的 `assembleCaptionSidecarDeliveryPackage(...)`、`verifyCaptionSidecarDeliveryPackage(...)`、`CaptionSidecarDeliveryPackage`、`CaptionSidecarPackagedFile`、`CaptionSidecarExcludedFormat`、`CaptionSidecarPackageVerificationResult`，以及既有 `CaptionFormat`、`CaptionSidecarDeliveryManifest`、`CaptionSidecarDeliveryVerdict`、`CaptionSidecarBundleResult`。
2. **文件与依赖隔离**：
   - 后续编码仅新增 2 个文件 + 更新本规划文档（R2）：
     - `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`
     - `packages/studio_editor_ui/test/caption_sidecar_delivery_package_strip_20261219_test.dart`
   - **不动** `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel，**零新增依赖**。
   - **零触碰** `packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、`CaptionStore`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、音频与跨端文件。
3. **纯 Flutter/Dart Web-safe 与零弹窗红线**：
   - 严禁 `dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`；仅使用 `package:material_ui/material_ui.dart` 与 `package:studio_document/...`。
   - 严禁任何模态弹窗（零 `showDialog` / `AlertDialog` / `\bDialog\b`，含注释）。
   - 严格只读，零磁盘写入、零剪贴板/文件导出按钮、零 MP4/预览字幕烧录入口。
4. **四项不可关闭诚实铭牌（硬锁展示）**：
   - 无论处于正常组装、完整性校验失败还是 `ArgumentError` fail-closed 错误态，均常驻展示 4 枚不可关闭诚实铭牌：
     1. 永不烧录字幕进 MP4 或预览（`neverBurnsInCaptions == true`）
     2. 不宣称任意 ASS 无损往返（`arbitraryAssLosslessClaimed == false`）
     3. ASR 永不覆盖人工字幕修改（`asrNeverOverwritesManual == true`）
     4. 仅云端 Linux 验证，不宣称六端真机验收（`verifiedOnLinuxOnly == true`）

---

## 3. UI 与交互规格（高对比深色工作台）

### 3.1 视觉规范
- 沿用 Batch 16–18 统一深色剪辑台色板：背景 `#12151C`、卡片 `#1B202B`、边框 `#2B3344`、主文字 `#F3F4F6`、次文字 `#9CA3AF`、状态强调色（绿 `#22C55E` 校验通过/可交付、琥珀 `#F59E0B` 含警告可交付、红 `#EF4444` 已排除/校验失败/fail-closed）。
- 所有可交互控件（内联筛选芯片、已打包文件的内联只读预览展开/收起按钮）均强制 `minWidth >= 48`、`minHeight >= 48`（`>= 48×48dp` 触控热区）。

### 3.2 构造入口（两种严格只读模式）
1. **默认组装 + 自动校验模式** `CaptionSidecarDeliveryPackageStrip({Key? key, required String baseFileName, required CaptionSidecarDeliveryManifest manifest, required CaptionSidecarBundleResult bundle})`：
   - 内部调用 `assembleCaptionSidecarDeliveryPackage(baseFileName: baseFileName, manifest: manifest, bundle: bundle)`；
   - 若抛出 `ArgumentError`（如非法/路径穿越 `baseFileName`、全阻塞无有效 `manifestSha256`、`bundle` 缺失对应已导出格式等），**fail-closed** 渲染内联错误卡 `Key('caption_package_error_card')`，展示错误原因并保留 4 枚诚实铭牌；
   - 组装成功后立即调用 `verifyCaptionSidecarDeliveryPackage(package)` 展示完整性结果。
2. **既有交付包独立校验模式** `CaptionSidecarDeliveryPackageStrip.verifyOnly({Key? key, required CaptionSidecarDeliveryPackage package})`：
   - 直接对外部传入的 `CaptionSidecarDeliveryPackage` 调用 `verifyCaptionSidecarDeliveryPackage(package)`，用于审查/复核既有或疑似被篡改的交付包，如实渲染 `valid == false` 与 `mismatchReasons`。

### 3.3 信息层级与内联控件
1. **顶部标题与完整性状态栏**：
   - 标题「字幕外挂交付包与完整性校验」，展示 `deliveryLabel`、`baseFileName`；
   - 完整性状态徽章（`Key('caption_package_verification_badge')`）：`valid == true` 绿色「完整性校验通过」，`valid == false` 红色「完整性校验失败」；
   - 概览指标卡：已打包文件数（`includedFiles.length`）、已排除格式数（`excludedFormats.length`）、总 UTF-8 字节数；
   - 摘要区：展示完整 64 位十六进制 `packageSha256`、`manifestSha256`、`sourceReadinessSha256`。
2. **完整性失配告警卡（仅 `valid == false` 时内联展开）**：
   - `Key('caption_package_integrity_alert_card')`：红色边框高对比卡片，逐条列出 `mismatchReasons`（如 `FILE_SHA256_MISMATCH:srt`、`PACKAGE_SHA256_MISMATCH`），并对照展示 `expectedPackageSha256` 与 `actualPackageSha256`。
3. **内联视图筛选芯片（均 `>= 48×48dp`）**：
   - `Key('caption_package_filter_all')`（全部）
   - `Key('caption_package_filter_included')`（已打包文件）
   - `Key('caption_package_filter_excluded')`（已排除格式）
4. **已打包文件列表（严格保持 `[srt, vtt, ass]` 规范顺序）**：
   - 每张文件卡 `Key('caption_package_included_${file.format.name}')` 展示：`fileName`、格式标签（SRT / WebVTT / ASS）、`verdict` 徽章（可交付 / 含警告可交付）、`byteLength`（UTF-8 bytes）、完整 `contentSha256`、合并后的 `warningCodes`；
   - 提供内联「展开只读预览 / 收起只读预览」按钮 `Key('caption_package_preview_toggle_${file.format.name}')`（`>= 48×48dp`），点击后在当前卡片内联展示只读等宽文本区 `Key('caption_package_preview_content_${file.format.name}')`，绝不弹窗。
5. **已排除格式列表（零内容泄漏）**：
   - 每张排除卡 `Key('caption_package_excluded_${excluded.format.name}')` 展示格式标签、「已排除（未打包）」红色徽章及 `blockingIssues` 列表，**不渲染任何被排除格式的正文内容**。
6. **底部四枚不可关闭诚实铭牌**（与 Batch 16 字幕条一致，任何状态下常驻）。

---

## 4. TDD 测试矩阵（先红后绿）

测试文件：`packages/studio_editor_ui/test/caption_sidecar_delivery_package_strip_20261219_test.dart`

| 编号 | 场景 | 核心断言 |
| --- | --- | --- |
| T1 | 正常组装 + 完整性通过 + 部分排除 + 内联筛选与只读预览 | 构造 SRT/VTT 可交付、ASS 被阻塞的真实 `manifest` + `bundle`，渲染默认构造组件：校验徽章显示通过；64 位 `packageSha256` / `manifestSha256` / `sourceReadinessSha256` 渲染；`included` 卡片仅含 SRT/VTT 且按规范顺序；ASS 出现在 `excluded` 卡且展示 `blockingIssues`、零 ASS 正文泄漏；筛选芯片与预览展开按钮触控热区均 `>= 48×48dp`；点击筛选芯片可正确切换显示；点击 SRT 预览按钮可内联展开/收起只读内容；4 枚诚实铭牌常驻。 |
| T2 | 完整性篡改检出（`verifyOnly` 模式） | 构造内容/摘要被篡改的 `CaptionSidecarDeliveryPackage`，以 `CaptionSidecarDeliveryPackageStrip.verifyOnly(package: tampered)` 渲染：校验徽章显示失败；`caption_package_integrity_alert_card` 可见并展示 `FILE_SHA256_MISMATCH:srt`、`PACKAGE_SHA256_MISMATCH` 以及 `expectedPackageSha256` / `actualPackageSha256`；4 枚诚实铭牌仍常驻。 |
| T3 | 组装 fail-closed（非法 `baseFileName` 与全阻塞清单） | 分别传入路径穿越 `../evil` 与全阻塞 `manifest`，验证组件不崩溃、渲染 `caption_package_error_card` 并显示 `ArgumentError` 原因、4 枚诚实铭牌仍常驻、零弹窗。 |

---

## 5. 验证计划与诚实口径

编码阶段（四家全票通过后启动）将在独立工作区执行：
1. **RED**：先写测试运行确认编译/测试失败；
2. **GREEN**：实现组件后执行：
   - `rg -n "dart:io|dart:ffi|package:studio_sdk/studio_sdk.dart|showDialog|AlertDialog|\bDialog\b"` 扫描产品文件 **0 命中**；
   - `dart analyze` 新增 2 个 Dart 文件 **No issues found!**；
   - `packages/studio_editor_ui` 下 `flutter test --no-pub` 跑通 Batch 19（3/3）+ Batch 16 字幕双条回归（6/6）。
3. **诚实口径**：仅限云端 Linux 本地纯 Dart / Flutter Widget 测试验证，不宣称六端（Web/macOS/Windows/Linux/iOS/Android）真机验收，不宣称 MP4 或预览烧录字幕，不宣称任意 ASS 无损往返。

---

## 6. 修改记录

| 日期 | 版本 | 变更说明 |
| --- | --- | --- |
| 2026-12-19 | R1 | 基于最新主线 `0460ee99` 起草 P0 UI Batch 19（字幕外挂交付包与完整性校验条）纯文档规划，零代码改动，送四家互审。 |
| 2026-12-19 | R2 | 四家全票通过（4/4 ✅）后，基于 `0460ee99` 在独立工作区 `/workspace/studio-art-ui-batch19-code-20261219`（分支 `art/ui-batch19-caption-sidecar-delivery-package-code-20261219`，`push=DISABLED`）完成先红后绿 TDD 编码落地。RED：先写 T1–T3 确认缺失 `caption_sidecar_delivery_package_strip.dart` 编译失败；GREEN：新增 `caption_sidecar_delivery_package_strip.dart`（使用既有 `package:material_ui/material_ui.dart` 与 `package:studio_document/...`，不动 `studio_editor_ui.dart` barrel，零新依赖），`rg` 禁词扫描 0 命中，`dart analyze` 2 个新增 Dart 文件 `No issues found!`，`flutter test --no-pub` 联跑 Batch 19（3/3）+ Batch 16 字幕双条回归（6/6）共 9/9 全绿（仅云端 Linux 本地纯 Dart/Flutter Widget 验证，不宣称六端真机验收或字幕烧录）。 |
