# P1-4 UI Batch 31 纯文档规划：移动端/窄屏底部工具栏与内联检查器抽屉 + 固定宽高响应式修复（2026-12-19 Asia/Shanghai）

> **状态**：R2 编码实现完成（已获四方规划审阅 4/4，基于最新主线 `8f7732ff` 在独立工作区完成严格先红后绿 TDD 编码与验证，待四方复测与审核）。
> **依据**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §7 P1 第 #5 项（P1 最后一项）。
> **基线**：`0cdbedaf`（`origin/feat/studio-foundation-20261125`）。规划工作区 `/workspace/studio-art-ui-batch31-p1-compact-responsive-plan-20261219`，分支 `art/ui-batch31-p1-compact-responsive-plan-20261219`，`push=DISABLED`，纯文档、零代码、未推送。
> **诚实口径**：本批仅完成云端 Linux 本机 Flutter Widget 窄屏/横屏/平板视口尺寸测试，**不宣称** iOS/Android/macOS/Windows/Web 六端真机验收或商店发行就绪；不新增任何弹窗，不改动 `StudioPlatformUxProfile` 既有契约或桌面端默认三栏布局。

---

## 1. 现状缺口（基于 `0cdbedaf` 实码核验）

1. **窄屏固定宽度风险（`packages/studio_editor_ui/lib/professional_keymaps.dart:46–48`）**：
   - `showProfessionalKeymaps` 内联内容硬编码 `SizedBox(width: 600, ...)`，在 `< 600px` 窄屏视口（如 `390×844`）下存在水平溢出风险。
2. **固定高度预制库风险（`packages/studio_editor_ui/lib/prefab_asset_library_panel.dart:27–30`）**：
   - `PrefabAssetLibraryPanel` 硬编码 `SizedBox(height: 720, child: PrefabAssetBrowser(...))`，在移动端竖屏/横屏（如 `844×390`）或矮屏平板视口中会撑爆可见高度。
3. **移动端 / 窄屏缺少底部工具栏与内联底部抽屉式检查器（`packages/studio_editor_ui/lib/desktop_workbench_shell.dart:151–255, 550–626`）**：
   - 当前 `compactLayout` 仅提供顶部 3 个 `TabBar`（预览/素材/检查器），查看检查器时预览画面完全不可见；缺少底部 `>= 48×48dp` 快捷工具栏与不遮挡全屏的内联底部抽屉式检查器；
   - 非紧凑模式下的窄中屏/平板横屏（`600 <= width < 960`）左右侧栏下限 `160` / `200` 与上限 `0.4` / `0.45` 在 `width = 720` 时可能过度挤压中央预览舞台。

---

## 2. 方案对比与决策

| 维度 | 方案 A（采纳）：内联 `CompactWorkbenchBottomBar` + 非模态 `CompactInspectorDrawer` + 响应式尺寸钳制 | 方案 B（拒绝）：使用 `showModalBottomSheet` 弹出检查器 |
| --- | --- | --- |
| 零弹窗原则 | 严格遵守（`Stack` 内联非模态抽屉，预览上半部保持可见，零弹窗 API） | 违反零弹窗与同页编辑原则 |
| 既有测试兼容性 | 完整保留既有 `workbench-compact-preview-tab`/`media-tab`/`inspector-tab` 与桌面三栏结构，零回归 | 破坏既有紧凑壳结构 |
| Token 与触控目标 | 全部走 `EditingBayTokens`，所有按钮 `>= 48×48dp` | 默认组件样式易偏离深色剪辑台规范 |

---

## 3. 具体设计

### 3.1 新增 `packages/studio_editor_ui/lib/compact_workbench_drawer.dart`
- 纯 Flutter/Dart（`package:material_ui/material_ui.dart` + `workbench_editing_bay_theme.dart`），零 `Color(0x`、零 `dart:io`/`dart:ffi`、零 `package:studio_sdk/studio_sdk.dart`、零弹窗 API。
- **`CompactWorkbenchBottomBar`**：
  - 仅在 `compactLayout` 时挂在时间线 dock 下方，`height >= 52dp`，背景 `EditingBayTokens.surfaceRaised` + 顶部 `EditingBayTokens.hairline`。
  - 3 个 `>= 48×48dp` 按钮：
    - `Key('compact-bottom-inspector-drawer-btn')`（`'检查器'`，切换内联底部抽屉开关，激活态高亮 `EditingBayTokens.accent`）；
    - `Key('compact-bottom-export-btn')`（`'导出'`，复用既有 `session.openExportRail()`）；
    - `Key('compact-bottom-settings-btn')`（`'设置'`，复用既有 `onOpenSettings`）。
- **`CompactInspectorDrawer`**：
  - 挂在 `DesktopWorkbenchShell` `Stack` 底部（非模态、仅在 `compactLayout && drawerOpen` 时渲染），`Key('compact-inspector-drawer')`；
  - 高度按 `(maxHeight * 0.52).clamp(200.0, 440.0)` 响应式钳制，顶部保留抓手提示条、标题 `'检查器'` 与 `>= 48×48dp` 关闭按钮 `Key('compact-inspector-drawer-close')`；内部直接托管既有 `_RightRailHost`（零重复业务逻辑）。

### 3.2 改动 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
- 将 `DesktopWorkbenchShell` 中紧凑底部抽屉开关态以局部可控状态管理（或抽为轻量 `StatefulWidget` 包装，公开构造参数 100% 不变、零破坏签名）。
- `compactLayout` 底部挂载 `CompactWorkbenchBottomBar` 并在 `Stack` 中条件挂载 `CompactInspectorDrawer`。
- 中屏 / 平板横屏（`layout == WorkbenchLayoutWidth.medium`）时左右侧栏宽度上限收紧至 `width * 0.32` / `width * 0.36`（下限 `140` / `180`），确保中央预览舞台留足宽度。

### 3.3 改动 `packages/studio_editor_ui/lib/prefab_asset_library_panel.dart`
- 将第 28 行 `height: 720` 改为 `(MediaQuery.sizeOf(context).height * 0.55).clamp(240.0, 720.0)`：桌面高屏维持 `720` 上限，移动端/横屏/矮屏自动收缩至 `240–720`，零溢出。

### 3.4 改动 `packages/studio_editor_ui/lib/professional_keymaps.dart`
- 将第 47 行 `SizedBox(width: 600, ...)` 改为 `SizedBox(width: (MediaQuery.sizeOf(context).width - 64).clamp(240.0, 600.0), ...)`，桌面维持 `600`，窄屏（如 `390px`）自动钳制到 `326px`，不改变既有 `Key('pro-keymap-presets')` / `Key('pro-keymap-conflicts')` 与业务行为。

### 3.5 零触碰清单
- 不触碰 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、28 个既有 `*_strip.dart`、`professional_workbench_panels.dart`、`shell_panel_host.dart`、`studio_desktop_shell_app.dart`、字幕导出域、音频域、跨端域、`studio_document`/`studio_sdk`、schema v9 与冻结测试。

---

## 4. TDD 验收计划（T1–T5）

- **T1（窄屏底部工具栏与触控目标）**：在 `390×844` 视口渲染 `DesktopWorkbenchShell`，断言 `CompactWorkbenchBottomBar` 可见，3 个按钮（`compact-bottom-inspector-drawer-btn`、`compact-bottom-export-btn`、`compact-bottom-settings-btn`）尺寸均 `>= 48×48dp` 且无 `RenderFlex` 溢出异常。
- **T2（内联底部检查器抽屉开关）**：点击 `compact-bottom-inspector-drawer-btn` 打开 `Key('compact-inspector-drawer')`，断言抽屉高度不超过视口 60% 且关闭按钮 `Key('compact-inspector-drawer-close')` `>= 48×48dp`，点击后抽屉收起。
- **T3（横屏 / 平板视口适配）**：在 `844×390`（手机横屏）与 `768×1024`（平板竖屏）渲染 `DesktopWorkbenchShell` 与 `PrefabAssetLibraryPanel`，断言 `PrefabAssetLibraryPanel` 高度 `<= 720` 且在 `844×390` 下自动收缩至 `<= 260`，全程无溢出异常。
- **T4（窄屏快捷键面板宽度修复与回归）**：在 `390×844` 视口打开 `showProfessionalKeymaps`，断言无水平溢出且 `Key('pro-keymap-presets')` 正常交互；回归 `professional_panels_test.dart` 与主壳 P0-A/P0-C 测试。
- **T5（静态门禁与分析）**：新增文件与改动行零 `Color(0x`、`dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`package:flutter/material.dart` 或新增弹窗 API；`dart analyze` 新增文件零问题。

---

## 5. 自审清单与修改记录

- [x] 已对照 `0cdbedaf` 实码核验 `professional_keymaps.dart:47`、`prefab_asset_library_panel.dart:28`、`desktop_workbench_shell.dart:151–255, 550–626`。
- [x] 零文件冲突：不碰 `professional_workbench_panels.dart`（Batch 30）、`shell_panel_host.dart` / `studio_desktop_shell_app.dart`（XD10 Batch 28）、`studio_sdk/`（PEC G32）。
- [x] 严格区分云端 Linux 本机 Widget 视口测试口径与真机验收。

- **R1（2026-12-19）**：完成 P1-4 UI Batch 31 纯文档规划与自审，送四方审阅。

- **R2（2026-12-19 编码实证）**：基于最新主线 `8f7732ff` 在独立工作区 `/workspace/studio-art-ui-batch31-p1-compact-responsive-code-20261219`（分支 `art/ui-batch31-p1-compact-responsive-code-20261219`）完成严格先红后绿 TDD（RED 编译失败 → GREEN T1–T4 4/4 + 主壳 P0-A/P0-C / `professional_panels_test` / Token 一致性回归全绿），T5 静态门禁 0 命中，`dart analyze` 改动 5 文件零问题。仅限云端 Linux 本机 Flutter Widget 视口尺寸测试口径。
