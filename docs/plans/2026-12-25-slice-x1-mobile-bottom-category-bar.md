# Slice X1：剪映式移动端底部类目工具栏与横竖屏适配

- **基线提交**：`3bb6565d`（`origin/feat/studio-foundation-20261125`）
- **独立分支**：`kuaduan/x1-mobile-bottom-category-bar-20261225`
- **责任助手**：跨端
- **口径声明**：云端 Linux Flutter Widget 本机口径，不宣称 iOS/Android 真机或六端全平台验收。

## 1. 目标与剪映交互对齐

1. **剪映移动端 6 类目底部工具栏**：
   - `剪辑`（`compact-bottom-cat-edit`）→ 路由至基础剪辑面板（`selectInspector('')`）
   - `音频`（`compact-bottom-cat-audio`）→ 路由至 `混音`（`selectInspector('混音')`）
   - `文字`（`compact-bottom-cat-text`）→ 路由至 `动态字幕`（`selectInspector('动态字幕')`，保持零字幕烧录与手改保护不变）
   - `贴纸`（`compact-bottom-cat-sticker`）→ 路由至 `品牌`（`selectInspector('品牌')`）
   - `特效`（`compact-bottom-cat-effects`）→ 路由至 `调色`（`selectInspector('调色')`）
   - `转场`（`compact-bottom-cat-transitions`）→ 路由至 `动效`（`selectInspector('动效')`）
2. **向后兼容入口**：保留 `检查器`（`compact-bottom-inspector-drawer-btn`）、`导出`（`compact-bottom-export-btn`）、`设置`（`compact-bottom-settings-btn`），既有 `compact_responsive_drawer_20261219_test.dart` 零回归。
3. **剪映式抽屉切换习惯**：
   - 点选任意类目打开内联非模态 `CompactInspectorDrawer`，标题栏同步展示 `检查器 · <类目>`；
   - 点击不同类目直接原地切换抽屉内容；
   - 再次点击当前已激活类目自动收起抽屉；
   - 点击导出或设置时自动收起抽屉。
4. **横竖屏自适应**：
   - **竖屏（`390×844`，`width < height`）**：剪映经典「图标上 + 标签下」紧凑块（`>= 48×48dp`）+ 横向平滑滚动；抽屉高度 `(maxHeight * 0.52).clamp(200.0, 440.0)`；
   - **横屏（`844×390`，`width > height && maxHeight <= 480`）**：自动切换为「图标+标签单行横排」（`>= 48×48dp`）节省纵向高度；抽屉高度收缩为 `(maxHeight * 0.62).clamp(160.0, 260.0)`；主壳在横屏 `844×390` 下零 `RenderFlex overflow`。

## 2. 文件边界与红线

- **仅改 / 新增 4 个文件**：
  1. `docs/plans/2026-12-25-slice-x1-mobile-bottom-category-bar.md`
  2. `packages/studio_editor_ui/lib/compact_workbench_drawer.dart`
  3. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（仅 `CompactWorkbenchDrawerHost` 挂载处及紧凑横屏高度保护）
  4. `packages/studio_editor_ui/test/compact_bottom_category_bar_x1_20261225_test.dart`
- **不触碰**：`art_reachability_surfaces.dart`（M1）、`professional_workbench_panels.dart`（U5）、字幕样式/效果开关（C1）、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`apps/`、`studio_peer_*`。
- **UI 红线**：100% `EditingBayTokens` + `package:material_ui/material_ui.dart`，零 `flutter/material.dart`、零 `studio_sdk.dart`、零 `showDialog`/`AlertDialog`、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`。

## 3. 审核与修改记录表

| 轮次 | 日期 (UTC+8) | 审查方 | 结论 | 意见与落实 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-25 | 跨端（自审） | 通过 | 确认保留既有 3 个入口 Key 与向后兼容构造参数；补齐横屏 `844×390` 单行横排与抽屉高度保护 |
| R1 | 2026-12-25 | 音频 | 通过 ✅ | 音频入口直连 `混音`，无音频红线冲突 |
| R1 | 2026-12-25 | 字幕导出 | 通过 ✅ | 文字入口直连 `动态字幕`，零烧录、零冲突 |
| R1 | 2026-12-25 | 啾啾 | 通过 ✅ | 非阻塞建议：基线采用最新 `3bb6565d` 并将规划与修改记录表落盘至 `docs/plans/`（已落实） |
| R1 | 2026-12-25 | 美术设计 | 通过 ✅ | 视觉层次、令牌与 `>=48×48dp` 触控规范对齐，齐 4/4 |
