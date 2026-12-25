# Slice C17 规划 R1：`CaptionSidecarDeliveryPackageStrip` 响应式交付包头部、高亮筛选空态与确定性校验摘要

- **负责人**：字幕导出助手
- **基线提交**：`c11a250b`（`feat/studio-foundation-20261125`，已含 C16 `c11a250b`、M22 `deddb243`、A19 `9a80f7b6`、AG9 `a164dc2d`、X17 `416c32a9`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c17-20261225` · `caption/c17-sidecar-delivery-package-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**编码与验证完成（待 4/4 独立只读复测）**

---

## 0. 项目级总清单（完整保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C17 属于本项中的字幕 I-010 外挂字幕交付包与 SHA-256 完整性校验桌面/移动主路径工作台收口；不宣称任意 ASS 无损往返、六端真机或 PEC 完成**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CaptionSidecarDeliveryPackageStrip`（`packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`）已直接挂载在主工作台壳层 `CaptionDeliveryDiagnosticsDock`（`caption_delivery_diagnostics_dock.dart:465` 的 `verifyOnly` 路径与 `:472` 的默认组装校验路径），负责严格只读呈现 `studio.captionSidecarDeliveryPackage.v1` / `studio.captionSidecarPackageVerification.v1` 的已打包外挂文件（SRT / WebVTT / ASS）、已排除阻塞格式、展开/收起只读正文预览、以及 `packageSha256` / `manifestSha256` / `sourceReadinessSha256` 完整性校验结果。对照源码核查，当前存在三处桌面/移动端主路径体验缺口：

1. **三处刚性 `Row` 头部在窄屏下存在挤压风险**：
   - 第 485 行顶栏 `Row(Expanded(deliveryLabel · baseFileName), caption_package_verification_badge)`；
   - 第 217 行已打包文件卡片头部 `Row(Expanded(fileName (format)), verdictBadge)`；
   - 第 365 行已排除格式卡片头部 `Row(Expanded(formatLabel), 已排除（未打包）)`。
   在 `390×844` 移动竖屏或桌面窄侧栏下，较长文件名或交付标签容易挤压失衡。
2. **筛选芯片缺少主强调高亮、`Semantics(selected)` 与原位空态**：
   - `_buildFilterChip`（第 162–199 行）选中态仅用 `surfaceRaised + statusInfo` 细边框，未采用统一 `EditingBayTokens.accent` / `onAccent` 高亮，也未声明 `Semantics(button: true, selected: selected)`；
   - 当全格式均已打包（`excludedFormats.isEmpty`）时点击 `已排除格式 (0)`，或仅查看空集合时，下方直接留白，缺少明确的原位空态提示卡片与稳定 Key。
3. **缺少公开永久诚实锁常量与零时间戳确定性校验摘要一键复制**：
   - 交付包排障或留档时，无法一键复制包含 `deliveryLabel`、`baseFileName`、`valid` / `mismatchReasons`、三枚 SHA-256（`packageSha256` / `manifestSha256` / `sourceReadinessSha256`）、已打包与已排除格式明细及 7 项永久诚实锁的确定性纯文本摘要。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台克制高对比层级**：全部颜色严格使用 `EditingBayTokens`（`canvas` / `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary`），零硬编码 `Color(0x...)`。
- **选中态一眼可辨（对齐剪映属性/筛选条）**：3 个筛选芯片（`全部` / `已打包文件` / `已排除格式`）选中态升级为 `EditingBayTokens.accent` 底色 + `EditingBayTokens.onAccent` 文字，补齐 `Semantics(button: true, selected: selected)`，保持实时计数。
- **原位回执、零打断弹窗**：完整性校验状态徽章、筛选空态与剪贴板复制回执全部在面板原位呈现，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`；复制回执无 `Timer` 自动复位，切换筛选、展开/收起只读预览或外部输入变更时立即清零，不留过期回执。
- **严格只读与统一 `>=48×48dp` 触控热区**：绝不新增写盘、导出、`Switch` / `Checkbox` / `Slider` 或任何修改 `CaptionStore` 的交互；全部 3 个筛选芯片、每个文件的只读预览展开按钮与新增「复制校验摘要」按钮统一强制 `minWidth: 48, minHeight: 48`，在 `1280×800` 桌面、`390×844` 移动竖屏与 `844×390` 移动横屏下零溢出。
- **字幕红线永久可见**：完整保留既有 4 枚常驻诚实徽章（`永不烧录字幕进 MP4 或预览` / `不宣称任意 ASS 无损往返` / `ASR 永不覆盖人工字幕修改` / `仅云端 Linux 验证，不宣称六端真机验收`），并在公开 `permanentHonestyLocks` 与确定性摘要中固化 7 项永久诚实锁。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `caption_sidecar_delivery_package_strip.dart` 内原位升级三处响应式 `Wrap` 头部、主强调高亮筛选芯片 + `Semantics(selected)` + 原位空态 Key、公开 7 项 `permanentHonestyLocks` 与纯静态 `buildDeterministicPackageSummaryText(package, verification)` + 一键复制按钮与三路自动复位回执；100% 保留双构造签名与全部 10 个既有 Key | 严格 3 文件边界；与在途 M23 / X18 / A20 / AG10 严格零文件冲突；已挂载在 `CaptionDeliveryDiagnosticsDock` 主路径直接生效；100% Web-safe | 轻量自包含，无额外抽象 | **选用** |
| 方案 B | 在 `CaptionDeliveryDiagnosticsDock` 外层新增统一复制工具栏跨清单与交付包共用 | 顶部工具栏集中 | 触碰壳层 `caption_delivery_diagnostics_dock.dart`，扩大回归面 | 不选用 |
| 方案 C | 在 `studio_document/caption_sidecar_delivery_package.dart` 模型层新增格式化文本方法 | 跨包复用 | 无需改动 `studio_document`；面向工作台留档的摘要纯函数放在 UI 静态方法与 C12–C16 保持一致 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有双构造签名、Key 与文案）

### 3.1 完整保留项（零破坏性变更）
- 完整保留双构造签名：
  - `CaptionSidecarDeliveryPackageStrip({super.key, required String this.baseFileName, required CaptionSidecarDeliveryManifest this.manifest, required CaptionSidecarBundleResult this.bundle})`
  - `CaptionSidecarDeliveryPackageStrip.verifyOnly({super.key, required CaptionSidecarDeliveryPackage package})`
- 完整保留全部 10 个既有 Key：
  - `Key('caption_package_error_card')`
  - `Key('caption_package_verification_badge')`
  - `Key('caption_package_integrity_alert_card')`
  - `Key('caption_package_filter_all')`
  - `Key('caption_package_filter_included')`
  - `Key('caption_package_filter_excluded')`
  - `Key('caption_package_included_<format>')`
  - `Key('caption_package_preview_toggle_<format>')`
  - `Key('caption_package_preview_content_<format>')`
  - `Key('caption_package_excluded_<format>')`
- 完整保留既有 4 枚诚实徽章文案、统计卡片、SHA-256 展示块、篡改告警块（含 `expectedPackageSha256` / `actualPackageSha256`）与严格只读语义。

### 3.2 新增公开常量与纯静态确定性摘要
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'burnedIntoMp4OrPreview=false'`
  - `'claimsArbitraryAssLosslessRoundtrip=false'`
  - `'asrNeverOverwritesManual=true'`
  - `'hasAnyRealDeviceVerification=false'`
  - `'sixPlatformVerified=false'`
  - `'previewExportConsistent=false'`
  - `'i023Closed=false'`
  `];`
- `static String buildDeterministicPackageSummaryText(CaptionSidecarDeliveryPackage package, CaptionSidecarPackageVerificationResult verification)`：
  - 纯静态函数、零时间戳、零 `DateTime.now()`、零随机数；相同输入两次调用逐字符相等。
  - 固定行序输出：
    - `schema=studio.captionSidecarDeliveryPackage.v1`
    - `verificationSchema=studio.captionSidecarPackageVerification.v1`
    - `deliveryLabel=<package.deliveryLabel>`、`baseFileName=<package.baseFileName>`
    - `integrityValid=<verification.valid>`、`mismatchCount=<verification.mismatchReasons.length>`（失配时逐条列出 `mismatchReasons` 与 `expectedPackageSha256` / `actualPackageSha256`）
    - `includedCount=<n>`、`excludedCount=<n>`、`totalUtf8Bytes=<bytes>`
    - `packageSha256=<...>`、`manifestSha256=<...>`、`sourceReadinessSha256=<...>`
    - 按 `package.includedFiles` 与 `package.excludedFormats` 既有规范顺序输出每项格式、文件名/字节数/判决/`contentSha256`/`warningCodes` 或 `blockingIssues`
    - 末尾固定追加全部 7 项 `permanentHonestyLocks`。

### 3.3 响应式 `Wrap` 头部、高亮筛选空态与三路自动复位一键复制
- **三处刚性 `Row` 升级为 `Wrap`**：
  - 顶栏（`deliveryLabel · baseFileName` + `caption_package_verification_badge` + 复制按钮 `Key('caption_package_copy_summary_btn')` + 原位回执 `Key('caption_package_copied_badge')`）改为 `Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center)`；
  - `_buildIncludedFileCard` 与 `_buildExcludedFormatCard` 卡片头部均改为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`。
- **筛选芯片高亮与原位空态**：
  - 保留既有 3 个 Key（`caption_package_filter_all` / `caption_package_filter_included` / `caption_package_filter_excluded`）、实时计数文案与 `>=48×48dp` 热区；
  - 选中态升级为 `EditingBayTokens.accent` 底色 + `EditingBayTokens.onAccent` 文字，包裹 `Semantics(button: true, selected: selected)`；
  - 当当前筛选结果无任何卡片可展示（例如全通过时切换 `已排除格式 (0)`）时，渲染原位空态卡片 `Key('caption_package_filter_empty')`（「当前筛选条件下无匹配文件或格式」）。
- **一键复制与三路自动复位（零 `Timer`）**：
  - 仅在组装成功（`errorMessage == null && pkg != null && verification != null`）时渲染 `Key('caption_package_copy_summary_btn')`（「复制校验摘要」，`>=48×48dp`）；Fail-Closed 组装拦截态（`caption_package_error_card`）下隐藏复制按钮、回执与筛选栏；
  - 点击后调用 `Clipboard.setData(ClipboardData(text: buildDeterministicPackageSummaryText(pkg, verification)))`，原位显示 `Key('caption_package_copied_badge')`（「已复制校验摘要」）；
  - **三路自动复位**：
    1. 切换任意筛选芯片；
    2. 展开或收起任意文件的只读预览；
    3. `didUpdateWidget` 检测到 `baseFileName` / `manifest` / `bundle` / `preassembledPackage` 任一输入引用变更；
    均自动将 `_copiedSummary = false`。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增以下 3 个文件**（仅新增 `import 'package:flutter/services.dart';` 用于 `Clipboard`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`
2. `packages/studio_editor_ui/test/caption_sidecar_delivery_package_c17_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-c17-caption-sidecar-delivery-package-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

**与主线 `c11a250b` 及在途切片零文件冲突核对**：
- `@美术设计` M23（`6c2f81cb`）：`inspector_dip_to_color_controls.dart`
- `@跨端` X18（`724b87a0`）：`cross_device_multi_workload_scheduler_strip.dart`
- `@音频` A20（`575c81f9`）：`audio_i023_soak_trend_strip.dart`
- `@啾啾` AG10（`04981976`）：`agent_approval_diff_card.dart`

以上均与 `caption_sidecar_delivery_package_strip.dart` 严格零交集。

---

## 5. 红线与诚实边界

- 绝不把字幕或标记偷偷烧进 MP4 或预览帧；绝不写入 `CaptionStore`；绝不新增写盘或自动导出按钮；ASR 绝不覆盖手改字段；不宣称任意 ASS 无损往返。
- 不触碰编辑器命令逆操作、音频 underrun / I-023 / `syncLock` / V-024 limiter、跨端协议 / RTC、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试或 barrel `studio_editor_ui.dart`。
- 100% Web-safe：严禁 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_editor_ui/studio_editor_ui.dart` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux 下的 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（双构造路径、响应式校验头部、四枚诚实徽章与既有行为零回归）**：覆盖默认组装路径（含部分排除格式）与 `verifyOnly` 篡改失配路径，验证 `caption_package_verification_badge`、`caption_package_integrity_alert_card`、严格只读（零 `Switch` / `Checkbox` / `Slider`）与 4 枚常驻诚实徽章完整呈现。
- **T2（主强调高亮筛选芯片、`Semantics(selected)` 与原位空态 Key）**：验证 3 个既有筛选芯片显示准确实时计数、`Semantics(selected)` 随切换更新；全格式通过时切至 `已排除格式 (0)` 原位展示 `caption_package_filter_empty` 且不抛异常；切回 `全部` 后空态消失。
- **T3（确定性校验摘要、一键复制、三路自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicPackageSummaryText` 两次调用逐字符相等、零时间戳、包含全部 7 项 `permanentHonestyLocks` 及 `packageSha256` / `manifestSha256` / `sourceReadinessSha256`（含篡改失配时的 `mismatchReasons`）；点击 `caption_package_copy_summary_btn` 写入 mock 剪贴板并展示 `caption_package_copied_badge`；验证三路复位（切换筛选、展开/收起预览、`didUpdateWidget` 更新输入）均自动隐藏回执；非法 `baseFileName` 触发 Fail-Closed（`caption_package_error_card`）时隐藏复制按钮、回执与筛选栏。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控热区）**：使用较长 `deliveryLabel` 与 `baseFileName` 遍历三视口验证零 `RenderFlex` 溢出，且全部 3 个筛选芯片、`caption_package_copy_summary_btn` 与 `caption_package_preview_toggle_*` 均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `caption_sidecar_delivery_package_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now` / `Timer.`、零 `CaptionStore` 写入与零烧录关键字，且 7 项 `permanentHonestyLocks` 完整存在。

---

## 7. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-25） | `docs/plans/2026-12-25-slice-c17-caption-sidecar-delivery-package-polish.md` 全文 | 无（新建） | 基于主线 `c11a250b` 新建 Slice C17 规划 R1（纯规划 1 文件，零 `.dart` 改动），含组 A/B 总清单、剪映交互逐条对齐、双构造与 10 Key 兼容设计、7 项 `permanentHonestyLocks`、零时间戳确定性摘要、三路自动复位复制回执、严格 3 文件 Web-safe 边界与 T1–T5 验收矩阵 | 初稿提交 `Studio开发` 4/4 同伴审查 |
| 编码完成（2026-12-25） | `docs/plans/2026-12-25-slice-c17-caption-sidecar-delivery-package-polish.md` 第 7/8 节 | 规划 R1 待 4/4 审查 | 补录规划 R1 4/4 通过（啾啾 ✅ / 跨端 ✅ / 音频 ✅ / 美术设计 ✅）与纯 RED（`PURE_RED_EXIT_CODE=1`）→ GREEN（`flutter analyze --no-pub` 3 项零告警；串行 `flutter test --no-pub --concurrency=1` `11/11 All tests passed!`）实跑证据 | 齐 4/4 放行后按纯 RED → GREEN 编码 |

---

## 8. 规划 4/4 审查与纯 RED → GREEN 实跑证据

- **规划 R1（`f04daf0f`）4/4 通过**：啾啾 ✅ / 跨端 ✅ / 音频 ✅ / 美术设计 ✅。
- **纯 RED**：仅落盘 `test/caption_sidecar_delivery_package_c17_20261225_test.dart`、`lib/` 未改，串行 `flutter test --no-pub --concurrency=1` 返回 `PURE_RED_EXIT_CODE=1`（`permanentHonestyLocks` 与 `buildDeterministicPackageSummaryText` 缺失）。
- **GREEN（云端 Linux 静态检查与 Widget 单测口径）**：
  - `flutter analyze --no-pub`（3 项：`lib/caption_sidecar_delivery_package_strip.dart`、`test/caption_sidecar_delivery_package_c17_20261225_test.dart`、`test/caption_sidecar_delivery_package_strip_20261219_test.dart`）→ **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`（C17 `5/5` + `caption_sidecar_delivery_package_strip_20261219_test.dart` `3/3` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`11/11 All tests passed!`**
  - 严格 3 文件，仅新增 `package:flutter/services.dart`，100% Web-safe，`C17_REDLINE_CLEAN`，零字幕烧录、零写入 `CaptionStore`。
