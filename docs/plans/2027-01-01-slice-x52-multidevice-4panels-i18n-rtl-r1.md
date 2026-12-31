# Slice X52 纯规划 R1：跨端算力调度卡 / 多端协作面板 / Web 响应式状态横幅 / 触控修剪悬浮层 4 块多端核心界面 5 语种 + 阿语 RTL 全量接入

- **日期 / 基线**：2027-01-01 · 基线 `b2bc299b`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-x52-multidevice-4panels-i18n-rtl-20270101` · `x52/multidevice-4panels-i18n-rtl-20270101`（`origin push=DISABLED`，作者 `Grok Bot <grok-bot@example.invalid>`）
- **分工核对**：已核对 `origin/feat/studio-foundation-20261125`（`b2bc299b`）及 `docs/plans/HANDOFF.md` 认领表与全部在途切片；全部 15 份 `*cross_device*.dart` 已随 `X43`/`X49`/`X50`/`X51` 完成 5 语种 + RTL 收官（`X51` 已齐 4/4 待合入），全包 M47 动态皮肤已随 `M62` 收官。本切片继续清理 4 块多端/跨平台核心界面（跨端算力调度、多端协作、Web 响应式横幅、移动端触控修剪）全部 80 行非注释中文，严格限定 7 文件，与 `X51`、`C48`、`A48`、`M63`、`PEC ②-c2`/`②-c3` 及共享 barrel（`studio_editor_ui.dart`/`studio_peer_ui.dart`/`studio_i18n_a11y.dart`）零冲突。

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试（继续暂停）。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口（本切片兼跨端多平台界面收口），4. 六端全量可视化交互测试（继续暂停）。
- **2026-12-31 两项商业化总清单（不替代组 A/B）**：
  1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心及跨端/多端界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
  2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤（深色专业版 / 浅色版 / 高对比度）× 4 强调色动态令牌零退化。

## 二、目标范围与严格 7 文件边界（4 份目标源码合计 80 行非注释中文清零）
1. 新增 `packages/studio_editor_ui/lib/multidevice_4panels_i18n.dart`：
   - 5 语种（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直接通过 `WorkbenchLocaleScope.maybeOf(context)` 读取 `StudioLocale`，零 `runtimeType.toString()`（Dart Web `--minify` 安全）；无 `WorkbenchLocaleScope` 时默认 `zhHans` 100% 保持既有中文文案与全部公开 `Key`、语义标签及控制器默认字段兼容。
   - 保留 `directRtcAvailable == false`（托管网络策略下直连 RTC 不可用，不重试、不绕过）与「仅限云端 Linux 本地验证 / 未完成六端真机验收」诚实声明在全部 5 语种中的准确表达。
2. 修改 `packages/studio_editor_ui/lib/compute_schedule_status_card.dart`（27 行非注释中文清零）：
   - 接入 `Multidevice4PanelsI18n.of(context)`（保留既有 `static` 默认简体中文兜底辅助方法兼容既有测试）。
   - 新增常驻纯技术 LTR 守卫 `Key('x52_compute_schedule_technical_ltr')`，仅包裹 `snapshot.sessionId`（或 `directRtcAvailable: false` 技术标识），严禁包裹本地化说明文案。
3. 修改 `packages/studio_editor_ui/lib/collab_edit_panel.dart`（26 行非注释中文清零）：
   - `CollabEditPanel` 界面层与同步路径/状态展示接入 5 语种文案表；保留 `EditorCollabEditController` 无 `BuildContext` 时的默认简体中文兼容，视图层按当前 `StudioLocale` 映射显示文案，确保 `en`/`es`/`ar` 展示层零 CJK 泄漏且不改跨端协议与 schema v10。
   - 新增常驻纯技术 LTR 守卫 `Key('x52_collab_edit_technical_ltr')`，仅包裹纯技术会话/租约/路径标识，严禁包裹本地化说明文案。
4. 修改 `packages/studio_editor_ui/lib/web_responsive_status_banner.dart`（10 行非注释中文清零）：
   - 4 档响应式视口标签、存储说明、展开/收起按钮与 4 条诚实边界徽章全量接入 5 语种。
   - 新增常驻纯技术 LTR 守卫 `Key('x52_web_banner_technical_ltr')`，仅包裹视口断点数值（如 `>=1280` / `960-1279` / `720-959` / `<720`）或存储技术标识，常驻渲染不依赖折叠展开。
5. 修改 `packages/studio_editor_ui/lib/touch_trim_preview_overlay.dart`（17 行非注释中文清零）：
   - 修剪模式标签（Slip / Roll / Slide）、预览状态徽章、全部拒绝码说明、位移与失步徽章及应用/取消按钮全量接入 5 语种。
   - 新增常驻纯技术 LTR 守卫 `Key('x52_touch_trim_technical_ltr')`，仅包裹位移时间码/纯技术数值，严禁包裹本地化说明文案。
6. 新增 `packages/studio_editor_ui/test/multidevice_4panels_5locale_rtl_i18n_x52_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
7. `docs/plans/2027-01-01-slice-x52-multidevice-4panels-i18n-rtl-r1.md`（本规划文档，GREEN 后补录 R2 实测结果）。

## 三、剪映交互对齐与红线约束
- **内联低打扰多端交互**：算力调度卡、协作编辑面板、Web 响应式状态横幅与触控修剪悬浮 HUD 均内联/贴边展开、零新增弹窗（零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`），交互热区保持 `>= 48×48dp`，自然 5 语文案（零「剪映式」等内部术语）。
- **精准 RTL 镜像与 LTR 技术隔离**：阿语（`ar`）下外层 `Directionality.rtl` 自动镜像标题、状态徽章与操作栏流向；4 处常驻纯技术 LTR 守卫严格只包裹纯技术标识/数值，且窄屏（`390×844` / `844×390`）与宽屏（`1280×800`）零溢出。
- **工程红线**：零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/`runtimeType.toString()`；零既有测试改动；不改 `studio_editor_ui.dart` barrel、`apps/studio_demo/analysis_options.yaml`、跨端协议、schema v10、字幕导出与音频主路径。

## 四、TDD 验收计划（T1–T6，齐 4/4 后严格纯 RED → GREEN）
- **T1（默认兼容）**：无 `WorkbenchLocaleScope` 时 4 块界面默认 `zh-CN` 既有中文文案与全部公开 `Key` 100% 兼容。
- **T2（全 5 语种热切换）**：在 `zhHans`/`en`/`ja`/`es`/`ar` 下逐面板验证 4 块界面核心标题、按钮与状态文案切换生效，且 `en`/`es`/`ar` 展示层零 CJK 泄漏。
- **T3（阿语 RTL + 4 处常驻纯技术 LTR 守卫）**：验证阿语外层 `TextDirection.rtl`，4 处 LTR 守卫（`x52_compute_schedule_technical_ltr`、`x52_collab_edit_technical_ltr`、`x52_web_banner_technical_ltr`、`x52_touch_trim_technical_ltr`）常驻渲染为 `TextDirection.ltr` 且仅含纯技术标识/数值（零本地化说明混入）。
- **T4（RTL × 动态浅色/高对比皮肤 × 三视口零溢出）**：阿语 RTL × `lightStudio` & `highContrastLight` × `1280×800` / `390×844` / `844×390` 下 4 块界面零渲染溢出、零弹窗。
- **T5（诚实边界保留）**：英文模式下验证 `directRtcAvailable == false`（不重试/不绕过）、仅限云端 Linux 本地验证、未完成六端真机验收等诚实边界文案完整保留且零 CJK 泄漏。
- **T6（静态守卫）**：验证 4 份目标源码用户可见非注释硬编码中文清零（仅保留声明的兼容兜底常量，若存在）、零 `runtimeType.toString()`、Web-safe 与商业红线。
- **串行回归（`--concurrency=1`）**：新测试 `x52` + 既有 `compute_schedule_status_card_x11`/`x32`、`collab_edit_panel_test`/`x15`、`touch_trim_preview_overlay_m27`/`20261218`、`windows_web_platform_ux_20261219`、`m52`/`m55`/`m57`/`m58` 严格串行全绿。

## 五、诚实声明
本切片设计与后续验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定跨端算力调度卡 / 多端协作面板 / Web 响应式状态横幅 / 触控修剪悬浮层 4 块多端核心界面 80 行中文 5 语种 + 阿语 RTL 方案、严格 7 文件零冲突边界与 T1–T6 纯 RED → GREEN 验收计划 |

### R2 实测与修改记录（2027-01-01）
- **纯 RED 实证（零 `lib/` 改动前）**：`X52_PURE_RED_EXIT_CODE=1`（`+1 -5`，T2/T3/T4/T5/T6 真实失败，零编译错误）。
- **GREEN 实现**：新增 `lib/multidevice_4panels_i18n.dart`（直读 `WorkbenchLocaleScope.maybeOf(context)`、零 `runtimeType.toString()`、Web-safe），4 份目标面板非注释中文全部清零，接入 4 处常驻纯技术 LTR 守卫（`x52_compute_schedule_technical_ltr` / `x52_collab_edit_technical_ltr` / `x52_web_banner_technical_ltr` / `x52_touch_trim_technical_ltr`），T2 已覆盖点击「复制协作摘要」后不重按直接热切 5 语断言。
- **静态检查**：`flutter analyze --no-pub` 6 项 → `No issues found!`。
- **串行回归（`--concurrency=1`）**：14 套件（`x52` `6/6` + `x11` `5/5` + `x32` `5/5` + `collab_edit_panel` `2/2` + `x15` `5/5` + `collab_snapshot_ref_fetch` `5/5` + `m27` `5/5` + `touch_trim_preview_overlay_20261218` `5/5` + `windows_web_platform_ux_20261219` `3/3` + `m52` `5/5` + `m55` `5/5` + `m57` `5/5` + `m58` `5/5` + `m62` `5/5`）→ **66/66 All tests passed!**。
