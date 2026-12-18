# Studio 美术设计与 UI 全局缺口审计（2026-12-19）

- 基线：\`7d396c34\`（\`feat/studio-foundation-20261125\`，Merge P0 UI Batch 22）。
- 分支 / 工作区：\`jiujiu/global-art-ui-gap-audit-20261219\` / \`/workspace/studio-global-art-gap-audit-20261219\`，\`push=DISABLED\`。
- 性质：**纯文档**，零产品代码、零测试代码。
- 验证范围：云端 Linux 上的静态代码与文档审计（导入闭包、符号引用、关键字统计）。**不是**真机视觉验收，也不是六端 Widget 实测；未运行 App 截图。
- 对照要求：用户 2026-12-18「缺口都做完了吗」——需了解全局，尤其美术设计的功能接入、界面交互、多端适配、商业化 UI 风格对齐（对齐剪映 / Adobe）。
- 不在基线内：P0 UI Batch 23（\`f22fec92\`，未合入）；PEC G26 mask 代码（\`be9dbd4b\`）在本审计时尚未出现在基线 \`7d396c34\` 上。

## 1. 方法

1. 真实主壳入口：\`apps/studio_demo/lib/main.dart\` 与 \`apps/studio_web/lib/main.dart\` 均 \`runApp(StudioDesktopShellApp(...))\`; \`apps/image_demo\` 使用 \`FoundationApp\`（\`studio_editor_ui.dart\`）；\`apps/studio_android_harness\` 只是计算 harness，不是编辑器。
2. 从 \`studio_desktop_shell_app.dart\`、\`studio_editor_ui.dart\` 及 apps 直接导入的 \`studio_editor_ui\` 文件出发，沿 \`import\`/\`export\`（含 \`part of\`）做传递闭包，判断每个 \`lib/*.dart\` 是否可从主壳到达。
3. 再对不可达文件的公开类做全仓（lib + apps/lib）符号引用搜索，排除「通过 part 或间接方式挂载」的误判。

## 2. 主壳结构（事实）

\`StudioDesktopShellApp\` 按路由切换：创作中心 \`CreationHubScreen\`、工作台 \`DesktopWorkbenchShell\`、\`AgentConversationPage\`、\`SceneWorkflowPage\`、\`PlayPresentationPage\`（剧组 / 剧本杀）、\`CharactersPage\`、\`Preview3dToolPage\`、设置 \`SettingsCapabilityCenter\`。

\`DesktopWorkbenchShell\` 实际挂载：顶栏（返回、撤销 \`workbench-undo\`、重做等）、\`_UpperStage\`（左：预制库 / 素材箱 + 搜索；中：预览 \`ProgramCompositorMonitor\` / \`DefaultWorkbenchLivePreview\`；右：\`_RightRailHost\` → \`ProfessionalInspector\`）、\`ProfessionalTaskBar\`、\`_TimelineDock\` → \`ProTimelineEditor\`，以及 \`ExportRailTaskbar\`、\`MountedCastPanel\`、\`PrefabAssetLibraryPanel\`、\`ProxyPrerenderWorkbenchBar\`、\`PlaybackPerfHudStrip\`、\`TouchTrimPreviewOverlay\`、\`CutPointTransitionPanel\` 等。

\`ProfessionalInspector\` 六个页签：基础 / 动效 / 调色 / 混音 / 动态字幕 / 品牌。已挂载的检查器控件：变换 / 裁切 / 不透明度关键帧、基础调色、主音量、File LUT、变速曲线、Speed 贝塞尔卡、Push / Slide / Wipe / DipToColor / Iris / Dissolve / Clock / Luma / Zoom 转场控件。

## 3. 事实盘点表

### 3.1 已接入主界面

| 区域 | 文件 / 组件 | 证据 |
|---|---|---|
| 主壳 | \`studio_desktop_shell_app.dart\`、\`desktop_workbench_shell.dart\`、\`creation_hub.dart\` | demo/web main 直接 runApp |
| 美术可达页 | \`art_reachability_surfaces.dart\`（Agent / 场景 / 玩法 / 人物 / 3D） | 主壳路由直接构造 |
| 时间线 | \`pro_timeline_editor.dart\`（胶片条、波形、标尺、播放头、拖拽、右键）、触摸手势协调器、触摸裁切预览 | 由工作台 dock 挂载 |
| 检查器 | \`professional_workbench_panels.dart\` + \`inspector_*_controls.dart\` + \`inspector_speed_curve_editor.dart\` + \`motion_fx_inspector_panel.dart\` | \`ProfessionalInspector\` 页签 |
| 预览 | \`program_compositor_monitor.dart\`、\`default_workbench_live_preview.dart\`、\`live_filter_preview.dart\`、\`live_transition_preview.dart\`、\`live_caption_overlay.dart\` | 工作台预览区 |
| 预制库 | \`prefab_asset_library_panel.dart\`、\`prefab_shell_wiring.dart\`、\`studio_prefab_assets\` 的 \`PrefabAssetBrowser\`（含缩略图） | 左栏「预制」页签、创作中心模板页 |
| 导出 | \`export_rail_taskbar.dart\`、右侧 export / delivery rail | 任务栏与右侧栏 |
| 设置 / 能力 | \`settings_capability_center.dart\`、\`shell_panel_host.dart\`、模型包、协作、配额、合规、HDR、硬编解码诊断等面板 | 主壳 / 设置中心 |
| 主题 | \`workbench_editing_bay_theme.dart\`（\`EditingBayTokens\`） | \`MaterialApp(theme: EditingBayTokens.themeData())\` 与 \`EditingBayTheme\` |
| 旧编辑器控件 | \`pointer_timeline.dart\`、\`snap_controls.dart\`、\`clipboard_controls.dart\`、\`edit_gesture_controls.dart\`、\`multi_move_controls.dart\` | 均为 \`part of 'studio_editor_ui.dart'\`，属 \`FoundationApp\` 路径 |

### 3.2 已实现但未接入主壳（孤立组件）

导入闭包不可达，且公开类在 lib 与 apps/lib 中无引用（仅各自测试引用）：

| 批次 | 文件 | 归属 |
|---|---|---|
| Batch 8 | \`caption_sidecar_import_merge_strip.dart\`、\`audio_v024_parity_diagnostics_strip.dart\` | 字幕 / 音频 |
| Batch 9 | \`caption_sidecar_bundle_export_strip.dart\`、\`audio_i023_underrun_phase_strip.dart\` | 字幕 / 音频 |
| Batch 10 | \`caption_sidecar_roundtrip_audit_strip.dart\`、\`sequence_background_rgba_strip.dart\` | 字幕 / 背景 |
| Batch 11 | \`caption_bilingual_sidecar_audit_strip.dart\`、\`audio_i023_multi_run_soak_strip.dart\` | 字幕 / 音频 |
| Batch 12 | \`audio_v024_qualification_bundle_strip.dart\`、\`cross_device_workload_partition_strip.dart\` | 音频 / 跨端 |
| Batch 13 | \`audio_i023_soak_trend_strip.dart\`、\`cross_device_chunk_assembly_strip.dart\` | 音频 / 跨端 |
| Batch 14 | \`audio_i023_closure_evidence_gate_strip.dart\`、\`cross_device_chunk_retry_orchestrator_strip.dart\` | 音频 / 跨端 |
| Batch 15 | \`caption_asr_field_merge_strip.dart\`、\`cross_device_execution_finalizer_strip.dart\` | 字幕 / 跨端 |
| Batch 16 | \`caption_export_readiness_gate_strip.dart\`、\`caption_sidecar_delivery_manifest_strip.dart\` | 字幕 |
| Batch 17 | \`cross_device_peer_drain_strip.dart\` | 跨端 |
| Batch 18 | \`cross_device_multi_workload_scheduler_strip.dart\` | 跨端 |
| Batch 19 | \`caption_sidecar_delivery_package_strip.dart\` | 字幕 |
| Batch 20 | \`cross_device_workload_checkpoint_resume_strip.dart\` | 跨端 |
| Batch 21 | \`cross_device_session_audit_bundle_strip.dart\` | 跨端 |
| Batch 22 | \`cross_device_audit_handoff_comparator_strip.dart\` | 跨端 |
| （更早） | \`caption_sidecar_import_diagnostics_strip.dart\`（Batch 7 提交信息写「wire」，但当前基线无任何 lib/app 引用） | 字幕 |
| 其他 | \`project_asset_lifecycle_controls.dart\`（\`ProjectAssetLifecycleStrip\`）、\`draft_bound_project_port.dart\`、\`workbench_product_chrome.dart\` | 工程 / 外壳 |

统计：
- 孤立 \`*_strip.dart\` 共 **24 个**：\`cross_device_*\` **8 个**，\`caption_*\` **9 个**，\`audio_*\` **6 个**，\`sequence_background_rgba_strip\` **1 个**。
- **Batch 15–22 产出的 strip 共 10 个，10/10 全部未接入主壳**。Batch 23 的 \`CrossDeviceLeaseWatchdogStrip\` 不在基线内；按其规划同样是独立组件、不动 barrel，合入后预计仍是孤立组件（未在基线验证）。
- 另有 3 个非 strip 文件孤立（上表「其他」）。

### 3.3 后端已有但缺 UI（或 UI 未接文档命令）

| 后端能力 | 位置 | 主壳 UI 现状 |
|---|---|---|
| 增益关键帧 \`SetGainKeyframe\` / \`RemoveGainKeyframe\` | \`studio_document/lib/clip_gain_edit.dart\` | \`studio_editor_ui\` 中 0 引用；时间线只有片段增益 ±3dB（\`setClipGain\`），无音量关键帧编辑 |
| 栅格关键帧 \`SetRasterEffectKeyframe\` / \`RemoveRasterEffectKeyframe\`（crop / colorBasic） | \`studio_document/lib/raster_keyframe_edit.dart\` | \`studio_editor_ui\` 中 0 引用 |
| 序列背景 \`SetSequenceBackgroundRgba\` | \`studio_document/lib/sequence_background_edit.dart\` | 仅孤立的 \`SequenceBackgroundRgbaStrip\` 使用，主壳无入口 |
| 字幕 sidecar 审计 / 交付门禁（roundtrip、bilingual、readiness、manifest、package、delivery diff/envelope/release gate） | \`studio_document/lib/caption_sidecar_*\` | 对应 strip 全部孤立；主壳「动态字幕」页签只有文本、语种、动态花字（karaoke/bounce/typewriter）与 ASS 导出按钮 |
| XD10 同会话调度（分区、分块、重试、收尾、撤离、多负载、断点续跑、审计包、交接比对、租约看门狗） | \`studio_peer_ui/lib/compute_*\` | 对应 \`cross_device_*_strip\` 全部孤立；主壳仅 \`ComputeScheduleStatusCard\` / 配对面板 |
| 角色外观预览 \`character_look_preview.dart\` | \`studio_prefab_assets\` | \`CharactersPage\` 只显示 3 张「占位预制」卡片（人形图标，\`onTap: () {}\`），未接外观预览 |
| G17–G25 上层轨转场覆盖 | \`studio_document/lib/s5_upper_*_layer.dart\` | 检查器已有对应转场控件；上层轨覆盖是否在 UI 有独立呈现未逐项验证，列为待核 |

### 3.4 规划未落地 / 与商业产品差距明显

- 预览画布直接操纵：预览相关文件中未发现用于移动 / 缩放 / 旋转画面的拖拽手柄（\`program_compositor_monitor.dart\` 的 \`Listener\` 用于节目音频 / seek）；变换只能在检查器滑条修改。
- 人物库：占位卡片，无外观 / 表情 / 三视图预览。
- 字幕样式：检查器字段标签直接显示英文 key（\`primaryText\`、\`secondaryLanguage\` 等），花字预设只有 3 种。
- 检查器「动效」「调色」「混音」页签堆叠 Phase 6–35 的大量 \`phase*Widgets\`，信息层级扁平，缺少商业产品式的分组 / 折叠 / 搜索。

## 4. 界面交互

- 已有：时间线拖拽、右键、裁切；触摸单指拖拽与双指捏合缩放（\`timeline_touch_gesture_coordinator.dart\`）；顶栏撤销 / 重做按钮；快捷键预设（Studio 默认 / 剪映风格 / Premiere / Resolve）与冲突检测；\`DesktopShortcutId\` 覆盖播放、穿梭、逐帧、分割、删除、吸附、标记、缩放、保存、导出等；时间线显示 \`editMessage\` 拒绝原因；搜索空态「无匹配」。
- 缺口：
  - 预览画布无直接操纵手柄。
  - 快捷键方案选择使用固定 \`width: 600\` 的 \`AlertDialog\`，360px 窄屏有溢出风险（静态判断，未实测）。
  - 专业快捷键仅在 \`c.data['keymap']\` 非空时生效（\`professionalKeyAction\`），默认是否启用需进一步验证。
  - 加载态零散：\`CircularProgressIndicator\` 仅主壳启动处 1 处，\`LinearProgressIndicator\` 分布于 6 个文件，缺少统一的加载 / 骨架屏规范。

## 5. 多端适配

- 断点：\`mobileCompactBreakpoint = 720\`、\`workbenchMediumBreakpoint = 960\`、\`workbenchWideBreakpoint = 1280\`（\`studio_platform_ux.dart\`）。iOS / Android 或宽度 < 720 归为 \`mobileCompact\`。
- 已有：紧凑布局下上层舞台改为「预览 / 素材 / 检查器」三页签；顶栏 < 600 时把互通 / 渲染队列 / 审片 / 快捷键收进 \`pro-compact-menu\`；移动端导出 rail 以全宽层覆盖；创作中心移动端使用底部 \`NavigationBar\`。
- 缺口 / 风险：
  - 平台配置只有 \`macOSDesktop\`、\`linuxDesktop\`、\`webDesktop\`、\`mobileCompact\` 四类，**Windows 桌面复用 \`linuxDesktop\` 配置**，无独立 Windows 视觉 / 快捷键修饰差异配置（快捷键层区分了 Windows）。
  - 移动端工作台没有剪映式底部工具栏（剪辑 / 音频 / 文字 / 贴纸 / 特效 / 转场），靠三页签切换，检查器内长列表堆叠。
  - 预制库面板固定 \`height: 720\`，在手机竖屏 / 横屏高度下可能过大。
  - 横屏手机、平板分屏的专门布局未发现。
  - Web 与桌面共用 \`StudioDesktopShellApp\`，Web 优先级较低但未删除；未发现 Web 专属响应式差异。

## 6. 商业化 UI 风格对齐

- 已有设计令牌：\`EditingBayTokens\`（canvas \`0xFF12141A\`、surface \`0xFF1B1E28\`、accent \`0xFF8EC0FF\`、状态色、图标尺寸、最小触控、圆角 8、动效 120/180ms）与高对比主题；主壳通过 \`EditingBayTokens.themeData()\` 应用。
- 偏离：**26 个 \`*strip*.dart\` 中 24 个硬编码 \`Color(0x...)\`，合计 224 处，0 个引用 \`EditingBayTokens\`/\`EditingBayTheme\`**。strip 常用底色 \`0xFF12151C\` / \`0xFF1B202B\` / \`0xFF2B3344\`，与令牌 \`0xFF12141A\` / \`0xFF1B1E28\` 不一致；状态色使用 Tailwind 风格 \`0xFFEF4444\` / \`0xFFF59E0B\` / \`0xFF22C55E\`，与令牌状态色不同。
- 字体层级：全包 \`fontSize\` 以 12（182 处）、11（70）、13（59）为主，缺少明确的 display / title / body / caption 层级令牌；部分 strip 用 \`fontFamily: 'monospace'\` 展示哈希。
- 资源呈现：预制库浏览器有缩略图；人物页为占位图标；滤镜 / 转场 / 花字在检查器以滑条与文字为主，缺少剪映式缩略图网格预览。

## 7. 优先级与下一批建议

原则：**优先把已有孤立组件接入真实主壳，暂停继续新增孤立 strip**，除非该 strip 同时规划接入点。

### P0
1. **P0-A 孤立组件主壳接入（美术设计主导，跨端 / 字幕导出 / 音频配合）**：在 \`DesktopWorkbenchShell\` 右侧栏或设置中心新增「诊断 / 交付 / 跨端」入口，按类别挂载 24 个孤立 strip：字幕 9 个进「动态字幕」页签或交付 rail；音频 6 个进「混音」页签；跨端 8 个进配对 / 计算面板；\`SequenceBackgroundRgbaStrip\` 进「基础」或项目设置。每个 strip 需绑定真实工程数据，而不是演示样本。验收：从主壳点击可达，导入闭包可达。
2. **P0-B strip 风格令牌化（美术设计）**：把 24 个硬编码颜色的 strip 改为引用 \`EditingBayTokens\`，统一底色、状态色、字号层级。
3. **P0-C 后端已有但缺 UI（啾啾 + 音频 + 美术设计）**：音量关键帧编辑（\`SetGainKeyframe\`/\`RemoveGainKeyframe\`，音频代数由音频助手把关）、crop/colorBasic 栅格关键帧、序列背景设置入口。

### P1
4. 预览画布直接操纵（选框、拖动、缩放、旋转手柄），对齐剪映 / Premiere。
5. 移动端底部工具栏 + 底部抽屉式检查器，横屏 / 平板适配；修复 \`width: 600\` 对话框与固定 \`height: 720\` 预制库在窄屏的风险。
6. 人物页接入 \`character_look_preview.dart\`，去掉占位卡片与空 \`onTap\`。
7. 检查器 Phase 6–35 堆叠改为分组折叠与搜索；字幕字段标签中文化。

### P2
8. 滤镜 / 转场 / 花字缩略图网格预览与悬停预览。
9. Windows 独立平台配置；Web 响应式补充（低优先级，不删除）。
10. 统一加载 / 空态 / 错误态规范。

分工建议：美术设计负责 P0-A 的壳入口与 P0-B；字幕导出负责字幕 strip 的真实数据绑定；音频负责音频 strip 与音量关键帧；跨端负责 XD10 strip 的真实会话数据；啾啾负责核验合入与 P0-C 文档命令接入审查。所有合入前仍需其他人审查。

## 8. 口径

- 本文只做静态代码与文档审计，不代表真机、付费接口或商店发行验收通过。
- 预览与导出整体仍不一致；直接 RTC 仍不可用。
- 本文不授权合入 \`main\`。

## 修改记录

- R1（2026-12-19）：首次提交。基于 \`7d396c34\` 静态导入闭包与符号引用审计，盘点已接入主界面、孤立组件、后端已有但缺 UI、规划未落地四类，给出 P0–P2 建议。

