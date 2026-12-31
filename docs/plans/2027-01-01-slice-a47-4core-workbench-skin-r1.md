# Slice A47 纯规划 R1：4 份核心工作台组件/时间线/监视器/工程检视器静态色 M47 动态皮肤清零

- **日期**：2027-01-01（UTC+8）
- **责任助手**：`@音频`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a47-4core-workbench-skin-20270101` · `audio/a47-4core-workbench-skin-20270101` · 基线 `cca6d173`
- **口径声明**：本切片全部结论限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、必须完整保留的项目总清单

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续）

### 组 B（其余待收口项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 新增商业化收口两项（李帅确认）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、目标与剪映交互对齐
- **目标**：承接全站最后一批静态 `EditingBayTokens` 颜色收口，清零以下 4 份核心工作台组件文件中的全部 **11 处** 静态颜色引用（全部改由 `EditingBayPalette.of(context)` 驱动 4 皮肤 × 4 强调色，保留 `minTouch`/`cardRadius`/`iconSizePanel`/`looksLikeHighContrast` 布局与无障碍辅助）：
  1. `packages/studio_editor_ui/lib/workbench_editing_bay_components.dart`（3 处：`colorFor(status)` ×2 + `surfaceRaised` → `EditingBayPalette.of(context)`，零 `Color(0x`，零「剪映式」）
  2. `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`（4 处：`statusError` ×2 + `focusRing` + `onAccent` → `EditingBayPalette.of(context)`，零 `Color(0x`，零「剪映式」）
  3. `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`（2 处：`canvas` + `surface` → `EditingBayPalette.of(context)`；保持既有 6 条 import 零新增，确保 `m43` T5 通过）
  4. `packages/studio_editor_ui/lib/project_inspector.dart`（2 处：`statusInfo` ×2 → `EditingBayPalette.of(context)`，保留全部既有诚实锁，零 `Color(0x`，零「剪映式」）
- **剪映交互对齐**：遵循剪映工作台四区（监视器、时间线、工程检视器、状态徽章）统一深/浅/高对比皮肤切换与清晰的播放头/选中焦点视觉反馈，零模态弹窗且保持 ≥48×48dp 触控区，不出现「剪映式」字样。

---

## 三、方案对比与选型
- **方案 A（采用）**：直接在上述 4 份核心工作台组件内读取 `EditingBayPalette.of(context)`，替换全部静态颜色令牌（`surfaceRaised`/`canvas`/`surface`/`statusInfo`/`statusError`/`focusRing`/`onAccent` 及 `EditingBayStatus` 映射），不增改共享 barrel 或既有测试。
- **方案 B（不采用）**：将 4 份文件与多语言一次性耦合改动，会打破 `studio_workbench_monitor.dart` 既有 6 条 import 守卫并扩大本切片风险面。

---

## 四、严格 6 文件变更边界（零冲突、零既有测试改动）
1. `packages/studio_editor_ui/lib/workbench_editing_bay_components.dart`
2. `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`
3. `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`
4. `packages/studio_editor_ui/lib/project_inspector.dart`
5. `packages/studio_editor_ui/test/workbench_core_4components_skin_a47_20270101_test.dart`（新增 T1–T5：默认 `darkPro` 零回归、4 皮肤 × 4 强调色实渲与 WCAG AA/AAA 对比度、`lightStudio`/`highContrastLight` 三视口零溢出零弹窗与 ≥48×48dp 触控区、4 文件零静态色残留与 Web-safe 红线守卫）
6. `docs/plans/2027-01-01-slice-a47-4core-workbench-skin-r1.md`（本规划文档，编码后追加 R2 实测实证）

与在途 `A46`/`M60`/`X49`/`PEC ③-b`/`PEC ②-c` 及共享 barrel 完全零冲突。

---

## 五、纯 RED → GREEN TDD 与串行回归计划
1. **纯 RED**：未改 `lib/` 前先写 `test/workbench_core_4components_skin_a47_20270101_test.dart`（T1–T5）并串行运行，确认真实运行时断言失败（`A47_PURE_RED_EXIT_CODE=1`）。
2. **GREEN**：实施上述改动后，`flutter analyze --no-pub` 5 份 Dart 文件须 `No issues found!`，并严格按 `--concurrency=1` 单文件串行跑通 `a47` 新测 + `studio_workbench_monitor_m43_20261231_test.dart` + `project_inspector_m24_20261225_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。
3. **自审红线**：零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零共享 barrel 导入、零 `Color(0x`、零模态弹窗、零 `DateTime.now`/`Timer.`、零触碰 `SetAudioTrackState`/`syncLock`/`LimiterExportAdmission`/I-023/schema v9。

---

## 六、修改记录
| 轮次 | 文档 | 节次 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1（2027-01-01） | `docs/plans/2027-01-01-slice-a47-4core-workbench-skin-r1.md` | 全文 | 无 | 新建 Slice A47 纯规划 R1：明确 4 份核心工作台组件/时间线/监视器/工程检视器 11 处静态色 M47 动态皮肤清零方案、严格 6 文件边界（零改动既有测试、保持 `m43` 6 条 import 守卫）、纯 RED→GREEN TDD 与完整总清单 | 初稿送审（齐 4/4 前不编码） |
| R2（2027-01-01） | `docs/plans/2027-01-01-slice-a47-4core-workbench-skin-r1.md` | 六、修改记录 | 仅 R1 规划 | 齐 4/4 放行后按纯 RED→GREEN 完成 4 份核心工作台文件 11 处静态色清零（纯 RED `A47_PURE_RED_EXIT_CODE=1` `+3 -2`；GREEN `flutter analyze --no-pub` 5 项 `No issues found!`；4 套件 `--concurrency=1` 串行实跑 `a47` 5/5 + `m43` 5/5 + `m24` 5/5 + `strip_editing_bay_tokens_conformance` 3/3 = **18/18 All tests passed!**；零既有测试改动，保留 `m43` 6 条 import 守卫） | R2 实施与实测补录（送审 4/4 独立代码复测） |
