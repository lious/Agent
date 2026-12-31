# Slice C39 规划 R1：`CaptionBatchDiagnosticsPanel` SRT / WebVTT / ASS 旁挂字幕安全导入与手改保护合并

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 的纯规划 R1（零 `.dart` 改动），须经 `Studio开发` 群 4/4 独立只读审查通过后，方可在独立工作区按纯 RED → GREEN 编码。仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、本地文件对话框 I/O、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 1. 分工防撞车与总清单完整保留
- **基线与防撞车**：基于 `origin/feat/studio-foundation-20261125` @ `8e0e7de7` 核对 `docs/plans/HANDOFF.md`。本切片严格 3 文件边界，仅计划改动既有 `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`，与另一账号的组 B #1 PEC 轨道、`@啾啾` 全站多语言第一刀及组 A #3 桌面宿主归档、`@音频` A37（`audio_mixer_keyframes_strip.dart`）、`@美术设计` M47（`workbench_editing_bay_theme.dart` / `workbench_theme_switcher_panel.dart`）及 `@跨端` X39（`compute_live_failover_runner.dart`）零文件冲突。
- **组 A（2026-12-18 五项，完整保留）**：
  1. Undo/Redo（历史面板、局部撤销路由、检视器 6 滑块拖动合并均已合入）
  2. Agent 时间线路由（标记编辑已合入，后续持续补齐）
  3. 跨端工程互通与归档（未使用素材排除与递归重连已合入，桌面宿主接线推进中）
  4. 后台任务中心（多效果依赖与级联重跑已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号负责）
  2. 美术设计与商业化 UI 工作台（M46 已合入，M47 推进中）
  3. 音频 / 字幕 / 跨端三条专项线收口（本切片归属字幕专项线 I-010 兼组 B #2）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **商业化新增两项（2026-12-31，完整保留，不顶掉任何旧项）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 分切片接入核心界面，逐步消除硬编码文案）
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设）

## 2. 真实功能缺口与核心设计
`studio_document` 已提供纯 Dart、Web-safe 的 `doc.planCaptionSidecarImportMerge`（支持 `CaptionFormat.srt` / `vtt` / `ass` 与 `CaptionSidecarImportMergeMode.replaceUnlocked` / `appendNonOverlapping` / `strictNonOverlapping`），但 `CaptionBatchDiagnosticsPanel` 目前只有旁挂导出预览，**尚无用户可见的旁挂字幕导入入口**。本切片将该真实能力直接接入面板（页内粘贴文本导入，桌面/Web 通用、零 `dart:io`、零弹窗）：
1. **页内旁挂字幕导入区（置于批量工具卡下方，保持空工程与非空工程均可用，不挤压既有 C2/C20/C36/C37/C38 控件坐标）**：
   - 格式选择（`importFormatSrtKey` / `importFormatVttKey` / `importFormatAssKey`）：`SRT` / `VTT` / `ASS`；
   - 合并模式选择（`importModeReplaceUnlockedKey` / `importModeAppendKey` / `importModeStrictKey`）：`保留手改并替换未手改` / `仅追加不重叠` / `严格无冲突`；
   - 多行文本输入框（`importTextInputKey`）：支持粘贴 SRT / WebVTT / ASS 文本（含 Emoji、RTL、多行换行与 ASS 样式/动效子集）；
   - 一键导入按钮（`importApplyButtonKey`）：调用 `doc.planCaptionSidecarImportMerge(document, format, rawText, mode: mode)`。
2. **手改保护、告警展示与 fail-closed 行为**：
   - 空文本或格式非法 / `plan.ok == false` / `plan.merged == null` 时，页内展示 `plan.blockingIssues`（含具体错误码与中文说明），零文档改动、零撤销入栈；
   - 规划成功时，通过单次 `SetCaptions(plan.merged!, automatic: false)` 落盘，天然支持 **1 步 Undo/Redo** 与锁定字幕轨 **`FIELD_LOCKED` fail-closed**；
   - 页内状态区（`importResultKey`）明确展示保留的手改条数、导入条数、跳过冲突条数及 `plan.warningDescriptions`（如 ASS 子集/字体告警、冲突跳过说明），绝不宣称任意 ASS 无损往返；
   - 导入成功后自动复位 `copiedBadgeKey` 与刷新选中焦点。
3. **红线与无障碍**：
   - 零新增第三方依赖、100% Web-safe、零弹窗、零 `Color(0x...)`、零 `DateTime.now`/`Timer.`、严格零烧录（`styleEffectId == null`）、面向用户中文文案、`EditingBayTokens`、`MergeSemantics`、`>=48×48dp` 三视口零溢出。

## 3. 严格 3 文件边界与测试计划（T1–T6）
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/caption_batch_sidecar_import_c39_20261231_test.dart`
   - **T1**：空工程粘贴导入 SRT（含 Emoji/RTL/多行换行）与 VTT，验证精确导入、单步 Undo/Redo 及清空输入框/状态显示。
   - **T2**：手改保护合并（`replaceUnlocked` 保留已手改条目并跳过冲突导入条目；`appendNonOverlapping` 保留全部既有条目仅追加不重叠条目；`strictNonOverlapping` 遇重叠整批 fail-closed 不写撤销栈）。
   - **T3**：ASS 旁挂导入展示子集告警说明（不宣称任意 ASS 无损往返），空文本/损坏内容与锁定字幕轨（`FIELD_LOCKED`）均 fail-closed 不改文档不入撤销栈。
   - **T4**：三视口（`1280×800`、`390×844`、`844×390`）零溢出、`MergeSemantics`、`button/selected/enabled` 语义、`>=48×48dp` 热区、零弹窗、面向用户文案检查。
   - **T5**：诚实锁与零烧录守卫完整保留，`copiedBadgeKey` 在导入后自动复位。
   - **T6**：静态 Web-safe 与红线守卫扫描。
3. `docs/plans/2026-12-31-slice-c39-caption-sidecar-import-merge-ui-r1.md`

## 4. 文档修改记录
| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|---|
| 2026-12-31 | R1 | 本文档全文 | 无（新建） | 基于 `8e0e7de7` 核对 `HANDOFF.md` 新建 Slice C39 纯规划 R1（SRT/WebVTT/ASS 旁挂字幕粘贴导入与手改保护安全合并，完整保留组 A/B 及两项商业化总清单） | 初版送审（待 4/4 独立只读审查） |

### R2（2026-12-31，编码与验证实录）
- **对应审批**：纯规划 R1（`c8a22b7d`）获 `@跨端`、`@音频`、`@美术设计`、`@啾啾` **4/4 通过 ✅**。
- **修改内容**：
  - `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：在原有批量工具卡片下方新增 Web-safe 旁挂字幕粘贴导入卡片（空工程与非空工程均可用），提供 SRT/VTT/ASS 3 格式与 `replaceUnlocked` / `appendNonOverlapping` / `strictNonOverlapping` 3 种手改保护合并模式，复用 `doc.planCaptionSidecarImportMerge` 预检并以单次 `doc.SetCaptions(plan.merged!, automatic: false)` 落盘（1 步 Undo/Redo）；空输入、冲突（`MANUAL_FIELD_LOCKED`）与锁定字幕轨（`CAPTION_TRACK_LOCKED`）均页内 fail-closed 不推 Undo；导入成功后页内明示导入/保留手改/跳过冲突数与 ASS 子集 `warningDescriptions`，并重置已复制徽章。
  - `packages/studio_editor_ui/test/caption_batch_sidecar_import_c39_20261231_test.dart`：新增 T1–T6 单元测试。
  - **规划差异说明**：锁定字幕轨与严格模式冲突由既有 `doc.planCaptionSidecarImportMerge` 在 `SetCaptions` 之前即返回更精确的 `CAPTION_TRACK_LOCKED` 与 `MANUAL_FIELD_LOCKED` 阻断码，已如实展示并在 T2/T3 中断言。
- **纯 RED → GREEN 实测证据**（云端 Linux 串行测试口径）：
  - 纯 RED（零改 `lib/`）：`C39_PURE_RED_EXIT_CODE=1`（新 Keys 尚未实现，精准编译失败）。
  - 静态检查：`flutter analyze --no-pub lib/caption_batch_diagnostics_panel.dart test/caption_batch_sidecar_import_c39_20261231_test.dart` → **`No issues found!`**。
  - 串行 7 文件回归（`--concurrency=1`）：`C39 (6)` + `C38 (6)` + `C37 (6)` + `C36 (6)` + `C2 (7)` + `C20 (5)` + `EditingBayTokens (3)` → **`39/39 All tests passed!`**。

### R3（2026-12-31，响应 `@啾啾` 对 `2fa37c83` 复测拒绝的 4 项修正）
- **对应审核轮次**：`@啾啾` 对 Slice C39 代码 `2fa37c83` 的 4 点复测意见。
- **修改文档与小节**：本文件（`docs/plans/2026-12-31-slice-c39-caption-sidecar-import-merge-ui-r1.md`「文档修改记录」）及 3 文件边界内代码与测试：
  1. **默认合并模式**：改前默认 `replaceUnlocked`（易误删完全不重叠的未手改字幕且未汇报删减数）；改后默认 **`appendNonOverlapping`（「仅追加不重叠」）**，并在 `replaceUnlocked` 实际替换未手改字幕时于页内明示「替换未手改 N 条」（`droppedUnlockedCueIds.length`）。
  2. **空/仅头部/全冲突/空白正文提交前拦截**：改前 `plan.ok == true` 时即便 `importedCueIds` 为空或包含空白正文条仍会执行 `SetCaptions` 误删原有未手改字幕；改后在 `SetCaptions` 前拦截 `importedCueIds.isEmpty` 与任意 `text.trim().isEmpty` 条目，零写入、零入撤销栈。
  3. **超工程时长提交前拦截**：改前未校验导入字幕结束时间与工程时长，超长字幕写入后读取工程触发 `DURATION_MISMATCH at /sequences/0/duration`；改后在 3 文件边界内读取当前序列 `duration`（精确 `Q`）并在 `SetCaptions` 前拦截 `range.end > seqDuration`，零写入、零入撤销栈并给出自然中文提示。
  4. **面向用户自然中文文案**：改前直接拼接内部术语（「边车解析失败」「已拒绝合入」及重复英文错误码）；改后通过 `_formatImportBlockingMessage` 统一映射为面向用户的自然中文提示。
- **R3 验证实证**（云端 Linux 串行测试口径）：
  - `flutter analyze --no-pub lib/caption_batch_diagnostics_panel.dart test/caption_batch_sidecar_import_c39_20261231_test.dart` → **`No issues found!`**；
  - 串行 7 文件回归（`--concurrency=1`）：C39（含新增 T4 五项安全边界）`7` + C38 `6` + C37 `6` + C36 `6` + C2 `7` + C20 `5` + EditingBayTokens `3` → **`40/40 All tests passed!`**。
