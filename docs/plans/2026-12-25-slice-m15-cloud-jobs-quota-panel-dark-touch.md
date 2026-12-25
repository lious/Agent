# Slice M15 规划 R1：`CloudJobsQuotaPanel` 深色分层、云任务四步主操作高亮、语义状态卡片与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`44ccb421`**（已合入 C10 `cb6f3c00`、X11 `44ccb421`）
- **独立工作区 / 分支**：`/workspace/studio-art-m15-cloud-jobs-quota-panel-20261225` · `art/m15-cloud-jobs-quota-panel-dark-touch-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart`、`packages/studio_editor_ui/test/cloud_jobs_quota_panel_m15_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件），与在途 **M14** / **A14** / **AG4** / **C11** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `44ccb421`）

核对 `packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart`（253 行，0 `EditingBayTokens` 引用，0 `minTouch` 引用）发现 4 个视觉与交互缺口：
1. **触控热区不足与窄屏拥挤**：4 个流程按钮（`cloud-quote-image`、`cloud-confirm-quote`、`cloud-submit-job`、`cloud-dispatch-job`）均为裸 `OutlinedButton`，未约束 `EditingBayTokens.minTouch`（`48×48dp`），`Wrap` 缺 `runSpacing: 8` 与水平留白。
2. **缺少四步流程主操作引导高亮**：云任务遵循「Quote → Confirm → Submit → Dispatch」顺序，但当前 4 个按钮视觉权重完全一致，用户无法一眼看出当前应点击的下一步操作。
3. **缺少深色分层与语义反馈卡片**：
   - `cloud-budget-indicator`、`cloud-quote-preview`、`cloud-confirmation`、`cloud-outbox-status`、`cloud-last-error` 均为扁平裸 `ListTile`，缺少基于 `Material` + `EditingBayTokens.surfaceRaised` 的暗色卡片分组与语义色边框（熔断器打开/报错 `statusError`、报价预览 `statusInfo`、确认/队列回执 `statusOk`）；
   - 缺少一眼可见的剩余额度与流程状态摘要徽章（`cloud-active-summary-badge`）。
4. **必须原样保留的既有契约与永久诚实锁**：
   - 完整保留 `EditingBayTheme.wrap(panel: EditingBayPanelId.cloudQuota, ...)`、`EditingBayHonestyFrame`、非可关闭 `cloud-simulated-badge` 及全部既有静态 `Key`；
   - 全部 4 项模拟云网关永久诚实锁（`simulated == true`、`liveProviderConnected == false`、`liveNetworkCalls == 0`、`paidApiSpendUsd == 0`）绝不改动。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，零新增导入）

1. **Modify `packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart`**（零新增导入）：
   - 新增私有 `_panelActionStyle({required bool active})`：统一 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 与 `MaterialTapTargetSize.padded`，激活下一步主操作用 `EditingBayTokens.accent`/`onAccent`，常规态用 `surfaceRaised`/`textPrimary` + `hairline`，禁用态用 `EditingBayTokens.disabled`，零硬编码 `Color(0x...)`。
   - 新增私有 `_framedSection({required Widget child, int borderToken = EditingBayTokens.hairline})`：使用 `Material(color: Color(EditingBayTokens.surfaceRaised), shape: RoundedRectangleBorder(side: BorderSide(color: Color(borderToken)), borderRadius: BorderRadius.circular(10)), clipBehavior: Clip.antiAlias, child: child)`。
   - 新增轻量状态摘要徽章 `Key('cloud-active-summary-badge')`：展示当前剩余额度（`Credits`）、熔断器状态（`Closed` / `Open`）与推荐下一步（`Quote` / `Confirm` / `Submit` / `Dispatch`）。
   - 四步按钮动态高亮当前可执行下一步：
     - `lastQuote == null` → 高亮 `cloud-quote-image`；
     - `lastQuote != null && lastConfirmation == null` → 高亮 `cloud-confirm-quote`；
     - `lastConfirmation != null && lastJob == null` → 高亮 `cloud-submit-job`；
     - `lastJob != null` → 高亮 `cloud-dispatch-job`；
   - 语义边框：`cloud-budget-indicator` 在熔断器开启时用 `statusError`（否则 `hairline`），`cloud-quote-preview` 用 `statusInfo`，`cloud-confirmation` 与 `cloud-outbox-status` 用 `statusOk`，`cloud-last-error` 用 `statusError`，全程零弹窗。
2. **Create `packages/studio_editor_ui/test/cloud_jobs_quota_panel_m15_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（全部 4 个流程按钮 `>=48×48dp` 触控热区守卫）**：展开 `CloudJobsQuotaPanel`，测量 4 个按钮均满足 `width >= 48 && height >= 48`。
   - **T2（四步主操作高亮流转 + `cloud-active-summary-badge` 实时同步）**：依次触发 Quote → Confirm → Submit → Dispatch，验证当前下一步按钮具备 `EditingBayTokens.accent` 背景且 `cloud-active-summary-badge` 同步更新。
   - **T3（语义状态卡片 + 4 项永久诚实锁守卫）**：验证未报价直接 Submit 触发 `cloud-last-error` 原位渲染，以及全流程中 `simulated == true`、`liveProviderConnected == false`、`liveNetworkCalls == 0`、`paidApiSpendUsd == 0`、零弹窗。
   - **T4（三视口零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开并跑通报价→确认→提交→分发，断言零 `RenderFlex overflow` 且零弹窗。
   - **T5（静态 Web-safe 与红线守卫）**：过滤注释行后扫描 `cloud_jobs_quota_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`。
3. **Update `docs/plans/2026-12-25-slice-m15-cloud-jobs-quota-panel-dark-touch.md`**：编码完成后在 §8 补记 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `cloud_jobs_quota_panel.dart` 内联升级 `EditingBayTokens` 暗色分层、四步动态主操作高亮、语义状态卡片与 `>=48×48dp` 热区 | 严格 3 文件、零新增导入、100% 兼容既有测试与 `Key`、零弹窗、零文件冲突 | 仅升级 UI 视觉与触控体验，不改动底层模拟网关逻辑 | **采用** |
| **方案 B**：新开报价确认弹窗 | — | 违反「能在当前页面完成就不新开弹窗」原则，打断剪辑流 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice M15 规划落点 |
|---|---|---|
| 多步云任务引导 | 当前可执行的主操作以高对比强调色突出，其余辅助/未解锁步骤视觉退后 | Quote → Confirm → Submit → Dispatch 动态 `EditingBayTokens.accent`/`onAccent` 高亮 + `cloud-active-summary-badge` |
| 额度与拦截反馈 | 报价、确认、队列与报错在当前面板原位呈现，不弹模态框打断 | `statusInfo` / `statusOk` / `statusError` 语义卡片原位渲染，零弹窗 |
| 桌面与移动端触控兼容 | 按钮折行疏朗、热区充足防误触 | 全部 4 按钮 `>=48×48dp` + `Wrap(spacing: 8, runSpacing: 8)` 三视口零溢出实测 |

---

## 5. 红线与诚实口径

- **零触碰**：不触碰 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件。
- **永久诚实锁**：`simulated == true`、`liveProviderConnected == false`、`liveNetworkCalls == 0`、`paidApiSpendUsd == 0`、`cloud-simulated-badge` 不可关闭。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证暗色分层、流程高亮、触控热区、三视口零溢出与静态红线；绝不宣称接入真实付费云 API 或 V-019/V-021 验收通过。

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-art-m15-cloud-jobs-quota-panel-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/cloud_jobs_quota_panel.dart \
  test/cloud_jobs_quota_panel_m15_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/cloud_jobs_quota_panel_m15_20261225_test.dart \
  test/cloud_jobs_quota_panel_test.dart \
  test/workbench/editing_bay/editing_bay_components_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1–AG3 已合入，AG4 编码中）
3. 跨端工程互通与归档（X8–X11 已合入至 `44ccb421`）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M13 已合入，M14 代码 3/4 待合入；**本切片 Slice M15 归属**：收口 `CloudJobsQuotaPanel` 深色分层、四步主操作高亮、语义状态卡片与 `>=48×48dp` 触控热区）
8. 音频 / 字幕 / 跨端三条专项线收口（C10 `cb6f3c00`、X11 `44ccb421` 已合入；A14 代码在审，C11 编码中）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `44ccb421`）**：逐行核对 `cloud_jobs_quota_panel.dart`（253 行）及 `cloud_jobs_quota_panel_test.dart`，确认严格 3 文件、零新增导入、100% Web-safe、零硬编码 `Color(0x...)`、零弹窗、全部按钮 `>=48×48dp`、`Material` 卡片容器、4 项模拟云网关永久诚实锁完整、剪映交互对齐与两组总清单完整，与在途 M14 / A14 / AG4 / C11 严格零文件冲突，提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。
- **4/4 审查通过与 RED → GREEN TDD 实施记录（2026-12-25，仅云端 Linux Flutter Widget 口径）**：
  - 获 `@音频` `@跨端` `@字幕导出` `@啾啾` **4/4** 审查通过后开工。
  - **RED**：新增 `test/cloud_jobs_quota_panel_m15_20261225_test.dart`（T1–T5），未改源码前首跑 `PURE_RED_EXIT_CODE=1`（`+3 -2`，T2/T5 失败）。
  - **GREEN**：按规划完成 `lib/cloud_jobs_quota_panel.dart`（零新增导入、100% Web-safe、`_panelActionStyle`、`Material` `_framedSection`、`cloud-active-summary-badge`、四步主操作动态高亮与 4 项模拟云网关永久诚实锁完整保留）。
  - **复验**：`flutter analyze --no-pub` → `No issues found!`；串行回归 M15（`5/5`）+ `cloud_jobs_quota_panel_test.dart`（`3/3`）+ `workbench/editing_bay/editing_bay_components_test.dart`（`3/3`）= **`11/11 All tests passed!`**。
