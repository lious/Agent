# Slice X35: `OfflineMediaRelinkPanel` 剪映式深色无障碍打磨 实施规划（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development & superpowers:verification-before-completion when executing after 4/4 peer approval. Do NOT write `.dart` code before 4/4 review (`@啾啾`、`@字幕导出`、`@音频`、`@美术设计`) approves this plan.

**Goal:** 在严格保留既有键名、控件类型契约与 Group A Step 2 R4 重链/替换/批量同目录重链业务逻辑的前提下，对 `packages/studio_editor_ui/lib/offline_media_relink_panel.dart` 完成剪映（CapCut / Jianying）风格深色无障碍打磨：公开静态 `Key` 常量与按 ID 键构造函数、补齐可选 `onSummaryCopied` 回执回调、为 5 处动态提示/状态面补齐 `Semantics(liveRegion: true)`、为全部交互控件补齐 `MergeSemantics + Semantics(button, enabled, selected)`、为 4 处内层 `Material` 补齐 `clipBehavior: Clip.antiAlias`、并在 `didUpdateWidget` 补齐零 `Timer.` 复制徽章复位。

**Architecture:** 仅修改既有 `OfflineMediaRelinkPanel`（`packages/studio_editor_ui/lib/offline_media_relink_panel.dart`），零新增 import、零弹窗、零跨层依赖、100% Web-safe，完全遵循 `EditingBayTokens` 令牌与既有内联路径输入卡流。

**Tech Stack:** Flutter 3.32+ (`package:material_ui/material_ui.dart`, `package:flutter/services.dart`, `dart:ui` `Tristate` in tests), `EditingBayTokens`, `DesktopWorkbenchSession`.

---

## 一、全局双总清单（原文保留）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 Slice X35 归属项：离线媒体重链面板无障碍与深色视觉收口**）
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台（**本切片 Slice X35 协同项：剪映式深色无障碍一致性**）
3. 音频/字幕/跨端三条专项线收口（**本切片 Slice X35 归属项：跨端专项线收口**）
4. 六端全量可视化交互测试

---

## 二、剪映（CapCut / Jianying）交互对齐与诚实口径

1. **内联零弹窗**：离线素材单条「重新链接 / 替换素材」与「批量同目录重链」全部在面板内联路径卡完成，绝不使用 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **深色令牌与清晰层次**：全部背景、边线、状态色与文字色继续使用 `EditingBayTokens`（零硬编码 `Color(0x`）；外层与 4 处内层 `Material` 统一 `clipBehavior: Clip.antiAlias` 与 `BorderRadius.circular(EditingBayTokens.cardRadius)`；所有可点目标保持 `>= 48×48dp`（`EditingBayTokens.minTouch`）。
3. **屏幕阅读器与键盘无障碍**：
   - 5 处动态状态/提示面统一包裹 `Semantics(liveRegion: true)`：缺适配器提示（`noProbeNoticeKey`）、分类筛选空态（`filterEmptyKey`）、离线状态徽章（`statusBadgeKey`）、复制回执徽章（`copiedBadgeKey`）、内联操作结果/错误卡（`messageKey`）。
   - 3 枚分类筛选芯片（全部 / 音视频 / 字幕）与全部操作按钮（行内「重新链接」「替换素材」、内联「取消」「确认」、工具栏「批量同目录重链」「复制离线清单」）统一包裹 `MergeSemantics` + `Semantics(button: true, enabled: ..., selected: ...)`。
4. **诚实锁与边界声明**：
   - 完整保留 `OfflineMediaRelinkPanel.permanentHonestyLocks`（`directRtcAvailable=false; sixPlatformVerified=false; physicalPresentationVerified=false; previewExportConsistent=false; captionBurnIn=false`）与零时钟 `buildDeterministicOfflineSummaryText`。
   - 本切片验证仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 三、严格 3 文件改动边界与零冲突核对

仅允许触碰以下 **3 个文件**（零新增 import，不动任何 barrel、schema、主题定义或队友文件）：
1. `docs/plans/2026-12-31-slice-x35-offline-media-relink-panel-polish.md`（本规划文档）
2. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`
3. `packages/studio_editor_ui/test/offline_media_relink_panel_x35_20261231_test.dart`（新增 T1–T5）

- 基线：`origin/feat/studio-foundation-20261125` @ `009c3f7b`
- 与在途切片零文件冲突：不触碰 `media_bin_panel.dart`（`@啾啾` 素材箱规划 `0e1205ed`）、不触碰快捷键文件（`@啾啾` `554e5464`）、不触碰 `audio_i023_underrun_phase_strip.dart`（`@音频` A31 `47d03758`）、不触碰字幕/美术文件。

---

## 四、具体接口与实现设计

### 4.1 公开静态 `Key` 常量与辅助构造（100% 沿用既有字符串，兼容全部旧测）

在 `OfflineMediaRelinkPanel` 上新增：
- `static const Key panelKey = Key('offline-relink-panel');`
- `static const Key titleKey = Key('offline-relink-title');`
- `static const Key noProbeNoticeKey = Key('offline-relink-no-probe-notice');`
- `static const Key filterEmptyKey = Key('offline-relink-filter-empty');`
- `static const Key inlineInputKey = Key('offline-relink-inline-input');`
- `static const Key pathFieldKey = Key('offline-relink-path-field');`
- `static const Key cancelButtonKey = Key('offline-relink-cancel');`
- `static const Key confirmButtonKey = Key('offline-relink-confirm');`
- `static const Key batchRelinkButtonKey = Key('offline-batch-relink');`
- `static const Key filterAllKey = Key('offline-relink-filter-all');`
- `static const Key filterMediaKey = Key('offline-relink-filter-media');`
- `static const Key filterCaptionsKey = Key('offline-relink-filter-captions');`
- `static const Key statusBadgeKey = Key('offline-relink-status-badge');`
- `static const Key copySummaryButtonKey = Key('offline-relink-copy-summary');`
- `static const Key copiedBadgeKey = Key('offline-relink-copied-badge');`
- `static const Key messageKey = Key('offline-relink-message');`
- `static Key rowKeyFor(String mediaId) => Key('offline-relink-row-$mediaId');`
- `static Key relinkButtonKeyFor(String mediaId) => Key('offline-relink-$mediaId');`
- `static Key replaceButtonKeyFor(String mediaId) => Key('offline-replace-$mediaId');`
- `static Key captionKeyFor(String captionId) => Key('offline-caption-$captionId');`

**关键上游测试契约保持（已核对 `group_a_step2_relink_panel_r4_20261228_test.dart` 与 `offline_media_relink_panel_x14_20261225_test.dart`）**：
- `confirmButtonKey` 必须继续直接挂在 `FilledButton` 上（外层再包 `MergeSemantics + Semantics(button: true, enabled: !_busy)`），确保 `tester.widget<FilledButton>(find.byKey(const Key('offline-relink-confirm')))` 100% 兼容。
- `messageKey` 必须继续直接挂在 `Text` 上（外层再包 `Semantics(liveRegion: true)`），确保 `tester.widget<Text>(find.byKey(const Key('offline-relink-message')))` 100% 兼容。
- `statusBadgeKey` / `copiedBadgeKey` 继续挂在 `_buildBadge` 的 `Container` 上（外层包 `Semantics(liveRegion: true)`）。
- `filterAllKey` / `filterMediaKey` / `filterCaptionsKey` 继续挂在芯片 `InkWell` 上（外层包 `MergeSemantics + Semantics(button: true, enabled: true, selected: selected)`）。

### 4.2 可选 `onSummaryCopied` 回执回调与 `didUpdateWidget` 零 `Timer.` 复位

- 构造函数新增可选命名参数 `this.onSummaryCopied`（类型 `final ValueChanged<String>? onSummaryCopied;`）。
- `_copySummary` 在 `await Clipboard.setData(ClipboardData(text: text));` 之后，若 `mounted`，先 `setState(() => _copiedSummary = true);` 再调用 `widget.onSummaryCopied?.call(text);`。
- 新增 `didUpdateWidget(covariant OfflineMediaRelinkPanel oldWidget)`：当 `oldWidget.session != widget.session || oldWidget.probe != widget.probe || oldWidget.listDirectoryFiles != widget.listDirectoryFiles` 且 `_copiedSummary` 为 `true` 时复位 `_copiedSummary = false`（零 `Timer.`）。

### 4.3 5 处 `Semantics(liveRegion: true)` 与 4 处内层 `Material(clipBehavior: Clip.antiAlias)`

- 5 处动态面：`noProbeNoticeKey`、`filterEmptyKey`、`statusBadgeKey`、`copiedBadgeKey`、`messageKey`，均包裹 `Semantics(liveRegion: true, child: ...)`。
- 4 处内层 `Material`（媒体离线行、字幕离线行、内联路径输入卡、结果消息卡）补齐 `clipBehavior: Clip.antiAlias`。
- 不改动 `_confirm` / `_effectiveProjectRoot` / `_describe` / 重链与替换事务逻辑。

---

## 五、TDD 实施与验证计划（审批齐 4/4 后执行）

### Step 1（纯 RED，零 `lib/` 改动）
新增 `packages/studio_editor_ui/test/offline_media_relink_panel_x35_20261231_test.dart`，包含 5 项测试：
- **T1**：公开静态 `Key` 常量与 `rowKeyFor`/`relinkButtonKeyFor`/`replaceButtonKeyFor`/`captionKeyFor` 值与旧 `Key(...)` 完全一致；外层及 4 处内层 `Material` 具备 `Clip.antiAlias`；5 处动态提示/状态面均暴露 `Semantics(liveRegion: true)`。
- **T2**：3 枚筛选芯片（`filterAllKey` / `filterMediaKey` / `filterCaptionsKey`）与 6 类操作按钮（`relink` / `replace` / `cancel` / `confirm` / `batchRelink` / `copySummary`）均包裹 `MergeSemantics` 且正确暴露 `button`、`enabled`、`selected`（使用 `dart:ui` `Tristate.isTrue` / `Tristate.isFalse`，`SemanticsHandle` 在测试返回前显式 `dispose()`）。
- **T3**：零时钟 `buildDeterministicOfflineSummaryText` 含 `permanentHonestyLocks`；点击 `copySummaryButtonKey` 写入剪贴板、触发 `onSummaryCopied` 并显示 `copiedBadgeKey`；经筛选切换、打开内联操作、以及 `didUpdateWidget`（更换 `probe`）均无 `Timer.` 自动复位 `copiedBadgeKey`。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、所有交互热区 `>= 48×48dp`。
- **T5**：静态红线与 Web-safe 守卫（零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `\bDialog\b` / `showModalBottomSheet` / `DateTime.now` / `Timer.` / `package:studio_sdk/studio_sdk.dart`，包含 `Clip.antiAlias`、`MergeSemantics`、`liveRegion: true`、`permanentHonestyLocks`）。

运行 `flutter test --no-pub test/offline_media_relink_panel_x35_20261231_test.dart`，记录 `X35_PURE_RED_EXIT_CODE=1`。

### Step 2（GREEN 实现 + 全量回归）
按第四节最小改动实现 `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`，运行：
1. `flutter analyze --no-pub lib/offline_media_relink_panel.dart test/offline_media_relink_panel_x35_20261231_test.dart` → `No issues found!`
2. 串行 4 文件回归（`--concurrency=1`）：
   - `test/offline_media_relink_panel_x35_20261231_test.dart`（5）
   - `test/offline_media_relink_panel_x14_20261225_test.dart`
   - `test/group_a_step2_relink_panel_r4_20261228_test.dart`
   - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3）

---

## 六、文档修改记录

| 版本 | 日期 | 修改内容 | 审查状态 |
| --- | --- | --- | --- |
| R1 | 2026-12-31 | 基于 `009c3f7b` 初稿完成，含双总清单、剪映对齐、3 文件边界、上游测试契约核对与 T1–T5 TDD 规划 | 待 4/4 只读审查 |
| R2 | 2026-12-31 | 补录 R1 4/4 只读过审（`@啾啾`、`@美术设计`、`@字幕导出`、`@音频`）与纯 RED（`X35_PURE_RED_EXIT_CODE=1`）→ GREEN 实证：`flutter analyze --no-pub` `No issues found!`，串行 4 文件回归（X35 `5` + X14 `5` + Group A Step 2 R4 `7` + EditingBayTokens `3`）`20/20 All tests passed!`（限云端 Linux 口径） | 代码待 4/4 独立只读复测 |
