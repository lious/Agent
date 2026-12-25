# Slice M13 规划 R1：`HdrColorCapabilityPanel` 深色分层、算子/目标亮度选中态高亮、状态反馈卡片与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`8de911ef`**（已合入 C9 `70e1998a`、A12 `45f9782a`、AG2 `c70da757`、M12 `8de911ef`）
- **独立工作区 / 分支**：`/workspace/studio-art-m13-hdr-color-panel-20261225` · `art/m13-hdr-color-panel-dark-touch-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/hdr_color_capability_panel.dart`、`packages/studio_editor_ui/test/hdr_color_capability_panel_m13_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件），与在途 **AG3** / **X10** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `8de911ef`）

核对 `packages/studio_editor_ui/lib/hdr_color_capability_panel.dart`（201 行，0 `EditingBayTokens` 引用，0 `minTouch` 引用）发现 4 个可感知的视觉与交互缺口：
1. **触控热区不足**：7 个交互按钮（3 个 Tone-Map 算子 `hdr-operator-reinhard` / `hdr-operator-hable` / `hdr-operator-bt2390Eetf` + 2 个目标峰值 `hdr-target-100` / `hdr-target-203` + 2 个操作 `hdr-preview-sdr` / `hdr-export-sdr`）均为默认 `OutlinedButton`，未强制 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`，且两处 `Wrap` 均缺 `runSpacing: 8` 与内边距，窄屏下折行贴边。
2. **零选中态高亮**：用户点击切换 Tone-Map 算子或目标峰值（100 / 203 nits）后，按钮外观完全无选中态反馈，无法一眼识别当前激活的算子与目标亮度。
3. **缺少深色分层与状态摘要**：
   - `hdr-source-label` 与 `hdr-host-capability` 为扁平裸 `ListTile`，未用 `EditingBayTokens.surfaceRaised` + `hairline` 卡片分组；
   - `hdr-tonemap-error`（未确认拦截错误）与 `hdr-eetf-readout`（数值 EETF 曲线回执）均为裸 `ListTile`，缺少 `EditingBayTokens.statusError` / `EditingBayTokens.statusOk` 语义高亮边框，错误与成功反馈辨识度弱；
   - 缺少一眼可见的当前参数与确认态摘要徽章（`hdr-active-summary-badge`）。
4. **必须保留的既有契约与诚实锁**：
   - `EditingBayTheme.wrap(panel: EditingBayPanelId.hdrColor, ...)`、`EditingBayHonestyFrame`、非可关闭 `i059-honesty-badge` 及全部既有静态 `Key`（`hdr-color-capability-panel` / `i059-honesty-badge` / `hdr-source-label` / `hdr-host-capability` / `hdr-operator-*` / `hdr-target-100` / `hdr-target-203` / `hdr-tonemap-confirm` / `hdr-preview-sdr` / `hdr-export-sdr` / `hdr-tonemap-error` / `hdr-eetf-readout`）100% 原样保留；
   - 全部 4 项 HDR 永久诚实锁（`i059Claimed == false`、`v006Claimed == false`、`appearanceQualified == false`、`hdrDisplayVerifiedOnHost == false`）绝不改动。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，零新增导入）

1. **Modify `packages/studio_editor_ui/lib/hdr_color_capability_panel.dart`**（零新增导入，仅用已导入的 `material_ui.dart` 与 `workbench_editing_bay_theme.dart`）：
   - 新增私有样式辅助 `_panelActionStyle({required bool active})`：
     - 统一 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 与 `tapTargetSize: MaterialTapTargetSize.padded`；
     - 选中态：`backgroundColor = Color(EditingBayTokens.accent)`、`foregroundColor = Color(EditingBayTokens.onAccent)`、`side = BorderSide(color: Color(EditingBayTokens.accent))`；
     - 未选中态：`backgroundColor = Color(EditingBayTokens.surfaceRaised)`、`foregroundColor = Color(EditingBayTokens.textPrimary)`、`side = BorderSide(color: Color(EditingBayTokens.hairline))`。
   - 新增私有分层容器辅助 `_framedSection({required Widget child, int borderToken = EditingBayTokens.hairline})`：统一 `Padding(horizontal: 12, vertical: 4)` + `DecoratedBox(color: Color(EditingBayTokens.surfaceRaised), border: Color(borderToken), borderRadius: 10)`。
   - 新增当前参数与确认态轻量摘要徽章 `Key('hdr-active-summary-badge')`：展示当前算子名称、目标峰值 nits 及确认态（已确认使用 `EditingBayTokens.statusOk` 边框，未确认使用 `EditingBayTokens.statusWarn` 边框）。
   - 为 `hdr-source-label`、`hdr-host-capability`、`hdr-tonemap-confirm` 套用 `_framedSection`；为 `hdr-tonemap-error` 套用 `borderToken: EditingBayTokens.statusError` 高对比错误框；为 `hdr-eetf-readout` 套用 `borderToken: EditingBayTokens.statusOk` 数值回执框。
   - 两处 `Wrap` 统一 `Padding(horizontal: 12, vertical: 6)` + `Wrap(spacing: 8, runSpacing: 8)`：
     - 3 个算子按钮按 `controller.operator == operator` 驱动 `active` 高亮；
     - 2 个目标峰值按钮按 `(controller.targetSdrPeakNits - 100).abs() < 0.5` / `(controller.targetSdrPeakNits - 203).abs() < 0.5` 驱动 `active` 高亮；
     - 「Preview tone-map to SDR」与「Export tone-map to SDR」在 `controller.confirmed == true` 时分别显示主/次可用态并全部保持 `>=48×48dp`（仍为原位操作，零弹窗）。
2. **Create `packages/studio_editor_ui/test/hdr_color_capability_panel_m13_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（`>=48×48dp` 触控热区守卫）**：展开 `HdrColorCapabilityPanel`，验证全部 7 个交互按钮（3 算子 + 2 目标峰值 + 2 预览/导出）均满足 `width >= 48 && height >= 48`。
   - **T2（算子与目标峰值选中态高亮 + `hdr-active-summary-badge` 联动）**：验证默认 `bt2390Eetf` + `100 nits` 按钮具备 `EditingBayTokens.accent` 背景高亮，切换至 `reinhard` + `203 nits` 后选中态与摘要徽章实时同步切换，且确认开关更新确认态摘要。
   - **T3（错误框与成功回执框语义高亮 + 4 项永久诚实锁不变）**：未确认点预览断言 `hdr-tonemap-error` 展示错误码且 `i059Claimed`/`v006Claimed`/`appearanceQualified`/`hdrDisplayVerifiedOnHost` 全部为 `false`；确认后点预览断言 `hdr-eetf-readout` 展示数值曲线且诚实锁不变。
   - **T4（三视口零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开面板、触发错误态与 EETF 回执态，断言零 `RenderFlex overflow` 且零弹窗。
   - **T5（静态 Web-safe 与美术红线守卫）**：扫描 `hdr_color_capability_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`。
3. **Update `docs/plans/2026-12-25-slice-m13-hdr-color-panel-dark-touch.md`**：编码完成后在 §8 补记 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `hdr_color_capability_panel.dart` 内联升级深色分层、`EditingBayTokens` 选中态高亮、错误/回执语义框与 `>=48×48dp` 热区 | 严格 3 文件、零新增导入、100% 兼容既有测试与 `Key`、零弹窗、零文件冲突 | 仅优化本面板视觉与触控层次，不改动色彩管线算法 | **采用** |
| **方案 B**：新开独立色彩设置弹窗并替换 `OutlinedButton` 为自定义新组件 | 视觉自由度高 | 违反「能在当前页面完成就不新开弹窗」原则，且可能破坏既有 `hdr_color_capability_panel_test.dart` / `editing_bay_components_test.dart` | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice M13 规划落点 |
|---|---|---|
| 参数档位切换（算子 / 目标亮度） | 深色背景高对比高亮当前选中档位，一眼识别激活态 | `EditingBayTokens.accent`/`onAccent` 选中态 vs `surfaceRaised`/`hairline` 未选中态 + `hdr-active-summary-badge` 摘要 |
| 原位操作与即时状态反馈 | 校验失败或数值预览直接在面板原位展示，不弹阻塞模态框 | `statusError` 错误框与 `statusOk` 数值 EETF 回执框原位渲染，零弹窗 |
| 桌面与移动端触控兼容 | 窄屏折行自然、手指易点中无误触 | 全部 7 个按钮统一 `>=48×48dp`，`Wrap(spacing: 8, runSpacing: 8)` 三视口零溢出实测 |

---

## 5. 红线与诚实口径

- **零触碰**：不触碰 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/字幕/跨端/Agent 文件，不引入任何未授权素材或字体。
- **永久诚实锁**：`i059Claimed == false`、`v006Claimed == false`、`appearanceQualified == false`、`hdrDisplayVerifiedOnHost == false` 全部保持不可关闭、不可覆盖。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证视觉 token 分层、选中态高亮、触控热区、三视口零溢出与静态红线；绝不宣称 I-059 / V-006 色彩外观认证或六端真机色彩校准通过。

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-art-m13-hdr-color-panel-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/hdr_color_capability_panel.dart \
  test/hdr_color_capability_panel_m13_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/hdr_color_capability_panel_m13_20261225_test.dart \
  test/hdr_color_capability_panel_test.dart \
  test/workbench/editing_bay/editing_bay_components_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1 `24464f44`、AG2 `c70da757` 已合入；AG3 规划 R1 在审）
3. 跨端工程互通与归档（X8 `a0a75513`、X9 `6fc7b8c4` 已合入；X10 规划 4/4 通过）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M12 已合入至 `8de911ef`；**本切片 Slice M13 归属**：收口 `HdrColorCapabilityPanel` 深色分层、算子/目标峰值选中态高亮、错误/回执语义框与 `>=48×48dp` 触控热区）
8. 音频 / 字幕 / 跨端三条专项线收口（C9 `70e1998a`、A12 `45f9782a` 已合入）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `8de911ef`）**：逐行核对 `hdr_color_capability_panel.dart`（201 行）及 `hdr_color_capability_panel_test.dart`，确认严格 3 文件、零新增导入、100% Web-safe、零硬编码 `Color(0x...)`、零弹窗、全部 7 个按钮 `>=48×48dp`、4 项 HDR 永久诚实锁完整、剪映高对比交互对齐与两组总清单完整，与在途 AG3 / X10 严格零文件冲突，提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。
- **编码与实跑验证（2026-12-25，4/4 审查通过后严格 RED→GREEN TDD）**：
  - 4/4 同伴审查通过：`@啾啾`、`@音频`、`@字幕导出`、`@跨端`。
  - 纯 RED：`flutter test --no-pub --concurrency=1 test/hdr_color_capability_panel_m13_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（缺少 `hdr-active-summary-badge` 等新契约）。
  - GREEN 实现：`hdr_color_capability_panel.dart` 新增 `_panelActionStyle`（全部 7 个按钮 `>=48×48dp` + `accent`/`onAccent` 激活高亮）、`_framedSection`（`Material` + `surfaceRaised` + 语义边框，兼容 `SwitchListTile`/`ListTile` 水波纹绘制）、`hdr-active-summary-badge` 及 `statusError`/`statusOk` 语义卡片；零新增导入、零硬编码 `Color(0x...)`、零弹窗、4 项 HDR 永久诚实锁与全部既有 `Key` 完整保留。
  - 云端 Linux 实跑复验（仅云端 Linux Flutter Widget 口径）：`flutter analyze --no-pub` **`No issues found!`**；串行回归 M13（`5/5`）+ `hdr_color_capability_panel_test.dart`（`4/4`）+ `editing_bay_components_test.dart`（`3/3`）= **`12/12 All tests passed!`**。
