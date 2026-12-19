# UI Batch 32（P2-1 / #8）纯文档规划：滤镜 / 转场 / 花字缩略图网格预览与悬停预览（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后，基于最新主线开独立编码分支按 TDD 先红后绿实施）。
> **阶段**：Stage 1 规划设计（遵循 `brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`af3285f9`（已合入 P1-4 UI Batch 31 `3d6bab1d`、PEC G32 `af3285f9`）。规划工作区 `/workspace/studio-art-ui-batch32-p2-thumbnail-grid-plan-20261219`，分支 `art/ui-batch32-p2-thumbnail-grid-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文代码行号均以 `af3285f9` 为准。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试与静态分析口径；滤镜缩略图采用确定性原创参考色块（标注「参考色块预览」），**不伪造真实解码视频像素、不宣称 GPU/WebGPU 实时渲染**；花字预览仅用于检查器内样式选型，**外挂字幕零烧录**；直接 RTC 保持不可用；不宣称六端真机或商店发行验收。

---

## 1. 现状与代码证据（`af3285f9` 实读）

对照 `docs/studio/plan/global-art-ui-gap-audit-20261219.md` §6（`:114`）与 §7 P2 `#8`（`:132`）：

| 类别 | 当前主壳位置（`af3285f9`） | 现状缺口 | 后端/控制器既有能力 |
| --- | --- | --- | --- |
| 滤镜 / 调色 | `professional_workbench_panels.dart:232–259`（`'调色'` 页签）、`:432–441`（`_color`） | 仅以三段 LUT 文本 Chip（`['identity', 'warm']`）与参数滑条堆叠，无视觉缩略图网格，无悬停前后对比预览。 | `professional_nle_adapter.dart:1642` `applyInspectorClipColorBasic(clipId, exposureStops, contrast, saturation)`，直写可撤销 `doc.SetClipColorBasic`。 |
| 转场 | `professional_workbench_panels.dart:215–228`（`'动效'` → `'转场控制'` 分组） | 9 种已准入转场分散在 6 个表单卡片中，缺少直观缩略图网格浏览与悬停动态过程演示。 | `professional_nle_adapter.dart:948–1497` 已完整提供 9 种已准入转场可撤销命令（`Dissolve` / `LumaWipe` / `Push` / `Slide` / `Wipe` / `DipToColor` / `IrisWipe` / `ClockWipe` / `Zoom`）。 |
| 花字 / 动态字幕 | `professional_workbench_panels.dart:294–308`（`'动态字幕'` 页签）、`:578–606`（`_caption`） | 仅以 `_choice(c, 'captionStyle', '动态花字', ['karaoke', 'bounce', 'typewriter'], 'karaoke')` 3 颗纯文字 Chip 展示，无视觉卡片与悬停动效预览。 | `c.set('captionStyle', id)` 与 `doc.DynamicCaptionEvaluator` 已就绪；保持外挂字幕零烧录。 |

---

## 2. 方案对比与选型

| 方案 | 做法 | 优点 | 缺点 / 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 新增纯 Flutter/Dart 组件 `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`（通用网格 + 滤镜/转场/花字 3 个内联网格），直接嵌入 `ProfessionalInspector` 对应页签顶部，全部采用 `EditingBayTokens`，支持桌面悬停（`MouseRegion`）与触屏长按预览，点击才执行真实可撤销命令。 | 贴合剪映式「选缩略图预设 → 下方参数微调」高对比深色剪辑台工作流；零弹窗；100% 复用既有可撤销文档命令；保留全部既有 `Key`/`ValueKey`，零破坏回归。 | **采用方案 A**。 |
| 方案 B | 在左栏或弹窗中新建独立预设选择器页签。 | 不改动 `ProfessionalInspector`。 | 割裂「选预设与调参数」工作流；若走弹窗违背「能在当前页面完成就不新开弹窗」规则。**不采用**。 |

---

## 3. 详细交互与视觉设计（方案 A）

### 3.1 通用网格容器 `PresetThumbnailPreviewGrid<T>`
- **视觉令牌**：100% 使用 `EditingBayTokens`（`surface`、`canvas`、`borderSubtle`、`accent`、`textPrimary`、`textSecondary`、`radiusCard`），零硬编码 `Color(0x...)`；深色剪辑台高对比层级（WCAG AA 4.5:1）。
- **自适应网格**：`LayoutBuilder` 按可用宽度决定列数（宽度 `< 240` 为 2 列，`>= 240` 为 3 列），每张卡片 `minWidth >= 72dp`、`minHeight >= 76dp`，严格满足 `>= 48×48dp` 触控目标下限，窄屏 `390×844` 与桌面 `1280×800` 均无溢出。
- **悬停 / 长按 / 点击三态语义**：
  - **悬停（桌面 `MouseRegion`）与长按（触屏 `GestureDetector.onLongPressStart/End`）**：仅触发本地视觉预览状态与网格顶部内联预览条，**绝对不调用任何文档写命令、不污染撤销栈**。
  - **无障碍动效策略**：动态预览严格读取 `MotionLanguagePolicy.of(context)`；当 `reduceMotion == true` 时悬停仍显示内联状态条与静态中间帧，不启动连续动画计时器；组件 `dispose()` 严格释放 `AnimationController`。
  - **点击（`InkWell.onTap`）**：调用真实可撤销写入接口；选中态以 `EditingBayTokens.accent` 2px 描边 + 徽标标出；失败时 Fail-Closed 在网格底部内联展示中文拒绝原因（零弹窗）。

### 3.2 滤镜预设网格 `FilterPresetThumbnailGrid`（挂载于 `'调色'` 页签顶部）
- **6 组完全原创 `colorBasic` 预设**（均在既有 `SetClipColorBasic` 合法域内，不抄袭任何外部品牌/素材）：
  1. `original`（原片重置：`exposureStops: 0.0, contrast: 1.0, saturation: 1.0`）
  2. `warm_film`（暖阳胶片：`exposureStops: 0.25, contrast: 1.15, saturation: 1.18`）
  3. `cool_cinema`（冷冽青橙：`exposureStops: -0.15, contrast: 1.22, saturation: 0.90`）
  4. `mono_high`（高对比黑白：`exposureStops: 0.05, contrast: 1.35, saturation: 0.0`）
  5. `soft_daylight`（柔和日系：`exposureStops: 0.35, contrast: 0.88, saturation: 0.82`）
  6. `vintage_lowkey`（复古暗调：`exposureStops: -0.35, contrast: 1.10, saturation: 0.72`）
- **缩略图绘制（`_FilterThumbnailPainter`）**：原创纯 Dart `CustomPainter`，在确定性多色带参考图上按与后端一致的 BT.709 `colorBasic` 公式（`e = 2^exposureStops`、`(v*e - 0.18)*contrast + 0.18`、`luma + saturation*(v - luma)`）实时着色；顶部明确标注「参考色块预览（非解码像素）」。
- **悬停分屏对比**：悬停或长按某卡片时，该卡片切换为「左 50% 原片 / 右 50% 预设」分屏对比并绘制中心分割线，顶部内联条显示 `预览：<名称>（EV / 对比 / 饱和）`。
- **点击写入**：选中片段存在时调用 `c.applyInspectorClipColorBasic(clipId, exposureStops: ..., contrast: ..., saturation: ...)`；未选中片段时 Fail-Closed 显示内联提示「未选中片段，工程未改动」。

### 3.3 转场预设网格 `TransitionPresetThumbnailGrid`（挂载于 `'动效'` → `'转场控制'` 分组顶部）
- **覆盖全部 9 种已准入转场**（严禁新增 `maskWipe` / `assetLuma` / `assetAlpha` 等未准入类型）：
  `dissolve`（交叉叠化）、`lumaWipe`（亮度擦除）、`push`（推拉）、`slide`（滑动）、`wipe`（线性擦除）、`dipToColor`（闪黑）、`irisWipe`（光圈擦除）、`clockWipe`（时钟擦除）、`zoom`（缩放）。
- **缩略图绘制（`_TransitionThumbnailPainter`）**：原创纯 Dart `CustomPainter` 使用 `EditingBayTokens` 派生双镜头色块 A/B 绘制对应几何或混合过渡；默认静态展示 `progress = 0.50`。
- **悬停动态过程预览**：悬停或长按某卡片时，仅该卡片在 `reduceMotion == false` 下以有界周期动画循环演示 `0.0 → 1.0` 过渡过程并显示内联状态条 `预览：<转场名>（进度 XX%）`；移出后归位 `0.50` 并停止动画。
- **点击写入**：调用对应既有可撤销命令（默认 `beforeFrames: 6, afterFrames: 6`，参数沿用各既有控件默认值）；当所选片段无右侧相邻片段时由控制器 Fail-Closed 返回 `TRANSITION_NOT_ADJACENT`，网格内联显示原因且不改动工程。

### 3.4 花字预设网格 `CaptionStyleThumbnailGrid`（挂载于 `'动态字幕'` 页签 `_choice` 上方）
- **覆盖既有 3 种花字模式**：`karaoke`（卡拉 OK 逐字高亮）、`bounce`（弹跳强调）、`typewriter`（打字机逐字显现），保留下方既有 `_choice` 与全部字幕 `ValueKey`、`pro-caption-state` 确保双向同步与零破坏回归。
- **缩略图与悬停词级动效**：每张卡片内联渲染高对比深色小舞台与 3 词样本（优先取当前片段 `primaryText` 前 3 词，空时用 `'示例 字幕 预览'`）；悬停或长按时在 `reduceMotion == false` 下循环推进高亮词索引并展示对应样式（卡拉 OK 高亮色、弹跳 1.18x 缩放、打字机逐词显现）；离开立即停止。明确标注「仅样式预览，外挂字幕不烧录」。
- **点击写入**：调用 `c.set('captionStyle', preset.id)`，与原 `_choice` 保持完全同步。

---

## 4. 编码阶段文件清单与冲突核对

1. **新增** `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`
2. **微改** `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（仅在 `'调色'`、`'动效'` 的 `'transitions'` 分组、`'动态字幕'` 三处内联插入网格组件；保留全部既有 `Key`/`ValueKey` 与控件）
3. **新增** `packages/studio_editor_ui/test/preset_thumbnail_preview_grid_20261219_test.dart`（T1–T4）
4. **更新** 本文档追加 R2 编码与实证记录

**零触碰与并发零冲突核对**：
- 不触碰 `packages/studio_peer_ui/`（与跨端 XD10 Batch 29 零交集）、`packages/studio_document/` / `packages/studio_sdk/`（与啾啾 PEC G33/G34 零交集）、音频域、字幕导出域（`CaptionStore` / 侧车导出 / 零烧录）；
- 不触碰 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、28 个既有 `*_strip.dart`、`desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`docs/implementation/`、冻结测试。

---

## 5. TDD 先红后绿测试矩阵（T1–T5）

| 编号 | 覆盖目标 | 关键断言 |
| --- | --- | --- |
| **T1** | 滤镜缩略图网格 + 悬停分屏 + 可撤销写入 | `'调色'` 页签渲染 6 张卡片且每张 `>= 48×48dp`；`MouseRegion` 悬停显示内联分屏预览条且不修改文档；点击 `'暖阳胶片'` 写入真实 `colorBasic` 且 `undo` 恢复；未选片段时 Fail-Closed 不改动工程。 |
| **T2** | 转场缩略图网格 + 悬停动态推进 + 写入/Fail-Closed | `'动效'` → `'转场控制'` 渲染全部 9 种已准入转场卡片（不含未准入类型）；悬停推进进度、`reduceMotion=true` 保持静态 `0.50` 且不改文档；相邻双片段点击 `'交叉叠化'` 写入真实 `Dissolve` 且可撤销；末尾孤立片段点击 Fail-Closed 返回 `TRANSITION_NOT_ADJACENT`。 |
| **T3** | 花字缩略图网格 + 悬停词级高亮 + 双向同步 | `'动态字幕'` 页签渲染 3 张花字卡片；悬停触发样本词高亮推进且不改 `captionStyle`；点击 `'bounce'` 同步更新 `c.text('captionStyle', ...)` 与既有 `_choice`，既有字幕 `ValueKey` 与 `pro-caption-state` 完整保留。 |
| **T4** | 主壳可达性 + 窄屏/桌面零溢出 + 既有回归 | 在 `390×844` 与 `1280×800` 下切换 `'调色'`/`'动效'`/`'动态字幕'` 均可直达三组网格且零溢出；既有 `professional_panels_test.dart`、`inspector_grouping_caption_i18n_20261219_test.dart`、`compact_responsive_drawer_20261219_test.dart`、`strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。 |
| **T5** | 静态门禁 + `dart analyze` | 新增/改动行静态扫描 `Color(0x`、`dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`package:flutter/material.dart`、弹窗 API、`showModalBottomSheet` 全部 **0 命中**；`dart analyze` 新增与改动 `.dart` 文件 **`No issues found!`**。 |

---

## 6. 自审清单

- [x] 已对照 `af3285f9` 实码核实 `professional_workbench_panels.dart` 三页签行号与 `professional_nle_adapter.dart` 既有可撤销命令签名。
- [x] 所有滤镜/转场/花字缩略图均为 100% 原创纯 Dart 绘制，严禁任何外部品牌元素或未准入转场。
- [x] 全部使用 `EditingBayTokens`，零硬编码 `Color(0x...)`、零弹窗、卡片触控区 `>= 48×48dp`、支持 `reduceMotion`。
- [x] 悬停与长按预览严格只读，绝不污染文档与撤销栈；失败场景全部 Fail-Closed 内联提示。
- [x] 已核对与跨端 XD10 Batch 29、啾啾 PEC G33/G34、音频域、字幕导出域零文件冲突。
- [x] 诚实口径清晰：标注参考色块预览（不伪造真实像素）、外挂字幕零烧录、仅限云端 Linux 本机 Widget 测试口径。

---

## 7. 修改记录

- **R1（2026-12-19 Asia/Shanghai）**：初稿。基于主线 `af3285f9` 完成 P2-1（#8 滤镜 / 转场 / 花字缩略图网格预览与悬停预览）纯文档规划与自审，提交四方审阅。

## R2 编码与实证记录（2026-12-19，云端 Linux 本机 Widget 测试口径）

- **先红后绿 TDD 实证**：
  - **RED**：新增 `packages/studio_editor_ui/test/preset_thumbnail_preview_grid_20261219_test.dart`（T1–T4）在实现文件尚不存在时编译报错（`Error when reading 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart'`）。
  - **GREEN**：新增 `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`（`PresetThumbnailPreviewGrid`、`FilterPresetThumbnailGrid` 6 项、`TransitionPresetThumbnailGrid` 9 项已准入转场、`CaptionStyleThumbnailGrid` 3 项），并在 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 仅 4 处内联挂载（`调色`、`动效` 的 `转场控制` 分组、`动态字幕`）。
- **门禁与测试结果（仅限云端 Linux 本机 Widget 测试口径，不宣称六端真机验收）**：
  - T5 静态门禁（新增 2 文件 + `professional_workbench_panels.dart` 新增行）：**`STATIC_GATE_0_HITS`**（零 `Color(0x...)`、零 `dart:io`/`dart:ffi`、零 `package:studio_sdk/studio_sdk.dart`、零 `package:flutter/material.dart`、零弹窗/抽屉）；
  - `dart analyze`（新增 2 个 `.dart` 文件）：**`No issues found!`**；
  - `flutter test --no-pub`（本批 T1–T4 + 6 组既有回归测试：`professional_panels_test.dart`、`inspector_grouping_caption_i18n_20261219_test.dart`、`compact_responsive_drawer_20261219_test.dart`、`strip_editing_bay_tokens_conformance_20261219_test.dart`、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`、`main_shell_p0c_editing_entrypoints_20261219_test.dart`）：**31/31 全绿（`+31: All tests passed!`）**。
- **边界核验**：零触碰 `studio_editor_ui.dart` barrel、28 个既有 strip、音频域、字幕导出域（`CaptionStore` / 侧车零烧录）、跨端域、PEC G33/G34、schema v9 及冻结测试；未推送（`push=DISABLED`）。
