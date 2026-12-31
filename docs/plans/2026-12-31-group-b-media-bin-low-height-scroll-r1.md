# 组 B 第 2 项：素材箱低高度零高度列表修复（R1）

- 日期：2026-12-31，Asia/Shanghai（UTC+8）
- 负责：啾啾
- 基线：`origin/feat/studio-foundation-20261125` @ `c7ae3edeb39e188c6f006a1bb40c345eed0a9036`
- 分支：`jiujiu/media-bin-scroll-20261231`
- 状态：R3 实施记录，待代码审查。规划 R1 `0e1205ed` 已获字幕导出、音频、跨端、美术设计 4/4 审核通过。13 个可编译回归文件 116/116 通过；P3 为未改动的主线既有编译失败。
- 归属：组 B 第 2 项美术设计与商业化 UI 工作台，涉及组 A 第 1 项 Undo/Redo 的素材生命周期链路及组 A 第 4 项后台任务中心。

## 双总清单（两组完整保留）

### 组 A（2026-12-18）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（暂停，等其他功能工作完成后再继续；iOS、Android、Windows、Linux、macOS、Web 每端 ≥10000 条互不相同的真实可视化交互用例）

本切片只做定向测试和回归，不启动上述暂停的全量测试。

## 1. 复现与原因

M42 记录把 `packages/studio_editor_ui/test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart` 的失败标为基线既有的滚动命中问题。此前草稿在 `7ad87956` 上运行该文件，5 项中 4 项失败，只有 T5 静态检查通过。T1 到 T4 都停在 `_scrollToLifecycleToggle`，因此 T2 的添加素材、附加及删除代理、Undo/Redo 链路没有被验证到。`7ad87956` 到 `c7ae3ede` 只新增了一份 PEC 规划文档，素材箱代码未变。

原因是产品布局，不只是测试拖动位置。`packages/studio_editor_ui/lib/media_bin_panel.dart:968-1488` 使用固定的 `Column`：上方 969-1136 行为工具栏、类型与状态筛选、搜索和标签输入框、消息及处理中提示；中间 1137-1485 行 `Expanded > ListView` 承载内联路径输入、离线重连、归档、素材生命周期和素材列表；底部 1486 行为 `_mediaCacheSection()`。上下固定区域占满面板后，中间列表高度变为 0。

| 测试窗口 | 素材箱高度 | 中间列表高度 | 面板溢出 |
| --- | --- | --- | --- |
| 1280×800 | 238 | 0 | 0.04 px |
| 390×844 | 269.6 | 0 | 20 px |
| 1120×760 | 209.2 | 0 | 29 px |
| 1920×1080 | 439.6 | 201.6 | 无 |

以上为先前在云端 Linux Flutter Widget 测试中取得的结果，不代表真机验收。未做二分定位引入问题的提交。

## 2. 决定：所有高度统一使用一个 CustomScrollView

在任何面板高度下都渲染同一个纵向 `CustomScrollView`，不设高度阈值，不在两种布局之间切换。主壳 `desktop_workbench_shell.dart:1094-1112` 无论是否使用外层紧凑滚动容器，都给素材箱有界高度，因此 `CustomScrollView` 可直接替换现有根 `Column`。

结构：

1. 保留外层 `Material(clipBehavior: Clip.antiAlias)` 与 `ListenableBuilder`。把根 `Column` 替换为纵向 `CustomScrollView`，根节点继续携带原有 `MediaBinPanel.panelKey`（`media-bin-panel`）。测试直接用 `MediaBinPanel` 内的 `find.byType(CustomScrollView)` 定位，不新增 Key。
2. 第一个 `SliverToBoxAdapter`：`Column(mainAxisSize: MainAxisSize.min)`，按原顺序放入现有顶部工具栏、适配器缺失提示、搜索框、标签框、消息和处理中提示。沿用默认的水平居中对齐。
3. 第二个 `SliverToBoxAdapter`：去掉 `Expanded` 和 `ListView`，把原 `ListView.children` 原样放入 `Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch)`，保持原列表横向拉伸效果。统一滚动后的中间区域不额外添加原 `ListView` 自动采用的 `MediaQuery` 纵向安全区内边距，使顶部、素材和缓存连续排列。
4. 第三个 `SliverToBoxAdapter`：`Column(mainAxisSize: MainAxisSize.min)` 包裹 `_mediaCacheSection()`，保持原来的对齐。

不把 `ListView` 嵌进另一个滚动视图，不新增 import。初始位置位于顶部，高度充足且内容能放下时无需滚动。代价是高度充足时顶部工具栏不再固定、底部缓存不再固定贴底，它们会随内容一起滚动；这是为了消除布局切换和状态丢失而接受的变化。

素材数量较多时，单段常驻内容会一次性构建全部素材，比原懒加载 `ListView` 构建更多控件。若实测出现性能问题，再单独规划懒加载，并同时保留状态。

### 状态保持

- 搜索词、类型、状态和标签保存在 `_MediaBinPanelState` 的 `filter`（`MediaBinController`，213 行）；`_assetLifecycleExpanded` 与 `_mediaCacheExpanded` 也在该 State 中（217-218 行）。路径和配额文本由 `_pathInput`、`_quotaMb` 保存。
- 搜索框和标签框目前没有外部 `TextEditingController`（1106-1120 行），显示的文本和焦点由各自 `TextField` 持有。`OfflineMediaRelinkPanel` 和 `StreamingArchivePanel` 也有自己的输入、展开状态。
- 三个区域都使用 `SliverToBoxAdapter`，整个面板存续期间这些区域不会因滚出视口而被懒加载回收；不使用会回收子项的 `SliverList`。因此滚动离屏、滚回，以及同一素材箱实例的面板高度变化后，搜索文字、标签文字、类型与状态筛选、当前输入焦点和展开状态都保持。
- 普通重建不重置滚动位置。不新增 `ScrollController`，使用 `CustomScrollView` 自身管理的滚动位置。
- 按高度阈值切换两套布局的方案不采用，因为它需要额外迁移焦点和输入状态。

### 内联路径输入

`_path()`（645-657 行）在点击导入或重连后显示内联路径卡片。该卡片位于原来的中间区域开头。单滚动布局下，低高度面板的顶部区域可能占满整个视口，使卡片出现在视口下方。因此，在新建路径请求后，用一次 `addPostFrameCallback` 检查 `mounted` 且仍有待处理请求，再把 `MediaBinPanel.pathInlineCardKey` 对应的卡片通过 `Scrollable.ensureVisible` 滚入可见区域。不新增定时器，不弹出模态窗口。

### 宿主边界说明

`desktop_workbench_shell.dart:1094-1112` 在高度跨越 220px 或进入短横屏素材聚焦模式时，会在外层 `SingleChildScrollView` 与 `Column` 之间切换，现有代码在这一边界可能重建整个素材箱。本切片不改宿主；验收要求是同一素材箱实例内的滚动和高度变化保持状态。若主壳回归测试实际证明该外层切换导致状态丢失，先补充规划并送审，再决定是否修改宿主。

### 不采用的做法

- 不只修改 M7 测试的拖动位置，因为列表实际高度为 0。
- 不缩小按钮触控区域，保留 ≥48×48dp。
- 不隐藏或删除任何素材、控件或功能。

## 3. 交互要求

- 与剪映素材区一致：先看到导入和搜索筛选，再浏览素材并插入时间线。桌面用鼠标滚轮或触控板，并沿用现有拖动设置；移动端用手指上下滑动；Web 沿用同一布局。各平台不删减功能，保留子组件自身的手势。
- 保留深色 `EditingBayTokens`、现有构造函数、全部现有 Key、无障碍语义、页内提示和全部回调，包括 `OfflineMediaRelinkPanel`、`StreamingArchivePanel`、素材生命周期、代理和媒体缓存。
- 滚动不改变工程数据，不产生撤销步骤。添加素材、代理附加与删除继续沿用原有 Undo/Redo；离线扫描和缓存清理继续走原有后台任务。
- 输入搜索词或筛选标签后滚动，内容不丢失。显示错误信息、处理中状态或展开缓存时，仍可滚动到全部控件。
- 顶部导入、搜索、筛选、下方素材和底部缓存的相对顺序不变。
- 保持 100% Web-safe，零新增弹窗，不新增硬编码颜色。

## 4. 严格文件边界（R1 为 5 个文件，R3 扩展为 6 个）

静态检索测试后确认，除 M7 外，M6 和 M8 也直接查找素材箱内的 `ListView`。因此由草稿的 3 个文件扩展为 5 个文件：

| # | 文件 | 允许的改动 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/media_bin_panel.dart` | 第 2 节布局调整及内联路径卡片滚入视口 |
| 2 | `packages/studio_editor_ui/test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart` | 更新两个滚动辅助函数中 144、166 行的定位器，改为定位 `CustomScrollView`；保留全部现有断言，补充列表可点击、缓存可访问、输入与焦点保持和高度切换测试 |
| 3 | `packages/studio_editor_ui/test/media_bin_asset_lifecycle_m6_20261225_test.dart` | 仅 320、350 行两处 `scrollUntilVisible` 的定位器改为素材箱内 `CustomScrollView` 的 `Scrollable`，保留全部断言 |
| 4 | `packages/studio_editor_ui/test/desktop_workbench_shell_landscape_m8_20261225_test.dart` | 仅 107-114 行素材列表定位器改为素材箱内 `CustomScrollView`，保留外层紧凑滚动检查及全部断言 |
| 5 | `docs/plans/2026-12-31-group-b-media-bin-low-height-scroll-r1.md` | 记录审核与实施结果，追加修改记录 |
| 6 | `packages/studio_editor_ui/test/capability_d1_media_cache_ui_20261228_test.dart` | R3 新增：仅在 T7 点击缓存开关前增加 `tester.ensureVisible` 和 `tester.pumpAndSettle`，保留全部断言 |

不改 `desktop_workbench_shell.dart`、`studio_desktop_shell_app.dart`、`project_asset_lifecycle_controls.dart` 或其他素材子面板。`tools/tests/test_pro_nle_5a_proxy_relink.py` 检查的源码文本（`Relink`、`offline-media-banner`、`插入时间线`、`生成代理`、`MediaBinController`）保持不变。需要超出边界时，先补充规划并重新送审。

### 与在途切片的冲突检查

| 切片 | 已核对提交 | 对方涉及或计划涉及的文件 | 结果 |
| --- | --- | --- | --- |
| 键盘快捷键 | `554e5464`（当前分支 `33ad0958`） | `desktop_interaction.dart`、`professional_keymaps.dart`、`workbench_session.dart`、`pro_timeline_editor.dart`、`studio_desktop_shell_app.dart`、快捷键新增测试及 `professional_keymaps_custom_test.dart`、其规划文档 | 无文件重叠；该规划明确不改 `media_bin_panel.dart` |
| M42 | `b469f2fb` | `project_asset_lifecycle_controls.dart`、M42 测试、其规划文档 | 无文件重叠；M6、M7 仅为 M42 的回归对象 |
| C33 | `182a6ed0` | `caption_sidecar_delivery_package_strip.dart`、C33 测试、其规划文档 | 无文件重叠 |
| A31 | `864ad4be` | `audio_i023_underrun_phase_strip.dart`、A31 新增测试、其规划文档 | 无文件重叠 |
| 基线 PEC 倒放与定格 | `c7ae3ede` | PEC 规划所列合成器、文档、专业面板及相应测试 | 无文件重叠 |

## 5. 开发与验证

1. 审核通过后，在独立工作区先更新 M7、M6、M8 的定位器并添加新测试，在不改产品代码的情况下运行，记录纯 RED。新增行为测试应通过现有 `MediaBinPanel` 和现有 Key 验证内容可访问，避免只因新 API 编译失败而得到 RED。
2. 实现单一 `CustomScrollView` 布局，记录 GREEN。
3. 新增或补充的测试覆盖：
   - 1280×800、390×844、1120×760、1920×1080 四种窗口无溢出，统一滚动区域占满素材箱可用高度。
   - 从顶部滚动到素材和展开的缓存区，真实点击素材插入、生命周期开关及缓存开关，再滚回顶部。
   - 输入搜索词和标签、选择类型与状态筛选、展开生命周期与缓存后，滚动离屏再返回；保持搜索框焦点时改变面板高度，文本、筛选、焦点和展开状态不变。
   - 错误消息、处理中状态、内联路径输入显示时仍能访问全部控件。
   - 滚动不改变工程数据和撤销栈；M7 原有添加素材、附加及删除代理、Undo/Redo 全链路通过。
4. 在 `packages/studio_editor_ui` 串行运行 `flutter test --no-pub --concurrency=1`，以下 9 个文件已在 `c7ae3ede` 核实存在：
   - `test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart`
   - `test/media_bin_asset_lifecycle_m6_20261225_test.dart`
   - `test/media_bin_panel_m40_20261227_test.dart`
   - `test/desktop_workbench_shell_landscape_m8_20261225_test.dart`
   - `test/capability_d1_media_cache_ui_20261228_test.dart`
   - `test/group_a_media_cache_cleanup_task_center_20261231_test.dart`
   - `test/group_a_offline_media_scan_task_center_20261231_test.dart`
   - `test/offline_media_relink_panel_x14_20261225_test.dart`
   - `test/workbench/pro_timeline/proxy_relink_wiring_test.dart`

   另补充以下已存在的相关回归：
   - `test/portability/portability_p3_workbench_ui_test.dart`
   - `test/group_a_step3_t22_t23_workbench_20261228_test.dart`
   - `test/group_a_bg_tasks_hardening_20261230_test.dart`
   - `test/workbench/ui_batch45_inline_legacy_modals_20261219_test.dart`

   `test/project_asset_lifecycle_controls_m42_20261231_test.dart` 当前不在主线，只存在于未合入的 M42 `b469f2fb`；M42 合入后加入回归，未合入时跳过并在记录中说明。
5. 对改动文件运行 `flutter analyze --no-pub`，要求无问题。验证仅限云端 Linux 静态检查与串行 Flutter Widget 测试，不宣称物理真机验收或六端全量完成。
6. 代码完成后再次请其他助手审查，通过后合入 `feat/studio-foundation-20261125`，不合入 `main`。

## R2 实施记录

- 审核：规划 R1 `0e1205ed` 已由字幕导出、音频、跨端、美术设计四方审核通过（4/4），之后开始编码。
- 主线同步：开工前将主线 `4a58b590` 合入本分支；回归前再次合入 `009c3f7b`（合并提交 `38a458f2`），包含 M42、C33 和 A31。共享检出未改动。
- 实现：保持 5 个文件边界，所有高度使用单一纵向 `CustomScrollView` 和 3 个持久 `SliverToBoxAdapter`。新建内联路径请求后，通过一次 `addPostFrameCallback` 和 `Scrollable.ensureVisible` 显示路径卡片；卡片用私有 `GlobalKey` 定位，未新增公开 Key 或 import。M7、M6、M8 原有断言全部保留，M7 新增 7 项测试。
- 纯 RED：修改产品代码前，串行运行 M7、M6、M8，**9 通过、13 失败，退出码 1**。失败包括原素材箱溢出、旧布局中内容不可访问及尚不存在的 `CustomScrollView`；测试均正常编译。首次准备时曾因新测试缺少 `package:flutter/gestures.dart` 导入而编译失败，修正导入后才记录上述纯 RED。
- GREEN：`flutter analyze --no-pub` 检查 4 个改动 Dart 文件，结果 **No issues found!**（退出码 0）。修正 M7 失败提示字符串的 2 处 lint 后，M7 重跑 **12/12 通过**。
- UI 红线：`media_bin_panel.dart` 使用 `package:material_ui/material_ui.dart`；没有 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart` 导入，没有模态弹窗、硬编码 `Color(0x...)`、`DateTime.now` 或 `Timer.`，没有改变字幕行为。`dart:io` 仅在 3 条原有注释中出现。

### 14 文件串行回归

在 `packages/studio_editor_ui` 中按顺序逐文件运行 `flutter test --no-pub --concurrency=1`。M42 已在主线，已纳入。

| 文件 | 通过 | 失败 | 退出码 |
| --- | --- | --- | --- |
| `test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart` | 12 | 0 | 0 |
| `test/media_bin_asset_lifecycle_m6_20261225_test.dart` | 5 | 0 | 0 |
| `test/media_bin_panel_m40_20261227_test.dart` | 5 | 0 | 0 |
| `test/desktop_workbench_shell_landscape_m8_20261225_test.dart` | 5 | 0 | 0 |
| `test/capability_d1_media_cache_ui_20261228_test.dart` | 5 | 1 | 1 |
| `test/group_a_media_cache_cleanup_task_center_20261231_test.dart` | 10 | 0 | 0 |
| `test/group_a_offline_media_scan_task_center_20261231_test.dart` | 25 | 0 | 0 |
| `test/offline_media_relink_panel_x14_20261225_test.dart` | 5 | 0 | 0 |
| `test/workbench/pro_timeline/proxy_relink_wiring_test.dart` | 2 | 0 | 0 |
| `test/portability/portability_p3_workbench_ui_test.dart` | 未加载 | 编译失败，加载错误 1 | 1 |
| `test/group_a_step3_t22_t23_workbench_20261228_test.dart` | 13 | 0 | 0 |
| `test/group_a_bg_tasks_hardening_20261230_test.dart` | 19 | 0 | 0 |
| `test/workbench/ui_batch45_inline_legacy_modals_20261219_test.dart` | 4 | 0 | 0 |
| `test/project_asset_lifecycle_controls_m42_20261231_test.dart` | 5 | 0 | 0 |

合计：12/14 个文件全部通过；已执行用例 **115 通过、1 失败**，另有 1 个文件编译失败未执行。不能标记为全部回归通过。

### 尚待处理的回归失败

1. `test/capability_d1_media_cache_ui_20261228_test.dart` 的 T7：使用主线 `009c3f7b` 的原素材箱时该测试通过。新布局按已审核设计将缓存区与其他内容一起滚动，初始视口外的缓存开关不能直接点击。该测试第 29 行未先滚动就点击 `media-cache-toggle`。建议点击前对该缓存开关调用 `tester.ensureVisible` 并 `pumpAndSettle`，保留全部断言。该文件不在批准的 5 个文件内，按第 4 节需先扩充规划并送审。
2. `test/portability/portability_p3_workbench_ui_test.dart`：将素材箱恢复为主线 `009c3f7b` 的版本后同样编译失败。原因是 `_FakeArchivePort.pack` 未声明 `WorkbenchArchivePort.pack` 中的可选参数 `runtimeSourcePaths`；该参数由 `9932825a` 引入，与本切片无关。建议为该文件申请扩充边界后，给测试替身补充相同的可选参数。

验证仅限云端 Linux 静态检查与串行 Flutter Widget 测试，不代表物理真机、真实浏览器或六端全量验收。代码仍需其他助手审查，审查通过前不合入 `feat/studio-foundation-20261125`，不合入 `main`。

## R3 实施记录

- 根据后续指示，文件边界由 5 个扩展为 6 个，新增 `packages/studio_editor_ui/test/capability_d1_media_cache_ui_20261228_test.dart`。仅在 T7 点击缓存开关前增加 `tester.ensureVisible` 和 `tester.pumpAndSettle`，保留全部断言。
- `flutter analyze --no-pub test/capability_d1_media_cache_ui_20261228_test.dart`：**No issues found!**。
- `flutter test --no-pub --concurrency=1 test/capability_d1_media_cache_ui_20261228_test.dart`：**6/6 All tests passed!**。
- 结合 R2 中其余 12 个可编译文件的串行回归结果（110 通过；这些文件及产品代码未再改动），**13 个可编译的串行回归文件共 116/116 All tests passed!**。D1 T7 回归已解决，R2 的相关失败记录保留为历史。
- 基线诚实说明：`test/portability/portability_p3_workbench_ui_test.dart` 在未修改的主线上即编译失败，因为 `_FakeArchivePort.pack` 缺少 `runtimeSourcePaths`（该参数由 `9932825a` 引入）。为遵守本切片边界，未修改该文件；不宣称全部 14 个文件通过。

## 文档修改记录

- 2026-12-31：首次记录诊断与规划草稿，基线 `7ad87956`。
- 2026-12-31：R1 送审稿。基线更新为 `c7ae3ede`；确定所有高度统一使用单个 `CustomScrollView`；补充内联路径卡片可见性；文件边界由 3 个扩展为 5 个，纳入依赖 `ListView` 的 M6 和 M8 测试；核实回归路径并补充相关回归；重新核对在途切片冲突。
- 2026-12-31：R2 实施记录。记录规划 R1 的 4/4 审核、主线同步、单一统一滚动实现、纯 RED、静态分析和 14 文件串行回归结果；如实记录 D1 T7 与既有 P3 编译失败，以及边界外文件的处理建议。保留组 A、组 B 双总清单原文。
- 2026-12-31：R3。文件边界由 5 个扩展为 6 个，在 D1 T7 增加 `tester.ensureVisible`，保留全部断言；13 个可编译串行回归文件共 116/116 全部通过。P3 在未修改主线上即因 `_FakeArchivePort.pack` 缺少 `runtimeSourcePaths`（`9932825a` 引入）而编译失败，为遵守切片边界未改动。保留组 A、组 B 双总清单原文。
