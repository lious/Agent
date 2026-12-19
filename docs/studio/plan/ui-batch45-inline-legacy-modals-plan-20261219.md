# UI Batch 45 纯文档规划 R1：遗留弹窗内联化与固定宽容器 `390×844` 窄屏适配（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划，提请 Studio开发 四方 4/4 审阅。  
> **基线**：`bae526a9`（`feat/studio-foundation-20261125`）。独立工作区 `/workspace/studio-art-ui-batch45-inline-legacy-modals-plan-20261219`，分支 `art/ui-batch45-inline-legacy-modals-plan-20261219`，`remote.origin.pushurl = DISABLED`，未推送。  
> **诚实口径**：仅限云端 Linux 本机 Flutter 组件单测口径；不宣称六端真机验收或直接 RTC 可用；不触碰已关闭项（源字幕裁切、MP4/预览烧录、I-007、`syncLock`、limiter 门禁等）。

## 1. 目标与问题实证（基于 `bae526a9` 实码）

对照全局实码，以下遗留弹窗与固定宽容器在 `390×844` 窄屏下必然溢出或违反「能内联不弹窗」与 `>= 48×48dp` 触控规范：

1. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart`**：
   - `:615–631`（字幕导出预览 `pro-caption-export-${format.name}`）：点击后弹 `showDialog`/`AlertDialog` 且硬编码 `width: 600`；
   - `:743–838`（`_InterchangeDialog`）：已无任何调用方（`showProfessionalInterchange` 已改走 `c.session.openInterchangeRail()`），仍残留硬编码 `width: 650` 的 `AlertDialog` 死代码；
   - `:840–875`（`showProfessionalQueue`）：保留兼容签名但硬编码 `width: 650`。
2. **`packages/studio_editor_ui/lib/media_bin_panel.dart`**：
   - `:117–123`、`:342–377`（`_MediaPathDialog`）：导入/重连媒体路径走 `showDialog`/`AlertDialog`。
3. **`packages/studio_editor_ui/lib/settings_capability_center.dart`**：
   - `:74–122`：`SettingsCapabilityCenter` 内部硬编码 `Row([SizedBox(width: 260), VerticalDivider, Expanded(...)])`，`390×844` 下内容区被挤至 `< 130px`；
   - `:81–90`：点击「快捷键方案」（`pro-keymap-settings`）在设置中心上再弹嵌套 `showProfessionalKeymaps` 弹窗；
   - `:130–167`：`showSettingsCapabilityCenter` 硬编码 `SizedBox(width: 960, height: 640)`，`390×844` 必溢出。
4. **`packages/studio_editor_ui/lib/professional_keymaps.dart`**：
   - `:31–85`：仅提供弹窗版 `showProfessionalKeymaps`（被既有测试 `compact_responsive_drawer_20261219_test.dart` T4 直接调用），缺少可嵌入 `SettingsCapabilityCenter` 的内联面板组件。
5. **`packages/studio_editor_ui/lib/snap_controls.dart`**：
   - `:88–95`：`_SnapRuler` 外层硬编码 `SizedBox(height: 64, width: 600)`，`390×844` 必溢出。

## 2. 方案 A（推荐）：内联替代 + 自适应约束 + 既有 API 与 Key 零破坏

1. **字幕导出预览内联化（`professional_workbench_panels.dart`）**：
   - 移除 `:618` `showDialog`/`AlertDialog`，改为在字幕导出格式按钮下方内联展开预览卡（`Key('pro-caption-export-preview-inline')`、关闭按钮 `Key('pro-caption-export-preview-close')`、`>= 48×48dp` 触控区、`EditingBayTokens` 表面与边框、自适应宽度）；保留既有 `pro-caption-export-srt/vtt/ass` Key 与导出文本内容，兼容 `professional_panels_test.dart` 与 `commercial_ui_interactive_*` 既有测试；
   - 清理零引用死代码 `_InterchangeDialog`（`:743–838`）；
   - `showProfessionalQueue` 保留公开兼容签名，并将固定 `width: 650` 改为视口自适应 `(MediaQuery.sizeOf(context).width - 48).clamp(260.0, 650.0)`。
2. **媒体路径输入内联化（`media_bin_panel.dart`）**：
   - 移除 `_MediaPathDialog` 与 `showDialog`，改为在 `MediaBinPanel` 顶部内联展开路径输入卡（`Key('media-path-inline-card')`），**完整保留**既有测试依赖的 `Key('media-path-field')` 与 `Key('media-path-confirm')` 及「取消」按钮（`>= 48×48dp`、`EditingBayTokens`）。
3. **设置与能力中心自适应 + 快捷键内联嵌入（`settings_capability_center.dart` + `professional_keymaps.dart`）**：
   - 从 `professional_keymaps.dart` 拆出可复用内联组件 `ProfessionalKeymapsInlinePanel`（保留原有 `pro-keymap-presets`、`pro-keymap-conflicts` Key 与行为），并保留公开 `showProfessionalKeymaps` 供既有 T4 测试零破坏；
   - `SettingsCapabilityCenter` 使用 `LayoutBuilder`：宽屏（`>= 600dp`）保持左侧 260dp 导航 + 右侧内容；窄屏（`< 600dp`，如 `390×844`）切换为顶部横向可滚动 `>= 48dp` 导航条 + 下方内容区；点击 `pro-keymap-settings` 时在内容区直接内联渲染 `ProfessionalKeymapsInlinePanel`（零嵌套弹窗）；
   - `showSettingsCapabilityCenter` 将固定 `960×640` 改为视口自适应钳位（窄屏 `insetPadding: EdgeInsets.all(8)`、宽高钳位至可用视口，桌面端上限保持 `960×640`），零溢出。
4. **吸附标尺自适应宽（`snap_controls.dart`）**：
   - `:88–95` 由 `SizedBox(height: 64, width: 600)` 改为 `ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: SizedBox(height: 64, width: double.infinity, ...))`，桌面端上限不变、`390×844` 零溢出。

## 3. 严格边界（不触碰项）

- **不触碰** `packages/studio_editor_ui/lib/studio_editor_ui.dart`（含 `:2889` 源裁切已关闭项弹窗，绝不扩源裁切功能）；
- **不触碰** `workbench_editing_bay_theme.dart`、`studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频引擎实现、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/`、`native/` 与冻结测试；
- 严守纯 Flutter/Dart + `package:material_ui/material_ui.dart` + `EditingBayTokens`、零 `Color(0x...)` 硬编码、零 `DateTime.now`/`Timer.`。

## 4. 先红后绿 TDD 计划（T1–T4）

新增独立测试文件 `packages/studio_editor_ui/test/workbench/ui_batch45_inline_legacy_modals_20261219_test.dart`：
- **T1（字幕导出内联预览）**：点击 `pro-caption-export-srt` 在内联卡 `pro-caption-export-preview-inline` 展示字幕导出预览，无 `AlertDialog`，`390×844` 零溢出且关闭按钮 `>= 48×48dp`；
- **T2（媒体路径内联输入）**：触发导入/重连后展示 `media-path-inline-card`，无 `AlertDialog`，通过 `media-path-field` + `media-path-confirm` 正常触发 `probe` 并写入 `MediaBinPanel`，`390×844` 零溢出；
- **T3（设置中心窄屏自适应 + 快捷键内联）**：在 `390×844` 打开 `showSettingsCapabilityCenter` 与 `SettingsCapabilityCenter` 零溢出；点击 `pro-keymap-settings` 内联渲染 `ProfessionalKeymapsInlinePanel`（`pro-keymap-presets` 可见且无新增 `AlertDialog`）；
- **T4（吸附标尺窄屏自适应）**：`390×844` 下渲染吸附预览标尺 `snap-ruler` 零溢出且宽度不超过可用视口。

回归范围：`dart analyze` 0 问题 + Batch 45 T1–T4 + `compact_responsive_drawer_20261219_test.dart` + `professional_panels_test.dart` + `proxy_relink_wiring_test.dart` + `timeline_editing_bay_tokens_20261219_test.dart`。

## 5. R1 自审记录

- 核验全部 5 个目标文件在 `bae526a9` 的实码行号与既有测试依赖，确保既有 `Key`（`pro-caption-export-*`、`media-path-field`、`media-path-confirm`、`pro-keymap-presets`、`snap-ruler`）与公开函数签名零破坏；
- 确认不触碰 `studio_editor_ui.dart` barrel 与已关闭项源裁切弹窗；仅限云端 Linux 本机组件单测口径。

## R2 TDD 编码实证（仅限云端 Linux 本机口径）

- **基线**：`86cdf9ae`（分支 `art/ui-batch45-inline-legacy-modals-code-20261219`，`remote.origin.pushurl=DISABLED`）。
- **先红（RED）**：先写 `packages/studio_editor_ui/test/workbench/ui_batch45_inline_legacy_modals_20261219_test.dart`（T1–T4），未改生产代码前运行 `flutter test --no-pub` → `CLEAN_RED_EXIT=1`（缺失 `ProfessionalKeymapsInlinePanel`）。
- **后绿（GREEN）**：
  - `packages/studio_editor_ui/lib/professional_keymaps.dart`：抽出 `ProfessionalKeymapsInlinePanel`（`EditingBayTokens.surfaceRaised`/`hairline`），保留 `pro-keymap-presets` / `pro-keymap-conflicts` 与 `showProfessionalKeymaps` 兼容签名；
  - `packages/studio_editor_ui/lib/settings_capability_center.dart`：`LayoutBuilder` 在 `< 600px` 切垂直堆叠，`pro-keymap-settings` 内联切换 `ProfessionalKeymapsInlinePanel`（零嵌套 `AlertDialog`），`showSettingsCapabilityCenter` 宽高按 `MediaQuery.sizeOf` 自适应 clamp；
  - `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：字幕导出预览内联为 `_CaptionExportInlineSection`（`pro-caption-export-preview-inline` + `>= 48×48dp` `pro-caption-export-preview-close`，保留 `pro-caption-export-srt/vtt/ass`），删除零调用死代码 `_InterchangeDialog`，`showProfessionalQueue` 宽度按视口 clamp 且 `DropdownButtonFormField` 补 `isExpanded: true` 修复 `390×844` 实测溢出；
  - `packages/studio_editor_ui/lib/media_bin_panel.dart`：`_MediaPathDialog` 改为内联 `media-path-inline-card`（零 `showDialog`/`AlertDialog`，保留 `media-path-field` / `media-path-confirm` 及 `>= 48×48dp` 触控区）；
  - `packages/studio_editor_ui/lib/snap_controls.dart`：`_SnapRuler` 外层 `SizedBox(width: 600)` 改为 `ConstrainedBox(maxWidth: 600)` + `width: double.infinity`。
- **实测结果**：
  - `dart analyze`：`professional_keymaps.dart`、`settings_capability_center.dart`、`media_bin_panel.dart`、`snap_controls.dart`、`ui_batch45_inline_legacy_modals_20261219_test.dart` → `No issues found!`（`professional_workbench_panels.dart` 0 新增告警）；
  - `flutter test --no-pub`：Batch 45 T1–T4 + `proxy_relink_wiring_test.dart` + `media_cache_wiring_test.dart` + `timeline_editing_bay_tokens_20261219_test.dart` + `compact_responsive_drawer_20261219_test.dart` 全绿；
  - 静态与边界门禁：`MEDIA_BIN_DIALOG_GATE=0_HITS`、`BOUNDARY_GATE=0_HITS`，零触碰 barrel、`workbench_editing_bay_theme.dart`、`apps/`、`docs/implementation/`、schema v9、`LICENSE.core` 与冻结测试。
