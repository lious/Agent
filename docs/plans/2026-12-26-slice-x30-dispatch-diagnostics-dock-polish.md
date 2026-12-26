# Slice X30 规划：CrossDeviceDispatchDiagnosticsDock 剪映式深色诊断总坞、五态总览徽标、全量无障碍语义与零时钟确定性摘要打磨

> 状态：**R1 待 4/4 只读审查**（严守规划先行，齐 4/4 且 `@啾啾` 通过前不编码；本切片为纯规划 1 文件，零 `.dart` 改动）。

---

## 0. 组 A / 组 B 双总清单（持续保留，未清零）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（剩余总清单）
1. PEC 预览与导出一致
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

> 本切片聚焦 **组 B 第 3 项（跨端专项线收口）+ 第 2 项（剪映式深色工作台体验对齐）**，补齐 `packages/studio_editor_ui/lib/` 下全部 12 处跨端 UI 组件中**最后 1 处**尚未完成剪映式五态总览、全量无障碍语义与零时钟确定性摘要打磨的主壳诊断总坞 `CrossDeviceDispatchDiagnosticsDock`（X17 已收口 `CrossDeviceProjectHandoffPanel`，X18–X29 已收口全部 11 个子诊断条）。

---

## 1. 背景与目标（对齐剪映深色工作台习惯）

- **现状核查**（基线 `e5610241`，`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`，1265 行）：
  1. 已具备 11 个 XD10 子诊断条内联折叠挂载、实时流绑定（`ComputeSessionShellTelemetryStreamBridge`）、JSON 证据展开/复制与 3 枚诚实锁徽标，且已引入 `package:flutter/services.dart`（**零新增 import**，100% Web-safe）。
  2. 存在四处收口缺口：
     - 顶部缺少剪映式 **五态 `liveRegion` 总览徽标**（`statusBadgeKey`），操作者无法一眼分辨当前总坞处于「单机未采集」「空载就绪」「协同在线」「实时流运行」还是「策略/异常告警」态；
     - 现有全部 5 处 `InkWell` 交互控件（`toggleHeaderKey`、`digestToggleKey`、`resetLiveButtonKey`、`evidenceToggleKey`、`evidenceCopyButtonKey`）均**零 `Semantics` 包装**，读屏器与键盘/焦点辅助无法识别按钮角色及展开/选中态；
     - 仅提供底层 JSON 证据复制，缺少与 X18–X29 一致的 **纯静态零时钟确定性摘要生成器**（`buildDeterministicDockSummary`）+ 一键复制（`copySummaryKey` / `copiedBadgeKey`，纯单机无任何诊断数据时 Fail-Closed 隐藏）与 **5 项永久诚实锁**（`permanentHonestyLocks`）；
     - 已复制提示缺少在折叠/重置/证据切换/实时流更新/`didUpdateWidget` 多路径下的无 `Timer` 自动复位。

---

## 2. 方案对比

| 方案 | 结论与理由 |
| --- | --- |
| **A. 原位增强 `CrossDeviceDispatchDiagnosticsDock`（兼容构造签名 + 保留全部既有 Key & `supportedStripCount == 11`）** | **选用**。零破坏现有主壳挂载、流绑定及 18 个既有测试；一次性补齐五态 `statusBadgeKey`、全部 6 处交互按钮 `MergeSemantics + Semantics(button, selected)`、5 项 `permanentHonestyLocks`、零时钟确定性摘要复制与无 `Timer` 多路复位。 |
| B. 新建独立总览卡片包裹 Dock | 不选。会增加冗余嵌套层，破坏主壳 `dockKey` 既有布局结构与触控密度。 |
| C. 顺手改造 `CrossDeviceDiagnosticsData` 字段模型或改动子 Strip | 不选。超出本切片最小可验收边界，且子 Strip 已由 X18–X29 各自收口。 |

---

## 3. 详细设计

### 3.1 兼容签名与既有不变量（100% 保留）
- 构造签名保持向后兼容，不改必填参数；`supportedStripCount == 11` 与既有全部 10 枚 Key（`dockKey`、`toggleHeaderKey`、`emptyStateKey`、`readinessCardKey`、`digestToggleKey`、`resetLiveButtonKey`、`evidenceToggleKey`、`evidenceCopyButtonKey`、`evidenceJsonPreviewKey`、`evidenceCopiedBadgeKey`）保持原样。
- 不改动 `CrossDeviceDiagnosticsData` 与 `ComputeSessionShellTelemetryStreamBridge` 协议语义，不伪造远端节点或采集态，不出现任何弹窗（`Dialog` / `showModalBottomSheet`）。

### 3.2 新增 Key、五态总览徽标与 5 项永久诚实锁
- 新增 3 枚静态 Key：
  - `statusBadgeKey = Key('cross-device-dock-status-badge')`
  - `copySummaryKey = Key('cross-device-dock-copy-summary')`
  - `copiedBadgeKey = Key('cross-device-dock-copied-badge')`
- **五态总览徽标（`statusBadgeKey`）**，包裹 `Semantics(liveRegion: true)`，使用 `EditingBayTokens` 语义色（零硬编码 `Color(0x`）：
  1. **策略/异常告警**（`statusError`）：存在 `fleetSummary?.hasPolicyViolation == true` 或 `fleetSummary?.receiverClosed == true` 或 `watchdogReport?.quarantinePeerIds.isNotEmpty == true` → `状态：协同告警`；
  2. **实时流运行**（`statusOk`）：已绑定 `telemetryStream` / 活跃实时控制循环快照（`controlLoopSnapshot != null` 或实时流已推入非空诊断数据）且无告警 → `状态：实时流运行`；
  3. **协同在线**（`statusInfo`）：存在远端节点（`peers.isNotEmpty`）或活跃多端诊断产物（`hasAnyArtifact`）且无告警 → `状态：协同在线`；
  4. **空载就绪**（`statusWarn`）：已注入非空 `data`（如角色非 standalone 或已配置协调器/空摘要），尚无活跃产物 → `状态：空载就绪`；
  5. **单机未采集**（`textMuted` / `surfaceRaised`）：`data == null` 或默认纯单机无任何产物与节点 → `状态：单机未采集`。
- **5 项永久诚实锁（`permanentHonestyLocks`）**：
  - `directRtcAvailable=false`
  - `verifiedOnCloudLinuxOnly=true`
  - `sixPlatformVerified=false`
  - `physicalDeviceVerified=false`
  - `previewExportConsistent=false`

### 3.3 全量无障碍语义与 `>= 48×48dp` 触控目标
- 对**全部 6 处交互控件**统一包裹 `MergeSemantics(child: Semantics(button: true, selected: ..., child: ...))` 并保证触控区 `>= EditingBayTokens.minTouch`（48×48dp）：
  1. `toggleHeaderKey`（`selected: _expanded`）
  2. `digestToggleKey`（`selected: _digestExpanded`）
  3. `resetLiveButtonKey`（`selected: false`）
  4. `evidenceToggleKey`（`selected: _evidenceExpanded`）
  5. `evidenceCopyButtonKey`（`selected: _evidenceCopied`）
  6. `copySummaryKey`（`selected: _summaryCopied`）
- `evidenceCopiedBadgeKey` 与 `copiedBadgeKey` 均包裹 `Semantics(liveRegion: true)`。

### 3.4 零时钟确定性摘要与 Fail-Closed 复制复位
- 新增纯静态方法 `CrossDeviceDispatchDiagnosticsDock.buildDeterministicDockSummary(CrossDeviceDiagnosticsData data, {required bool isLiveStreamBound, required int activeStripCount})`：
  - 严格零时钟（禁用 `DateTime.now` / `Timer.`），按固定键序输出 `role`、`peerCount`、`activeStripCount`、`hasAnyArtifact`、`isLiveStreamBound`、`statusLabel` 与 5 项 `permanentHonestyLocks`，相同输入字节级恒等。
- **Fail-Closed**：当处于「单机未采集」（`effectiveData == null` 或 `!effectiveData.hasAnyArtifact && effectiveData.peers.isEmpty && !isLiveStreamBound`）时隐藏 `copySummaryKey`，避免复制空壳摘要。
- **无 `Timer` 多路自动复位**：点击 `toggleHeaderKey`、`digestToggleKey`、`resetLiveButtonKey`、`evidenceToggleKey`、`evidenceCopyButtonKey`，以及实时流新帧到达或 `didUpdateWidget` 变更 `data` 时，立即清零 `_summaryCopied`。

---

## 4. 文件边界（严格 3 文件，齐 4/4 后实施）

1. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（**零新增 import**，100% Web-safe）
2. `packages/studio_editor_ui/test/cross_device_dispatch_diagnostics_dock_x30_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-x30-dispatch-diagnostics-dock-polish.md`（本规划，编码后补录 R2 实证）

- 与最新主线 `e5610241` 及在途切片（X29 / C26 / M35 / AG18）**严格零文件冲突**。
- 绝不触碰字幕导出、音频/I-023、`syncLock`、编辑器逆操作、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、schema 或共享工作区 `/workspace/agent-foundation-20261125`。

---

## 5. 纯 RED → GREEN 验收矩阵与串行回归集

- **T1（兼容 Key + 五态 `liveRegion` + Fail-Closed 隐藏）**：验证 `supportedStripCount == 11`、既有 Key 完整；依次覆盖 5 种总坞状态并验证 `statusBadgeKey` 文案与 `isLiveRegion == true`；纯单机未采集态隐藏 `copySummaryKey`。
- **T2（全量 6 枚按钮 `MergeSemantics + Semantics(button, selected)`）**：在挂载实时数据 + 展开面板的真实场景下，逐一验证 `toggleHeaderKey`、`digestToggleKey`、`resetLiveButtonKey`、`evidenceToggleKey`、`evidenceCopyButtonKey`、`copySummaryKey` 全部满足 `isButton == true`，并验证各折叠/复制按钮在点击前后 `isSelected`（`Tristate.isFalse` ↔ `Tristate.isTrue`）准确翻转。
- **T3（零时钟确定性摘要 + 一键复制 + 多路无 `Timer` 自动复位）**：验证 `buildDeterministicDockSummary` 同输入恒等且含全部 5 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入剪贴板并显现 `liveRegion` `copiedBadgeKey`；分别经切换折叠、切换摘要/证据折叠及 `didUpdateWidget` 更新 `data` 自动清零 `_summaryCopied`。
- **T4（多视口零溢出 + `>= 48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染无 `RenderFlex` 溢出，且各交互控件满足 `>= EditingBayTokens.minTouch`。
- **T5（静态红线 + 5 项 `permanentHonestyLocks` 守卫）**：源码零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`SimpleDialog`/`Dialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`。

### 串行回归集（实施后实跑）
1. `test/cross_device_dispatch_diagnostics_dock_x30_20261226_test.dart`（新增）
2. `test/cross_device_dispatch_live_dock_x6_20261225_test.dart`
3. `test/cross_device_dispatch_evidence_json_x10_20261225_test.dart`
4. `test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`
5. `test/workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart`
6. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 6. 文档修改记录

| 轮次 / 日期 | 修改摘要 |
| --- | --- |
| R1 / 2026-12-26 | 基于主线 `e5610241` 撰写 Slice X30 规划 R1：对跨端最后 1 处未打磨主壳诊断总坞 `CrossDeviceDispatchDiagnosticsDock` 规划五态 `liveRegion` `statusBadgeKey`、全量 6 枚交互控件 `MergeSemantics + Semantics(button, selected)`、5 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicDockSummary` 与无 `Timer` 多路复位；保留组 A/B 双总清单，核实 6 个串行回归路径均存在。待 4/4 只读审查。 |
| R2 | 2026-12-26 | 规划 R1 齐 4/4 通过；采纳 `@美术设计` 提醒第 5 态使用 `EditingBayTokens.textSecondary`；按纯 RED（`X30_PURE_RED_EXIT_CODE=1`）→ GREEN 完成严格 3 文件实现；红线 `X30_REDLINE: CLEAN`，`flutter analyze --no-pub` 0 issues，6 文件串行回归全绿 |
