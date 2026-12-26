# Slice C24 规划 R1：`CaptionMotionImportPanel` 剪映式动效与旁路导入/ASR 安全合并工作台打磨

- **基线**：`feat/studio-foundation-20261125` @ `ffc7a8f3`
- **工作区 / 分支**：`/workspace/studio-caption-c24-20261226` · `caption/c24-motion-import-polish-20261226`（`origin push=DISABLED`）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动，齐 4/4 审查前严禁编码）
- **验证口径**：仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；零 MP4 / 预览烧录。

---

## 0. 组 A / 组 B 双总清单（完整保留）

### 组 A（平台底座与核心主线）
1. **Undo/Redo**：保持既有 `SetCaptionMotion` / `SetCaptions` 1 步可撤销语义，本切片不改命令逆操作矩阵。
2. **Agent 时间线路由**：AG1–AG15 已合入，AG16 在途；本切片不触碰 Agent 路由文件。
3. **跨端工程互通与归档**：X23–X25 已合入，X26 在途；本切片不触碰 XD10/跨端协议。
4. **后台任务中心**：保持独立，本切片不新增后台任务。
5. **全量测试**：补齐 C24 T1–T5 并串行回归 C3 + C5 + C8 + EditingBayTokens Conformance。

### 组 B（产品与专项收口）
6. **时间线预览与导出一致（PEC）**：诚实锁保持 `previewExportConsistent=false`，不宣称 PEC 达成。
7. **美术设计与商业化 UI 工作台**：本切片复用 `EditingBayTokens` 深色编辑台层级，不改主题文件。
8. **音频 / 字幕 / 跨端三条专项线收口**：**本切片直接推进 I-010 字幕导出专项线**（已挂载在 `ProfessionalInspector` 的 `CaptionMotionImportPanel` 剪映式交互、无障碍语义与零时钟确定性摘要升级）。
9. **六端全量可视化交互测试**：在云端 Linux 下覆盖 `1280×800` / `390×844` / `844×390` 三视口零溢出与 `>=48×48dp` 触控，但不宣称六端物理真机完成。

---

## 1. 剪映（CapCut）字幕动效与外挂导入交互对齐

对照 `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`（593 行，C3）现有实码，按剪映「文本 → 动画 / 导入字幕」的直觉补齐以下体验：
1. **顶部一屏感知（响应式 `Wrap` 头 + 四态语义徽标 `statusBadgeKey`）**：
   - 将原纯文本标题行升级为响应式 `Wrap`（标题 + `statusBadgeKey` + 复制摘要控件），窄屏自动换行零 `RenderFlex` 溢出。
   - `statusBadgeKey`（`Semantics(liveRegion: true)`）按优先级呈现四态：
     - 动效或导入状态为错误（`_motionIsError || _importIsError`）：`状态：操作异常`（`statusError`）
     - 当前时间线无字幕（`cues.isEmpty`）：`状态：无字幕`（`textSecondary`）
     - 当前选中字幕已配置动效（`selectedCue?.motion != null`）：`状态：已设动效`（`statusOk`）
     - 当前选中字幕尚未配置动效：`状态：待设动效`（`statusInfo`）
2. **空时间线深色引导卡（`emptyCardKey`）**：
   - 无字幕时用 `EditingBayTokens.surfaceRaised` + `hairline` + `cardRadius` 包裹空态引导（保留原引导文案，明确告知「动效预设需先有字幕，下方可直接导入 SRT/VTT/ASS 外挂字幕」），避免散落裸文本。
3. **剪映式内联筹码与读屏无障碍语义**：
   - 升级 `_touchChip` 与底部操作按钮，统一用 `MergeSemantics` + `Semantics(button: true, selected, enabled)` 显式暴露选中态与按钮语义（Flutter 3.32+ `flagsCollection` 可测），全部保持 `>=48×48dp` 触控目标、零弹窗。
4. **一键复制零时钟确定性动效/导入摘要（`copySummaryButtonKey` / `copiedBadgeKey`）**：
   - 新增 `static String buildDeterministicMotionImportSummary(...)`（零 `DateTime.now()`，输出格式固定，包含 `cueCount`、`selectedCueId`、`hasMotion`、`importFormat`、`mergeMode`、`manualProtectedCount`、`motionIsError`、`importIsError` 及全部 6 项 `permanentHonestyLocks`）。
   - **Fail-Closed 隐藏**：当时间线无字幕且草稿为空、无导入状态时隐藏复制控件，不提供空摘要复制。
   - **无 `Timer` 多路径自动复位**：切换字幕筹码、应用/清除动效预设、切换格式/合并模式、修改导入文本草稿、执行手动/ASR 合并，或外部 `session`/`controller` 变更时，自动清除 `_copiedSummary` 状态，严禁使用 `Timer.`。

---

## 2. 公开符号与向后兼容清单

- **100% 保留**：
  - `CaptionMotionImportPanel({super.key, required this.controller, this.assFontPolicy})` 构造签名。
  - 全部 19 类既有 Key 与诚实徽标：`caption-motion-import-panel`、`c3-cue-chip-${cue.id}`、`c3-motion-summary`、`c3_motion_preset_fade_in`、`c3_motion_preset_slide_up`、`c3_motion_preset_fade_out`、`c3_motion_preset_karaoke`、`c3_motion_clear`、`c3-motion-status`、`c3_format_srt`、`c3_format_vtt`、`c3_format_ass`、`c3_mode_replace_unlocked`、`c3_mode_append`、`c3_mode_strict`、`c3_import_text_field`、`c3_import_apply_manual`、`c3_import_apply_asr`、`c3-import-status`，以及 3 枚既有徽标文案（`captionBurnIn == false`、`arbitraryAssLosslessRoundtrip == false`、`previewExportConsistent == false`）。
- **新增静态符号（挂在 `CaptionMotionImportPanel`）**：
  - `static const Key statusBadgeKey = Key('c3-motion-import-status-badge');`
  - `static const Key emptyCardKey = Key('c3-motion-import-empty-card');`
  - `static const Key copySummaryButtonKey = Key('c3-motion-import-copy-summary');`
  - `static const Key copiedBadgeKey = Key('c3-motion-import-copied-badge');`
  - `static const List<String> permanentHonestyLocks = <String>['sidecarOnlyNoBurnIn=true', 'asrNeverOverwritesManualEdits=true', 'arbitraryAssLosslessRoundtrip=false', 'previewExportConsistent=false', 'sixPlatformHardwareVerified=false', 'verifiedOnLinuxOnly=true'];`
  - `static String buildDeterministicMotionImportSummary({...})`

---

## 3. 严格 3 文件边界与红线

编码阶段仅允许修改/新增以下 3 个文件：
1. `packages/studio_editor_ui/lib/caption_motion_import_panel.dart`（仅新增 `package:flutter/services.dart` 导入）
2. `packages/studio_editor_ui/test/caption_motion_import_panel_c24_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-c24-caption-motion-import-polish.md`（R2 补录验证证据与修改记录）

- **零冲突**：与最新主线 `ffc7a8f3` 及在途 **C23 / M32 / X26 / AG16** 严格零文件重叠。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk`）、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、ASR 永不覆盖手改字段、零 MP4 / 预览烧录。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（既有 Key 保真 + 四态 `statusBadgeKey` + 深色 `emptyCardKey` + 空态 Fail-Closed 隐藏复制）**
- **T2（无障碍 `Semantics(button: true, selected, enabled)` 芯片与操作按钮语义验证，Flutter 3.32+ `flagsCollection`）**
- **T3（零时钟确定性摘要 + 一键剪贴板复制 + 多路径无 `Timer` 自动复位）**
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与 `>=48×48dp` 触控目标）**
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**

串行回归清单（GREEN）：`caption_motion_import_panel_c24_20261226_test.dart` + `caption_motion_import_panel_c3_20261225_test.dart` + `workbench_mount_c3_m5_20261225_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 轮次/日期 | 修改文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| 2026-12-26 R1 | `docs/plans/2026-12-26-slice-c24-caption-motion-import-polish.md` 全文 | 无 | 新建 Slice C24 规划 R1（含组 A/B 双总清单、剪映动效与外挂导入交互对齐、3 文件边界、T1–T5 矩阵与修改记录表），完成自审清零 | 初始规划 R1，提请 4/4 只读审查 |
| 2026-12-26 | R2 编码与测试实跑收尾 | 第七节与新增第八节 | R1 纯规划尚未开工 | 补录 4/4 规划审批（啾啾、美术设计、音频、跨端）、纯 RED（`PURE_RED_EXIT_CODE=1`）→ GREEN（`didUpdateWidget` 同步复位跨控制器残留错误态）、`C24_REDLINE: CLEAN`、`flutter analyze --no-pub` 零问题、4 文件串行回归 `19/19` 全绿实跑证据 | 对应 4/4 规划审批通过后的严格纯 RED → GREEN 实现 |

## 八、4/4 规划审批与纯 RED → GREEN 实跑证据（R2）

- **4/4 规划审批**：Plan R1（`ff5d6e1f`）已获 `@啾啾`、`@美术设计`、`@音频`、`@跨端` 4/4 只读审查通过。
- **纯 RED 验证**：仅新增 `packages/studio_editor_ui/test/caption_motion_import_panel_c24_20261226_test.dart`、零改动 `lib/`，执行单测确认 `PURE_RED_EXIT_CODE=1`。
- **GREEN 实现要点**：在 `packages/studio_editor_ui/lib/caption_motion_import_panel.dart` 仅新增 `package:flutter/services.dart`（100% Web-safe），新增 `statusBadgeKey`（4 态 `Semantics(liveRegion: true)`）、`emptyCardKey`、`copySummaryButtonKey`、`copiedBadgeKey`、6 项 `permanentHonestyLocks`、`buildDeterministicMotionImportSummary`、`MergeSemantics + Semantics(button: true, selected, enabled)` 芯片包装、多路径无 `Timer` `_copiedSummary` 自动复位及 `didUpdateWidget` 跨控制器状态复位；100% 保留原有构造签名、全部 19 类既有 Key 与 3 枚诚实徽标。
- **静态检查与串行测试（云端 Linux 口径）**：
  - `C24_REDLINE: CLEAN`（零 `dart:io`/`dart:ffi`/`dart:html`/`package:http`/硬编码 `Color(0x...)`/弹窗/`DateTime.now`/`Timer.`）。
  - `flutter analyze --no-pub lib/caption_motion_import_panel.dart test/caption_motion_import_panel_c24_20261226_test.dart` → **`No issues found!`**。
  - `flutter test --no-pub --concurrency=1`（C24 `5` + C3 `6` + M5 挂载 `5` + EditingBayTokens `3`）→ **`19/19 All tests passed!`**。
