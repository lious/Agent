# Slice X36: `PlayPresentationHostPage` 剪映式深色无障碍与跨端主持态打磨 实施规划（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development & superpowers:verification-before-completion when executing after 4/4 peer approval. Do NOT write `.dart` code before 4/4 review (`@啾啾`、`@字幕导出`、`@音频`、`@美术设计`) approves this plan.

**Goal:** 在严格保留既有键名、控件类型契约与剧组/剧本杀跨端会话主持逻辑的前提下，对 `packages/studio_editor_ui/lib/play_presentation_host.dart`（`PlayPresentationHostPage`）完成剪映（CapCut / Jianying）深色工作台无障碍与抗锯齿打磨：公开全部静态 `Key` 常量与动态键构造函数、新增可选 `onSummaryCopied` 回执回调、为 4 处动态状态/诚实提示面补齐 `Semantics(liveRegion: true)`、为全部筛选芯片与操作按钮补齐 `MergeSemantics + Semantics(button, enabled, selected)`、为全部圆角 `Material` 补齐 `clipBehavior: Clip.antiAlias`、并在 `didUpdateWidget` 补齐零 `Timer.` 复制徽章复位。

**Architecture:** 仅原位增强 `packages/studio_editor_ui/lib/play_presentation_host.dart`，零新增 import、零弹窗、零跨层依赖、100% Web-safe，保持视觉展现边界留给美术设计，绝不改动 `PlaySession` / `PlayLanEndpoint` 协议或 `schemas/project.schema.json`。

**Tech Stack:** Flutter 3.32+ (`package:material_ui/material_ui.dart`, `package:flutter/services.dart`, `dart:ui` `Tristate` in tests), `EditingBayTokens`, `PlayPresentationController`.

---

## 一、全局双总清单（原文保留）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 Slice X36 归属项：剧组/剧本杀同会话跨端主持页无障碍收口**）
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台（**本切片 Slice X36 协同项：剪映式深色无障碍一致性；视觉设计本身仍归美术设计**）
3. 音频/字幕/跨端三条专项线收口（**本切片 Slice X36 归属项：跨端专项线收口**）
4. 六端全量可视化交互测试

---

## 二、剪映（CapCut / Jianying）交互对齐与诚实口径

1. **内联零弹窗**：会话账本检查点写入、对等设备投递、已配对设备登记与摘要复制全部在页面内联完成，零 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **深色令牌与抗锯齿一致**：所有表面、边线与文字色严格沿用 `EditingBayTokens`（零硬编码 `Color(0x`）；全部圆角 `Material` 补齐 `clipBehavior: Clip.antiAlias`；全部可点控件保持 `>= 48×48dp`（`EditingBayTokens.minTouch`）。
3. **无障碍语义完整**：
   - 4 处动态状态/提示面补齐 `Semantics(liveRegion: true)`：顶部状态徽章（`statusBadgeKey`）、复制回执徽章（`copiedBadgeKey`）、持久化状态文本（`persistenceKey`）与对等投递状态文本（`peerDeliveryKey`）。
   - 3 枚分区筛选芯片（`filterAllKey` / `filterPersistenceKey` / `filterPeerKey`）与全部操作按钮（`backButtonKey` / `copySummaryButtonKey` / `checkpointButtonKey` / `peerDeliverButtonKey` / `registerPairedDeviceButtonKeyFor(deviceId)`）统一包裹 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)`，且既有 Key 保留在交互控件本体（`IconButton` / `OutlinedButton` / `InkWell`）上以 100% 兼容 `x16` 旧测中 `tester.widget<OutlinedButton>` 断言。
4. **诚实锁与边界声明**：
   - 完整保留既有诚实锁（`directRtcAvailable=false`、`sixPlatformVerified=false`、`physicalPresentationVerified=false`、`previewExportConsistent=false`、`visualPresentationDeferred=true`）与零时钟 `buildDeterministicHostSummary`。
   - 本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 三、严格 3 文件改动边界与零冲突核对

仅允许触碰以下 **3 个文件**（零新增 import，不动任何 barrel、schema、主题或队友文件）：
1. `docs/plans/2026-12-31-slice-x36-play-presentation-host-polish.md`（本规划文档）
2. `packages/studio_editor_ui/lib/play_presentation_host.dart`
3. `packages/studio_editor_ui/test/play_presentation_host_x36_20261231_test.dart`（新增 T1–T5）

- 基线：`origin/feat/studio-foundation-20261125` @ `986e8091`
- 与主线及在途切片（C34 `61280699`、节目画布磁吸参考线 `352dfa94`、PEC 音频倒放修复）**零文件冲突**。

---

## 四、具体接口与实现设计

1. **在 `PlayPresentationHostPage` 公开静态 Key（100% 沿用既有字符串）**：
   - `static Key pageKeyFor(PlayPresentationKind kind) => Key('play-host-${kind.name}');`
   - `static const Key backButtonKey = Key('play-host-back');`
   - `static const Key statusBadgeKey = Key('play-host-status-badge');`
   - `static const Key copySummaryButtonKey = Key('play-host-copy-summary');`
   - `static const Key copiedBadgeKey = Key('play-host-copied-badge');`
   - `static const Key filterAllKey = Key('play-host-filter-all');`
   - `static const Key filterPersistenceKey = Key('play-host-filter-persistence');`
   - `static const Key filterPeerKey = Key('play-host-filter-peer');`
   - `static const Key persistenceKey = Key('play-host-persistence');`
   - `static const Key sessionIdKey = Key('play-host-session-id');`
   - `static const Key checkpointButtonKey = Key('play-host-checkpoint');`
   - `static const Key peerDeliveryKey = Key('play-host-peer-delivery');`
   - `static const Key peerDeliverButtonKey = Key('play-host-peer-deliver');`
   - `static const Key registerPairedDeviceSectionKey = Key('play-host-register-paired-device');`
   - `static const Key visualDeferredKey = Key('play-host-visual-deferred');`
   - `static Key registerPairedDeviceButtonKeyFor(String deviceId) => Key('play-host-register-paired-device-$deviceId');`
2. **新增可选 `onSummaryCopied`（`ValueChanged<String>?`）与 `didUpdateWidget` 零 `Timer.` 复位**：
   - 写入剪贴板后若 `mounted`，置 `_copiedSummary = true` 并触发 `widget.onSummaryCopied?.call(summary)`。
   - `didUpdateWidget` 在 `oldWidget.controller != widget.controller || oldWidget.pairedDevices != widget.pairedDevices` 时复位 `_copiedSummary = false`。
3. **4 处 `Semantics(liveRegion: true)`、统一 `MergeSemantics` 与全圆角 `Material(clipBehavior: Clip.antiAlias)`**。

---

## 五、TDD 实施与验证计划（审批齐 4/4 后执行）

- **纯 RED（零 `lib/` 改动）**：编写 `test/play_presentation_host_x36_20261231_test.dart`（T1 静态 Key / `Clip.antiAlias` / 4 处 `liveRegion`；T2 3 枚筛选芯片与全部按钮 `MergeSemantics + button/enabled/selected`；T3 零时钟 `buildDeterministicHostSummary` / `Clipboard` + `onSummaryCopied` / 无 `Timer.` 多路复位；T4 三视口 `1280×800` / `390×844` / `844×390` 零溢出、零弹窗、`>=48×48dp`；T5 静态 Web-safe 与红线守卫），记录 `X36_PURE_RED_EXIT_CODE=1`。
- **GREEN 验收**：
  - `flutter analyze --no-pub lib/play_presentation_host.dart test/play_presentation_host_x36_20261231_test.dart` → `No issues found!`
  - 串行 3 文件回归（`--concurrency=1`）：`test/play_presentation_host_x36_20261231_test.dart`（5）+ `test/play_presentation_host_x16_20261225_test.dart` + `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3）。

---

## 六、文档修改记录

| 版本 | 日期 | 修改内容 | 审查状态 |
| --- | --- | --- | --- |
| R1 | 2026-12-31 | 基于 `986e8091` 创建 Slice X36 规划 R1（双总清单、剪映深色无障碍对齐、16 组静态 Key、4 处 `liveRegion`、`MergeSemantics`、`onSummaryCopied` 与严格 3 文件边界） | 待 4/4 只读审查 |
| R2 | 2026-12-31 | 补录 R1 4/4 只读过审（`@啾啾`、`@字幕导出`、`@音频`、`@美术设计`）与纯 RED（`X36_PURE_RED_EXIT_CODE=1`）→ GREEN 实证：`flutter analyze --no-pub` `No issues found!`，串行 3 文件回归（X36 `5` + X16 `5` + EditingBayTokens `3`）`13/13 All tests passed!`（限云端 Linux 口径；注：`registerPairedDeviceButtonKey` 沿用既有静态常量 `play-host-register-paired-device-button`，`pageKeyFor` 沿用既有 `play-crew-host`/`play-mystery-host`） | 代码待 4/4 独立只读复测 |
