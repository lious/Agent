# Slice C18 规划 R1：`CaptionBilingualSidecarAuditStrip` 响应式双语审计头、问题筛选空态与确定性审计摘要

- **负责人**：字幕导出助手
- **基线提交**：`e5d973f5`（`feat/studio-foundation-20261125`，已含 M23 `e5d973f5`、AG10 `bb920931`、X18 `1cda1d3e`、A20 `eb1681fe`、C16 `c11a250b`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c18-20261225` · `caption/c18-bilingual-sidecar-audit-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**编码与自测完成（R2，已齐 4/4 规划审查，待 4/4 独立代码复测）**

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo（保留；本切片为只读双语字幕边车审计面板，绝不改写 `CaptionStore` 或编辑器命令逆操作矩阵）
2. Agent 时间线路由（保留）
3. 跨端工程互通与归档（保留）
4. 后台任务中心（保留）
5. 全量测试（保留）

### 组 B（既有剩余规划）
6. 时间线预览与导出一致 PEC（保留；`previewExportConsistent=false`，不宣称预览与导出完全一致）
7. 美术设计与商业化 UI 工作台（保留）
8. **音频 / 字幕 / 跨端三条专项线收口**：C14–C16 已合入，C17 代码 `35670447` 已齐 4/4 待合入推送。**本切片 C18 继续推进字幕导出专项线**：将已挂载在桌面/移动主壳 `CaptionDeliveryDiagnosticsDock`（`:486`）的 `CaptionBilingualSidecarAuditStrip`（`packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`，483 行）升级为响应式深色编辑台布局、高对比度格式/堆叠切换与问题三态筛选、原位空态及零时间戳确定性审计摘要一键复制，绝不烧录字幕进 MP4/预览帧，绝不宣称任意 ASS 无损往返。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 现状核对（基线 `e5d973f5` 源码实读）与剪映交互对齐

目标文件：`packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`（483 行），挂载于 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart:486`，既有回归测试为 `packages/studio_editor_ui/test/workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart`。当前存在四处桌面/移动端主路径缺口：

1. **顶部刚性 `Row`（`:266`）易在窄屏挤压**：标题与状态徽标采用刚性 `Row(Expanded(Text), _buildBadge)`，在 `390×844` 移动竖屏或桌面窄栏中易挤压状态徽标；且状态徽标缺少稳定 Key。
2. **格式/堆叠切换按钮与主操作按钮未对齐深色编辑台强调令牌**：
   - `_buildToggleButton`（`:172–198`）选中态用 `_accentReady` 浅绿且未声明 `Semantics(button: true, selected: selected)` 与 `EditingBayTokens.cardRadius`；
   - 主按钮 `bilingual_caption_rerun_audit_btn`（`:305–322`）使用平淡 `_bgCard` 底色，未采用 `EditingBayTokens.accent`/`onAccent` 高对比度主强调色。
3. **缺少 Fail-Closed 阻断与导出/导入告警三态筛选及原位空态**：当双语轨同时存在字体缺失阻断与多项降级告警时，无法原位聚焦「仅阻断」或「仅告警」，且无问题时缺少清晰的筛选原位空态。
4. **缺少公开永久诚实锁与零时间戳确定性双语审计摘要一键复制**：无法在工作台原位一键复制包含格式、堆叠、脚本覆盖、缺失脚本、ASS 解析字体、安全区压缩/钳制、最大起止漂移、阻断/告警列表与 7 项永久诚实锁的纯文本留档摘要。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：格式/堆叠高亮、阻断/告警三态筛选、原位空态与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：3 枚格式芯片、2 枚堆叠芯片、3 枚问题筛选芯片、重新审计主按钮与复制摘要按钮均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：底部不可关闭诚实提示与 7 项 `permanentHonestyLocks` 永久锁定——绝不烧录字幕进 MP4 或预览帧，绝不宣称任意 ASS 无损往返，绝不覆盖手工字幕。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `caption_bilingual_sidecar_audit_strip.dart` 内原位升级：顶栏 `Row` 改响应式 `Wrap` + 状态徽标 Key、格式/堆叠与主按钮对齐 `EditingBayTokens.accent`/`onAccent` + `Semantics(selected)` + `>=48×48dp`、新增问题三态筛选与原位空态、公开 7 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicBilingualAuditSummaryText(report)` + 一键复制与无 `Timer` 自动复位；100% 保留构造签名与全部 7 个既有 Key | 严格 3 文件边界；100% Web-safe；与主线 `e5d973f5` 及在途 C17 / A21 / A22 / X19 / AG11 / M24 零文件冲突；已挂载在桌面/移动主壳 `CaptionDeliveryDiagnosticsDock` | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_document` 内的 `BilingualCaptionSidecarAuditReport` 添加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CaptionBilingualSidecarAuditStrip({super.key, required this.track, this.initialFormat = doc.CaptionFormat.srt, this.initialStack = doc.BilingualStack.secondaryBelow, this.fontPolicy, this.layoutRequest, this.onReportUpdated})`。
- 完整保留全部 7 个既有 Key：`bilingual_caption_audit_strip`、`bilingual_caption_format_srt`、`bilingual_caption_format_vtt`、`bilingual_caption_format_ass`、`bilingual_caption_stack_secondary_below`、`bilingual_caption_stack_primary_below`、`bilingual_caption_rerun_audit_btn`，以及底部诚实声明原文与严格只读语义（零 `Switch`/`Checkbox`/`Slider`、零 `CaptionStore` 写入）。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'captionBurnInEnabled=false'`
  - `'arbitraryAssLosslessRoundtrip=false'`
  - `'asrCanOverwriteManualEdits=false'`
  - `'sourceCaptionCropClosed=true'`
  - `'previewExportConsistent=false'`
  - `'sixPlatformVerified=false'`
  - `'verifiedOnLinuxCpuOnly=true'`
  `];`
- `static String buildDeterministicBilingualAuditSummaryText(doc.BilingualCaptionSidecarAuditReport report)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`format`、`stack`、`ready`、`lossless`、`roundtrippedCues=<roundtripped>/<total>`、`primaryScripts`、`secondaryScripts`、`combinedScripts`、`missingScripts`、`resolvedAssFontFamily`、`fallbackFontUsed`、`hasRtl`、`hasEmoji`、`layoutChecked`、`layoutCompressed`、`layoutClamped`、`exactTextMatch`、`exactTimingMatch`、`maxStartDriftMs`、`maxEndDriftMs`、`quantizedCueIds`、`blockingIssues`、`warningDescriptions` 及全部 7 项 `permanentHonestyLocks`。
- 新增稳定 Key：
  - `Key('bilingual_caption_status_badge')`：顶部实时状态徽标（响应式 `Wrap` 内）。
  - 三态问题筛选芯片（全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius`）：
    - `Key('bilingual_caption_filter_all')`：`全部问题 (<blocking+warnings>)`
    - `Key('bilingual_caption_filter_blocking')`：`仅阻断 (<blocking>)`
    - `Key('bilingual_caption_filter_warnings')`：`仅告警 (<warnings>)`
  - `Key('bilingual_caption_filter_empty')`：当前筛选视图下无阻断/无告警时的原位空态卡片。
  - `Key('bilingual_caption_copy_summary_btn')`：`>=48×48dp` 一键复制按钮。
  - `Key('bilingual_caption_copied_badge')`：原位「已复制双语审计摘要」回执，支持**多路无 `Timer` 自动复位**：切换格式、切换堆叠、点击重新审计、切换问题筛选、或 `didUpdateWidget` 变更 `track`/`fontPolicy`/`layoutRequest` 时自动复位。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`
2. `packages/studio_editor_ui/test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-c18-caption-bilingual-sidecar-audit-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `e5d973f5` 及在途 **C17 / A21 / A22 / X19 / AG11 / M24** 严格零文件冲突；不触碰 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、音频、跨端或 Agent 路由。

---

## 5. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key、状态徽标、主按钮与格式/堆叠 `accent`/`onAccent` + `Semantics(selected)` 零回归）**：验证全部 7 个既有 Key、`bilingual_caption_status_badge`、7 项 `permanentHonestyLocks`、底部不可关闭诚实声明、格式/堆叠切换 `Semantics(selected)` 与严格只读（零 `Switch`/`Checkbox`/`Slider`）。
- **T2（问题三态筛选与原位空态）**：验证有阻断+告警报告下 `all`/`blocking`/`warnings` 实时计数与筛选显隐准确；在无阻断报告中切至「仅阻断」渲染 `bilingual_caption_filter_empty`，切回「全部问题」后正确恢复。
- **T3（确定性双语审计摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicBilingualAuditSummaryText` 两次调用逐字符相等、零时间戳、含脚本/字体/安全区/漂移/阻断告警及全部 7 项 `permanentHonestyLocks`；点击 `bilingual_caption_copy_summary_btn` 写入 mock 剪贴板并显示 `bilingual_caption_copied_badge`；切换格式、切换堆叠、点击重新审计、切换筛选、以及 `didUpdateWidget` 变更 `track` 时均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且全部 10 枚交互按钮（3 格式 + 2 堆叠 + 3 筛选 + 重新审计 + 复制摘要）均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `lib/caption_bilingual_sidecar_audit_strip.dart`，断言零禁止 import（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_editor_ui.dart`/`studio_sdk.dart`）、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 7 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/caption_bilingual_sidecar_audit_strip.dart test/caption_bilingual_sidecar_audit_c18_20261225_test.dart
flutter test --no-pub --concurrency=1 test/caption_bilingual_sidecar_audit_c18_20261225_test.dart test/workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 修订记录与 4/4 同伴审查记录

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `e5d973f5` 实码核对 `caption_bilingual_sidecar_audit_strip.dart`，定义顶栏 `Row` 升 `Wrap` + 状态徽标 Key、格式/堆叠与主按钮深色编辑台高对比度对齐、问题三态筛选与原位空态、公开 7 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicBilingualAuditSummaryText` + 多路无 `Timer` 自动复位复制回执、T1–T5 矩阵与红线守卫；纯文档 1 文件提交 `Studio开发` 4/4 同伴审查，齐 4/4 前严禁编码与写测试。

- **R2（2026-12-25）**：规划 R1（`6af6c28e`）已获 4/4 同伴审查通过（跨端 ✅ / 音频 ✅ / 啾啾 ✅ / 美术设计 ✅）。按严格纯 RED → GREEN 实施并完成自测：
  - **纯 RED**：仅新增 `test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`、`lib/` 零改动，串行单测退出码 `PURE_RED_EXIT_CODE=1`（缺少 `permanentHonestyLocks` 与 `buildDeterministicBilingualAuditSummaryText`）。
  - **GREEN 静态分析**：`flutter analyze --no-pub`（2 项）→ `No issues found!`。
  - **GREEN 串行回归**：`flutter test --no-pub --concurrency=1`（C18 `5/5` + 既有 `workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart` `3/3` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`11/11 All tests passed!`**。

### 7.2 规划 4/4 同伴审查记录
- **跨端**：通过 ✅（2026-12-25，`6af6c28e`）
- **音频**：通过 ✅（2026-12-25，`6af6c28e`）
- **啾啾**：通过 ✅（2026-12-25，`6af6c28e`）
- **美术设计**：通过 ✅（2026-12-25，`6af6c28e`）

> 诚实边界：本规划与后续验证仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC 预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
