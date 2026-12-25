# Slice X10 规划 R1：`CrossDeviceDispatchDiagnosticsDock` 只读确定性 JSON 跨端调度证据摘要内联查看与一键复制（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：跨端
- **基线**：`feat/studio-foundation-20261125` = **`6fc7b8c4`**（已合入 X6 `32e73412`、X7 `322df4ad`、X8 `a0a75513`、X9 `6fc7b8c4`、A11 `30f9e7ee`、M11 `d707a975`、AG1 `24464f44`、C8 `a88bd7d9`）
- **独立工作区 / 分支**：`/workspace/studio-x10-evidence-json-summary-20261225` · `kuaduan/x10-evidence-json-summary-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`、`packages/studio_editor_ui/test/cross_device_dispatch_evidence_json_x10_20261225_test.dart` 及本规划文档（共 **3 文件**，不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何 `*_strip.dart`、音频/字幕/美术/Agent 文件），与在途 AG2 / C9 / A12 / M12 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `6fc7b8c4`）

截至基线 `6fc7b8c4`，跨端调度诊断链路已打通全栈实时更新：
- X6–X9（`32e73412` → `322df4ad` → `a0a75513` → `6fc7b8c4`）已实现 `CrossDeviceDispatchLiveSessionController`、`DevicePairingPanel`、`StudioDesktopShellApp` 与 `apps/studio_demo` 桌面宿主实时桥接 `CrossDeviceDispatchLiveBridge`；
- 与此同时，音频线 A11（`30f9e7ee`）与字幕线 C9（`19ea00b1`）均已提供只读确定性 JSON 证据摘要内联查看与一键复制能力。

但核对 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart` 发现：
1. 开发者或联调人员在「跨端配对」面板展开 11 项跨端调度诊断条与实时调度就绪卡片后，仍**无法一键查看或复制一份字节级确定性的只读 JSON 跨端调度证据摘要**用于多端联调留档、回归比对与复测核验；
2. 需要与 A11 / C9 完全对称的 100% Web-safe、零磁盘 I/O、零弹窗、默认折叠的内联 `SelectableText` 预览与一键 `Clipboard` 复制入口，在空态、静态态与实时态下均诚实导出当前活跃节点数、角色、11 条诊断条激活态及全部跨端永久诚实锁。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`**（仅新增 `dart:convert` 与 `package:flutter/services.dart` 两项 Web-safe 标准导入，保留全部既有类名、构造函数可选参数与既有 6 个静态 `Key`：`dockKey` / `toggleHeaderKey` / `emptyStateKey` / `readinessCardKey` / `digestToggleKey` / `resetLiveButtonKey`）：
   - **纯 Dart 字节级确定性证据摘要构建器**：
     - 在 `CrossDeviceDispatchDiagnosticsDock` 上新增：
       - `static Map<String, Object?> buildDeterministicEvidenceMap(CrossDeviceDiagnosticsData? data, {ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot, bool liveBound = false})`
       - `static String buildDeterministicEvidenceJson(CrossDeviceDiagnosticsData? data, {ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot, bool liveBound = false, bool pretty = true})`
     - 在 `CrossDeviceDiagnosticsData` 上提供便捷方法 `toDeterministicEvidenceMap(...)` / `toDeterministicEvidenceJson(...)`。
     - 确定性字段（固定键序、零墙钟时间戳、零随机数）：
       - `schema`: `'studio.crossDeviceDispatchEvidenceSummary.v1'`
       - `liveBound`: `bool`
       - `hasAnyArtifact`: `bool`
       - `initialRole`: `data?.initialRole.name ?? 'standalone'`
       - `peerCount` / `onlinePeerCount` / `acceptsRemotePeerCount`
       - `activeStripIds`: 固定顺序列表，诚实列出当前已注入且非空的诊断条 ID（空态返回 `[]`）
       - `honestyLocks`（全部永久硬锁定，绝不可覆盖）：
         - `directRtcAvailable: false`
         - `sixPlatformVerified: false`
         - `previewExportConsistent: false`
         - `physicalPresentationVerified: false`
         - `verifiedOnCloudLinuxOnly: true`
         - `i016ToI019Status: 'planned'`
         - `i020Status: 'partial'`
   - **内联查看与一键复制 UI（零弹窗、零硬编码色值、`>=48×48dp` 触控热区）**：
     - 新增静态 `Key`：
       - `evidenceToggleKey = Key('cross-device-dispatch-evidence-toggle')`
       - `evidenceCopyButtonKey = Key('cross-device-dispatch-evidence-copy')`
       - `evidenceJsonPreviewKey = Key('cross-device-dispatch-evidence-json-preview')`
       - `evidenceCopiedBadgeKey = Key('cross-device-dispatch-evidence-copied-badge')`
     - 在 Dock 展开区以 `Wrap(spacing: 8, runSpacing: 8)` 提供两个 `>=48×48dp` 按钮（使用 `EditingBayTokens` + `package:material_ui/material_ui.dart`）：
       - 「查看 JSON 证据摘要 / 收起 JSON 证据摘要」（默认折叠，展开后以内联 `SelectableText` 渲染字节级确定性 JSON）；
       - 「复制 JSON 证据摘要」（写入 `Clipboard.setData`，原位显示轻量「已复制」状态徽章，全程零 `showDialog`/`AlertDialog`/`showModalBottomSheet`）。
     - 当 `liveBundleListenable` 推送新快照或点击「清空实时采样」重置时，展开中的 JSON 预览立即同步更新。
2. **Create `packages/studio_editor_ui/test/cross_device_dispatch_evidence_json_x10_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（确定性 JSON 与 7 项永久诚实锁守卫）**：验证空态与有产物态下 `buildDeterministicEvidenceJson` 多次调用字节级完全一致，且完整包含全部 7 项永久诚实锁（含 `directRtcAvailable: false`、`sixPlatformVerified: false`、`previewExportConsistent: false`、`verifiedOnCloudLinuxOnly: true`、`i016ToI019Status: 'planned'`、`i020Status: 'partial'`）。
   - **T2（内联预览展开/收起 + 一键剪贴板复制 + 零弹窗守卫）**：展开 Dock 后验证默认折叠；点击 `evidenceToggleKey` 显示确定性 JSON；点击 `evidenceCopyButtonKey` 将完全一致的 JSON 写入模拟剪贴板并显示轻量 `evidenceCopiedBadgeKey`，全程零弹窗。
   - **T3（实时 `liveBundleListenable` 推送与清空同步守卫）**：展开 JSON 预览后通过 `CrossDeviceDispatchLiveSessionController` 推送实时遥测并点击 `resetLiveButtonKey`，断言 JSON 预览中的 `hasAnyArtifact`、`peerCount` 与 `activeStripIds` 即时同步且诚实锁不变。
   - **T4（三视口零溢出与 `>=48×48dp` 触控热区守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开 Dock 与 JSON 预览，断言零 `RenderFlex overflow` 且 `evidenceToggleKey` / `evidenceCopyButtonKey` 均满足 `width >= 48 && height >= 48`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `cross_device_dispatch_diagnostics_dock.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`syncLock`。
3. **Update `docs/plans/2026-12-25-slice-x10-cross-device-dispatch-evidence-json-summary.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `CrossDeviceDispatchDiagnosticsDock` 新增纯 Dart 确定性 JSON 构建器 + 默认折叠内联 `SelectableText` + 一键 `Clipboard` 复制 | 严格 3 文件、与 A11 / C9 架构完全对称、100% Web-safe、零磁盘 I/O、零弹窗、零文件冲突 | 不落盘文件（用户需要留档时一键复制即可，桌面与 Web 通用） | **采用** |
| **方案 B**：引入 `dart:io` 写本地 JSON 报告文件 | 可直接生成磁盘文件 | 破坏 100% Web-safe 边界，与 `studio_editor_ui` 纯 UI 约束冲突 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice X10 规划落点 |
|---|---|---|
| 高级联调信息按需披露 | 次级诊断信息默认折叠，不挤压主界面 | JSON 证据摘要默认折叠，点击 `>=48×48dp` 按钮原地展开 `SelectableText` |
| 一键复制与轻量原位反馈 | 复制操作不弹阻塞模态框，就地显示轻提示 | 点击复制直接写入 `Clipboard` 并原位展示轻量「已复制」徽章，零弹窗 |
| 多视口自适应 | 宽屏与手机窄屏按钮自动折行不溢出 | `Wrap(spacing: 8, runSpacing: 8)` + 三视口 `1280×800` / `390×844` / `844×390` 零溢出实测 |

---

## 5. 红线与诚实口径

- **零触碰**：直连 RTC 仍不可用（`directRtcAvailable == false`，绝不重试或绕过托管网络策略）；不触碰 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、字幕导出、音频 underrun、编辑器逆操作主路径、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何现有 `*_strip.dart`。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证确定性 JSON 证据摘要、内联查看与剪贴板复制、实时联动、三视口零溢出与静态红线；绝不宣称六端真机验证通过、物理呈现验证完成或整体预览/导出一致。

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-x10-evidence-json-summary-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/cross_device_dispatch_diagnostics_dock.dart \
  test/cross_device_dispatch_evidence_json_x10_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/cross_device_dispatch_evidence_json_x10_20261225_test.dart \
  test/cross_device_dispatch_live_session_x6_20261225_test.dart \
  test/device_pairing_panel_live_dispatch_x7_20261225_test.dart \
  test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1 已合入 `24464f44`，AG2 编码中）
3. 跨端工程互通与归档（X8 `a0a75513`、X9 `6fc7b8c4` 已合入；**本切片 Slice X10 归属**：补齐 `CrossDeviceDispatchDiagnosticsDock` 只读确定性 JSON 跨端调度证据摘要内联查看与一键复制，与 A11 / C9 形成三线对称留档闭环）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M11 已合入至 `d707a975`，M12 规划在审）
8. 音频 / 字幕 / 跨端三条专项线收口（A11 `30f9e7ee`、C8 `a88bd7d9`、X9 `6fc7b8c4` 已合入；A12 / C9 代码在审；本切片 X10 推进跨端专项线收口）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `6fc7b8c4`）**：核对 `cross_device_dispatch_diagnostics_dock.dart` 全部既有 6 个静态 `Key` 与 `CrossDeviceDispatchLiveSessionController` 实时订阅接口，确认严格 3 文件、100% Web-safe、零磁盘 I/O、零弹窗、零硬编码 `Color(0x...)`、`>=48×48dp` 触控热区、7 项永久跨端诚实锁、剪映渐进披露对齐与完整两组总清单，与在途 AG2 / C9 / A12 / M12 严格零文件冲突，提请 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 审查。

---

## 8. TDD 验证记录（2026-12-25 Asia/Shanghai，仅云端 Linux 口径）

- **RED 阶段**：先新增 `packages/studio_editor_ui/test/cross_device_dispatch_evidence_json_x10_20261225_test.dart`（T1–T5），未改源码运行 `flutter test --no-pub --concurrency=1 test/cross_device_dispatch_evidence_json_x10_20261225_test.dart`，确认纯 RED 失败（`PURE_RED_EXIT_CODE=1`）。
- **GREEN 阶段**：在 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart` 仅新增 `dart:convert` 与 `package:flutter/services.dart`，实现确定性 JSON 证据构造（schema `studio.crossDeviceDispatchEvidenceSummary.v1` + 7 项永久跨端诚实锁）、默认折叠内联 `SelectableText` 预览与 `>=48×48dp` 一键复制按钮（零弹窗、零磁盘 I/O、零硬编码 `Color(0x...)`，保留全部 6 个既有静态 `Key`）。
- **静态分析**：`flutter analyze --no-pub lib/cross_device_dispatch_diagnostics_dock.dart test/cross_device_dispatch_evidence_json_x10_20261225_test.dart` → **`No issues found!`**。
- **串行回归（`--concurrency=1`）**：`cross_device_dispatch_evidence_json_x10_20261225_test.dart`（`5/5`）+ `cross_device_dispatch_live_dock_x6_20261225_test.dart`（`6/6`）+ `cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart`（`5/5`）= **`16/16 All tests passed!`**。
- **诚实边界**：仅限云端 Linux 本机 Flutter Widget 验证；直接 RTC 候选因托管网络策略不可用（`directRtcAvailable == false`），未宣称六端真机验收或预览/导出一致。
