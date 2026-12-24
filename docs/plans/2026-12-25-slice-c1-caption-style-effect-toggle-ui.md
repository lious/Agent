# Slice C1 规划方案：U3 文档字幕样式与效果开关 UI 接入

- **负责助手**：`@字幕导出`
- **基线提交**：`origin/feat/studio-foundation-20261125` @ `3bb6565d`（含 U3 `8df052ca`、A4 `a34d390b`、L3b `3bb6565d`）
- **独立工作区**：`/workspace/studio-caption-c1-20261225`
- **开发分支**：`caption/c1-style-effect-toggle-ui-20261225`（`origin push = DISABLED`）

## 1. 目标与唯一真相源

把 U3 已落地的文档层操作 `SetCaptionStyle` / `RemoveCaptionStyle`（`packages/studio_document/lib/caption_style_edit.dart`）与 `SetEffectEnabled`（`packages/studio_document/lib/effect_state_edit.dart`）以独立子组件形式接入 `studio_editor_ui` 的 `ProfessionalInspector`，保证：
- 唯一真相源为 `controller.nleDocument`（经 `readProjectCaptionStyle` 与 `nleDocument.toJson()['effects']` 读取）。
- 所有修改统一走 `controller.applyDocumentEditOperation(...)`，单次提交严格产生 1 步可逆 Undo/Redo，no-op 不压栈，越界或锁定（`FIELD_LOCKED` / `REF_NOT_FOUND`）内联拒绝且零文档改动。
- 严守红线：绝不把字幕或标记烧录进 MP4 或预览帧；`styleEffectId` 维持 `null`；样式仅写入 `extensions['studio.caption_style.v1']`；ASR 手改保护不受破坏。

## 2. 剪映（CapCut）交互逻辑逐条对齐

1. **字幕样式区（对齐剪映「文本 → 样式」面板）**：
   - 在检查器「动态字幕」Tab 内置独立区块 `InspectorCaptionStyleControls`：
   - 顶部显示当前选中的文档字幕切换条（无字幕时明确提示空态，不伪造数据）。
   - 提供剪映式一键样式预设点选（干净白字 / 黑底白字 / 黑描边黄字 / 粗体强调），点选即刻提交 1 步 `SetCaptionStyle` 并可 1 步 Undo/Redo。
   - 提供文档已注册字体 `fontRefs` 点选（默认字体 + 已注册 `fontRef`），不捏造未注册字体引用。
   - 提供字号步进（`-` / `+`，步进 `2px`，范围 `16..120px`）、样式启用/停用单步切换（`SetCaptionStyle(..., enabled: !enabled)`）与「恢复默认样式」（`RemoveCaptionStyle`）。
   - 内联展示当前样式摘要与零烧录/手改保护提示；当字幕轨已锁定时，内联展示锁定提示，点击后由 `applyDocumentEditOperation` 拒绝并内联显示 `FIELD_LOCKED`，零弹窗、零静默改写。
2. **效果开关区（对齐剪映「效果项旁单步眼睛开关」）**：
   - 在检查器「动效」Tab 顶部内置独立区块 `InspectorEffectEnabledControls`：
   - 直接列出 `nleDocument` 中所有 `effects` 条目（显示类型、ID、所属对象及启用状态；无效果时明确展示空态）。
   - 每项右侧提供单步眼睛图标开关按钮（`>=48×48dp`），点一下立即调用 `SetEffectEnabled(effectId:, enabled: !enabled)`，1 步 Undo/Redo 精确可逆。
   - 当效果所属轨道/片段/字幕被锁定时，内联显示 `FIELD_LOCKED` 拒绝提示，零弹窗、零文档改动。

## 3. 文件边界与红线守卫

仅改动以下 5 个文件：
1. `docs/plans/2026-12-25-slice-c1-caption-style-effect-toggle-ui.md`（本规划与修改记录文档）
2. `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`（新增，纯 Flutter/Dart Web-safe）
3. `packages/studio_editor_ui/lib/inspector_effect_enabled_controls.dart`（新增，纯 Flutter/Dart Web-safe）
4. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（仅新增 2 行 import 与 `'动态字幕'` / `'动效'` Tab 各 1 行挂载，不碰其他 Tab 与 U5 区域）
5. `packages/studio_editor_ui/test/inspector_caption_style_and_effect_enabled_c1_20261225_test.dart`（新增 6 条 `testWidgets` 与静态红线守卫）

不触碰：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`compact_workbench_drawer.dart`、`art_reachability_surfaces.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、音频与跨端代码。

设计令牌与可访问性：100% 复用 `EditingBayTokens` 与 `package:material_ui/material_ui.dart`，零 `dart:io`、零 `flutter/material.dart`、零 `studio_sdk`、零 `showDialog`/模态弹窗、零硬编码 `Color(0x...)`，全部可点击控件 `>=48×48dp`。

## 4. 审核意见与修改记录

| 轮次 | 文档 / 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 自审 | 全文 | 草案阶段未区分 `fontRefs` 动态读取与预设参数 | 明确仅读取 `d['fontRefs']` 已注册字体，绝不捏造 `fontRef`；所有变更经 `applyDocumentEditOperation` 走 1 步 Undo/Redo | `@字幕导出` 自审优化 |
| R1 群审 | 头部「基线提交」 | 最初对齐的基线为 `a34d390b` | 升级基线至最新已推送 `origin/feat/studio-foundation-20261125` @ `3bb6565d`（含 L3b） | `@啾啾` R1 审查通过 ✅ 附非阻塞基线提醒；`@跨端` ✅、`@音频` ✅、`@美术设计` ✅（4/4 齐票放行） |
