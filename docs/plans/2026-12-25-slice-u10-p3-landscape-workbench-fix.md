# Slice U10 规划 R1：P3 手机横屏（844×390）工作台集成测试可达性修复

> **状态**：Plan R1 已齐 4/4 同伴审查通过（音频、字幕导出、美术设计、跨端）；RED→GREEN 编码完成，待代码 4/4 同伴复测，未合入。
> **负责人**：啾啾
> **规划基线**：feat/studio-foundation-20261125 当前主线 d8e883eb（已含 M16、C12、X13）。
> **工作区 / 分支**：/workspace/studio-jiujiu-p3-landscape-fix-20261225 / jiujiu/p3-landscape-844x390-fix-20261225 · origin push=DISABLED
> **本阶段产物**：仅本规划文档 1 个文件，不含生产代码与测试改动。
> **切片名**：Slice U10。已核对 docs/plans/2026-12-25-*.md，没有 u10、p3l、w1 重名。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本切片不改撤销栈、面板会话或 u4_undo_redo_benchmark_20261224.dart。
2. Agent 时间线路由：保留。AG6 代码 985f3149 仍在途，本切片不改 agent_approval_diff_card.dart。
3. 跨端工程互通与归档：保留。P3 覆盖的流式归档面板只要求在横屏全壳里可达，不改归档协议。
4. 后台任务中心：保留。
5. 全量测试：保留。本切片只修既有 P3 横屏集成失败，不启动六端全量用例编写。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（previewExportConsistent=false）：保留。本切片不把它标成通过。
7. 美术设计与商业化 UI 工作台：保留。本切片属于其中的手机横屏工作台可达性缺口。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。A15 代码 acc9c154 仍在途，本切片不改 audio_envelope_loudness_strip.dart。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

U10 完成后，不把第一组或第二组中的任何一项标成完成。

---

## 2. 复现结果（主线 d8e883eb，云端 Linux Flutter Widget）

命令（packages/studio_editor_ui）：

    flutter test --no-pub --concurrency=1 test/portability/portability_p3_workbench_ui_test.dart

结果：**+23 -1，失败 1 条**。

失败用例：

    P3 workbench integration & responsive layout landscape 844x390: save pill, offline marking, panels, no overflow

失败断言在 packages/studio_editor_ui/test/portability/portability_p3_workbench_ui_test.dart:713：

    Expected: exactly one matching candidate
      Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'streaming-archive-panel'>]: []>
       Which: means none were found but one was expected

同一用例里还有非致命警告：

- :673 点击 media-bin-tab（素材箱）未命中。命中点 Offset(633.0, 267.0) 落在别的滚动层上。
- :709 拖动 media-bin-panel 内的竖向 Scrollable 未命中。拖动点 Offset(422.0, 488.0) 在根视图 Size(844.0, 390.0) 之外。该 Scrollable 的 viewport 为 72.0，滚动范围 0.0..298.0。

其余 23 条通过，包括：

- 同组 desktop 1280x800、desktop 600x900、mobile 390x844
- P3 panel-level zero overflow 的四个尺寸，含 landscape 844x390

对照：test/desktop_workbench_shell_landscape_m8_20261225_test.dart 在同一基线 **5/5 通过**。M8 已经清掉 844×390 的 RenderFlex 溢出。本次 P3 失败日志里没有 RenderFlex overflowed。失败不是旧的 9.0px / 33px 溢出，而是素材箱内容在横屏全壳里点不到、拖不到，流式归档面板保持 offstage。

测试里的旧豁免没有生效：

- :148-151 只吞掉横屏下 RenderFlex overflowed by 9.0 pixels 与 RenderFlex overflowed by 33 pixels。本次没有这类异常。
- :677-685 只在横屏且 media-bin-panel 高度为 0 时提前返回。实测面板布局高度是 **232**，不是 0，所以继续走到 :713 并失败。

不修改这份 P3 测试。修复必须让现有断言通过。

---

## 3. 根因（文件与行号）

文件：packages/studio_editor_ui/lib/desktop_workbench_shell.dart。

### 3.1 为什么 844×390 走紧凑页签，而不是桌面三栏

- :156-158：compactLayout = layout == compact || !profile.showDesktopPointerSplitters。
- layoutWidthFor(844) 是 narrow（紧凑断点是宽度 < 720），但 Flutter Widget 测试默认 TargetPlatform.android，StudioPlatformUxProfile.resolve 因此给出移动紧凑配置，showDesktopPointerSplitters == false。
- _UpperStage :607-609 用同一条件进入紧凑页签：预览 / 素材 / 检查器（workbench-compact-media-tab）。
- 因此 P3 的 844×390 是手机横屏紧凑壳，不是桌面三栏。

### 3.2 竖向预算把素材区压到约 77px

在 844×390 打开工作台并切到「素材」后，实测几何：

| 区域 | 位置 | 高度 |
| --- | --- | --- |
| DraftSaveStatusPill（studio_desktop_shell_app.dart，工作台上方） | y 0–32 | 32 |
| _TopBar | y 32–88 | 56 |
| MediaProxyToolbar（:217） | y 88–136 | 48 |
| 紧凑页签 TabBar | y 136–184 | 48 |
| _MediaPane 可视区，即 workbench-left-media-compact-scroll | y 184–261 | **77** |
| ProfessionalTaskBar | y 261 | 0 |
| 时间线 dock | y 261–339 | 78 |
| CompactWorkbenchBottomBar | y 339–390 | 51 |

### 3.3 M8 的短高度回退把素材箱推到可视区下面

_MediaPane :782-793：当 constraints.maxHeight < 220 时，返回带 Key workbench-left-media-compact-scroll 的 SingleChildScrollView，子节点是搜索头 headerWidgets 加上 SizedBox(height: 280, child: body)。

外层滚动视口只有 77px，内容却是搜索头（约 56px）加固定 **280px** 的 body。实测外层 maxScrollExtent = 263，viewport = 77。

初始滚动位置为 0 时：

- media-bin-tab：Rect(611.9, 244.0, 654.1, 290.0)，中心 y≈267，低于视口底 261，hitTestable = 0。P3 :673 的点击因此落空。
- media-bin-panel：Rect(0, 292, 844, 524)，高度 232，整体在视口底 261 之下，但仍 onstage。所以 :677 的 height == 0 提前返回不触发。
- offline-relink-panel：仍被默认 finder 找到，所以失败点不在 :687。
- streaming-archive-panel：Rect(0, 638, 844, 716)，skipOffstage: true 时找不到。P3 在 :709 拖内部列表，但该列表中心在屏幕外，拖动无效，于是 :713 失败。

M8 自己的 T2 能过，是因为它先 ensureVisible(media-bin-tab)，再对 compact scroll 和内部 ListView 调用 jumpTo(maxScrollExtent)。P3 走的是真实点击和拖动，不会程序化跳转滚动位置。

### 3.4 只把 280 改成贴合 77px 视口不够

MediaBinPanel 在面板内部、列表之上还有固定表头。P3 传入了 mediaProbe，没有「未配置媒体文件适配器」那一行。表头约为：

- 导入 / 筛选 Wrap：48
- media-bin-search：56
- 标签输入：56
- 合计约 **160**

面板高度 232 时，内部 ListView viewport 为 **72**（232 - 160）。若把 body 塞进 77px 视口，内部页签约 48，面板只剩约 29，列表 viewport 会被压到接近 0。P3 拖的是 media-bin-panel 的后代竖向 Scrollable，列表必须在屏幕内且可命中。

因此必须同时做两件事：

1. 短高度分支不再用固定 280px 把内容顶出 77px 视口。
2. 在横屏短高度且当前紧凑页签是「素材」时，收回下方与工具条占用的竖向空间，让素材箱内部列表留在屏幕内。

---

## 4. 修复方案与剪映手机横屏对齐

### 4.1 剪映手机横屏习惯

- 顶栏和底栏保持紧凑，预览和当前面板优先占用短边高度。
- 素材库作为当前面板时，面板内容在剩余高度内自己滚动，而不是先被外层固定高度块推到屏幕外。
- 分类切换仍可通过页签回到「预览」，不靠弹窗。
- 可点控件保持 >= 48×48dp 的布局尺寸。
- 颜色只用 EditingBayTokens，不写死色值，不新增弹窗。
- 继续使用 package:material_ui/material_ui.dart，不引入 package:flutter/material.dart。

### 4.2 生产改动（只动 desktop_workbench_shell.dart）

**A. _MediaPane 短高度分支（:782-793）**

- 保留 SingleChildScrollView 和 Key workbench-left-media-compact-scroll，避免 M8 T2 的 findsOneWidget 失败。
- 子节点高度改为 constraints.maxHeight，内部用 Column + Expanded(child: body)，删除 SizedBox(height: 280)。
- constraints.maxHeight < 220 时不插入 headerWidgets（素材轨搜索）。搜索头约占 56px；若不拿掉，收回来的高度仍不够给素材箱列表。较高面板继续显示搜索，行为不变。
- 外层滚动在子节点贴合视口后 maxScrollExtent 为 0。M8 T2 的 jumpTo(maxScrollExtent) 仍然合法。

**B. 短横屏且「素材」页签选中时收回竖向占位**

条件同时满足：

- compactLayout == true
- 壳高度为短横屏：constraints.maxHeight <= 420 且 width > constraints.maxHeight
- 紧凑上区当前页签是「素材」（index 1）

此时不要把下列控件作为 Column 的占高子节点：

- mediaToolbar（48）
- 时间线 dock（78）
- compactBottomBar（51）

收回后，素材区可视高度从约 77 增至约 **254**（77 + 48 + 78 + 51）。

估算：

- 搜索头隐藏后，body ≈ 254
- 内部「预制 / 素材箱」页签约 48，media-bin-panel ≈ 206
- 列表上方表头约 160，列表 viewport ≈ **46**

46 略小于 48，但 P3 检查的是按钮自身布局高度 >= 48，不是列表视口高度。48px 按钮的中心距顶部 24px，可以落在 46px 视口内，因此滚动后 streaming-archive-toggle 仍可 hitTestable。若实现后列表 viewport 仍小于可命中所需，优先再压缩本文件内的短横屏顶栏占位，不改 media_bin_panel.dart，也不改 P3 测试。

「预览」页签保持现有时间线、底栏和媒体工具条，避免预览态丢失时间线。回到「预览」即恢复。不新增弹窗。

DesktopWorkbenchShell 目前是 StatelessWidget，紧凑 DefaultTabController 在 _UpperStage 内。在同一文件内用私有 StatefulWidget 记录紧凑页签 index，或把短横屏的 DefaultTabController 提升到壳 Column 外层，使父级能按 index 决定是否占高。不新增 import。

媒体工具条在素材页签下暂时不占位。该工具条上的「素材箱」入口与当前页签重复；代理模式在回到预览后仍可用。

### 4.3 不做的事

- 不改 portability_p3_workbench_ui_test.dart。
- 不改 media_bin_panel.dart、studio_desktop_shell_app.dart、compact_workbench_drawer.dart。
- 不把 M8 的零溢出重新引入。
- 不把桌面 1280×800、窄桌面 600×900、手机竖屏 390×844 的布局改掉。

---

## 5. 严格变更范围（编码阶段 ≤ 3 文件）

1. packages/studio_editor_ui/lib/desktop_workbench_shell.dart：短高度素材区贴合视口；短横屏素材页签收回工具条、时间线 dock、底栏占位。零新增 import。
2. packages/studio_editor_ui/test/p3_landscape_workbench_u10_20261225_test.dart：新建。用真实点击和拖动覆盖 844×390，不调用 jumpTo 代替用户滚动。
3. docs/plans/2026-12-25-slice-u10-p3-landscape-workbench-fix.md：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

冲突核对：

- 主线 d8e883eb 上，本规划只新增这一份文档。
- 在途 A15 acc9c154 改动：docs/plans/2026-12-25-slice-a15-audio-envelope-selection-summary.md、packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart、packages/studio_editor_ui/test/audio_envelope_loudness_strip_a15_20261225_test.dart。
- 在途 AG6 985f3149 改动：docs/plans/2026-12-25-slice-ag6-agent-track-master-wipe-routing.md、packages/studio_editor_ui/lib/agent_approval_diff_card.dart、packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart。
- 上述文件与本切片计划改动的 3 个文件交集为空。

---

## 6. 红线与诚实边界

- 不改 remainingAcceptance、冻结测试、LICENSE.core、schemas/project.schema.json、docs/implementation/、user_version=9、SQLite WAL / synchronous=FULL、u4_undo_redo_benchmark_20261224.dart。
- 不改永久诚实锁：directRtcAvailable、sixPlatformVerified、previewExportConsistent、syncLock、i023Closed。
- 不烧录字幕，不把字幕或标记写入 MP4 或预览。
- 库代码 100% Web-safe：零新增 import，不引入 dart:io、dart:ffi、dart:html、package:flutter/material.dart。
- 零硬编码色值，零弹窗。
- 不推送、不合入 main、不 force-push。
- 只报告云端 Linux 的 flutter analyze --no-pub 与串行 flutter test。不宣称六端、真机、PEC 整体一致、付费接口或商店发行验收通过。

---

## 7. 规划同行互审记录（4/4）

- **音频**：Plan R1 审查通过。
- **字幕导出**：Plan R1 审查通过。
- **跨端**：Plan R1 审查通过。
- **美术设计**：Plan R1 审查通过，并给出不阻塞的编码提示：短横屏素材页签收回 mediaToolbar、时间线 dock、compactBottomBar 后，`_MediaPane` 的 `constraints.maxHeight` 升到约 254（无 DraftSaveStatusPill 时约 286），会超过 `< 220`。编码时进入 `workbench-left-media-compact-scroll` 并隐藏 headerWidgets 的条件应为 `constraints.maxHeight < 220 || shortLandscapeMediaFocus`，以保住 M8 T2 对 compact scroll 的断言，并避免搜索头（约 56px）重新占走素材箱列表视口。**已采纳**：`_MediaPane` 新增同名布尔参数 `shortLandscapeMediaFocus`，短高度分支条件为 `constraints.maxHeight < 220 || shortLandscapeMediaFocus`，该分支不插入 headerWidgets，并用贴合视口的高度替代固定 280px。

---

## 8. 修订记录与 TDD 实测记录位

### 8.1 修订记录

- **编码（2026-12-25）**：Plan R1 齐 4/4 后按 RED→GREEN 完成。采纳美术设计的 `constraints.maxHeight < 220 || shortLandscapeMediaFocus`。另因 P3 在 ensureVisible 后立即点击 relink，短横屏素材页签同时收回 56px 顶栏。代码待 4/4 同伴复测，未合入、未推送。
- **R1（2026-12-25）**：初版。在主线 d8e883eb 复现 P3 landscape 844x390 失败（+23 -1，断言 :713，streaming-archive-panel 找不到）。根因是 desktop_workbench_shell.dart:782-793 在约 77px 视口内放入固定 280px 素材区，且 media-bin-panel 高度仍为 232，旧的高度为 0 豁免不再生效。M8 已消除溢出，但没有让 P3 的真实点击和拖动可达。提交 Studio开发 4/4 互审，齐 4/4 前不编码。

### 8.2 开工前提核验（待填）

- Plan R1 是否齐 4/4：是。音频、字幕导出、美术设计、跨端均审查通过。
- 编码起点主线 commit：d8e883eb。分支 jiujiu/p3-landscape-844x390-fix-20261225，origin push=DISABLED。

### 8.3 纯 RED 阶段证据（待填）

编码阶段先只新增测试文件并运行，确认新增用例按预期失败，再改库文件。

- 命令：flutter test --no-pub --concurrency=1 test/p3_landscape_workbench_u10_20261225_test.dart
- 同时保留基线复现：flutter test --no-pub --concurrency=1 test/portability/portability_p3_workbench_ui_test.dart，预期仍为 landscape 844x390 在 :713 失败。
- 结果：纯 RED 已记录。先只新增测试文件，未改 lib/desktop_workbench_shell.dart。第一次运行因测试缺少 streaming_archive_panel.dart 导入而编译失败，补上该测试导入后重跑。随后 T6 把文件头注释里的 “no dart:io” 误判为禁用 import，改为只检查 `import 'dart:io'` 等导入语句后再跑。最终纯 RED：`PURE_RED_EXIT_CODE=1`，**+2 -4**。T1 失败：media-bin-tab 不可命中。T2 失败：短高度分支仍显示 workbench-rail-search。T3 失败：media-bin-panel 内竖向列表拖动点在 844×390 之外。T4 失败：streaming-archive-toggle 不可命中。T5（1280×800 与 390×844）与 T6（静态守卫）通过。
- 基线 P3：`test/portability/portability_p3_workbench_ui_test.dart` 在编码前仍为 **+23 -1**，失败用例为 landscape 844x390，断言仍是 streaming-archive-panel 找不到。

拟定新增用例：

- **T1**：844×390 全壳打开工作台，点 workbench-compact-media-tab，再点 media-bin-tab。页签中心必须可命中，不使用 ensureVisible 或 jumpTo。
- **T2**：同一路径下 media-bin-panel 高度大于 0，offline-relink-panel onstage，offline-relink-m1 与 offline-replace-m1 布局高度 >= 48。
- **T3**：拖动 media-bin-panel 内竖向 Scrollable，直到 streaming-archive-toggle 可命中；streaming-archive-panel 必须被默认 finder 找到。拖动点必须落在 844×390 内。
- **T4**：展开归档并点到 streaming-archive-pack；零 RenderFlex 溢出，零 Dialog / AlertDialog。
- **T5**：1280×800 与 390×844 不出现布局回归，零溢出。
- **T6**：静态守卫：desktop_workbench_shell.dart 无新增禁用 import，无 Color(0x，仍使用 EditingBayTokens。

### 8.4 GREEN 与静态检查证据

- `flutter analyze --no-pub lib/desktop_workbench_shell.dart test/p3_landscape_workbench_u10_20261225_test.dart` → **No issues found!**
- `flutter test --no-pub --concurrency=1 test/p3_landscape_workbench_u10_20261225_test.dart` → **+6 All tests passed!**（T1–T6）
- `flutter test --no-pub --concurrency=1 test/portability/portability_p3_workbench_ui_test.dart` → 由基线 **+23 -1** 变为 **+24 All tests passed!**（含 landscape 844x390）。
- 实现补充（仍只改 desktop_workbench_shell.dart）：收回工具条、时间线 dock、底栏后，归档展开与打包已经可达，但 P3 在 `ensureVisible(offline-relink-m1)` 之后立刻 `tap`，不等待滚动动画结束。当时 relink 按钮中心约在 y=403，低于 390 屏底，点击落空，随后 `enterText` 因路径框未出现而失败。按 §4.2「优先再压缩本文件内的短横屏顶栏占位」，短横屏且素材页签选中时同时不把 56px `_TopBar` 作为占高子节点。回到「预览」或切到「检查器」后顶栏恢复。未改 P3 测试，未改 media_bin_panel.dart。
- 紧凑页签控制器提升到壳 Column 外层，父级按 index==1 决定是否收回竖向占位。零新增 import。

### 8.5 串行回归证据（仅云端 Linux）

串行 `--concurrency=1` 实跑：

- test/p3_landscape_workbench_u10_20261225_test.dart → **6/6 All tests passed!**
- test/portability/portability_p3_workbench_ui_test.dart → **24/24 All tests passed!**
- test/desktop_workbench_shell_landscape_m8_20261225_test.dart → **5/5 All tests passed!**（含 T2 对 workbench-left-media-compact-scroll 的断言）
- test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart → **3/3 All tests passed!**
- test/desktop_workbench_shell_transport_m9_20261225_test.dart → **5/5 All tests passed!**
- test/compact_bottom_category_bar_x1_20261225_test.dart → **4/4 All tests passed!**
- test/compact_responsive_drawer_20261219_test.dart → **4/4 All tests passed!**
- test/u2_panel_edit_session_ux_20261224_test.dart → **6/6 All tests passed!**
- test/workbench/audio_diagnostics_shell_live_wiring_a9_20261225_test.dart → **5/5 All tests passed!**
- test/workbench/touch_trim_preview_overlay_20261218_test.dart → **5/5 All tests passed!**
- test/workbench/ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart → **4/4 All tests passed!**
- test/workbench/ui_batch47_cheatsheet_responsive_and_topbar_touch_20261219_test.dart → **3/3 All tests passed!**
- test/workbench/ui_batch49_shell_transport_and_export_rail_touch_20261220_test.dart → **3/3 All tests passed!**
- test/caption_delivery_diagnostics_builder_20261219_test.dart → **6/6 All tests passed!**
- test/workbench/shell_project_lifecycle_and_compute_autofresh_20261218_test.dart → **+2 -1**。失败为 T3，期望 `sess-live-stream`、实际 `sess-autofresh`。在未改库文件的基线上同样 **+2 -1**，不是本切片引入。

以上命令清单仍保留：

    flutter analyze --no-pub lib/desktop_workbench_shell.dart test/p3_landscape_workbench_u10_20261225_test.dart
    flutter test --no-pub --concurrency=1 test/p3_landscape_workbench_u10_20261225_test.dart
    flutter test --no-pub --concurrency=1 test/portability/portability_p3_workbench_ui_test.dart
    flutter test --no-pub --concurrency=1 test/desktop_workbench_shell_landscape_m8_20261225_test.dart
    flutter test --no-pub --concurrency=1 test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart

> 诚实边界：以上将来记录的结果只代表云端 Linux 下的静态检查与 Widget 测试结果，不代表真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
