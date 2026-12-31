# Slice C40 纯规划 R1：`CaptionBatchDiagnosticsPanel` 字幕样式预设批量应用、单条/全轨清除与 SRT/VTT/ASS 子集降级审计 UI

- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c40-20261231` · `caption/c40-batch-style-preset-and-font-audit-20261231` · 基线 `26a338b7`（已对照最新 `docs/plans/HANDOFF.md`）
- **责任边界**：I-010 字幕样式/字体/ASS 导出与跨格式子集降级告警（纯旁挂、零烧录、`styleEffectId` 保持 `null`、`burnInToMp4OrPreview=false`、`previewExportConsistent=false`）。
- **审批门禁**：未齐 `@啾啾` `@音频` `@跨端` `@美术设计` **4/4** 前严禁编码。

## 一、全量总清单保留（不顶掉旧项）
- **组 A（2026-12-18 五项）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试（按 2026-12-08 指示继续暂停）。
- **组 B（其余总清单）**：1. 时间线预览与导出一致（PEC，另一账号并行推进）；2. 美术设计与商业化 UI 工作台；3. 音频/字幕/跨端三条专项线收口；4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）。
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列保留）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 5 语种与 RTL 分切片接入核心界面，消除硬编码文案）；
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设）。

## 二、防撞车与严格 3 文件边界
已对照 `26a338b7` 最新 `docs/plans/HANDOFF.md`，与全站多语言第二刀（`e4f41a62`）、组 A #4（`66c57344`）、美术设计 M48/M49、跨端 X40、音频 A38 及另一账号 PEC 轨道 **零文件冲突**：
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/caption_batch_style_presets_audit_c40_20261231_test.dart`
3. `docs/plans/2026-12-31-slice-c40-caption-batch-style-presets-and-subset-audit-ui-r1.md`

严禁触碰：`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、共享检出 `/workspace/agent-foundation-20261125`、音频/跨端/PEC 代码与 `apps/studio_demo/analysis_options.yaml`。

## 三、真实能力缺口与核心设计
目前 `CaptionBatchDiagnosticsPanel` 已覆盖文本编辑、查找替换、平移、拆分合并、插删、重叠修复与旁挂导入，但**尚无字幕样式预设批量配置与 SRT/WebVTT/ASS 跨格式子集降级审计入口**；而 `studio_document` 已内置 `SetCaptionStyle`、`RemoveCaptionStyle`、`readProjectCaptionStyle`（写入 `extensions['studio.caption_style.v1']`，不碰 `styleEffectId` 与 MP4 烧录）与 `auditCaptionStyleSubsetCompatibility`。

1. **页内「字幕样式预设与格式兼容提示」卡片（位于旁挂导入卡片下方，不影响 C2/C20/C36/C37/C38/C39 既有坐标）**：
   - 提供 3 套面向用户的实用样式预设（零商业化禁词、面向用户自然中文）：
     - `标准高清白字黑边`（`DejaVu Sans` / `48px` / 底部居中 / 描边 `2px`）
     - `醒目黄字高对比`（`DejaVu Sans` / `54px` / 底部居中 / 描边 `3px` + 阴影 `1.5px`）
     - `顶部注释小字`（`DejaVu Sans` / `36px` / 顶部居中 `alignment: 8` / 描边 `1.5px`）
   - 提供「应用到当前字幕」「批量应用到全部字幕」「清除全部样式」三枚操作按钮（`>=48×48dp`、`MergeSemantics`、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`）。
2. **原子事务与安全边界（Fail-Closed）**：
   - 单条应用走 `doc.SetCaptionStyle(captionId: ..., parameters: ...)`；批量应用/批量清除走单次 `doc.CompoundEditOperation([...])` 支持 **1 步 Undo/Redo**。
   - **零净变化守卫**：若全部字幕当前均无样式时点击「清除全部样式」，或当前无选中/无字幕时点击应用，直接页内自然中文提示，**零写入、零入撤销栈**。
   - **锁定轨守卫**：字幕轨锁定时拒绝写入（`FIELD_LOCKED`），页内输出自然中文提示「字幕轨已锁定，请先解锁字幕轨后再修改样式」，零写入、零入撤销栈。
   - **不改文本与手改锁**：仅写入 `extensions['studio.caption_style.v1']`，不覆盖字幕正文与 `manualFields`，`styleEffectId` 恒为 `null`，零烧录。
3. **实时跨格式子集降级审计（只读、零副作用）**：
   - 基于当前选中预设 + 工程实际字幕特征（Emoji / RTL / 多行 / 非整数帧率 `30000/1001` / 描边阴影 / 自定义对齐）调用 `doc.auditCaptionStyleSubsetCompatibility(...)`，页内如实展示 **SRT / WebVTT / ASS** 三格式保留项、降级/丢弃项及 ASS 字体回退/策略提示（绝不宣称任意 ASS 无损往返）。

## 四、TDD 测试计划（纯 RED → GREEN）
- **T1**：应用样式预设到当前字幕与批量应用到全部字幕，验证 `readProjectCaptionStyle` 参数落盘、`styleEffectId == null`、不改正文与 `manualFields`，且均支持 **1 步 Undo/Redo**。
- **T2**：批量清除全部样式支持 **1 步 Undo/Redo**；空工程、无样式可清除（零净变化）与锁定字幕轨（`FIELD_LOCKED`）均页内自然中文 fail-closed 且 `undoDepth` 不变。
- **T3**：实时调用 `auditCaptionStyleSubsetCompatibility`，验证 SRT 诚实披露样式丢弃、WebVTT 诚实披露子集降级、ASS 诚实披露字体策略/回退告警，且切换预设即时更新。
- **T4**：三视口（`1280×800` / `390×844` / `844×390`）零溢出、`>=48×48dp` 触控目标、`MergeSemantics` + `button/selected/enabled` 语义完整、零弹窗、零内部/竞品字样。
- **T5**：诚实锁与零烧录不变，样式写入后自动重置导出预览已复制徽章；静态 Web-safe 与红线守卫。
- **串行 8 文件回归**：`C40 + C39 + C38 + C37 + C36 + C2 + C20 + EditingBayTokens`（`--concurrency=1`）。

## 五、文档修改记录
### R1（2026-12-31，初版纯规划）
- **修改文档与小节**：新建 `docs/plans/2026-12-31-slice-c40-caption-batch-style-presets-and-subset-audit-ui-r1.md` 全文。
- **改前 / 改后**：改前无 Slice C40 规划；改后明确 3 文件边界、复用既有 `SetCaptionStyle`/`RemoveCaptionStyle`/`auditCaptionStyleSubsetCompatibility` 的样式预设批量应用与跨格式子集降级审计方案及 T1–T5 测试矩阵。
- **对应审核轮次**：R1 初审，提请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查。

### R2（2026-12-31，编码与验证实录）
- **对应审批**：纯规划 R1（`1c7c7cf4`）获 `@跨端`、`@啾啾`、`@音频`、`@美术设计` **4/4 通过 ✅**。
- **修改内容**：
  - `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：在旁挂导入卡片下方新增「字幕样式预设与跨格式兼容审计」卡片（零烧录、`styleEffectId` 恒为 `null`、不改正文与 `manualFields`），提供 3 套自然中文实用样式预设（标准高清白字黑边 / 醒目黄字高对比 / 顶部注释小字）及「应用到当前字幕」「批量应用到全部字幕」「清除全部样式」三枚操作按钮（单条走 `SetCaptionStyle`，批量/清除走单次 `CompoundEditOperation` 1 步 Undo/Redo）；空工程、无样式可清除（零净变化）与锁定字幕轨（`FIELD_LOCKED`）均以自然中文页内 fail-closed 不入撤销栈；页内实时只读调用 `doc.auditCaptionStyleSubsetCompatibility` 如实披露 SRT / WebVTT / ASS 保留、降级、丢弃项与 ASS 字体策略/回退告警。
  - `packages/studio_editor_ui/test/caption_batch_style_presets_audit_c40_20261231_test.dart`：新增 T1–T5 单元测试。
- **纯 RED → GREEN 实测证据**（云端 Linux 串行测试口径）：
  - 纯 RED（零改 `lib/`）：`C40_PURE_RED_EXIT_CODE=1`；
  - 静态检查：`flutter analyze --no-pub lib/caption_batch_diagnostics_panel.dart test/caption_batch_style_presets_audit_c40_20261231_test.dart` → **`No issues found!`**；
  - 串行 8 文件回归（`--concurrency=1`）：C40 `5` + C39 `7` + C38 `6` + C37 `6` + C36 `6` + C2 `7` + C20 `5` + EditingBayTokens `3` → **`45/45 All tests passed!`**。
