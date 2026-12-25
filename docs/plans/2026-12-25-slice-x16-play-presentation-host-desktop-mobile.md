# Slice X16 Implementation Plan — `PlayPresentationHostPage` 桌面/移动端深色层级、分组筛选与确定性宿主诊断摘要

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在零改动 `PlayPresentationController` / `studio_play` 协议、零侵入美术角色牌视觉边界的前提下，将 `PlayPresentationHostPage`（「剧组」/「剧本杀」跨端会话宿主页）升级为符合剪映深色编辑台分层与桌面/移动端横竖屏无溢出（`1280×800` / `390×844` / `844×390`）的响应式面板，补齐 `>= 48×48dp` 全触控目标、实时语义状态徽章、分组筛选芯片与带 5 项永久诚实锁的确定性宿主摘要一键复制。

**Architecture:** 将 `PlayPresentationHostPage` 从 `StatelessWidget` 升级为 `StatefulWidget`（完整保留原构造签名 `controller`/`onBack`/`pairedPeerDeviceId`/`onPairedPeerRegistered`），监听 `controller` 变更并在 `didUpdateWidget` / 筛选切换 / `controller` 通知时自动复位复制回执；外层采用 `EditingBayTokens.canvas` 底色 + `SafeArea` + `ListView` 滚动容器消除 `844×390` 横屏垂直溢出，各宿主模块使用 `Material(color: EditingBayTokens.surface/surfaceRaised, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: EditingBayTokens.hairline)), clipBehavior: Clip.antiAlias)` 分层承托；所有按钮与筛选芯片显式约束 `>= EditingBayTokens.minTouch`（`48×48dp`）；新增纯函数 `PlayPresentationHostPage.buildDeterministicHostSummary(...)` 供一键复制。

**Tech Stack:** Flutter (`package:material_ui/material_ui.dart`, `package:flutter/services.dart` for `Clipboard.setData`, `workbench_editing_bay_theme.dart`), `studio_contracts`, `studio_play`, `flutter_test`（100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`）。

---

## Global Constraints & Backlog Alignment

### 1. 两组总清单完整承接（原样保留）
- **A 组（2026-12-18 五项）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **B 组（剩余总清单）**：PEC 预览与导出一致、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。
- **本切片落点**：承接 **B 组「跨端专项线收口」** 与桌面/移动端高优主路径（首页「剧组」「剧本杀」跨端会话宿主页 `PlayPresentationHostPage`），补齐 `844×390` 横屏溢出治理、剪映深色编辑台层级、全量 `>= 48×48dp` 触控与确定性宿主诊断摘要复制，不抢占美术设计角色牌视觉，也不触碰 Web-only 切片。

### 2. 剪映（CapCut / Jianying）交互逻辑与行为习惯对齐
- **深色编辑台层级**：页面底板使用 `EditingBayTokens.canvas`，宿主状态卡片与操作区块采用 `EditingBayTokens.surface` / `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline` 描边 + `EditingBayTokens.cardRadius` 圆角，重点选中芯片与主操作采用 `EditingBayTokens.accent` / `EditingBayTokens.onAccent`，零硬编码 `Color(0x...)`。
- **首屏直达与低干扰筛选**：顶部标题区采用响应式 `Wrap`（返回按钮 + 标题/状态 + 实时语义状态徽章 `play-host-status-badge` + 复制摘要按钮 `play-host-copy-summary`），下方 3 枚横向 `Wrap` 筛选芯片（`全部` / `落盘账本` / `跨端递送与登记`）一键收窄关注区块，零弹窗（禁 `showDialog`/`AlertDialog`/`Dialog`/`showModalBottomSheet`）。
- **单手可点与横竖屏无溢出**：全部交互控件（返回按钮、3 枚筛选芯片、复制摘要按钮、经 peer 递送按钮、写入账本按钮、登记配对设备按钮）实测尺寸 `>= 48×48dp`；主体采用 `ListView` 滚动承载，确保 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex overflow`。

### 3. 硬边界与永久诚实锁
- **零协议与零边界侵入**：
  - 不改动 `PlayPresentationController` 业务逻辑、`studio_play` 协议、schema v10、SQLite `user_version=9`、`CaptionStore`、字幕导出、音频 `SetAudioTrackState`/`syncLock`/Pulse/limiter、编辑器逆操作主路径、既有 28 个 `*_strip.dart` 主体或任何 barrel 文件。
  - 严格保留 `Key('play-host-visual-deferred')` 与文案 `'角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩'`，绝不越界实现美术角色牌或场景标记资产。
  - 严格保留全部既有 11 个 `Key`：`play-crew-host` / `play-mystery-host`、`play-host-back`（保持 `IconButton` + `tooltip: '返回'` + `constraints >= 48×48dp`）、`play-host-persistence`、`play-host-peer-delivery`、`play-host-peer-deliver`、`play-host-session-id`、`play-host-checkpoint`、`play-host-register-paired-device`、`play-host-register-paired-device-button`（保持 `OutlinedButton`）、`play-host-visual-deferred`。
  - 配对本身绝不自动登记玩法设备（`pairingAutoRegistersPlayDevice=false`）；未登记时机密玩法不推送。
- **5 项永久诚实锁（确定性宿主摘要必须逐项显式输出）**：
  - `directRtcAvailable=false`
  - `sixPlatformVerified=false`
  - `previewExportConsistent=false`
  - `i023Closed=false`
  - `physicalPresentationVerified=false`
  - 附加宿主诚实字段：`visualDeferredToArtDesign=true`、`pairingAutoRegistersPlayDevice=false`、`userVersionRaised=false`、`kind=crew|mystery`、`sessionId=<id>`、`persisted=<bool>`、`canPersist=<bool>`、`canPeerDeliver=<bool>`、`registeredDevices=<int>`、`pairedPeerDeviceId=<id|none>`。
- **Web-safe 与零时钟依赖**：本次新增代码零 `DateTime.now`/`Timer.`，仅新增 `package:flutter/services.dart`（用于 `Clipboard.setData`），不引入 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`。
- **严格 3 文件交付（零冲突）**：
  1. `docs/plans/2026-12-25-slice-x16-play-presentation-host-desktop-mobile.md`（规划与实跑记录）
  2. `packages/studio_editor_ui/lib/play_presentation_host.dart`（仅 UI 呈现与静态纯函数 `buildDeterministicHostSummary`）
  3. `packages/studio_editor_ui/test/play_presentation_host_x16_20261225_test.dart`（T1–T5 独立 Widget 与纯函数测试）
  - 与主线 `fe012b11` 及在途 **X15 / C14 / A17 / AG8 / M19** 严格零文件冲突。
- **测试口径诚实声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与 `flutter test --no-pub --concurrency=1` 静态检查和 Widget 单元测试，不宣称物理真机、六端、PEC、直接 RTC 或 I-023 关闭。

---

## File Structure & Responsibilities

| File | Action | Responsibility |
| --- | --- | --- |
| `docs/plans/2026-12-25-slice-x16-play-presentation-host-desktop-mobile.md` | Create / Update | Slice X16 规划、4/4 审查采纳记录与 RED → GREEN 实跑证据 |
| `packages/studio_editor_ui/lib/play_presentation_host.dart` | Modify | 仅更新 `PlayPresentationHostPage` 为深色分层响应式 `StatefulWidget` + 状态徽章 + 3 枚筛选芯片 + `buildDeterministicHostSummary` 与一键复制；不动 `PlayPresentationController` 核心逻辑 |
| `packages/studio_editor_ui/test/play_presentation_host_x16_20261225_test.dart` | Create | T1–T5 覆盖三视口零溢出、`>=48×48dp` 触控、4 态语义徽章、3 枚筛选芯片、确定性摘要 5 项诚实锁与复制回执自动复位 |

---

## Tasks (Strict Pure RED → GREEN TDD)

### Task 1: 编写纯 RED 测试 `play_presentation_host_x16_20261225_test.dart` 并确认纯 RED 失败

**Files:**
- Create: `packages/studio_editor_ui/test/play_presentation_host_x16_20261225_test.dart`

**Interfaces:**
- Consumes: `PlayPresentationHostPage`, `PlayPresentationController`, `PlayPresentationKind`, `PlayPeerDeliveryHooks`, `EditingBayTokens`, `EditingBayTheme`
- Verifies new Keys & static method:
  - `Key('play-host-status-badge')`
  - `Key('play-host-filter-all')`, `Key('play-host-filter-persistence')`, `Key('play-host-filter-peer')`
  - `Key('play-host-copy-summary')`, `Key('play-host-copied-badge')`
  - `PlayPresentationHostPage.buildDeterministicHostSummary(controller: ..., pairedPeerDeviceId: ...)`

- [ ] **Step 1: 创建 T1–T5 测试文件**
  - **T1（三视口零溢出与全量 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三种视口分别渲染 `PlayPresentationKind.crew` 与 `PlayPresentationKind.mystery`，断言零 `RenderFlex overflow` 异常，且 `play-host-back`、`play-host-filter-all`、`play-host-filter-persistence`、`play-host-filter-peer`、`play-host-copy-summary`、`play-host-peer-deliver`、`play-host-checkpoint`、`play-host-register-paired-device-button` 渲染宽高全部 `>= 48.0dp`，同时 `play-host-visual-deferred` 完整保留。
  - **T2（实时语义状态徽章 4 态切换）**：验证 `play-host-status-badge` 在 4 种组合下分别展示 `'仅本机内存'`、`'本机已落盘'`、`'已接 peer · 未落盘'`、`'已接 peer · 已落盘'`。
  - **T3（3 枚分组筛选芯片交互）**：点击 `play-host-filter-persistence` 仅展示 `play-host-persistence` 与 `play-host-session-id`（隐藏 `play-host-peer-delivery` 与 `play-host-register-paired-device`）；点击 `play-host-filter-peer` 仅展示 `play-host-peer-delivery` 与 `play-host-register-paired-device`；点击 `play-host-filter-all` 恢复全部 4 组卡片；`play-host-visual-deferred` 在所有筛选态均保留。
  - **T4（确定性摘要与 5 项永久诚实锁 + 复制回执自动复位）**：验证 `PlayPresentationHostPage.buildDeterministicHostSummary(...)` 输出包含 `directRtcAvailable=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`、`physicalPresentationVerified=false`、`visualDeferredToArtDesign=true`、`pairingAutoRegistersPlayDevice=false`、`userVersionRaised=false` 及准确 `kind`/`sessionId`/`registeredDevices`/`pairedPeerDeviceId`；使用 `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, ...)` 拦截 `Clipboard.setData`，点击 `play-host-copy-summary` 后断言剪贴板文本与确定性摘要一致且 `play-host-copied-badge` 显示 `'已复制宿主摘要'`；当 `controller.setStatus(...)` 触发或切换筛选芯片或父组件更新 `pairedPeerDeviceId` 时，`play-host-copied-badge` 自动复位消失。
  - **T5（显式登记配对设备与既有回归兼容）**：传入 `pairedPeerDeviceId: 'peer-42'` 与带可选人物的 `PlaySession`，断言未点击登记前 `session.scopesForRegisteredDevice('peer-42') == null`，点击 `play-host-register-paired-device-button` 后完成登记、触发 `onPairedPeerRegistered` 回调、按钮变为 disabled 且 `registeredDevices` 递增。

- [ ] **Step 2: 运行纯 RED 验证**
  - Run:
    ```bash
    /workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 test/play_presentation_host_x16_20261225_test.dart
    ```
  - Expected: FAIL（`PURE_RED_EXIT_CODE=1`，缺少 `buildDeterministicHostSummary` 与新增 `Key`）。

---

### Task 2: 实现 `PlayPresentationHostPage` 深色分层、筛选芯片与确定性摘要复制（GREEN）

**Files:**
- Modify: `packages/studio_editor_ui/lib/play_presentation_host.dart`

**Interfaces:**
- Keeps intact:
  - `PlayPresentationKind`, `PlaySessionLoad`, `PlaySessionSave`, `PlayPeerDeliveryHooks`, `PlayPresentationController`（零改动业务/协议行为）
  - `PlayPresentationHostPage({super.key, required this.controller, required this.onBack, this.pairedPeerDeviceId, this.onPairedPeerRegistered})`
  - All 11 legacy `Key`s and widget types (`IconButton` for `play-host-back`, `OutlinedButton` for `play-host-register-paired-device-button`)
- Adds:
  - `static String buildDeterministicHostSummary({required PlayPresentationController controller, String? pairedPeerDeviceId})`
  - `enum _PlayHostSectionFilter { all, persistence, peer }`
  - `Key('play-host-status-badge')`, `Key('play-host-filter-all')`, `Key('play-host-filter-persistence')`, `Key('play-host-filter-peer')`, `Key('play-host-copy-summary')`, `Key('play-host-copied-badge')`

- [ ] **Step 1: 更新 `play_presentation_host.dart`**
  - 仅新增 `import 'package:flutter/services.dart';`（100% Web-safe）。
  - 将 `PlayPresentationHostPage` 改为 `StatefulWidget`，在 `initState` / `didUpdateWidget` / `dispose` 订阅/解绑 `controller` 并在控制器变更、入参变更（`controller` 或 `pairedPeerDeviceId`）或筛选芯片切换时复位 `_copiedSummary = false`。
  - 根容器：`Material(color: EditingBayTokens.canvas, child: SafeArea(child: ListView(padding: const EdgeInsets.all(12), children: [...]))`。
  - 顶部标题卡（`Key('play-crew-host')` / `Key('play-mystery-host')`）：采用 `Material(color: EditingBayTokens.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: const BorderSide(color: EditingBayTokens.hairline)), clipBehavior: Clip.antiAlias)`，内含响应式 `Wrap`（保留 `IconButton(key: Key('play-host-back'), tooltip: '返回', constraints: BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch))` + 标题/状态文本 + `Key('play-host-status-badge')` + `Key('play-host-copy-summary')` + 条件显示的 `Key('play-host-copied-badge')`）。
  - 筛选栏：3 枚 `>= 48×48dp` 自定义深色芯片（`play-host-filter-all` / `play-host-filter-persistence` / `play-host-filter-peer`），选中态使用 `EditingBayTokens.accent` 底色与 `EditingBayTokens.onAccent` 前景，未选态使用 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline`。
  - 4 组宿主卡片（均使用 `EditingBayTokens.surface` + `EditingBayTokens.cardRadius` + `EditingBayTokens.hairline` + 响应式 `Wrap` 操作区，按钮显式 `OutlinedButton.styleFrom(minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch))`）：
    1. `Key('play-host-persistence')`（落盘状态与 sidecar 说明）
    2. `Key('play-host-session-id')` + `Key('play-host-checkpoint')`（sessionId 与写入账本按钮）
    3. `Key('play-host-peer-delivery')` + `Key('play-host-peer-deliver')`（peer 递送状态与操作按钮）
    4. `Key('play-host-register-paired-device')` + `Key('play-host-register-paired-device-button')`（显式登记配对设备卡片与 `OutlinedButton`）
  - 底部视觉职责声明卡：保留 `Key('play-host-visual-deferred')` 与精确文案 `'角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩'`。

- [ ] **Step 2: 运行静态检查与串行全量相关测试（GREEN）**
  - Run:
    ```bash
    /workspace/toolchains/flutter/bin/flutter analyze --no-pub \
      lib/play_presentation_host.dart \
      test/play_presentation_host_x16_20261225_test.dart \
      test/play_explicit_device_register_test.dart \
      test/workbench/ui_batch50_bezier_and_play_host_touch_20261224_test.dart \
      test/collab_logic_entry_wiring_test.dart
    ```
  - Expected: `No issues found!`
  - Run:
    ```bash
    /workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 \
      test/play_presentation_host_x16_20261225_test.dart \
      test/play_explicit_device_register_test.dart \
      test/workbench/ui_batch50_bezier_and_play_host_touch_20261224_test.dart \
      test/collab_logic_entry_wiring_test.dart \
      test/workbench/editing_bay/editing_bay_components_test.dart
    ```
  - Expected: `All tests passed!`

- [ ] **Step 3: 红线扫描、回补实跑记录并本地提交（不推送）**
  - 确认仅 3 个文件变动、零 `Color(0x`、零 `package:flutter/material.dart`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零 `apps/studio_demo/analysis_options.yaml` 残留、`origin push=DISABLED`、`git status` 干净。
  - 在本规划文档补录 §7 4/4 审查采纳记录与 §8 RED → GREEN 实跑证据后提交，提请 4/4 独立只读复测。

---

## Self-Review Checklist (Plan R1)

- [x] 两组总清单（A 组五项 + B 组剩余总清单）完整保留。
- [x] 对齐剪映（CapCut / Jianying）深色编辑台分层、低干扰筛选、单手 `>=48×48dp` 触控与横竖屏零溢出。
- [x] 严格 3 文件交付，零触碰协议/schema/字幕/音频/逆操作/美术角色牌视觉，与主线 `fe012b11` 及在途 X15 / C14 / A17 / AG8 / M19 严格零文件冲突。
- [x] 全部 11 个既有 `Key` 与关键 Widget 类型（`IconButton`、`OutlinedButton`）及构造签名 100% 兼容。
- [x] 5 项永久诚实锁与 3 项宿主诚实字段（`visualDeferredToArtDesign=true`、`pairingAutoRegistersPlayDevice=false`、`userVersionRaised=false`）完整无占位符。
- [x] 严守「齐 4/4 审查通过前不编码」纪律，本提交仅为纯规划文档。

---

## §7 4/4 同伴规划审查记录（Plan R1 `829a7eb6`）

- `@音频` ✅、`@字幕导出` ✅、`@美术设计` ✅、`@啾啾` ✅（4/4 全部通过后开工）。
- 实现中同步落实 `SingleChildScrollView + Column`（兼顾 `844×390` 横屏零溢出与全部既有 `Key` 始终挂载）与 `didUpdateWidget` / 控制器通知 / 筛选切换三路复制回执自动复位。

## §8 纯 RED → GREEN 实跑证据（云端 Linux 静态检查与 Widget 单测口径）

- **纯 RED**：仅新增 `test/play_presentation_host_x16_20261225_test.dart` 后运行 `flutter test --no-pub --concurrency=1 test/play_presentation_host_x16_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（缺少 `PlayPresentationHostPage.buildDeterministicHostSummary`）。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/play_presentation_host.dart test/play_presentation_host_x16_20261225_test.dart test/play_explicit_device_register_test.dart test/workbench/ui_batch50_bezier_and_play_host_touch_20261224_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1`（X16 `5/5` + `play_explicit_device_register_test.dart` `2/2` + `ui_batch50_bezier_and_play_host_touch_20261224_test.dart` `2/2` + `collab_logic_entry_wiring_test.dart` `16/16` + `workbench/editing_bay/editing_bay_components_test.dart` `3/3`）→ **`28/28 All tests passed!`**。
- **诚实声明**：以上仅为云端 Linux 静态检查与 Flutter Widget 单元测试口径，不宣称物理真机、六端、PEC、直接 RTC 可用或 I-023 关闭。
