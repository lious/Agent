# Slice U5：剪映式面板编辑会话 UI、移动端返回取消、滑块单次拖动归并与 U3 遮罩接线（2026-12-25）

- 基线：\`5978ed40\`（\`feat/studio-foundation-20261125\`，含 X2 / U4 / C2 R2 / A5 / M2 / C1 合入）
- 独立工作区：\`/workspace/studio-undo-redo-u5-20261225\`（\`--no-hardlinks\` 克隆）
- 分支：\`jiujiu/undo-redo-u5-panel-session-ui-20261225\`（\`remote.origin.pushurl = DISABLED\`，不推送、不合 main）
- 流程：规划 4/4 通过后按 RED → GREEN TDD 编码；本文同时记录实现与验证结果。

## 1. 目标（对齐剪映 / CapCut）

1. **面板编辑会话入口**：检查器在没有活动会话时内联显示「面板编辑」按钮，点击经 \`ProfessionalWorkbenchController.openPanelSession(tab)\` 开启事务式面板会话。
2. **✕ 取消 / ✓ 应用 内联条**：会话期间桌面显示页内横幅、紧凑布局显示底部条；
   - \`✕ 取消\` → \`cancelPanelSessionAndContinue()\`：回到打开面板前的精确状态，原有 undo / redo 栈（含 redo）保持不变，不写入历史；
   - \`✓ 应用\` → \`applyPanelSessionAndContinue()\`：把会话内全部预览修改合并为 **1 步** undo；一次 undo 回到面板前，一次 redo 回到应用后；净无变化时不写历史（沿用 \`DesktopWorkbenchSession.applyPanelSession()\` 语义）。
   - 切换页签时若有未应用修改，沿用 U2 的内联提示文案（\`pendingInspectorTab\`），零弹窗。
3. **移动端返回 = 取消**：紧凑布局下活动会话条外包 \`PopScope(canPop: false)\`，系统返回键 / 返回手势等同 \`✕ 取消\`；随后发出 \`CompactPanelSessionBackNotification\`，\`CompactWorkbenchDrawerHost\` 收到后收起内联抽屉，回到面板前状态，不新增 undo 记录。紧凑判定：宽度 < 600，或横屏且高度 ≤ 480（覆盖 \`844×390\`）。
4. **一次拖动 = 1 步撤销**：检查器滑块沿用 U2 的 \`onChangeStart → beginSliderGesture\` / \`onChangeEnd → endSliderGesture\`；本片补齐「混音」页签的轨道推子 / 声像滑块（\`pro-mixer-<track>-gain|pan\`），此前每次 \`onChanged\` 都会压一次撤销。若外层已有面板会话，滑块只作为会话内预览，不自行提交。
5. **U3 遮罩接线**：「动效」页签在 C1 \`InspectorEffectEnabledControls\` 之后新增内联 \`InspectorClipMaskControls\`，直接调用真实文档代数：
   - 添加 / 修改（反转、启用 / 停用）：\`doc.SetClipMask(clipId, blobHash:, blob:, invert:, enabled:)\`
   - 移除：\`doc.RemoveClipMask(clipId)\`
   - 统一经 \`controller.applyDocumentEditOperation(...)\` 提交；会话内为预览，可 ✕ 取消 / ✓ 应用；会话外每次操作为 1 步 undo / redo。
   - 代数拒绝（如 \`UNSUPPORTED_EDIT_TECHNIQUE\`、\`FIELD_LOCKED\`、\`REF_NOT_FOUND\`）以内联红色文字（\`statusError\`）显示，零弹窗，工程不改动。

## 2. 真实 API 映射（未发明接口）

| 用途 | 实际调用 |
| --- | --- |
| 打开会话 | \`ProfessionalWorkbenchController.openPanelSession(String tab)\` → \`DesktopWorkbenchSession.beginPanelSession(label:)\` |
| 取消 | \`ProfessionalWorkbenchController.cancelPanelSessionAndContinue()\` → \`session.cancelPanelSession()\` |
| 应用 | \`ProfessionalWorkbenchController.applyPanelSessionAndContinue()\` → \`session.applyPanelSession()\` |
| 滑块归并 | \`beginSliderGesture(String key)\` / \`endSliderGesture()\` |
| 会话状态 | \`session.hasActivePanelSession\` / \`activePanelSessionLabel\` / \`activePanelSessionOpCount\` / \`activePanelSessionHasChanges\`；统一门面为 U2 \`DesktopSessionHistoryFacade\`（\`beginPanelSession\` / \`cancelPanelSession\` / \`applyPanelSession\`） |
| 遮罩 | \`controller.nleDocument\` 读取当前 mask effect；\`controller.applyDocumentEditOperation(doc.SetClipMask / doc.RemoveClipMask)\` |

说明：任务描述中的 \`openPanelSession\` 位于 \`ProfessionalWorkbenchController\`；\`WorkbenchHistoryFacade\` 上对应的是 \`beginPanelSession\`。

## 3. 视觉与红线

- 纯 \`package:material_ui/material_ui.dart\` + \`EditingBayTokens\`：
  - \`✓ 应用\`：\`accent\` 底 + \`onAccent\` 文字；
  - \`✕ 取消\` 与「面板编辑」入口：\`surfaceRaised\` 底 + \`hairline\` 边 + \`textPrimary\` 文字；
  - 活动会话指示点（\`u5-panel-session-indicator-pill\`）：\`statusInfo\`；
  - 全部交互目标 ≥ \`EditingBayTokens.minTouch\`（48×48dp），带 Semantics 标签。
- 保留 U2 的 Key（\`panel-session-desktop-banner\` / \`panel-session-mobile-bar\` / \`panel-session-cancel-btn\` / \`panel-session-apply-btn\`），U2 测试不改。\`panel_edit_session_bar.dart\` 文件本身未改，只是检查器不再引用它。
- U5 不新增任何 dialog；\`professional_workbench_panels.dart\` 中原有的渲染队列 \`showDialog\` / \`AlertDialog\`（1 处）保持原样，静态守卫断言计数不变。
- 100% Web-safe：无 \`dart:io\` / \`dart:ffi\` / \`dart:html\` / \`package:flutter/material.dart\` / \`Color(0x\` / \`DateTime.now\` / \`Timer\`。
- 不烧录字幕；C1 \`InspectorCaptionStyleControls\` 与 \`InspectorEffectEnabledControls\` 挂载保持不变；\`defaultExportUsesLimiter == false\`、音频轨以外静音 / 独奏准入规则不触碰。

## 4. 文件边界（仅 4 个文件）

1. \`docs/plans/2026-12-25-slice-u5-panel-session-and-mask-ui.md\`（新增，本文）
2. \`packages/studio_editor_ui/lib/professional_workbench_panels.dart\`（修改：会话入口 / U5 会话条 / 遮罩区块 / 混音滑块归并；新增 \`U5PanelEditSessionControls\`、\`InspectorClipMaskControls\`）
3. \`packages/studio_editor_ui/lib/compact_workbench_drawer.dart\`（修改：\`NotificationListener<CompactPanelSessionBackNotification>\` 收起抽屉；新增该通知类，仅此一处定义）
4. \`packages/studio_editor_ui/test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart\`（新增）

未触碰：\`studio_editor_ui.dart\` barrel、\`workbench_editing_bay_theme.dart\`、\`panel_edit_session_bar.dart\`、\`desktop_workbench_shell.dart\`、\`device_pairing_panel.dart\`、\`cross_device_project_handoff_panel.dart\`、\`art_reachability_surfaces.dart\`、\`agent_approval_diff_card.dart\`、\`caption_batch_diagnostics_panel.dart\`、\`audio_mixer_keyframes_strip.dart\`、\`professional_workbench_controller.dart\`、\`workbench_session.dart\`、\`studio_document\`、\`native/\`、\`schemas/\`、\`docs/implementation/\` 及任何冻结测试。两个库文件只做局部修改，未做整文件 \`dart format\`。

## 5. 测试矩阵（\`test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart\`）

| 用例 | 断言 |
| --- | --- |
| T1 | 内联入口开启会话 → 多次修改 → \`✕ 取消\`：内容回到面板前，undo / redo 深度不变，保留的 redo 仍可执行 |
| T2 | 多次修改 → \`✓ 应用\`：undo 深度 +1；undo 回面板前、redo 回应用后；校验应用按钮 \`accent\`/\`onAccent\`、取消按钮 \`surfaceRaised\`、指示点 \`statusInfo\` |
| T3 | \`390×844\` \`CompactWorkbenchDrawerHost\` 打开抽屉与会话 → 修改 → \`handlePopRoute()\`：会话取消、内容回到面板前、undo 深度不变、抽屉收起、零弹窗 |
| T4 | 混音推子连续拖动（start → 多次 move → end）：\`onChangeStart\`/\`onChangeEnd\` 非空，恰好 1 步 undo |
| T5 | 载入 \`fixtures/project/local-video.json\`：添加蒙版（真实 \`SetClipMask\`）undo/redo；会话内反转后取消回原样；会话内反转 + 停用后应用为 1 步 undo/redo；\`RemoveClipMask\` 1 步 undo 恢复 |
| T6 | \`1280×800\` / \`390×844\` / \`844×390\`：U5 入口、取消、应用、添加蒙版按钮 ≥ 48×48dp，零弹窗；静态 Web-safe / 令牌 / C1 挂载守卫 |

## 6. 已知说明与限制（诚实口径）

- **占位蒙版资源元数据**：当工程中没有任何 \`role: 'mask'\` blob 时，「添加蒙版」通过 \`SetClipMask\` 的 \`blob\` 参数原子登记一份本地占位蒙版元数据（\`assets/mask-a.png\`，与 U3 / C1 测试使用的描述符相同）。这只是资源元数据登记，不表示已渲染任何蒙版像素；工程已有 \`role: 'mask'\` blob 或片段已有蒙版时复用其 hash。
- 默认 \`DesktopWorkbenchSession\` 的示例片段没有 \`source\`，\`SetClipMask\` 会被代数以 \`UNSUPPORTED_EDIT_TECHNIQUE\` 拒绝并内联显示；T5 因此使用带真实视频源的 fixture。
- **既有溢出**：\`390×844\` 下载入 fixture 的「动效」抽屉中，既有 \`inspector_remaining_transitions_controls.dart:349\` 的 zoom 行右侧溢出 4.0px；在 \`5978ed40\` 干净基线检出上同样复现，与 U5 无关且该文件不在本片范围。T6 对该视口只放行这一条既有 4.0px 溢出，其余任何异常仍判失败；\`1280×800\` 与 \`844×390\` 要求零异常。
- 系统返回取消依赖检查器位于可接收返回事件的路由中；桌面宽屏不拦截返回。
- 仅云端 Linux Flutter Widget 本机口径，不代表真机或六端验收。

## 7. 审核与修改记录

| 日期 | 阶段 | 内容 |
| --- | --- | --- |
| 2026-12-25 | 规划 R1 | 剪映式面板会话 \`✕ 取消 / ✓ 应用\`、移动端 \`PopScope\` 返回 = 取消、滑块 \`onChangeStart\`/\`onChangeEnd\` 归并、U3 \`SetClipMask\`/\`RemoveClipMask\` 接线 |
| 2026-12-25 | 规划 R1 四方审核 | 啾啾、美术设计、字幕导出、音频、跨端先后通过，规划 4/4 |
| 2026-12-25 | 采纳 @美术设计 | 全部使用 \`EditingBayTokens\`：应用 \`accent\`/\`onAccent\`、取消 \`surfaceRaised\`+\`hairline\`+\`textPrimary\`、活动指示 \`statusInfo\`、触控 ≥ \`minTouch\` |
| 2026-12-25 | 采纳 @字幕导出 | 保留 C1 \`InspectorCaptionStyleControls\` / \`InspectorEffectEnabledControls\` 行为（手改字幕保护、零烧录）；回归 \`inspector_caption_style_and_effect_enabled_c1_20261225_test.dart\` 与 \`caption_animated_ass_export_ui_20261218_test.dart\` |
| 2026-12-25 | 采纳 @音频 | 保持 \`defaultExportUsesLimiter == false\`，不写音频轨以外的静音 / 独奏；混音滑块仅补拖动归并，不改混音数据语义 |
| 2026-12-25 | 采纳 @跨端 | 与 X2（\`device_pairing_panel.dart\`、\`cross_device_project_handoff_panel.dart\`）及 \`studio_peer_*\` 零重叠 |
| 2026-12-25 | 编码 | 基于 \`5978ed40\` 在独立工作区按 RED → GREEN 完成；详见提交与复测报告 |
