# Slice C6 规划 R2：`CaptionQaAutoFixPanel`（真实时间线字幕合规质检与非破坏性自动修复面板）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：字幕导出
- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c6-20261225` · 分支 `caption/c6-caption-qa-autofix-panel-20261225` · 基线 `c413067d`（`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R2，零源码改动**（已按 `@啾啾` R1 审核意见修正写回命令与单字幕轨约束，并逐条记入 §8）。需 4/4 同伴审查通过后再严格按 RED→GREEN TDD 编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

---

## 1. 已完成、不再当新缺口

- **Slice C1–C5（已合入主线 `c413067d`）**：已完成字幕样式/字号/字体、批量手改与 ASR 防覆盖、动效与外部 SRT 导入合并、时间线增删拆分合并/微调/ASS 字体回退/SHA-256 交付包门禁，并全部默认折叠挂载到 `ProfessionalInspector`「动态字幕」页签。
- **`studio_document` 引擎能力已完备**：`CaptionQaEngine`、`CaptionAutoFixer`、`CaptionQaPreset`（`netflix` / `youtube` / `shortVideoVertical`）与 `SetCaptions(CaptionStore value, {bool automatic = false})`（`edit_algebra.dart`）均已实现且 100% 纯 Dart Web-safe。

## 2. 仍未完成的真实缺口

1. **现有工作台质检仍只跑硬编码 Demo 数据，未接真实时间线字幕轨**：
   - `professional_workbench_controller.dart` 中的 `runCaptionQaInspect()` / `runCaptionAutoFix()` 仅运行在硬编码的 `_demoCaptionQaCues()` 上，既不读取 `StudioWorkbenchController` 的真实时间线字幕轨，也不尊重真实字幕的 `manualFields` 手改保护，也无法将自动修复写回时间线并参与 1 步 Undo/Redo。
2. **缺少独立、Web-safe、零弹窗的真实字幕质检与自动修复面板**：
   - 创作者在剪辑收尾导出前，需要对当前时间线字幕轨一键运行合规质检（超行、超宽、CPS 阅读速度过高、停顿过短、重叠等）并执行**非破坏性自动修复**（跳过已手改字幕、可 1 步撤销重做、轨锁定时 fail-closed）。

> 零冲突说明：本切片严格只新增 **3 个独立文件**（新面板 + 新测试 + 本规划文档），**不修改** `professional_workbench_panels.dart`、`desktop_workbench_shell.dart`（M8）、`audio_diagnostics_host_adapter.dart`（A8）、`studio_document` / `studio_store`（U8d）或跨端文件，与全部并行切片**严格零文件冲突**；待本切片合入后，再由极薄切片 C7 将其默认折叠挂载到 `ProfessionalInspector`「动态字幕」页签。

---

## 3. 方案对比与选型

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）**：新增纯 Dart/Flutter Web-safe 独立面板 `CaptionQaAutoFixPanel(controller: StudioWorkbenchController)`，直接读取真实单字幕轨、运行 `CaptionQaEngine` / `CaptionAutoFixer`，并将完整 `CaptionStore`（含全部未改动字幕与手改字幕）通过官方 `SetCaptions(updatedStore, automatic: true)` 写回（1 步 Undo/Redo） | 严格 3 个全新文件、与 M8/A8/U8d/跨端零冲突；完全对齐 `edit_algebra.dart` 现有 `SetCaptions` 契约；100% Web-safe、零弹窗、零烧录 | 需在 C6 合入后由薄切片 C7 挂载到 `ProfessionalInspector` | **采用** |
| **方案 B（放弃）**：直接改造 `professional_workbench_controller.dart` 或在 C6 同时改 `professional_workbench_panels.dart` | 一次挂载 | 与其他并行 UI/控制器切片存在潜在合并冲突，违反单切片薄边界原则 | **放弃** |

---

## 4. 剪映（Jianying / CapCut）交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | C6 规划落点 |
| --- | --- | --- |
| 导出前一键检查字幕排版与节奏 | 选好目标平台规范（横屏长视频 / 竖屏短视频），一键高亮超行、字数过密、停顿过短与重叠，不用切弹窗 | 顶部提供 3 个 `>=48×48dp` 规范预设芯片：**Netflix**（`CaptionQaPreset.netflix`）、**YouTube**（`CaptionQaPreset.youtube`）、**短视频竖屏**（`CaptionQaPreset.shortVideoVertical`），点击「运行合规质检」原位展示 Errors / Warnings / 受影响字幕数与逐条违规码卡片 |
| 一键自动优化排版但绝不毁掉手改内容 | 自动断行/微调停顿只改机器字幕，用户亲自调过的字幕绝对不动，且不满意可一步撤销 | 映射每条真实 `CaptionCue` 时将 `userEdited: cue.manualFields.isNotEmpty` 传入 `CaptionAutoFixer`；严格跳过所有已手改字幕并在结果卡片诚实标注「已保护手改字幕 N 条」；构造完整 `CaptionStore`（原样保留全部未改动字幕与带 `manualFields` 的旧字幕，避免 `automatic: true` 下漏传触发 `MANUAL_FIELD_LOCKED`）通过单次 `SetCaptions(updatedStore, automatic: true)` 写回，支持 1 步 Undo/Redo |
| 字幕轨锁定、无字幕、多字幕轨或无可修项 | 不静默丢弃、不强改锁定轨、不制造空撤销记录 | 对齐 `SetCaptions` 单轨契约：任一字幕轨 `locked == true` 时点击「一键自动修复」整次 fail-closed 页内原位报错 `FIELD_LOCKED` 且零文档变异；存在多条字幕轨（`captionTracks.length > 1`）时诚实 fail-closed 拒绝写回并提示单轨约束；无字幕或全部因手改跳过时诚实提示且不写入空命令 |
| 移动端竖屏 / 横屏与桌面端深色剪辑台 | 深色高对比面板，按钮好点不误触，窄屏自动换行无溢出 | 全程使用 `EditingBayTokens` 语义色、零硬编码 `Color(0x...)`、零弹窗、按钮 `>=48×48dp`，覆盖 `1280×800` / `390×844` / `844×390` 三视口零溢出 |

---

## 5. 文件范围与红线（严格 3 个全新文件，零冲突）

1. **Create `packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart`**：
   - `CaptionQaAutoFixPanel({super.key, required StudioWorkbenchController controller})`
   - 支持三档预设切换（`netflix` / `youtube` / `shortVideoVertical`）、实时读取当前工程唯一字幕轨真实 `CaptionCue` 列表（自动监听 `controller` 变化）、原位运行 `CaptionQaEngine.inspect` 与 `CaptionAutoFixer.fix`；
   - 写回契约（严格对齐 `edit_algebra.dart`）：仅当存在未手改字幕发生实际变化且工程满足唯一未锁定字幕轨时，构造包含全部字幕（保留未变字幕及全部带 `manualFields` 的手改字幕，不漏传任何旧字幕）的完整 `CaptionStore`，调用 `SetCaptions(updatedStore, automatic: true)` 单次提交（保留 Emoji/RTL/多行与 `styleEffectId == null`）。
   - 底部永久诚实锁卡：明确展示 `previewExportConsistent: false`、`零 MP4/预览烧录（styleEffectId: null）`、`arbitraryAssLosslessRoundtrip: false`、`仅云端 Linux 纯 Dart/Widget 校验`。
2. **Create `packages/studio_editor_ui/test/caption_qa_autofix_panel_c6_20261225_test.dart`**（T1–T6）。
3. **Create `docs/plans/2026-12-25-slice-c6-caption-qa-autofix-panel.md`**（本规划文档）。

**红线与零触碰**：
- 100% Web-safe：零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`（仅用 `package:material_ui/material_ui.dart`）、零弹窗（`showDialog`/`AlertDialog`/`showModalBottomSheet`）、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
- 绝不把字幕或标记烧录进 MP4 或预览帧（`styleEffectId` 始终为 `null`）；绝不覆盖 `manualFields`；绝不触碰 `schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`apps/`、`LICENSE.core`、`docs/implementation/`、音频或跨端文件。

---

## 6. 验收标准（仅云端 Linux Flutter Widget 口径）

- **T1（真实时间线字幕三档预设质检）**：向工作台真实字幕轨写入含超长行、过短停顿与正常字幕的 `CaptionCue`，分别切换 `Netflix` / `YouTube` / `短视频竖屏` 运行质检，验证原位展示真实 `errorCount` / `warningCount` / `affectedCueIds` 与违规码（非硬编码 Demo）。
- **T2（非破坏性自动修复 + 手改 `manualFields` 零覆盖 + 1 步 Undo/Redo）**：在同一字幕轨上同时包含「未手改违规字幕」与「已手改违规字幕（`manualFields` 非空，含 Emoji/RTL/换行）」，点击「一键自动修复」后验证：完整 `CaptionStore`（含未改动及手改字幕）通过 `SetCaptions(..., automatic: true)` 写回，未手改字幕完成修复，已手改字幕文本与时间逐字零变化且诚实报告 `skippedUserEditedCount >= 1`，`styleEffectId == null`，且 1 步 Undo 完整还原、1 步 Redo 完整重放。
- **T3（锁定字幕轨整次 fail-closed 与空/无需修复诚实提示）**：字幕轨 `locked == true` 时点击「一键自动修复」，验证触发 `SetCaptions` 整次拒绝、页内原位展示 `FIELD_LOCKED` 且文档零变化；当字幕均合规或全部已手改时，点击修复原位诚实提示且不新增多余撤销历史。
- **T4（三视口响应式零溢出与 `>=48×48dp` 触控热区）**：在 `1280×800`、`390×844`、`844×390` 三视口渲染并执行质检/修复，验证零 `RenderFlex overflow`、关键预设与操作按钮 `>=48×48dp`、零弹窗，且 3 条永久诚实锁完整渲染。
- **T5（单字幕轨约束：空工程诚实空态与多字幕轨 fail-closed 拒绝）**：空工程无字幕轨时原位诚实展示空态不抛异常；工程存在多条字幕轨（`captionTracks.length > 1`）时对齐 `SetCaptions` 的 `existingTracks.single` 约束，原位 fail-closed 诚实提示并拒绝写回，文档零变化。
- **T6（静态 Web-safe 与红线守卫）**：静态检查 `caption_qa_autofix_panel.dart` 零禁用导入、零硬编码 `Color(0x...)`（允许 `Color(EditingBayTokens.xxx)`）、零弹窗、零烧录、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 C6 + C5 + C4 + C3 + C2 + C1。仅云端 Linux 口径，不宣称全平台/真机验证或任意 ASS 无损往返。

---

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 C6 打通真实时间线字幕合规质检与保护手改的非破坏性自动修复闭环）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

---

## 8. 审核修改记录

| 轮次 | 对应审核意见 | 修改文档与章节 | 改前 | 改后 |
| --- | --- | --- | --- | --- |
| R1 → R2 | `@啾啾` R1 阻塞点 #1：仓库无 `UpdateCaptions`，现有写回命令为 `SetCaptions(CaptionStore value, {bool automatic = false})`，且 `automatic: true` 必须携带全部未改动与手改字幕 | `docs/plans/2026-12-25-slice-c6-caption-qa-autofix-panel.md` §1、§3、§4、§5、§6 T2 | 写回命令写为 `UpdateCaptions(source: CaptionEditSource.automatic)`，表述为仅写回发生变化的未手改字幕 | 改为 `SetCaptions(updatedStore, automatic: true)`，明确必须把未改动字幕与全部带 `manualFields` 的手改字幕原样保留在完整 `CaptionStore` 中一并提交，防止漏传触发 `MANUAL_FIELD_LOCKED` |
| R1 → R2 | `@啾啾` R1 阻塞点 #2：`SetCaptions` 按 `existingTracks.single` 单轨写入，任一字幕轨 `locked == true` 整次抛 `FIELD_LOCKED`，不应承诺按 `captionTrackId` 隔离写入 | `docs/plans/2026-12-25-slice-c6-caption-qa-autofix-panel.md` §4、§5、§6 T3 & T5 | 构造含 `String? captionTrackId`，T5 承诺按 `captionTrackId` 仅改目标字幕轨、不误改其他字幕轨 | 移除 `captionTrackId` 隔离承诺；T3 明确锁定轨整次 `FIELD_LOCKED` 拒绝；T5 改为验证空工程诚实空态与多字幕轨（`>1`）按 `existingTracks.single` 约束 fail-closed 诚实拒绝且零文档变异 |

- **R2 4/4 审查通过与编码落地对齐（2026-12-25，提交待记入代码提交）**：
  - 对应审核意见：`@啾啾`、`@音频`、`@美术设计`、`@跨端` 4/4 通过 Slice C6 规划 R2（`d2a06697`）。
  - 改前：规划 §3 简写控制器名称为 `StudioWorkbenchController` 且未列明 `EditingBayTokens` 具体色值常量与 `undoDepth` 断言口径。
  - 改后：编码落地严格对齐 C4/C5 既有面板控制器 `ProfessionalWorkbenchController`（经 `professional_nle_adapter.dart` 读取 `nleDocument` 并经 `applyDocumentEditOperation(SetCaptions(store, automatic: true))` 写回）；使用 `EditingBayTokens.surface`/`surfaceRaised`/`hairline`/`accent`/`textPrimary`/`textSecondary`/`statusOk`/`statusWarn`/`statusError`/`cardRadius`/`minTouch`；T2/T3/T5 以 `session.undoDepth` 精确守卫单步撤销增长与 fail-closed / 干净轨道零空撤销项；并增补面板内联 `c6-qa-undo-btn` / `c6-qa-redo-btn`（`>=48×48dp`）。
