# 音频 V-024 / I-060 Slice 5 纯文档规划：V-024 资格证据包聚合与门禁前置阻断评估器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `ae72acae`（已合入 V-024 Slices 1–4 实码：`v024_limiter_qualification.dart`、`v024_bus_mix_preview_export_parity.dart`、`v024_automation_manual_gain_parity.dart`、`v024_ducking_loudness_parity.dart`）。
> **工作区 / 分支**：`/workspace/studio-audio-v024-slice5-plan-20261218` · `audio/v024-slice5-qualification-bundle-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_audio_dsp/` 纯 Dart 层聚合 Slices 1–4 的 Linux CPU 资格证据，并显式列出尚未满足的非 Linux / 跨端 / 审核级外部阻断门禁；**官方 `LimiterExportAdmission` 门禁纹丝不动，恒守 `defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`，绝不宣称默认导出已启用 Limiter、I-060/V-024 已关闭或六端真机已验收**。

---

## 1. 背景与当前缺口（对照 `ae72acae` 实码）

1. **已有能力**：
   - Slice 1 (`v024_limiter_qualification.dart`)：4× 真峰值 Limiter 基础资格报告；
   - Slice 2 (`v024_bus_mix_preview_export_parity.dart`)：多轨 Bus 混音 512/1024 分块预览与导出一致性；
   - Slice 3 (`v024_automation_manual_gain_parity.dart`)：自动化曲线 + 手动增益预览与导出一致性；
   - Slice 4 (`v024_ducking_loudness_parity.dart`)：AutoDucking + 三档 PlatformLoudnessPreset 预览与导出一致性。
2. **当前缺口**：
   - 四份独立报告分散在四个 harness 中，缺少一个**只读、确定性、不可篡改的统一 V-024 资格证据包聚合器**，以便：
     1. 一次性汇总 Slices 1–4 的 Linux CPU 实测结果与摘要指纹；
     2. 显式记录仍未满足的外部非 CPU 阻断条件（`PHYSICAL_DEVICE_LISTENING_PENDING`、`SIX_PLATFORM_PARITY_PENDING`、`PLATFORM_REVIEW_PENDING`、`OFFICIAL_GATE_FLIP_UNAUTHORIZED`），从代码层面证明「即使 Linux CPU 四项全绿，也不能静默放开默认导出 Limiter」；
     3. 对任一子切片失败或任何企图伪报 `defaultExportUsesLimiter == true` / `v024OfficialGateFlipped == true` 的输入严格 fail-closed。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 模块 `packages/studio_audio_dsp/lib/src/limiter/v024_qualification_evidence_bundle.dart`（+ `studio_audio_dsp.dart` 1 行导出），只读聚合 Slices 1–4 报告并输出确定性 `V024QualificationEvidenceBundle`（`studio.audio.v024QualificationBundle.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`（全端 Web-safe）；零改动官方 `LimiterExportAdmission` 与 Slices 1–4 既有文件；与 I-023 Slice 5（`packages/studio_sdk/`）及全部队友分支零文件冲突 | **采用** |
| 方案 B | 在 `LimiterExportAdmission` 中直接增加自动解锁开关 | 违反「不擅自放开官方 Limiter 导出门禁」红线 | 否决 |
| 方案 C | 用脚本拼接 4 份 JSON 文本而不做强类型校验 | 无法在 Dart/Web 层进行编译期与运行期 fail-closed 完整性校核 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **新增**：`packages/studio_audio_dsp/lib/src/limiter/v024_qualification_evidence_bundle.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
2. **更新**：`packages/studio_audio_dsp/lib/studio_audio_dsp.dart`（新增 1 行 `export 'src/limiter/v024_qualification_evidence_bundle.dart';`）
3. **新增**：`packages/studio_audio_dsp/test/v024_qualification_evidence_bundle_20261218_test.dart`

### 3.2 核心类型与契约
- `V024SliceEvidenceRecord`：`sliceId`（`'slice1'`..`'slice4'`）、`schema`、`passed`、`verifiedOnLinuxCpuOnly`、`defaultExportUsesLimiter`、`v024OfficialGateFlipped`、`evidenceSha256`。
- `V024QualificationEvidenceBundle`（`schema: 'studio.audio.v024QualificationBundle.v1'`）：
  - `allFourLinuxCpuSlicesPassed`（仅当 `slice1`–`slice4` 全部齐全、均 `passed == true` 且全部保持默认关门禁时为 `true`）；
  - `canFlipOfficialExportGate`（**恒为 `false`**，只读证据包绝不授权翻开官方门禁）；
  - `remainingBlockingGates`（确定性排序，默认恒包含 `OFFICIAL_GATE_FLIP_UNAUTHORIZED`、`PHYSICAL_DEVICE_LISTENING_PENDING`、`PLATFORM_REVIEW_PENDING`、`SIX_PLATFORM_PARITY_PENDING`，若任一子切片缺失或失败则额外追加 `SLICE_FAILED:<sliceId>` / `SLICE_MISSING:<sliceId>`）；
  - 固定诚实口径字段：`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`；
  - `bundleSha256`（基于确定性排序后的子切片摘要计算）与确定性 `toJson()`。
- `V024QualificationEvidenceBundleEvaluator.evaluate(List<V024SliceEvidenceRecord> records)`：
  - 重复 `sliceId`、未知 `sliceId`、空 `evidenceSha256` 时 fail-closed 抛 `ArgumentError`；
  - 任一子切片宣称 `defaultExportUsesLimiter == true` 或 `v024OfficialGateFlipped == true` 时 fail-closed 抛 `ArgumentError`（绝不容忍偷开官方门禁的伪造证据）。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 汇总真实 Slices 1–4 实跑输出产出确定性证据包 | 四项 Linux CPU 切片全部 `passed == true`，`allFourLinuxCpuSlicesPassed == true`，但 `canFlipOfficialExportGate == false`、`remainingBlockingGates` 包含全部 4 项外部阻断门禁，且双次 `jsonEncode(bundle.toJson())` 与 `bundleSha256` 逐字节一致 |
| T2 | 任一子切片缺失或失败时严格阻断 | 缺 `slice3` 或 `slice4.passed == false` 均返回 `allFourLinuxCpuSlicesPassed == false`、`canFlipOfficialExportGate == false` 并精确列出 `SLICE_MISSING:slice3` / `SLICE_FAILED:slice4` |
| T3 | Fail-closed 负向矩阵与官方门禁纹丝不动 | 重复/未知 `sliceId`、空 `evidenceSha256` 或伪造 `defaultExportUsesLimiter: true` / `v024OfficialGateFlipped: true` 均抛 `ArgumentError`；官方 `LimiterExportAdmission` 默认导出策略仍保持未启用 Limiter |

验证命令（编码阶段执行）：
- `rg -n "import 'dart:io|import 'dart:ffi|import 'package:flutter/" packages/studio_audio_dsp/lib/src/limiter/v024_qualification_evidence_bundle.dart`（0 命中）
- `dart analyze` 涉及 3 个 Dart 文件（0 issues）
- `dart test packages/studio_audio_dsp/test/v024_*.dart` 全量 V-024 联跑

---

## 5. 红线与边界
- **不改官方门禁**：零改动 `LimiterExportAdmission`、默认导出路径、`SetAudioTrackState`、`syncLock`、`packages/studio_varispeed_probe/`。
- **零跨线改动**：零触碰 Pulse 主循环、`packages/studio_document/`、`packages/studio_editor_ui/`、`packages/studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 6. 自审清单

| 检查项 | 结论 |
| --- | --- |
| 是否纯 Dart、Web-safe（零 `dart:io`/`dart:ffi`/`package:flutter/`）？ | 是。 |
| 是否与 I-023 Slice 5（`23b4f05f`）及全部队友分支零文件冲突？ | 是。 |
| 是否从结构上阻断「Linux CPU 4 切片全绿即偷开默认 Limiter 门禁」？ | 是：`canFlipOfficialExportGate` 恒为 `false`，且对伪造门禁标志 fail-closed 抛错。 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增本文档。 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `v024-qualification-evidence-bundle-plan-20261218.md` | 全文新增 | V-024 Slices 1–4 各自产出独立 Linux CPU 报告，缺少统一只读证据包与外部非 CPU 阻断门禁清单 | 基于 `ae72acae` 起草纯 Dart `V024QualificationEvidenceBundleEvaluator` 规划（`studio.audio.v024QualificationBundle.v1`，3 文件、3 组 TDD 用例、门禁前置阻断）；纯文档、零产品代码、未推送 | 推进 V-024 / I-060 诚实证据聚合闭环且严守默认关门禁；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `v024-qualification-evidence-bundle-plan-20261218.md` | §7 修改记录（R2） | 规划基线记录为 `ae72acae`（未编码） | 四家全票（4/4）通过后，基于最新主线 `cc3c75ee` 完成先红后绿 TDD 编码与云端 Linux 全量 V-024 回归验证（`v024_qualification_evidence_bundle.dart` + `studio_audio_dsp.dart` 导出 + T1–T3 单测） | 对齐实际编码基线 `cc3c75ee` 并保留规划文档修改记录 |
