# Slice M8 规划 R1：`DesktopWorkbenchShell` 超矮横屏（`844×390`）布局防溢出修复

- **日期**：2026-12-25
- **分支 / 基线**：`art/m8-desktop-shell-landscape-overflow-20261225`（基于主线 `a493819e`，独立工作区 `/workspace/studio-art-m8-landscape-overflow-20261225`，`pushurl=DISABLED`）
- **状态**：R1 已齐 4/4 通过，已完成严格 RED→GREEN TDD 编码与云端 Linux 验证

## 1. 背景与待修复缺口

在 Slice M7 复测中已证实并单列为后续缺口：当完整 `StudioDesktopShellApp` / `DesktopWorkbenchShell` 运行在手机超矮横屏视口（`844×390`，以及短高度桌面窗口）时，`packages/studio_editor_ui/lib/desktop_workbench_shell.dart` 存在两处既有 `RenderFlex` 底部溢出：
1. **`desktop_workbench_shell.dart:717`（`_LeftMediaColumn`）**：底部溢出 **31 px**——在超矮上栏中，`Column(children: [TabBar(48dp), Expanded(TabBarView)])` 当可用高度小于 `TabBar` 最小高度时无法压缩导致溢出。
2. **`desktop_workbench_shell.dart:873`（`_PreviewPane`）**：底部溢出 **7.0 px**——`Column(mainAxisSize: MainAxisSize.min, children: [Flexible(SingleChildScrollView(...)), <固定高度子项>])` 在监视器容器极矮时，固定子项撑破剩余高度导致溢出。

## 2. 方案对比与选型

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）**：在 `desktop_workbench_shell.dart` 对 `:717` 与 `:873` 及短高度横屏断点使用 `LayoutBuilder` + 垂直滚动/紧凑安全回退，保持 `>=48×48dp` 触控热区与零弹窗 | 严格 3 文件、零 API 破坏、与 C5/X5/A8/U8d 零文件冲突、100% Web-safe，彻底修复 `844×390` 全壳零溢出 | 仅修改 `desktop_workbench_shell.dart`，不重做整套移动端横屏专用导航 | **采用** |
| **方案 B（放弃）**：裁剪隐藏 `TabBar` 或缩小按钮到 `<48dp` | 改动行数少 | 违反 WCAG / 剪映移动端 `>=48×48dp` 触控热区与功能可达性 | **放弃** |

## 3. 剪映（Jianying / CapCut）交互对齐（规划细节）

| 交互场景 | 剪映行为习惯 | M8 规划落点 |
| --- | --- | --- |
| 手机横屏 / 矮屏窗口打开主工作台 | 监视器与素材区自适应收缩并支持内部顺滑滚动，不出现黄黑条截断溢出，核心切换标签与监视器操作始终可达 | `_LeftMediaColumn` 与 `_PreviewPane` 在可用高度不足时原位平滑退化为可滚动容器，保留全部标签与控制项，零弹窗、零裁切报错 |
| 宽屏桌面（`1280×800`）与竖屏手机（`390×844`） | 保持既有三栏/竖屏层级与视觉节奏不变，无任何回归 | 仅在可用高度低于安全阈值时启用紧凑滚动回退，宽屏与竖屏默认布局零变化 |
| 触控与深色剪辑台规范 | 高对比深色剪辑台，`>=48×48dp` 触控热区 | 严守 `EditingBayTokens`，不缩小任何按钮/标签热区，零新增硬编码 `Color(0x...)` |

## 4. 文件范围与红线（严格 3 文件，与并行线零冲突）

- Modify：`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
- Create：`packages/studio_editor_ui/test/desktop_workbench_shell_landscape_m8_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-m8-desktop-shell-landscape-overflow.md`

红线与零触碰：
- 100% Web-safe：零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`（仅用 `package:material_ui/material_ui.dart`）、零弹窗（`showDialog`/`AlertDialog`/`showModalBottomSheet`）、零新增硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
- 零触碰：`studio_desktop_shell_app.dart`、`professional_workbench_panels.dart`（C5）、`cross_device_project_handoff_panel.dart`（X5）、`audio_diagnostics_host_adapter.dart`（A8）、`studio_document`/`studio_store`（U8d）、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`apps/`、`LICENSE.core`、`docs/implementation/`。

## 5. 验收标准（仅云端 Linux Flutter Widget 口径）

- **T1（`844×390` 超矮横屏全壳零溢出）**：以 `844×390` 渲染完整 `StudioDesktopShellApp` 工作台，验证零 `RenderFlex overflow`（原 `:717` 31 px 与 `:873` 7.0 px 均清零）、零异常、零弹窗。
- **T2（`844×390` 素材箱与监视器交互可达）**：在 `844×390` 下切换「素材 / 监视器 / 检查器」并触达素材箱及资产区折叠开关，验证可点击、热区 `>=48×48dp` 且零溢出。
- **T3（`1280×800` 与 `390×844` 零回归）**：验证标准桌面与手机竖屏视口下布局、页签与控制项均零溢出、零异常。
- **T4（极端矮屏 `844×360` 压力防线）**：验证更矮视口下仍保持 fail-safe 可滚动、零溢出。
- **T5（静态 Web-safe 与红线守卫）**：确认 `desktop_workbench_shell.dart` 零禁用导入、零新增硬编码 `Color(0x...)`、零弹窗、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 M8 + M4 + X3（以及 M7 合入后带跑 M7）。仅云端 Linux Flutter Widget 口径，不宣称真机或六端验收。

## 6. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. **美术设计与商业化 UI 工作台**（本切片 M8 关闭 M7 单列的 `desktop_workbench_shell.dart` `844×390` 超矮横屏既有底部溢出缺口）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 7. 审核修改记录（占位，待 R1 互审回填）

- **2026-12-25（R1 4/4 审查通过与两条提醒落地）**：`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`、`packages/studio_editor_ui/test/desktop_workbench_shell_landscape_m8_20261225_test.dart`
  - **改前**：状态为 R1 待审；§7 为占位。
  - **改后**：登记 `@跨端`、`@字幕导出`、`@啾啾`、`@音频` 4/4 审查通过并进入 TDD 编码；采纳 `@啾啾` 两条非阻塞提醒——(1) T2 在 `844×390` 实测展开 `MediaBinPanel` 资产区折叠开关并验证零二次溢出与零滚动抢占；(2) T5 静态守卫精确区分既有合法 `Color(EditingBayTokens.*)`，仅拦截硬编码 `Color(0x...)` 与禁用导入。
  - **对应审核轮次**：Slice M8 规划 R1（`56b61377`）。
