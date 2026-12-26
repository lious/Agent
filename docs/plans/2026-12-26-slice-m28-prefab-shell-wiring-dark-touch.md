# Slice M28 规划 R1：`prefab_shell_wiring` 剪映式高对比深色素材库与 `>= 48×48dp` 触控升级

> **分支与工作区**：`/workspace/studio-art-m28-prefab-shell-wiring-dark-touch-20261225` · `art/m28-prefab-shell-wiring-dark-touch-20261225` · 基线 `bc6063a7`（`feat/studio-foundation-20261125`）  
> **状态**：**规划 R1（提请 4/4 只读审查，齐 4/4 前零编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境进行静态分析与串行 Flutter Widget 单测验证，**不宣称**物理真机验证、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、双总清单完整保留（原样逐项核对，不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**：本切片不修改编辑命令栈或逆操作矩阵，保持原状。
2. **Agent 时间线路由**：本切片不触碰 Agent 路由或工具注册表（由 `@啾啾` AG14 持续推进）。
3. **跨端工程互通与归档**：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档协议。
4. **后台任务中心**：本切片纯本地同步 UI 渲染，不引入阻塞任务或弹窗。
5. **全量测试**：本切片补充 M28 专属 5 条 TDD 用例（T1–T5）并串行回归既有 `cast_scenes_nle_persistence_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试继续保持敞口。

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**：本切片不修改渲染或导出管线，不宣称 PEC。
7. **美术设计与商业化 UI 工作台**（**本切片直接推进项**）：将主工作台左侧「素材库」抽屉（`WorkbenchPrefabMediaPane`）、创作中心「模板玩法」画廊（`CreationHubTemplateGallery`）与「已应用素材」状态条（`AppliedPrefabStatusBar`）升级为剪映式高对比深色编辑台 `EditingBayTokens` 视觉层次与 `>= 48×48dp` 全触控热区，覆盖桌面端与移动端主路径。
8. **音频/字幕/跨端三条专项线收口**：本切片零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore` 与跨端 XD10/直接 RTC 策略。
9. **六端全量可视化交互测试**：按用户指令暂缓至其他功能与 UI 收口后执行（每端独立 ≥10,000 用例）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与行为习惯对齐（原创视觉、洁净许可）

1. **高对比深色编辑台容器与明确视觉层级**：
   - `CreationHubTemplateGallery` 外层改用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` 描边，标题使用 `textPrimary`、副标题使用 `textSecondary`，避免浅色/未约束表面刺眼。
   - `WorkbenchPrefabMediaPane` 外层改用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)`，顶部采用响应式 `Wrap` 显示「素材库」标题与当前选中分类胶囊 `workbench-prefab-active-lane-badge`（`surfaceRaised` + `accent` 描边 + `Semantics(liveRegion: true)`），复刻剪映「顶部一眼看清当前所在分类」的直觉反馈。
2. **剪映式横向分类标签条（9 分类一键切换 + 选中态强高亮）**：
   - 保留 `滤镜 / 贴纸 / 花字 / 转场 / 模板 / 角色 / 场景 / 道具 / 全部` 全部 9 枚分类芯片及其既有 `Key('workbench-prefab-lane-*')`。
   - 选中态统一使用 `EditingBayTokens.accent` 底色 + `EditingBayTokens.onAccent` 前景文字，未选中态使用 `surfaceRaised` + `textPrimary` + `hairline` 描边；每枚分类芯片通过 `ConstrainedBox(minWidth: minTouch, minHeight: minTouch)` + `MaterialTapTargetSize.padded` 保障 `>= 48×48dp` 触控热区，并补齐 `Semantics(button: true, selected: isSelected)`。
3. **剪映式原位「已应用素材」状态条（即时数量徽标 + 单击移除、零弹窗）**：
   - `AppliedPrefabStatusBar` 非空时外层使用 `Material(color: Color(EditingBayTokens.surfaceRaised), clipBehavior: Clip.antiAlias)` + `hairline` 描边 + `cardRadius`，前置 `Semantics(liveRegion: true)` 数量徽标 `workbench-applied-prefabs-count-badge`（展示 `已应用 N 项`）。
   - 每枚已应用素材芯片保留 `Key('workbench-applied-${item.id}')` 与 `onDeleted: () => onRemove(item.id)` 原位一键移除（零确认弹窗），芯片底色/文字/边框切至 `EditingBayTokens`，并保障 `>= 48×48dp` 触控高度。
4. **多视口零溢出**：
   - 在 `240dp` 窄侧栏、`390×844` 竖屏手机、`844×390` 横屏手机与 `1280×800` 桌面端均零 `RenderFlex` 溢出；保留 `LayoutBuilder` 紧凑高度退让逻辑（`showTitle = maxHeight >= 36`、`showLanes = maxHeight >= 88`）。

---

## 三、严格变更范围与兼容性承诺（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`
   - **100% 保留**所有公开常量（`shellPrefabLaneLabels`、`workbenchPrefabLanes`、`hubPrefabLanes`）、类与构造签名（`CreationHubTemplateGallery`、`WorkbenchPrefabMediaPane`、`AppliedPrefabStatusBar`）及全部既有 Key（`creation-hub-templates-title`、`creation-hub-templates-gallery`、`workbench-prefab-media-pane`、`workbench-media-library-title`、`workbench-prefab-lane-*`、`workbench-applied-prefabs`、`workbench-applied-${item.id}`）。
   - **新增 Key**：`workbench-prefab-active-lane-badge`、`workbench-applied-prefabs-count-badge`。
   - **仅新增 import**：`package:studio_editor_ui/workbench_editing_bay_theme.dart`。
   - **红线承诺**：100% Web-safe，零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / `package:flutter/material.dart`（并清理文件头注释中的字面量 `dart:io` 防静态守卫误报），零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now` / `Timer.`，不触碰 `studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。
2. `packages/studio_editor_ui/test/prefab_shell_wiring_m28_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-m28-prefab-shell-wiring-dark-touch.md`（本规划文档，补录 4/4 通过与纯 RED → GREEN 实跑记录）

**零文件冲突核验**：与最新主线 `bc6063a7` 及在途 **C20 / X22 / M27 / AG14** 严格零文件重叠。

---

## 四、TDD 测试矩阵（纯 RED → GREEN）

- **T1（深色容器 + 既有 Key 保留 + 活跃分类徽标）**：验证 `CreationHubTemplateGallery` 与 `WorkbenchPrefabMediaPane` 外层均为 `Material(color: surface, clipBehavior: Clip.antiAlias)`，保留全部既有 Key，且 `workbench-prefab-active-lane-badge` 随 9 枚分类标签切换实时更新。
- **T2（剪映式分类标签 `>= 48×48dp` + `Semantics(button: true, selected)` + 选中高亮）**：验证 9 枚 `workbench-prefab-lane-*` 芯片全部满足 `>= 48×48dp` 触控尺寸、具备 `Semantics(button: true, selected)` 且点击后切换选中态与 `accent`/`onAccent` 配色。
- **T3（`AppliedPrefabStatusBar` 深色态 + 数量徽标 + 原位一键移除）**：验证空列表返回 `SizedBox.shrink()`；非空时渲染 `surfaceRaised` 容器、`workbench-applied-prefabs-count-badge`（`已应用 2 项`），芯片触控高度 `>= 48dp`，点击删除图标原位触发 `onRemove(id)` 且零弹窗。
- **T4（四视口零溢出）**：验证 `240dp` 窄侧栏、`390×844`、`844×390`、`1280×800` 及紧凑高度（`32dp` / `60dp`）下均零 `RenderFlex` 溢出与零异常。
- **T5（静态红线守卫）**：扫描 `lib/prefab_shell_wiring.dart` 源码，确认导入 `workbench_editing_bay_theme.dart` 且零 Web-unsafe、零 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`。

---

## 五、规划 4/4 通过与纯 RED → GREEN 实跑记录（2026-12-26）

1. **规划 4/4 审查通过（`2d2e7908`）**：`@字幕导出`、`@音频`、`@跨端`、`@啾啾` 4/4 全部只读审查通过。
2. **纯 RED 实跑证据**（仅新增 `test/prefab_shell_wiring_m28_20261226_test.dart`，`lib/prefab_shell_wiring.dart` 零改动）：
   - `flutter test --no-pub --concurrency=1 test/prefab_shell_wiring_m28_20261226_test.dart` → **`+1 -4`（T1/T2/T3/T5 按预期因 M28 缺失特性失败），`PURE_RED_EXIT_CODE=1`**。
3. **GREEN 静态分析与串行回归（云端 Linux 口径）**：
   - `flutter analyze --no-pub lib/prefab_shell_wiring.dart test/prefab_shell_wiring_m28_20261226_test.dart` → **`No issues found!`**。
   - `flutter test --no-pub --concurrency=1 test/prefab_shell_wiring_m28_20261226_test.dart test/workbench/cast_persistence/cast_scenes_nle_persistence_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`21/21 All tests passed!`**（M28 `5/5` + 既有 `cast_scenes_nle_persistence_test.dart` `13/13` + EditingBayTokens `3/3`）。
   - 红线扫描：`M28_REDLINE: CLEAN`。

---

## 六、文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 (`2d2e7908`) | 2026-12-26 | 初版规划提交，对齐剪映深色素材库交互、`>= 48×48dp` 触控与 3 文件边界，获 4/4 只读审查通过 |
| R2 | 2026-12-26 | 补录 4/4 通过状态、纯 RED (`+1 -4`) → GREEN (`21/21`) 实跑证据与文档修改记录 |
