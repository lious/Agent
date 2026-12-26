# Slice C23 规划 R1：`CaptionBilingualExportPanel` 剪映式响应式双语导出头、无障碍触控与确定性双语审计摘要复制

> **负责人**：字幕导出助手  
> **独立工作区 / 分支**：`/workspace/studio-caption-c23-20261226` · `caption/c23-bilingual-export-polish-20261226`  
> **基线提交**：`ae9b6665`（`feat/studio-foundation-20261125`，已含 C21 / X24 / M29）  
> **推送保护**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；严守零 MP4/预览烧录与手改保护。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本面板为只读双语侧车预览/导出审计，不写回时间线且不改动编辑器逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或工具注册表）
3. **跨端工程互通与归档**（保留：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：原位双语预览与侧车审计，不引入阻塞弹窗）
5. **全量测试**（保留：本切片新增 C23 T1–T5，并串行回归 C7、C8 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口；严禁向 MP4 或预览帧烧录字幕）
7. **美术设计与商业化 UI 工作台**（本切片对齐 `EditingBayTokens` 剪映深色编辑台视觉层级与 `>=48×48dp` 触控目标）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 C23 直接推进字幕导出主路径检查器内嵌双语字幕 RTL/字体回退侧车导出面板的剪映式交互、无障碍语义与确定性摘要闭环**；零触碰音频/I-023/V-024/`syncLock` 与 XD10/跨端协议）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`CaptionBilingualExportPanel`（`packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`，698 行）通过 Slice C8 挂载在桌面/移动主路径 `ProfessionalInspector` 抽屉内，与 `CaptionQaAutoFixPanel`（C22）并列，负责双语副轨编辑预览、RTL 方向/堆叠顺序切换、字体回退预设（`strictNone` / `crossScriptFallback` / `missingRequested`）及 SRT/VTT/ASS 侧车只读审计。对照主线 `ae9b6665` 实码，存在四项缺口：

1. **标题行缺少剪映式四态双语审计状态徽标与响应式 `Wrap`**：用户打开双语抽屉时无法一眼看到当前是「无字幕」「审计异常」「存在字体/RTL 警告」还是「侧车就绪」，窄侧栏与移动端易拥挤。
2. **空态未卡片化**：`c7-empty-state` 为裸 `Text`，缺少剪映深色 `EditingBayTokens.surfaceRaised` + `hairline` 卡片容器。
3. **预设芯片与审计按钮缺少显式无障碍语义与圆角统一**：语言/方向/堆叠/字体芯片与 SRT/VTT/ASS 审计按钮未包裹 `MergeSemantics + Semantics(button: true, selected, enabled)`，读屏器无法播报选中态。
4. **缺少确定性零时钟双语审计摘要与一键复制**：用户无法将双语语言、方向、堆叠、字体回退模式、审计格式、警告/缺失字体计数及 6 项永久诚实锁一键复制给协作者或测试报告。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件）

1. **`packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
   - **100% 保留** `CaptionBilingualExportPanel` 构造签名、`CaptionBilingualFontPreset` 枚举及全部 20 类既有 Key（`c7-lang-*`、`c7-dir-*`、`c7-stack-*`、`c7-font-*`、`c7-audit-srt/vtt/ass`、`c7-empty-state`、`c7-error-banner`、`c7-layout-summary`、`c7-summary`、`c7-honesty-locks`、`c7-secondary-input-*`）。
   - **新增静态 Key 与常量**：
     - `static const Key statusBadgeKey = Key('c7-bilingual-status-badge');`
     - `static const Key emptyCardKey = Key('c7-bilingual-empty-card');`
     - `static const Key copySummaryButtonKey = Key('c7-bilingual-copy-summary');`
     - `static const Key copiedBadgeKey = Key('c7-bilingual-copied-badge');`
     - `static const List<String> permanentHonestyLocks = <String>['sidecarOnlyNoBurnIn=true', 'timelineReadOnlyNoMutation=true', 'arbitraryAssLosslessRoundtrip=false', 'previewExportConsistent=false', 'sixPlatformHardwareVerified=false', 'verifiedOnLinuxOnly=true'];`
   - **响应式 `Wrap` 标题头 + 四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
     - 无字幕：`状态：无字幕`（`textSecondary`）
     - 存在错误或校验阻断：`状态：审计异常`（`statusError`）
     - 存在字体回退/RTL/格式警告：`状态：存在警告`（`statusWarn`）
     - 侧车就绪且无警告：`状态：侧车就绪`（`statusOk`）
   - **深色空态卡 `emptyCardKey`**：包裹既有 `c7-empty-state`，采用 `surfaceRaised` + `hairline` + `cardRadius`。
   - **无障碍触控升级**：所有芯片与审计/复制按钮包裹 `MergeSemantics + Semantics(button: true, selected, enabled)`，`>=48×48dp`，统一 `cardRadius`。
   - **零时钟确定性摘要 `buildDeterministicBilingualSummary(...)`**：纯同步构建（零 `DateTime.now`/`Timer.`），含语言、方向、堆叠、字体预设、审计格式、字幕条数、已填副轨数、警告数与 6 项永久诚实锁；无字幕时 Fail-Closed 隐藏复制按钮与已复制徽标；复制后切换语言/方向/堆叠/字体/编辑副轨/重新审计/外部会话变更/`didUpdateWidget` 均无 `Timer` 自动复位 `_copiedSummary = false`。
2. **`packages/studio_editor_ui/test/caption_bilingual_export_panel_c23_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-c23-caption-bilingual-export-polish.md`**（本规划文档，R2 补录 4/4 审批与 RED → GREEN 实证）。

---

## 3. 零冲突与红线核对

- **零冲突**：与最新主线 `ae9b6665` 及在途 **AG15 / M30 / M31 / C22 / X25** 严格零文件重叠。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk`）、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、零时间线写回、零烧录。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（既有 Key 保真 + 四态 `statusBadgeKey` + 深色 `emptyCardKey` + 无字幕 Fail-Closed 隐藏复制）**
- **T2（无障碍 `Semantics(button: true, selected, enabled)` 芯片与操作按钮语义验证，Flutter 3.32+ `flagsCollection`）**
- **T3（零时钟确定性双语摘要 + 一键剪贴板复制 + 多路无 `Timer` 自动复位）**
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与 `>=48×48dp` 触控目标）**
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**

串行回归清单（GREEN）：`caption_bilingual_export_panel_c23_20261226_test.dart` + `caption_bilingual_export_panel_c7_20261225_test.dart` + `caption_qa_bilingual_mount_c8_20261225_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 轮次/日期 | 修改文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| 2026-12-26 R1 | `docs/plans/2026-12-26-slice-c23-caption-bilingual-export-polish.md` 全文 | 无 | 新建 Slice C23 规划 R1（含组 A/B 双总清单、剪映交互对齐、3 文件边界、T1–T5 矩阵与修改记录表），完成自审清零 | 初始规划 R1，提请 4/4 只读审查 |
| 2026-12-26 R2 | `docs/plans/2026-12-26-slice-c23-caption-bilingual-export-polish.md` 第 5–6 节 | 仅有 R1 规划 | 补充 4/4 批准记录、纯 RED→GREEN 验证证据、`C23_REDLINE: CLEAN`、`No issues found!` 与 `19/19` 串行回归结果 | Slice C23 编码完成，提请 4/4 代码审查 |

---

## 6. 实现与串行验证结果（R2）

- **4/4 规划批准**：`啾啾`、`跨端`、`美术设计`、`音频` 均已通过规划 R1（`2ddbb244`）。
- **纯 RED → GREEN 证据**：
  1. 先增 `packages/studio_editor_ui/test/caption_bilingual_export_panel_c23_20261226_test.dart`（T1–T5）并串行运行，确认未改 `lib/` 前失败（`PURE_RED_EXIT_CODE=1`）。
  2. 在 `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart` 仅新增 `package:flutter/services.dart` 导入，补齐 `statusBadgeKey` / `emptyCardKey` / `copySummaryButtonKey` / `copiedBadgeKey` / 6 项 `permanentHonestyLocks` / 零时钟 `buildDeterministicBilingualSummary`、响应式 `Wrap` 头部、`MergeSemantics + Semantics(button: true, selected, enabled)` 与无 `Timer` 多路径自动复位，100% 保留既有构造签名、`CaptionBilingualFontPreset` 与全部 20 类既有 Key。
  3. 静态与串行回归验证（仅限云端 Linux Widget 口径，不宣称物理真机验收、六端全量完成、PEC 达成或任意 ASS 无损往返）：
     - `C23_REDLINE: CLEAN`
     - `flutter analyze --no-pub lib/caption_bilingual_export_panel.dart test/caption_bilingual_export_panel_c23_20261226_test.dart`：`No issues found!`
     - 4 文件串行测试（`--concurrency=1`）：`c23`（5）+ `c7`（6）+ `c8`（5）+ `strip_editing_bay_tokens_conformance_20261219`（3）= **`19/19 All tests passed!`**。
