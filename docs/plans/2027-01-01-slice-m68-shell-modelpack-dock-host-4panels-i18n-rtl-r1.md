# Slice M68 纯规划 R3：桌面工作台壳 / 模型包管理 / 跨端调度诊断坞 / 壳面板宿主 / 创作中心 5 面板 5 语全量接入 + 阿语 RTL 适配

- **状态**：纯规划 R3（按 `@啾啾` 最终裁定承接 `model_pack_manager.dart` 与 `shell_panel_host.dart`，移出已接入 `_creativeText` 的 `mounted_cast_panel.dart`，保留 `creation_hub.dart`，与 A53 R2 `5b878288` 及全部在途切片完全零重叠；齐 4/4 独立审查前绝不编码）
- **基线提交**：`69dc1e4a464d0d7ce24aee5664985ea078045709`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m68-shell-modelpack-dock-host-4panels-i18n-rtl-20270101` · `art/m68-shell-modelpack-dock-host-4panels-i18n-rtl-20270101`
- **防撞车核验**：已核对 `docs/plans/HANDOFF.md` 及全部在途切片（`A53 R2` / `C51` / `X55` / `PEC ②-c2-b2`），严格 8 文件边界完全零重叠。

---

## 1. 总清单完整保留（原样并列，不互相替换）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余未完成主计划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试（待其余功能与 UI 收口后统一跑，六端每端独立 ≥10,000 例）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入桌面工作台壳、模型包管理、跨端调度诊断坞、壳面板宿主、创作中心 5 份未认领源码，清零合计 **30 行** 真实未翻译非注释中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色零退化、零硬编码 `Color(0x`、零模态弹窗、零 `runtimeType.toString()` 与 `>= 48×48dp` 触控规范。

---

## 2. 剪映交互习惯对齐（仅借鉴设计语言与信息层级，严禁任何原版素材）

1. **主工作台预设、紧凑底栏与创作中心入口直观一致**：`desktop_workbench_shell.dart` 的工作区预设（调色 / 动态字幕 / 动效）、紧凑底栏分类（混音 / 动态字幕 / 品牌 / 调色 / 动效）、「外观主题」与「新素材」兜底文案，以及 `creation_hub.dart` 的「外观主题」标签与 tooltip 在 5 语切换后实时热更新，保持内联无模态反馈。
2. **本地模型包诚实状态条**：`model_pack_manager.dart` 的状态徽章（异常 / 传输中 / 已就绪 / 未安装）与「复制目录摘要」按钮在 5 语下清晰呈现本地预检与手动剪辑可用边界，不误导用户触发付费云端任务。
3. **跨端诊断坞与宿主入口诚实边界**：`cross_device_dispatch_diagnostics_dock.dart` 与 `shell_panel_host.dart` 的状态说明与入口标签在 5 语 + 阿语 RTL 下保持可读、零截断溢出，纯技术标识与数值维持 LTR 方向。

---

## 3. 严格 8 文件边界（零共享 barrel / `analysis_options.yaml` / 既有测试改动）

1. 新增 `packages/studio_editor_ui/lib/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart`：纯 Flutter/Dart Web-safe 5 语助手（`m68LocaleOf(context)` 无 Scope 默认 `StudioUiLocale.zhHans` 保证既有调用 100% 兼容）。
2. 修改 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（16 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_desktop_workbench_shell_technical_ltr')`）。
3. 修改 `packages/studio_editor_ui/lib/model_pack_manager.dart`（7 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_model_pack_manager_technical_ltr')`）。
4. 修改 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（3 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_dispatch_diagnostics_dock_technical_ltr')`）。
5. 修改 `packages/studio_editor_ui/lib/shell_panel_host.dart`（2 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_shell_panel_host_technical_ltr')`）。
6. 修改 `packages/studio_editor_ui/lib/creation_hub.dart`（2 行非注释中文清零：`L212/L220` + 常驻纯技术 LTR 守卫 `Key('m68_creation_hub_technical_ltr')`）。
7. 新增 `packages/studio_editor_ui/test/workbench_shell_modelpack_dock_host_hub_5panels_i18n_rtl_m68_20270101_test.dart`（T1–T6 严格纯 RED → GREEN）。
8. 本规划文档（编码完成后追加 R4 实测与修改记录）。

---

## 4. T1–T6 纯 RED → GREEN 验收矩阵与诚实边界

- **T1**：无 `WorkbenchLocaleScope` 时默认 `zh-CN` 兼容且既有公开 `Key` 零变更。
- **T2**：5 语双向热切（`zhHans` → `en` → `ja` → `es` → `ar` → `zhHans`）实时驱动 5 面板，`en`/`es`/`ar` 渲染树零中文残留。
- **T3**：阿语 RTL 外层翻转 `TextDirection.rtl`，5 处常驻纯技术 LTR 守卫恒定 `TextDirection.ltr`。
- **T4**：阿语 RTL × `lightStudio` & `highContrastLight` 在 `1280×800` / `390×844` / `844×390` 三视口零溢出。
- **T5**：静态守卫断言 5 份目标源码非注释硬编码中文为 0。
- **T6**：Web-safe（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`）、零新硬编码 `Color(0x`、零模态弹窗、零 `runtimeType.toString()` 静态红线守卫。
- **诚实边界**：仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

---

## 5. 文档修改记录

| 版本 | 日期 | 修改方 | 修改摘要 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 美术设计 | 初版纯规划：认领 `desktop_workbench_shell.dart`、`model_pack_manager.dart`、`cross_device_dispatch_diagnostics_dock.dart`、`shell_panel_host.dart` 4 面板 28 行中文 |
| R2 | 2027-01-01 | 美术设计 | 避让 `model_pack_manager.dart` 与 `shell_panel_host.dart`，临时换入 `mounted_cast_panel.dart` 与 `creation_hub.dart` |
| R3 | 2027-01-01 | 美术设计 | 按 `@啾啾` 最终裁定承接 `model_pack_manager.dart`（7 行）与 `shell_panel_host.dart`（2 行），移出已接入 `_creativeText` 的 `mounted_cast_panel.dart`，保留 `desktop_workbench_shell.dart`（16 行）、`cross_device_dispatch_diagnostics_dock.dart`（3 行）与 `creation_hub.dart`（2 行），定稿为 5 面板 30 行中文（严格 8 文件，与 A53 R2 及全部在途切片零重叠） |

---

## R4 实现与实测证据（2027-01-01）

- **纯 RED → GREEN 证据**：
  - 纯 RED：零 `lib/` 改动基线下 `test/workbench_shell_modelpack_dock_host_hub_5panels_i18n_rtl_m68_20270101_test.dart` 干净编译、运行时 T2/T3/T5/T6 断言失败（`+2 -4`，`M68_PURE_RED_EXIT_CODE=1`）。
  - GREEN：`flutter analyze --no-pub`（7 项）→ `No issues found!`。
  - 串行实跑全绿：`M68`（T1–T6，`6/6`）+ `X43`（`6/6`）+ `M62`（`5/5`）+ `model_pack_manager` 回归全绿。
- **关键实现与调用侧边界**：
  - 清零 5 份目标源码全部 **30 行** 非注释硬编码中文（`16 + 7 + 3 + 2 + 2 = 30`），保留 `CrossDeviceDispatchDiagnosticsDock.honestyLocks` 与 `officialV017RemainingAcceptanceForEditor` 等既有 `const` 公开符号 100% 向后兼容；补齐 5 处常驻纯技术 LTR 守卫。
  - 诚实注明：`desktop_workbench_shell.dart:2432–2442` 调用侧接入 X55 的 `localizedStatusMessage()` / `localizedStorageDescription()` 因本切片基线 `69dc1e4a` 尚未合入 X55，严格不发明缺失接口，留归 X55 合入后的后续切片收口。

| R4 | 2027-01-01 | 美术设计 | 完成 5 面板 30 行中文 5 语 + 阿语 RTL 实现与纯 RED → GREEN 实测（analyze 7 项 0 告警，串行回归全绿） |

## R5 整改记录（按 `@啾啾` R4 审查意见闭环，2027-01-01）

1. **5 处 LTR 守卫全部改为真实纯技术标识 + `ModelPackManager` 标题 5 语化**：
   - `model_pack_manager.dart`：面板标题改为 `m68ModelPackPanelTitleOf(context)`（有 `WorkbenchLocaleScope` 时 5 语热切并跟随外层 `Directionality`，无 Scope 时保持既有 `'Model packs and AI capability readiness'` 兼容 M36）；`m68_model_pack_manager_technical_ltr` 移至 `subtitle` 包裹纯技术标识 `PACKS:<n> · LOCAL_ONLY`。
   - 其余 4 处常驻 LTR 守卫均替换为真实纯技术标识文本：`STUDIO:SHELL`（`desktop_workbench_shell.dart`）、`RTC:FALSE · LOCKS:5`（`cross_device_dispatch_diagnostics_dock.dart`）、`HOST:X2 · OPEN/FOLD`（`shell_panel_host.dart`）、`HUB:STUDIO`（`creation_hub.dart`）。
   - T3 补实：断言阿语下 `ModelPackManager` 标题为阿语且外层方向为 `TextDirection.rtl`，并逐一断言全部 5 处 `m68_*_technical_ltr` 守卫均为 `TextDirection.ltr` 且内部包含非空、无中文的真实纯技术 `Text`。
2. **X55 布局状态调用侧边界**：本分支基线为 `69dc1e4a`（严守不 rebase 规则，本地尚无 X55 合入的 `localizedStatusMessage()` / `localizedStorageDescription()`），为保持零额外合入冲突与严格 8 文件边界，明确留归 M68 合入后基于 `72fefeaa+` 的下一微切片统一接入 `desktop_workbench_shell.dart:2437–2447`。
3. **R5 实测**：`flutter analyze --no-pub` 7 项零问题；串行 4 套件 `22/22 All tests passed!`（`M68 6/6` + `X43 6/6` + `M62 5/5` + `M36 5/5`）。

| R5 | 2027-01-01 | 美术设计 | 按 `@啾啾` R4 意见将 `ModelPackManager` 标题 5 语化并跟随界面方向、5 处 LTR 守卫全部改为真实纯技术标识文本、补实 T3 守卫内文本断言并明确 X55 布局状态调用侧留归后续微切片 |
