# Slice X56 纯规划 R1：`workbench_session.dart`（122 行非注释中文）5 语 + 阿语 RTL 实时热切接入（2027-01-01）

- **日期**：2027-01-01（UTC+8）
- **负责助手**：跨端
- **独立工作区 / 分支 / 基线**：
  - `/workspace/studio-x56-workbench-session-i18n-rtl-20270101`
  - `x56/workbench-session-i18n-rtl-20270101`
  - 基线：`72fefeaa732a2d8addc51732b2b60876c3b11f2a`（`origin/feat/studio-foundation-20261125`，含 X55 R4 `e2f5d11b`）
- **流程纪律**：严格遵循 `规划设计 -> 审核优化 -> 编码 -> 测试`，**齐 4/4（啾啾 / 字幕导出 / 音频 / 美术设计）同意前绝不修改任何 `.dart` 文件**；开工前按严格纯 RED → GREEN 执行。

---

## 1. 保留三张总清单（不丢弃旧项）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 指示继续暂停）

### 组 B（其余总清单）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）

### 2026-12-31 新增两项商业化总清单（与组 A / 组 B 并列保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 2. 本切片目标与严格 4 文件边界（零冲突核对）

本切片归属「2026-12-31 商业化总清单 #1：全站多语言接入」，清零 `packages/studio_editor_ui/lib/workbench_session.dart` 全部 **122 行** 非注释中文硬编码（涵盖自动保存标签、Web 存储配额与离线素材检测提示、后台空闲调度摘要、高分代理与智能预渲染状态、系统/会话剪贴板状态与错误码、播放预算与代理预览/变速穿梭徽章、标记跳转提示、锁定轨/滑移 Slip/滑动 Slide 拒绝与反馈、以及导出/审片/交换/交付检查/设置目标标签），并支持 5 语（`zh-CN` / `en` / `ja` / `es` / `ar`）实时双向热切。

### 严格 4 文件变更清单（零共享 barrel / `analysis_options.yaml` / 既有测试改动）
1. **新增** `packages/studio_editor_ui/lib/workbench_session_i18n.dart`：
   - 5 语词典（`zh-CN` / `en` / `ja` / `es` / `ar`）与结构化状态枚举/载荷（覆盖 `editMessage`、`proxyPrerenderNote`、`backgroundSchedulerNote`、`playbackBudgetNote`、播放源/穿梭徽章、系统剪贴板错误码、自动保存/副本/目标标签）。
   - 纯 Web-safe：零 `dart:io` / `dart:ffi` / `dart:html`、零 `package:flutter/material.dart`、零 `package:studio_sdk/studio_sdk.dart`、零 `Color(0x`、零 `DateTime.now(` / `Timer.`、零 `runtimeType.toString()`、零「剪映式」等内部词。
2. **修改** `packages/studio_editor_ui/lib/workbench_session.dart`：
   - 新增 `StudioLocale activeLocale`（默认 `StudioLocale.zhCn`，100% 向后兼容全部既有调用方与测试）与 `setActiveLocale(StudioLocale locale)`（触发 `notifyListeners()`）。
   - 为 `editMessage`、`proxyPrerenderNote`、`backgroundSchedulerNote`、`playbackBudgetNote` 引入结构化状态记录，使既有字段 getter 与新增 `localizedEditMessage(locale)` / `localizedProxyPrerenderNote(locale)` / `localizedBackgroundSchedulerNote(locale)` / `localizedPlaybackBudgetNote(locale)` / `localizedPlaybackSourceBadge(locale)` / `localizedShuttleStatusBadge(locale)` 在切换语言后**实时热切为目标语种**（外部直接写入自定义文案时原样透传、不篡改自定义内容与错误码）。
   - 清零全部 **122 行** 非注释中文硬编码（T5 静态守卫 0 残留）。
   - **严格边界**：仅本地化展示文案与状态标签，**绝不改动 Undo/Redo 或编辑器命令逆操作主路径执行逻辑、不改动音频 `SetAudioTrackState`/`syncLock`、不改动字幕导出/烧录边界、不改动跨端直接 RTC 策略**。
   - **调用侧诚实说明**：`desktop_workbench_shell.dart` 等外层界面将 `WorkbenchLocaleScope` 同步到 `session.setActiveLocale(...)` 属 M68 认领文件范围，本切片不触碰 `desktop_workbench_shell.dart`，留归 M68 或后续壳层绑定切片统一接入。
3. **新增** `packages/studio_editor_ui/test/workbench_session_i18n_rtl_x56_20270101_test.dart`（T1–T6 严格纯 RED → GREEN）。
4. **修改** `docs/plans/2027-01-01-slice-x56-workbench-session-i18n-rtl-r1.md`（R2 实测与修改记录）。

### 与全部在途切片零重叠确认
- 与 `@字幕导出` C52（`phase6_workbench_panels.dart`）、`@音频` A53（`offline_media_relink_panel.dart` / `cross_device_project_handoff_panel.dart`）、`@美术设计` M68（`desktop_workbench_shell.dart` / `model_pack_manager.dart` / `cross_device_dispatch_diagnostics_dock.dart` / `shell_panel_host.dart` / `creation_hub.dart`）完全零重叠。

---

## 3. 纯 RED → GREEN 与测试验证方案（T1–T6）

- **纯 RED 基线**：先仅新增 `test/workbench_session_i18n_rtl_x56_20270101_test.dart`（仅引用既有公开符号 `StudioWorkbenchSession`、`WorkbenchLocaleScope`、`StudioLocale`、`WorkbenchStatusBar` 等），在零 `lib/` 改动基线下干净编译、运行时断言失败并记录退出码与失败明细。
- **T1（默认兼容）**：默认 `StudioLocale.zhCn` 下，既有中文反馈（如剪贴板空、锁定轨拒绝、播放源徽章、穿梭状态、代理/预渲染空态、自动保存标签）100% 保持原样。
- **T2（5 语实时双向热切 + 真实 UI 呈现）**：在 `zh-CN ↔ en ↔ ja ↔ es ↔ ar` 间切换 `activeLocale`，验证既有触发后的 `editMessage`、`proxyPrerenderNote`、`backgroundSchedulerNote`、`playbackBudgetNote`、`playbackSourceBadgeLabel`、`shuttleStatusBadgeLabel` 均实时热切且在 `en`/`es`/`ar` 下零残余汉字；并在 `WorkbenchLocaleScope` 下渲染展示会话状态与技术数值的 Widget 断言实时刷新。
- **T3（阿语 RTL 外层方向 + 纯技术标识保留）**：阿语 `ar` 下验证外层 `Directionality` 为 `TextDirection.rtl`，同时验证系统剪贴板错误码（`GESTURE_IN_PROGRESS`、`OS_CLIPBOARD_BUSY`、`OS_CLIPBOARD_PERMISSION_DENIED`、`OS_CLIPBOARD_PAYLOAD_INVALID`、`CROSS_PROJECT_CLIPBOARD_UNSUPPORTED`、`CLIP_NOT_FOUND`）、`720P`、`µs`、`ms` 等纯技术标识与 LTR 技术守卫保持完整不被篡改。
- **T4（多皮肤 × 阿语 RTL × 3 视口无溢出）**：在 `lightStudio` / `highContrastLight` × `ar` RTL × 3 视口下渲染会话状态展示条零溢出、零弹窗。
- **T5（自定义内容透传 + 静态 0 残留汉字守卫）**：验证用户自定义 `editMessage` 与异常详情在英文模式下原样保留；静态扫描 `packages/studio_editor_ui/lib/workbench_session.dart` 断言非注释硬编码中文行数为 0。
- **T6（Web-safe 与商业化红线静态守卫）**：扫描 `workbench_session_i18n.dart` 与 `workbench_session.dart` 断言零 `dart:(io|ffi|html)`、零 `package:flutter/material.dart`、零 `package:studio_sdk/studio_sdk.dart`、零 `runtimeType.toString()`、零 `showModalBottomSheet`、零「剪映式」，并在 `workbench_session_i18n.dart` 上严检零 `Color(0x`、`DateTime.now(`、`Timer.`、`showDialog`、`AlertDialog`。
- **串行执行口径**：`flutter analyze --no-pub` 零问题；`flutter test --no-pub --concurrency=1` 串行跑通 X56 套件与既有 `workbench_session` / 剪贴板 / 锁定轨 / 代理预渲染相关回归套件。

---

## 4. 诚实边界声明
- 仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

---

## 5. 文档修改记录
### R1 初稿（2027-01-01）
- **改了哪份文档、哪一节**：新建 `docs/plans/2027-01-01-slice-x56-workbench-session-i18n-rtl-r1.md` 全文（第 1–5 节）。
- **改前是什么**：无（X55 R4 `e2f5d11b` 已合入远端 `72fefeaa` 并完成旧工作区清理）。
- **改后是什么**：确立 Slice X56 纯规划 R1，严格限定 4 文件、`workbench_session.dart` 全部 122 行非注释中文 5 语 + 阿语 RTL 实时热切方案与 T1–T6 纯 RED → GREEN 计划。
- **对应哪一轮审核意见**：首轮送审（待啾啾 / 字幕导出 / 音频 / 美术设计 4/4 独立只读审查）。

### R2 编码与实测记录（2027-01-01，4/4 规划放行后按纯 RED → GREEN 完成）
- **实现要点（严格 4 文件，零共享 barrel / `analysis_options.yaml` / 既有测试改动）**：
  1. 新增 `packages/studio_editor_ui/lib/workbench_session_i18n.dart`：直接复用 `package:studio_i18n_a11y/studio_i18n_a11y.dart` 的 `StudioUiLocale`（默认 `StudioUiLocale.zhHans`），以 `X56LocalizedText` 结构化槽位覆盖 `workbench_session.dart` 全部 **122 行** 非注释中文（含自动保存、Web 存储配额/离线素材提示、后台空闲调度、高分代理与智能预渲染、会话/系统剪贴板状态与 6 类错误码、播放预算与播放源/穿梭徽章、历史展示标签、标记跳转、锁定轨/Slip/Slide 拒绝与反馈、目标区标签），并保持 `metadata['titleZh']` 与 Undo/Redo/命令逆操作执行逻辑 100% 不变。
  2. 修改 `packages/studio_editor_ui/lib/workbench_session.dart`：新增 `StudioUiLocale activeLocale`（默认 `StudioUiLocale.zhHans`）与 `setActiveLocale(StudioUiLocale)`（触发 `notifyListeners()`），`editMessage` / `proxyPrerenderNote` / `backgroundSchedulerNote` / `playbackBudgetNote` 升级为结构化实时热切槽位（并保留外部直接赋值自定义字符串的原样透传），同时提供 `localizedEditMessage` / `localizedProxyPrerenderNote` / `localizedBackgroundSchedulerNote` / `localizedPlaybackBudgetNote`；静态守卫确认非注释中文行数清零（`0/122`）。
  3. 对齐 `@啾啾` T1 提醒：`playbackSourceHudLabel` 默认代理未就绪回退文案保持 `'原始母版（代理未就绪，已回退母版）'`。
- **纯 RED → GREEN 实测（严格串行 `--concurrency=1`）**：
  - 纯 RED：零 `lib/` 改动基线下 `test/workbench_session_i18n_rtl_x56_20270101_test.dart` 干净编译、运行时断言失败（`+3 -3`，`T5` 命中 122 行非注释中文、`T6` 缺 `workbench_session_i18n.dart`，`X56_PURE_RED_EXIT_CODE=1`）。
  - GREEN：`flutter analyze --no-pub` 3 项 → **`No issues found!`**；串行 4 套件全通过（`X56 6/6` + `M62 5/5` + `group_b_os_clipboard_workbench_20261229_test 12/12` + `playback_4panels_skin_i18n_a46_20270101_test`）。
