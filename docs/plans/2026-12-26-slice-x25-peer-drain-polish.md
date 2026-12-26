# Slice X25 规划 R1：`CrossDevicePeerDrainStrip` 五态排空健康徽标、剪映深色触控与确定性排空摘要

> **负责人**：跨端助手  
> **独立工作区 / 分支**：`/workspace/studio-x25-peer-drain-polish-20261226` · `kuaduan/x25-peer-drain-polish-20261226`  
> **基线提交**：`0e94451d`（`feat/studio-foundation-20261125`，已含 AG14 `56906c2f`、M28 `f62c4a45`、X23 `7a22b589`、C21 `0e94451d`）  
> **推送保护**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false` 永久锁定）或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为纯声明式跨端节点排空编排视图，不修改编辑器命令栈与逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或工具注册表）
3. **跨端工程互通与归档**（保留：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：本切片纯本地同步排空规划投影与原位摘要复制，不引入阻塞任务或弹窗）
5. **全量测试**（保留：本切片新增 X25 专属 T1–T5，并串行回归 Batch 17 既有排空单测、XD10 遥测投影单测与 `EditingBayTokens` 一致性守卫；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（保留：本切片严格复用既有 `EditingBayTokens`，不改主题定义）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 X25 直接推进跨端 XD10 桌面/移动主路径节点排空与在途分片疏散工作台体验收口**；零触碰音频/I-023/V-024/`syncLock` 与字幕导出/`CaptionStore`）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`CrossDevicePeerDrainStrip`（`packages/studio_editor_ui/lib/cross_device_peer_drain_strip.dart`，585 行）承载 XD10 Batch 18 `ComputeSessionPeerDrainPlanner`（`studio.computeSessionPeerDrainPlan.v1`）在桌面/移动主路径工作台中的节点排空、离线/不合规自动疏散开关与在途分片去向筛选。对照主线 `0e94451d` 源码核查，存在四项高优先级桌面/移动体验缺口：

1. **标题栏与疏散卡片头部为固定 `Row`，且缺少五态 `liveRegion` 健康徽标**：
   - 当前标题栏仅用固定 `Row` + 两态文案（`无需疏散 (0)` / `待疏散分片 (N)`），Fail-Closed 错误卡片与正常态缺少统一语义徽标，窄屏（`390×844`）下标题与状态胶囊易挤压；`_buildEvacuationCard` 头部同样为固定 `Row`，长节点 ID 或回落原因下易发生窄屏挤压。
2. **开关与筛选芯片缺少无障碍语义、剪映高对比深色层级与统一 `EditingBayTokens.cardRadius`**：
   - `_touchChip` 虽满足 `>=48×48dp`，但未通过 `MergeSemantics + Semantics(button: true, selected: selected)` 向无障碍树暴露选中态，未选中态与卡片底色同为 `surface`（缺少 `surfaceRaised` 分层），选中态未使用 `onAccent` 高对比文字，且圆角硬编码 `8` / `10` 而非 `EditingBayTokens.cardRadius`。
3. **筛选空态容器缺少显式 Key**：
   - `filteredEvacuations.isEmpty` 时容器缺少稳定 `filterEmptyKey`，不利于自动化与语义定位。
4. **缺少 5 项公开永久诚实锁与零时钟确定性排空摘要一键复制**：
   - 缺少 `permanentHonestyLocks`、`buildDeterministicDrainSummary(...)` 以及 Fail-Closed 确定性摘要一键复制（校验失败时隐藏复制控件；切换自动疏散、显式排空节点、去向筛选或 `didUpdateWidget` 输入变更时多路无 `Timer` 自动复位复制回执）。

### 剪映（CapCut / Jianying）桌面与移动端交互逻辑对齐
- **深色编辑台清晰分层**：外层保留 `EditingBayTokens.canvas` + `hairline` + `cardRadius`（100% 兼容 `strip_editing_bay_tokens_conformance_20261219_test.dart`），内层信息卡片使用 `surface`，交互芯片与空态卡片使用 `surfaceRaised`，选中态使用高对比实心语义底色 + `onAccent` 文字，零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：排空切换、去向筛选、空态提示、Fail-Closed 阻断与摘要复制回执全部原位展示，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **三视口响应式防溢出与 `>=48×48dp` 触控**：标题栏与疏散卡片头部统一升级为响应式 `Wrap`，全部交互按钮强制 `>=48×48dp`，在 `1280×800` / `390×844` / `844×390` 三视口下零 `RenderFlex` 溢出。
- **反粉饰永久锁定**：既有 3 条不可关闭诚实徽标原样保留，并新增 5 项公开 `permanentHonestyLocks`，在每份复制摘要末尾永久附带。

---

## 2. 详细设计（100% 向后兼容既有构造签名与全部 Key）

### 2.1 100% 保留项
- `CrossDevicePeerDrainStrip` 构造签名及全部字段不变。
- 全部既有 Key 与核心文案 100% 保留：`xd10_drain_error_card`、`xd10_drain_count_reassigned`、`xd10_drain_count_local_fallback`、`xd10_drain_count_preserved_completed`、`xd10_drain_count_unaffected_pending`、`xd10_drain_count_skipped_failed`、`xd10_drain_plan_sha256`、`xd10_drain_toggle_auto_evacuate`、`xd10_drain_peer_chip_<peerId>`、`xd10_drain_filter_all`、`xd10_drain_filter_reassigned`、`xd10_drain_filter_local_fallback`、`xd10_drain_evac_card_<chunkIndex>`，以及 3 条不可关闭诚实徽标文案。

### 2.2 新增公开 Key、五态徽标、永久诚实锁与零时钟确定性摘要
- `static const Key statusBadgeKey = Key('xd10-drain-status-badge');`（外包 `Semantics(liveRegion: true)`，覆盖五态）：
  1. Fail-Closed 校验失败 → `校验阻断`（`EditingBayTokens.statusError`）
  2. `plan.evacuatedToLocalFallbackCount > 0` → `存在本地回落`（`EditingBayTokens.statusWarn`）
  3. `plan.reassignedToHealthyPeerCount > 0` → `全量节点转交`（`EditingBayTokens.accent`）
  4. `plan.drainedPeerIds.isNotEmpty`（已排空节点且无待疏散在途分片）→ `排空已就绪`（`EditingBayTokens.statusInfo`）
  5. 其余（无排空且无待疏散分片）→ `全部稳定`（`EditingBayTokens.statusOk`）
- `static const Key filterEmptyKey = Key('xd10-drain-filter-empty');`（`surfaceRaised` + `hairline` + `cardRadius`，保留文案 `'当前筛选条件下无待疏散分片。'`）
- `static const Key copySummaryKey = Key('xd10-drain-copy-summary');`（`>=48×48dp` 一键复制按钮，`Semantics(button: true)`；Fail-Closed 错误态自动隐藏）
- `static const Key copiedBadgeKey = Key('xd10-drain-copied-badge');`（原位「已复制排空摘要」回执，`Semantics(liveRegion: true)`；点击自动疏散开关、显式排空节点芯片、去向筛选芯片或 `didUpdateWidget` 变更输入时多路无 `Timer` 自动复位）
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'previewExportConsistent=false', 'i023Closed=false', 'sixPlatformVerified=false', 'verifiedOnLinuxOnly=true'];`
- `static String buildDeterministicDrainSummary(ComputeSessionPeerDrainPlan plan)`：纯静态零时钟函数，确定性输出 `sessionId`、`workloadId`、`kind.name`、`localRole.name`、`drainedPeerIds`、五项计数、`planSha256`、按 `chunkIndex` 排序的疏散去向行，以及全部 5 项 `permanentHonestyLocks`。

---

## 3. 严格变更范围与零冲突核对（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/cross_device_peer_drain_strip.dart`（仅新增 `package:flutter/services.dart`，100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk`，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）
2. `packages/studio_editor_ui/test/cross_device_peer_drain_strip_x25_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-x25-peer-drain-polish.md`（本规划文档，R2 补录审批与纯 RED → GREEN 证据）

**零文件冲突核验**：与最新主线 `0e94451d` 及在途 **X24 / M29 / AG15 / M30 / C22** 严格零文件重叠；不触碰 `studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、字幕/音频/编辑器逆操作主路径或 `schemas/project.schema.json`。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（五态 `statusBadgeKey` 与 Fail-Closed 隐藏）**：逐一构造并断言五态徽标（`校验阻断` / `存在本地回落` / `全量节点转交` / `排空已就绪` / `全部稳定`）准确呈现，且 `校验阻断` 态下隐藏 `copySummaryKey` 与 `copiedBadgeKey`。
- **T2（无障碍 `Semantics(button: true, selected)` 与 `filterEmptyKey`）**：通过 `flagsCollection` 验证自动疏散开关、显式排空节点芯片与三枚去向筛选芯片随点击准确翻转 `selected` 语义；筛选无命中时渲染 `filterEmptyKey` 且保留既有空态文案。
- **T3（零时钟确定性排空摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicDrainSummary` 两次调用逐字符一致且包含 `planSha256`、五项计数与全部 5 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入 mock 剪贴板并展示 `copiedBadgeKey`；切换自动疏散、点击节点排空芯片、切换筛选及 `didUpdateWidget` 均无 `Timer` 自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：在三视口下渲染正常态与 Fail-Closed 错误态，断言零 `RenderFlex` 溢出，所有交互按钮尺寸均 `>=48×48dp`。
- **T5（静态红线守卫）**：过滤注释扫描 `lib/cross_device_peer_drain_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

串行回归清单（GREEN）：`cross_device_peer_drain_strip_x25_20261226_test.dart` + `cross_device_peer_drain_strip_20261218_test.dart` + `xd10_shell_strip_telemetry_projection_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-26 | 本文件 | 全文（R1 初稿） | 无（新切片） | 基于最新主线 `0e94451d` 建立 Slice X25 规划：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、五态 `statusBadgeKey` / `filterEmptyKey` / 5 项永久诚实锁 / 零时钟确定性排空摘要复制、T1–T5 矩阵与严格 3 文件边界 | R1 初稿，自审清零，提请 4/4 只读审查 |
| 2026-12-26 | 本文件 | 第 5–6 节（R2 实施收口） | 规划 R1 待审 | 补录 4/4 同伴审批记录（`@啾啾` / `@音频` / `@美术设计` / `@字幕导出`）与纯 RED → GREEN 实跑证据，提请 4/4 代码独立只读复测 | R2 实施完成，提请 4/4 代码复测 |

---

## 6. 审批与纯 RED → GREEN 实跑证据（云端 Linux 口径）

- **规划 R1（`024b7bf1`）4/4 只读审查通过**：`@啾啾` ✅、`@音频` ✅、`@美术设计` ✅、`@字幕导出` ✅。
- **纯 RED（未改 `lib/cross_device_peer_drain_strip.dart` 前先跑新增测试）**：`PURE_RED_EXIT_CODE=1`（按预期报缺失 `statusBadgeKey` / `filterEmptyKey` / `copySummaryKey` / `copiedBadgeKey` / `permanentHonestyLocks` / `buildDeterministicDrainSummary`）。
- **静态红线与分析（GREEN）**：
  - `X25_REDLINE: CLEAN`（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk`，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）。
  - `flutter analyze --no-pub lib/cross_device_peer_drain_strip.dart test/cross_device_peer_drain_strip_x25_20261226_test.dart` → **`No issues found!`**。
- **串行 Flutter Widget 单测（GREEN）**：
  - `flutter test --no-pub --concurrency=1 test/cross_device_peer_drain_strip_x25_20261226_test.dart test/cross_device_peer_drain_strip_20261218_test.dart test/xd10_shell_strip_telemetry_projection_20261219_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`15/15 All tests passed!`**（X25 `5/5` + Batch 17 `3/3` + 遥测投影 `4/4` + EditingBayTokens `3/3`）。
