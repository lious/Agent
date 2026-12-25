# Slice C9 规划 R1：`CaptionDeliveryDiagnosticsDock` 只读确定性 JSON 字幕交付与审计证据摘要内联查看与一键复制（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：字幕导出
- **基线**：`feat/studio-foundation-20261125` = **`30f9e7ee`**（已合入 C8 `a88bd7d9`、AG1 `24464f44`、M11 `d707a975`、A11 `30f9e7ee`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c9-20261225` · `caption/c9-delivery-evidence-json-summary-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`、1 个全新测试文件及本规划文档（共 **3 文件**），绝不触碰 `apps/studio_demo/`（`@跨端` X9）、`packages/studio_document/lib/local_admission.dart` 与 `packages/studio_editor_ui/lib/professional_nle_adapter.dart`（`@啾啾` AG2）、`packages/studio_editor_ui/lib/professional_workbench_panels.dart`、`packages/studio_editor_ui/lib/studio_editor_ui.dart`、`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`、`audio_diagnostics_dock.dart`、`proxy_prerender_workbench_bar.dart`、`schemas/project.schema.json`、`user_version=9`、`CaptionStore`，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `30f9e7ee`）

截至基线 `30f9e7ee`，I-010 字幕导出专项线已完成核心交互与检查器挂载闭环：
- C5–C7 完成了动态字幕样式预设与预览、字幕 QA 质检与一键自动修复、双语字幕与 SRT/VTT/ASS 外挂导出面板；
- C8（`a88bd7d9`）已将 C6 与 C7 默认折叠挂载至 `ProfessionalInspector`「动态字幕」页签；
- `CaptionDeliveryDiagnosticsDock`（`packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`）已承载 9 项外挂字幕交付与导入审计条（导出就绪门禁、外挂打包、交付清单、交付包校验、往返审计、双语外挂审计、导入诊断、导入合并、ASR 字段合并）。

但当前 `CaptionDeliveryDiagnosticsDock` 仍存在一个高频工程缺口：
1. 开发者或字幕质检人员在桌面/Web 工作台展开这 9 项外挂交付与审计条后，只能逐条肉眼查看，**无法一键查看或复制一份字节级确定性的只读 JSON 证据摘要**用于工单留档、复测比对或发布前核验；
2. 需要一个 100% Web-safe、零磁盘 I/O、零弹窗、默认折叠的内联 JSON 摘要查看与一键复制入口，在空产物与有产物两种状态下都诚实反映当前 9 条审计条的激活状态、真实计数与全部外挂字幕永久诚实锁（零烧录、不宣称任意 ASS 无损往返、不宣称整体预览与导出一致、仅限云端 Linux 本机验证）。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`**（仅新增 `dart:convert` 与 `package:flutter/services.dart` 两项 Flutter/Dart Web-safe 标准导入，保留全部既有类名、构造函数可选参数与既有 3 个静态 `Key`）：
   - **纯 Dart 确定性证据摘要构建器**：
     - 在 `CaptionDeliveryDiagnosticsDock` 上提供静态纯函数 `static Map<String, Object?> buildDeterministicEvidenceMap(CaptionDeliveryDiagnosticsData? data)` 与 `static String buildDeterministicEvidenceJson(CaptionDeliveryDiagnosticsData? data, {bool pretty = true})`，并在 `CaptionDeliveryDiagnosticsData` 上提供便捷委托 `toDeterministicEvidenceMap()` / `toDeterministicEvidenceJson({bool pretty = true})`；
     - 输出固定键序、无时间戳/随机数（严格零 `DateTime.now` / `Timer.`），包含：
       - `schema`: `'studio.caption.delivery.evidence.v1'`
       - `supportedStripCount`: `9`
       - `activeStripCount`: `0..9`（与 Dock 内 9 项渲染条件完全一致）
       - `hasAnyArtifact`: `bool`
       - `activeStrips`（9 项固定键布尔映射）：`exportReadinessGate`、`sidecarBundleExport`、`sidecarDeliveryManifest`、`sidecarDeliveryPackage`、`sidecarRoundtripAudit`、`bilingualSidecarAudit`、`sidecarImportDiagnostics`、`sidecarImportMerge`、`asrFieldMerge`
       - `counts`（纯确定性计数，绝不伪造）：
         - `bilingualAuditCount`: `d?.bilingualAudits.length ?? 0`
         - `asrExistingCueCount`: `d?.asrExistingCues?.length ?? 0`
         - `asrCandidateCount`: `d?.asrCandidates?.length ?? 0`
         - `hasPreassembledPackage`: `d?.preassembledPackage != null`
         - `hasImportDiagnosticsText`: `d?.importDiagnosticsInitialText != null`
         - `hasReadinessGate`: `d?.readinessGate != null`
       - `captionHonestyLocks`（6 项永久锁定，绝不可覆盖）：
         - `sidecarOnlyZeroBurnIn`: `true`
         - `burnInToMp4OrPreview`: `false`
         - `asrOverwritesManualEdits`: `false`
         - `arbitraryAssLosslessRoundtrip`: `false`
         - `previewExportConsistent`: `false`
         - `verifiedOnCloudLinuxOnly`: `true`
     - 空产物（`data == null` 或 `!data.hasAnyArtifact`）时诚实输出 `hasAnyArtifact: false`、`activeStripCount: 0`、全部 9 项 `activeStrips` 为 `false` 与全部 6 项永久诚实锁，绝不伪造通过样例。
   - **内联渐进披露 UI（零弹窗、`>=48×48dp`、三视口零溢出）**：
     - 新增可选参数 `final ValueChanged<String>? onEvidenceJsonCopied;`（完全向后兼容）；
     - 新增 4 个静态 `Key`：
       - `toggleEvidenceJsonKey = Key('caption-delivery-diagnostics-dock-toggle-json')`
       - `copyEvidenceJsonKey = Key('caption-delivery-diagnostics-dock-copy-json')`
       - `evidenceJsonPreviewKey = Key('caption-delivery-diagnostics-dock-json-preview')`
       - `copiedNoticeKey = Key('caption-delivery-diagnostics-dock-copied-notice')`
     - 在 `CaptionDeliveryDiagnosticsDock` 展开后的顶部操作区使用 `Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end)` 并排放置「查看 JSON 摘要 / 收起 JSON 摘要」与「复制 JSON 摘要」，全部按钮约束 `minimumSize: Size(48, 48)`（`EditingBayTokens.minTouch`），统一使用 `EditingBayTokens.surface` / `hairline` / `textPrimary` / `textSecondary` / `accent`（零硬编码 `Color(0x...)`）；
     - 点击「查看 JSON 摘要」原地切换显示/隐藏 `SelectableText` 预览容器（默认折叠，零弹窗）；
     - 点击「复制 JSON 摘要」调用 `Clipboard.setData(ClipboardData(text: json))`、触发 `onEvidenceJsonCopied?.call(json)` 并在内联展示「已复制 JSON 摘要」轻提示徽章（零 `Dialog` / `AlertDialog` / `BottomSheet` / `SnackBar`）；当 `widget.data` 更新时，预览区自动反映最新确定性快照，绝不残留旧数据。
2. **Create `packages/studio_editor_ui/test/caption_delivery_diagnostics_evidence_c9_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（确定性 JSON 与 6 项永久诚实锁守卫）**：分别对 `null`/空 `CaptionDeliveryDiagnosticsData()` 与含真实 `importDiagnosticsInitialText` / `bilingualTrack` / `asrExistingCues`+`asrCandidates` 的数据调用 `buildDeterministicEvidenceJson`，断言连续两次输出逐字节一致、JSON 可解析、`activeStripCount` / `activeStrips` / `counts` 精确匹配、全部 6 项 `captionHonestyLocks` 永久锁定、空产物绝不伪造通过。
   - **T2（内联查看与一键复制交互 + 零弹窗守卫）**：展开 `CaptionDeliveryDiagnosticsDock` 后确认 JSON 预览默认折叠；点击 `toggleEvidenceJsonKey` 原地展开 `evidenceJsonPreviewKey` 并展示确定性 JSON；点击 `copyEvidenceJsonKey` 通过 `TestDefaultBinaryMessengerBinding` 拦截 `SystemChannels.platform` `Clipboard.setData` 与 `onEvidenceJsonCopied` 回调验证收到完整确定性 JSON，且内联显示 `copiedNoticeKey`，全程零 `Dialog` / `AlertDialog` / `BottomSheet`。
   - **T3（数据切换实时同步回归守卫）**：从空 `CaptionDeliveryDiagnosticsData()` 切换为含真实产物的数据再切回 `null`，确认展开态 JSON 预览同步从 `hasAnyArtifact: false` → `true` → `false`，且旧产物计数完全清零。
   - **T4（三视口响应式零溢出与 `>=48×48dp` 触控热区守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开 Dock 与 JSON 预览区（视口切换间 `pumpWidget(const SizedBox.shrink())`），断言零 `RenderFlex overflow`，且 `toggleHeaderKey`、`toggleEvidenceJsonKey`、`copyEvidenceJsonKey` 全部满足 `width >= 48.0 && height >= 48.0`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`，断言零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:studio_editor_ui/studio_editor_ui.dart`、`package:studio_sdk/studio_sdk.dart`、`Color(0x`、`showDialog(`、`AlertDialog(`、`showModalBottomSheet(`、`DateTime.now`、`Timer.`、`burnIn` 烧录启用、`syncLock`、`SetAudioTrackState`。
3. **Create `docs/plans/2026-12-25-slice-c9-caption-delivery-evidence-json-summary.md`**（本规划文档）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `CaptionDeliveryDiagnosticsDock` 内提供纯 Dart 确定性 JSON 证据摘要构建器 + 默认折叠内联 `SelectableText` 预览 + 一键 `Clipboard` 复制 | 严格 3 文件、100% Web-safe、零磁盘 I/O、零弹窗、与全部在途切片严格零文件冲突，桌面与 Web 宿主零改动即自动获得该能力 | 不直接弹出系统文件保存对话框落盘 | **采用** |
| **方案 B**：使用 `dart:io` `File.writeAsString` 直接写本地磁盘 | 可生成磁盘文件 | 破坏 `studio_editor_ui` 100% Web-safe 约束，引入宿主路径与权限耦合 | 拒绝 |
| **方案 C**：使用 `showDialog` 弹窗展示 JSON 摘要 | 视觉空间较大 | 违反剪映零弹窗/原地渐进披露交互原则与 `studio_editor_ui` 禁弹窗红线 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 检查器内字幕交付与审计诊断 | 主界面保持清爽，次级审计与导出诊断默认折叠按需展开 | `CaptionDeliveryDiagnosticsDock` 本身默认折叠，展开后 JSON 证据摘要区亦默认折叠，不干扰主字幕编辑流 |
| 复制/留档交付摘要 | 一键原地复制并就地轻提示，不弹模态确认框打断剪辑 | `copyEvidenceJsonKey` 一键写入剪贴板并原地展示内联 `copiedNoticeKey` 徽章，全程零 `Dialog`/`BottomSheet` |
| 桌面与手机横竖屏窄视口操作 | 操作按钮自动折行不挤压不裁切、触控热区充足 | `Wrap` 自动折行，全部按钮 `>=48×48dp`，`1280×800` / `390×844` / `844×390` 三视口零 `RenderFlex overflow` |
| 外挂字幕交付诚实边界 | 导出前明确区分外挂字幕与画面烧录、不悄悄改写用户手改字幕 | JSON 摘要永久携带 `sidecarOnlyZeroBurnIn: true`、`burnInToMp4OrPreview: false`、`asrOverwritesManualEdits: false`、`arbitraryAssLosslessRoundtrip: false`、`previewExportConsistent: false`、`verifiedOnCloudLinuxOnly: true` |

---

## 5. 红线与诚实口径

- **零触碰**：MP4 / 预览画面字幕烧录、`CaptionStore`、编辑器命令逆操作矩阵、音频 I-023 / V-024 / `SetAudioTrackState` / `syncLock`、跨端/RTC、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证确定性 JSON 序列化、6 项永久诚实锁、剪贴板复制、数据切换同步与三视口零溢出；绝不宣称任意 ASS 无损往返、六端真机验收或整体预览/导出一致（`previewExportConsistent` 保持 `false`）。

---

## 6. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-caption-c9-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/caption_delivery_diagnostics_dock.dart \
  test/caption_delivery_diagnostics_evidence_c9_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_delivery_diagnostics_evidence_c9_20261225_test.dart \
  test/caption_delivery_diagnostics_builder_20261219_test.dart \
  test/caption_delivery_diagnostics_builder_batch21_20261224_test.dart \
  test/caption_qa_bilingual_mount_c8_20261225_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice C9 归属**：字幕导出专项线 `CaptionDeliveryDiagnosticsDock` 只读确定性 JSON 交付与审计证据摘要内联查看与一键复制，补齐外挂字幕交付留档与复测比对闭环）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

| 日期 | 版本 | 范围 | 改前 | 改后 | 对应轮次 |
|---|---|---|---|---|---|
| 2026-12-25 | R1 初稿与自审 | `docs/plans/2026-12-25-slice-c9-caption-delivery-evidence-json-summary.md`（全文 §1–§8） | 无（新增 Slice C9 规划） | 基于最新主线 `30f9e7ee` 起草 `CaptionDeliveryDiagnosticsDock` 只读确定性 JSON 证据摘要内联查看与一键复制规划（严格 3 文件、100% Web-safe、6 项永久诚实锁、剪映交互对齐、完整两组总清单），核对与在途 X9 / AG2 零文件冲突，提请 4/4 同伴审查 | R1 初稿 |
| 2026-12-25 | TDD 编码与验证 | `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`、`packages/studio_editor_ui/test/caption_delivery_diagnostics_evidence_c9_20261225_test.dart`、本规划 §8 | 纯规划 R1（`ab4b324f`） | 获 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 全票通过后按严格 RED→GREEN TDD 完成实现：先写 T1–T5 确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现确定性 JSON 证据摘要构建器、6 项永久诚实锁与默认折叠内联预览/剪贴板复制；云端 Linux 实跑 `flutter analyze --no-pub` **`No issues found!`**，串行回归 C9 `5/5` + `caption_delivery_diagnostics_builder_20261219_test.dart` `6/6` + `caption_delivery_diagnostics_builder_batch21_20261224_test.dart` `5/5` + C8 `5/5` = **`21/21 All tests passed!`**（仅云端 Linux Flutter Widget 口径） | R1 4/4 通过后编码验收 |
