# 字幕导出 Batch 11 纯文档规划：SRT / WebVTT / ASS 跨格式样式子集与降级差异审计器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `cc3c75ee`（与我方待合入 Batch 10 代码 `8c4eac14` 零文件冲突）。
> **工作区 / 分支**：`/workspace/studio-caption-batch11-plan-20261218` · `caption/batch11-style-subset-audit-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_document/` 纯 Dart 层提供 SRT / WebVTT / ASS 三格式样式子集与降级透明化审计（零 `dart:io`/`dart:ffi`/`package:flutter/`），编码阶段仅在云端 Linux 本地纯 Dart 测试；**绝不把字幕或标记烧录进 MP4 或预览帧，绝不宣称任意 ASS 无损往返、全端真机验收或预览与导出整体一致**。

---

## 1. 背景与当前缺口（对照 `cc3c75ee` 实码）

1. **已有能力**：
   - `caption_sidecar_preflight.dart` 与 `caption_sidecar_bundle.dart` 提供单/多格式边车导出预检与 ASS 字体回退覆盖审计；
   - `caption_sidecar_roundtrip_audit.dart`（Batch 8）与 `caption_bilingual_sidecar_audit.dart`（Batch 9）提供往返文本与非整数帧时间码漂移审计；
   - `caption_overlap_conflict_audit.dart`（Batch 10，4/4 已审待合入）提供入库前重叠字幕与 ASR 手改碰撞只读审计。
2. **当前缺口**：
   - 当用户为字幕设置了字体、描边/阴影、对齐位置、动效覆写或混合脚本（CJK + RTL + Emoji + 换行）并准备导出为 **SRT / WebVTT / ASS** 时，缺少一个**统一的跨格式样式子集与降级差异矩阵审计器**，在导出前一次性诚实告知：
     1. 每种格式会**保留**哪些能力、会**降级**哪些能力（如字体回退、非整数帧毫秒量化）、会**明确丢弃**哪些样式/动效字段（如 SRT 丢弃全部字体与描边/动效，WebVTT 丢弃 ASS 专有描边/字体族/动效覆写）；
     2. 在 ASS 导出缺失 `AssFontLayoutPolicy` 或缺失所需脚本覆盖时严格 fail-closed 阻断，而 SRT/WebVTT 保持独立结果隔离不被 ASS 字体策略连坐阻断。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_document/lib/caption_style_subset_audit.dart`（+ `studio_document.dart` 1 行导出），组合复用 `CaptionFormat` 与 `AssFontLayoutPolicy.resolve`，输出确定性 `CaptionStyleSubsetAuditReport`（`studio.captionStyleSubsetAudit.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`（全端 Web-safe）；零改动既有 `CaptionStore` 与导出器；与 Batch 10 代码零文件冲突；结构化差异矩阵便于工作台 UI 直接消费 | **采用** |
| 方案 B | 在 `caption_sidecar_bundle.dart` 内直接塞入跨格式能力对比表 | 混杂实际边车导出与导出前样式子集能力矩阵审计职责，扩大回归面 | 否决 |
| 方案 C | 在 `studio_editor_ui` 内硬编码三种格式支持清单 | 业务能力口径下沉不足，Web/CLI/SDK 无法复用同一套权威审计逻辑 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **新增**：`packages/studio_document/lib/caption_style_subset_audit.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
2. **更新**：`packages/studio_document/lib/studio_document.dart`（新增 1 行 `export 'caption_style_subset_audit.dart';`）
3. **新增**：`packages/studio_document/test/caption_style_subset_audit_20261218_test.dart`

### 3.2 核心类型与契约
- `CaptionStyleProfileInput`：声明待审计字幕轨的样式特征（`fontFamily`、`fontSize`、`hasOutlineOrShadow`、`hasCustomAlignment`、`hasMotionOverrides`、`hasRtlText`、`hasEmoji`、`hasMultiline`、`usesNonIntegerFrameRate`、`sampleText`）。
- `CaptionFormatSubsetAudit`（每个目标格式一条）：
  - `format`（`CaptionFormat.srt` / `vtt` / `ass`）、`ready`、`blockingIssues`；
  - `preservedCapabilities`、`degradedCapabilities`、`droppedCapabilities`（确定性排序）；
  - `warningCodes`（如 `SRT_DROPS_FONT_AND_STYLE`、`VTT_DROPS_ASS_OUTLINE_AND_MOTION`、`NON_INTEGER_FPS_TIMECODE_QUANTIZED`、`ASS_FONT_FALLBACK_SUBSTITUTED`、`ASS_MOTION_SUBSET_ONLY`）；
  - `losslessStylePreservation`（存在任何降级或丢弃时严格为 `false`，且任意含动效覆写或字体回退的 ASS 绝不宣称无损）；
  - `toJson()`。
- `CaptionStyleSubsetAuditReport`（`schema: 'studio.captionStyleSubsetAudit.v1'`）：
  - `formats`（覆盖请求的目标格式列表，按确定性顺序输出）；
  - 固定诚实口径字段：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`；
  - 确定性 `toJson()`。
- Fail-closed 校验：目标 `formats` 为空或 `fontSize <= 0` / 非有限数时抛 `ArgumentError`；ASS 请求缺少 `fontPolicy` 或缺少样本所需脚本覆盖时在 ASS 项记录阻断（`ASS_EXPORT_FONT_POLICY_REQUIRED` / `ASS_FONT_SCRIPT_COVERAGE_MISSING`），同时不阻断同次审计的 SRT/WebVTT。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 全特性样本（CJK + RTL + Emoji + 换行 + 29.97fps + 描边/对齐/动效覆写）跨 SRT/VTT/ASS 审计 | SRT 明确列出丢弃字体/描边/对齐/动效；VTT 明确列出丢弃 ASS 描边/字体族/动效；ASS 在提供有效 `AssFontLayoutPolicy` 时 `ready == true`，发生字体回退或含动效覆写时诚实标 `losslessStylePreservation == false`；双次 `jsonEncode(report.toJson())` 字节一致 |
| T2 | 格式隔离与 fail-closed 阻断 | 缺失 `fontPolicy` 或缺少脚本覆盖时仅 ASS 项 `ready == false` 并附明确阻断码，同次审计的 SRT/WebVTT 保持 `ready == true` |
| T3 | Fail-closed 参数矩阵 | 空 `formats`、`fontSize <= 0`、`NaN/Infinity` 均抛 `ArgumentError`；固定诚实口径字段（`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`）恒成立 |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_document/` 纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`；
- [x] 绝不烧录字幕进 MP4 或预览帧，绝不宣称任意 ASS 无损往返；
- [x] 零触碰 `CaptionStore`、`studio_editor_ui`、音频、跨端、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/caption-batch11-style-subset-audit-plan-20261218.md` 全文 | 无 | 初版完成：定义跨格式样式子集与降级差异矩阵契约、TDD 矩阵与自审清单（基线 `cc3c75ee`） | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/caption-batch11-style-subset-audit-plan-20261218.md` §6 | 规划阶段基线 `cc3c75ee`（无编码记录） | 四方互审 4/4 通过后基于最新主线 `8e5910fe` 按先红后绿 TDD 完成 `caption_style_subset_audit.dart` + `studio_document.dart`（+1 导出）+ `caption_style_subset_audit_20261218_test.dart` 编码与云端 Linux 全量字幕回归 | 四方 4/4 审定后进入 TDD 编码与送审 |
