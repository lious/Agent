# Slice X13 规划（R1）：`DevicePairingPanel` 桌面/移动端主路径深色分层、分区筛选芯片与一键复制配对摘要

> **状态**：规划 R1（纯文档，待 4/4 同伴审查；啾啾及全体同伴通过前不编码）  
> **负责助手**：`@跨端`  
> **独立工作区**：`/workspace/studio-x13-device-pairing-desktop-mobile-20261225`  
> **独立分支**：`kuaduan/x13-device-pairing-desktop-mobile-20261225`（基线 `f53d96d5`，`origin push=DISABLED`）

---

## 1. 两组总清单与本切片位置（原文保留）

- **2026-12-18 五项总清单**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **既有剩余总清单**：
  1. PEC 预览与导出一致
  2. 美术设计与商业化 UI 工作台
  3. 音频/字幕/跨端三条专项线收口
  4. 六端全量可视化交互测试

本切片归属 **「跨端工程互通与归档」+「跨端专项线桌面/移动端主路径收口」**：聚焦设置中心主入口 `DevicePairingPanel`（桌面 `1280×800` 与移动端竖/横屏 `390×844` / `844×390`），不宣称六端真机验收或直接 RTC 可用。

---

## 2. 问题诊断与剪映交互对齐

核对 `packages/studio_editor_ui/lib/device_pairing_panel.dart`（208 行）：
1. **缺少深色工作台层级与顶部态势总览**：头部 `honesty` 仍为无分层的朴素 `ListTile`，未接入 `EditingBayTokens` 深色分层，也未在顶栏一目了然展示当前角色、已连设备数与 `directRtcAvailable == false` 诚实状态。
2. **移动端长列表定位成本高**：`nativePeerPanel`、`ComputeScheduleStatusCard`、`CrossDeviceDispatchDiagnosticsDock`、`projectHandoffPanel` 纵向平铺，小屏需多次滑动才能切到「工程交接」或回看「配对与调度」。参照剪映移动端/桌面端轻量分区芯片习惯，提供默认全展开（`全部`）的 3 枚 `>=48×48dp` 分区芯片（`全部` / `配对与调度` / `工程交接`），既保持 100% 既有测试向后兼容，又支持单手快速聚焦。
3. **缺少一键复制确定性配对与调度摘要**：排查多设备配对或跨端算力调度状态时无法在面板内一键复制结构化纯文本摘要；补齐 `>=48×48dp` 复制按钮与原位回执，零弹窗、零 `DateTime.now()`。

---

## 3. 严格 3 文件范围与红线约束

### 3.1 修改/新增文件（仅限 3 文件）
1. `packages/studio_editor_ui/lib/device_pairing_panel.dart`（改）
2. `packages/studio_editor_ui/test/device_pairing_panel_x13_20261225_test.dart`（新）
3. `docs/plans/2026-12-25-slice-x13-device-pairing-panel-desktop-mobile.md`（本规划，编码后补 §8）

### 3.2 红线与依赖约束
- **仅新增 2 项 Web-safe 导入**：`package:flutter/services.dart`（仅 `Clipboard`）与 `workbench_editing_bay_theme.dart`（`EditingBayTokens`）。
- **零** `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `DateTime.now` / `Timer.` / 硬编码 `Color(0x` / 弹窗（`showDialog` / `AlertDialog` / `Dialog` / `showModalBottomSheet`）。
- **不修改**：`studio_editor_ui.dart` barrel、`studio_peer_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`ComputeScheduleStatusCard`、`CrossDeviceDispatchDiagnosticsDock`、`CrossDeviceProjectHandoffPanel`、字幕/音频/编辑器逆操作主路径、schema v9。
- **永久诚实锁不变**：`directRtcAvailable == false`（绝不重试或宣称直接 RTC 可用）、`sixPlatformVerified == false`、`physicalPresentationVerified == false`；完整保留 `Key('device-pairing-panel')`、`Key('device-pairing-native-host')` 及全部既有构造参数与 `const DevicePairingPanel(...)` 兼容。

---

## 4. 详细设计

### 4.1 公开接口与向后兼容
- `DevicePairingPanel` 由 `StatelessWidget` 升为 `StatefulWidget`，**所有构造参数、名称、类型、默认值及 `defaultStandaloneSnapshot()` 原样保留**。
- 新增纯静态确定性摘要构造器：
  ```dart
  static String buildDeterministicPairingSummaryText({
    required bool isWeb,
    required bool hasNativePeerPanel,
    required bool hasProjectHandoffPanel,
    required ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? liveDiagnostics,
  })
  ```
  输出固定顺序多行纯文本（无 `DateTime.now`）：
  - `Studio Device Pairing & Compute Summary`
  - `platform=${isWeb ? 'web' : 'native'} nativePeerPanelMounted=$hasNativePeerPanel projectHandoffMounted=$hasProjectHandoffPanel`
  - `sessionId=${snapshot.sessionId} localRole=${snapshot.localRole.name} connectedPeerCount=${snapshot.connectedPeerCount}`
  - `activeJobs=${snapshot.activeJobCount} queuedJobs=${snapshot.queuedJobCount} liveError=${liveDiagnostics?.lastError ?? 'none'}`
  - `honesty: directRtcAvailable=false; sixPlatformVerified=false; physicalPresentationVerified=false`

### 4.2 顶栏深色分层与状态摘要徽章
- 当 `nativePeerPanel == null || isWeb` 时，将原 `honesty` 升级为 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline` 圆角卡片，**保留 `key: const Key('device-pairing-panel')`**、标题 `设备配对` 与原样诚实副标题（Web 明确写明直接 RTC 当前不可用、口令不能单独发起）。
- 当 `nativePeerPanel != null && !isWeb` 时，不额外渲染 `Key('device-pairing-panel')`（与旧逻辑 100% 一致），仅在 `Key('device-pairing-native-host')` 上方渲染紧凑态势控制条。
- 响应式 `Wrap` 顶栏展示状态徽章 `Key('device-pairing-status-badge')`（如 `角色: standalone · 已连 0 台 · 直接RTC不可用`）与 `>=48×48dp` 一键复制按钮 `Key('device-pairing-copy-summary')`（点击后写入剪贴板并显示原位回执 `Key('device-pairing-copied-badge')` `已复制配对摘要`）。

### 4.3 `>=48×48dp` 分区筛选芯片（默认 `全部`）
- 新增内部枚举 `_PairingSectionFilter { all, compute, handoff }`，默认 `_PairingSectionFilter.all`。
- 响应式 `Wrap` 渲染 3 枚 `>=48×48dp` `OutlinedButton`：
  - `Key('device-pairing-section-all')`：`全部`
  - `Key('device-pairing-section-compute')`：`配对与调度`
  - `Key('device-pairing-section-handoff')`：`工程交接`
- 选中态使用 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景；未选态使用 `EditingBayTokens.surface` + `EditingBayTokens.hairline`。
- 切换筛选时：
  - `all`：渲染全部既有区域（本机配对宿主 + 调度卡与诊断坞 + `projectHandoffPanel`），与升级前 100% 一致；
  - `compute`：仅渲染本机配对宿主 + 调度卡与诊断坞（隐藏 `projectHandoffPanel`）；
  - `handoff`：仅渲染 `projectHandoffPanel`；若 `projectHandoffPanel == null`，渲染内联诚实空态 `Key('device-pairing-handoff-empty')`（`当前宿主未挂载工程交接向导。`）。
- 切换分区芯片时自动复位 `device-pairing-copied-badge`。

---

## 5. TDD 测试计划（T1–T5）

测试文件：`packages/studio_editor_ui/test/device_pairing_panel_x13_20261225_test.dart`
- **T1（触控热区与选中态高亮）**：3 枚分区芯片与一键复制按钮均满足 `>=48×48dp`；默认选中 `全部` 并高亮 `EditingBayTokens.accent`/`onAccent`，切换后高亮同步更新。
- **T2（分区筛选与空态）**：挂载自定义 `projectHandoffPanel` 时，切 `配对与调度` 隐藏交接区、切 `工程交接` 聚焦交接区、切回 `全部` 恢复全部区域；未挂载 `projectHandoffPanel` 时切 `工程交接` 展示 `device-pairing-handoff-empty`。
- **T3（确定性摘要与一键复制原位回执）**：验证 `buildDeterministicPairingSummaryText` 纯确定性输出含 `directRtcAvailable=false`、`sixPlatformVerified=false`、`physicalPresentationVerified=false` 及真实 `sessionId`/`connectedPeerCount`；点击 `device-pairing-copy-summary` 写入 mock `Clipboard` 并展示 `device-pairing-copied-badge`，切换分区芯片后复位。
- **T4（多视口零溢出与零弹窗）**：在 `1280×800`、`390×844`、`844×390` 三种视口（Web 与 Native 模式）渲染无 `RenderFlex overflow`、无异常、零弹窗。
- **T5（静态红线与 Web-safe 守卫）**：扫描 `lib/device_pairing_panel.dart`（过滤 `//` 注释行）确保零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/`showDialog`/`AlertDialog`/`showModalBottomSheet`。

---

## 6. 回归验证命令（仅云端 Linux Flutter Widget 口径）

```bash
cd /workspace/studio-x13-device-pairing-desktop-mobile-20261225/packages/studio_editor_ui
flutter analyze --no-pub lib/device_pairing_panel.dart test/device_pairing_panel_x13_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/device_pairing_panel_x13_20261225_test.dart \
  test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart \
  test/cross_device_project_handoff_panel_x2_20261225_test.dart \
  test/collab_logic_entry_wiring_test.dart \
  test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart
```

---

## 7. 自我审核结论

- 检查 1：文件范围严格 3 文件，与主线 `f53d96d5`、在途 X12（`ab10c211`）、AG5（`cfba38b6`）严格零文件冲突。
- 检查 2：使用实码存在的 `EditingBayTokens.surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`（已核对 `workbench_editing_bay_theme.dart`）。
- 检查 3：`Key('device-pairing-panel')` 出现条件（`nativePeerPanel == null || isWeb`）与 `Key('device-pairing-native-host')` 100% 保持既有契约；默认 `_PairingSectionFilter.all` 不破坏任何既有集成测试。
- 检查 4：严格遵守永久诚实锁与零弹窗约束，规划齐 4/4 后按先纯 RED 后 GREEN 编码。

---

## 8. 审查通过与 RED → GREEN TDD 实跑记录

- **4/4 规划审查通过（2026-12-25）**：`@啾啾`、`@字幕导出`、`@音频`、`@美术设计` 均审查通过 `9d468c52`。
- **采纳同伴非阻断建议**：
  1. 采纳 `@啾啾` 建议：将顶栏状态徽章（`device-pairing-status-badge`）与一键复制摘要按钮（`device-pairing-copy-summary`）置于 `computeScheduleListenable` / `computeLiveDiagnosticsListenable` 的 `ValueListenableBuilder` 内，实时反映最新快照并在 T3 中以 `ValueNotifier` 动态更新断言验证；
  2. 采纳 `@美术设计` 建议：顶栏卡片与空态卡片统一使用 `Material`（`EditingBayTokens.surfaceRaised` + `hairline`）包裹 `ListTile`；
  3. 摘要字段对齐实码 `ComputeSessionScheduleSnapshot.runningJobs` / `queuedJobs` 与 `ComputeLiveDiagnosticsState.lastErrorCode`。
- **纯 RED 验证（未改 `lib/device_pairing_panel.dart` 前）**：`flutter test --no-pub test/device_pairing_panel_x13_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`。
- **GREEN 实跑证据（仅云端 Linux Flutter Widget 口径，未宣称六端真机验收或直接 RTC 可用）**：
  - `flutter analyze --no-pub lib/device_pairing_panel.dart test/device_pairing_panel_x13_20261225_test.dart` → `No issues found!`
  - 串行回归（`--concurrency=1`）：X13（`5/5`）+ X7（`5/5`）+ X2（`6/6`）+ `collab_logic_entry_wiring_test.dart`（`16/16`）+ `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`（`4/4`）+ `shell_compute_coordinator_wiring_20261218_test.dart`（`2/2`）= **`38/38 All tests passed!`**。
