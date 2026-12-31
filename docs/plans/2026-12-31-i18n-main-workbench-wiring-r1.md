# 全站多语言接入第一刀：创作首页与主工作台五语种及 RTL 接线（R1）

> **For agentic workers:** 审核通过后使用 superpowers:executing-plans，并按 test-driven-development 执行。本提交仅为规划。

**Goal:** 用户在真实应用的创作首页或主工作台切换语言后，首页导航、创建入口、主工具栏、主要面板标签和窄屏底栏立即切换为所选语言；阿拉伯语镜像界面外壳，时间线仍从左向右推进。

**Architecture:** 在 studio_i18n_a11y 新增可扩展的命名空间文案目录，复用既有语言枚举与通用词条。studio_editor_ui 新增进程内共享的 WorkbenchLocaleStore 和 WorkbenchLocaleScope，由桌面与 Web 实际使用的 CreationHubScreen、DesktopWorkbenchShell 默认挂载，不改变应用根节点。

**Tech Stack:** Dart ^3.14.0、Flutter、package:material_ui/material_ui.dart、package:studio_i18n_a11y、flutter_test。

- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 负责：@啾啾
- 分支：jiujiu/i18n-main-workbench-20261231
- 基线：origin/feat/studio-foundation-20261125 @ 8e2f496732153a0121efa4310aeafa833c18e951
- 状态：R1（`7cc59a3f`）已获字幕导出、音频、跨端、美术设计 **4/4** 审查同意；R2 已完成实现，待 4/4 代码复审。不合入 main。

## Global Constraints

- 遵循 docs/studio/DEVELOPMENT-PROCESS.md：规划设计（brainstorming、writing-plans）→ 审核优化（requesting-code-review、receiving-code-review）→ 编码（using-git-worktrees、test-driven-development、executing-plans）→ 测试（verification-before-completion、systematic-debugging）。实现中发现规划缺口，先修订规划并重审。
- 对齐剪映/CapCut 与 Adobe 的交互习惯：首页和编辑器内提供易发现的语言入口，以各语言自称列出选项；切换立即生效，无需重启，也不改变工程内容、播放头、选区或撤销栈。
- 实现代码只使用 package:material_ui/material_ui.dart；禁止 package:flutter/material.dart、dart:io、dart:ffi、dart:isolate、dart:html、模态弹窗、硬编码 Color(0x...)、DateTime.now、Timer.，禁止把字幕或标记烧进预览或 MP4。
- 新增交互控件热区 ≥ 48×48 dp；沿用现有主题和 EditingBayTokens，兼容 M47 动态皮肤。面向用户使用自然文案。
- 零新增依赖，不改 pubspec.yaml、工程 schema、编辑命令或媒体渲染。Web 降低优先级，但仍须可编译运行。

## 1. Studio 总清单

### 组 A
1. Undo/Redo。
2. Agent 时间线路由。
3. 跨端工程互通与归档。
4. 后台任务中心。
5. 全量测试：继续暂停，待其他功能与 UI 工作完成后恢复。

### 组 B
1. PEC 时间线预览与导出一致性。
2. 美术设计与商业化 UI 工作台。
3. 音频、字幕、跨端三条专项线收口。
4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条互不相同、真实点击/输入/面板切换的完整链路用例；**仍暂停**。

### 2026-12-31 新增商业化条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本规划是该条目的第一刀。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 升级为可动态切换的 ThemeExtension/令牌层（M47）。

以上各组完整保留，互不替代。本切片不将其他条目或真机、付费接口、商店发行、六端验收标为通过。

## 2. HANDOFF.md 防撞车核对

已读取基线 docs/plans/HANDOFF.md，其中全站多语言一行已登记为啾啾编写本规划。另检查了远端新增的 PEC R2 27dc007f：它只新增规划文档，文件范围与 PEC R1 相同。编码前、合入前须再次拉取并核对。

| 避让对象 | 不修改的文件 |
| --- | --- |
| 另一 bot 账号的 PEC 轨道（631de76f R1、27dc007f R2） | packages/studio_document/lib/speed_curve.dart、packages/studio_media/lib/audio_pipeline.dart、packages/studio_editor_ui/lib/professional_workbench_controller.dart、professional_workbench_panels.dart、motion_fx_inspector_panel.dart；测试 speed_curve_frame_segments_20261231_test.dart、clip_preserve_pitch_audio_pcm_20261231_test.dart、clip_preserve_pitch_program_audio_pec_20261231_test.dart、group_b_pec_preserve_pitch_20261231_test.dart、capability_d3_motion_mask_20261228_test.dart、group_b_pec_reverse_freeze_20261231_test.dart、group_b_pec_audio_reverse_freeze_20261231_test.dart、group_b_pec_adjustment_layer_20261231_test.dart、motion_fx_inspector_panel_m30_20261226_test.dart；其他 PEC 预览、时间线及渲染文件，包括 pro_timeline_editor.dart、studio_workbench_monitor.dart |
| 根节点共享热点 | packages/studio_editor_ui/lib/studio_desktop_shell_app.dart、apps/studio_demo/lib/main.dart、apps/studio_web/lib/main.dart |
| A36 音频 | audio_envelope_loudness_strip.dart 及其测试 |
| M47 多皮肤 | workbench_editing_bay_theme.dart、workbench_theme_switcher_panel.dart 及其测试 |
| C38 字幕 | caption_batch_diagnostics_panel.dart 及其测试 |
| 待审滑块撤销 | studio_workbench_inspector.dart 及其测试 |
| X39 跨端 | packages/studio_peer_io/lib/compute_live_failover_runner.dart 及其测试 |
| 既有其他区域 | preview_transform_handle_overlay.dart、desktop_interaction.dart、professional_keymaps.dart，以及 HANDOFF 中其他进行中的认领文件；本切片也不改 workbench_session.dart、studio_editor_ui.dart barrel、locale_accessibility_panel.dart、shell_panel_host.dart |

本规划涉及的既有界面文件 creation_hub.dart、desktop_workbench_shell.dart、compact_workbench_drawer.dart 当前没有进行中的独占认领。desktop_workbench_shell.dart 上一次相关切片（编辑历史面板）已合入 a59dfa64，PEC 规划也明确不改它。

**根节点方案取舍：** 把语言状态上提到 StudioDesktopShellApp 并设置 MaterialApp.locale 是最终形态，但会改动跨账号共享热点。本刀由进程级共享存储 WorkbenchLocaleStore.shared 连接 creation_hub.dart 和 desktop_workbench_shell.dart；两个组件都可接收可选的存储实例，供测试或后续根节点注入。
- 收益：不改根节点即可让真实桌面和 Web 应用端到端切换。首页选语言后进入工作台，再返回首页，语言保持不变。
- 代价：同一进程内多个应用实例默认共享语言；重启应用或刷新 Web 页面后恢复默认简体中文；根 MaterialApp 的系统控件、首页上方独立的设置覆盖层，以及 Agent、场景流程等其他路由暂不整体切换。测试须在用例前后重置共享存储。后续阶段将根节点接入同一存储。

## 3. 已有能力与缺口

**已有**
- packages/studio_i18n_a11y/lib/src/locale.dart：StudioUiLocale { en, zhHans, ja, es, ar }、BCP 47 标签、DirectionPolicy.chromeDirection 与固定 LTR 的 timelineTimeAxis。
- catalog.dart 的 MessageCatalog：五种语言键一致，缺译回退英文；未知键抛 MESSAGE_KEY_MISSING，缺参数抛异常。已有撤销、重做、导出、播放、暂停、分割等通用词。
- packages/studio_editor_ui/lib/locale_accessibility_panel.dart：EditorLocaleA11yController 与 LocaleAccessibilityPanel。应用和包的库代码中只有该文件直接引用 studio_i18n_a11y。studio_editor_ui 已依赖该包。
- 实际入口：apps/studio_demo/lib/main.dart:250 与 apps/studio_web/lib/main.dart:135 启动 StudioDesktopShellApp；studio_desktop_shell_app.dart:1216 构建 CreationHubScreen，:1247 构建 DesktopWorkbenchShell。

**缺失**
- 创作首页、主工作台工具栏、面板导航和窄屏底部工具栏仍为硬编码中文；根 MaterialApp（studio_desktop_shell_app.dart:1172）未设置 locale 和 localizationsDelegates。
- 既有语言面板使用独立的 ShellPanelControllers.localeA11y，默认英文，切换它不会改变首页或主工作台。
- 分栏拖动按媒体区位于物理左侧计算增量，镜像后需要反转拖动方向。

## 4. 方案比较

1. **直接改应用根节点**：一次覆盖全部路由，但会进入根节点热点，本刀不选。
2. **在真实首页和主工作台挂载共享语言存储（采用）**：默认启用，用户直接可达。
3. **新增独立语言演示面板**：主界面不变，不采用。

## 5. 精确文件边界（共 8 个文件）

| # | 操作 | 文件 | 职责 |
| --- | --- | --- | --- |
| 1 | 提交 | docs/plans/2026-12-31-i18n-main-workbench-wiring-r1.md | 本规划及后续审核修订记录 |
| 2 | 新增 | packages/studio_i18n_a11y/lib/src/workbench_catalog.dart | 五语种工作台与首页文案 |
| 3 | 修改 | packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart | 增加 export 'src/workbench_catalog.dart'; |
| 4 | 新增 | packages/studio_editor_ui/lib/workbench_locale.dart | 共享存储、作用域、方向包装、语言按钮与页内选择条 |
| 5 | 修改 | packages/studio_editor_ui/lib/creation_hub.dart | 首页语言入口；首页导航、创建按钮、草稿操作与空状态 |
| 6 | 修改 | packages/studio_editor_ui/lib/desktop_workbench_shell.dart | 包裹整个 CompactWorkbenchDrawerHost；主工具栏、主要标签与面板、RTL 分栏拖动、播放与时间线 LTR、旧语言面板同步 |
| 7 | 修改 | packages/studio_editor_ui/lib/compact_workbench_drawer.dart | 窄屏底栏与抽屉文案、抽屉内标题和关闭按钮随方向排列 |
| 8 | 新增 | packages/studio_editor_ui/test/i18n_main_workbench_wiring_20261231_test.dart | T1–T6 真实点击 Widget 测试 |

不在此列表中的文件一律不改。若既有回归测试因本切片失败，先分析原因；确需修改列表外文件时，先补充规划并重新送审。

## 6. 数据、状态与交互设计

### 6.1 文案目录

新增纯 Dart 文件 workbench_catalog.dart，导入 package:studio_contracts/studio_contracts.dart、catalog.dart、codes.dart、locale.dart。

- 定义 final class WorkbenchCatalog，含 const 构造函数和 static const Map<StudioUiLocale, Map<String, String>> tables，五种语言分别写入附录 A 的全部键值。
- Set<String> keysFor(StudioUiLocale locale) 返回该语言的键集合。
- String message(String key, {required StudioUiLocale locale, Map<String, Object> args = const {}})：
  - 新目录英文表包含该键时，取当前语言模板，缺失则回退英文，再用正则匹配形如 {name} 的占位符并单次替换。缺少参数时抛 StudioException(messageArgumentMissing, name)；渲染结果等于键时抛 StudioException(rawKeyLeakage, key)。
  - 新目录不包含该键时，委托 const MessageCatalog().message(key, locale: locale, args: args)，未知键由既有目录抛错。
- 复用既有键：edit.undo、edit.redo、edit.export、transport.play、transport.pause。新旧目录不使用重复键，不修改既有 MessageCatalog.tables。
- 单次替换保证用户数据中即使含有占位符字样也原样显示。计数传入十进制字符串。阿拉伯语中的动态用户内容和时间码用 Unicode 隔离符 U+2068…U+2069 包裹，仅用于显示。
- 后续面板按 inspector.*、export.* 等命名空间扩充目录。

### 6.2 共享存储与作用域

workbench_locale.dart 提供：

- final class WorkbenchLocaleStore extends ChangeNotifier
  - 构造函数 WorkbenchLocaleStore({StudioUiLocale initial = StudioUiLocale.zhHans})。
  - static final WorkbenchLocaleStore shared = WorkbenchLocaleStore()。
  - 读取：StudioUiLocale locale、bool forceRtlPreview、TextDirection chromeDirection、String t(String key, [Map<String, Object> args = const {}])。
  - 修改：void selectLocale(StudioUiLocale next)、void attach(EditorLocaleA11yController controller)、void detach(EditorLocaleA11yController controller)、@visibleForTesting void resetForTest()。
- class WorkbenchLocaleScope extends InheritedNotifier<WorkbenchLocaleStore>：构造时传入 store 和 child；static WorkbenchLocaleStore? maybeOf(BuildContext context) 建立依赖并返回存储。
- class WorkbenchLocaleHost extends StatelessWidget：接收 store 和 WidgetBuilder builder，依次构建 WorkbenchLocaleScope → Directionality → Builder。
- class WorkbenchLtrMedia extends StatelessWidget：接收 child，使用 DirectionPolicy 的 timelineTimeAxis 固定为 TextDirection.ltr。
- String workbenchTr(BuildContext context, String key, [Map<String, Object> args = const {}])：没有作用域时返回简体中文，保证单独挂载的窄屏底栏向下兼容。
- String workbenchFeatureTitle(BuildContext context, StudioFeatureEntry entry)：存在 entry.<enum name> 时翻译，否则调用既有 featureEntryTitle(entry)。不修改全局 featureEntryTitle。
- String workbenchInspectorTabLabel(BuildContext context, String tab)：按固定映射把内部中文标签值转换为 tab.* 文案。

默认语言为 **zh-Hans**，保持应用现有的首次打开体验。状态组件自身 build 的 context 位于作用域之上，因此首页和主工作台须把需要翻译的构建主体放进 WorkbenchLocaleHost 的 builder，或让子组件使用自己的 context 读取。移除会阻止翻译更新的 const，但保留不随语言变化的常量。切换语言不给工作台、时间线或预览设置随语言变化的 Key，以保留播放头、选中标签、搜索内容和输入状态。

### 6.3 语言选择交互

- 首页桌面导航：在 creation-hub-nav-settings 之后添加语言按钮。首页窄屏：在所有分区都会显示的 _header 中，将标题与语言按钮放在同一行，标题使用 Expanded。
- 主工作台：语言按钮放在 _TopBar 外层 Row 中、返回按钮与标题之间，位于会被 FittedBox.scaleDown 缩小的右侧操作区之外，保证 320 dp 下实际热区 ≥48×48。
- 按钮 Key：首页 creation-hub-language-toggle，工作台 workbench-language-toggle；图标 Icons.language，tooltip 和 Semantics 为当前语言的 language.label。
- 点击后展开页内选择条 workbench-language-picker。五个选项始终以自称显示：**English**、**简体中文**、**日本語**、**Español**、**العربية**。选项 Key 为 workbench-language-option-<bcp47>，用 Semantics(button: true, selected: ...) 标记当前项。
- 选择条是最大高度受限、可滚动的 Wrap，附带关闭按钮 workbench-language-close 和 language.sessionNote。选择后立即生效并收起；选择当前语言只收起。按 Esc 收起并恢复语言按钮焦点。
- 工作台中语言条、布局条、编辑历史条互斥。语言条高度上限在短视口为 96 dp、其他视口为 144 dp，并计入 reservedTop。首页选择条放在 _header 内。
- 手机横屏（844×390）媒体标签会隐藏整个顶栏；用户切换到预览或检查器标签即可使用语言按钮，保留既有的省空间行为。
- 不使用 showDialog、showModalBottomSheet，也不新增弹出菜单。

### 6.4 首页与工作台接线

- CreationHubScreen 和 DesktopWorkbenchShell 各增加可选参数 final WorkbenchLocaleStore? localeStore，实际使用 localeStore ?? WorkbenchLocaleStore.shared。选择条展开状态保存在各自 State 中。
- 首页翻译导航、创建与场景入口、快捷工具、草稿列表、草稿页内菜单、重命名、删除确认和两种空状态。跨端接力按钮由 Alignment.centerLeft 改为 AlignmentDirectional.centerStart。
- 主工作台在 desktop_workbench_shell.dart:365 用 WorkbenchLocaleHost 包裹**整个** CompactWorkbenchDrawerHost。该 host 的 Stack 把窄屏检查器抽屉渲染为主内容的兄弟节点，只包裹内部 shellStack 会漏掉抽屉。
- 主工具栏翻译返回、工程互通、渲染队列、审片、撤销/重做（保留 modifier+Z 等快捷键后缀）、编辑历史、导出、更多菜单、快捷键、布局和设置。右侧操作区改为 AlignmentDirectional.centerEnd。
- _TitleField：仅当没有打开的草稿时翻译显示用的「未命名工程」；已有工程即使标题恰好是「未命名工程」也原样显示。
- 主要标签包括：窄屏预览/素材/检查器；左栏预制/素材箱、搜索与插入/覆盖；右栏基础/动效/调色/混音/动态字幕/品牌及六个工具入口；智能字幕栏；播放控制；画布变换手柄；工作区布局条；快捷键速查标题和关闭提示。
- 检查器标签传给控制器的内部值保持不变（「基础」→ 空字符串，其余传原 tab），pro-tab-$tab 等 Key 不变，只翻译显示文本。
- 素材插入时写入工程的默认片段标签「新素材」属于工程数据，本刀保持原值。草稿名、素材名、模板名和字幕内容也不翻译。

### 6.5 RTL 与媒体方向

| 区域 | 阿拉伯语 | 其他四种语言 |
| --- | --- | --- |
| 首页导航、主工具栏、面板排列、底部工具栏 | RTL；媒体栏在右，检查器在左；返回、撤销、重做图标沿用 matchTextDirection: true | LTR，与现状一致 |
| 左右分栏拖动 | dx 取反后按原公式更新宽度 | 原公式 |
| 时间线上下分隔条 | 不变 | 不变 |
| ProTimelineEditor、嵌套时间线、转场切入面板及触摸裁剪覆盖层 | LTR，时间从左向右 | LTR |
| 播放控制栏 workbench-transport-bar | LTR：上一帧、播放、下一帧、时间码 | LTR |
| PreviewTransformHandleOverlay 与 ProgramCompositorMonitor | LTR，保持画面坐标与变换手柄方向 | LTR |

- 在 _TimelineDock 下方 Expanded 内，用 WorkbenchLtrMedia(key: Key('workbench-timeline-ltr'), ...) 包住整个时间线区域，覆盖普通时间线和嵌套时间线。时间线上方的既有状态条随界面方向排列。播放栏包装键为 workbench-transport-ltr。
- 分栏拖动时读取当前 context 的方向，令 signedDx = rtl ? -dx : dx；左分栏使用 session.leftFraction + signedDx / width，右分栏使用 session.rightFraction - signedDx / width。布局保存字段不变。
- 窄屏检查器目前是全宽底部抽屉，保留全宽底部形态。标题位于起始侧，关闭按钮位于结束侧；阿拉伯语下标题在右、关闭在左，内边距改用 EdgeInsetsDirectional。
- CompactWorkbenchBottomBar 翻译 CompactBottomCategory 六类以及检查器、导出和设置；抽屉标题、关闭提示同步翻译。枚举 id 和回调参数不变。离开面板确认中显示给用户的 destinationLabel 使用翻译后的文字。
- 语言切换不影响预览或导出的画面、字幕及标记数据。

### 6.6 与既有 LocaleAccessibilityPanel 同步

DesktopWorkbenchShell.initState() 调用 store.attach(widget.controllers.localeA11y)；didUpdateWidget 中若 controllers 或 localeStore 改变，先解绑旧组合再绑定新组合；dispose() 解绑。存储不销毁他人拥有的控制器，同一组合使用引用计数。

为解决旧控制器默认英文、且用户可能在进入工作台前已在首页设置中切换旧面板的问题，存储为每个旧控制器保存弱关联记录（Expando）：最后同步语言、最后同步的 RTL 预览值。

1. **首次绑定**：若旧控制器的 coordinator.announcer.history 中存在 kind == 'locale' 的记录，且共享存储从未被主动修改，采用旧控制器语言；若只有共享存储被修改过，写入共享存储语言。若两边都改过，采用旧控制器语言，因为旧面板是用户独立操作的设置入口；该情况仅可能出现在首次进入工作台之前。都未改过时，把默认 zh-Hans 写入旧控制器。
2. **再次绑定**：离开工作台时解绑不会丢失弱关联记录，但解绑后无法继续收到旧控制器通知。重新绑定时，比较旧控制器与记录：
   - 旧控制器语言或 RTL 值不同于记录 → 用户在离开期间操作了旧面板，采用旧控制器。
   - 否则 → 采用共享存储的当前值并写入旧控制器。
3. **绑定期间**：共享存储变化时推送给所有已绑定旧控制器；旧控制器通知时，仅当其语言或 forceRtlPreview 与记录不同才回写共享存储。使用 _syncing 标志和相等判断防止循环。旧面板只修改高对比度、动态效果或字号时，不改变语言。
4. 旧面板的「预览 RTL」会同步影响工作台外壳方向，时间线始终保持 LTR。用户在新选择条中主动选择语言时清除 forceRtlPreview，并同步旧控制器。
5. 首次绑定的冲突规则是过渡限制；后续根节点统一持有存储后，首页设置覆盖层也能实时双向同步。

## 7. 平台差异

| 平台 | 本刀行为 | 验证口径 |
| --- | --- | --- |
| Linux | 桌面首页顶部导航与三栏工作台 | 云端 Linux flutter test 主验证 |
| Windows | 同桌面布局，快捷键提示沿用 profile.primaryModifierLabel | 桌面布局组件测试；不宣称真机 |
| macOS | 同桌面布局，保留该平台修饰键提示 | 组件测试；不宣称真机 |
| iOS | 首页底部导航与标题行语言按钮；工作台三标签、底部工具栏和检查器抽屉 | 320 dp 组件测试；不宣称真机 |
| Android | 同紧凑布局，另测横屏隐藏顶栏后可从预览标签切换 | 320 dp、844×390 组件测试；不宣称真机 |
| Web | 与桌面共用 StudioDesktopShellApp，按宽度切换 | 静态检查 Web-safe；优先级较低，不标为验收通过 |

字体使用各平台现有回退字体，不下载或打包新字体。阿拉伯语、日语字形的真机显示留待平台验收。

## 8. TDD 实施步骤与测试

### Task 1：RED
- [x] 新增测试文件。T1–T5 只通过现有 StudioDesktopShellApp 和字符串 Key 查找界面，因此 RED 阶段可编译，并因缺少语言按钮而断言失败。
- [x] 运行：cd packages/studio_editor_ui && flutter test --concurrency=1 test/i18n_main_workbench_wiring_20261231_test.dart。预期 T1 因找不到 creation-hub-language-toggle 而失败。

### Task 2：目录与共享状态
- [x] 按附录 A 创建 workbench_catalog.dart 并导出；创建 workbench_locale.dart。
- [x] 添加 T6，重跑测试并记录界面尚未接线导致的失败。

### Task 3：接入真实界面
- [x] 依次修改 creation_hub.dart、compact_workbench_drawer.dart、desktop_workbench_shell.dart，完成第 6 节行为。
- [x] 重跑新测试，预期 T1–T6 全部通过。

### Task 4：回归与提交
- [x] 运行第 8.2 节分析、回归和静态检查。
- [x] 只提交边界内文件，送交 4/4 代码复审。

### 8.1 Widget 测试

夹具沿用 packages/studio_editor_ui/test/workbench/creation_hub/creation_hub_and_workbench_test.dart 的挂载方式：直接 pumpWidget(StudioDesktopShellApp(...))，设置 tester.view.physicalSize、devicePixelRatio = 1 和 surface size。T2–T6 完成后，每个用例前后调用 WorkbenchLocaleStore.shared.resetForTest()；RED 阶段尚未引入该类型，因此重置调用与 T6 一起在 Task 2 添加。结束时卸载组件树并解除绑定。桌面默认 1440×900、StudioPlatformUxKind.linuxDesktop；窄屏 320×800、StudioPlatformUxKind.mobileCompact。

辅助函数 tapKey：先 ensureVisible，再 tester.tap，随后 pump()。choose(prefix, code) 点击对应语言按钮，再点击 workbench-language-option-<code>。每次选择后断言 Dialog、AlertDialog、BottomSheet 均为空。

**T1 — 首页五语种真实切换**
- 挂载空草稿首页，依次通过 creation-hub-language-toggle 选择 en、ja、es、ar、zh-Hans。
- 每次断言 creation-hub-start 内显示对应的 entry.newVideoProject，creation-hub-nav-drafts 显示对应 hub.drafts，空状态显示对应 hub.emptyDrafts。
- 重新挂载带一条预置草稿的首页，选择 es，点击 creation-hub-nav-drafts，在 creation-hub-search 输入不存在的词，断言显示西班牙文 hub.noMatchingDrafts；清空搜索后断言草稿原标题不变。
- 切回 en，点击 creation-hub-start，断言出现 desktop-workbench-shell。

**T2 — 主工作台工具栏、标签与编辑状态保持**
- 用预置草稿和显式 DesktopWorkbenchSession，以工作台路由挂载桌面工作台。
- 记录播放头、选区和 undoDepth。依次通过 workbench-language-toggle 选择 en、ja、es、ar、zh-Hans。
- 每种语言检查 workbench-export 文本、workbench-undo / workbench-redo / workbench-back-to-hub 的 tooltip，以及左栏预制和素材箱标签。
- 在 ja 下点击 pro-tab-调色，断言 session.professional.inspectorTab == '调色' 且该 Chip 显示「カラー」，再点击 pro-tab-基础。随后在 workbench-rail-search 输入「素材 A」，切换到 ar，断言搜索内容不变。
- 断言播放头、选区和撤销深度不因切换语言改变。点击 media-insert 产生一次编辑，切换语言后点击 workbench-undo，断言撤销仍有效。

**T3 — 阿拉伯语 RTL 与分栏拖动**
- 桌面选择 ar：返回按钮中心 x 大于标题中心 x；workbench-left-pane 中心 x 大于 workbench-right-pane 中心 x。
- 对 workbench-splitter-left 向左拖动 40 dp，断言媒体栏宽度增加；向右拖回，宽度减少。切回 en 后左右位置恢复，向右拖动左分栏使媒体栏变宽。拖动测试使用 TestGesture，分次移动以越过拖动阈值。
- 窄屏选择 ar，点击 compact-bottom-inspector-drawer-btn，断言 compact-inspector-drawer 方向为 RTL，标题为阿拉伯语，关闭按钮位于标题左侧，并检查底部剪辑、音频等标签已翻译。关闭抽屉后切回 zh-Hans。

**T4 — 时间线与播放控制保持 LTR**
- 桌面分别选择 ar 和 en，断言 ProTimelineEditor 及其祖先 workbench-timeline-ltr 的方向为 LTR。
- ar 下断言 workbench-frame-back、workbench-play、workbench-frame-forward、workbench-timecode 的中心 x 严格递增。
- 点击 workbench-frame-forward，断言播放头增大；ar 下时间码文本自身的 Directionality 仍为 LTR。检查 workbench-timeline-ltr 包含当前完整时间线区域，嵌套时间线使用同一包装。

**T5 — 首页到工作台保持语言，并与旧语言面板同步**
- 首页选择 ja，点击开始创作进入工作台，断言导出为「書き出し」。
- 点击 workbench-settings，再点击 settings-entry-localeA11y，展开 locale-accessibility-panel。点击 i055-locale-ar，再点击 settings-close，断言主工作台为阿拉伯语且 RTL。
- 使用 workbench-language-toggle 切到 es，再次打开设置语言面板，确认旧面板选中 es。关闭设置，点击 workbench-back-to-hub 返回首页，断言首页仍为 es。
- 首页切换 en 后打开已有草稿，断言工作台为英文。
- 在工作台展开语言条后点击 workbench-layout-toggle，断言语言条收起、布局条出现。

**T6 — 三视口、触控热区、无模态框与静态红线**
- 分别使用 320×800（mobileCompact）、844×390（mobileCompact，点击预览标签）、1440×900（linuxDesktop）。每个视口分别从首页和工作台打开语言条，用 tester.getRect 检查语言按钮及五个语言选项的实际宽和高均 ≥ 47.99。
- 在 320 dp 下设置 tester.platformDispatcher.textScaleFactorTestValue = 1.5，结束时清除；切换 es 和 ar，断言 tester.takeException() 为空且没有模态框。
- 断言五种语言键集合一致、值非空、同一键的占位符集合一致；未知键抛出 StudioException。
- 静态红线：该测试文件在 Linux VM 上运行，测试代码可导入 dart:io 读取源码；实现代码仍禁止使用 dart:io。测试从当前目录向上定位仓库根目录，全文扫描新增实现文件 workbench_catalog.dart 和 workbench_locale.dart。对既有实现文件，使用 Process.run 执行 git diff -U0 <base> -- <实现文件>，base 来自 --dart-define=I18N_BASE，默认值为本规划基线 8e2f496732153a0121efa4310aeafa833c18e951。两者均断言新增内容不含 Global Constraints 中的禁用项；禁用项在测试中拼接构造。若后续基线前进，传入实际合入基线以避免把其他切片的改动计入本切片。测试不修改文件。

### 8.2 验证命令

```bash
cd /workspace/studio-jiujiu-i18n-main-workbench-20261231/packages/studio_i18n_a11y
dart test --concurrency=1 test/catalog_locale_a11y_test.dart
cd ../studio_editor_ui
flutter analyze --no-pub lib/workbench_locale.dart lib/creation_hub.dart lib/desktop_workbench_shell.dart lib/compact_workbench_drawer.dart test/i18n_main_workbench_wiring_20261231_test.dart ../studio_i18n_a11y/lib/src/workbench_catalog.dart ../studio_i18n_a11y/lib/studio_i18n_a11y.dart
flutter test --concurrency=1 \
  test/i18n_main_workbench_wiring_20261231_test.dart \
  test/workbench/creation_hub/creation_hub_and_workbench_test.dart \
  test/creation_hub_m41_20261231_test.dart \
  test/compact_bottom_category_bar_x1_20261225_test.dart \
  test/desktop_workbench_shell_transport_m9_20261225_test.dart \
  test/locale_accessibility_panel_test.dart \
  test/group_a_undo_history_panel_20261231_test.dart
cd /workspace/studio-jiujiu-i18n-main-workbench-20261231
git diff --check
git diff -U0 8e2f4967 -- '*.dart' ':!**/test/**' | grep '^+' | grep -E "package:flutter/material.dart|dart:io|dart:ffi|dart:isolate|dart:html|Color\(0x|DateTime\.now|Timer\.|showDialog|showModalBottomSheet|AlertDialog" || true
```

预期：分析 No issues found!，定向与回归测试全部通过，增量红线扫描无输出。提交前运行扫描时，新增文件须先纳入暂存或另行扫描。此定向回归不恢复暂停中的六端全量测试。

## 9. 后续分阶段路线

每阶段单独规划、核对 HANDOFF、送审 4/4 后再编码。

1. **第二阶段：持久化与应用根节点。** 与 PEC 及其他认领方协调后，在 studio_desktop_shell_app.dart 注入同一存储，设置根 MaterialApp 的 locale、supportedLocales、localizationsDelegates；补齐首页上的设置中心、Agent 和场景路由；通过宿主偏好端口保存语言，Web 使用对应浏览器存储；增加「跟随系统」选项。
2. **第三阶段：检查器与预览控件。** 基础、动效、调色检查器及预览监视器；等待滑块撤销和 PEC 文案改动合入。
3. **第四阶段：导出与后台任务。** 导出栏、渲染队列、交付检查、任务中心和用户可读错误信息。
4. **第五阶段：素材库与模板。** MediaBinPanel、预制资源、模板画廊、离线重连和归档面板。
5. **第六阶段：音频、字幕与跨端面板。** 由对应协作方按各自文件分工接入；不因界面语言改变字幕原文。
6. **第七阶段：设置、Agent 与收尾审计。** 清理剩余硬编码，加入硬编码文案检查和母语审校；待用户恢复六端全量测试后再做全量验收。

## 10. 范围边界与诚实说明

- 本刀只翻译第 6 节列出的首页主导航、首页创建与草稿操作、主工作台工具栏、主要面板导航、窄屏底栏和布局条。**不代表全站多语言完成**。未列出的子面板、模板画廊内部、媒体工具栏、专业时间线内部工具栏和首页诊断标记仍可能显示原文。
- 保留首页现有诊断标记 code-layer creation hub / desktop shell，不改变任何能力或验收声明。
- 不实现跨重启持久化、云端同步或系统语言自动识别；不翻译用户工程内容。
- 不改预览、导出、音频 DSP、字幕、工程数据或撤销算法。M47 可独立推进，本刀不新增颜色令牌。
- 回滚时撤销本切片提交即可恢复原界面，无数据迁移。

## 附录 A：五语种新增文案

| Key | zh-Hans | en | ja | es | ar |
| --- | --- | --- | --- | --- | --- |
| hub.create | 创作 | Create | 作成 | Crear | إنشاء |
| hub.drafts | 草稿 | Drafts | 下書き | Borradores | المسودات |
| hub.templates | 模板 | Templates | テンプレート | Plantillas | القوالب |
| hub.quickTools | 快捷工具 | Quick tools | クイックツール | Herramientas rápidas | أدوات سريعة |
| hub.handoff | 跨端协作接力 | Continue on another device | 他のデバイスで続ける | Continuar en otro dispositivo | المتابعة على جهاز آخر |
| hub.scenesCollapse | 收起场景向导 | Hide scene guides | シーンガイドを閉じる | Ocultar guías de escenas | إخفاء أدلة المشاهد |
| hub.scenesExpand | 展开场景向导 | Show scene guides | シーンガイドを表示 | Mostrar guías de escenas | عرض أدلة المشاهد |
| hub.myDrafts | 我的草稿箱 | My drafts | マイ下書き | Mis borradores | مسوداتي |
| hub.newDraft | 新建草稿 | New draft | 新規下書き | Nuevo borrador | مسودة جديدة |
| hub.searchDrafts | 搜索草稿 | Search drafts | 下書きを検索 | Buscar borradores | البحث في المسودات |
| hub.emptyDrafts | 草稿箱是空的 | No drafts yet | 下書きはまだありません | Aún no hay borradores | لا توجد مسودات بعد |
| hub.noMatchingDrafts | 没有匹配的草稿 | No matching drafts | 一致する下書きがありません | No hay borradores coincidentes | لا توجد مسودات مطابقة |
| hub.newVideo | 新建视频工程 | New video project | 新規動画プロジェクト | Nuevo proyecto de vídeo | مشروع فيديو جديد |
| hub.draftMenu | 草稿菜单 | Draft options | 下書きメニュー | Opciones del borrador | خيارات المسودة |
| hub.open | 打开 | Open | 開く | Abrir | فتح |
| hub.rename | 重命名 | Rename | 名前を変更 | Cambiar nombre | إعادة تسمية |
| hub.duplicate | 复制 | Duplicate | 複製 | Duplicar | تكرار |
| hub.delete | 删除 | Delete | 削除 | Eliminar | حذف |
| hub.renameDraft | 重命名草稿 | Rename draft | 下書きの名前を変更 | Cambiar nombre del borrador | إعادة تسمية المسودة |
| hub.renameHint | 输入新草稿名称 | Enter a new draft name | 新しい下書き名を入力 | Introduce el nuevo nombre | أدخل اسم المسودة الجديد |
| hub.deleteConfirm | 确定删除「{title}」？ | Delete “{title}”? | 「{title}」を削除しますか？ | ¿Eliminar «{title}»? | هل تريد حذف «{title}»؟ |
| common.confirm | 确定 | OK | OK | Aceptar | موافق |
| common.cancel | 取消 | Cancel | キャンセル | Cancelar | إلغاء |
| common.close | 关闭 | Close | 閉じる | Cerrar | إغلاق |
| common.closeShortcuts | 关闭快捷键速查 | Close keyboard shortcuts | キーボードショートカットを閉じる | Cerrar atajos de teclado | إغلاق اختصارات لوحة المفاتيح |
| common.settings | 设置 | Settings | 設定 | Ajustes | الإعدادات |
| common.settingsCapabilities | 设置与能力 | Settings and capabilities | 設定と機能 | Ajustes y funciones | الإعدادات والميزات |
| language.label | 界面语言 | Interface language | 表示言語 | Idioma de la interfaz | لغة الواجهة |
| language.sessionNote | 本次运行内有效，部分面板仍在翻译中。 | Applies for this session. Some panels are not yet translated. | このセッション中のみ有効です。一部のパネルは翻訳中です。 | Se aplica a esta sesión. Algunos paneles aún no están traducidos. | يُطبَّق خلال هذه الجلسة. بعض اللوحات لم تُترجم بعد. |
| entry.newVideoProject | 开始创作（视频剪辑） | Start creating (video editing) | 作成を開始（動画編集） | Empezar a crear (edición de vídeo) | ابدأ الإنشاء (تحرير الفيديو) |
| entry.agentConversation | Agent 对话 | Assistant chat | アシスタントとの会話 | Chat con el asistente | محادثة المساعد |
| entry.aiScriptToFilm | AI 脚本成片 | AI script to video | AI台本から動画 | De guion a vídeo con IA | من النص إلى الفيديو بالذكاء الاصطناعي |
| entry.imageEditErase | 图像编辑与擦除 | Image editing and erasing | 画像編集と消去 | Edición y borrado de imágenes | تحرير الصور والمسح |
| entry.castCrew | 剧组 | Film crew | 撮影クルー | Equipo de rodaje | فريق التصوير |
| entry.murderMystery | 剧本杀 | Murder mystery | マーダーミステリー | Misterio de asesinato | لغز جريمة |
| entry.crewPlay | 剧组 | Film crew | 撮影クルー | Equipo de rodaje | فريق التصوير |
| entry.mysteryPlay | 剧本杀 | Murder mystery | マーダーミステリー | Misterio de asesinato | لغز جريمة |
| entry.sceneMarketing | 营销推广 | Marketing | マーケティング | Marketing | التسويق |
| entry.sceneDisplay | 产品展示 | Product showcase | 製品紹介 | Presentación de productos | عرض المنتجات |
| entry.sceneStory | 故事短片 | Short story | ストーリー短編 | Cortometraje narrativo | قصة قصيرة |
| entry.sceneScript | 脚本创作 | Script writing | 台本作成 | Escritura de guiones | كتابة السيناريو |
| entry.toolCaptions | 智能字幕 | Smart captions | スマート字幕 | Subtítulos inteligentes | ترجمة ذكية |
| entry.toolAudio | 音频分离与响度 | Audio separation and loudness | 音声分離とラウドネス | Separación de audio y sonoridad | فصل الصوت ومستوى الجهارة |
| entry.toolErase | 抠图与局部擦除 | Cutout and local erase | 切り抜きと部分消去 | Recorte y borrado local | عزل العناصر والمسح الموضعي |
| entry.toolHdr | 画质 / HDR 色彩 | Image quality / HDR color | 画質 / HDR カラー | Calidad de imagen / color HDR | جودة الصورة / ألوان HDR |
| entry.toolPreview3d | 3D 预览 | 3D preview | 3Dプレビュー | Vista previa 3D | معاينة ثلاثية الأبعاد |
| entry.toolCharacters | 人物 | Characters | キャラクター | Personajes | الشخصيات |
| entry.toolTemplates | 模板玩法 | Templates | テンプレート | Plantillas | القوالب |
| entry.aiExecution | AI 执行工作台 | AI execution workbench | AI実行ワークベンチ | Área de ejecución de IA | مساحة تنفيذ الذكاء الاصطناعي |
| entry.audioLoudness | 音频响度与限幅 | Audio loudness and limiting | ラウドネスとリミッター | Sonoridad y limitación de audio | جهارة الصوت والحد منها |
| entry.hdrColor | HDR 色彩 | HDR color | HDR カラー | Color HDR | ألوان HDR |
| entry.preview3d | 3D 预览 | 3D preview | 3Dプレビュー | Vista previa 3D | معاينة ثلاثية الأبعاد |
| entry.qaErase | QA 与局部擦除 | Review and local erase | 確認と部分消去 | Revisión y borrado local | المراجعة والمسح الموضعي |
| entry.collabConflict | 跨端协作冲突 | Collaboration conflicts | 共同作業の競合 | Conflictos de colaboración | تعارضات التعاون |
| wb.back | 返回创作首页 | Back to home | ホームに戻る | Volver al inicio | العودة إلى الرئيسية |
| wb.untitled | 未命名工程 | Untitled project | 名称未設定のプロジェクト | Proyecto sin título | مشروع بلا عنوان |
| wb.titleHint | 工程标题 | Project title | プロジェクト名 | Título del proyecto | عنوان المشروع |
| wb.interchange | 工程互通 | Project interchange | プロジェクト交換 | Intercambio de proyectos | تبادل المشاريع |
| wb.renderQueue | 渲染队列 | Render queue | レンダーキュー | Cola de renderizado | قائمة العرض |
| wb.review | 审片与快照 | Review and snapshots | レビューとスナップショット | Revisión e instantáneas | المراجعة واللقطات |
| wb.history | 历史 {count} | History {count} | 履歴 {count} | Historial {count} | السجل {count} |
| wb.historyTooltip | 编辑历史（{count}） | Edit history ({count}) | 編集履歴（{count}） | Historial de edición ({count}) | سجل التحرير ({count}) |
| wb.historySemantics | 编辑历史（可撤销 {count} 步） | Edit history ({count} undo steps) | 編集履歴（元に戻せる操作：{count}） | Historial de edición ({count} pasos para deshacer) | سجل التحرير (خطوات التراجع المتاحة: {count}) |
| wb.moreTools | 更多专业工具 | More professional tools | その他のプロツール | Más herramientas profesionales | المزيد من الأدوات الاحترافية |
| wb.shortcuts | 快捷键速查 | Keyboard shortcuts | キーボードショートカット | Atajos de teclado | اختصارات لوحة المفاتيح |
| wb.layout | 工作区布局 | Workspace layout | ワークスペースレイアウト | Diseño del espacio de trabajo | تخطيط مساحة العمل |
| wb.preview | 预览 | Preview | プレビュー | Vista previa | معاينة |
| wb.media | 素材 | Media | 素材 | Medios | الوسائط |
| wb.inspector | 检查器 | Inspector | インスペクター | Inspector | المفتش |
| wb.presets | 预制 | Presets | プリセット | Ajustes preestablecidos | الإعدادات المسبقة |
| wb.mediaBin | 素材箱 | Media bin | メディアビン | Bandeja de medios | سلة الوسائط |
| wb.search | 搜索素材轨 / 时间线片段 | Search media tracks / timeline clips | 素材トラック / タイムラインクリップを検索 | Buscar pistas de medios / clips de la línea de tiempo | البحث في مسارات الوسائط / مقاطع المخطط الزمني |
| wb.noMatch | 无匹配 | No matches | 一致なし | Sin coincidencias | لا توجد نتائج |
| wb.insert | 插入素材片段 | Insert media clip | 素材クリップを挿入 | Insertar clip | إدراج مقطع وسائط |
| wb.overwrite | 覆盖素材片段 | Overwrite with media clip | 素材クリップで上書き | Sobrescribir con clip | الكتابة فوق مقطع وسائط |
| wb.transformHandles | 画布变换手柄 | Canvas transform handles | キャンバス変形ハンドル | Controles de transformación del lienzo | مقابض تحويل اللوحة |
| wb.mountedTemplate | 已挂载模板：{name} | Applied template: {name} | 適用中のテンプレート：{name} | Plantilla aplicada: {name} | القالب المطبق: {name} |
| wb.frameBack | 上一帧 | Previous frame | 前のフレーム | Fotograma anterior | الإطار السابق |
| wb.frameForward | 下一帧 | Next frame | 次のフレーム | Fotograma siguiente | الإطار التالي |
| wb.markIn | 入点 {value} | In {value} | イン点 {value} | Entrada {value} | بداية {value} |
| wb.markOut | 出点 {value} | Out {value} | アウト点 {value} | Salida {value} | نهاية {value} |
| wb.closeCaptions | 关闭智能字幕栏 | Close smart captions panel | スマート字幕パネルを閉じる | Cerrar panel de subtítulos inteligentes | إغلاق لوحة الترجمة الذكية |
| wb.captionDescription | 实时字幕检视与导出诊断（不映射 qaErase，非 ASR 自动覆盖） | Live caption review and export diagnostics (does not map to qaErase or automatically overwrite with ASR) | 字幕のリアルタイム確認と書き出し診断（qaErase には対応付けず、ASR による自動上書きは行いません） | Revisión de subtítulos y diagnóstico de exportación (sin asignación a qaErase ni sobrescritura automática por ASR) | فحص الترجمة المباشر وتشخيص التصدير (دون ربط بـ qaErase أو استبدال تلقائي بالتعرف على الكلام) |
| wb.timelinePrefabs | 时间线预制：{names} | Timeline presets: {names} | タイムラインのプリセット：{names} | Ajustes de la línea de tiempo: {names} | إعدادات المخطط الزمني: {names} |
| tab.basic | 基础 | Basic | 基本 | Básico | أساسي |
| tab.motion | 动效 | Animation | アニメーション | Animación | الحركة |
| tab.color | 调色 | Color | カラー | Color | الألوان |
| tab.audioMix | 混音 | Audio mix | ミキサー | Mezcla de audio | مزج الصوت |
| tab.captions | 动态字幕 | Animated captions | アニメーション字幕 | Subtítulos animados | ترجمة متحركة |
| tab.brand | 品牌 | Brand | ブランド | Marca | العلامة التجارية |
| compact.edit | 剪辑 | Edit | 編集 | Editar | تحرير |
| compact.audio | 音频 | Audio | オーディオ | Audio | الصوت |
| compact.text | 文字 | Text | テキスト | Texto | نص |
| compact.sticker | 贴纸 | Stickers | ステッカー | Adhesivos | ملصقات |
| compact.effects | 特效 | Effects | エフェクト | Efectos | تأثيرات |
| compact.transitions | 转场 | Transitions | トランジション | Transiciones | انتقالات |
| compact.inspectorCategory | 检查器 · {category} | Inspector · {category} | インスペクター · {category} | Inspector · {category} | المفتش · {category} |
| compact.closeInspector | 收起检查器 | Collapse inspector | インスペクターを閉じる | Contraer inspector | طي المفتش |
| layout.builtin | {name}（内置） | {name} (built-in) | {name}（標準） | {name} (integrado) | {name} (مدمج) |
| layout.nameHint | 布局名称 | Layout name | レイアウト名 | Nombre del diseño | اسم التخطيط |
| layout.save | 保存当前布局 | Save current layout | 現在のレイアウトを保存 | Guardar diseño actual | حفظ التخطيط الحالي |
| layout.delete | 删除所选自定义布局 | Delete selected custom layout | 選択したカスタムレイアウトを削除 | Eliminar diseño personalizado seleccionado | حذف التخطيط المخصص المحدد |
| layout.reset | 恢复默认布局 | Restore default layout | 既定のレイアウトに戻す | Restaurar diseño predeterminado | استعادة التخطيط الافتراضي |
| layout.expandLeft | 展开左栏 | Expand media panel | メディアパネルを展開 | Expandir panel de medios | توسيع لوحة الوسائط |
| layout.collapseLeft | 折叠左栏 | Collapse media panel | メディアパネルを折りたたむ | Contraer panel de medios | طي لوحة الوسائط |
| layout.expandRight | 展开右栏 | Expand inspector panel | インスペクターを展開 | Expandir inspector | توسيع لوحة المفتش |
| layout.collapseRight | 折叠右栏 | Collapse inspector panel | インスペクターを折りたたむ | Contraer inspector | طي لوحة المفتش |
| layout.close | 收起布局条 | Close layout bar | レイアウトバーを閉じる | Cerrar barra de diseño | إغلاق شريط التخطيط |
| layout.overwriteAsk | 已存在同名布局「{name}」，确认覆盖？ | A layout named “{name}” already exists. Overwrite it? | 同名のレイアウト「{name}」があります。上書きしますか？ | Ya existe un diseño llamado «{name}». ¿Sobrescribirlo? | يوجد تخطيط باسم «{name}». هل تريد استبداله؟ |
| layout.overwrite | 确认覆盖 | Overwrite | 上書きする | Sobrescribir | تأكيد الاستبدال |

## 10. R2 审批、实现与验证记录

- R1 审批：规划提交 `7cc59a3f` 获得字幕导出、音频、跨端、美术设计 **4/4** 通过。
- 纯 RED：修改任何实现文件之前，新增测试 T1–T5 可正常编译运行，5 项均因找不到语言按钮而断言失败；`I18N_PURE_RED_EXIT_CODE=1`。此前首次未解析依赖及测试引用了不存在的会话字段导致的运行错误不计入纯 RED。
- 分析：`packages/studio_i18n_a11y` 中 `dart analyze lib` → **No issues found!**。`packages/studio_i18n_a11y` 全包分析曾报告既有无关测试 `test/commercial_distinct_i18n_a11y_api_linux_test.dart` 的未使用 import，该文件不在本切片 8 文件边界内，未修改。`studio_editor_ui` 中对全部 7 个新增/修改 Dart 文件执行 `flutter analyze --no-pub` → **No issues found!**。
- 串行测试（每个文件单独执行，`--concurrency=1`）：

| 测试文件 | 结果 |
| --- | --- |
| studio_i18n_a11y/test/catalog_locale_a11y_test.dart（dart test） | 8/8 |
| test/i18n_main_workbench_wiring_20261231_test.dart | 6/6 |
| test/workbench/creation_hub/creation_hub_and_workbench_test.dart | 13/13 |
| test/creation_hub_m41_20261231_test.dart | 5/5 |
| test/compact_bottom_category_bar_x1_20261225_test.dart | 4/4 |
| test/desktop_workbench_shell_transport_m9_20261225_test.dart | 5/5 |
| test/locale_accessibility_panel_test.dart | 5/5 |
| test/group_a_undo_history_panel_20261231_test.dart | 6/6 |

- 合计：`studio_editor_ui` 44/44，连同 `studio_i18n_a11y` 共 52/52 通过。新增实现内容的静态红线扫描无输出。
- 验证范围仅为云端 Linux 静态检查与串行测试；不宣称跨重启持久化、物理真机、六端验收或其他总清单条目通过。

## 修改记录

| 版本 | 日期（UTC+8） | 修改内容 | 原因 |
| --- | --- | --- | --- |
| R1 | 2026-12-31 | 新建纯规划：核实五语种现有接入情况，确定创作首页与主工作台共享语言存储、RTL 与时间线 LTR、8 文件边界、避让清单、T1–T6 和后续阶段 | 用户 2026-12-31 将全站多语言接入纳入 Studio 总清单 |
| R2 | 2026-12-31 | 补录 R1 的 4/4 审批、纯 RED 退出码、分析结果、串行测试通过数及实现完成状态 | 按已批准的 R1 完成五语种与 RTL 接线，提交代码复审 |
