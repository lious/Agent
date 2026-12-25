# Slice A11 规划 R1：`AudioDiagnosticsDock` 只读确定性 JSON 音频诊断证据摘要内联查看与一键复制（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：音频
- **基线**：`feat/studio-foundation-20261125` = **`dab3c92c`**（已合入 A10 `dab3c92c`、U9 `03fcd3b1`、M10 `8e13fba7`、C7 `72f3b91c`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a11-evidence-summary-export-20261225` · `audio/a11-evidence-summary-export-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`、1 个全新测试文件及本规划文档（共 **3 文件**），绝不触碰 `agent_approval_diff_card.dart`（`@啾啾` AG1）、`studio_desktop_shell_app.dart` / `shell_panel_host.dart`（`@跨端` X8）、`professional_workbench_panels.dart`（`@字幕导出` C8）、`proxy_prerender_workbench_bar.dart`（`@美术设计` M11）及 `apps/studio_demo/`，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `dab3c92c`）

截至基线 `dab3c92c`，音频诊断链已完成从本机采集到主壳展示的闭环：
- A6–A9 已将 6 项 I-023 / V-024 诊断条挂载至 `ProfessionalInspector`「混音」页签下的 `AudioDiagnosticsDock`，并接通 `StudioDesktopShellApp` → `ShellPanelControllers` → `AudioDiagnosticsDock` 实时订阅与一键清空；
- A10（`dab3c92c`）已将 `apps/studio_demo` 桌面演示壳通过 `LinuxAudioDiagnosticsLiveBridge` 接入该实时通道。

但当前 `AudioDiagnosticsDock` 仅能逐条肉眼浏览 6 项诊断条，**缺少一键导出/复制只读确定性 JSON 证据摘要的能力**：
1. 开发者或排查人员在桌面/Web 壳里采集完本机 I-023 / V-024 样本后，无法将当前快照与永久诚实锁一次性复制为结构化文本附到工单或复测记录中；
2. 需要一个 100% Web-safe、零磁盘 I/O、零弹窗、默认折叠的内联 JSON 摘要查看与一键复制入口，既不干扰剪辑主流程，又能确保在空采样与有采样两种状态下都完整携带 I-023 / V-024 全部永久诚实锁且输出字节级确定性。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`**（仅新增 `dart:convert` 与 `package:flutter/services.dart` 两项 Flutter/Dart Web-safe 标准导入，保留全部既有类名、构造函数可选参数与 5 个既有 `Key`）：
   - **纯 Dart 确定性证据摘要构建器**：
     - 在 `AudioDiagnosticsDock` 上提供静态纯函数 `static Map<String, Object?> buildDeterministicEvidenceMap(AudioDiagnosticsBundleData? data)` 与 `static String buildDeterministicEvidenceJson(AudioDiagnosticsBundleData? data, {bool pretty = true})`，并在 `AudioDiagnosticsBundleData` 上提供便捷委托 `toDeterministicEvidenceMap()` / `toDeterministicEvidenceJson({bool pretty = true})`；
     - 输出固定键序、无时间戳/随机数（严格零 `DateTime.now` / `Timer.`），包含：
       - `schema`: `'studio.audio.diagnostics.evidence.v1'`
       - `supportedStripCount`: `6`
       - `activeStripCount`: `0..6`
       - `hasAnyCapture`: `bool`
       - `counts`: `underrunSampleCount`、`soakRunCount`、`hasTrendComparison`、`hasClosureSoakReport`、`hasClosureTrendReport`、`hasV024ParityReport`、`v024QualificationRecordCount`
       - `i023HonestyLocks`（8 项永久锁定）：`clockSource: 'pulse-service-noninterpolated'`、`pumpPolicy: 'pulse-event-poll-max2000us'`、`physicalPresentationVerified: false`、`i023Closed: false`、`canCloseI023: false`、`verifiedOnLinuxNullSinkOnly: true`、`singleRunPassIsSufficient: false`、`provesPhysicalHardwareFix: false`
       - `v024HonestyLocks`（4 项永久锁定）：`defaultExportUsesLimiter: false`、`v024OfficialGateFlipped: false`、`verifiedOnLinuxCpuOnly: true`、`platformReviewAccepted: false`
     - 空采样（`data == null` 或 `!data.hasAnyCapture`）时诚实输出 `hasAnyCapture: false`、`activeStripCount: 0` 与全部 12 项永久诚实锁，绝不伪造通过样例。
   - **内联渐进披露 UI（零弹窗、`>=48×48dp`、三视口零溢出）**：
     - 新增可选参数 `final ValueChanged<String>? onEvidenceJsonCopied;`（向后兼容）；
     - 新增 4 个静态 `Key`：
       - `toggleEvidenceJsonKey = Key('audio-diagnostics-dock-toggle-json')`
       - `copyEvidenceJsonKey = Key('audio-diagnostics-dock-copy-json')`
       - `evidenceJsonPreviewKey = Key('audio-diagnostics-dock-json-preview')`
       - `copiedNoticeKey = Key('audio-diagnostics-dock-copied-notice')`
     - 在 `AudioDiagnosticsDock` 展开后的操作区使用 `Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end)` 并排放置「查看 JSON 摘要 / 收起 JSON 摘要」「复制 JSON 摘要」以及既有「清空实时采样」（当 `onResetLiveCapture != null` 时），全部按钮约束 `minimumSize: Size(48, 48)`（`EditingBayTokens.minTouch`），统一使用 `EditingBayTokens.surface` / `hairline` / `textPrimary` / `textSecondary` / `accent`；
     - 点击「查看 JSON 摘要」原地切换显示/隐藏 `SelectableText` 预览容器（默认折叠，零弹窗）；
     - 点击「复制 JSON 摘要」调用 `Clipboard.setData(ClipboardData(text: json))`、触发 `onEvidenceJsonCopied?.call(json)` 并在内联展示「已复制 JSON 摘要」提示徽章（零 `Dialog` / `AlertDialog` / `BottomSheet` / `SnackBar`）；实时流更新或点击「清空实时采样」时，预览内容同步刷新为最新确定性快照。
2. **Create `packages/studio_editor_ui/test/audio_diagnostics_dock_evidence_export_a11_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（确定性 JSON 与 12 项永久诚实锁守卫）**：分别对 `null`/空 `AudioDiagnosticsBundleData()` 与含真实 `underrunSamples` / `soakRuns` 的快照调用 `buildDeterministicEvidenceJson`，断言连续两次调用输出逐字节一致、JSON 可解析、`counts` 与 `activeStripCount` 准确、全部 8 项 I-023 与 4 项 V-024 永久诚实锁值精确锁定、空采样不伪造通过。
   - **T2（内联查看与一键复制交互 + 零弹窗守卫）**：展开 `AudioDiagnosticsDock` 后确认 JSON 预览默认折叠；点击 `toggleEvidenceJsonKey` 原地展开 `evidenceJsonPreviewKey` 并可见确定性 JSON；点击 `copyEvidenceJsonKey` 验证剪贴板内容（通过 `TestDefaultBinaryMessengerBinding` 拦截 `SystemChannels.platform` `Clipboard.setData`）与 `onEvidenceJsonCopied` 回调均收到完整确定性 JSON，且内联显示 `copiedNoticeKey`，全程零 `Dialog`/`AlertDialog`/`BottomSheet`。
   - **T3（实时订阅联动与清空回归守卫）**：通过 `ValueNotifier<AudioDiagnosticsBundleData?>` 推送新采样并点击 `resetLiveCaptureKey` 清空，确认展开态 JSON 预览同步从 `hasAnyCapture: false` → `true` → `false` 且不残留过期数据。
   - **T4（三视口响应式零溢出与 `>=48×48dp` 触控热区守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开 Dock 与 JSON 预览区，断言零 `RenderFlex overflow`，且 `toggleHeaderKey`、`toggleEvidenceJsonKey`、`copyEvidenceJsonKey`、`resetLiveCaptureKey` 全部满足 `width >= 48.0 && height >= 48.0`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`，断言零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:studio_editor_ui/studio_editor_ui.dart`、`package:studio_sdk/studio_sdk.dart`、`Color(0x`、`showDialog(`、`AlertDialog(`、`showModalBottomSheet(`、`DateTime.now`、`Timer.`、`syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`。
3. **Create `docs/plans/2026-12-25-slice-a11-audio-diagnostics-evidence-json-export.md`**（本规划文档）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `AudioDiagnosticsDock` 内提供纯 Dart 确定性 JSON 证据摘要构建器 + 默认折叠内联 `SelectableText` 预览 + 一键 `Clipboard` 复制 | 严格 3 文件、100% Web-safe、零磁盘 I/O、零弹窗、与全部在途切片严格零文件冲突，且桌面与 Web 宿主零改动自动获得该能力 | 不直接弹出系统文件保存对话框落盘 | **采用** |
| **方案 B**：使用 `dart:io` `File.writeAsString` 直接写本地磁盘 | 可生成磁盘文件 | 破坏 `studio_editor_ui` 100% Web-safe 约束，引入文件权限与路径耦合 | 拒绝 |
| **方案 C**：使用 `showDialog` 弹窗展示 JSON | 可占满屏幕看大段文本 | 违反剪映零弹窗/原地操作原则及本仓 `studio_editor_ui` 禁弹窗红线 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 专业检查器内次级诊断能力 | 默认折叠渐进披露，不抢占主混音/参数编辑空间 | `AudioDiagnosticsDock` 本身默认折叠，展开后 JSON 摘要区亦默认折叠，按需一键展开/收起 |
| 导出/复制诊断文本 | 一键原地复制并就地给出轻反馈，不弹模态确认框打断剪辑 | `copyEvidenceJsonKey` 一键写入剪贴板并原地显示内联 `copiedNoticeKey` 轻提示，全程零 `Dialog`/`BottomSheet` |
| 手机竖屏/横屏窄视口操作 | 操作按钮自动折行不挤压不裁切、手指点得准 | `Wrap` 自适应折行，全部按钮 `>=48×48dp`，`1280×800` / `390×844` / `844×390` 三视口实测零 `RenderFlex overflow` |

---

## 5. 红线与诚实口径

- **零触碰**：I-023 官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 路径、`SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、字幕/跨端/美术/编辑器逆操作文件。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证确定性 JSON 序列化、永久诚实锁、剪贴板复制、实时联动与三视口零溢出；绝不宣称 I-023 关闭、实体硬件播放验收、官方 Limiter 开启或六端真机验收。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice A11 归属**：音频专项线 `AudioDiagnosticsDock` 只读确定性 JSON 诊断证据摘要内联查看与一键复制，补齐现场排查与证据归档闭环）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-audio-a11-evidence-summary-export-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/audio_diagnostics_dock.dart \
  test/audio_diagnostics_dock_evidence_export_a11_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/audio_diagnostics_dock_evidence_export_a11_20261225_test.dart \
  test/audio_diagnostics_dock_live_a7_20261225_test.dart \
  test/audio_envelope_loudness_strip_a6_20261225_test.dart
```

---

## 8. 自审与修改记录

- **R1（2026-12-25，基线 `dab3c92c`）**：自审确认严格 3 文件、100% Web-safe、零磁盘 I/O、零弹窗、全部 12 项 I-023/V-024 永久诚实锁完整锁定、保留全部 5 个既有 Key 与既有测试兼容，与在途 AG1 / X8 / C8 / M11 严格零文件冲突；剪映渐进披露对齐、三视口零溢出、`>=48×48dp` 触控热区与两组总清单完整，提请 4/4 同伴审查。
- **TDD 编码落地与实跑验证（2026-12-25，4/4 通过 R1 `342791c7` 后）**：
  - 修订 §7 验收命令文件名对齐实码（`audio_diagnostics_dock_live_a7_20261225_test.dart` 与 `audio_envelope_loudness_strip_a6_20261225_test.dart`）；
  - 严格 RED→GREEN：先落 T1–T5 实跑确认纯 RED（`PURE_RED_EXIT_CODE=1`），再在 `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart` 实现纯 Dart 确定性证据摘要构建器与内联默认折叠预览/一键复制 UI；
  - 云端 Linux 实跑复验（仅云端 Linux Flutter Widget 口径）：`flutter analyze --no-pub` **`No issues found!`**；串行回归 A11 `5/5` + A7 `3/3` + A6 `5/5` = **`13/13 All tests passed!`**，红线零触碰，严格 3 文件。
