# Slice X53 纯规划 R1：复合入口诚实壳层 / 硬件编解码诊断 / 贝塞尔缓动曲线 / 浸入纯色转场 4 面板 5 语种 + 阿语 RTL

- **作者 / 角色**：`@跨端`（跨端与多设备助手）
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-x53-4panels-shell-hwcodec-bezier-dip-i18n-rtl-20270101` · `x53/4panels-shell-hwcodec-bezier-dip-i18n-rtl-20270101` · 基线 `9df94cc6a4ad29a680699ddcb9fcf34b077f8100`
- **前置门禁**：纯规划阶段仅新增本文档，**齐 4/4 审查通过前严禁改动任何 `.dart` 或测试代码**。

---

## 一、完整主线总清单（逐项原样保留，不互相替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停，等其他功能与 UI 完成后恢复）

### 组 B（其余主计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（单端 ≥10,000 条真实可视化交互用例，继续暂停）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化，满足商业化多皮肤切换与无障碍合规。

---

## 二、目标范围与严格 7 文件零冲突边界

已拉取 `origin/feat/studio-foundation-20261125`（`9df94cc6`）并核对 `docs/plans/HANDOFF.md` 与在途切片清单，本切片严格限定以下 **7 个文件**（合计清零 **69 行** 非注释中文；与 `X52` / `A50` / `C49` / `M64` / `PEC ②-c2-b` / `PEC ②-c3-b` 及共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart` 零冲突；不碰跨端协议、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试）：

1. **新增** `packages/studio_editor_ui/lib/shell_hwcodec_bezier_dip_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持简体中文旧文案与全部公开 `Key`，零 `runtimeType.toString()`（Dart Web `--minify` 安全），支持动态反馈在 `build()` 期实时求值（不重按热切 5 语）并原样保留用户自定义名称与错误码。
2. **修改** `packages/studio_editor_ui/lib/closed_items_entry_shell.dart`（26 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('x53_closed_entry_technical_ltr')`，仅包裹纯技术标识，保持 `AUTO_CLOSE_NOT_INVENTED` / `SPEED_NEST_RUNTIME_CLOSED` 诚实边界零退化）。
3. **修改** `packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart`（12 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('x53_hw_codec_technical_ltr')`，仅包裹纯端口/编解码/LGPL 技术标识，保持 `planned` / `contractVerifiedLinuxOnly` 诚实边界零退化）。
4. **修改** `packages/studio_editor_ui/lib/bezier_curve_editor_card.dart`（14 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('x53_bezier_curve_technical_ltr')`，仅包裹纯贝塞尔控制点数值 `P1(x,y) · P2(x,y)`）。
5. **修改** `packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`（17 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('x53_dip_to_color_technical_ltr')`，仅包裹纯色值/时长技术标识 `#RRGGBB · 0.50s`，保持结构化错误码原样保留）。
6. **新增** `packages/studio_editor_ui/test/shell_hwcodec_bezier_dip_4panels_i18n_rtl_x53_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
7. **修改** `docs/plans/2027-01-01-slice-x53-4panels-shell-hwcodec-bezier-dip-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

---

## 三、方案对比与剪映交互对齐（零内部术语外露）

| 方案 | 做法 | 结论 |
|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `shell_hwcodec_bezier_dip_4panels_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 响应式 `build()` 期求值 + 4 处常驻纯技术 LTR 守卫 | **采用**：与所有并行切片及共享 barrel 零冲突，Web `--minify` 安全，无 Scope 100% 兼容旧单测 |
| 方案 B（放弃） | 修改共享 `studio_i18n_a11y.dart` 或 `studio_editor_ui.dart` barrel | 放弃：容易与在途切片产生合并冲突 |

- **剪映交互对齐**：复合入口面包屑、硬件端口诊断、贝塞尔缓动曲线预设与浸入纯色转场控制均保持内联即时反馈、零弹窗、`>= 48×48dp` 触控目标与 `EditingBayPalette.of(context)` 动态令牌；阿语 RTL 下外层自然镜像而纯技术读数/色值/控制点坐标严格 LTR；用户可见 5 语文案自然流畅，零「剪映式」等内部术语外露。

---

## 四、TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（无 Scope 简体兼容）**：不包裹 `WorkbenchLocaleScope` 时 4 块面板 100% 保留简体中文旧文案与公开 `Key`。
2. **T2（5 语全量热切 + 交互态不重按热切 + `en`/`es`/`ar` 零中文守卫）**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar`，验证 4 块面板文案同步更新，且在触发浸入纯色反馈/贝塞尔交互后不重按直接热切 5 语、`en`/`es`/`ar` 全树零 CJK 残留。
3. **T3（阿语 RTL + 4 处常驻纯技术 LTR 守卫）**：阿语下外层为 `TextDirection.rtl`，4 处 `Key` 严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出、零弹窗。
5. **T5（诚实边界与自定义名称/错误码保留守卫）**：英语下验证 `planned` / `contractVerifiedLinuxOnly` / `AUTO_CLOSE_NOT_INVENTED` / `SPEED_NEST_RUNTIME_CLOSED` 及自定义复合名称/错误码原样保留、不被覆盖。
6. **T6（静态 Web-safe + 商业红线 + 零非注释中文守卫）**：验证 5 份 Dart 源码零禁止项（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/`runtimeType.toString`/不当术语）且 4 份目标源码非注释中文行数为 **0**；与既有面板测试严格串行（`--concurrency=1`）全绿。

---

## 五、诚实口径声明

本规划与后续本地验收均限云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、真实平台硬件编解码端口已落地、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或任意 ASS 无损往返。

---

## 六、文档修改记录

| 版本 | 日期 | 基线 | 修改摘要 |
|---|---|---|---|
| R1 | 2027-01-01 | `9df94cc6` | 初版纯规划：锁定 4 块未认领 UI 面板（复合入口诚实壳层 / 硬件编解码诊断 / 贝塞尔缓动曲线 / 浸入纯色转场）69 行中文 5 语 + 阿语 RTL 方案、严格 7 文件零冲突边界、剪映对齐与 T1–T6 纯 RED → GREEN 计划；未改代码、未运行测试，待 4/4 审查 |

## R2 实测与修改记录（2027-01-01）

- **纯 RED 实证**（零 `lib/` 修改前仅落盘测试）：`X53_PURE_RED_EXIT_CODE=1`（编译零错误，真实文案/LTR 断言失败）。
- **实现变更（严格 7 文件）**：
  1. 新增 `packages/studio_editor_ui/lib/shell_hwcodec_bezier_dip_4panels_i18n.dart`：集中维护 4 份目标源码全部 5 语（`zhHans`/`en`/`ja`/`es`/`ar`）字典，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持简体中文旧文案，零 `runtimeType.toString()`，Web-safe。
  2. 修改 `packages/studio_editor_ui/lib/closed_items_entry_shell.dart`：接入 `ShellHwcodecBezierDip4PanelsI18n`，新增常驻纯技术 LTR 守卫 `x53_closed_entry_technical_ltr`，并将只读嵌套面包屑头由易溢出的 `Row`+`Spacer` 改为 `Wrap`（消除英文长文案 137px 溢出），原样保留自定义面包屑父/子名称。
  3. 修改 `packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart`：接入 `ShellHwcodecBezierDip4PanelsI18n`，在 `ExpansionTile` 标题行新增常驻纯技术 LTR 守卫 `x53_hw_codec_technical_ltr`（报告卡内使用 `x53_hw_codec_port_report_technical_ltr` 避免键冲突），保留 `planned` / `HW_CODEC_GPL_FORBIDDEN` / LGPL 商业诚实边界。
  4. 修改 `packages/studio_editor_ui/lib/bezier_curve_editor_card.dart`：接入 `ShellHwcodecBezierDip4PanelsI18n`，新增常驻纯技术 LTR 守卫 `x53_bezier_curve_technical_ltr`，将输入校验错误改为结构化 `_hasValidationError` 在 `build()` 期实时按当前语言求值，保留属性名原样透传。
  5. 修改 `packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`：接入 `ShellHwcodecBezierDip4PanelsI18n`，新增常驻纯技术 LTR 守卫 `x53_dip_to_color_technical_ltr`，将应用/移除结果在 `build()` 期通过 `formatDipOutcome` 实时双向热切翻译并保留 `CLIP_NOT_FOUND` / `TRANSITION_RANGE` / `UNSUPPORTED_EDIT_TECHNIQUE` 等错误码与 `studio.fx/dipToColorTransition@1.0.0` 技术令牌。
  6. 新增 `packages/studio_editor_ui/test/shell_hwcodec_bezier_dip_4panels_i18n_rtl_x53_20270101_test.dart`（T1–T6）。
  7. 更新本规划文档 R2 记录。
- **GREEN 与串行回归实证**（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行或六端全量完成）：
  - `flutter analyze --no-pub` 6 项 → `No issues found!`
  - 5 套件严格串行（`--concurrency=1`：`x53` `6/6` + `hw_codec_diagnostics_panel_test` `6/6` + `hw_codec_diagnostics_panel_m19` `5/5` + `inspector_dip_to_color_controls_m23` `5/5` + `workbench_final_4tokens_skin_closure_m62` `5/5`）→ **`27/27 All tests passed!`**
