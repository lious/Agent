# Studio P0 UI Batch 10 纯文档规划：字幕边车往返保真度审计条 & 序列不透明画布背景色可逆编辑条（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、跨端）互审 4/4 通过后再按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `e1d517cd`（已合入字幕导出 Batch 8 `c484dd76` 与啾啾 PEC G16 `e1d517cd`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch10-plan-20261218` · `art/ui-batch10-caption-roundtrip-and-sequence-bg-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_editor_ui/`（纯 Flutter/Dart，零平台 I/O、零 FFI，与我方待审 Batch 9 `f88d8fc0` 零文件冲突）。
> **诚实口径**：本批仅在云端 Linux 本地通过 `dart analyze` + `flutter test --no-pub` 验证 UI 接线，**不宣称六端真机验收、绝不烧录字幕进 MP4/预览、绝不宣称任意 ASS 无损往返、绝不放行透明序列背景（`a != 1` 继续由 `parseOpaqueSequenceBackgroundRgba` / `SetSequenceBackgroundRgba` 严格拒绝 `TIMELINE_BACKGROUND_UNSUPPORTED`），也不宣称预览与导出整体已一致**。

---

## 1. 目标与选型对比

将 `e1d517cd` 新合入的两项纯 Dart 核心能力做成高对比深色工作台行内条（零弹窗、全触控目标 `>=48×48dp`）：

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两个独立纯 Flutter/Dart 行内组件：`caption_sidecar_roundtrip_audit_strip.dart` 与 `sequence_background_rgba_strip.dart`，分别直连 `auditCaptionSidecarRoundtrip` 与 `SetSequenceBackgroundRgba` / `parseOpaqueSequenceBackgroundRgba` | 零跨线改动、零平台 I/O 与 FFI、严格保留 fail-closed 阻断与诚实口径，与 Batch 9 零文件重叠 | **采用** |
| 方案 B | 弹窗展示往返漂移或绕过 `SetSequenceBackgroundRgba` 直接改写 `ProjectDocument` JSON | 违背行内优先、零弹窗与可逆编辑代数约束 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `e1d517cd`）

### Slice 1：字幕边车往返保真度与非整数帧漂移审计行内条（`caption_sidecar_roundtrip_audit_strip.dart`）
- **直连既有 API**（`package:studio_document/studio_document.dart`）：`auditCaptionSidecarRoundtrip`、`CaptionSidecarRoundtripAuditReport`、`CaptionRoundtripCueDiff`、`CaptionFormat`、`AssFontLayoutPolicy`。
- **精确对齐字段**：
  - `CaptionSidecarRoundtripAuditReport`：`format`、`ready`、`blockingIssues`、`sourceCueCount`、`roundtrippedCueCount`、`exactTextMatch`、`exactTimingMatch`、`lossless`、`maxStartDriftMs`、`maxEndDriftMs`、`quantizedCueIds`、`cueDiffs`、`exportWarnings`、`importWarnings`、`warningDescriptions`；
  - `CaptionRoundtripCueDiff`：`cueId`、`textExact`、`timingExact`、`startDriftMs`、`endDriftMs`。
- **交互与信息层级（行内、零弹窗、`>=48×48dp`）**：
  - 格式切换芯片（`SRT` / `WebVTT` / `ASS`，均 `>=48×48dp`）+ 「重新审计往返保真度」按钮（`>=48×48dp`）；
  - 保真度总览条：清晰区分 `ready` 与 `lossless`（绝不把有告警或量化漂移的往返虚报为无损），展示源/往返条目数、文本一致/时间码一致徽章与最大起止漂移（ms）；
  - 逐条漂移明细列表（高亮 `quantizedCueIds` 与漂移值）+ `blockingIssues`（`CAPTION_OVERLAP`、`ASS_EXPORT_FONT_POLICY_REQUIRED` 等）+ 中文告警列表；
  - 底部固定声明：「仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。」

### Slice 2：序列不透明画布背景色可逆编辑行内条（`sequence_background_rgba_strip.dart`）
- **直连既有 API**（`package:studio_document/studio_document.dart`）：`SetSequenceBackgroundRgba`、`parseOpaqueSequenceBackgroundRgba`、`EditOperation`。
- **精确对齐行为**：
  - 从 `document.toJson()['sequences'][0]` 读取当前 `id` 与 `backgroundRGBA`，展示实时色块与归一化 `[r, g, b, 1.0]` 数值；
  - 提供常用不透明深色/中性/影视画布预设色块按钮（黑 `#000000`、影院深灰 `#12151C`、白 `#FFFFFF`、纯绿幕 `#00FF00`、纯蓝幕 `#0000FF`，均 `>=48×48dp`）+ 行内 RGB（0–1）输入与「应用背景色」按钮（`>=48×48dp`）；
  - **严格不透明准入**：固定 `a == 1.0`（绝不提供 alpha 滑块或透明背景选项）；若外部输入或预设校验未通过 `parseOpaqueSequenceBackgroundRgba`（如越界、非有限数或 `a != 1`），行内阻断提示 `TIMELINE_BACKGROUND_UNSUPPORTED` 并禁用提交；
  - 点击应用时构造可逆编辑命令 `SetSequenceBackgroundRgba(sequenceId, <num>[r, g, b, 1.0])` 并通过 `onEmitOperation` 回调交由宿主命令栈执行（支持标准 Undo/Redo），零直接变更工程 JSON。

---

## 3. 计划改动文件与 TDD 矩阵（编码阶段仅新增 4 文件）

1. `packages/studio_editor_ui/lib/caption_sidecar_roundtrip_audit_strip.dart`
2. `packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`
3. `packages/studio_editor_ui/test/workbench/caption_sidecar_roundtrip_audit_strip_20261218_test.dart`（3 组：T1 SRT/VTT/ASS 切换与 29.97fps 量化漂移展示且 `lossless == false` 诚实呈现；T2 缺 `AssFontLayoutPolicy` 与 `CAPTION_OVERLAP` fail-closed 阻断展示；T3 `>=48×48dp`、零弹窗与绝不烧录/不宣称无损 ASS 声明）
4. `packages/studio_editor_ui/test/workbench/sequence_background_rgba_strip_20261218_test.dart`（3 组：T1 预设切换与自定义合法 RGB 发出精确 `SetSequenceBackgroundRgba` 可逆命令；T2 非法越界 RGB 行内阻断 `TIMELINE_BACKGROUND_UNSUPPORTED` 且零透明 alpha 控件；T3 `>=48×48dp` 与零弹窗）

---

## 4. 红线、自审清单与修改记录

| 检查项 | 自审结论 |
| --- | --- |
| 所有引用类型与字段是否已在 `e1d517cd` 实码逐一核对？ | 是：`CaptionSidecarRoundtripAuditReport`、`CaptionRoundtripCueDiff`、`SetSequenceBackgroundRgba`、`parseOpaqueSequenceBackgroundRgba` 全部已实码对齐。 |
| 是否零跨线改动、零禁用导入且与 Batch 9 零文件冲突？ | 是：仅限 `packages/studio_editor_ui/` 4 个新文件，零平台 I/O 与 FFI。 |
| 是否守住零弹窗、`>=48×48dp` 与关闭项红线？ | 是：绝不烧录字幕、绝不放行透明序列背景、绝不绕过可逆命令代数。 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增本文档。 |

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch10-caption-roundtrip-and-sequence-bg-plan-20261218.md` | 全文新增 | `e1d517cd` 已合入字幕边车往返审计（Batch 8）与可逆序列不透明背景色命令（PEC G16），UI 壳层尚未接入 | 起草纯文档规划（2 个独立纯 Flutter/Dart 行内条 + 6 组 TDD 用例，全部字段实码对齐，纯文档、零产品代码、未推送） | 推进 Studio 全量功能可达与工作台行内接线；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `ui-batch10-caption-roundtrip-and-sequence-bg-plan-20261218.md` | 基线记录 | 文档起草时标注基线 `e1d517cd` | 四家 4/4 通过后基于最新主线 `ae72acae` 按 TDD 先红后绿完成编码与 Linux 复测（按啾啾评审意见补准基线） | 对齐四步流程 Stage 3 与实际主线父提交 `ae72acae` |
