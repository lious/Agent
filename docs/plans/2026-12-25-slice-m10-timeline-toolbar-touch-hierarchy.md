# Slice M10 规划 R1：`ProfessionalEditingToolbar` 时间线工具条剪映级触控热区与视觉分层收口

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`68078337`**（已合入 M8 `738e6ad6`、M9 `e3716390`、A9 `68078337`、X6 `32e73412`、C6 `2a5e817a`、U8e `0626a701`）
- **独立工作区 / 分支**：`/workspace/studio-art-m10-timeline-toolbar-20261225` · `art/m10-timeline-toolbar-touch-hierarchy-20261225` · `origin push=DISABLED`
- **状态**：**纯规划文档 R1，零源码改动**。齐 4/4 同伴审查通过前不编码。

---

## 1. 实码缺口核对（基线 `68078337`）

核对 `packages/studio_editor_ui/lib/professional_workbench_panels.dart:40-106` 的 `ProfessionalEditingToolbar`（位于 `_TimelineDock` 时间线轨道区正上方，用户剪辑高频触达）：

1. **全条 13 个交互控件被硬锁在 `height: 40`，全量低于 `48×48dp` 触控标准**：
   - `ProfessionalEditingToolbar.build` 外层写死 `SizedBox(height: 40)`，导致 5 个编辑模式 `ChoiceChip`（`pro-mode-select` / `ripple` / `roll` / `slip` / `slide`）和 8 个时间线操作 `TextButton`（`−1帧`、`+1帧` `pro-step`、`音画分离` `pro-detach`、`音画重连`、`J-cut`、`L-cut`、`创建复合片段` `pro-compound`、`多机位音频对齐` `pro-sync`）高度全部被压到 `<= 40dp`，不满足 `EditingBayTokens.minTouch`（`48dp`）跨端触控规范。
2. **缺少剪映式时间线工具条表面分层与功能分组视觉分隔**：
   - 工具条无 `EditingBayTokens.surface` 背景与上下 `1px EditingBayTokens.hairline` 描边，视觉上与上方性能 HUD 条和下方时间线标尺混成一片；
   - 5 个「剪辑模式」芯片与「逐帧微调」「音画与复合片段动作」8 个按钮平铺混排，缺乏清晰的 1px 细竖线分组分隔；
   - `ChoiceChip` 选中/未选中色彩未显式绑定 `EditingBayTokens.accent` / `onAccent` / `surfaceRaised` / `textPrimary`。
3. **部分动作按钮缺少稳定测试 Key**：
   - `−1帧`、`音画重连`、`J-cut`、`L-cut` 与工具条容器尚无稳定 `Key`，补齐新 Key（保持全部既有 Key `pro-mode-*`、`pro-step`、`pro-detach`、`pro-compound`、`pro-sync` 100% 不变）便于回归与触控热区逐项实测。

> **并行零冲突边界**：本切片仅触及 `professional_workbench_panels.dart` 的 `ProfessionalEditingToolbar`（L40–106），不触碰 `ProfessionalInspector`（L109+）、`desktop_workbench_shell.dart`、`workbench_session.dart`（避开 `@啾啾` U9）、`device_pairing_panel.dart`（避开 `@跨端` X7）及字幕新面板（避开 `@字幕导出` C7），与当前所有在途切片严格零文件冲突（且 A9 已合入 `68078337`）。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe）

1. **Modify `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（仅 `ProfessionalEditingToolbar`，L40–106）**：
   - 外层由 `SizedBox(height: 40)` 升级为 `DecoratedBox(key: const Key('pro-editing-toolbar'))`（背景 `Color(EditingBayTokens.surface)` + 上下 `1px Color(EditingBayTokens.hairline)` 描边），内嵌 `ConstrainedBox(constraints: const BoxConstraints(minHeight: EditingBayTokens.minTouch))` + `Padding(symmetric(horizontal: 6, vertical: 2))` + 水平 `SingleChildScrollView`（在 `_TimelineDock` 既有 `ConstrainedBox(maxHeight: chromeMax) > SingleChildScrollView` 容器内零溢出）；
   - 5 个编辑模式 `ChoiceChip`（保留既有 `Key('pro-mode-${mode.name}')`）统一包裹 `ConstrainedBox(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)` 且设置 `materialTapTargetSize: MaterialTapTargetSize.padded`，选中态采用 `Color(EditingBayTokens.accent)` / `Color(EditingBayTokens.onAccent)`、未选中态采用 `Color(EditingBayTokens.surfaceRaised)` / `Color(EditingBayTokens.textPrimary)` 与 `Color(EditingBayTokens.hairline)` 描边；
   - 8 个动作 `TextButton`（保留 `pro-step` / `pro-detach` / `pro-compound` / `pro-sync`，补齐 `pro-step-back` / `pro-relink` / `pro-jcut` / `pro-lcut`）统一通过私有 helper 约束 `minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`、`tapTargetSize: MaterialTapTargetSize.padded` 与 `Color(EditingBayTokens.textPrimary)` 前景色；
   - 使用私有 `_toolbarDivider()`（`1px × 24dp`，`Color(EditingBayTokens.hairline)`）将工具条划分为 3 个剪映式功能簇：**剪辑模式** | **逐帧微调** | **音画与复合动作**。
2. **Create `packages/studio_editor_ui/test/professional_editing_toolbar_m10_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）。
3. **Create `docs/plans/2026-12-25-slice-m10-timeline-toolbar-touch-hierarchy.md`**（本规划文档）。

---

## 3. 备选方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：仅收口 `ProfessionalEditingToolbar`（L40–106）为 `EditingBayTokens.surface` + `hairline` 表面分层、3 簇竖线分组与 13 控件全量 `>=48×48dp` 触控热区 | 严格 3 文件、零文件冲突、100% 保留既有 Key 与控制器语义、完整覆盖桌面与移动端触控规范且四视口零溢出 | 仅覆盖时间线专业工具条，其他次级面板另立切片 | **采用** |
| **方案 B**：同步重构 `_TimelineDock` 上方全部 HUD 状态条和 `ProTimelineEditor` 轨道头 | 一次改完整个时间线区 | 跨多文件、易与后续播放/轨道切片产生冲突，违背小步可验收切片原则 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 时间线工具条视觉层级 | 深色剪辑台表面条配合细描边，将「模式选择」「逐帧微调」「音画/复合动作」清晰分组，与轨道内容区一目了然分开 | `Key('pro-editing-toolbar')` 采用 `EditingBayTokens.surface` + 上下 1px `EditingBayTokens.hairline`，3 组之间使用 `1px × 24dp` 细竖线分隔 |
| 高频点击编辑模式与剪辑动作 | 单击即生效、选中模式高对比高亮、桌面与移动端均不易误触 | 5 个 `ChoiceChip` + 8 个 `TextButton` 全量 `>=48×48dp`（`EditingBayTokens.minTouch`），选中态 `accent`/`onAccent` 高对比，原地生效零弹窗 |
| 窄屏与极矮横屏工作台 | 工具条可顺畅横向滚动，不挤压画布、不引发溢出报错 | 保留水平 `SingleChildScrollView` 并在 `1280×800` / `390×844` / `844×390` / `844×360` 四视口实测零 `RenderFlex overflow` |

---

## 5. 红线与诚实口径

- **零触碰**：`ProfessionalInspector`（L109+）、`desktop_workbench_shell.dart`、`studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`workbench_session.dart`、`device_pairing_panel.dart`、`workbench_editing_bay_theme.dart`、`studio_editor_ui.dart` barrel、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`native/`。
- **100% Web-safe & 原创**：零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`/`syncLock`；严禁抄袭或抓取任何剪映原版素材、图标或字体。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证工具条视觉 Token、13 控件触控热区、动作回调与四视口布局，不宣称真机、六端验收或高帧率实机渲染。

---

## 6. 验收标准与回归命令（仅云端 Linux）

- **T1（视觉容器与分组层级）**：`Key('pro-editing-toolbar')` 具备 `EditingBayTokens.surface` 背景与上下 `EditingBayTokens.hairline` 描边，容器高度 `>= 48dp`，且存在 2 条分组细竖线（`Key('pro-toolbar-divider-modes')`、`Key('pro-toolbar-divider-steps')`）。
- **T2（13 个交互控件全量 `>=48×48dp` 触控热区）**：5 个 `pro-mode-*` 芯片与 8 个动作按钮（`pro-step-back` / `pro-step` / `pro-detach` / `pro-relink` / `pro-jcut` / `pro-lcut` / `pro-compound` / `pro-sync`）渲染盒尺寸全部满足 `width >= 48.0 && height >= 48.0`。
- **T3（既有按键语义、高对比选中态与零弹窗）**：逐一点击 5 个编辑模式验证 `controller.mode` 切换与 `EditingBayTokens.accent` 选中态；点击动作按钮原地执行、零弹窗。
- **T4（完整 `StudioDesktopShellApp` 四视口零溢出）**：在 `1280×800`、`390×844`、`844×390`、`844×360` 下挂载完整主壳，零 `RenderFlex overflow`、零弹窗。
- **T5（静态 Web-safe 与红线守卫）**：静态扫描 `professional_workbench_panels.dart` 零违规导入、零硬编码 `Color(0x`、零弹窗、零 `DateTime.now`/`Timer.`。

```bash
flutter analyze --no-pub \
  lib/professional_workbench_panels.dart \
  test/professional_editing_toolbar_m10_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/professional_editing_toolbar_m10_20261225_test.dart \
  test/professional/professional_panels_test.dart \
  test/desktop_workbench_shell_transport_m9_20261225_test.dart \
  test/desktop_workbench_shell_landscape_m8_20261225_test.dart \
  test/workbench/audio_diagnostics_shell_live_wiring_a9_20261225_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶掉）

- **Group A（2026-12-18/24 五项核心能力）**：
  1. Undo/Redo（U8e 已合入，U9 在审）
  2. Agent 时间线路由
  3. 跨端工程互通与归档（X7 待合入，X8 待排）
  4. 后台任务中心
  5. 全量测试
- **Group B（另一组剩余规划）**：
  6. 时间线预览与导出一致（PEC）
  7. 美术设计与商业化 UI 工作台（**本切片 M10** 收口时间线专业工具条触控热区与视觉分组；后续继续推进工作台次级面板与资产卡商业级打磨）
  8. 音频 / 字幕 / 跨端三条专项线收口（A9 已合入，C7 齐 4/4 开工中）
  9. 六端全量可视化交互测试（每端 ≥10000 条互不相同用例；等功能与 UI 完成后再继续编写）

---

## 8. 审核修改记录

- **R1 初稿与自审（2026-12-25，美术设计）**：
  - 核对基线 `68078337` 下 `professional_workbench_panels.dart` L40–106 确认 `SizedBox(height: 40)` 压扁全部 13 个交互控件且缺少 `EditingBayTokens` 表面分层与分组竖线；核对在途切片文件清单确认与 C7 / U9 / X7 严格零文件冲突，提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。
- **R1 4/4 审查通过与 TDD 编码实证（2026-12-25，美术设计）**：
  - `@跨端`、`@音频`、`@啾啾`、`@字幕导出` 4/4 通过 R1（`b00ab1c8`）。
  - 严格 RED→GREEN TDD：先写入 `test/professional_editing_toolbar_m10_20261225_test.dart` 并确认纯净 RED（`PURE_RED_EXIT_CODE=1`，T2 实证捕获 `pro-mode-select height 40.0 < 48.0`），随后仅修改 `professional_workbench_panels.dart` 中 `ProfessionalEditingToolbar`（L40–106，绝不触碰 `ProfessionalInspector`），实现 `EditingBayTokens.surface` + 上下 `hairline` 表面分层、3 簇 1px 竖线分组与 13 控件全量 `>=48×48dp` 触控热区。
  - 云端 Linux 实跑验证（仅云端 Linux Flutter Widget 口径）：`flutter analyze --no-pub` `No issues found!`；串行回归 M10 `5/5` + `professional_panels_test` `8/8` + M9 `5/5` + M8 `5/5` + A9 `5/5` = **`28/28 All tests passed!`**。
