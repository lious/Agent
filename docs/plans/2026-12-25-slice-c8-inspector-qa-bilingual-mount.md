# Slice C8 规划 R1：`ProfessionalInspector`「动态字幕」页签挂载 C6 字幕体检修复与 C7 双语字幕旁路审计

- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c8-20261225` · `caption/c8-inspector-qa-bilingual-mount-20261225` · 基线 `03fcd3b1`（已含 C6 `2a5e817a`、C7 `72f3b91c`、M10 `8e13fba7`、U9 `03fcd3b1`）· `origin` 推送已禁用（`DISABLED`）
- **状态**：纯规划 R1（仅新增本文档，零源码改动；4/4 同伴审查通过前不编码）
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 中「动态字幕」页签内 2 个导入与 2 个 `_CollapsibleMountedPanelSection` 抽屉（约 `+18` 行，绝不触碰 `ProfessionalEditingToolbar` 及其他页签）、1 个全新测试文件与本规划文档（共 **3 文件**），与在途 **A10**（`apps/studio_demo/`）、**X8**（`studio_desktop_shell_app.dart` / `shell_panel_host.dart`）、**AG1**（`agent_approval_diff_card.dart`）严格**零文件冲突**。

---

## 1. 背景与目标

- **缺口**：Slice C6（`CaptionQaAutoFixPanel`，`2a5e817a`）与 Slice C7（`CaptionBilingualExportPanel`，`72f3b91c`）均已独立验收合入主线，但尚未挂载到主检视器 `ProfessionalInspector` 的「动态字幕」页签，用户还无法在工作台右侧检视器内直接展开使用。
- **目标**：沿用 C5 的 `_CollapsibleMountedPanelSection` 默认折叠抽屉模式，在 `ProfessionalInspector`「动态字幕」页签内紧接 C4 抽屉下方挂载 **C6 字幕体检与一键修复** 与 **C7 双语字幕对照与旁路导出审计**，使 C1–C7 字幕工作流在主工作台检视器中完整闭环、零弹窗、零烧录。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，零冲突）

1. **Edit `packages/studio_editor_ui/lib/professional_workbench_panels.dart`**（仅顶部 2 条相对导入 + 「动态字幕」页签 L444 后新增 2 个 `_CollapsibleMountedPanelSection`，绝不触碰 `ProfessionalEditingToolbar` 或其他页签）：
   - 导入 `caption_qa_autofix_panel.dart` 与 `caption_bilingual_export_panel.dart`；
   - 挂载 C6 抽屉：`toggleKey: const Key('c8-mount-c6-toggle')`、`bodyKey: const Key('c8-mount-c6-body')`、`title: '字幕体检与一键修复（C6）'`、`subtitle: 'Netflix/YouTube/短视频三预设 · 手改锁定保护 · 一步撤销'`、`child: CaptionQaAutoFixPanel(controller: c)`；
   - 挂载 C7 抽屉：`toggleKey: const Key('c8-mount-c7-toggle')`、`bodyKey: const Key('c8-mount-c7-body')`、`title: '双语字幕对照与旁路导出审计（C7）'`、`subtitle: '主副排列 · RTL 安全区 · SRT/VTT/ASS 字体回退审计 · 零烧录'`、`child: CaptionBilingualExportPanel(controller: c)`。
2. **Create `packages/studio_editor_ui/test/caption_qa_bilingual_mount_c8_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（默认折叠与向后兼容）**：在 `ProfessionalInspector`「动态字幕」页签中，`c8-mount-c6-toggle` 与 `c8-mount-c7-toggle` 默认均折叠（`c8-mount-c6-body` / `c8-mount-c7-body` 均不渲染），且 C1/C2/C3/C4 既有挂载零回归；
   - **T2（展开 C6 实跑体检与一键修复闭环）**：点击 `c8-mount-c6-toggle` 展开 C6，切换预设并触发一键修复，验证经真实 `SetCaptions(automatic: true)` 写入、保护 `manualFields`、支持一步 Undo/Redo 且 `styleEffectId == null`（零烧录）；
   - **T3（展开 C7 实跑双语对照与三格式旁路审计）**：点击 `c8-mount-c7-toggle` 展开 C7，编辑副字幕并切换 `BilingualStack`/RTL/ASS 字体回退预设，验证 SRT/VTT/ASS 三格式审计与 3 条永久诚实锁完整且绝不篡改原时间线字幕；
   - **T4（三视口响应式与触控热区守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下同时展开 C6 与 C7 抽屉，验证两个折叠切换按钮均 `>=48×48dp`、零 `RenderFlex overflow`、零弹窗；
   - **T5（静态 Web-safe 与红线守卫）**：核查 `professional_workbench_panels.dart` 本次 C8 挂载段与依赖面板零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`/`syncLock`。
3. **Update `docs/plans/2026-12-25-slice-c8-inspector-qa-bilingual-mount.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）**：复用 `_CollapsibleMountedPanelSection` 在「动态字幕」页签默认折叠挂载 C6 与 C7 | 仅 `+18` 行、100% 沿用 C5 交互规范、不增加初始首屏高度、与 A10 / X8 / AG1 零文件冲突 | 需用户主动展开对应抽屉 | **采用** |
| **方案 B**：拆分为「字幕体检」「双语导出」两个新顶层检视器页签 | 单页签更短 | 破坏既有检视器页签栏布局且与移动端窄屏横向空间冲突 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice C8 规划落点 |
| --- | --- | --- |
| 字幕检视器渐进披露 | 常用样式/文本默认展开，进阶体检与双语对照按需折叠展开，避免右侧检视器过长 | C6 与 C7 默认折叠，点击 `>=48dp` 折叠条原地展开/收起，零弹窗 |
| 同页签协同工作流 | 选定字幕后在同一「字幕」区域内顺手做体检修复与双语旁路检查 | C1–C4、C6、C7 同处「动态字幕」页签，共享同一个 `ProfessionalWorkbenchController` |
| 零破坏与诚实边界 | 旁路导出检查不偷偷把字幕烧录进视频 | C6/C7 均显式展示 `styleEffectId: null`、`previewExportConsistent: false`、`arbitraryAssLosslessRoundtrip: false` |

---

## 5. 红线与诚实口径

- **零触碰**：`ProfessionalEditingToolbar`、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、音频/跨端/编辑器逆操作文件。
- **验证口径**：仅云端 Linux Flutter Widget 本地验证，不宣称任意 ASS 无损往返、六端真机或整体预览/导出一致。

---

## 6. 回归命令（编码后执行）

- `flutter analyze --no-pub lib/professional_workbench_panels.dart test/caption_qa_bilingual_mount_c8_20261225_test.dart`
- `flutter test --no-pub --concurrency=1 test/caption_qa_bilingual_mount_c8_20261225_test.dart test/caption_bilingual_export_panel_c7_20261225_test.dart test/caption_qa_autofix_panel_c6_20261225_test.dart test/caption_timeline_delivery_mount_c5_20261225_test.dart test/professional_editing_toolbar_m10_20261225_test.dart`

---

## 7. 两组总清单（互不顶掉）

- **Group A（2026-12-18 五项）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试。
- **Group B（另一组剩余规划）**：6. 时间线预览与导出一致 PEC；7. 美术设计与商业化 UI 工作台；8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice C8 归属**：字幕专项线将 C6 字幕体检修复与 C7 双语字幕旁路审计接入主检视器「动态字幕」页签闭环）；9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）。

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `03fcd3b1`）**：核对 `professional_workbench_panels.dart` L438–444 `_CollapsibleMountedPanelSection` 实码签名，确认仅新增 2 条导入与 2 个默认折叠抽屉，严格 3 文件、100% Web-safe、与在途 A10 / X8 / AG1 严格零文件冲突；剪映交互对齐、3 条永久诚实锁、T1–T5 验收与两组总清单完整，提请 `@啾啾` `@美术设计` `@音频` `@跨端` 4/4 审查。
- **R1 4/4 通过与编码收口（2026-12-25，基线 `03fcd3b1`）**：获 `@跨端`、`@音频`、`@美术设计`、`@啾啾` 4/4 全票通过；已按 `@啾啾` 非阻塞提醒将 §7「两组总清单」恢复为用户 2026-12-24 原文口径（改前为按当前在途切片简写，改后恢复 Group A 1–5 与 Group B 6–9 完整原文口径）。严格执行 RED→GREEN TDD：先写入 `test/caption_qa_bilingual_mount_c8_20261225_test.dart` 确认 `PURE_RED_EXIT_CODE=1`（5/5 纯行为 RED），再仅在 `lib/professional_workbench_panels.dart` 新增 2 条导入与 2 个默认折叠 `_CollapsibleMountedPanelSection`（`+16` 行，未触碰 `ProfessionalEditingToolbar` 及其他页签）。云端 Linux Flutter Widget 实跑复验：`flutter analyze --no-pub` **`No issues found!`**；串行回归 C8 `5/5` + C7 `6/6` + C6 `6/6` + C5 `5/5` + M10 `5/5` = **`27/27 All tests passed!`**。
