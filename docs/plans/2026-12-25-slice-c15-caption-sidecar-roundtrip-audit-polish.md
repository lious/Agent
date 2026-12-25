# Slice C15 Plan R1：`CaptionSidecarRoundtripAuditStrip` 响应式往返头部、漂移条目筛选与确定性审计摘要

- **状态**：Plan R1（待 `啾啾` / `音频` / `跨端` / `美术设计` 4/4 审查通过后按纯 RED → GREEN 编码）
- **责任助手**：字幕导出
- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c15-20261225` · 分支 `caption/c15-sidecar-roundtrip-audit-polish-20261225` · 基线 `9b205216`（`origin push=DISABLED`）
- **所属专项线**：组 B 第 8 项「音频/字幕/跨端三条专项线收口」（字幕 I-010 边车往返保真度与非整数帧时间码漂移审计交互打磨）

---

## 1. 全量总清单对齐（保留组 A / 组 B 完整两张总表）

### 组 A（平台底座与核心主线）
1. **Undo/Redo**（编辑命令逆操作矩阵，不触碰）
2. **Agent 时间线路由**（不触碰）
3. **跨端工程互通与归档**（不触碰）
4. **后台任务中心**（不触碰）
5. **全量测试**（本切片贡献云端 Linux 静态检查与 Widget 单元测试，不宣称全量真机/六端）

### 组 B（专项体验与收口主线）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent` 保持 `false`，不宣称 PEC 达成）
7. **美术设计与商业化 UI 工作台**（复用既有 `EditingBayTokens`，不改主题 Token 定义文件）
8. **音频/字幕/跨端三条专项线收口**（**本切片落点**：字幕线 `CaptionSidecarRoundtripAuditStrip` 桌面/移动深色编辑台交互与确定性审计摘要）
9. **六端全量可视化交互测试**（本切片仅做云端 Linux `1280×800` / `390×844` / `844×390` Widget 布局与触控单测，不宣称物理真机与六端验证）

---

## 2. 剪映（CapCut）深色编辑台交互逻辑逐条对齐

对照剪映桌面/移动端字幕校对与导出检查习惯，本切片在 `CaptionSidecarRoundtripAuditStrip` 逐条落地以下行为：
1. **非模态内嵌检查条（零弹窗打断）**：沿用剪映字幕侧栏/检查区原地反馈逻辑，绝不使用 `Dialog` / `AlertDialog` / `SnackBar` / `BottomSheet` 阻断编辑流；所有状态、漂移明细与复制回执均在当前条带内原位呈现。
2. **顶部标题与状态徽章响应式防溢出**：将原 `Row(Expanded(title), statusBadge)` 改为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，确保在 `390×844` 窄竖屏与 `844×390` 横屏下零溢出；新增显式 Key 的实时状态徽章 `roundtrip-status-badge` 与原位复制回执徽章 `roundtrip-copied-badge`（`已复制往返审计摘要`）。
3. **格式切换按钮采用剪映主强调色与语义选中态**：`SRT` / `WebVTT` / `ASS` 三个格式按钮（完整保留既有 Key `roundtrip-format-chip-srt` / `roundtrip-format-chip-vtt` / `roundtrip-format-chip-ass`）在选中态改用 `EditingBayTokens.accent` 边框/底色高亮与 `EditingBayTokens.onAccent` 高对比文字，并包裹 `Semantics(button: true, selected: _format == format)`；未选中态保持 `EditingBayTokens.surface` 与 `EditingBayTokens.hairline`，全量触控热区 `>= 48×48dp`。
4. **逐条往返漂移明细增加一键筛选与响应式行布局**：
   - 剪映校对长字幕列表时，用户最关心「先只看有问题/有漂移的条目」。在 `report.cueDiffs.isNotEmpty` 卡片顶部新增 3 个 `>= 48×48dp` 语义筛选芯片（`Semantics(button: true, selected: ...)`）：
     - `roundtrip-filter-all`：`全部 (N)`
     - `roundtrip-filter-drifted`：`仅漂移/差异 (M)`（命中 `!diff.textExact || !diff.timingExact || quantizedSet.contains(diff.cueId)`）
     - `roundtrip-filter-exact`：`精确无损 (K)`（命中 `diff.textExact && diff.timingExact && !quantizedSet.contains(diff.cueId)`）
   - 当当前筛选结果为空时，原位展示明确空态提示 `roundtrip-filter-empty`（不隐藏筛选栏，避免用户迷失）；
   - 单条明细行由固定 `Row(Expanded, Text)` 改为响应式 `Wrap(spacing: 8, runSpacing: 4)` / `Container` 卡片行，消除 `390×844` 窄屏下 `cueId` 与 `起 Xms / 止 Yms` 互相挤压或溢出的风险。
5. **确定性往返审计摘要与原位一键复制（状态变更自动复位）**：
   - 新增纯静态无副作用方法 `CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText(doc.CaptionSidecarRoundtripAuditReport report)`：零时间戳（禁止 `DateTime.now` / `Timer`），固定字段顺序输出 `format`、`ready`、`lossless`、`sourceCueCount`、`roundtrippedCueCount`、`exactTextMatch`、`exactTimingMatch`、`maxStartDriftMs`、`maxEndDriftMs`、`quantizedCueCount`、`blockingIssueCodes`、`exportWarningCount`、`importWarningCount`，并硬编码 6 项永久诚实锁：
     - `burnedIntoMp4OrPreview=false`
     - `claimsArbitraryAssLosslessRoundtrip=false`
     - `hasAnyRealDeviceVerification=false`
     - `sixPlatformVerified=false`
     - `previewExportConsistent=false`
     - `i023Closed=false`
   - 工具栏新增 `roundtrip-copy-summary-btn`（`>= 48×48dp`），点击后调用 `Clipboard.setData` 写入上述确定性摘要并原位点亮 `roundtrip-copied-badge`；当用户切换格式（`_selectFormat`）、点击重新审计（`_rerunAudit`）或外部在 `didUpdateWidget` 更新 `document` / `fontPolicy` / `includeMotion` 时，自动复位 `_copiedSummary = false`。

---

## 3. 严格 3 文件边界与零冲突声明

### 编码阶段仅触碰以下 3 个文件
1. `packages/studio_editor_ui/lib/caption_sidecar_roundtrip_audit_strip.dart`（仅新增 `import 'package:flutter/services.dart';`，100% Web-safe，零 `dart:io` / `dart:ffi` / `Color(0x...)` / `DateTime.now` / `Timer.` / `showDialog` / `showModalBottomSheet`）
2. `packages/studio_editor_ui/test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart`（新增 C15 专项 TDD 测试 T1–T5）
3. `docs/plans/2026-12-25-slice-c15-caption-sidecar-roundtrip-audit-polish.md`（本规划文档，编码完成后补录审查结论与 RED → GREEN 实跑证据）

### 严格不触碰范围（红线）
- 不改构造签名、不改 `doc.auditCaptionSidecarRoundtrip` 核心算法、不改 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/` 及任何冻结/既有测试文件；
- 100% 保留 4 个既有 Key（`roundtrip-format-chip-srt` / `roundtrip-format-chip-vtt` / `roundtrip-format-chip-ass` / `roundtrip-rerun-btn`）、既有状态标题文案（`已阻断（不可导出）` / `可导出（精确无损）` / `可导出（非无损）`）及永久诚实声明（`仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。`）；
- 与主线 `9b205216` 及在途 **M19（`hw_codec_diagnostics_panel.dart`）/ X16（`play_presentation_host.dart`）/ AG8（`agent_approval_diff_card.dart`）** 严格零文件冲突。

---

## 4. 纯 RED → GREEN TDD 验证计划

齐 4/4 审查通过后，先只编写 `test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart` 并运行确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现源码转 GREEN：
- **T1（状态徽章 + Accent 格式切换 + 既有 Key 兼容）**：校验 `roundtrip-status-badge` 随 `SRT`/`WebVTT`/`ASS` 切换与阻断态（`ASS_EXPORT_FONT_POLICY_REQUIRED` / `CAPTION_OVERLAP`）实时更新，校验 `Semantics(selected: ...)` 与 4 个既有 Key 完整保留。
- **T2（逐条漂移明细一键筛选与空态提示）**：构造同时包含「精确无损条目 + 29.97fps 非整数帧量化漂移条目」的文档，校验 `roundtrip-filter-all` / `roundtrip-filter-drifted` / `roundtrip-filter-exact` 计数与列表过滤准确，且在纯无损/纯漂移文档下命中 `roundtrip-filter-empty` 空态提示。
- **T3（确定性往返审计摘要 + 原位复制回执自动复位）**：校验 `CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText(report)` 两次调用字节级一致、含全部 6 项永久诚实锁与阻断码；点击 `roundtrip-copy-summary-btn` 写入系统剪贴板并展示 `roundtrip-copied-badge`；切换格式、点击 `roundtrip-rerun-btn` 及 `didUpdateWidget` 变更 `document` 后回执自动复位。
- **T4（三视口响应式零溢出 + `>= 48×48dp` 触控热区）**：在 `1280×800`（桌面）、`390×844`（手机竖屏）、`844×390`（手机横屏）三视口下无 `RenderFlex overflow` 且全部交互按钮/芯片满足 `>= 48×48dp`、零 `Dialog`/`AlertDialog`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤 `//` 注释行后，扫描 `caption_sidecar_roundtrip_audit_strip.dart`，断言零 `dart:io` / `dart:ffi` / `Color(0x` / `DateTime.now` / `Timer.` / `showDialog` / `showModalBottomSheet`。

**串行回归命令（云端 Linux 静态检查与 Widget 单测口径）**：
- `flutter analyze --no-pub lib/caption_sidecar_roundtrip_audit_strip.dart test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart`
- `flutter test --no-pub --concurrency=1 test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart`

---

## 5. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|
| R1（2026-12-25） | `docs/plans/2026-12-25-slice-c15-caption-sidecar-roundtrip-audit-polish.md` 全文 | 无（新建） | 初版 Plan R1：明确组 A/B 总清单对齐、剪映深色编辑台交互逐条设计、3 文件零冲突边界与 T1–T5 纯 RED → GREEN 计划 | 首轮提交，待 4/4 审查 |
| 编码实现（2026-12-25） | `docs/plans/2026-12-25-slice-c15-caption-sidecar-roundtrip-audit-polish.md` §5–§6 | Plan R1 待审状态 | 补录 4/4 规划审查通过记录（跨端 / 美术设计 / 啾啾 / 音频）与纯 RED → GREEN 实跑证据 | 齐 4/4 规划通过后完成编码 |

---

## 6. 4/4 规划审查与纯 RED → GREEN 实跑证据（云端 Linux 口径）

- **规划 R1（`d6cbba65`）4/4 通过**：`@跨端`、`@美术设计`、`@啾啾`、`@音频` 均已独立只读审查通过。
- **纯 RED**：仅新增 `test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart` 后运行 `flutter test --no-pub --concurrency=1 test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（按预期缺少 `CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText`）。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/caption_sidecar_roundtrip_audit_strip.dart test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1 test/caption_sidecar_roundtrip_audit_c15_20261225_test.dart test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart` → **`8/8 All tests passed!`**（C15 `5/5` + 既有 `caption_sidecar_roundtrip_audit_strip_20261218_test.dart` `3/3`）。
- **诚实口径声明**：以上仅为云端 Linux 静态检查与 Widget 单元测试结果，不宣称物理真机、六端全量交互、PEC 闭环、I-023 关闭或任意 ASS 无损往返。
