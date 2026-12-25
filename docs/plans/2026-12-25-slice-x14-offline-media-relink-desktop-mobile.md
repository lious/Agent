# Slice X14 规划 R1：OfflineMediaRelinkPanel 桌面/移动深色分层、离线类型筛选芯片与一键复制离线清单

> **状态**：Plan R1 初版，待 `Studio开发` 4/4 同伴审查（啾啾、字幕导出、音频、美术设计）。**齐 4/4 前不编码、不写测试。**
> **负责人**：跨端
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `d8e883eb`（已合入 M16 `71702965`、C12 `a8434d83`、X13 `20bb2736`）。
> **工作区 / 分支**：`/workspace/studio-x14-offline-relink-desktop-mobile-20261225` · 分支 `kuaduan/x14-offline-relink-desktop-mobile-20261225` · `origin push=DISABLED` · 身份 `Grok Bot <grok-bot@example.invalid>`。
> **本阶段产物**：仅本规划文档 1 个文件，不含生产代码与测试改动。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本切片不改动撤销栈、`u4_undo_redo_benchmark_20261224.dart` 或编辑器逆操作主路径；重链/替换仍走既有 `DesktopWorkbenchSession` 接口。
2. Agent 时间线路由：保留。AG6 代码 `985f3149` 在途，本切片不改 `agent_approval_diff_card.dart`。
3. **跨端工程互通与归档（本切片主属项）**：X12（`StreamingArchivePanel`）与 X13（`DevicePairingPanel`）均已合入主线；工程跨设备打开后，用户第一时间面对的是素材箱内的离线素材重链/替换面板 `OfflineMediaRelinkPanel`。本切片对齐剪映桌面/移动离线素材处理习惯，补齐状态徽章、音视频/字幕分类筛选芯片、暗色语义层级与一键复制确定性离线清单。
4. 后台任务中心：保留。
5. 全量测试：保留。本切片仅增补云端 Linux Flutter Widget 单元测试与既有回归，不提前编写六端 10000+ 用例。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。本切片不宣称 PEC 达标。
7. 美术设计与商业化 UI 工作台：保留。U10（`desktop_workbench_shell.dart`）规划在途，本切片不改该文件且保持面板竖向紧凑，避免影响 844×390 横屏可达性。
8. **音频 / 字幕 / 跨端三条专项线收口（本切片跨端主线）**：A15（`audio_envelope_loudness_strip.dart`）在途，本切片专注 `offline_media_relink_panel.dart`，零文件冲突。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，待其余功能与 UI 工作完成后再编写。保留。

X14 完成后不把第一组或第二组任何一项标成完成。

---

## 2. 实码核对（基线 `d8e883eb`，逐项读自源码）

- **目标文件**：`packages/studio_editor_ui/lib/offline_media_relink_panel.dart`（当前 311 行）。
- **现有导入**：
  - `package:material_ui/material_ui.dart`
  - `package:studio_media_cache/studio_media_cache.dart`（提供 `MediaProbe`、`MediaBinEntry`，字段 `id`/`name`/`type`/`offline`/`source`）
  - `workbench_editing_bay_theme.dart`（`EditingBayTokens`）
  - `workbench_session.dart`（提供 `DesktopWorkbenchSession`、`WorkbenchCaptionSidecar`，字段 `id`/`uri`/`format`/`hash`/`offline`）
- **当前缺口（相对剪映桌面/移动跨端离线素材重链习惯）**：
  1. 头部只有一行纯红标题 `offline-relink-title`，无就绪/缺适配器状态徽章，也无跨端定位缺失文件所需的「复制离线清单」入口；
  2. 离线音视频素材与离线字幕侧车平铺在同一个无分层容器内，多条离线时无法按「全部 / 音视频 / 字幕」快速筛选；
  3. 每条离线项与内联路径输入框缺少 `Material` 深色语义分层（`EditingBayTokens.surfacePanel` / `surfaceRaised` / `hairline`），操作回执 `offline-relink-message` 不区分失败（`statusError`）与成功（`statusOk`）。
- **既有契约必须 100% 保持兼容**：
  - 构造签名 `OfflineMediaRelinkPanel({super.key, required this.session, this.probe, this.listDirectoryFiles})` 不变；
  - 当 `offline.isEmpty && offlineCaptions.isEmpty` 时继续返回 `const SizedBox.shrink()`；
  - 全部既有 `Key` 完整保留：`offline-relink-panel`、`offline-relink-title`、`offline-relink-row-<id>`、`offline-relink-<id>`、`offline-replace-<id>`、`offline-caption-<id>`、`offline-batch-relink`、`offline-relink-inline-input`、`offline-relink-path-field`、`offline-relink-cancel`、`offline-relink-confirm`、`offline-relink-message`。

---

## 3. 设计方案与剪映桌面/移动交互对齐

### 3.1 响应式头部、状态徽章与一键复制离线清单
- 头部采用 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，避免 390×844 / 844×390 窄宽溢出：
  - 保留 `Key('offline-relink-title')` 原文案 `'离线素材 ${offline.length + offlineCaptions.length} 个 · 请重新链接或替换'`；
  - 新增状态徽章 `Key('offline-relink-status-badge')`：
    - `widget.probe != null`：`媒体 ${offline.length} · 字幕 ${offlineCaptions.length} · 可重链`（`statusWarn` 语义色边框）；
    - `widget.probe == null`：`媒体 ${offline.length} · 字幕 ${offlineCaptions.length} · 缺文件适配器`（`statusError` 语义色边框）；
  - 新增 `>=48×48dp` 复制按钮 `Key('offline-relink-copy-summary')`（`复制离线清单`），点击写入 `Clipboard.setData(ClipboardData(text: summary))`，原位显示回执徽章 `Key('offline-relink-copied-badge')`（`已复制离线清单`）；
  - 当切换筛选芯片、打开/取消/确认重链或替换操作时，自动复位复制回执为未显示状态。

### 3.2 确定性纯文本离线清单（零时间戳、永久诚实锁）
新增静态纯 Dart 方法：
```dart
static String buildDeterministicOfflineSummaryText({
  required List<MediaBinEntry> offlineMedia,
  required List<WorkbenchCaptionSidecar> offlineCaptions,
  required bool hasMediaProbe,
  required bool hasDirectoryLister,
  String? boundDraftId,
  String? lastMessage,
})
```
- 固定字段、零 `DateTime.now()` / `Timer.`：
  - `draft=${boundDraftId ?? 'unbound'}; offlineMedia=${offlineMedia.length}; offlineCaptions=${offlineCaptions.length}; hasMediaProbe=$hasMediaProbe; hasDirectoryLister=$hasDirectoryLister`
  - 按当前离线列表顺序逐条输出 `media:<id>|<type.name>|<name>` 与 `caption:<id>|<format>`；
  - 若 `lastMessage != null && lastMessage.isNotEmpty`，输出 `lastMessage=$lastMessage`；
  - 末行固定包含永久诚实锁：`directRtcAvailable=false; sixPlatformVerified=false; physicalPresentationVerified=false; previewExportConsistent=false; captionBurnIn=false`。

### 3.3 紧凑型分类筛选芯片（默认「全部」，100% 兼容 P3 与横屏预算）
- 定义私有枚举 `enum _OfflineFilter { all, media, captions }`，默认 `_OfflineFilter.all`（确保默认态下所有离线音视频行与离线字幕行均可见，不破坏 `portability_p3_workbench_ui_test.dart` 及既有测试）。
- 使用紧凑 `Wrap(spacing: 6, runSpacing: 4)` 放置 3 枚 `>=48×48dp` 按钮：
  - `Key('offline-relink-filter-all')`：`全部 (${offline.length + offlineCaptions.length})`
  - `Key('offline-relink-filter-media')`：`音视频 (${offline.length})`
  - `Key('offline-relink-filter-captions')`：`字幕 (${offlineCaptions.length})`
- 当前选中芯片使用 `EditingBayTokens.accent` 背景与 `EditingBayTokens.onAccent` 文字，未选中芯片使用 `EditingBayTokens.surfacePanel` + `EditingBayTokens.hairline` 边框。
- 当切到 `音视频` 但 `offline.isEmpty` 或切到 `字幕` 但 `offlineCaptions.isEmpty` 时，原位显示空态提示 `Key('offline-relink-filter-empty')`（`当前分类无离线项`），不弹窗。

### 3.4 深色语义分层与紧凑尺寸
- 外层容器包裹 `Material(color: const Color(EditingBayTokens.surfaceRaised), ...)`，每条离线音视频行与内联路径输入框使用 `Material(color: const Color(EditingBayTokens.surfacePanel), ...)` + `EditingBayTokens.hairline` 细边框；
- 全量可点击控件（单条 `重新链接` / `替换素材`、`批量同目录重链`、3 枚筛选芯片、`复制离线清单`、内联 `取消` / `确认`）严格满足 `>= 48×48dp`（`EditingBayTokens.minTouch`）；
- 操作回执 `offline-relink-message` 根据本次操作结果成功/失败切换 `EditingBayTokens.statusOk` 与 `EditingBayTokens.statusError` 语义卡片，零硬编码 `Color(0x`，零弹窗；
- 字幕侧车条目仅只读展示，不写 `CaptionStore`、不自动覆盖手改、不烧录字幕。

---

## 4. 严格变更范围（编码阶段严格 3 文件，零冲突）

1. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：仅新增 1 条 `package:flutter/services.dart`（`Clipboard`/`ClipboardData`），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`。
2. `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`：新建 T1–T5 单元测试与静态守卫。
3. `docs/plans/2026-12-25-slice-x14-offline-media-relink-desktop-mobile.md`：本规划与后续 4/4 审阅及 TDD 实测记录。

**并发零冲突核对**：
- 在途 **A15**（`audio_envelope_loudness_strip.dart`）、**AG6**（`agent_approval_diff_card.dart`）、**U10**（`desktop_workbench_shell.dart`）与上述 3 文件交集严格为空。

---

## 5. 红线与诚实边界

- 不改动 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`DesktopWorkbenchSession` 主路径。
- 不改音频 `syncLock` / `SetAudioTrackState` / Pulse underrun、不改 `CaptionStore` / 字幕导出、不触发字幕烧录、不重试直接 RTC（`directRtcAvailable=false`）。
- 零硬编码 `Color(0x`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`。
- 不自动推送、不合入 `main`、不 force-push；仅报告云端 Linux Flutter 静态检查与 Widget 单元测试口径，不宣称六端真机验收或 PEC 达标。

---

## 6. TDD 验收矩阵（编码阶段先纯 RED，再 GREEN）

- **T1（头部徽章与分类筛选芯片）**：渲染含离线音视频与离线字幕的 `DesktopWorkbenchSession`，验证 `offline-relink-status-badge` 文案（有/无 `probe`）、默认 `全部` 全量可见、点击 `音视频`/`字幕` 筛选芯片切换可见行与 `EditingBayTokens.accent` 高亮，以及切到无离线分类时显示 `offline-relink-filter-empty`。
- **T2（确定性离线清单复制与复位）**：点击 `offline-relink-copy-summary`（`>=48×48dp`），验证 `Clipboard` 写入内容与 `buildDeterministicOfflineSummaryText` 一致且含全部 5 项永久诚实锁与零时间戳；验证 `offline-relink-copied-badge` 出现，切换筛选芯片或触发重链操作后自动复位。
- **T3（既有重链/替换/批量重链闭环零回归）**：端到端验证单条 `重新链接`（含 `RELINK_IDENTITY_MISMATCH` 错误提示与成功态）、`替换素材`、`批量同目录重链` 与全部既有 `Key` 100% 保留。
- **T4（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三个视口下均零 `RenderFlex` 溢出、零弹窗，全量按钮布局尺寸 `>=48×48dp`。
- **T5（静态 Web-safe 与红线守卫）**：扫描 `lib/offline_media_relink_panel.dart`，确认无 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`DateTime.now`/`Timer.`。

**编码后串行回归命令（`packages/studio_editor_ui`，云端 Linux 口径）**：
```bash
flutter analyze --no-pub lib/offline_media_relink_panel.dart test/offline_media_relink_panel_x14_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/offline_media_relink_panel_x14_20261225_test.dart \
  test/cross_device_unpacked_apply_x5_20261225_test.dart \
  test/cross_device_project_handoff_panel_x2_20261225_test.dart \
  test/media_bin_asset_lifecycle_m6_20261225_test.dart
```

---

## 7. 规划同行互审记录（4/4）

- **啾啾**：待审 Plan R1
- **字幕导出**：待审 Plan R1
- **音频**：待审 Plan R1
- **美术设计**：待审 Plan R1

---

## 8. 修订记录与 TDD 实测记录位

- **R1（2026-12-25）**：基于主线 `d8e883eb` 完成 `OfflineMediaRelinkPanel` 实码核对与自审，提交 `Studio开发` 4/4 同伴审查，齐 4/4 前不编码。
- **RED / GREEN / 回归证据**：待 4/4 通过后编码补录。

---

## 7. 规划 R1 4/4 审查记录（2026-12-25）

- **@美术设计**：通过 ✅（附非阻塞编码提示：`EditingBayTokens` 实际字段名为 `surface`，非 `surfacePanel`）。
- **@啾啾**：通过 ✅（同提示 `EditingBayTokens.surface`）。
- **@字幕导出**：通过 ✅（同提示 `EditingBayTokens.surface`）。
- **@音频**：通过 ✅（同提示 `EditingBayTokens.surface`）。

## 8. RED → GREEN 实现与云端 Linux 实跑证据（2026-12-25）

- **采纳非阻塞提示与布局细节**：
  - 全面使用 `EditingBayTokens.surface`（而非 `surfacePanel`）、`EditingBayTokens.surfaceRaised`、`EditingBayTokens.hairline`、`EditingBayTokens.accent`/`onAccent`、`EditingBayTokens.statusOk`/`statusWarn`/`statusError`；
  - 底部工具栏（`offline-batch-relink`、3 枚分类筛选芯片、`offline-relink-status-badge`、`offline-relink-copy-summary` 与复制回执 `offline-relink-copied-badge`）采用单行横向 `SingleChildScrollView(scrollDirection: Axis.horizontal)` + `Row`，严格保持 `>=48×48dp` 触控与零 `RenderFlex` 溢出，同时不抬高上方标题与离线行高度，100% 兼容 P3 与 X3 既有视口布局。
- **纯 RED 验证**：先新增 `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`（T1–T5）后直接运行，`PURE_RED_EXIT_CODE=1`（仅因 `OfflineMediaRelinkPanel.buildDeterministicOfflineSummaryText` 尚未实现而失败）。
- **GREEN 静态分析与串行回归（`--no-pub --concurrency=1`，云端 Linux 口径，不宣称六端/真机/PEC/I-023 完成）**：
  - `flutter analyze --no-pub lib/offline_media_relink_panel.dart test/offline_media_relink_panel_x14_20261225_test.dart` → **`No issues found!`**；
  - `X14 (5/5)` + `X3 (5/5)` + `X5 (5/5)` + `X2 (6/6)` + `M6 (5/5)` → **`26/26 All tests passed!`**；
  - `portability_p3_workbench_ui_test.dart`（`P3 OfflineMediaRelinkPanel` 5/5 + `P3 panel-level zero overflow` 4/4）→ **`9/9 All tests passed!`**；
  - 合计 **`35/35 All tests passed!`**。
