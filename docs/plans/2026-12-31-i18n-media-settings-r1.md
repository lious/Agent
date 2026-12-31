# 全站多语言接入第二刀：素材箱、视频素材管理与设置中心五语种及 RTL（R1）

> **For agentic workers:** 4/4 审核通过后使用 superpowers:using-git-worktrees、superpowers:executing-plans 和 superpowers:test-driven-development。本提交仅为规划。

**Goal:** 用户切换英语、简体中文、日语、西班牙语或阿拉伯语后，从创作首页或主工作台进入素材箱、视频素材与代理管理、设置中心时，看到与第一刀一致的语言和方向。

**Architecture:** 新增独立的 media/settings 五语种目录并接入第一刀的 WorkbenchCatalog；三个现有界面文件复用 WorkbenchLocaleStore 和 M47 EditingBayPalette。面板优先继承祖先语言作用域，在首页独立设置覆盖层中绑定同一共享存储，不修改应用根节点。

**Tech Stack:** Dart ^3.14.0、Flutter、package:material_ui/material_ui.dart、package:studio_i18n_a11y、flutter_test。

- 日期：2026-12-31（Asia/Shanghai，UTC+8）；负责：@啾啾
- 分支：jiujiu/i18n-slice2-20261231
- 基线：26a338b75a9e9c2e48b004c1d38f508255fa5773（包含第一刀 f6ec5ff4、本地已合入的 A37/C39，以及远端 1fc876a753156f8f36401ce67115367a0cad6714）
- 状态：R1 待字幕导出、音频、跨端、美术设计 4/4 审查。审查前不编码。不合入 main。

## Global Constraints

- 遵循 docs/studio/DEVELOPMENT-PROCESS.md：规划设计（brainstorming、writing-plans）→ 审核优化（requesting-code-review、receiving-code-review）→ 编码（using-git-worktrees、test-driven-development、subagent-driven-development、executing-plans）→ 测试（verification-before-completion、systematic-debugging）。发现规划缺口先修订并重审。
- UI 使用 package:material_ui/material_ui.dart；禁止 package:flutter/material.dart、dart:io、dart:ffi、dart:isolate、dart:html、弹窗、硬编码 Color(0x...)、DateTime.now、Timer.。不把字幕或标记烧进预览或 MP4；不改 schema。
- 颜色使用 M47 EditingBayPalette.of(context)；新增控件热区 ≥48×48 dp。零新增依赖，不改 pubspec.yaml、编辑命令、撤销算法或媒体渲染。Web 降低优先级，但保持可编译。

## 1. Studio 总清单

### 组 A（2026-12-18）
1. Undo/Redo。
2. Agent 时间线路由。
3. 跨端工程互通与归档。
4. 后台任务中心。
5. 全量测试：继续暂停，待其他功能与 UI 工作完成后恢复。

### 组 B
1. 时间线预览与导出一致性（PEC）。
2. 美术设计与商业化 UI 工作台。
3. 音频/字幕/跨端三条专项线收口。
4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条互不相同、真实点击、输入和面板切换的完整链路用例，按平台分别设计与断言；继续暂停。

### 2026-12-31 商业化新增条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本文为第二刀。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 升级为可动态切换的 ThemeExtension/令牌层。

三组完整保留，互不替代。

## 2. 协作避让与认领

已拉取 origin/feat/studio-foundation-20261125，核对 docs/plans/HANDOFF.md 及 /workspace/studio-*-20261231 近期工作区。本刀认领下表 7 个文件；因本次只提交一个规划文档，由集成方在共享主线的 HANDOFF.md 补登记为「规划 R1 待审」，编码前再次核对。

| 避让对象 | 不修改的文件 |
| --- | --- |
| 另一账号 PEC，含最新混音曲线/分段变速 R2 1fc876a7 | professional_workbench_controller.dart、professional_workbench_panels.dart、motion_fx_inspector_panel.dart、s1_native_cpu_frame_source.dart、product_shell_program_audio_evaluator.dart、speed_curve.dart、audio_pipeline.dart、studio_workbench_monitor.dart、pro_timeline_editor.dart 及 PEC 测试；同时避开导出栏 export_rail_taskbar.dart |
| M48（ecdda727） | workbench_theme_switcher_panel.dart、prefab_shell_wiring.dart、workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart；只读使用 workbench_editing_bay_theme.dart |
| X40（357b59c7） | packages/studio_peer_io/lib/compute_live_failover_runner.dart 及其测试 |
| 组 A #4（66c57344） | effect_dependency_cascade.dart、professional_workbench_controller.dart、phase6_workbench_panels.dart 及其测试 |
| A37、C39 及音频/字幕后续 | audio_mixer_keyframes_strip.dart、audio_envelope_loudness_strip.dart、caption_batch_diagnostics_panel.dart、其他音频与字幕面板及其测试 |
| 共享热点与嵌套面板 | studio_desktop_shell_app.dart、desktop_workbench_shell.dart、creation_hub.dart、compact_workbench_drawer.dart、shell_panel_host.dart、workbench_session.dart、offline_media_relink_panel.dart、streaming_archive_panel.dart、professional_keymaps.dart、phase7_model_runtime_settings.dart、locale_accessibility_panel.dart、studio_workbench_inspector.dart、两个应用的 main.dart、barrel 文件、apps/studio_demo/analysis_options.yaml |

## 3. 现状与方案选择

**已完成：** 第一刀 docs/plans/2026-12-31-i18n-main-workbench-wiring-r1.md 已接入首页、主工作台和窄屏抽屉，包括「素材箱」标签。本刀不重做这些入口。

**仍有硬编码：**
- packages/studio_editor_ui/lib/media_bin_panel.dart：MediaProxyToolbar 与 MediaBinPanel 中的「导入媒体」「检测离线」「搜索素材」「媒体缓存」「生成代理」「插入时间线」等；筛选选项和素材类型直接显示枚举英文名。
- packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart：「登记视频素材」「挂接预览代理」「解绑预览代理」及反馈。
- packages/studio_editor_ui/lib/settings_capability_center.dart：设置导航七个入口仍调用未本地化的 featureEntryTitle；能力状态与原因仍为中文。首页打开的设置覆盖层位于 CreationHubScreen 的语言作用域之外。

**选择依据：** 素材导入、筛选代理、插入时间线是剪映和 Adobe Premiere 的第一个高频步骤；设置中心同时从首页和工作台进入。第一刀后续路线中的根节点持久化需要改共享热点，完整检查器位于 PEC 文件内，导出栏也与 PEC 相邻，因此先做这组无冲突面板，其余路线继续保留。

方案比较：
1. 直接扩展三个真实面板及统一目录（采用）：用户从现有入口即可看到变化。
2. 先改应用根节点并做持久化：覆盖面更大，但触及跨账号热点，留待协调后推进。
3. 新建独立的多语言演示面板：真实界面不变，不采用。

## 4. 精确文件边界（共 7 个文件）

| # | 操作 | 文件 | 职责 |
| --- | --- | --- | --- |
| 1 | 提交 | docs/plans/2026-12-31-i18n-media-settings-r1.md | 本规划及审核修改记录 |
| 2 | 新增 | packages/studio_i18n_a11y/lib/src/media_settings_catalog.dart | 第二刀五语种目录与固定诊断文案映射 |
| 3 | 修改 | packages/studio_i18n_a11y/lib/src/workbench_catalog.dart | 将新目录并入既有查找、键集合和插值 |
| 4 | 修改 | packages/studio_editor_ui/lib/media_bin_panel.dart | MediaProxyToolbar、MediaBinPanel 文案、方向和动态主题 |
| 5 | 修改 | packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart | 视频素材登记、代理挂接与解绑的文案、方向和动态主题 |
| 6 | 修改 | packages/studio_editor_ui/lib/settings_capability_center.dart | 首页及工作台设置中心、页内语言切换、能力表、动态主题 |
| 7 | 新增 | packages/studio_editor_ui/test/i18n_media_settings_20261231_test.dart | T1–T8 真实交互测试 |

列表外文件不改。既有回归若因本切片失败，先用 systematic-debugging 分析；确需修改列表外文件时，先补规划并重审。

## 5. 交互与技术设计

### 5.1 剪映与 Adobe 交互对齐
- 对齐剪映的即时切换，以及 Adobe Premiere/After Effects 在偏好设置中管理界面语言的习惯：保留第一刀已有语言入口，并在设置中心顶部增加页内「界面语言」按钮 settings-language-toggle。点击展开或收起现有 WorkbenchLanguagePickerBar，五个选项使用各自自称；选择后立即生效。Esc 收起并把焦点还给该按钮。选择条最大高度为 144 dp，短视口不超过 96 dp，内部可滚动。
- 素材流程保持：导入 → 搜索和筛选 → 选择原片或代理 → 插入时间线。音频仍插入 A1，视频插入 V1。切换语言不触发导入、代理生成、缓存清理、检测或插入。
- 切换时保留搜索词、标签筛选、类型和状态筛选、展开状态、滚动位置、待确认的路径输入、素材选中项和设置当前分区。不使用随语言变化的 Key，不写工程、不增加撤销记录，不改变播放头或当前时间线选区。
- 现有筛选和代理下拉控件保持原样，只翻译选项显示；不新增弹窗或下拉菜单。导入和重连继续使用现有页内路径卡片。

### 5.2 作用域与回退
1. MediaProxyToolbar、MediaBinPanel、ProjectAssetLifecycleStrip、SettingsCapabilityCenter 和 ProfessionalCapabilityNegotiationTable 分别检查 WorkbenchLocaleScope.maybeOf(context)：存在祖先作用域时继承其存储；不存在时用 WorkbenchLocaleHost(store: WorkbenchLocaleStore.shared, ...) 包裹。已有作用域时不重复嵌套。独立挂载的 ProfessionalCapabilityNegotiationTable 同样适用。
2. 原 build 主体改为接收 Builder 提供的 context，使所有翻译和颜色读取都发生在作用域之下。SettingsCapabilityCenter 的 _buildNavList()、_buildBody() 增加 BuildContext 参数，只修改本文件内的调用。
3. 面板不新增 attach/detach，不销毁共享存储；首页设置覆盖层与工作台共用同一存储。测试前后重置 WorkbenchLocaleStore.shared。
4. 删除阻碍语言更新的 const 文案包装，保留稳定的控件 Key 和回调。独立挂载且共享存储为默认简体中文时，保持原有中文显示。

### 5.3 可扩展目录
- 新增纯 Dart final class MediaSettingsCatalog，提供 static const Map<StudioUiLocale, Map<String, String>> tables，以及 static const Map<String, String> fixedTextKeys（固定显示文本 → 翻译键）。
- 将 MediaSettingsCatalog.tables 各语言表定义为独立常量 MediaSettingsCatalog.en、zhHans、ja、es、ar，并汇总到 tables。WorkbenchCatalog.tables 的五个语言映射末尾分别添加 ...MediaSettingsCatalog.en 等常量展开。这样既有查找、单次插值、keysFor，以及直接读取 WorkbenchCatalog.tables 的 workbenchFeatureTitle 和第一刀测试，都能看到新增词条，无需修改 workbench_locale.dart。
- 前缀使用 media.*、mediaAssets.*、settings.*、capability.*；七个设置入口使用 entry.<enum name>，以便复用 workbenchFeatureTitle。新键不得与 WorkbenchCatalog 或 MessageCatalog 已有键重复。
- 复用 wb.mediaBin、common.cancel、common.close、common.confirm、common.settingsCapabilities、language.label。简体中文保持现有表述；其他语言使用附录的自然术语。
- 后续面板可继续以命名空间增加独立目录，无需改动根节点。

### 5.4 各面板范围
- **素材工具栏：** 打开素材箱、全局代理模式、代理不可用提示、离线媒体提示。
- **素材箱：** 数量与离线状态、导入、未收纳提示、收纳工程素材、检测离线、类型和状态筛选、搜索与标签输入、适配器不可用说明、处理中、页内导入/重连卡片、媒体缓存全部控件与进度、素材条目类型、在线/离线、代理状态、跟随全局、生成代理、重新链接和插入时间线。
- MediaBinType 的 video/audio/image/prefab、MediaBinStatus 的 online/offline/proxy、ProxyStatus 的 none/generating/ready/failed、ProxyMode 的 original/half/quarter 仅在显示时映射为翻译。dropdown value 和筛选条件仍传原枚举。保留公开的 proxyLabel(ProxyMode)，在文件内新增私有显示函数，避免改变外部返回值。
- 页内路径卡片把 _pendingPathTitle 改为保存操作类型和原始素材名，渲染时生成「导入媒体」或「重新链接 {name}」；取消、确认及清空输入的时机不变。保留现有素材条目的语义结构，仅将其中面向用户的固定说明替换为翻译。
- **视频素材管理：** 登记数量、代理数量、展开区、空状态、禁用原因、登记视频素材、挂接和解绑预览代理、成功与失败反馈。素材 ID 原样显示。
- **设置中心：** 标题、关闭提示、草稿存储位置、Web 说明、本地模型与硬件说明、快捷键与能力表入口、全部七个设置入口，以及 ProfessionalCapabilityNegotiationTable 的平台、当前平台标记、能力名称、四种状态和原因。draftStorageLabel 与 capability reason 保持原数据，只在显示层映射。
- 设置能力表继续显示原有 available/degraded/unavailable/unverified 含义，不把「未验证」翻译成「可用」。

### 5.5 异步与外部消息
- 三个文件各自为本地固定反馈保存翻译键和参数，构建时渲染；缓存清理进行中或取消后切换语言，当前提示随之更新。
- 宿主或服务返回的字符串（message、result.message、outcome.message、capabilityNote）在显示时先精确匹配 fixedTextKeys。能力表的两种已知组合文本（硬件编码未启用后缀、按系统名称生成的待实测说明）按完整模板拆分并重新渲染。不得对任意文本做子串替换。
- 未匹配的外部反馈：简体中文保持原样；其他语言显示本地化的通用状态（完成、失败或诊断信息），随后将原始详情放入 Unicode 隔离符。原始详情可能仍是服务返回的语言，作为明确的遗留边界记录，不丢弃错误信息。
- 后台任务元数据 titleZh、工程数据、素材名、文件路径、标签值、草稿名、字幕和标记均不翻译。用户内容即使包含 {name} 也原样显示。

### 5.6 五语种与 RTL
| 语言 | 界面方向 | 细节 |
| --- | --- | --- |
| en | LTR | 使用 Media bin、Import media、Proxy、Relink、Insert into timeline 等剪辑术语 |
| zh-Hans | LTR | 默认语言，保留现有中文 |
| ja | LTR | 统一使用メディアビン、プロキシ、再リンク；避免按空格拆分日文 |
| es | LTR | 预留约 30% 的文本长度增长，操作区使用 Wrap，标签最多两行后仍可通过 Tooltip 查看完整文字 |
| ar | RTL | 遵循现有 chromeDirection 和旧面板的 RTL 预览设置 |

- 阿拉伯语下面板标题、素材缩略信息和设置导航位于起始侧（右），操作按钮按 Wrap 起始侧排列；宽屏设置导航从左侧移到右侧。将本范围内 EdgeInsets.only(left/right)、Alignment.centerLeft/centerRight、Positioned(left/right) 改为对应 Directional API。仅返回类图标镜像；播放、关闭、搜索图标不镜像。
- 媒体缓存展开箭头由文本字符改为随状态变化的展开/收起图标，保留原切换行为。
- 路径和 URI 输入框固定 TextDirection.ltr，翻译后的标签仍随界面语言；时间码、分辨率、MB、帧率和 A1/V1 轨道编号保持 LTR。缩略图、预览画面、时间线和插入顺序不镜像。搜索框允许用户输入任意文字，使用默认文本方向。
- 阿拉伯语动态参数沿用 WorkbenchCatalog 的 U+2068…U+2069 隔离。五语种计数统一写成「标签: 数值」，避免英语、西班牙语和阿拉伯语的复数拼接错误。数值沿用十进制 ASCII 数字。
- 标签输入仍按现有 ASCII 逗号分隔，各语言标签明确标出逗号字符，不改变过滤规则。
- 搜索只匹配原素材名、ID 和标签，切换语言不重置或改写搜索条件。

### 5.7 动态主题
三个 UI 文件中读取 EditingBayTokens 颜色的位置改为当前构建 context 的 EditingBayPalette.of(context)，对应 canvas、surface、surfaceRaised、hairline、accent、onAccent、textPrimary、textSecondary、statusOk、statusWarn、statusError、statusInfo、focusRing、disabled。使用 Color(palette.<field>) 或现有颜色 getter；辅助函数接收 BuildContext 或 palette。间距、圆角和最小热区继续使用 EditingBayTokens。默认深色外观与第一刀一致。

## 6. 平台差异

| 平台 | 行为与验证 |
| --- | --- |
| Linux | 1440×900 三栏工作台；鼠标操作素材工具栏、素材箱和设置。云端 Linux 为主验证环境。 |
| Windows | 1440×900 桌面布局；路径输入允许 Windows 路径并以 LTR 显示。用组件测试模拟，不宣称真机。 |
| macOS | 1440×900 桌面布局；能力表保留 macOS 真机未验证说明。用组件测试模拟。 |
| iOS | 320×740 窄屏，先点底部素材标签进入素材箱；设置保持小于 600 dp 时的上下布局。使用触控点击。 |
| Android | 390×844 竖屏和 844×390 横屏；横屏素材工具栏隐藏时，从其他工作台标签切换语言，保留原有统一滚动。 |
| Web | 按宽度使用桌面或窄屏布局；浏览器草稿和本地能力不可用说明使用对应翻译。降低优先级，仅检查 Web-safe 和做组件模拟。 |

## 7. TDD 实施步骤

### Task 1：RED
- [ ] 编写 packages/studio_editor_ui/test/i18n_media_settings_20261231_test.dart。复现第一刀 i18n_main_workbench_wiring_20261231_test.dart 的 StudioDesktopShellApp 挂载方式，以及 media_bin_panel_m40_20261227_test.dart 的 _sampleEntry 素材夹具。每次前后重置共享语言存储。
- [ ] 运行 packages/studio_editor_ui 下的 flutter test --no-pub --concurrency=1 test/i18n_media_settings_20261231_test.dart，确认因界面仍显示原语言而失败，记录失败输出。测试通过真实界面文字断言，避免只因缺少新 API 而编译失败。

### Task 2：目录 GREEN
- [ ] 新建 media_settings_catalog.dart，录入第 5.4 节全部显示文案的五种翻译及固定文本映射；扩展 workbench_catalog.dart 的查找接口。核对键集合和占位符一致。

### Task 3：素材界面 GREEN
- [ ] 接入 media_bin_panel.dart 和 project_asset_lifecycle_controls.dart，迁移本文件的显示文案、异步反馈、方向布局和动态颜色。运行 T2–T5。

### Task 4：设置中心 GREEN
- [ ] 接入 settings_capability_center.dart，增加页内语言切换，翻译导航和能力表。运行全部 T1–T8。

### Task 5：验证与送审
- [ ] 执行第 8 节命令，按实际结果补充本文验证记录；提交后送 4/4 代码复审。未经复审不合入。

## 8. 真实交互测试与验证

每个用例串起数据、操作和界面响应，不以参数循环扩充用例数量。集成用例通过 StudioDesktopShellApp 挂载并点击创作首页或工作台的真实语言按钮。

1. **T1 首页连续切换：** 首页点 creation-hub-language-toggle 选择 English，查看 MediaProxyToolbar；打开创作首页设置，确认独立设置覆盖层为英语，七个入口可见；在设置内切换日本語，关闭设置，再打开草稿进入工作台，确认素材箱和设置仍为日语。
2. **T2 导入与插入：** 在工作台打开 media-bin-tab，点击 media-bin-import，在 media-path-field 输入 file:///clips/v2.mp4；切换西班牙语，确认路径和页内卡片保留；确认导入成功。点击该素材的插入时间线，断言同一 session 中生成原名片段，撤销一次移除该片段。
3. **T3 搜索与筛选：** 准备中文名、阿拉伯语名和离线素材；输入搜索词和标签，选择视频及离线筛选，切换日语。断言可见素材集合、输入内容和筛选枚举不变，筛选显示变为日语。
4. **T4 代理与重连：** 通过全局代理下拉选择半分辨率代理，点击生成代理；对离线素材点击 Relink，输入路径后切换阿拉伯语，断言重连标题使用新语言且素材名不变；点击取消，断言素材不变。
5. **T5 缓存与视频素材管理：** 使用可控 Completer 的缓存和宿主夹具，展开缓存并启动清理，切换英语后完成任务；展开视频素材管理，分别点击登记、挂接和解绑代理，断言反馈随语言更新，切换语言本身不新增回调调用。未注入宿主时点击登记，显示本地化的不可用说明。
6. **T6 设置能力与同步：** 工作台打开设置，点击能力表、快捷键方案和多语言入口；在 LocaleAccessibilityPanel 中切换语言，断言设置标题和导航同步。切换到各平台 profile，断言未验证和不可用状态保持原含义。
7. **T7 阿拉伯语与窄屏：** 分别在测试内操作桌面、320 dp iOS、390 dp Android 和 844×390 Android 布局，选择 العربية。断言设置导航位于右侧、路径输入为 LTR、时间线为 LTR；插入同一素材到 A1 或 V1；无 RenderFlex overflow，新增语言按钮 ≥48×48 dp。
8. **T8 动态皮肤：** 挂载 EditingBay 主题，依次切到深色、浅色、高对比度及不同强调色，并切换西班牙语；点击素材箱和设置，断言素材面板、视频素材管理区和能力状态读取当前 palette，语言和编辑状态不变。

回归与命令：
- packages/studio_i18n_a11y：dart analyze lib；dart test test/catalog_locale_a11y_test.dart。
- packages/studio_editor_ui：flutter analyze --no-pub lib/media_bin_panel.dart lib/project_asset_lifecycle_controls.dart lib/settings_capability_center.dart test/i18n_media_settings_20261231_test.dart
- 同目录 flutter test --no-pub --concurrency=1 test/i18n_media_settings_20261231_test.dart test/i18n_main_workbench_wiring_20261231_test.dart test/media_bin_panel_m40_20261227_test.dart test/media_bin_asset_lifecycle_m6_20261225_test.dart test/project_asset_lifecycle_controls_m42_20261231_test.dart test/capability_d8_workspace_interaction_20261228_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart
- 预期分析无问题、定向测试全部通过。检查 git diff 仅含第 4 节文件，并扫描新增行中的禁用导入、Color(0x...)、DateTime.now、Timer. 和弹窗调用。若 Flutter 自动改写 analysis_options.yaml，只还原本次测试造成的该文件变化。
- 这些是本切片定向测试，不恢复暂停中的全量测试。

## 9. 后续路线与验收范围

后续仍按独立切片规划并送审：应用根节点、持久化与跟随系统；基础/动效/调色检查器和预览；导出与后台任务；预制资源和模板；离线重连与归档；音频、字幕和跨端面板；设置中心内部的模型设置、快捷键和各设置子面板；剩余外部诊断文案及母语审校。不得把本刀称为全站多语言完成。

本刀不实现跨重启持久化或系统语言监听。仅在云端 Linux 编写和规划验证；不宣称真机、云草稿同步、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭或直接 RTC 可用。回滚本切片提交即可，无数据迁移。

## 附录：核心五语种术语

下表确定统一术语；第 5.4 节其余静态文案在实现时按同一术语补齐五种完整翻译，缺少任一语言不得送审。

| 键 | en | zh-Hans | ja | es | ar |
| --- | --- | --- | --- | --- | --- |
| media.import | Import media | 导入媒体 | メディアを読み込む | Importar medios | استيراد الوسائط |
| media.search | Search media | 搜索素材 | メディアを検索 | Buscar medios | البحث عن الوسائط |
| media.detectOffline | Detect offline media | 检测离线 | オフラインを検出 | Detectar medios sin conexión | اكتشاف الوسائط غير المتصلة |
| media.collect | Collect project media | 收纳工程素材 | プロジェクトのメディアを収集 | Recopilar medios del proyecto | تجميع وسائط المشروع |
| media.original | Original | 原片 | オリジナル | Original | الملف الأصلي |
| media.half | 1/2 proxy | 1/2 代理 | 1/2 プロキシ | Proxy 1/2 | وكيل 1/2 |
| media.quarter | 1/4 proxy | 1/4 代理 | 1/4 プロキシ | Proxy 1/4 | وكيل 1/4 |
| media.generateProxy | Generate proxy | 生成代理 | プロキシを生成 | Generar proxy | إنشاء وكيل |
| media.relink | Relink | Relink | 再リンク | Volver a vincular | إعادة الربط |
| media.insert | Insert into timeline | 插入时间线 | タイムラインに挿入 | Insertar en la línea de tiempo | إدراج في المخطط الزمني |
| media.cache | Media cache | 媒体缓存 | メディアキャッシュ | Caché de medios | ذاكرة التخزين المؤقت للوسائط |
| mediaAssets.register | Register video asset | 登记视频素材 | 動画素材を登録 | Registrar recurso de vídeo | تسجيل أصل فيديو |
| mediaAssets.attach | Attach preview proxies | 挂接预览代理 | プレビュー用プロキシを関連付け | Asociar proxies de vista previa | إرفاق وكلاء المعاينة |
| mediaAssets.discard | Unlink preview proxies | 解绑预览代理 | プレビュー用プロキシの関連付けを解除 | Desvincular proxies de vista previa | إلغاء ربط وكلاء المعاينة |
| entry.devicePairing | Device pairing | 设备配对 | デバイスのペアリング | Emparejamiento de dispositivos | إقران الأجهزة |
| entry.modelPacks | Model packs | 模型包管理 | モデルパック管理 | Paquetes de modelos | حزم النماذج |
| entry.hwCodec | Hardware codec diagnostics | 硬件编解码诊断 | ハードウェアコーデック診断 | Diagnóstico de códecs de hardware | تشخيص ترميز الأجهزة |
| entry.subscription | Subscription and paywall | 订阅与付费墙 | サブスクリプションと有料機能 | Suscripción y contenido de pago | الاشتراك والمحتوى المدفوع |
| entry.cloudQuota | Cloud quota and task queue | 云端额度与任务队列 | クラウド利用枠とタスクキュー | Cuota en la nube y cola de tareas | حصة السحابة وقائمة المهام |
| entry.localeA11y | Language / RTL / accessibility | 多语言 / RTL / 无障碍 | 言語 / RTL / アクセシビリティ | Idioma / RTL / accesibilidad | اللغة / الكتابة من اليمين إلى اليسار / تسهيلات الاستخدام |
| entry.releaseCompliance | Release compliance check | 发布合规预检 | リリース準拠チェック | Comprobación de cumplimiento para publicar | التحقق من امتثال الإصدار |
| capability.available | Available | 可用 | 利用可能 | Disponible | متاح |
| capability.degraded | Limited | 降级 | 一部制限あり | Limitado | محدود |
| capability.unavailable | Unavailable | 不可用 | 利用不可 | No disponible | غير متاح |
| capability.unverified | Unverified | 未验证 | 未検証 | Sin verificar | غير مُتحقق منه |

## 文档修改记录

| 版本 | 日期（UTC+8） | 改前 | 改后 | 原因 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | 无第二刀规划；第一刀仅覆盖首页、主工作台和窄屏抽屉 | 新增素材箱、视频素材管理与设置中心的五语种及 RTL 规划 | 延续全站多语言接入，避开在途切片 |

### R2（2026-12-31，4/4 通过后按纯 RED → GREEN 完成编码与串行验证）
- **审核状态**：R1 纯规划 `e4f41a62` 已获 `@美术设计` `@字幕导出` `@音频` `@跨端` 4/4 通过，现提交代码 R2 待 4/4 独立只读复测。
- **实现范围（严格 7 文件，零越界、零触碰 `apps/studio_demo/analysis_options.yaml`）**：
  - 新增 `packages/studio_i18n_a11y/lib/src/media_settings_catalog.dart`（157 键 × 5 语种 `en`/`zh-Hans`/`ja`/`es`/`ar`，含生命周期反馈 `（可撤销）`/`（无变化）` 变体与 `fixedTextKeys`）；
  - 接入 `packages/studio_i18n_a11y/lib/src/workbench_catalog.dart` 全部 5 语种词表与 `WorkbenchCatalog.mediaSettingsFixedTextKey`；
  - 更新 `media_bin_panel.dart`、`project_asset_lifecycle_controls.dart`、`settings_capability_center.dart`：5 语种 + 阿拉伯语 RTL（路径/时间码/技术标识严格 LTR）+ `EditingBayPalette.of(context)` 动态皮肤令牌 + 设置中心页内 `settings-language-toggle` 与共享 store 兜底 + 无循环依赖 + `_LocalizedNotice` 类型化提示（无魔法字符串前缀）+ `IntrinsicWidth` 下拉防挤出；
  - 新增 `packages/studio_editor_ui/test/i18n_media_settings_20261231_test.dart`（T1–T8）。
- **纯 RED → GREEN 实证（云端 Linux 口径）**：
  - 纯 RED：`flutter test --no-pub --concurrency=1 test/i18n_media_settings_20261231_test.dart` → `EXIT=1`（`+0 -8`，8/8 全部失败）；
  - 静态检查：`packages/studio_i18n_a11y` `dart analyze lib` → `No issues found!`；`packages/studio_editor_ui` `flutter analyze --no-pub` 全部 6 个 Dart 文件 → `No issues found!`；
  - 串行 8 文件回归（`--concurrency=1`，一文件一进程）→ **`56/56 All tests passed!`**（`i18n_media_settings` `8` + `i18n_main_workbench_wiring` `6` + `media_bin_panel_m40` `5` + `media_bin_asset_lifecycle_m6` `5` + `project_asset_lifecycle_controls_m42` `5` + `capability_d8_workspace_interaction` `16` + `strip_editing_bay_tokens_conformance` `3` + `catalog_locale_a11y_test` `8`）。
- **如实披露（2 个规划外旧单测）**：`project_asset_lifecycle_controls_m26_20261225_test.dart`（4/5，硬编码断言 `EditingBayTokens.surface` 字面值，现已按规划切为动态令牌）与 `shell_asset_lifecycle_passthrough_m7_20261225_test.dart`（6/12，硬编码查找 `'媒体缓存 ▾'` 字符箭头，现已按规划升级为方向自适应图标），本次严格遵守 7 文件边界未修改这两个旧测试文件，待后续清理或按需更新。
