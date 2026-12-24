# Slice M5：工作台「动态字幕」页签默认折叠内联挂载 C3 `CaptionMotionImportPanel`

- **基线提交**：`35117620`（`origin/feat/studio-foundation-20261125`）
- **所属工作区 / 分支**：`/workspace/studio-art-m5-mount-c3-20261225` / `art/m5-mount-c3-caption-motion-20261225`
- **4/4 规划审批**：`@音频` ✅、`@跨端` ✅、`@啾啾` ✅、`@字幕导出` ✅

## 1. 剪映（Jianying / CapCut）交互与视觉对齐

1. **右侧检查器模块化默认折叠**：在 `ProfessionalInspector` 的「动态字幕」页签内，紧随 C1（样式/字号/字体回退）与 C2（批量字幕编辑与 I-010 诊断）之后，新增 `_CollapsibleMountedPanelSection` 默认折叠分段「字幕动效预设与外部导入/ASR 合并（C3）」，首屏保持清爽无信息过载。
2. **原地内联操作、零弹窗**：展开后直接内联渲染 `CaptionMotionImportPanel(controller: c)`（不伪造 `assFontPolicy`），动效芯片（渐显/上滑/渐隐/卡拉OK/清除）、外部 SRT/VTT/ASS 粘贴导入与 ASR 安全合并均在当前属性面板原地完成，不弹任何模态框。
3. **高对比深色视觉与三端触控**：复用 `EditingBayTokens` 与 `_CollapsibleMountedPanelSection`，触控目标 `>= 48×48dp`，在 `1280×800` / `390×844` / `844×390` 下零溢出；保留 C3 全部 3 枚不可关闭诚实锁（零字幕烧录、任意 ASS 无损往返未实现、预览与导出一致性未闭环）。

## 2. 改动文件与边界红线

- **改动文件（仅 3 文件）**：
  1. `docs/plans/2026-12-25-slice-m5-mount-c3-caption-motion-import.md`
  2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
  3. `packages/studio_editor_ui/test/workbench_mount_c3_m5_20261225_test.dart`
- **明确不动红线**：零触碰 `caption_motion_import_panel.dart` 本体、C1/C2/A5/A6/X2/M3 本体、`studio_document`、`studio_store`、`schemas/project.schema.json`、`user_version=9`、`CaptionStore`、`native/` 及任何已关闭项。

## 3. 验证口径（仅云端 Linux Flutter Widget 实跑）

- 仅代表云端 Linux Flutter Widget 实跑结果，不宣称真机或六端（Web/macOS/Windows/Linux/iOS/Android）完成验收。
- 实跑范围：2 目标文件 `flutter analyze --no-pub` 0 问题；M5（5/5）+ M4（7/7）+ C3（6/6）+ C2（7/7）+ C1（6/6）+ ASS 导出 UI（1/1）全绿。
