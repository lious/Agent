# 全站多语言接入第四刀：预制模板素材库、滤镜/转场/花字预设网格与角色场景面板五语种、RTL 及动态皮肤（R1）

> **For agentic workers:** 字幕导出、音频、跨端、美术设计 4/4 审核通过后，使用 superpowers:using-git-worktrees、superpowers:executing-plans 和 superpowers:test-driven-development。本提交仅为纯规划，零代码改动。

**Goal:** 用户切换简体中文、英语、日语、西班牙语或阿拉伯语，以及切换工作台皮肤时，创作中心模板、工作台素材库、预设缩略图网格和已挂载角色场景面板即时显示一致的语言、文字方向和可读配色。

**Architecture:** 新增独立的纯 Dart 类型化五语种目录 CreativeLibraryCatalog，由 studio_i18n_a11y.dart 导出。三个现有 UI 文件复用 WorkbenchLocaleScope、WorkbenchLocaleHost、WorkbenchLocaleStore 和 M47 EditingBayPalette.of(context)，不修改应用根节点、外壳、预制资源加载器或业务控制器。

**Tech Stack:** Dart ^3.14.0、Flutter、package:material_ui/material_ui.dart、package:studio_i18n_a11y、flutter_test。

- 日期：2026-12-31（Asia/Shanghai，UTC+8）；负责：@啾啾
- 独立工作区 / 分支：/workspace/studio-jiujiu-i18n-slice4-20261231 · jiujiu/i18n-slice4-20261231
- 基线：9fc9f7f192429b4ea8f2d2264f21e3ef386b7772
- 状态：R1 待 4/4 审查。审查前不编码。不合入 main。

## 0. 范围与诚实验收边界

- 本切片只改变三个 UI 文件的展示语言、方向、无障碍文字和颜色：packages/studio_editor_ui/lib/ 下的 prefab_shell_wiring.dart、preset_thumbnail_preview_grid.dart、mounted_cast_panel.dart。
- 这三项是第三刀第 9 节列出的后续方向「预制资源和模板」中的高曝光入口：prefab_shell_wiring.dart 由 creation_hub.dart 和 desktop_workbench_shell.dart 挂载，preset_thumbnail_preview_grid.dart 由 professional_workbench_panels.dart 挂载，mounted_cast_panel.dart 由 desktop_workbench_shell.dart 挂载。
- 不改变模板创建工程、收藏与最近使用、滤镜写入、转场准入和写入、花字样式选择、角色视角与表情设置，也不改变撤销/重做。缺商业许可仍默认 allow_with_warning。不默认烧录字幕或标记，不默认启用 limiter，不改 SetAudioTrackState，不打开 syncLock。
- 仅在云端 Linux 做静态核对与后续组件测试；**不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返**。也不宣称跨重启落盘或 OS 主题、语言原生监听。不得把本刀称为全站多语言或多皮肤全部完成。

## Global Constraints

- 遵循 docs/studio/DEVELOPMENT-PROCESS.md：规划设计（brainstorming、writing-plans）→ 审核优化（requesting-code-review、receiving-code-review）→ 编码（using-git-worktrees、test-driven-development、subagent-driven-development、executing-plans）→ 测试（verification-before-completion、systematic-debugging）。发现规划缺口先修订并重审。
- UI 使用 package:material_ui/material_ui.dart。产品代码禁止 package:flutter/material.dart、dart:io、dart:ffi、dart:isolate、dart:html、DateTime.now、Timer.，保证 Web-safe。保留现有转场和花字 AnimationController 及减少动态效果策略，不新增动画或计时器。
- 零弹窗：不新增 showDialog、showModalBottomSheet、AlertDialog 或其他模态层。角色视角和表情继续使用现有就地下拉控件。所有交互控件热区 **≥48×48 dp**（EditingBayTokens.minTouch），包括素材库分类 ChoiceChip、已应用素材 InputChip 及其删除区域、预设卡片和角色下拉控件。
- 颜色动态读取 M47 EditingBayPalette.of(context)；禁止新增硬编码 Color(0x...)。零新增依赖，不改 pubspec.yaml。Web 降低优先级，但保持可编译。

## 1. Studio 总清单

### 组 A（2026-12-18 五项）
1. **Undo/Redo**：包括可视化编辑历史、面板会话撤销与多步跳转。
2. **Agent 时间线路由**。
3. **跨端工程互通与归档**。
4. **后台任务中心**。
5. **全量测试**：继续暂停，待其他功能与 UI 工作完成后恢复，避免返工。

### 组 B（四项）
1. **时间线预览与导出一致性（PEC）**。
2. **美术设计与商业化 UI 工作台**：本刀属于此项。
3. **音频/字幕/跨端三条专项线收口**。
4. **六端全量可视化交互测试**：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实点击、输入和面板切换用例，串联数据、逻辑、UI 展示与交互响应，按平台分别设计与断言；继续暂停。

### 2026-12-31 商业化新增条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本文为第四刀。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension/令牌层。

三组完整保留，互不替代。所有功能的详细规划与实现继续对齐剪映的交互逻辑与行为习惯，技术基座对齐剪映和 Adobe，并支持扩展。

## 2. 协作避让与认领

已按基线 9fc9f7f1 核对 docs/plans/HANDOFF.md 的双账号分工表和正在进行的切片认领表，并只读核对其他独立工作区。编写期间远端前进到 acfbe329（组 A #2 已合入，M50/X42 已获 4/4 并编码中）；补核 acfbe329 的 HANDOFF.md 和变更文件后，仍无文件交集。本规划保持在指定基线 9fc9f7f1。

| 避让对象 | 对方文件（本刀不修改） | 与第 4 节交集 |
| --- | --- | --- |
| 另一账号 PEC（含基线最新的 Web 导出关键帧 rasterEffects 对齐 R2） | packages/studio_sdk、packages/studio_audio_dsp、packages/studio_motion_fx、studio_web、apps/studio_web、professional_workbench_controller.dart、studio_workbench_monitor.dart，以及 apps/studio_web/lib/wasm_program_compositor.dart、apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart、effect_registry.dart、timeline_graph.dart、professional_workbench_panels.dart、pro_timeline_editor.dart、motion_fx_inspector_panel.dart | 无 |
| 已完成多语言第一至三刀 | creation_hub.dart、desktop_workbench_shell.dart、compact_workbench_drawer.dart、workbench_locale.dart、media_bin_panel.dart、project_asset_lifecycle_controls.dart、settings_center_panel.dart、settings_capability_center.dart、undo_history_panel.dart、export_rail_taskbar.dart、background_task_center_panel.dart；既有 workbench_catalog.dart、media_settings_catalog.dart、workbench_ops_catalog.dart | 无 |
| 美术设计 M50（faad2225） | project_inspector.dart、inspector_basic_color_mix_controls.dart、inspector_file_lut_push_controls.dart、inspector_dip_to_color_controls.dart、inspector_iris_wipe_controls.dart 及 M50 测试与规划 | 无 |
| 跨端 X42（7cbed52b） | cross_device_project_handoff_panel.dart、cross_device_dispatch_diagnostics_dock.dart 及 X42 测试与规划 | 无 |
| 组 A #2（69025d8a，远端 acfbe329 记录已合入） | art_reachability_surfaces.dart、agent_approval_diff_card.dart、agent_multistep_composer.dart 及对应测试与规划 | 无 |
| 字幕导出 C41（d8ff8483）/ C42（810b203f） | caption_batch_diagnostics_panel.dart；C42 新增 packages/studio_editor_ui/lib/caption_batch_i18n.dart 及 caption_batch_i18n_rtl_c42_20261231_test.dart。C42 明确不改 studio_i18n_a11y.dart | 无 |
| 音频 A39（5a77236c）/ A40（de786f76） | audio_mixer_keyframes_strip.dart；A40 的 audio_envelope_loudness_strip.dart、audio_v024_parity_diagnostics_strip.dart、inspector_audio_gain_keyframe_controls.dart 及对应测试与规划 | 无 |
| 其他共享入口与只读基础 | studio_desktop_shell_app.dart、preview_transform_handle_overlay.dart、caption_bilingual_sidecar_audit_strip.dart、offline_media_relink_panel.dart、audio_v024_parity_diagnostics_strip.dart、desktop_interaction.dart、professional_keymaps.dart、workbench_editing_bay_theme.dart、workbench_session.dart、workbench_state_view.dart、packages/studio_prefab_assets/lib/prefab_preview.dart | 无 |

HANDOFF 中 prefab_shell_wiring.dart 的历史记录为 M46（双宿主收藏与最近使用）和 M48（动态皮肤），两者均已合入，没有当前认领；本刀保留这两项已完成行为。preset_thumbnail_preview_grid.dart 和 mounted_cast_panel.dart 在上述台账中没有认领。

本刀认领第 4 节文件。本次只提交一个规划文档，由集成方在共享主线的 docs/plans/HANDOFF.md 补登记「全站多语言接入第四刀、涉及文件、规划 R1 待审」。编码前和集成推送前再次拉取并核对远端与 HANDOFF.md。若出现新的同文件认领，停止重叠部分并重新协调。

## 3. 现状与方案选择

**已完成：** 第一刀已接入首页、主工作台和窄屏抽屉；第二刀已接入素材箱、视频素材管理与设置中心；第三刀已接入编辑历史、导出栏与任务栏、后台任务中心。三个目标文件的浏览、应用和角色控制功能已经存在，prefab_shell_wiring.dart 已由 M48 接入动态皮肤；本刀不重复实现这些功能。

统计口径（基线 9fc9f7f1）：
- 中文字符串：排除整行注释后，统计包含 [\u4e00-\u9fff] 的单行字符串字面量；相邻拼接的字面量分别计数。
- 静态颜色：统计 EditingBayTokens 的 canvas、surface、surfaceRaised、hairline、accent、onAccent、textPrimary、textSecondary、statusOk、statusWarn、statusError、statusInfo、focusRing、disabled、colorFor、contrastPairs 引用。
- Widget Key：统计实际构造 Key(...) 的位置，不含仅声明类型的字段。循环中的动态 Key 按一个定义位置计数。

| 文件 | 行数 | 公开组件 | 含中文字符串字面量 | 静态颜色引用 | 保留的非颜色令牌 | Widget Key |
| --- | ---: | --- | ---: | ---: | --- | ---: |
| prefab_shell_wiring.dart | 527 | CreationHubTemplateGallery、WorkbenchPrefabMediaPane、AppliedPrefabStatusBar | 31 处 / 22 种 | 0（M48 已有 3 处 EditingBayPalette.of(context)） | cardRadius 6、minTouch 3 | 9 |
| preset_thumbnail_preview_grid.dart | 1124 | PresetThumbnailPreviewGrid、FilterPresetThumbnailGrid、TransitionPresetThumbnailGrid、CaptionStyleThumbnailGrid | 46 处 / 44 种 | 18 | cardRadius 4、minTouch 1 | 9 |
| mounted_cast_panel.dart | 248 | MountedCastPanel | 4 处 / 4 种 | 16 | cardRadius 1、minTouch 3 | 5 |
| 合计 | 1899 | 8 个公开组件 | 81 处 | 34 | 17 | 23 |

颜色明细：
- preset_thumbnail_preview_grid.dart：surface 1、surfaceRaised 1、hairline 2、accent 2、textPrimary 4、textSecondary 1、statusError 1、statusInfo 1、statusOk 1、canvas 2、statusWarn 2，共 18。其中滤镜分割线 1 处、转场绘制器 5 处。
- mounted_cast_panel.dart：surface 3、hairline 4、surfaceRaised 3、statusInfo 1、textSecondary 3、textPrimary 2，共 16。

保留的 Widget Key：
- 预制素材库（9）：creation-hub-templates-title、creation-hub-templates-gallery、workbench-prefab-media-pane、workbench-media-library-title、workbench-prefab-active-lane-badge、动态分类 Key（workbench-prefab-lane-lutCube / sticker / captionStyle / transitionPreset / playCover / looks / scenes / props / all）、workbench-applied-prefabs、workbench-applied-prefabs-count-badge、workbench-applied-<id>。
- 预设网格（9）：动态卡片 Key（filter-preset-card-<id>、transition-preset-card-<id>、caption-preset-card-<id>）；filter-preset-hover-bar、filter-preset-error-notice、filter-preset-status-badge；transition-preset-hover-bar、transition-preset-error-notice、transition-preset-status-badge；caption-preset-hover-bar、caption-preset-status-badge。
- 角色场景（5）：mounted-cast-panel、mounted-cast-honesty-badge、mounted-cast-item-<id>、cast-view-<id>、cast-expression-<id>。

方案比较：
1. **直接改造三个现有文件并新增独立类型化目录（采用）**：现有创作中心和工作台入口即可看到变化。
2. **把新词条合并进前三刀目录**：扩大共享目录改动，不采用。
3. **新建独立多语言演示面板**：真实界面不变，不采用。
4. **同时改造 packages/studio_prefab_assets/lib/prefab_preview.dart 内部浏览器**：会扩大文件边界；本刀只翻译通过现有参数传入的内容，内部固定文案列为后续切片。

## 4. 精确文件边界（6 个代码与测试文件 + 1 个规划文档，共 7 个）

| # | 操作 | 文件 | 职责 |
| --- | --- | --- | --- |
| 1 | 新增 | packages/studio_i18n_a11y/lib/creative_library_catalog.dart | 预制模板素材库、预设网格、角色场景的 zh-CN/en/ja/es/ar 类型化目录 |
| 2 | 修改 | packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart | 仅新增 export 'creative_library_catalog.dart'; |
| 3 | 修改 | packages/studio_editor_ui/lib/prefab_shell_wiring.dart | 五语种、RTL；保留并统一 M47 动态皮肤、默认中文和现有 Widget Key |
| 4 | 修改 | packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart | 五语种、RTL、18 处静态颜色改为 EditingBayPalette；保留默认中文和现有 Widget Key |
| 5 | 修改 | packages/studio_editor_ui/lib/mounted_cast_panel.dart | 五语种、RTL、16 处静态颜色改为 EditingBayPalette；保留默认中文和现有 Widget Key |
| 6 | 新增 | packages/studio_editor_ui/test/full_app_i18n_slice4_creative_library_20261231_test.dart | T1–T6 真实交互测试 |
| 7 | 新增 | docs/plans/2026-12-31-full-app-i18n-slice4-r1.md | 本规划及审核修改记录 |

列表外文件不改。严格零改动：schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、studio_editor_ui.dart barrel、apps/studio_demo/analysis_options.yaml，以及 pubspec 文件。同样明确不改 C42 的 caption_batch_diagnostics_panel.dart、caption_batch_i18n.dart；A40 的 audio_envelope_loudness_strip.dart、audio_v024_parity_diagnostics_strip.dart、inspector_audio_gain_keyframe_controls.dart；PEC 的 apps/studio_web/lib/wasm_program_compositor.dart、apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart。上述额外避让文件与本表交集为空。既有回归若因本切片失败，先用 systematic-debugging 分析并修正本切片；确需修改列表外文件时，先补规划并重审。

## 5. 交互与技术设计

### 5.1 剪映与 Adobe 商业化交互对齐
- **即时切换语言与外观**：沿用现有语言入口和外观入口。三个面板原地刷新，无需重启或重新载入工程，不新增第二个语言或皮肤入口。
- **默认简体中文完全兼容**：默认 zh-CN 的全部标题、分类、按钮、徽标、Tooltip、语义标签、空状态、标点和空格逐字保留。全部 23 处既有 Widget Key 保持原值。
- **预制模板素材库**：对齐剪映左侧素材与模板分类栏，以及 Adobe Premiere Pro 的模板浏览面板。分类切换、搜索、收藏、最近使用、「使用模板创作」「应用到工程」和删除已应用素材仍调用原有回调。
- **预设网格**：对齐剪映先预览滤镜、转场、花字，再点击应用的习惯，以及 Adobe 的效果预设浏览方式。保留桌面悬停、触屏长按、点击应用和未选中片段时的拒绝行为；预览不写工程。
- **角色与场景**：视角与表情下拉菜单继续调用 session.setCharacterPose；空列表时面板继续隐藏。
- **状态保留**：切换语言或皮肤时保留 _filter、搜索输入、收藏、最近使用、滚动位置、预设 _selectedId / _hoveredId / _errorText、减少动态效果设置和角色姿势。不使用随语言或皮肤变化的 Key。切换本身不写工程、不新增撤销记录、不清空 Redo 栈、不改变播放头或选区。

### 5.2 作用域与回退
1. 8 个公开组件分别检查 WorkbenchLocaleScope.maybeOf(context)：存在祖先作用域时，使用该存储的 chromeDirection 设置 Directionality，并通过 Builder 读取；不存在时使用 WorkbenchLocaleHost(store: WorkbenchLocaleStore.shared, builder: ...)。
2. 原 build 主体放入 Builder，使翻译、方向和颜色都从作用域下方的 context 读取。动画仍由原 State 持有；AppliedPrefabStatusBar 和 MountedCastPanel 在空列表时继续返回 const SizedBox.shrink()。
3. MountedCastPanel 的 _buildItemCard、_buildPoseDropdown、_image 增加当前 BuildContext 或 palette 参数。包裹层级不随语言变化，避免切换时丢失 State。
4. 面板不新增 attach/detach，不销毁共享存储。移除阻碍语言和主题更新的 const 修饰。独立挂载且共享存储为默认简体中文时显示原中文。
5. 三个 UI 文件导入 workbench_locale.dart 和 package:studio_i18n_a11y/studio_i18n_a11y.dart。新目录只依赖 studio_i18n_a11y 自身，不反向依赖 studio_editor_ui。

### 5.3 类型化目录
- 新增 enum CreativeLibraryKey，按面板分为 prefab*、preset*、filter*、transition*、caption*、cast* 键。
- final class CreativeLibraryCatalog 与第三刀 WorkbenchOpsCatalog 结构一致：提供 static const tables，覆盖 StudioUiLocale.zhHans、en、ja、es、ar；提供 text(locale, key, [args])、segments(...)、fixedTextKeys 和 resolveTag(String tag)。分段类型 CreativeLibrarySegment 定义在同一新文件内。
- zh-CN 对应 StudioUiLocale.zhHans（既有 bcp47 为 zh-Hans）。resolveTag 接受 zh-CN、zh-Hans、en、ja、es、ar，未知标签回退 zhHans。不改变既有 StudioUiLocaleApi.fromBcp47。
- 每个键在五种语言中都有非空译文，占位符集合完全一致。只做单次插值，用户内容中的 {name} 原样显示；缺少参数时保留占位符。数值使用 ASCII 数字，非中文数量表达使用完整句子或「标签: 数值」。

### 5.4 各面板文案范围

**预制模板素材库 prefab_shell_wiring.dart**
- 公开常量 shellPrefabLaneLabels 保留原签名和原中文值，供既有调用方使用。两个 PrefabAssetBrowser 挂载点传入按当前语言生成的私有 laneLabels 映射，不修改公开常量。
- 分类：全部、滤镜、贴纸、花字、转场、模板、角色外观、场景背景、道具贴片、应用视觉。工作台内部 _lanes 的短标签「角色」「场景」「道具」使用独立键，默认中文仍显示短标签。分类判断始终使用原分类 ID。
- 创作中心：「模板玩法」、说明「从原创预制封面一键新建工程，或切换查看滤镜、贴纸、花字与转场。」、搜索提示「搜索玩法模板、标签或分类」、「使用模板创作」。
- 工作台：「素材库」「当前：…」、搜索提示「搜索滤镜、贴纸、花字、转场或模板」、「应用到工程」。保留 maxHeight < 36 隐藏标题、maxHeight < 88 隐藏分类的现有布局条件。
- 已应用状态栏：翻译「已应用 N 项」。AppliedPrefab.label 可能是用户自定义名称，原样保留；item.assetId 作为 Tooltip 原样保留。
- PrefabLibraryPreferencesStore 的 JSON、收藏和最近使用数据不变。

**预设缩略图网格 preset_thumbnail_preview_grid.dart**
- 通用状态：异常、空列表、预览中、已应用、就绪；状态语义标签；空状态「暂无可用预设」「当前分类没有可展示的缩略图预设」。
- 6 个滤镜：原片重置（original）、暖阳胶片（warm_film）、冷冽青橙（cool_cinema）、高对比黑白（mono_high）、柔和日系（soft_daylight）、复古暗调（vintage_lowkey）。
- 9 个转场：交叉叠化、亮度擦除、推拉、滑动、线性擦除、闪黑、光圈擦除、时钟擦除、缩放。
- 3 个花字：卡拉 OK（逐字高亮）、弹跳强调（当前词放大）、打字机（逐字显现）。
- 三个网格的标题、诚实说明、悬停预览文字和错误提示全部翻译。诚实说明须保留原含义：参考色块预览不是解码像素；花字仅预览样式，外挂字幕不烧录。
- kFilterThumbnailPresets、kTransitionThumbnailPresets、kCaptionThumbnailPresets 中的原始 label / subtitle 数据保持中文，只在卡片、悬停文字和无障碍标签显示时按预设 ID 翻译。
- 通用 PresetThumbnailPreviewGrid<T> 保持公开构造参数不变。外层专用网格在构建时传入已翻译文字。通用网格自身只翻译自己生成的状态和空状态；外部调用方传入的自定义标题和标签保持原样，避免改写用户内容。卡片标签同时用于 Semantics。
- _errorText 继续保存原始消息，显示时按当前语言渲染。「未选中片段，无法写入滤镜预设；工程未改动」「未选中片段，无法写入转场；工程未改动」「未准入转场类型；工程未改动」使用固定键。其他 outcome.message 只做精确匹配；未匹配时显示本地化「无法应用」标签并隔离附上原始详情，不丢弃错误信息。
- 花字示例词「示例」「字幕」「预览」仅翻译示例部分；用户输入的 primaryText 原样保留，现有截取逻辑不变。花字选择仍写入 c.set('captionStyle', preset.id)，不烧录到 MP4 或预览。
- PresetThumbnailPreviewGrid.buildDeterministicSummaryText 和 permanentHonestyLocks 保持原样。

**角色场景 mounted_cast_panel.dart**
- 翻译「原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026」、视角与表情的语义标签，以及「预览资源不可用」。编号 I-061、V-026 和术语 glTF/NeRF 保留。
- 视角下拉显示项：默认 zh-CN 继续显示 front、back、left、right；其他语言显示对应译文。表情 neutral、smile、surprised、focused 同理。DropdownMenuItem.value 始终是原英文枚举值。
- a.label、a.id、a.assetId、a.type 和资源路径不翻译。

**通用规则**
- 默认 zh-CN 对所有文本原样显示。其他语言先精确匹配，再匹配锚定的完整模板；禁止任意子串替换。
- 用户名称、用户字幕、文件路径、资源 ID 和存储数据不改写。

### 5.5 五语种与 RTL

| 语言 | 界面方向 | 细节 |
| --- | --- | --- |
| zh-CN | LTR | 默认语言，100% 保留现有中文 |
| en | LTR | Templates、Asset library、Filters、Transitions、Caption styles |
| ja | LTR | テンプレート、素材ライブラリ、フィルター、トランジション、字幕スタイル |
| es | LTR | 预留约 30% 文本长度增长，使用 Wrap；预设卡片增加 Tooltip 显示完整标签 |
| ar | RTL | 遵循 WorkbenchLocaleStore.chromeDirection，支持既有 RTL 预览 |

- prefab_shell_wiring.dart 第 352 行 EdgeInsets.only(right: 6) 改为 EdgeInsetsDirectional.only(end: 6)。mounted_cast_panel.dart 第 204 行 Alignment.centerLeft 改为 AlignmentDirectional.centerStart。素材库分类在阿拉伯语下从右侧开始。
- 角色图片、滤镜分屏预览、转场动画方向（推拉、滑动等媒体画面）和时间进度不镜像。
- **技术文本 LTR**：资源路径（如 looks/hero/front.png）、时间码、百分比（转场进度）、分辨率与比例（如 1920×1080、16:9）、EV 数值、帧数、预设 ID、角色 ID 和资源 ID，使用 Directionality(textDirection: TextDirection.ltr, child: ...) 包裹。当前三个文件没有独立的时间码或分辨率控件，不新增控件；目录统一提供这四类字段及百分比的 LTR 保护，供本范围内所有技术字段使用。
- 阿拉伯语混合句子通过 CreativeLibraryCatalog.segments 生成 Text.rich，技术参数放入 WidgetSpan 并由 LTR Directionality 包裹；一般用户参数使用 U+2068…U+2069 隔离。原 Key 留在外层控件。默认 zh-CN 继续输出普通 Text。
- Tooltip 和 Semantics 中的技术参数使用 U+2066…U+2069 隔离。角色面板的类型、视角和表情技术摘要整行固定 LTR。
- 窄屏和横屏允许文字换行和 Wrap，避免 RenderFlex overflow。

### 5.6 动态皮肤
- preset_thumbnail_preview_grid.dart 的 18 处和 mounted_cast_panel.dart 的 16 处，共 34 处 Color(EditingBayTokens.<颜色>)，全部改为 Color(palette.<同名字段>)，palette = EditingBayPalette.of(context)。三个文件最终 **零残留**静态 EditingBayTokens 颜色引用。
- prefab_shell_wiring.dart 保留 M48 的动态颜色，并在语言作用域下方的构建位置读取 EditingBayPalette.of(context)。
- _FilterThumbnailPainter 和 _TransitionThumbnailPainter 接收当前 palette 或所需颜色，shouldRepaint 比较这些颜色，确保切肤后即使没有悬停也会重绘。
- 间距、圆角、图标尺寸和 minTouch 继续使用 EditingBayTokens。三个面板根部通过 DefaultTextStyle.merge 和 IconTheme.merge 提供动态 textPrimary。
- 支持 darkPro、lightStudio、highContrastDark、highContrastLight × iceBlue、emerald、amber、coral。默认 darkPro + iceBlue 与原色值一致；未挂主题扩展时回退到默认皮肤。
- 所有实际文字与其背景：lightStudio **≥4.5:1**（WCAG AA），highContrastLight **≥7.0:1**（WCAG AAA）。若某个选中卡片标签或状态徽标在其他强调色下不足，非默认皮肤中该文字改用 palette.textPrimary，同时保留强调色边框表示选中；默认 darkPro 不改外观。
- 切肤不改变语言、筛选、收藏、预设选择或角色数据。

## 6. 平台差异

| 平台 | 行为与验证 |
| --- | --- |
| Linux | 1440×900 桌面；鼠标悬停预览并点击应用预设。云端 Linux 为主验证环境。 |
| Windows | 1440×900；Windows 形式的资源路径保持 LTR。仅组件测试模拟。 |
| macOS | 1440×900；鼠标悬停和点击，检查分类横向滚动。仅组件测试模拟。 |
| iOS | 320×740 窄屏；触控点击和长按预览，检查热区 ≥48×48 dp。 |
| Android | 390×844 竖屏和 844×390 横屏；检查横向分类滚动与溢出。 |
| Web | 按宽度使用桌面或窄屏布局；降低优先级，仅检查 Web-safe 和组件模拟。 |

## 7. 纯 RED → GREEN TDD 实施步骤

- [ ] **RED：** 4/4 审核通过后，只新增测试文件并编写 T1–T6。RED 阶段只导入基线已存在的库，通过真实界面文字、方向、颜色和源码检查断言，确保失败来自缺少功能，而不是缺少新 API 导致的编译错误。T1 先断言默认中文，再断言切换英语后的译文，使 6 个用例都能因缺失行为失败。
- [ ] 在 packages/studio_editor_ui 运行 flutter test --no-pub --concurrency=1 test/full_app_i18n_slice4_creative_library_20261231_test.dart，确认 6/6 因断言失败（+0 -6），记录输出。
- [ ] **GREEN 1：** 新建 creative_library_catalog.dart，录入全部五种翻译，并在 studio_i18n_a11y.dart 导出。
- [ ] **GREEN 2：** 接入 prefab_shell_wiring.dart，运行 T1、T2。
- [ ] **GREEN 3：** 接入 preset_thumbnail_preview_grid.dart 和 mounted_cast_panel.dart，运行全部 T1–T6，达到 6/6 通过。
- [ ] **验证与送审：** 执行第 8 节串行回归和分析，把实际结果追加到本文档修改记录；提交后送 4/4 代码复审，未经复审不合入。

## 8. 真实交互测试与验证

夹具：在新测试文件内复制所需最小夹具，不导入其他测试文件：prefab_shell_wiring_m28_20261226_test.dart 的 _pumpFramed、preset_thumbnail_preview_grid_20261219_test.dart 的 _buildSessionWithAdjacentClips 与 _wrap、mounted_cast_panel_m29_20261226_test.dart 的 _createCastSession 与 _wrapPanel。测试宿主显示现有 WorkbenchLanguagePickerBar；主题通过 ValueNotifier 调用 EditingBayTokens.themeDataFor(...) 切换。每个用例前后调用 WorkbenchLocaleStore.shared.resetForTest()。存在循环动画时使用 pump 推进固定时长，避免 pumpAndSettle 不结束。以下是 6 个独立用例。

1. **T1 默认中文与预制素材库：** 默认 zh-CN 挂载 CreationHubTemplateGallery、WorkbenchPrefabMediaPane 和 AppliedPrefabStatusBar，断言「模板玩法」「素材库」「当前：模板」及原有 Key。点击 workbench-prefab-lane-lutCube，在 prefab-search-field 输入搜索词；切换到英语，断言显示 Asset library 且分类和搜索词保留；切回中文断言逐字恢复。最后点击已应用素材的删除控件，断言 onRemove 收到原 ID。
2. **T2 五语种即时切换：** 独立挂载三个文件中的面板，依次切换 English、日本語、Español、العربية、简体中文（选择器键分别为 workbench-language-option-en、ja、es、ar、zh-Hans），断言滤镜网格标题、素材库和角色诚实说明同步变化，切换期间工程、撤销栈和 Redo 栈不变。GREEN 后人工核对新目录源码中五种语言的完整性；T2 本身只依赖基线 API。
3. **T3 滤镜与转场预览及应用：** 未选中片段时点击 filter-preset-card-warm_film，断言工程不变；切换日语，断言未选中片段的错误提示已翻译。选中片段后鼠标移入滤镜卡片预览，再点击应用，撤销后断言面板状态按原逻辑变化。对 TransitionPresetThumbnailGrid 悬停预览 dissolve，切换西班牙语，断言进度文字已翻译；点击应用后检查转场写入结果。
4. **T4 花字与角色场景：** 点击 caption-preset-card-bounce，断言 captionStyle 为 bounce；设置用户字幕内容，切换阿拉伯语，断言用户字幕原样保留且未烧录。挂载 MountedCastPanel(controls: true)，打开 cast-view-<id> 选择 back，再打开 cast-expression-<id> 选择 smile；切换英语后断言显示译文、存储值仍为 back 和 smile。切换到预览模式并使用缺失资源，断言「预览资源不可用」的译文。
5. **T5 阿拉伯语 RTL 与多尺寸：** 依次在 1440×900、320×740、390×844、844×390 挂载三个文件中的面板并选择 العربية。断言素材库分类从右侧开始；转场百分比、角色技术摘要和资源相关 ID 所在的 Directionality 为 LTR，角色图片不镜像。验证用户名内的 {name} 原样保留。断言无 RenderFlex overflow、无弹窗，主要操作热区 ≥48×48 dp。
6. **T6 动态皮肤与静态红线：** 依次挂载全部 8 个公开组件，选择西班牙语；切换 darkPro → lightStudio → highContrastDark → highContrastLight 并覆盖四种强调色。断言各面板背景、文字、状态色等于当前 EditingBayPalette，绘制器随切肤更新；默认深色与原 EditingBayTokens 一致。实测文字对比度：lightStudio ≥4.5:1，highContrastLight ≥7.0:1。读取三个产品文件，断言不存在 EditingBayTokens 颜色字段引用、Color(0x...)、禁用的平台导入或弹窗调用；保留的中文字面量仅限公开兼容常量、原始预设数据和内部原始错误消息。

## 9. 串行回归

每个测试文件单独一个进程，按下列顺序执行：

~~~bash
cd packages/studio_i18n_a11y
dart analyze lib
dart test test/catalog_locale_a11y_test.dart
cd ../studio_editor_ui
flutter analyze --no-pub lib/prefab_shell_wiring.dart lib/preset_thumbnail_preview_grid.dart lib/mounted_cast_panel.dart test/full_app_i18n_slice4_creative_library_20261231_test.dart
failed=0
for f in \
  test/full_app_i18n_slice4_creative_library_20261231_test.dart \
  test/prefab_shell_wiring_m28_20261226_test.dart \
  test/prefab_dual_host_preferences_m46_20261231_test.dart \
  test/workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart \
  test/preset_thumbnail_preview_grid_20261219_test.dart \
  test/preset_thumbnail_preview_grid_m39_20261227_test.dart \
  test/mounted_cast_panel_m29_20261226_test.dart \
  test/workbench/cast_persistence/cast_scenes_nle_persistence_test.dart \
  test/preview_export_consistency/task7_center_preview_no_cast_or_safezone_schematic_test.dart \
  test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart \
  test/workbench_dynamic_theme_tokens_m47_20261231_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart; do
  flutter test --no-pub --concurrency=1 "$f" || failed=1
done
~~~

- 预期静态分析无问题，定向测试全部通过。失败时记录并区分本切片引入的问题和基线既有问题，不忽略失败。
- 检查 git diff 仅含第 4 节文件。若 Flutter 自动改写 apps/studio_demo/analysis_options.yaml，只还原本次测试造成的该文件变化。
- 这些是本切片定向测试，不恢复暂停中的全量测试。

## 10. 后续路线

后续仍按独立切片规划并送审：packages/studio_prefab_assets/lib/prefab_preview.dart 内部固定文案、workbench_state_view.dart、检查器与转场控件、离线重连与归档、音频、字幕和跨端面板，以及剩余外部诊断和母语审校。回滚本切片提交即可，无数据迁移。

## 附录：核心五语种术语

其余文案在实现时按同一术语补齐五种完整翻译，缺少任一语言不得送审。

| 键 | zh-CN | en | ja | es | ar |
| --- | --- | --- | --- | --- | --- |
| prefabTemplates | 模板玩法 | Template playground | テンプレート | Plantillas | النماذج |
| prefabLibrary | 素材库 | Asset library | 素材ライブラリ | Biblioteca de recursos | مكتبة الأصول |
| prefabFilters | 滤镜 | Filters | フィルター | Filtros | المرشحات |
| prefabTransitions | 转场 | Transitions | トランジション | Transiciones | الانتقالات |
| prefabApply | 应用到工程 | Apply to project | プロジェクトに適用 | Aplicar al proyecto | تطبيق على المشروع |
| presetEmpty | 暂无可用预设 | No presets available | 利用可能なプリセットはありません | No hay ajustes preestablecidos disponibles | لا توجد إعدادات مسبقة متاحة |
| castView | 视角 | View | 視点 | Vista | زاوية العرض |
| castExpression | 表情 | Expression | 表情 | Expresión | التعبير |
| castUnavailable | 预览资源不可用 | Preview resource unavailable | プレビュー素材を利用できません | Recurso de vista previa no disponible | مورد المعاينة غير متاح |

## 文档修改记录

| 版本 | 日期（UTC+8） | 改前 | 改后 | 原因 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | 无第四刀规划；前三刀未接入预制模板素材库、预设缩略图网格和角色场景面板 | 新增这三个文件的五语种、RTL 与 M47 动态皮肤规划，含防撞车核对、7 文件边界和 T1–T6 | 延续全站多语言接入与多皮肤动态令牌，避开 C42、A40、M50、X42、组 A #2 及 PEC |

## R2 实现与验证记录（2026-12-31，UTC+8）

- 4/4 审查通过后实施。纯 RED：仅新增 `packages/studio_editor_ui/test/full_app_i18n_slice4_creative_library_20261231_test.dart`，零改 `lib/`，`flutter test --no-pub --concurrency=1 --timeout=30s` → `PURE_RED_EXIT_CODE=1`，`+0 -6`，6 个用例均因断言失败（非编译错误）。
- GREEN：新增 `packages/studio_i18n_a11y/lib/creative_library_catalog.dart`（`CreativeLibraryKey` 80 键 × zh-CN/en/ja/es/ar，`CreativeLibraryCatalog.tables/text/segments/fixedTextKeys/resolveTag`，LTR 与首强隔离辅助），并由 `studio_i18n_a11y.dart` 导出。
- `prefab_shell_wiring.dart`：3 个公开组件经 `WorkbenchLocaleScope.maybeOf(context)` 复用祖先作用域，否则回退 `WorkbenchLocaleHost(store: WorkbenchLocaleStore.shared)`；标题、说明、搜索提示、应用按钮、分类、当前分类徽标、已应用计数接入目录；两个 `PrefabAssetBrowser` 挂载点传入按语言生成的私有 laneLabels，公开常量 `shellPrefabLaneLabels` 保持原签名与中文值；`EdgeInsets.only(right: 6)` 改为 `EdgeInsetsDirectional.only(end: 6)`；已应用素材 Tooltip 中的 assetId 在 RTL 下以 LTR 隔离符包裹。
- 实现中发现：`i18n_main_workbench_wiring_20261231_test.dart` 在切换语言后，素材库面板处于较矮抽屉高度时，翻译后的标题/分类行比中文高约 0.2–2.2 px，触发 RenderFlex 底部溢出（基线该文件通过）。修正：在 `prefab_shell_wiring.dart` 中将标题行与分类横向滚动条包在 `Flexible(fit: FlexFit.loose)` + `ClipRect` + `OverflowBox` 中；高度充足时布局与原来一致，高度紧张时收缩并裁切而不溢出。
- `preset_thumbnail_preview_grid.dart`：通用网格与滤镜/转场/花字网格接入 5 语种；状态、状态语义、空状态、标题、诚实说明、悬停文字、卡片标签按预设 ID 翻译；原始预设数据与 `_errorText` 原值保留，显示时 zh-CN 原样、其他语言精确匹配固定错误键，未匹配时显示本地化「无法应用」并附原始详情；花字示例词仅在示例部分翻译，用户 primaryText 原样保留；18 处静态 `EditingBayTokens` 颜色改为 `EditingBayPalette`，两个绘制器接收调色板颜色并在 `shouldRepaint` 中比较；RTL 下悬停文字中的 EV 数值与百分比放入 LTR 片段；预设卡片增加 Tooltip 显示完整标签。
- `mounted_cast_panel.dart`：诚实说明、视角/表情语义标签、预览资源不可用接入目录；非 zh-CN 下视角/表情下拉显示译文，`DropdownMenuItem.value` 仍为原英文值；16 处静态颜色改为 `EditingBayPalette`；`Alignment.centerLeft` 改为 `AlignmentDirectional.centerStart`；非 zh-CN 下类型/视角/表情技术摘要整行固定 LTR；角色图片不镜像。
- 默认 zh-CN 文案、23 个既有 Widget Key、`allow_with_warning` 策略保持不变；三个产品文件静态扫描无禁用平台导入、`Color(0x`、弹窗调用及静态 `EditingBayTokens` 颜色引用。
- 测试调整说明：T3 中通过语言选择器点击会移动鼠标指针并触发卡片 onExit 结束悬停，且较长译文可能使卡片重排，因此切换西班牙语后重新悬停 dissolve 卡片再断言进度文字已翻译；T4 中角色视角/表情在默认中文下选择（阿拉伯语下菜单项显示译文），再切换阿拉伯语与英语校验存储值与译文；T6 网格背景取状态徽标最近的 Material 祖先。
- GREEN 验证（串行 `--concurrency=1`，`timeout 120`，`--timeout=30s`）：
  - `dart analyze lib`（studio_i18n_a11y）：`No issues found!`
  - `flutter analyze --no-pub` 3 个 lib 文件 + 新测试：`No issues found!`
  - Slice 4 新测试 `6/6`；M28 `5/5`；M46 `5/5`；M48 `5/5`；预设网格 20261219 `4/4`；M39 `5/5`；M29 `5/5`；cast_scenes_nle_persistence `13/13`；task7 `2/2`；workbench_state_view `3/3`；Slice 3 `6/6`；M47 `5/5`；EditingBayTokens 一致性 `3/3`；i18n_main_workbench_wiring `6/6`；`dart test test/catalog_locale_a11y_test.dart` `8/8`。
- 边界：仅云端 Linux 静态检查与组件测试；不宣称物理真机验收、跨重启落盘、OS 主题或语言原生监听、六端全量完成、PEC 达成或全站多语言/多皮肤全部完成。`prefab_preview.dart` 内部固定文案仍属后续切片。

| 版本 | 日期（UTC+8） | 改前 | 改后 | 原因 |
| --- | --- | --- | --- | --- |
| R2 | 2026-12-31 | R1 纯规划，三个目标文件仍为硬编码中文，预设网格与角色面板仍有 34 处静态颜色 | 实现第四刀：新增 CreativeLibraryCatalog，三个文件接入 5 语种、RTL 与 M47 动态皮肤，记录纯 RED 与 GREEN 回归结果及矮抽屉溢出修正 | 4/4 审查通过后按纯 RED → GREEN 实施 |
