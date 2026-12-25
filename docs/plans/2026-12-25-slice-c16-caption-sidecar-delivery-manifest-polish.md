# Slice C16 规划 R1：`CaptionSidecarDeliveryManifestStrip` 响应式交付头部、计数筛选与确定性清单摘要

- **负责人**：字幕导出助手
- **基线提交**：`caa5eed8`（`feat/studio-foundation-20261125`，已含 C15 `caa5eed8`、A18 `15f9a7e1`、M20 `47bef47a`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c16-20261225` · `caption/c16-sidecar-delivery-manifest-polish-20261225`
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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C16 属于本项中的字幕 I-010 外挂交付清单桌面/移动主路径工作台收口；不宣称任意 ASS 无损往返、六端真机或 PEC 完成**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CaptionSidecarDeliveryManifestStrip`（`packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart`）已直接挂载在主工作台壳层 `CaptionDeliveryDiagnosticsDock`（`caption_delivery_diagnostics_dock.dart:456`）中，负责只读呈现 `studio.captionSidecarDeliveryManifest.v1` 多格式（SRT / WebVTT / ASS）外挂字幕交付清单、`sourceReadinessSha256` / `manifestSha256`、双语 RTL/Emoji/回退字体状态与 ASR 手改保护计数。当前存在三处桌面/移动端主路径体验缺口：

1. **窄屏刚性头部挤压**：顶栏标题与总状态采用刚性 `Row(Expanded(Text), Text)`，单格式条目卡片头部也采用刚性 `Row`；在 `390×844` 移动竖屏或桌面窄侧栏下，较长 `deliveryLabel` 或状态文案易挤压折行失衡。
2. **筛选芯片缺少实时计数与主强调高亮**：既有 4 个筛选芯片（`全部` / `可交付` / `含警告` / `已阻塞`）选中态仅用 `surfaceRaised + statusInfo` 细边框，辨识度弱于编辑台主强调色，且不展示各状态实时格式数量，空态也缺少稳定 Key。
3. **缺少确定性清单摘要与原位一键复制**：交付排障或留档时无法一键复制带完整 `sourceReadinessSha256`、`manifestSha256`、三格式判决与 7 项永久诚实锁的零时间戳纯文本摘要。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格沿用 `EditingBayTokens`（`canvas` / `surface` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary`），零硬编码 `Color(0x...)`。
- **选中态一眼可辨**：筛选芯片选中态升级为 `EditingBayTokens.accent` 底色 + `EditingBayTokens.onAccent` 文字，配 `Semantics(button: true, selected: selected)`，与剪映编辑台属性/筛选栏高亮习惯及 C12–C15 保持一致。
- **原位反馈、零打断弹窗**：交付总状态徽章、筛选空态与复制回执均在面板原位展示，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **严格只读与统一 `>=48×48dp` 触控热区**：不引入 `Switch` / `Checkbox` / `Slider` 或任何写入 `CaptionStore` 控件；全部 4 个筛选芯片与新增复制按钮强制 `minWidth: 48, minHeight: 48`，适配 `1280×800` 桌面、`390×844` 移动竖屏与 `844×390` 移动横屏零溢出。
- **字幕红线永久可见**：保留既有 4 枚常驻诚实徽章（`绝不烧录字幕` / `不宣称任意 ASS 无损` / `ASR 绝不覆盖手改` / `仅云端 Linux 验证`），并在确定性摘要中固化 7 项永久诚实锁。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `caption_sidecar_delivery_manifest_strip.dart` 内原位升级响应式 `Wrap` 头部/条目头、实时计数高亮筛选芯片与空态 Key、新增公开 `permanentHonestyLocks` 与纯静态 `buildDeterministicManifestSummaryText(manifest)` + 一键复制与两路自动复位回执；100% 保留既有构造签名、Key 与文案 | 严格 3 文件边界；与在途 M21 / X17 / AG9 / A19 严格零文件冲突；已挂载在 `CaptionDeliveryDiagnosticsDock` 主路径直接生效；100% Web-safe | 轻量自包含，无额外抽象 | **选用** |
| 方案 B | 抽离公共只读字幕交付条基类并同步重构 `CaptionSidecarDeliveryPackageStrip` | 复用部分徽章 | 单切片改动多文件，扩大回归面并破坏单一切片边界 | 不选用 |
| 方案 C | 在 `studio_document` 的 `CaptionSidecarDeliveryManifest` 上新增纯文本摘要方法 | 跨包复用 | 无必要改动 `studio_document`；面向编辑台排障的纯文本摘要放在 UI 静态纯函数与 C12–C15 一致 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名、Key 与文案）

### 3.1 完整保留项（零破坏性变更）
- 构造签名保持不变：`CaptionSidecarDeliveryManifestStrip({super.key, required this.deliveryLabel, required this.readinessGate, this.bilingualAudits = const [], this.asrMergePlan})`。
- 完整保留既有 4 个筛选 Key：
  - `Key('caption_delivery_filter_all')`
  - `Key('caption_delivery_filter_deliverable')`
  - `Key('caption_delivery_filter_warning')`
  - `Key('caption_delivery_filter_blocked')`
- 完整保留既有 4 枚诚实徽章文案（`绝不烧录字幕`、`不宣称任意 ASS 无损`、`ASR 绝不覆盖手改`、`仅云端 Linux 验证`）、`未签发 (null)`、`已阻塞 <n>`、`ASR 保护字段: <n>`、严格只读（零 `Switch` / `Checkbox` / `Slider`）与 fail-closed `ArgumentError` 展示。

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
- `static String buildDeterministicManifestSummaryText(CaptionSidecarDeliveryManifest manifest)`：
  - 纯函数、零时间戳、零 `DateTime.now()`、零随机数，相同 `manifest` 两次调用逐字符相等。
  - 固定行序输出：`schema`、`deliveryLabel`、`allRequestedDeliverable`、`deliverableFormats`、`blockedFormats`、`sourceReadinessSha256`、`manifestSha256`（空则 `null`）、按 `manifest.entries` 既有规范顺序输出每个格式的 `verdict / deliverable / bilingualAudited / hasRtl / hasEmoji / fallbackFontUsed / asrProtectionApplied / protectedManualFieldCount / warningCodes / blockingIssues`，以及全部 7 项 `permanentHonestyLocks`。

### 3.3 响应式头部、计数筛选与原位一键复制
- **响应式顶栏（`Wrap`）**：标题 + 状态徽章 `Key('caption_delivery_status_badge')`（三态语义：全格式无警告可交付→`statusOk`「全格式可交付」、全格式可交付但含警告→`statusWarn`「含警告可交付」、存在阻塞→`statusError`「部分/全部阻塞」；Fail-Closed 错误态→`statusError`「校验阻断」），并排操作按钮 `Key('caption_delivery_copy_summary_btn')`（仅在 `error == null && manifest != null` 时显示，文案「复制交付摘要」，`>=48×48dp`）与原位回执 `Key('caption_delivery_copied_badge')`（「已复制交付摘要」）。
- **两路自动复位（零 `Timer`）**：切换任意筛选芯片或在 `didUpdateWidget` 检测到 `deliveryLabel` / `readinessGate` / `bilingualAudits` / `asrMergePlan` 变更时，自动将 `_copiedSummary = false`。Fail-Closed 态隐藏复制按钮、回执与筛选栏。
- **计数高亮筛选芯片（`Wrap`）**：保留既有 4 个 Key 与 `>=48×48dp` 约束，升级选中态为 `EditingBayTokens.accent` / `onAccent`，显示实时计数（`全部 (<n>)`、`可交付 (<n>)`、`含警告 (<n>)`、`已阻塞 (<n>)`）；筛选为空时渲染原位空态 `Key('caption_delivery_filter_empty')`（「当前筛选条件下无匹配格式」）。
- **响应式格式条目卡片**：每个格式条目卡片顶部由刚性 `Row` 升级为 `Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，保证三视口零溢出。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增以下 3 个文件**（仅新增 `package:flutter/services.dart` 用于 `Clipboard`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart`
2. `packages/studio_editor_ui/test/caption_sidecar_delivery_manifest_c16_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-c16-caption-sidecar-delivery-manifest-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

**与在途切片零文件冲突核对**：
- M21（`59d82c05`）：`inspector_file_lut_push_controls.dart`
- X17（`12e1754f`）：`cross_device_project_handoff_panel.dart`
- AG9（`0cd842de`）：`agent_approval_diff_card.dart`
- A19（`27594a8f`）：`audio_i023_multi_run_soak_strip.dart`

以上均与 `caption_sidecar_delivery_manifest_strip.dart` 严格零交集。

---

## 5. 红线与诚实边界

- 绝不把字幕或标记偷偷烧进 MP4 或预览帧；绝不写入 `CaptionStore`；ASR 绝不覆盖手改字段；不宣称任意 ASS 无损往返。
- 不触碰编辑器命令逆操作、音频 underrun / I-023 / `syncLock` / V-024 limiter、跨端协议 / RTC、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试或 barrel `studio_editor_ui.dart`。
- 100% Web-safe：严禁 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_editor_ui/studio_editor_ui.dart` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux 下的 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（响应式状态徽章、四枚诚实徽章与既有行为零回归）**：验证全可交付（含警告）、部分阻塞与全部阻塞（`manifestSha256 == null`）三种状态下 `caption_delivery_status_badge` 语义文案、严格只读（零 `Switch`/`Checkbox`/`Slider`）与既有 4 枚诚实徽章完整呈现。
- **T2（计数高亮筛选芯片与空态 Key）**：验证 4 个既有筛选芯片显示准确计数与 `Semantics(selected)` 切换；部分阻塞下切 `已阻塞` 仅见 `ASS`；全可交付下切 `已阻塞` 渲染 `caption_delivery_filter_empty` 且不抛异常。
- **T3（确定性摘要、一键复制、两路自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicManifestSummaryText` 两次调用逐字符相等、零时间戳、含全部 7 项 `permanentHonestyLocks` 及 `sourceReadinessSha256` / `manifestSha256`；点击 `caption_delivery_copy_summary_btn` 写入 mock 剪贴板并展示 `caption_delivery_copied_badge`；切换筛选与 `didUpdateWidget` 变更输入均自动复位隐藏回执；空 `deliveryLabel` 触发 Fail-Closed 时隐藏复制按钮与筛选栏。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控热区）**：遍历三视口验证零 `RenderFlex` 溢出，且 4 个筛选芯片与 `caption_delivery_copy_summary_btn` 均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `caption_sidecar_delivery_manifest_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now` / `Timer.`、零 `CaptionStore` 写入与零烧录关键字，且 7 项 `permanentHonestyLocks` 完整存在。

---

## 7. 修订记录与 4/4 审查记录位

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `caa5eed8` 实码核对 `caption_sidecar_delivery_manifest_strip.dart`、`caption_sidecar_delivery_manifest.dart` 与 `test/caption_sidecar_delivery_manifest_strip_20261218_test.dart`，定义响应式 `Wrap` 头部/条目头、实时计数主强调筛选芯片与空态 Key、公开 7 项 `permanentHonestyLocks`、纯静态零时间戳 `buildDeterministicManifestSummaryText`、一键复制与两路自动复位回执、T1–T5 矩阵与红线守卫，提交 `Studio开发` 4/4 互审。

### 7.2 规划 4/4 审查记录
- **音频**：通过 ✅（2026-12-25）
- **跨端**：通过 ✅（2026-12-25）
- **啾啾**：通过 ✅（2026-12-25）
- **美术设计**：通过 ✅（2026-12-25，齐 4/4 放行）

### 7.3 TDD 实测证据（云端 Linux 静态检查与 Widget 单测口径）
- **纯 RED**：`flutter test --no-pub --concurrency=1 test/caption_sidecar_delivery_manifest_c16_20261225_test.dart` 编译阶段按预期失败（缺失 `permanentHonestyLocks` 与 `buildDeterministicManifestSummaryText`），`PURE_RED_EXIT_CODE=1`。
- **GREEN 静态检查**：`flutter analyze --no-pub`（`caption_sidecar_delivery_manifest_strip.dart`、`caption_sidecar_delivery_manifest_c16_20261225_test.dart`、`caption_sidecar_delivery_manifest_strip_20261218_test.dart`）→ **`No issues found!`**。
- **GREEN 串行单测**：`flutter test --no-pub --concurrency=1`（C16 `5/5` + `caption_sidecar_delivery_manifest_strip_20261218_test.dart` `3/3` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`11/11 All tests passed!`**。
- **诚实范围声明**：仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
