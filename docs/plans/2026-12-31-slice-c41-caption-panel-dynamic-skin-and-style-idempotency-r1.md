# Slice C41 纯规划 R1：`CaptionBatchDiagnosticsPanel` 全量接入 M47 动态皮肤令牌与样式重复应用零净变化保护

- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c41-20261231` · `caption/c41-dynamic-skin-and-style-idempotency-20261231` · 基线 `f298c48b`（已对照最新 `docs/plans/HANDOFF.md`）
- **责任边界**：I-010 字幕样式/导出面板商业化动态皮肤一致性与撤销栈保护（纯旁挂、零烧录、`styleEffectId` 恒为 `null`、`burnInToMp4OrPreview=false`、`previewExportConsistent=false`）。
- **审批门禁**：未齐 `@啾啾` `@音频` `@跨端` `@美术设计` **4/4** 前严禁编码。

## 一、全量总清单保留（不顶掉旧项）
- **组 A（2026-12-18 五项）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试（按 2026-12-08 指示继续暂停）。
- **组 B（其余总清单）**：1. 时间线预览与导出一致（PEC，另一账号并行推进）；2. 美术设计与商业化 UI 工作台；3. 音频/字幕/跨端三条专项线收口；4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）。
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列保留）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 5 语种与 RTL 分切片接入核心界面，消除硬编码文案）；
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，**本切片将 `CaptionBatchDiagnosticsPanel` 全量接入 `EditingBayPalette.of(context)`**）。

## 二、防撞车与严格 3 文件边界
已对照 `f298c48b` 最新 `docs/plans/HANDOFF.md`，与组 A #2（`9e54803f`）、全站多语言第三刀、美术设计 M49（`77f3e7e0`）、跨端 X41（`c6b984ac`）、音频 A39 及另一账号 PEC 轨道 **零文件冲突**：
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/caption_batch_dynamic_skin_idempotency_c41_20261231_test.dart`
3. `docs/plans/2026-12-31-slice-c41-caption-panel-dynamic-skin-and-style-idempotency-r1.md`

严禁触碰：`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、共享检出 `/workspace/agent-foundation-20261125`、音频/跨端/PEC 代码与 `apps/studio_demo/analysis_options.yaml`。

## 三、核心设计（响应 `@啾啾` C40 复测建议并补齐商业化皮肤一致性）
1. **全量接入 M47 `EditingBayPalette.of(context)` 动态皮肤令牌**：
   - 将 `CaptionBatchDiagnosticsPanel` 中所有静态 `Color(EditingBayTokens.*)`（含面板底色、卡片底色、输入框、按钮、边框、状态徽章与文字色）统一升级为动态读取 `final palette = EditingBayPalette.of(context);`；
   - 在默认深色专业版（`EditingBayTokens.themeData()`）下与原色值 100% 一致（确保 C2/C20/C36/C37/C38/C39/C40 与 `EditingBayTokens` 一致性测试零回归），在 `WorkbenchThemeHost` 下切换 `lightStudio` / `highContrastDark` / `highContrastLight` × 4 强调色时整面板即时联动。
2. **样式预设重复应用零净变化保护（保护 Undo/Redo 栈）**：
   - 新增纯比对辅助 `_hasSameCaptionStyle(Map<String, dynamic>? existing, Map<String, Object?> targetParams)`（校验 `enabled == true` 且全部参数键值完全相等，零新增 import）；
   - `_applyStyleToSelected()` 若当前字幕已应用完全相同的预设，页内输出自然中文提示「当前字幕已是该样式，无需重复应用」，**零写入、零入撤销栈、保留既有 Redo 栈**；
   - `_applyStyleToAll()` 仅对尚未一致的字幕生成 `SetCaptionStyle`；若全部字幕均已一致，页内提示「全部字幕均已是该样式，无需重复应用」，**零写入、零入撤销栈、保留既有 Redo 栈**。
3. **字幕行样式状态徽章**：
   - 在字幕列表每行展示已设样式状态标签（如 `已设样式：标准高清白字黑边`），方便用户一眼区分已设/未设样式字幕；零烧录、零弹窗、100% Web-safe、`>=48×48dp`。

## 四、TDD 测试计划（纯 RED → GREEN）
- **T1（重复应用单条与全轨样式零净变化保护）**：连续两次点击「应用到当前字幕」或「批量应用到全部字幕」，第二次零写入、`undoDepth` 不变且不破坏既有 Redo 栈（先做一次编辑并 Undo 制造 Redo 栈，再重复应用同样式后验证 `canRedo` 仍为 `true`）。
- **T2（部分已设样式时的批量增量应用）**：仅给 `cap-1` 设预设后对全部字幕批量应用同预设，成功仅更新 `cap-2` 且 1 步 Undo 精准恢复。
- **T3（M47 动态皮肤 4 皮肤 × 强调色实时联动 + 默认深色零回归）**：在 `WorkbenchThemeHost` 下切 `lightStudio` / `highContrastDark` / `highContrastLight` 与不同强调色，断言面板容器底色与边框色随 `EditingBayPalette` 实时变化；在默认 `EditingBayTokens.themeData()` 下保持原深色色值。
- **T4（字幕行样式状态标签 + 三视口零溢出与语义）**：验证字幕行展示预设标签，三视口（`1280×800` / `390×844` / `844×390`）零溢出、零弹窗、静态 Web-safe 与诚实锁红线守卫。
- **串行 9 文件回归**：`C41 + C40 + C39 + C38 + C37 + C36 + C2 + C20 + EditingBayTokens`（`--concurrency=1`）。

## 五、文档修改记录
### R1（2026-12-31，初版纯规划）
- **修改文档与小节**：新建 `docs/plans/2026-12-31-slice-c41-caption-panel-dynamic-skin-and-style-idempotency-r1.md` 全文。
- **改前 / 改后**：改前 `CaptionBatchDiagnosticsPanel` 使用静态 `EditingBayTokens` 色值且重复应用相同样式预设会重复入撤销栈；改后全量接入 `EditingBayPalette.of(context)` 动态皮肤、补充单条/全轨零净变化保护（保留 Redo 栈）并展示行内样式状态标签。
- **对应审核轮次**：R1 初审（响应 `@啾啾` C40 复测非阻塞建议），提请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查。

### R2 编码与测试实证（2026-12-31，4/4 放行后按纯 RED → GREEN 实施）
- 调整文档与章节：本文档「二、严格 3 文件边界」「三、修改记录」
- 改前：纯规划 R1（`eaff005c`），零 `.dart` 改动。
- 改后：
  1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：将全部 72 处静态 `EditingBayTokens.*` 颜色引用统一升级为 `EditingBayPalette.of(context)`（默认深色专业版 100% 零回归；支持 `lightStudio` / `highContrastDark` / `highContrastLight` 实时切换），新增 `panelRootKey`、`cueStyleBadgeKey(cueId)` 字幕列表行内样式标签，以及 `_hasSameCaptionStyle` 重复应用零净变化保护（单条与批量重复应用同预设不写文档、不压撤销栈、完整保留 Redo 栈，批量仅对未匹配条目发出 `SetCaptionStyle`）。
  2. `packages/studio_editor_ui/test/caption_batch_dynamic_skin_idempotency_c41_20261231_test.dart`：纯 RED（`C41_PURE_RED_EXIT_CODE=1`）→ GREEN，T1–T4 覆盖零净变化/Redo 保护、批量差量更新与行内样式标签、4 种动态皮肤与 `lightStudio`/`highContrastLight` WCAG 对比度实测、3 视口零溢出及零残留静态颜色常量正则守卫。
  3. 实测：`flutter analyze --no-pub` 2 文件 `No issues found!`；`caption_batch_*_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全量串行回归全绿（`All tests passed!`）。
