# Slice X18 规划 R1：`CrossDeviceMultiWorkloadSchedulerStrip` 响应式调度头部、优先级计数筛选与确定性调度摘要

- **日期**：2026-12-25
- **负责人**：跨端
- **独立工作区**：`/workspace/studio-x18-multi-workload-scheduler-polish-20261225`
- **分支**：`kuaduan/x18-multi-workload-scheduler-polish-20261225`
- **基线提交**：`9a80f7b6`（`feat/studio-foundation-20261125`）
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**规划 R1（纯文档 1 文件，齐 4/4 前严禁编码与写测试）**

---

## 0. 两组总清单（完整保留，互不替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总计划）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X18 属于本项中的 XD10 同会话跨端多负载计算调度工作台桌面/移动端主路径收口**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映桌面/移动端交互对齐

`CrossDeviceMultiWorkloadSchedulerStrip`（`packages/studio_editor_ui/lib/cross_device_multi_workload_scheduler_strip.dart`）已直接挂载在主工作台 `CrossDeviceDispatchDiagnosticsDock`（`:1187`）中，承载 XD10 同会话跨端多负载优先级调度（`studio.computeSessionMultiWorkloadSchedule.v1`）。当前存在三处桌面/移动端体验缺口：

1. **窄屏刚性 `Row` 挤压风险**：顶栏（第 156 行）与单条负载卡片头部（第 374 行）均使用刚性 `Row`，在 `390×844` 移动竖屏或桌面窄侧栏下易挤压折行失衡，且缺少一眼可辨的调度总状态徽章。
2. **优先级筛选缺少实时计数与空态 Key**：既有筛选芯片（`xd10_multi_filter_all` 与 `xd10_multi_filter_${priority.name}`）未展示各优先级实时负载计数，无匹配项时也缺少稳定空态 Key。
3. **缺少零时间戳确定性调度摘要与一键复制**：多设备算力调度排障时，缺少带完整 `scheduleSha256`、总负载/分片/远端/本地计数、各负载分派结果及 5 项永久诚实锁的纯文本摘要与原位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰语义分层**：严格使用 `EditingBayTokens`（`canvas` / `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `statusInfo` / `minTouch` / `cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零打断弹窗**：总状态徽章、计数筛选、空态与复制回执均在面板内原位呈现，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **桌面与移动端统一 `>=48×48dp` 触控热区**：角色切换、优先级筛选芯片与新增复制按钮均满足 `EditingBayTokens.minTouch`（`>=48×48dp`），在 `1280×800` / `390×844` / `844×390` 三视口零溢出。
- **跨端诚实锁永久可见**：直连 RTC 仍不可用（`directRtcAvailable=false`），绝不引入直连 RTC 开关或绕过。

---

## 2. 详细设计（100% 向后兼容既有签名、Key 与文案）

### 2.1 100% 保留项
- 构造签名不变：`CrossDeviceMultiWorkloadSchedulerStrip({super.key, required this.sessionId, required this.initialLocalRole, required this.peers, required this.workloads, this.onScheduleChanged})`。
- 完整保留全部既有静态/动态 Key：`xd10_multi_workload_error_card`、`xd10_multi_count_workloads`、`xd10_multi_count_chunks`、`xd10_multi_count_remote`、`xd10_multi_count_local`、`xd10_multi_schedule_sha256`、`xd10_multi_role_coordinator`、`xd10_multi_role_standalone`、`xd10_multi_filter_all`、`xd10_multi_filter_${priority.name}`、`xd10_multi_workload_card_${entry.dispatchRank}`。

### 2.2 新增静态 Key、5 项永久诚实锁与零时间戳确定性摘要
- 新增 Key：
  - `Key('xd10_multi_status_badge')`：顶栏实时调度状态徽章（Fail-Closed 阻断→`statusError`「校验阻断」、有远端分派且无本地回退→`statusOk`「全远端并行」、远端+本地混合→`statusInfo`「混合调度」、全本地→`statusWarn`「单机本地」）。
  - `Key('xd10_multi_filter_empty')`：筛选结果为空时的原位空态提示。
  - `Key('xd10_multi_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏）。
  - `Key('xd10_multi_copied_badge')`：原位「已复制调度摘要」回执，支持**三路自动复位（零 `Timer`）**：切换角色、切换优先级筛选、`didUpdateWidget` 变更输入时自动复位。
- 公开常量 `static const List<String> permanentHonestyLocks`（5 项）：
  - `directRtcAvailable=false`
  - `sixPlatformVerified=false`
  - `previewExportConsistent=false`
  - `i023Closed=false`
  - `physicalDeviceVerified=false`
- 纯静态函数 `static String buildDeterministicScheduleSummary(ComputeSessionMultiWorkloadSchedule schedule)`：零 `DateTime.now()`、零随机数，按固定行序输出 `schema`、`sessionId`、`localRole`、`scheduleSha256`、四项计数、各负载分派行及全部 5 项 `permanentHonestyLocks`。

### 2.3 响应式头部与负载卡片头部
- 第 156 行顶栏与第 374 行单条负载卡片头部由刚性 `Row` 升级为响应式 `Wrap`，保障三视口零 `RenderFlex` 溢出。
- 优先级筛选芯片保留原 Key，展示实时计数并采用 `EditingBayTokens.accent` / `onAccent` 选中态高亮。

---

## 3. 严格文件范围与零冲突边界（编码严格 3 文件）

仅新增 `import 'package:flutter/services.dart';`（100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_multi_workload_scheduler_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-25-slice-x18-multi-workload-scheduler-polish.md`（本规划文档，完工后补录 4/4 审查与 RED → GREEN 证据）

### 红线与零冲突声明
- 不改动 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、字幕导出/烧录、音频 I-023/V-024、`syncLock` 或编辑器逆操作主路径。
- 与主线 `9a80f7b6` 及在途 **M22 / C16 / AG10** 严格零文件冲突。

---

## 4. TDD 验收矩阵（齐 4/4 后先纯 RED 再转 GREEN）

- **T1（状态徽章与既有 Key 零回归）**：验证协调者远端/混合调度、单机本地与 Fail-Closed 错误态下 `xd10_multi_status_badge` 语义正确且全部既有 Key 与诚实声明 100% 保留。
- **T2（优先级计数筛选与空态）**：验证全部与各优先级筛选芯片实时计数、选中态高亮与无匹配项时渲染 `xd10_multi_filter_empty`。
- **T3（确定性摘要、一键复制、三路自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicScheduleSummary` 两次调用逐字符一致、含 `scheduleSha256` 与 5 项 `permanentHonestyLocks`；点击 `xd10_multi_copy_summary` 写入 mock 剪贴板并展示 `xd10_multi_copied_badge`；切角色 / 切筛选 / `didUpdateWidget` 三路自动复位；Fail-Closed 态隐藏复制按钮。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：三视口零 `RenderFlex` 溢出，角色切换、筛选芯片与复制按钮均满足 `width >= 48 && height >= 48`。
- **T5（源码静态 Web-safe 与红线守卫）**：断言零禁止 import、零 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、零 `studio_sdk.dart`/`studio_editor_ui.dart` barrel，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 5. 诚实范围声明
本切片仅在云端 Linux 环境以 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 6. 规划 R1 4/4 审查与纯 RED → GREEN 实施实测记录（2026-12-25）

- **规划 R1（`167ece94`）4/4 通过**：音频、啾啾、美术设计、字幕导出均完成独立只读审查通过 ✅（已落实美术设计提示：选中芯片使用 `EditingBayTokens.accent` / `EditingBayTokens.onAccent` 保证对比度 `>= 4.5:1`，圆角统一 `BorderRadius.circular(EditingBayTokens.cardRadius)`，补齐 `Semantics(button: true, selected: selected)`）。
- **纯 RED 验证**：先落盘 `test/cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart`（T1–T5），未改实现前执行 `flutter test --no-pub test/cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart` 返回 `PURE_RED_EXIT_CODE=1`（缺失 `buildDeterministicScheduleSummary` / `permanentHonestyLocks`）。
- **GREEN 验证（云端 Linux 静态检查与 Widget 单测口径）**：
  - `flutter analyze --no-pub lib/cross_device_multi_workload_scheduler_strip.dart test/cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart test/cross_device_multi_workload_scheduler_strip_20261219_test.dart` → **No issues found!**
  - `flutter test --no-pub --concurrency=1 test/cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart test/cross_device_multi_workload_scheduler_strip_20261219_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **11/11 All tests passed!**
- **范围与诚实口径**：严格 3 文件改动（`cross_device_multi_workload_scheduler_strip.dart`、`cross_device_multi_workload_scheduler_strip_x18_20261225_test.dart`、本规划文档），仅新增 `package:flutter/services.dart` 导入，100% Web-safe；仅代表云端 Linux 静态检查与 Widget 单测通过，不宣称物理真机、六端、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
