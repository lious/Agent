# 全站多语言接入第三刀：编辑历史、导出栏与任务栏、后台任务中心五语种、RTL 及动态皮肤（R1）

> **For agentic workers:** 字幕导出、音频、跨端、美术设计 4/4 审核通过后，使用 superpowers:using-git-worktrees、superpowers:executing-plans 和 superpowers:test-driven-development。本提交仅为纯规划，零代码改动。

**Goal:** 用户切换简体中文、英语、日语、西班牙语或阿拉伯语，以及切换工作台皮肤时，编辑历史、导出栏与任务栏、后台任务中心即时显示一致的语言、文字方向和可读配色。

**Architecture:** 新增独立的纯 Dart 类型化五语种目录 WorkbenchOpsCatalog，由 studio_i18n_a11y.dart 导出。三个现有 UI 文件复用第一刀的 WorkbenchLocaleScope、WorkbenchLocaleHost、WorkbenchLocaleStore 和 M47 EditingBayPalette.of(context)，不修改应用根节点、外壳或业务控制器。

**Tech Stack:** Dart ^3.14.0、Flutter、package:material_ui/material_ui.dart、package:studio_i18n_a11y、flutter_test。

- 日期：2026-12-31（Asia/Shanghai，UTC+8）；负责：@啾啾
- 独立工作区 / 分支：/workspace/studio-jiujiu-i18n-slice3-20261231 · jiujiu/i18n-slice3-20261231
- 基线：f298c48b8466ea162116700e1b439b21bd4a8181（已核对 GitHub lious/Agent 的 feat/studio-foundation-20261125 同为该提交）
- 状态：R1 待 4/4 审查。审查前不编码。不合入 main。

## 0. 范围与诚实验收边界

- 本切片只改变三个 UI 文件的展示语言、方向、无障碍文字和颜色，目标是 packages/studio_editor_ui/lib/ 下的 undo_history_panel.dart、export_rail_taskbar.dart、background_task_center_panel.dart。
- 不改变撤销/重做算法、导出编码、队列调度、取消/重试逻辑、工程互通格式或持久化。不默认烧录字幕或标记，不默认启用 limiter，不改 SetAudioTrackState，不打开 syncLock。
- 仅在云端 Linux 做静态核对与后续组件测试；**不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返**。不得把本刀称为全站多语言或多皮肤全部完成。

## Global Constraints

- 遵循 docs/studio/DEVELOPMENT-PROCESS.md：规划设计（brainstorming、writing-plans）→ 审核优化（requesting-code-review、receiving-code-review）→ 编码（using-git-worktrees、test-driven-development、subagent-driven-development、executing-plans）→ 测试（verification-before-completion、systematic-debugging）。发现规划缺口先修订并重审。
- UI 使用 package:material_ui/material_ui.dart。产品代码禁止 package:flutter/material.dart、dart:io、dart:ffi、dart:isolate、dart:html、DateTime.now、Timer.，保证 Web-safe。
- 零弹窗：不新增 showDialog、showModalBottomSheet、AlertDialog 或其他模态层。所有交互控件热区 **≥48×48 dp**（EditingBayTokens.minTouch）。
- 颜色动态读取 M47 EditingBayPalette.of(context)；禁止新增硬编码 Color(0x...)。零新增依赖，不改 pubspec.yaml。Web 降低优先级，但保持可编译。

## 1. Studio 总清单

### 组 A（2026-12-18）
1. **Undo/Redo**：包括可视化编辑历史、面板会话撤销与多步跳转。本刀仅本地化并换肤 UndoHistoryPanel。
2. **Agent 时间线路由**。
3. **跨端工程互通与归档**。
4. **后台任务中心**：本刀仅本地化并换肤 BackgroundTaskCenterPanel。
5. **全量测试**：继续暂停，待其他功能与 UI 工作完成后恢复，避免返工。

### 组 B
1. **时间线预览与导出一致性（PEC）**。
2. **美术设计与商业化 UI 工作台**。
3. **音频/字幕/跨端三条专项线收口**。
4. **六端全量可视化交互测试**：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条覆盖全量功能且互不相同的真实点击、输入和面板切换用例，串联数据、逻辑、UI 展示与交互响应，按平台分别设计与断言；继续暂停。

### 2026-12-31 商业化新增条目
1. **全站多语言接入**：将 studio_i18n_a11y 的 5 种语言与 RTL 逐步接入主工作台及各面板，替代硬编码文案。本文为第三刀。
2. **多皮肤动态令牌**：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 EditingBayTokens 静态色值升级为可动态切换的 ThemeExtension/令牌层。

三组完整保留，互不替代。

## 2. 协作避让与认领

已按基线 f298c48b 核对 docs/plans/HANDOFF.md 的双账号分工表和正在进行的切片认领表，并只读核对下列独立工作区的提交、未提交文件和规划边界。第二刀因导出栏与 PEC 相邻而暂缓导出面板；本基线台账中导出栏没有进行中的认领，本刀只做展示层接入，不触碰 PEC 渲染与导出实现。

| 避让对象 | 对方文件（本刀不修改） | 与第 4 节交集 |
| --- | --- | --- |
| 另一账号 PEC（含 audioEqualPower R2 50cf0ef1..95a82d17，以及 HANDOFF 登记的下一步混音页离线混音与两遍 LUFS 对齐） | studio_sdk/lib/product_shell_program_audio_evaluator.dart、studio_sdk/lib/studio_sdk.dart、PEC 文档与测试；professional_workbench_controller.dart、professional_workbench_panels.dart、studio_workbench_monitor.dart、pro_timeline_editor.dart、motion_fx_inspector_panel.dart、音频管线与渲染文件 | 无 |
| 美术设计 M49（77f3e7e0，含未提交修改） | studio_desktop_shell_app.dart、creation_hub.dart、desktop_workbench_shell.dart、compact_workbench_drawer.dart、workbench_app_shell_theme_wiring_m49_20261231_test.dart 及 M49 规划 | 无 |
| 字幕导出 C41（eaff005c） | caption_batch_diagnostics_panel.dart、caption_batch_dynamic_skin_idempotency_c41_20261231_test.dart 及 C41 规划 | 无 |
| 音频 A39（caf1fe3d） | audio_mixer_keyframes_strip.dart、audio_mixer_keyframes_strip_a39_20261231_test.dart 及 A39 规划 | 无 |
| 跨端 X41（c6b984ac，含未提交修改） | packages/studio_peer_io/lib/compute_live_failover_runner.dart、compute_live_failover_runner_x41_20261231_test.dart 及 X41 规划 | 无 |
| 组 A #2（9e54803f） | art_reachability_surfaces.dart、agent_approval_diff_card.dart、agent_multistep_composer.dart、group_a_agent_multistep_composer_20261231_test.dart 及对应规划 | 无 |
| 只读公共基础与嵌套子面板 | workbench_locale.dart、workbench_editing_bay_theme.dart、workbench_theme_switcher_panel.dart、workbench_session.dart、workbench_catalog.dart、media_settings_catalog.dart、task_center_view_model.dart、background_task_pipeline_panel.dart，以及 professionalDeliveryCheckWidgets 返回的交付检查子面板 | 无 |

HANDOFF 中编辑历史面板（a59dfa64）和第一、二刀多语言（f6ec5ff4、78edca6c）均已合入，不构成当前冲突。本刀认领第 4 节文件。本次只提交一个规划文档，由集成方在共享主线的 HANDOFF.md 补登记为「规划 R1 待审」；编码前和集成推送前再次拉取并核对。若出现新的同文件认领，停止重叠部分并重新协调。

## 3. 现状与方案选择

**已完成：** 第一刀已接入首页、主工作台和窄屏抽屉；第二刀（docs/plans/2026-12-31-i18n-media-settings-r1.md）已接入素材箱、视频素材管理与设置中心。三个目标文件的业务功能已经存在，本刀不重复实现。

统计口径：排除整行注释后，统计包含中文的单行字符串字面量；相邻拼接的字面量分别计数。颜色统计为 EditingBayTokens 中的颜色字段引用。

| 文件 | 行数 | 公开组件 | 含中文字符串字面量 | 静态颜色引用 | 保留的非颜色令牌 | Widget Key |
| --- | --- | --- | --- | --- | --- | --- |
| undo_history_panel.dart | 442 | UndoHistoryPanel | 13 处 / 13 种 | 23 | cardRadius 2、iconSize 2、minTouch 4 | 8 |
| export_rail_taskbar.dart | 1195 | ProfessionalRenderQueueCore、ProfessionalExportRail、ProfessionalDeliveryCheckPanel、ProfessionalTaskBar、ProfessionalInterchangeRail、ProfessionalReviewRail | 70 处 / 63 种 | 22 | cardRadius 1、minTouch 25 | 57 |
| background_task_center_panel.dart | 788 | BackgroundTaskCenterPanel | 53 处 / 49 种 | 54 | cardRadius 5、iconSize 1、minTouch 5 | 22 |
| 合计 | 2425 | 8 个公开组件 | 136 处 | 99 | 45 | 87 |

- 三个文件当前均未读取 EditingBayPalette，也没有直接写入的 Color(0x...) 或 Colors.*。ProfessionalInterchangeRail（第 960 行）和 ProfessionalReviewRail（第 1119 行）的背景来自 Theme.of(context).colorScheme.surface；导出栏第 403、410、434 行的标题使用 Theme.of(context).textTheme.titleSmall。
- 间接显示的外部文本包括 WorkbenchHistoryStep.label、activePanelSessionLabel、renderQueueStorageNotice、renderExecutor.capabilityNote、TaskCenterFilter.labelZh、TaskCenterRowState.labelZh、TaskCenterItem.kindLabelZh / titleZh / reasonZh。导出队列直接显示 job.status.name，审片批注显示 note.status.name。
- 固定方向布局：导出栏有 2 处 Alignment.centerLeft，后台任务中心有 1 处 EdgeInsets.only(right: 4)。

方案比较：
1. **直接改造三个现有文件并新增独立类型化目录（采用）**：现有入口即可看到变化，不改前两刀的共享目录和外壳。
2. **把新词条合并进 WorkbenchCatalog**：需要额外修改 workbench_catalog.dart，不采用。
3. **新建独立多语言演示面板**：真实界面不变，不采用。

## 4. 精确文件边界（6 个代码与测试文件 + 1 个规划文档）

| # | 操作 | 文件 | 职责 |
| --- | --- | --- | --- |
| 1 | 新增 | packages/studio_i18n_a11y/lib/workbench_ops_catalog.dart | 编辑历史、导出栏与任务栏、后台任务中心的 zh-CN/en/ja/es/ar 类型化目录 |
| 2 | 修改 | packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart | 仅新增 export 'workbench_ops_catalog.dart'; |
| 3 | 修改 | packages/studio_editor_ui/lib/undo_history_panel.dart | 五语种、RTL、EditingBayPalette.of(context)；保留默认 zh-CN 文案和现有 Widget Key |
| 4 | 修改 | packages/studio_editor_ui/lib/export_rail_taskbar.dart | 五语种、RTL、动态皮肤；路径、分辨率、比例、百分比固定 LTR；保留默认 zh-CN 文案和现有 Widget Key |
| 5 | 修改 | packages/studio_editor_ui/lib/background_task_center_panel.dart | 五语种、RTL、动态皮肤；任务 ID、百分比、计数固定 LTR；保留默认 zh-CN 文案和现有 Widget Key |
| 6 | 新增 | packages/studio_editor_ui/test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart | T1–T6 真实交互测试 |
| 7 | 新增 | docs/plans/2026-12-31-full-app-i18n-slice3-undo-export-taskcenter-r1.md | 本规划及审核修改记录 |

列表外文件不改。严格零改动：schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、studio_editor_ui.dart barrel、apps/studio_demo/analysis_options.yaml。既有回归若因本切片失败，先用 systematic-debugging 分析并修正本切片；确需修改列表外文件时，先补规划并重审。

## 5. 交互与技术设计

### 5.1 剪映与 Adobe 商业化交互对齐
- **即时切换语言与外观**：对齐剪映在当前编辑界面内切换设置，以及 Adobe Premiere Pro / After Effects 统一管理界面语言和外观的习惯。沿用前两刀的语言入口和现有外观入口；三个面板原地刷新，无需重启、重新打开面板或重新载入工程，不新增第二个语言入口。
- **默认简体中文完全兼容**：默认 zh-CN 的全部标题、按钮、徽标、Tooltip、语义标签、空状态、拼接标点和空格逐字保留，包括任务栏摘要 formatTaskBarPillSummary 中的「运行1」、任务栏「 ·失败」和互通损失报告的中文分号。默认中文下，当前显示 job.status.name（queued、running、paused、completed、failed、cancelled）和 note.status.name 的位置仍显示原值；其他语言按枚举翻译。下拉值和业务判断始终使用原枚举。
- **编辑历史**：对齐剪映顶部撤销/重做和 Adobe Premiere Pro「历史记录」面板。按时间顺序列出历史并高亮当前步骤，点击历史步骤可多步跳转。「撤销一步」「重做一步」和 jumpToHistoryIndex 行为不变；存在未应用面板会话时继续锁定并说明原因。RTL 不改变步骤顺序。
- **导出**：对齐剪映「选择预设 → 选择导出范围 → 导出」和 Adobe Media Encoder 渲染队列。保留整段 / 入点–出点、入队、执行、开始、暂停、恢复、取消、重试、清除、过期重新入队和页内交付检查。字幕烧录保持默认关闭，Web 与未接通状态的拒绝说明翻译后保持原含义。
- **后台任务**：对齐剪映和 Adobe 的页内任务进度。筛选、暂停全部、恢复全部、清理已完成、复制摘要及单任务操作保持原回调。播放优先暂停、依赖失败、失效任务不会被翻译成「可用」或「完成」，过期导出仍不静默重导。
- **状态保留**：切换语言或皮肤时保留滚动位置、任务栏 _expanded 与 _showPipelineView、任务中心 _filter、_showDemoJobs、已复制提示、互通格式、输入文本、导入预览和审片批注输入。不使用随语言变化的 Key；不写工程、不新增撤销记录、不清空 Redo 栈、不改变播放头或选区，不入队、不执行任务。

### 5.2 作用域与回退
1. 8 个公开组件分别检查 WorkbenchLocaleScope.maybeOf(context)：存在祖先作用域时，使用该存储的 chromeDirection 设置 Directionality，并通过 Builder 读取；不存在时使用 WorkbenchLocaleHost(store: WorkbenchLocaleStore.shared, builder: ...)。独立面板也能即时响应共享存储。
2. 原 build 主体放入 Builder，使翻译、方向和颜色都从作用域下方的 context 读取。UndoHistoryPanel 的 _ActionTouchButton、_HistoryStepRow 直接读取自己的 context。包裹层级不随语言变化，避免切换时丢失 State。
3. ProfessionalTaskBar 在 summary.totalCount == 0 && !_expanded 时继续保留 pro-task-bar-empty 空占位，并继续响应后续数据变化。
4. 面板不新增 attach/detach，不销毁共享存储。删除阻碍语言更新的 const 文案包装。独立挂载且共享存储为默认简体中文时显示原中文。
5. 三个 UI 文件导入 workbench_locale.dart 和 package:studio_i18n_a11y/studio_i18n_a11y.dart。新目录只依赖 studio_i18n_a11y 自身，不反向依赖 studio_editor_ui。

### 5.3 类型化目录

```dart
enum WorkbenchOpsKey {
  historyTitle,
  historyStatus,
  historyUndoOne,
  historyRedoOne,
  // 按第 5.4 节补全 history*、export*、interchange*、review*、task*
  taskFilterFailed,
}

final class WorkbenchOpsSegment {
  const WorkbenchOpsSegment(this.text, [this.argName]);
  final String text;
  final String? argName;
}

final class WorkbenchOpsCatalog {
  const WorkbenchOpsCatalog();

  static const Map<StudioUiLocale, Map<WorkbenchOpsKey, String>> tables = {
    StudioUiLocale.zhHans: zhHans,
    StudioUiLocale.en: en,
    StudioUiLocale.ja: ja,
    StudioUiLocale.es: es,
    StudioUiLocale.ar: ar,
  };

  // zhHans、en、ja、es、ar 为同类中的 static const Map<WorkbenchOpsKey, String>。
  static const Map<String, WorkbenchOpsKey> fixedTextKeys = {
    '任务中心': WorkbenchOpsKey.taskTitle,
  };

  String text(StudioUiLocale locale, WorkbenchOpsKey key,
      [Map<String, Object> args = const {}]) { ... }

  List<WorkbenchOpsSegment> segments(StudioUiLocale locale, WorkbenchOpsKey key,
      Map<String, Object> args) { ... }

  static StudioUiLocale resolveTag(String tag) { ... }
}
```

上表为接口示意；实现时为 fixedTextKeys 使用的每个键补齐枚举成员，并写全五个语言表。
- 简体中文对应既有 StudioUiLocale.zhHans。resolveTag 接受别名 zh-CN 并映射到 zhHans，接受 zh-Hans、en、ja、es、ar；未知标签回退默认 zhHans。不改变既有 StudioUiLocaleApi.fromBcp47，不新增另一套语言枚举。
- 每个枚举键在五种语言中都有非空译文，占位符集合完全一致。text 和 segments 只做单次插值，用户内容中的 {name} 原样显示。缺少参数时保留该占位符，不抛出影响界面的异常。
- 非中文数量表达采用「标签: 数值」或完整自然句，避免复数拼接错误。数值沿用 ASCII 十进制数字。
- 公开函数 formatTaskBarPillSummary(TaskCenterSummary summary) 保留原签名并继续返回原中文，供 background_task_pipeline_panel.dart 和既有测试使用；ProfessionalTaskBar 显示时调用 export_rail_taskbar.dart 内新增的私有本地化函数。
- UndoHistoryPanel.buildDeterministicSummaryText、ProfessionalRenderQueueCore.buildDeterministicSummaryText、BackgroundTaskCenterPanel.buildDeterministicTaskCenterSummary 是确定性诊断摘要；复制到剪贴板及 onSummaryCopied 的内容在所有语言下保持原样。

### 5.4 各面板文案范围

**编辑历史 UndoHistoryPanel**
- 标题「编辑历史」、状态「可撤销 N · 可重做 M」、「撤销一步」「重做一步」「收起历史面板」、面板会话锁定提示、默认会话名「参数面板」、空历史提示。
- 行角色「当前」「重做」「撤销」、「第 N 步 …」语义标签和「N片段/M轨」。
- WorkbenchHistoryStep.label 在默认中文下原样返回。其他语言仅在显示时匹配完整模式：撤销步 #N（A 片段 / B 轨道）、重做步 #N（A 片段 / B 轨道）、重做：ACTION（A 片段 / B 轨道）、非当前步骤的 ACTION（A 片段 / B 轨道），以及当前状态「当前状态」。ACTION 仅在精确命中固定词条时翻译，否则隔离后保留原文。
- 保留 Key：undo-history-panel、undo-history-status-badge、undo-history-panel-session-lock、undo-history-empty-notice、undo-history-close-btn、undo-history-step-undo-btn、undo-history-step-redo-btn、undo-history-step-N。

**导出栏与任务栏**
- ProfessionalRenderQueueCore：存储与能力说明、入队预设、「执行队列」、作业状态、进度、缓存命中 / 新编码 / 需真实编码、过期提示、重新入队及其语义、输出路径、错误，「开始」「暂停」「恢复」「取消」「重试」「清除」和队列结果。
- 队列约束异常目前通过 c.status('队列约束：…') 写入控制器。保持写入控制器的原始消息；本范围内显示该消息时翻译前缀并保留异常详情。控制器向其他外壳文件展示该消息的位置列为后续遗留。
- ProfessionalExportRail：导出标题、关闭、预设、导出范围、入点/出点及「未标」、字幕烧录说明与警告、revision 说明、交付检查。
- ProfessionalDeliveryCheckPanel：交付检查标题、返回导出、关闭。professionalDeliveryCheckWidgets 返回的其他文件子面板继承方向作用域，但其自身文案和颜色留待后续切片。
- ProfessionalTaskBar：队列摘要、管线依赖详情、展开/收起后台任务中心、任务栏摘要、导出数量、重新入队和作业状态。
- ProfessionalInterchangeRail：工程互通、保存和打开互通文件、无文件端口说明、粘贴工程文本、往返预览、导入前损失报告、应用导入。将 message 改为文件内私有类型化记录（目录键 + 参数），显示时再渲染；异步保存或打开文件期间切换语言，完成后的反馈使用当前语言。OTIO / FCPXML / EDL 格式标识、扩展名和序列化工程内容不翻译。
- ProfessionalReviewRail：审片与快照、批注输入、添加批注、解决、保存工程快照、查看结构化 Diff。批注正文和导出的 Markdown 不翻译，c.addReviewNote('playhead note') 等既有行为不改。
- 保留全部 57 个 Key，包括 pro-export-rail、pro-queue-enqueue-*、pro-queue-run、pro-queue-job-*、pro-export-range、pro-export-caption-burn、pro-delivery-check-*、pro-task-bar*、m4-taskbar-*、pro-interchange-* 和 p6-*。

**后台任务中心 BackgroundTaskCenterPanel**
- _overviewStatus 的异常、告警、运行中、已就绪、空闲；标题、汇总、播放暂停提示、复制成功提示。
- 演示模式、复制摘要、暂停/恢复全部、清理已完成、收起，以及这些按钮的 Tooltip 和语义标签。
- 7 个 TaskCenterFilter（all、running、queued、paused、stale、failed、finished）和 9 个 TaskCenterRowState 使用穷尽 switch 映射到目录键；manuallyPaused 与 throttledPaused 继续显示相同的「已暂停」及其译文。
- 每行的任务类型、标题、示例标记、状态、进度或「处理中」、原因，以及暂停导出、恢复导出、重新入队、重跑、重试、取消按钮及其 Tooltip。
- 任务类型按 task_kind.dart 中全部 BackgroundTaskKind.displayNameZh 固定值建立映射（如源媒体探测、智能预渲染、缩略图条、音频波形、高分代理转码、本地字幕识别、AI 人声分轨）及「后台任务」。导出任务标题按完整模板「导出渲染 · {outputName}」重组；其他 titleZh 仅精确匹配固定系统文案，或在后半部分等于 item.targetLabel 且前半部分为已知任务类型时重组，其余原样保留。
- 原因文本覆盖 task_center_view_model.dart 中的固定句和完整模板：工程已改需重新入队、导出失败、智能缓存命中、手动暂停、上游失效、依赖失败、等待前置任务、等待资源互斥、等待片段写锁、失败退避、导出降级暂停、执行器不可用，以及「；请返回原功能重新触发」后缀。
- 保留全部 22 个 Key，包括 background-task-center-panel、task-center-status-badge、task-center-copy-summary、task-center-filter-*、task-center-row-* 及各单任务操作 Key。

**外部消息通用规则**
- 默认 zh-CN 对所有外部消息原样显示。其他语言先精确匹配 fixedTextKeys，再匹配锚定的完整模板；禁止任意子串替换。
- renderQueueStorageNotice 的四种存储说明全部收录，已保存工程路径作为参数。renderExecutor.capabilityNote 可识别的固定能力说明收录到 fixedTextKeys。
- 未匹配的外部错误或诊断：显示本地化通用标签，后接原始详情并用 Unicode 隔离符包住。原始详情可能仍是服务返回的语言，记录为遗留边界，不丢弃错误信息。
- 文件路径、输出文件名、任务 ID、用户批注、工程数据和用户自定义名称不翻译、不改写存储数据。

### 5.5 五语种与 RTL

| 语言 | 界面方向 | 细节 |
| --- | --- | --- |
| zh-CN | LTR | 默认语言，100% 保留现有中文 |
| en | LTR | History、Undo、Redo、Export、Render queue、Task center |
| ja | LTR | 編集履歴、元に戻す、やり直し、書き出し、タスクセンター |
| es | LTR | 预留约 30% 文本长度增长，操作区使用 Wrap，长标签可通过 Tooltip 查看全文 |
| ar | RTL | 遵循 WorkbenchLocaleStore.chromeDirection，支持既有 RTL 预览 |

- 阿拉伯语下标题、状态和列表信息从起始侧（右）排列。Alignment.centerLeft 改为 AlignmentDirectional.centerStart，EdgeInsets.only(right: 4) 改为 EdgeInsetsDirectional.only(end: 4)。
- 撤销、重做图标在 RTL 下使用 Transform.flip(flipX: rtl, ...) 镜像；历史、关闭、锁定、刷新图标不镜像。时间线、进度条的媒体时间轴和预览画面不镜像。
- **技术文本 LTR**：文件路径、输出文件名、时间码、入出点数值、百分比、分辨率、宽高比例、帧率、任务 ID、格式标识和计数，使用 Directionality(textDirection: TextDirection.ltr, child: ...) 包裹。
- 阿拉伯语混合句子通过 WorkbenchOpsCatalog.segments 生成 Text.rich，技术参数放入 WidgetSpan，并由 Directionality(textDirection: TextDirection.ltr, ...) 包裹；一般用户参数使用 U+2068…U+2069 隔离。原 Key 保留在外层 Text 或控件上。默认 zh-CN 继续输出普通 Text，保持原查找结果。
- Tooltip 和 Semantics 只接受字符串，技术参数使用 U+2066…U+2069 隔离。
- 当前导出栏直接显示输出路径、输出名、预设标识、入出点数值、百分比和批注时间码；基线文件中没有独立的分辨率或宽高比例控件。本刀不新增这些控件，若展示此类值则统一使用同一 LTR 保护。任务中心原本不单独显示任务 ID；本刀为非中文任务行保留可访问的任务 ID 隔离显示（附加在现有状态下方的辅助文字），默认中文不增加该文字。
- 互通工程文本 pro-interchange-input 和导出的序列化文本 pro-interchange-export 使用 LTR；审片批注输入允许任意语言，保持默认文本方向。
- 窄屏和横屏下允许文字换行和 Wrap，保持各面板现有最大高度与滚动结构（编辑历史默认 240 dp、任务栏展开区 330 dp、任务中心 260/320 dp），避免 RenderFlex overflow。

### 5.6 动态皮肤
- 99 处 Color(EditingBayTokens.<颜色>) 全部改为当前构建位置的 Color(palette.<同名字段>)，其中 palette = EditingBayPalette.of(context)。_overviewStatus、_colorForState、_touchButton 和子组件接收当前 BuildContext 或 EditingBayPalette，不缓存旧皮肤颜色。
- 移除因颜色而失效的 const 修饰。间距、圆角、图标尺寸和 minTouch 继续使用 EditingBayTokens。
- ProfessionalInterchangeRail 与 ProfessionalReviewRail 的背景改为 Color(palette.surface)。各面板根部使用 DefaultTextStyle.merge 和 IconTheme.merge 提供动态 textPrimary，导出栏三个小节标题和分隔线同样设置动态颜色，确保 Light Studio 下没有残留静态深色表面或浅色文字。默认 darkPro 下额外设置的默认前景色须与原外观一致。
- 支持 darkPro、lightStudio、highContrastDark、highContrastLight × iceBlue、emerald、amber、coral。默认 darkPro + iceBlue 与原 EditingBay 色值一致；未挂主题扩展时 EditingBayPalette.of(context) 回退到该默认值。
- 切肤不改变语言、面板展开状态、任务或编辑数据。

## 6. 平台差异

| 平台 | 行为与验证 |
| --- | --- |
| Linux | 1440×900 桌面工作台；鼠标点击三个面板。云端 Linux 为主验证环境。 |
| Windows | 1440×900；Windows 输出路径（如 C:\exports\final.mp4）保持 LTR。仅组件测试模拟。 |
| macOS | 1440×900；从工作台顶部历史入口和导出入口操作。仅组件测试模拟。 |
| iOS | 320×740 窄屏；触控操作，检查热区 ≥48×48 dp。 |
| Android | 390×844 竖屏和 844×390 横屏；检查滚动与溢出。 |
| Web | 按宽度使用桌面或窄屏布局；保留浏览器存储说明。降低优先级，仅检查 Web-safe 和组件模拟。 |

## 7. 纯 RED → GREEN TDD 实施步骤

- [ ] **RED：** 4/4 审核通过后，只新增测试文件并编写 T1–T6。RED 阶段测试只导入基线已存在的库，通过真实界面文字、方向和颜色断言，确保失败来自缺少功能，而不是缺少新 API 的编译错误。
- [ ] 在 packages/studio_editor_ui 运行 flutter test --no-pub --concurrency=1 test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart，确认 6/6 因断言失败（+0 -6），记录输出。
- [ ] **GREEN 1：** 新建 workbench_ops_catalog.dart，录入全部五种翻译，并在 studio_i18n_a11y.dart 导出。
- [ ] **GREEN 2：** 接入 undo_history_panel.dart，运行 T1、T2。
- [ ] **GREEN 3：** 接入 background_task_center_panel.dart 和 export_rail_taskbar.dart，运行全部 T1–T6，达到 6/6 通过。
- [ ] **验证与送审：** 执行第 8 节串行回归和分析，把实际结果追加到本文档修改记录；提交后送 4/4 代码复审，未经复审不合入。

## 8. 真实交互测试与验证

夹具：在新测试文件内复制所需最小夹具，不导入其他测试文件：group_a_undo_history_panel_20261231_test.dart 的 _performUndoableEdit、export_rail_taskbar_b6_20261227_test.dart 的 ProfessionalWorkbenchController(DesktopWorkbenchSession())、background_task_center_panel_m37_20261226_test.dart 的 _enqueueJob。测试宿主持续显示现有 WorkbenchLanguagePickerBar，并点击 workbench-language-option-<bcp47> 切换语言；主题通过 ValueNotifier 调用 EditingBayTokens.themeDataFor(...) 切换。每个用例前后调用 WorkbenchLocaleStore.shared.resetForTest()。以下是 6 个独立用例，不把循环检查扩充成额外用例数量。

1. **T1 默认中文与编辑历史：** 默认 zh-CN 挂载 UndoHistoryPanel，创建两次编辑，断言「编辑历史」「可撤销 2 · 可重做 0」及原有 Key。点击 undo-history-step-undo-btn，切换英语再切回中文，断言 Redo 栈仍在；点击 undo-history-step-redo-btn 恢复，再点击第一条历史步骤，断言片段数量和当前步骤正确。调用 session.beginPanelSession(label: '调色') 后切换阿拉伯语，断言 undo-history-panel-session-lock 已翻译，撤销和跳转仍禁用。
2. **T2 五语种即时切换：** 挂载独立的 UndoHistoryPanel、ProfessionalExportRail 和 BackgroundTaskCenterPanel，读取共享存储；依次点击 English、日本語、Español、العربية、简体中文，断言三个面板同步变化，且没有新增编辑记录或导出作业。
3. **T3 导出、交付检查与互通：** 挂载 ProfessionalExportRail，点击 pro-queue-enqueue-h264 入队，选择「入点–出点」；切换日语和西班牙语，断言队列不变、导出范围仍为入点–出点、字幕烧录仍关闭。点击 pro-delivery-check-open 验证回调，再挂载 ProfessionalDeliveryCheckPanel 点击返回。挂载 ProfessionalInterchangeRail，向 pro-interchange-input 输入无效文本并点击往返预览，切换阿拉伯语后断言解析失败提示已翻译且输入内容不变。
4. **T4 任务栏与后台任务中心：** 在 ProfessionalTaskBar 准备失败作业并展开后台任务中心；点击 task-center-filter-failed，切换西班牙语后断言筛选保留。点击 task-center-copy-summary，断言剪贴板仍是确定性摘要；切换英语后已复制提示同步翻译。点击暂停全部和恢复全部，验证控制器状态。切换 m4-taskbar-tab-pipeline 后更改语言，断言仍停留在管线视图。
5. **T5 阿拉伯语 RTL 与多尺寸：** 依次在 1440×900、320×740、390×844、844×390 挂载面板并选择 العربية。断言编辑历史图标和标题位于右侧，任务筛选从右侧开始；检查带输出路径和进度的作业，以及任务 ID、百分比和计数所在的 Directionality 为 LTR。验证用户名内的 {name} 原样保留。断言无 RenderFlex overflow、无弹窗，主要操作热区 ≥48×48 dp。
6. **T6 动态皮肤与静态红线：** 依次挂载全部 8 个公开组件，选择西班牙语；切换 darkPro → lightStudio → highContrastDark → highContrastLight 并覆盖四种强调色。断言各面板背景、文字和状态色等于当前 EditingBayPalette，默认深色与原 EditingBayTokens 一致，正文对比度 ≥4.5:1，语言和队列数据不变。读取三个产品文件，断言不存在 EditingBayTokens 颜色字段引用、Color(0x...)、禁用的平台导入或弹窗调用；残留中文字面量仅允许写入控制器的原始诊断消息和用于识别外部消息的匹配模式。

### 串行回归
每个测试文件单独一个进程，按下列顺序执行：

```bash
cd packages/studio_i18n_a11y
dart analyze lib
dart test test/catalog_locale_a11y_test.dart
cd ../studio_editor_ui
flutter analyze --no-pub lib/undo_history_panel.dart lib/export_rail_taskbar.dart lib/background_task_center_panel.dart test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart
failed=0
for f in \
  test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart \
  test/group_a_undo_history_panel_20261231_test.dart \
  test/export_rail_taskbar_b6_20261227_test.dart \
  test/background_task_center_panel_m37_20261226_test.dart \
  test/background_task_b2_workbench_test.dart \
  test/background_task_b3_task_center_test.dart \
  test/background_task_b4_e2e_workbench_test.dart \
  test/background_task_pipeline_panel_b5_20261227_test.dart \
  test/capability_d7_interchange_render_20261228_test.dart \
  test/group_a_step3_t22_t23_workbench_20261228_test.dart \
  test/group_a_task_center_closure_job_ui_guard_20261230_test.dart \
  test/workbench_panel_mounting_m4_20261225_test.dart \
  test/i18n_main_workbench_wiring_20261231_test.dart \
  test/i18n_media_settings_20261231_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart; do
  flutter test --no-pub --concurrency=1 "$f" || failed=1
done
```

- 预期静态分析无问题，定向测试全部通过。失败时记录并区分本切片引入的问题和基线既有问题，不忽略失败。
- 检查 git diff 仅含第 4 节文件。若 Flutter 自动改写 apps/studio_demo/analysis_options.yaml，只还原本次测试造成的该文件变化。
- 这些是本切片定向测试，不恢复暂停中的全量测试。

## 9. 后续路线

后续仍按独立切片规划并送审：应用根节点持久化与跟随系统；检查器和预览；交付检查内部子面板；background_task_pipeline_panel.dart；预制资源和模板；离线重连与归档；音频、字幕和跨端面板；控制器写往其他外壳的诊断文案；剩余外部诊断及母语审校。回滚本切片提交即可，无数据迁移。

## 附录：核心五语种术语

第 5.4 节其余文案在实现时按同一术语补齐五种完整翻译，缺少任一语言不得送审。

| 键 | zh-CN | en | ja | es | ar |
| --- | --- | --- | --- | --- | --- |
| historyTitle | 编辑历史 | History | 編集履歴 | Historial de edición | سجل التحرير |
| historyUndoOne | 撤销一步 | Undo one step | 1ステップ元に戻す | Deshacer un paso | تراجع خطوة واحدة |
| historyRedoOne | 重做一步 | Redo one step | 1ステップやり直す | Rehacer un paso | إعادة خطوة واحدة |
| historyCurrent | 当前 | Current | 現在 | Actual | الحالي |
| exportTitle | 导出 | Export | 書き出し | Exportar | تصدير |
| exportRunQueue | 执行队列 | Run queue | キューを実行 | Ejecutar cola | تشغيل قائمة الانتظار |
| exportRange | 导出范围 | Export range | 書き出し範囲 | Rango de exportación | نطاق التصدير |
| exportDeliveryCheck | 交付检查 | Delivery check | 納品チェック | Comprobación de entrega | فحص التسليم |
| exportReenqueue | 重新入队 | Requeue | キューに再追加 | Volver a poner en cola | إعادة الإدراج في قائمة الانتظار |
| interchangeTitle | 工程互通 | Project interchange | プロジェクト交換 | Intercambio de proyectos | تبادل المشاريع |
| reviewTitle | 审片与快照 | Review and snapshots | レビューとスナップショット | Revisión e instantáneas | المراجعة واللقطات |
| taskTitle | 任务中心 | Task center | タスクセンター | Centro de tareas | مركز المهام |
| taskPauseAll | 暂停全部 | Pause all | すべて一時停止 | Pausar todo | إيقاف الكل مؤقتًا |
| taskResumeAll | 恢复全部 | Resume all | すべて再開 | Reanudar todo | استئناف الكل |
| taskClearFinished | 清理已完成 | Clear finished | 完了済みを消去 | Borrar finalizadas | مسح المهام المنتهية |
| taskCopySummary | 复制摘要 | Copy summary | 概要をコピー | Copiar resumen | نسخ الملخص |
| taskStale | 已失效 | Outdated | 無効 | Desactualizada | قديمة |

## 文档修改记录

| 版本 | 日期（UTC+8） | 改前 | 改后 | 原因 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | 无第三刀规划；第一、二刀未接入编辑历史、导出栏与任务栏、后台任务中心 | 新增这三个文件的五语种、RTL 与 M47 动态皮肤规划，含防撞车核对和 T1–T6 | 延续全站多语言接入与多皮肤动态令牌，避开在途切片 |

### R2 编码与测试实证（2026-12-31 UTC+8）
- **4/4 审查放行后严格执行纯 RED → GREEN TDD**：
  - 纯 RED（零改 `lib/`，仅新增 `test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart`）：`PURE_RED_EXIT_CODE=1`（T1–T6 全部编译通过并纯因缺失五语种/RTL/动态皮肤行为失败，`+0 -6`）。
  - GREEN 实现严格 7 文件边界：新增纯 Dart 类型化五语种目录 `packages/studio_i18n_a11y/lib/workbench_ops_catalog.dart` 并于 `studio_i18n_a11y.dart` 导出；升级 `undo_history_panel.dart`、`export_rail_taskbar.dart`（全部 6 个公开组件）与 `background_task_center_panel.dart` 支持 `zh-CN`/`en`/`ja`/`es`/`ar` 即时切换、阿拉伯语 RTL（含撤销/重做图标镜像与路径/时间码/百分比/计数/任务 ID 的 LTR 隔离）及 M47 `EditingBayPalette.of(context)` 全量动态皮肤（静态 `EditingBayTokens` 颜色常量与 `Color(0x...)` 全部清零，浅色与高对比浅色对比度 `>= 4.5:1`，默认 `zh-CN` 文案与全部 87 个既有 Key 100% 保留）。
- **静态分析**：
  - `dart analyze lib/workbench_ops_catalog.dart lib/studio_i18n_a11y.dart` → **`No issues found!`**
  - `flutter analyze --no-pub lib/undo_history_panel.dart lib/export_rail_taskbar.dart lib/background_task_center_panel.dart test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart` → **`No issues found!`**
- **串行回归（`--concurrency=1`，单文件独立进程，`--timeout=30s`）**：
  - `studio_i18n_a11y/test/catalog_locale_a11y_test.dart` → `8/8`
  - `test/full_app_i18n_slice3_undo_export_taskcenter_20261231_test.dart` → `6/6`
  - `test/group_a_undo_history_panel_20261231_test.dart` → `6/6`
  - `test/export_rail_taskbar_b6_20261227_test.dart` → `5/5`
  - `test/background_task_b3_task_center_test.dart` → `4/4`
  - `test/background_task_center_panel_m37_20261226_test.dart` → `5/5`
  - `test/i18n_main_workbench_wiring_20261231_test.dart` → `6/6`
  - `test/i18n_media_settings_20261231_test.dart` → `8/8`
  - `test/workbench_dynamic_theme_tokens_m47_20261231_test.dart` → `5/5`
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart` → `3/3`
  - 合计：**`56/56 All tests passed!`**（限云端 Linux 静态核对与串行组件测试口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返）。
