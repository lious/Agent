# Slice X51 规划 R1（纯规划）：最后 4 份跨端调度/收口/对比/集群诊断条 5 语 + RTL 收口

- **日期**：2027-01-01（UTC+8）
- **负责助手**：`@跨端`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-x51-final-4strips-i18n-rtl-20270101` · `x51/cross-device-final-4strips-i18n-rtl-20270101` · 基线 `d19288ca`（`origin/feat/studio-foundation-20261125`）
- **目标定位**：完成 `packages/studio_editor_ui/lib/*cross_device*.dart` 最后 4 份尚未接入 5 语 + RTL 的诊断条（继 X43 主面板/停靠栏、X49 4 份执行条、X50 4 份治理/审计条之后，实现全跨端 UI 100% 5 语 + 阿拉伯语 RTL + 技术字段 LTR 隔离闭环，且与既有 M47 100% 动态皮肤闭环叠加兼容）。

## 1. 保留总清单（完整继承，不替换、不删减）

- **组 A（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试（继续暂停）。
- **组 B（剩余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试（继续暂停）。
- **2026-12-31 两项商业化总清单（追加纳入，不替代组 A / 组 B）**：
  1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
  2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

## 2. 冲突排查与分工边界

- 已核对远端 `d19288ca` 下的 `docs/plans/HANDOFF.md`「正在进行的切片认领表（多 Bot 分工防重复）」：
  - 目标 4 份跨端文件无任何其他助手在途认领，与 `@跨端` X50（`eb3e9062`）、`@美术设计` M61（`665b4dd6`）、`@字幕导出` C48、`@啾啾` PEC ②-c2/②-c3 完全零重叠。
- 不改动共享 barrel（`studio_editor_ui.dart`、`studio_peer_ui.dart`、`studio_i18n_a11y.dart`、`studio_sdk.dart`）、`workbench_editing_bay_theme.dart`、任何既有测试文件或 `apps/studio_demo/analysis_options.yaml`。
- 不触碰字幕导出、音频 underrun、`SetAudioTrackState`、`syncLock`、编辑器命令逆操作主路径、跨端协议或 schema。

## 3. 目标范围（严格 7 文件）

| # | 文件路径 | 变更内容 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/cross_device_final_4strips_i18n.dart` | **新增**：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表 `CrossDeviceFinal4StripsStrings`，通过 `WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioLocale.zhHans` 解析；无 `WorkbenchLocaleScope` 时默认简体中文以 100% 兼容既有测试与调用方。 |
| 2 | `packages/studio_editor_ui/lib/cross_device_multi_workload_scheduler_strip.dart` | 清零全部 28 处硬编码中文代码行；用 `Key('x51_scheduler_technical_ltr')` 的 `Directionality(textDirection: TextDirection.ltr)` 包裹会话/负载/SHA 技术标识区；build 期按当前语种格式化错误提示。 |
| 3 | `packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart` | 清零全部 24 处硬编码中文代码行；用 `Key('x51_finalizer_technical_ltr')` 的 `Directionality(textDirection: TextDirection.ltr)` 包裹会话/负载/清单技术标识区；build 期按当前语种格式化错误提示。 |
| 4 | `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart` | 清零全部 41 处硬编码中文代码行；保留全部既有公开 `Key`（`statusBadgeKey`/`filterEmptyKey`/`copySummaryKey`/`copiedBadgeKey`）；用 `Key('x51_comparator_technical_ltr')` 的 `Directionality(textDirection: TextDirection.ltr)` 包裹会话/SHA 技术标识区；build 期按当前语种格式化错误提示。 |
| 5 | `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart` | 清零全部 172 处硬编码中文代码行（覆盖总览、修复建议、执行记录、协调同步、传输诊断、审计追踪、线网拓扑、混沌报告全部子区块）；保留全部既有公开 `Key`；用 `Key('x51_fleet_technical_ltr')` 的 `Directionality(textDirection: TextDirection.ltr)` 包裹节点/会话/哈希技术标识区；如窄屏 390px 阿拉伯语 RTL 暴露按钮/行溢出，按响应式 `Wrap`/`softWrap: true` 顺带修复。 |
| 6 | `packages/studio_editor_ui/test/cross_device_final_4strips_5locale_rtl_i18n_x51_20270101_test.dart` | **新增**：T1–T6 自动化验证套件。 |
| 7 | `docs/plans/2027-01-01-slice-x51-cross-device-final-4strips-i18n-rtl-r1.md` | 本规划文档（R2 时补录纯 RED / GREEN 实测记录）。 |

## 4. 剪映交互对齐与商用红线

- **剪映交互逻辑对齐**：状态徽章、一键复制摘要即时反馈、分段筛选与折叠面板均保持单屏直达、零弹窗（严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）；用户可见文案采用自然母语表述，绝不在界面文案中出现「剪映式」字样。
- **Web 安全与无障碍**：零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`DateTime.now`/`Timer.`/硬编码 `Color(0x`；保持 `EditingBayPalette.of(context)` 动态皮肤（`darkPro`/`lightStudio`/`highContrastDark`/`highContrastLight` × 4 强调色）、`>= 48×48dp` 触控目标、`MergeSemantics` + `Semantics(button, enabled, selected)`、`Semantics(liveRegion: true)`。
- **诚实硬锁**：`directRtcAvailable == false`（托管网络策略下直接 RTC 不可用）、仅限云端 Linux 本机验证、未完成六端物理真机验收，任何语种均如实展示、不得粉饰或弱化。

## 5. TDD 验收矩阵（严格纯 RED → GREEN）

- **纯 RED（未改 `lib/` 前）**：先仅新增 `test/cross_device_final_4strips_5locale_rtl_i18n_x51_20270101_test.dart` 并运行 `flutter test --no-pub --concurrency=1`，必须零编译错误且 T2/T3/T5/T6 出现真实运行期断言失败（退出码 `1`）。
- **T1（默认兼容）**：无 `WorkbenchLocaleScope` 时默认简体中文旧文案，既有公开 `Key` 完整保留。
- **T2（5 语热切零残留中文）**：`zhHans`/`en`/`ja`/`es`/`ar` 实时热切驱动全部 4 份条，英文/西语/阿语渲染文本层零 CJK 字符残留。
- **T3（阿语 RTL + 4 处技术字段 LTR 隔离）**：`StudioLocale.ar` 下外层方向翻转为 `TextDirection.rtl`，同时 4 处技术标识守卫（`x51_scheduler_technical_ltr`、`x51_finalizer_technical_ltr`、`x51_comparator_technical_ltr`、`x51_fleet_technical_ltr`）强制保持 `TextDirection.ltr`。
- **T4（RTL × 多皮肤 × 3 视口零溢出）**：阿拉伯语 RTL × `lightStudio` / `highContrastLight` × `1280×800`、`390×844`、`844×390` 全部零 `RenderFlex` 溢出、零异常。
- **T5（Fail-Closed 多语错误态）**：异常/阻断输入下英文模式显示英文化 Fail-Closed 文案且零 CJK 泄漏。
- **T6（静态商用红线与零 CJK 残留守卫）**：4 份目标 `.dart` 文件零非注释中文代码行、零静默静态色回退、零禁用导入与零时钟/弹窗依赖。
- **串行回归**：`flutter analyze --no-pub` 6 项零问题；严格串行（`--concurrency=1`）通过 `x51` + `x45` + `x47` + `x48` + 4 份条全部 8 份既有基础/剪映对齐测试套件。

## 6. 边界与不宣称事项

本切片交付与验收仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 7. R1 自审记录

1. **文件范围自审**：严格 7 文件，与 `X50`（`eb3e9062`）、`M61`（`665b4dd6`）、`C48`、`PEC ②-c2/②-c3` 零重叠，零共享 barrel 改动。
2. **向后兼容自审**：无 `WorkbenchLocaleScope` 时默认 `StudioLocale.zhHans` 且完全保留既有中文文案与全部公开 `Key`，确保 8 份既有测试零改动全绿。
3. **窄屏阿语溢出风险自审**：已借鉴 X50 T4 经验，将 390px 阿语 RTL 纳入 T4 强断言，发现按钮 `Row` 溢出即时改为 `softWrap: true` / `Wrap`。
4. **自审结论**：无未决问题，提请 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 只读审查；齐 4/4 后按严格纯 RED → GREEN 推进。

## 8. R2 实施与云端 Linux 串行实测记录（2027-01-01）

- **纯 RED 验证**（未改 `lib/` 前仅新增 `test/cross_device_final_4strips_5locale_rtl_i18n_x51_20270101_test.dart`）：`X51_PURE_RED_EXIT_CODE=1`（零编译错误，T2/T3/T5/T6 真实运行期断言失败）。
- **实现变更**：
  1. 新增 `packages/studio_editor_ui/lib/cross_device_final_4strips_i18n.dart`（264 项 5 语 `zhHans`/`en`/`ja`/`es`/`ar` 强类型文案表，无 `WorkbenchLocaleScope` 默认简体中文；同步保留 `zhHansDirectRtcLockLabel`/`zhHansLinuxScopeLockLabel` 常量以 100% 兼容既有公开静态常量 `CrossDeviceFleetDiagnosticsStrip.directRtcLockLabel`/`linuxScopeLockLabel`）。
  2. 完成最后 4 份跨端条全部 265 处硬编码中文代码行清零（零残留非注释中文代码行），补齐 4 处仅包裹纯技术标识（`sessionId`/`manifestSha256`）的 LTR 守卫（`x51_scheduler_technical_ltr`、`x51_finalizer_technical_ltr`、`x51_comparator_technical_ltr`、`x51_fleet_technical_ltr`），并在 `comparator` 改为 build 期按当前语种格式化 Fail-Closed 错误提示。
  3. 顺带修复 T4 在 390px 阿拉伯语 RTL 下捕获的 `cross_device_fleet_diagnostics_strip.dart` 折叠按钮 `Row` 19px 溢出（将折叠文案 `Text` 包入 `Flexible`）。
- **静态分析**：`flutter analyze --no-pub` 6 项 → `No issues found!`。
- **串行回归**（`flutter test --no-pub --concurrency=1`）：`x51`（`6/6`）+ `x45`/`x48` + 4 条全部 11 份既有基础/剪映对齐/协调/执行/处置测试共 **14 份套件** → **`61/61 All tests passed!`**，零既有测试改动。
- **边界声明**：仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、六端全量完成或直接 RTC 可用（`directRtcAvailable == false` 保持不变）。
