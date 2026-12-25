# Slice M14 规划 R1：`ReleaseCompliancePanel` 深色分层、合规区域选中态高亮、语义状态卡片与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`dec0a528`**（已合入 X10 `a9b5a3ff`、A13 `751b2748`、M13 `f47d74f1`、AG3 `dec0a528`）
- **独立工作区 / 分支**：`/workspace/studio-art-m14-release-compliance-panel-20261225` · `art/m14-release-compliance-panel-dark-touch-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/release_compliance_panel.dart`、`packages/studio_editor_ui/test/release_compliance_panel_m14_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件），与在途 **C10** / **A14** / **X11** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `dec0a528`）

核对 `packages/studio_editor_ui/lib/release_compliance_panel.dart`（230 行，0 `EditingBayTokens` 引用，0 `minTouch` 引用）发现 4 个视觉与交互缺口：
1. **触控热区不足与窄屏拥挤**：全部 `ComplianceRegion.values` 区域切换按钮（`compliance-region-*`）与 5 个操作按钮（`compliance-run-preflight`、`compliance-mark-store-pass`、`compliance-preview-redaction`、`compliance-request-export`、`compliance-request-deletion`）均为裸 `OutlinedButton`，未约束 `EditingBayTokens.minTouch`（`48×48dp`），两处 `Wrap` 缺 `runSpacing: 8` 与水平留白。
2. **零选中态高亮**：切换合规区域（`ComplianceRegion`）后，当前选中的区域按钮与未选中按钮外观无差异，无法一眼识别激活区域。
3. **缺少深色分层与语义反馈卡片**：
   - `compliance-region-policy`、`compliance-crash-opt-in`、`compliance-redaction-preview`、`compliance-preflight-result`、`compliance-last-error` 均为扁平裸 `ListTile`/`SwitchListTile`，缺少基于 `Material` + `EditingBayTokens.surfaceRaised` 的暗色卡片分组与语义色边框（`statusOk` / `statusWarn` / `statusError` / `statusInfo`）；
   - 缺少一眼可见的当前区域与预检态摘要徽章（`compliance-active-summary-badge`）。
4. **必须原样保留的既有契约与永久诚实锁**：
   - 完整保留 `EditingBayTheme.wrap(panel: EditingBayPanelId.compliancePreflight, ...)`、`EditingBayHonestyFrame`、非可关闭 `compliance-preflight-badge` 及全部既有静态 `Key`；
   - 全部 4 项合规永久诚实锁（`v022Claimed == false`、`storeReviewPassed == false`、`liveVendorConnected == false`、`networkRequestCount == 0`）绝不改动。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，零新增导入）

1. **Modify `packages/studio_editor_ui/lib/release_compliance_panel.dart`**（零新增导入）：
   - 新增私有 `_panelActionStyle({required bool active})`：统一 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 与 `MaterialTapTargetSize.padded`，激活态用 `EditingBayTokens.accent`/`onAccent`，未激活态用 `surfaceRaised`/`textPrimary` + `hairline`，零硬编码 `Color(0x...)`。
   - 新增私有 `_framedSection({required Widget child, int borderToken = EditingBayTokens.hairline})`：使用 `Material(color: Color(EditingBayTokens.surfaceRaised), shape: RoundedRectangleBorder(side: BorderSide(color: Color(borderToken)), borderRadius: BorderRadius.circular(10)), clipBehavior: Clip.antiAlias, child: child)`（确保 `SwitchListTile`/`ListTile` 水波纹绘制无框架断言）。
   - 新增轻量状态摘要徽章 `Key('compliance-active-summary-badge')`：展示当前区域名称与预检状态（未运行用 `statusWarn`、一致用 `statusOk`、不一致用 `statusError`）。
   - 两处 `Wrap` 统一 `Padding(horizontal: 12, vertical: 6)` + `Wrap(spacing: 8, runSpacing: 8)`：
     - `ComplianceRegion.values` 按钮按 `controller.region == region` 驱动激活态高亮；
     - `compliance-run-preflight` 采用主操作高亮，其余 4 个操作按钮采用次操作态并全部满足 `>=48×48dp`；
     - `compliance-redaction-preview` 使用 `statusInfo` 边框，`compliance-preflight-result` 按 `report.consistent` 使用 `statusOk`/`statusError` 边框，`compliance-last-error` 使用 `statusError` 边框，全程零弹窗。
2. **Create `packages/studio_editor_ui/test/release_compliance_panel_m14_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（全部交互按钮 `>=48×48dp` 触控热区守卫）**：展开 `ReleaseCompliancePanel`，测量全部 `compliance-region-*` 及 5 个操作按钮均满足 `width >= 48 && height >= 48`。
   - **T2（区域切换激活态高亮 + `compliance-active-summary-badge` 实时同步）**：验证当前激活区域按钮具备 `EditingBayTokens.accent` 背景，切换区域与运行预检后按钮高亮与摘要徽章同步更新。
   - **T3（语义状态卡片 + 4 项永久合规诚实锁守卫）**：触发 `Run preflight`、`Preview redaction`、`Mark store review passed`（拦截错误）后，断言 `compliance-preflight-result`、`compliance-redaction-preview`、`compliance-last-error` 原位渲染，且 `v022Claimed`/`storeReviewPassed`/`liveVendorConnected` 恒 `false`、`networkRequestCount == 0`，零弹窗。
   - **T4（三视口零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开面板并触发预检、脱敏预览与错误提示，断言零 `RenderFlex overflow` 且零弹窗。
   - **T5（静态 Web-safe 与红线守卫）**：过滤注释行后扫描 `release_compliance_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`。
3. **Update `docs/plans/2026-12-25-slice-m14-release-compliance-panel-dark-touch.md`**：编码完成后在 §8 补记 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `release_compliance_panel.dart` 内联升级 `EditingBayTokens` 暗色分层、区域选中态高亮、语义状态卡片与 `>=48×48dp` 热区 | 严格 3 文件、零新增导入、100% 兼容既有测试与 `Key`、零弹窗、零文件冲突 | 仅升级 UI 视觉与触控体验，不改动底层合规协调逻辑 | **采用** |
| **方案 B**：新开合规报告弹窗 | — | 违反「能在当前页面完成就不新开弹窗」原则，且影响桌面/移动端快捷排查 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice M14 规划落点 |
|---|---|---|
| 区域/档位切换 | 深色剪辑台高对比高亮当前选中项，一眼识别激活态 | `EditingBayTokens.accent`/`onAccent` 激活区域按钮 + `compliance-active-summary-badge` 状态胶囊 |
| 校验与拦截反馈 | 成功/告警/错误直接在当前面板原位呈现，不弹模态框打断 | `statusOk` / `statusInfo` / `statusError` 语义卡片原位渲染，零弹窗 |
| 桌面与移动端触控兼容 | 按钮折行疏朗、热区充足防误触 | 全部按钮 `>=48×48dp` + `Wrap(spacing: 8, runSpacing: 8)` 三视口零溢出实测 |

---

## 5. 红线与诚实口径

- **零触碰**：不触碰 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件。
- **永久诚实锁**：`v022Claimed == false`、`storeReviewPassed == false`、`liveVendorConnected == false`、`networkRequestCount == 0`、`compliance-preflight-badge` 不可关闭。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证暗色分层、选中态高亮、触控热区、三视口零溢出与静态红线；绝不宣称 V-022 验收或真实应用商店提审通过。

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-art-m14-release-compliance-panel-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/release_compliance_panel.dart \
  test/release_compliance_panel_m14_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/release_compliance_panel_m14_20261225_test.dart \
  test/release_compliance_panel_test.dart \
  test/workbench/editing_bay/editing_bay_components_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1–AG3 已合入至 `dec0a528`）
3. 跨端工程互通与归档（X8–X10 已合入至 `a9b5a3ff`，X11 规划在审）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M13 已合入至 `f47d74f1`；**本切片 Slice M14 归属**：收口 `ReleaseCompliancePanel` 深色分层、区域选中态高亮、语义状态卡片与 `>=48×48dp` 触控热区）
8. 音频 / 字幕 / 跨端三条专项线收口（A13 `751b2748`、X10 `a9b5a3ff` 已合入；C10 代码在审，A14 待 R2）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `dec0a528`）**：逐行核对 `release_compliance_panel.dart`（230 行）及 `release_compliance_panel_test.dart`，确认严格 3 文件、零新增导入、100% Web-safe、零硬编码 `Color(0x...)`、零弹窗、全部按钮 `>=48×48dp`、`Material` 卡片容器兼容 `SwitchListTile`/`ListTile`、4 项合规永久诚实锁完整、剪映高对比交互对齐与两组总清单完整，与在途 C10 / A14 / X11 严格零文件冲突，提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。
- **4/4 审查通过与 RED → GREEN TDD 实施记录（2026-12-25，仅云端 Linux Flutter Widget 口径）**：
  - 获 `@音频` `@字幕导出` `@跨端` `@啾啾` **4/4** 审查通过后开工。
  - **RED**：新增 `test/release_compliance_panel_m14_20261225_test.dart`（T1–T5），未改源码前首跑 `PURE_RED_EXIT_CODE=1`（`+3 -2`，T2/T5 失败）。
  - **GREEN**：按规划完成 `lib/release_compliance_panel.dart`（零新增导入、100% Web-safe、`_panelActionStyle`、`Material` `_framedSection`、`compliance-active-summary-badge`、语义边框与 4 项永久诚实锁完整保留）。
  - **复验**：`flutter analyze --no-pub` → `No issues found!`；串行回归 M14（`5/5`）+ `release_compliance_panel_test.dart`（`3/3`）+ `workbench/editing_bay/editing_bay_components_test.dart`（`3/3`）= **`11/11 All tests passed!`**。
