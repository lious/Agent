# Slice M33 规划 R1：`SubscriptionPaywallPanel` 剪映式深色订阅权益工作台与无障碍触控升级

> **负责人**：美术设计助手  
> **独立工作区 / 分支**：`/workspace/studio-art-m33-subscription-paywall-dark-touch-20261226` · `art/m33-subscription-paywall-dark-touch-20261226`  
> **基线提交**：`ffc7a8f3`（`feat/studio-foundation-20261125`，已含 X25 / M31 / C22 / M30 / AG15）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；已完成自审清零，提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、V-022 商店真机支付通过、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片仅升级订阅权益面板 UI 层级与触控，不触碰编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或审批 diff 卡）
3. **跨端工程互通与归档**（保留：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：订阅模拟动作保持原位内联反馈，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 M33 T1–T5 并串行回归既有订阅/主题测试；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（**本切片 M33 直接推进商业化会员与云额度面板 `SubscriptionPaywallPanel` 的剪映式深色卡片层次、`>=48×48dp` 触控与不可关闭模拟商店诚实锁升级**）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore`/零烧录与 XD10/跨端协议）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`SubscriptionPaywallPanel`（`packages/studio_editor_ui/lib/subscription_paywall.dart`，198 行）是 Studio 商业化订阅套餐、云额度进度与权益状态的核心工作台面板。对照最新主线 `ffc7a8f3` 实码，存在四项缺口：

1. **视觉层级扁平**：当前以平铺 `ListTile` 堆叠展示模拟声明、当前套餐、权益状态、额度进度与方案对比，缺少剪映式深色编辑台 `EditingBayTokens.surface` / `surfaceRaised` / `hairline` / `cardRadius` 分区卡片层级与清晰状态色彩映射。
2. **窄栏与移动端易拥挤**：套餐行使用 `ListTile(trailing: OutlinedButton(...))`，在 `240dp` 窄检查器或 `390×844` 移动端容易挤压标题与价格文本；底部操作区 `Wrap` 缺少 `runSpacing`。
3. **触控目标不足 `48×48dp`**：所有 `OutlinedButton`（`subscription-purchase-${plan.productId}`、`subscription-start-trial`、`subscription-restore`、`subscription-manage`）沿用默认紧致高度（40dp），未满足桌面/移动统一 `EditingBayTokens.minTouch`（`>=48×48dp`）。
4. **模拟商店诚实锁与错误/撤销状态缺少 `liveRegion` 播报**：`subscription-simulated-badge`、`subscription-last-error` 与 `subscription-revocation` 尚未包裹 `Semantics(liveRegion: true)`，且文件头注释含字面禁用词（易触发静态 Web-safe 红线误报）。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件）

1. **`packages/studio_editor_ui/lib/subscription_paywall.dart`**（**零新增 import**，100% Web-safe）：
   - **100% 保留** `EditorSubscriptionController`、`SubscriptionPaywallPanel` 的全部构造签名、方法与行为，以及全部既有 Key：`subscription-paywall-panel`、`subscription-simulated-badge`、`subscription-tier`、`subscription-state`、`subscription-quota`、`subscription-quota-bar`、`subscription-plan-comparison`、`subscription-plan-${plan.productId}`、`subscription-purchase-${plan.productId}`、`subscription-start-trial`、`subscription-restore`、`subscription-manage`、`subscription-last-error`、`subscription-revocation`。
   - **剪映式深色分区卡片升级**：
     - 外层容器采用 `Material(key: const Key('subscription-paywall-surface'), color: const Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias, ...)` 包裹 `ExpansionTile`，与 `EditingBayTheme.wrap(panel: EditingBayPanelId.subscriptionPaywall, ...)` 保持兼容。
     - 顶部不可关闭模拟商店诚实锁卡（`subscription-simulated-badge`）包裹 `Semantics(liveRegion: true)`，显式保留「code-layer simulator / not live store / not V-022 pass」诚实声明。
     - **权益与云额度卡**（`Key('subscription-entitlement-card')`，`surfaceRaised` + `hairline` + `cardRadius`）：承载 `subscription-tier`、`subscription-state` 与 `subscription-quota` / `subscription-quota-bar`（`accent` / `hairline` 进度条）。
     - **方案对比卡**（`Key('subscription-plans-card')`，`surfaceRaised` + `hairline` + `cardRadius`）：承载 `subscription-plan-comparison` 与各方案卡片（响应式 `Column` + `Wrap` 替代刚性 `ListTile.trailing`，付费方案主操作按钮采用 `accent`/`onAccent` 高对比且 `>=48×48dp`）。
     - **账户操作区**（`Key('subscription-actions-card')`，`surfaceRaised`）：`Wrap(spacing: 8, runSpacing: 8)` 承载 `subscription-start-trial`、`subscription-restore`、`subscription-manage`，全部 `>=48×48dp`。
     - 错误（`subscription-last-error`）与撤销/退款（`subscription-revocation`）内联提示卡包裹 `Semantics(liveRegion: true)` 并使用 `statusError` / `statusWarn` 边框。
   - 清理文件头注释中的字面 `dart:io` 字样为「Web-safe with no native platform I/O dependencies」。
2. **`packages/studio_editor_ui/test/subscription_paywall_m33_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-m33-subscription-paywall-dark-touch.md`**（本规划文档，R2 补录 4/4 审批与纯 RED → GREEN 实证）。

---

## 3. 零冲突与红线核对

- **零冲突**：与最新主线 `ffc7a8f3` 及在途 **M32 / C23 / X26 / AG16** 严格零文件重叠；不改动 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart` 或 `packages/studio_billing/`。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk`）、零硬编码 `Color(0x...)`、零弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）、零 `DateTime.now`/`Timer.`、不宣称接入真实 StoreKit/Play/Web Checkout 或 V-022 通过。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（深色 `EditingBayTokens` 表面/分区卡 + 全部既有 Key 保真 + 不可关闭 `liveRegion` 模拟商店诚实锁）**
- **T2（模拟购买/试用/恢复/取消续费内联闭环与错误/撤销 `liveRegion` 状态，零弹窗）**
- **T3（四视口 `240dp` 窄检查器 / `390×844` / `844×390` / `1280×800` 展开态零 `RenderFlex` 溢出）**
- **T4（全量交互按钮 `subscription-purchase-*` / `subscription-start-trial` / `subscription-restore` / `subscription-manage` 均满足 `>=48×48dp` 触控目标）**
- **T5（静态 Web-safe、零硬编码 `Color(0x...)`、零弹窗、零时钟红线守卫）**

---

## 5. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `ffc7a8f3` 撰写 Slice M33 规划初稿：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、严格 3 文件零新增 import 边界与 T1–T5 矩阵，完成自审清零，提请 4/4 只读审查 |
| R2 | 2026-12-26 | 补录 4/4 规划审批（啾啾/字幕导出/音频/跨端）、纯 RED（`+2 -3`，`PURE_RED_EXIT_CODE=1`）、GREEN 实现、`flutter analyze --no-pub`（`No issues found!`）与串行回归 `11/11 All tests passed!`（M33 `5` + `subscription_paywall_panel_test` `3` + EditingBayTokens `3`），提请 4/4 代码复测 |
