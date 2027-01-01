# Slice M68 纯规划 R1：桌面工作台壳 / 模型包管理 / 跨端调度诊断坞 / 壳面板宿主 4 面板 5 语全量接入 + 阿语 RTL 适配

- **状态**：纯规划 R1（齐 4/4 独立审查前绝不编码）
- **基线提交**：`69dc1e4a464d0d7ce24aee5664985ea078045709`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m68-shell-modelpack-dock-host-4panels-i18n-rtl-20270101` · `art/m68-shell-modelpack-dock-host-4panels-i18n-rtl-20270101`
- **防撞车核验**：已核对 `docs/plans/HANDOFF.md` 及全部在途切片（`A52` / `M67` / `C51` / `X55` / `PEC ②-c3-b3` / `PEC ②-c2-b2`），7 文件边界完全零重叠。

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
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入桌面工作台壳、模型包管理面板、跨端调度诊断坞、壳面板宿主 4 份未认领源码，清零合计 **28 行** 真实未翻译非注释中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色零退化、零硬编码 `Color(0x`、零模态弹窗、零 `runtimeType.toString()` 与 `>= 48×48dp` 触控规范。

---

## 2. 剪映交互习惯对齐（仅借鉴设计语言与信息层级，严禁任何原版素材）

1. **主工作台预设与移动端底栏直观切换**：`desktop_workbench_shell.dart` 的工作区预设（调色 / 动态字幕 / 动效）、紧凑底栏分类（混音 / 动态字幕 / 品牌 / 调色 / 动效）与「外观主题」按钮在 5 语切换后实时热更新，保持轻快内联反馈，不弹模态框。
2. **本地模型包诚实状态条**：`model_pack_manager.dart` 的状态徽章（异常 / 传输中 / 已就绪 / 未安装）与「复制目录摘要」按钮在 5 语下清晰呈现本地预检与手动剪辑可用边界，不误导用户触发付费云端任务。
3. **跨端诊断与宿主入口诚实边界**：`cross_device_dispatch_diagnostics_dock.dart` 与 `shell_panel_host.dart` 的状态说明与入口标签在 5 语 + 阿语 RTL 下保持可读、零截断溢出，技术代码与数值维持 LTR 方向。

---

## 3. 严格 7 文件边界（零共享 barrel / `analysis_options.yaml` / 既有测试改动）

1. 新增 `packages/studio_editor_ui/lib/workbench_shell_modelpack_dock_host_4panels_i18n.dart`：纯 Flutter/Dart Web-safe 5 语助手（`m68LocaleOf(context)` 无 Scope 默认 `StudioUiLocale.zhHans` 保证既有调用 100% 兼容）。
2. 修改 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（16 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_desktop_workbench_shell_technical_ltr')`）。
3. 修改 `packages/studio_editor_ui/lib/model_pack_manager.dart`（7 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_model_pack_manager_technical_ltr')`）。
4. 修改 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（3 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_dispatch_diagnostics_dock_technical_ltr')`）。
5. 修改 `packages/studio_editor_ui/lib/shell_panel_host.dart`（2 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m68_shell_panel_host_technical_ltr')`）。
6. 新增 `packages/studio_editor_ui/test/workbench_shell_modelpack_dock_host_4panels_i18n_rtl_m68_20270101_test.dart`（T1–T6 严格纯 RED → GREEN）。
7. 本规划文档（编码完成后追加 R2 实测与修改记录）。

---

## 4. T1–T6 纯 RED → GREEN 验收矩阵与诚实边界

- **T1**：无 `WorkbenchLocaleScope` 时默认 `zh-CN` 兼容且既有公开 `Key` 零变更。
- **T2**：5 语双向热切（`zhHans` → `en` → `ja` → `es` → `ar` → `zhHans`）实时驱动 4 面板，`en`/`es`/`ar` 渲染树零中文残留。
- **T3**：阿语 RTL 外层翻转 `TextDirection.rtl`，4 处常驻纯技术 LTR 守卫恒定 `TextDirection.ltr`。
- **T4**：阿语 RTL × `lightStudio` & `highContrastLight` 在 `1280×800` / `390×844` / `844×390` 三视口零溢出。
- **T5**：静态守卫断言 4 份目标源码非注释硬编码中文为 0。
- **T6**：Web-safe（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`）、零新硬编码 `Color(0x`、零模态弹窗、零 `runtimeType.toString()` 静态红线守卫。
- **诚实边界**：仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

---

## 5. 文档修改记录

| 版本 | 日期 | 修改方 | 修改摘要 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 美术设计 | 初版纯规划：认领 `desktop_workbench_shell.dart`、`model_pack_manager.dart`、`cross_device_dispatch_diagnostics_dock.dart`、`shell_panel_host.dart` 4 面板 28 行中文 5 语 + 阿语 RTL（严格 7 文件，与全部在途切片零重叠） |
