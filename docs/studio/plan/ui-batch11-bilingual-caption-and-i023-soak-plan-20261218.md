# Studio P0 UI Batch 11 纯文档规划：双语字幕边车审计条 & I-023 多轮 Pulse Soak 门禁诊断条（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、跨端）互审 4/4 通过后再基于届时最新主线按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8e484c1b`**（已合入字幕导出 Batch 9 `f3534e96`、美术设计 UI Batch 9 `a5b72f49`、音频 I-023 Slice 5 `7b9baf49`、跨端 Batch 13 `4e09b1b9`、美术设计 UI Batch 10 `8e484c1b`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch11-plan-20261218` · `art/ui-batch11-bilingual-caption-and-i023-soak-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_editor_ui/`（纯 Flutter/Dart，零平台 I/O、零 FFI，与全体队友在研/待审分支零文件冲突）。
> **诚实口径**：本批仅在云端 Linux 本地通过 `dart analyze` + `flutter test --no-pub` 验证 UI 接线，**不宣称六端真机验收、绝不烧录双语字幕进 MP4/预览、绝不宣称任意 ASS 无损往返、绝不宣称 I-023 已关闭或真机物理声卡已验收，也不提供任何关闭诚实口径条或绕过 `minRequiredRuns >= 5` 的开关**。

---

## 1. 目标与选型对比

将主线 `8e484c1b` 中已合入的两项纯 Dart 核心能力做成高对比深色工作台行内条（零弹窗、全触控目标 `>=48×48dp`）：

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两个独立纯 Flutter/Dart 行内组件：`caption_bilingual_sidecar_audit_strip.dart`（直连 `auditBilingualCaptionSidecar`）与 `audio_i023_multi_run_soak_strip.dart`（直导纯 Dart 子库 `package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart`，绝不导入含平台 I/O 的 `studio_sdk.dart` barrel） | 全端 Web-safe、零跨线改动、严格保留 fail-closed 阻断与不可关闭诚实口径条 | **采用** |
| 方案 B | 弹窗展示双语字体覆盖或从 `studio_sdk.dart` barrel 间接引入 I-023 评估器 | 违反零弹窗与 Web-safe 红线 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `8e484c1b`）

### Slice 1：双语字幕边车预检与字形/安全区/往返审计行内条（`caption_bilingual_sidecar_audit_strip.dart`）
- **直连既有 API**（`package:studio_document/studio_document.dart` 与 `package:studio_contracts/studio_contracts.dart`）：`auditBilingualCaptionSidecar`、`BilingualCaptionSidecarAuditReport`、`BilingualSubtitleTrack`、`BilingualStack`、`CaptionFormat`、`AssFontLayoutPolicy`、`BilingualLayoutRequest`。
- **精确对齐字段**：
  - `BilingualCaptionSidecarAuditReport`：`format`、`stack`、`ready`、`blockingIssues`、`cueCount`、`roundtrippedCueCount`、`primaryScripts`、`secondaryScripts`、`combinedScripts`、`missingScripts`、`hasRtl`、`hasEmoji`、`resolvedAssFontFamily`、`fallbackFontUsed`、`layoutChecked`、`layoutCompressed`、`layoutClamped`、`exactTextMatch`、`exactTimingMatch`、`lossless`、`maxStartDriftMs`、`maxEndDriftMs`、`quantizedCueIds`、`exportWarnings`、`importWarnings`、`warningDescriptions`。
- **交互与信息层级（行内、零弹窗、`>=48×48dp`）**：
  - 格式切换芯片（`SRT` / `WebVTT` / `ASS`）+ 堆叠方向切换芯片（`secondaryBelow` / `secondaryAbove`）+ 「重新审计双语边车」按钮（均 `>=48×48dp`）；
  - 总览与文字脚本覆盖区：明确区分 `ready` 与 `lossless`，展示主/副/合并/缺失脚本列表、`hasRtl`/`hasEmoji` 徽章、`resolvedAssFontFamily`/`fallbackFontUsed` 与安全区布局状态（`layoutChecked`/`layoutCompressed`/`layoutClamped`）；
  - 阻断项（`blockingIssues`）、量化漂移（`maxStartDriftMs`/`maxEndDriftMs`/`quantizedCueIds`）与告警列表（`warningDescriptions`）；
  - 底部固定声明：「仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。」

### Slice 2：I-023 多轮 PulseAudio 启动/恢复 Underrun Soak 门禁诊断行内条（`audio_i023_multi_run_soak_strip.dart`）
- **直导纯 Dart Web-safe 子库**（加 `// ignore: implementation_imports`，零平台 I/O）：
  - `package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart`
  - `package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart`
- **精确对齐字段**：
  - `I023PulseMultiRunSoakEvaluator.evaluate(runs, minRequiredRuns: ...)`、`I023PulseSoakRunInput`、`I023PulsePhaseSoakSummary`（`phase`、`affectedRunCount`、`affectedRunIds`、`totalUnderruns`、`maxSingleRunUnderruns`）、`I023PulseMultiRunSoakReport`（`totalRuns`、`minRequiredRuns`、`passedRuns`、`failedRuns`、`intermittencyRate`、`soakGatePassed`、`failureReasons`、`phaseSummaries`，以及五项硬编码诚实字段 `clockSource`、`physicalPresentationVerified`、`i023Closed`、`verifiedOnLinuxNullSinkOnly`、`singleRunPassIsSufficient`）。
- **交互与信息层级（行内、零弹窗、纯只读、`>=48×48dp`）**：
  - 顶部固定不可关闭五项诚实口径条（逐项展示 `clockSource: pulse-service-noninterpolated`、`physicalPresentationVerified: false`、`i023Closed: false`、`verifiedOnLinuxNullSinkOnly: true`、`singleRunPassIsSufficient: false`）；
  - 门禁总览卡（`soakGatePassed`、`totalRuns / minRequiredRuns`、`passedRuns`、`failedRuns`、`intermittencyRate` 与 `failureReasons`，含 `< 5` 轮时 `INSUFFICIENT_SOAK_RUNS` 反粉饰阻断）+ 五阶段多轮汇总表 + 「重新评估多轮 Soak」按钮（`>=48×48dp`）；
  - Fail-closed 异常捕获卡：当输入 `minRequiredRuns < 5`、空/重复 `runId` 或伪造 `clockSource` 触发 `ArgumentError` 时，行内明确阻断展示错误，零静默兜底；绝不提供 `Switch` / `Checkbox` / `Slider` 或任何写入开关。

---

## 3. 计划改动文件与 TDD 矩阵（编码阶段仅新增 4 文件）

1. `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`
2. `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`
3. `packages/studio_editor_ui/test/workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart`（3 组：T1 SRT/VTT/ASS 与堆叠方向切换、双语脚本/RTL/Emoji 与漂移展示；T2 缺 `AssFontLayoutPolicy` 或缺失脚本 fail-closed 阻断展示；T3 `>=48×48dp`、零弹窗与绝不烧录/不宣称无损 ASS 声明）
4. `packages/studio_editor_ui/test/workbench/audio_i023_multi_run_soak_strip_20261218_test.dart`（3 组：T1 `< 5` 轮反粉饰 `INSUFFICIENT_SOAK_RUNS` 与 5 轮间歇 underrun 五阶段汇总展示；T2 `minRequiredRuns < 5` / 重复 `runId` / 伪造 `clockSource` fail-closed 行内拦截；T3 五项不可关闭诚实口径条、零 `Switch`/`Checkbox`/`Slider`、`>=48×48dp` 与零弹窗）

---

## 4. 红线、自审清单与修改记录

| 检查项 | 自审结论 |
| --- | --- |
| 所有引用类型与字段是否已在 `8e484c1b` 实码逐一核对？ | 是：`auditBilingualCaptionSidecar` / `BilingualCaptionSidecarAuditReport` 与 `I023PulseMultiRunSoakEvaluator` / `I023PulseMultiRunSoakReport` 全部已逐字核对。 |
| 是否全端 Web-safe、零跨线改动且与队友分支零冲突？ | 是：仅限 `packages/studio_editor_ui/` 4 个新文件，音频条直导纯 Dart 子库不碰 `studio_sdk.dart` barrel。 |
| 是否守住零弹窗、`>=48×48dp` 与诚实口径红线？ | 是：绝不烧录字幕、绝不关闭诚实口径条、绝不提供绕过 5 轮 soak 门禁或写入开关。 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增本文档。 |

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch11-bilingual-caption-and-i023-soak-plan-20261218.md` | 全文新增 | `8e484c1b` 已合入双语字幕边车审计（字幕导出 Batch 9）与 I-023 多轮 Pulse Soak 评估器（音频 Slice 5），UI 壳层尚未接入 | 起草纯文档规划（2 个独立纯 Flutter/Dart 行内条 + 6 组 TDD 用例，全部字段实码对齐，纯文档、零产品代码、未推送） | 推进 Studio 全量功能可达与工作台行内接线；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `ui-batch11-bilingual-caption-and-i023-soak-plan-20261218.md` | R2 编码基线与枚举对齐 | 规划基线 `8e484c1b`，文本曾写 `secondaryAbove` | 四方通过（4/4）后基于最新主线 `8e5910fe` 按先红后绿 TDD 编码；堆叠枚举严格对齐 `studio_contracts` 实码 `BilingualStack.secondaryBelow` / `BilingualStack.primaryBelow` | 严格遵循先红后绿与实码逐字对齐 |
