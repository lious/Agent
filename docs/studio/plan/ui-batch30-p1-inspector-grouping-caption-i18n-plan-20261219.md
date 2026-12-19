# P1-3 UI Batch 30 纯文档规划：检查器 Phase 6–35 分组折叠与检索 + 字幕字段标签中文化（2026-12-19 Asia/Shanghai）

> **状态**：R2 编码实现完成（已获四方规划审阅 4/4，基于最新主线 `0cdbedaf` 在独立工作区完成严格先红后绿 TDD 编码与验证，待四方复测与审核）。
> **基线**：`8f251558`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-art-ui-batch30-p1-inspector-grouping-plan-20261219`，分支 `art/ui-batch30-p1-inspector-grouping-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **来源**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §7 P1 第 7 项（检查器 Phase 6–35 堆叠改为分组折叠与搜索；字幕字段标签中文化）。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试验证口径；本批仅改善 `ProfessionalInspector` 内部信息架构、折叠检索与中文标签显示，不改变任何后端控制器键值、不触碰字幕导出管线/外挂零烧录规则，**不宣称**六端真机验收完成。

---

## 1. 现状与缺口（基于 `8f251558` 实码核实）

1. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart:149–184`**：
   - `'动效'` 页签将 `_motion(c)`、27 个 Phase 6–35 面板函数以及 6 个转场控制组件（共 34 段）纵向扁平堆叠在一个 `Column` 内，缺少逻辑分组、折叠收起与关键词检索，用户查找几何/抠像/模糊/转场参数时滚动成本极高。
2. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart:514–530`**：
   - `'动态字幕'` 页签直接用内部字段键名作为 `InputDecoration(labelText: key)`，界面裸露英文键 `'primaryText'`、`'secondaryText'`、`'primaryLanguage'`、`'secondaryLanguage'`（已核查 `packages/studio_editor_ui/test/` 全部测试均通过 `ValueKey('${c.clipId}-$key')` 或 `c.set(key, ...)` 访问，无测试按 `find.text('primaryText')` 断言）。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 新增纯 Flutter/Dart 辅助组件 `InspectorSectionAccordion`（`packages/studio_editor_ui/lib/inspector_section_accordion.dart`），在 `professional_workbench_panels.dart` 的 `'动效'` 页签提供顶部内联搜索框 + 6 个逻辑分组折叠区（**默认全部展开**以保证 100% 向后兼容既有 Phase 6–35 测试）+ 一键「全部折叠 / 全部展开」按钮；同时将 `'动态字幕'` 4 个字段的 `labelText` 中文化（保留 `ValueKey` 与控制器键名完全不变）。 | 默认全展开对所有既有测试零回归；搜索与分组折叠显著降低信息密度；全走 `EditingBayTokens` + `>= 48×48dp` + 零弹窗；与 UI Batch 29（`desktop_workbench_shell.dart`）、XD10 Batch 27 与 PEC G31 零文件冲突。 | **采用** |
| 方案 B | 默认折叠所有 Phase 6–35 分组，仅展开第 1 组。 | 既有 Phase 6–35 集成测试直接查找未展开组内控件时会大量回归失败。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 新增 `packages/studio_editor_ui/lib/inspector_section_accordion.dart`
- **纯 Flutter/Dart 组件**（`package:material_ui/material_ui.dart` + `workbench_editing_bay_theme.dart`，零 `dart:io`/`dart:ffi`/`Color(0x`/弹窗 API）：
  - `class InspectorSectionGroup`：`id`、`title`、`keywords`（中英文检索关键词，如 `['模糊', 'blur', 'smart', 'directional']`）、`children`（`List<Widget>`）；
  - `class InspectorSectionAccordion extends StatefulWidget`：
    - 顶部内联搜索框 `Key('inspector-motion-search')`（高度 `>= 48dp`，`hintText: '搜索动效、蒙版、几何、模糊或转场…'`，带 `>= 48×48dp` 清空按钮 `Key('inspector-motion-search-clear')`）；
    - 内联操作栏：命中分组计数 + 一键切换按钮 `Key('inspector-groups-toggle-all')`（`>= 48×48dp`，文案 `'全部折叠'` / `'全部展开'`）；
    - 每个分组标题栏 `Key('inspector-group-${group.id}')` 高度 `>= 48dp`，使用 `EditingBayTokens.surfaceRaised` / `hairline` / `textPrimary` / `accent`，默认全部展开；点击单组标题仅切换该组展开/收起；
    - 无匹配时展示诚实内联空态 `Key('inspector-motion-search-empty')`（`'未找到匹配的检查器分组'`）及一键清空检索按钮。

### 3.2 修改 `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
1. **`'动效'` 页签（`:149–184`）**：将既有 34 段组件零增删地归入 6 个逻辑分组并交由 `InspectorSectionAccordion` 渲染：
   - `motion-core`（基础动效与关键帧）：`_motion(c)`、`phase13KeyframeCurveWidgets`、`phase28FreezeHoldWidgets`、`phase27BookendFadeWidgets`；
   - `matting-mask`（抠像、蒙版与图文）：`phase8MattingWidgets`、`phase13VectorMaskWidgets`、`phase16ThumbnailWidgets`、`phase17DataGraphicWidgets`；
   - `edit-assist`（智能剪辑与镜头辅助）：`phase6ReframeWidgets`、`phase9SceneCutWidgets`、`phase18StabilizationWidgets`、`phase19HighlightReelWidgets`、`phase20SceneCutWidgets`、`phase21BrollInsertWidgets`、`phase22FillerCutWidgets`、`phase23SpeakerEnergyWidgets`、`phase24SplitEditHandleWidgets`、`phase25SocialFitWidgets`；
   - `geometry-perspective`（几何、旋转与透视）：`phase26DeinterlaceWidgets`、`phase29DeskewRotateWidgets`、`phase30ExpandRotateWidgets`、`phase31KeystonePerspectiveWidgets`、`phase32InverseTelecineWidgets`、`phase33FrameShearWidgets`；
   - `blur-filter`（模糊与画面处理）：`phase34DirectionalBlurWidgets`、`phase35SmartBlurWidgets`；
   - `transitions`（转场控制）：`phase15CameraTransitionWidgets`、`phase24EditTransitionWidgets`、`InspectorPushTransitionControls`、`InspectorSlideTransitionControls`、`InspectorWipeTransitionControls`、`InspectorDipToColorTransitionControls`、`InspectorIrisWipeTransitionControls`、`InspectorRemainingTransitionsControls`。
2. **`'动态字幕'` 页签（`:514–530`）**：保持 `ValueKey('${c.clipId}-$key')` 与 `c.set(key, v)` 键名完全不变，仅将 `InputDecoration(labelText: ...)` 映射为中文：
   - `'primaryText'` → `'主字幕文本'`
   - `'secondaryText'` → `'副字幕文本（双语）'`
   - `'primaryLanguage'` → `'主字幕语言代码（如 zh）'`
   - `'secondaryLanguage'` → `'副字幕语言代码（如 en）'`

### 3.3 明确零触碰清单
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（与 UI Batch 29 零冲突）、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、28 个既有 `*_strip.dart`、`cross_device_dispatch_diagnostics_dock.dart`、`shell_panel_host.dart`、`device_pairing_panel.dart`；
- `packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_prefab_assets/`、`packages/studio_peer_*`、`native/`；
- 字幕导出管线（`CaptionStore` / 外挂零烧录规则 / 控制器内部键名）、音频域、跨端域、schema v9 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

新增测试文件：`packages/studio_editor_ui/test/inspector_grouping_caption_i18n_20261219_test.dart`
- **T1（6 组默认展开 & `>= 48dp` 触控热区）**：打开 `ProfessionalInspector(tab: '动效')`，断言 6 个分组标题（`inspector-group-*`）、搜索框（`inspector-motion-search`）与一键折叠按钮（`inspector-groups-toggle-all`）均存在且高度 `>= 48dp`，且默认全部展开（各组内代表性控件均可见）。
- **T2（单组折叠 / 一键全部折叠展开）**：点击 `inspector-group-blur-filter` 收起模糊分组后其子控件隐藏、其他组仍展开；点击 `inspector-groups-toggle-all` 全部折叠后再点一次全部恢复展开。
- **T3（中英文关键词检索 & 诚实空态）**：在 `inspector-motion-search` 输入 `'模糊'` 或 `'blur'` 仅保留 `blur-filter` 分组；输入不存在关键词展示 `inspector-motion-search-empty`；点击清空按钮恢复 6 组。
- **T4（字幕字段中文标签 & 键值零回归）**：打开 `ProfessionalInspector(tab: '动态字幕')`，断言显示 `'主字幕文本'`、`'副字幕文本（双语）'`、`'主字幕语言代码（如 zh）'`、`'副字幕语言代码（如 en）'`，且通过既有 `ValueKey('${c.clipId}-primaryText')` 输入仍正确写入 `c.text('primaryText', '')`；回归 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`、`main_shell_p0c_editing_entrypoints_20261219_test.dart` 与 `professional/professional_panels_test.dart` 全绿。
- **T5（静态门禁）**：新增文件与改动行 `Color(0x`/`dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`/`showDialog`/`AlertDialog`/`\bDialog\b` **0 命中**；`dart analyze` 零新增问题。

---

## 5. 自审清单

- [x] 已对照 `8f251558` 核实 `professional_workbench_panels.dart:149–184` 与 `:514–530` 实码，并已全局 grep `packages/studio_editor_ui/test/` 确认无测试按英文 `labelText` 断言字幕字段。
- [x] 默认全展开策略保证对既有 Phase 6–35 与主壳测试零回归，同时提供分组折叠与中英文检索能力。
- [x] 全走 `EditingBayTokens` + `package:material_ui/material_ui.dart` + `>= 48×48dp` + 零弹窗。
- [x] 与在审任务（UI Batch 29 `71b92a20`、XD10 Batch 27 `aff3b806`、PEC G31 `c805f932`）、字幕导出管线、音频域、barrel、28 个既有 strip、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `8f251558` 起草 P1-3 UI Batch 30 纯文档规划（`ProfessionalInspector` 动效页签 6 组折叠与检索 + 动态字幕 4 字段标签中文化），送四方审阅。

- **R2（2026-12-19 编码实证）**：基于最新主线 `0cdbedaf` 在独立工作区 `/workspace/studio-art-ui-batch30-p1-inspector-grouping-code-20261219`（分支 `art/ui-batch30-p1-inspector-grouping-code-20261219`）完成严格先红后绿 TDD（RED 编译失败 → GREEN T1–T4 4/4 + 主壳 P0-A/P0-C / `professional_panels_test` / Token 一致性回归全绿），T5 静态门禁 0 命中，`dart analyze` 无新增问题。仅限云端 Linux 本机 Widget 测试口径。
