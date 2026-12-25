# Slice M12 规划 R1：`locale_accessibility_panel.dart` 语言与无障碍面板深色分层、选中态反馈与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`30f9e7ee`**（已合入 C8 `a88bd7d9`、AG1 `24464f44`、M11 `d707a975`、A11 `30f9e7ee`）
- **独立工作区 / 分支**：`/workspace/studio-art-m12-locale-a11y-panel-20261225` · `art/m12-locale-a11y-panel-dark-touch-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`、`packages/studio_editor_ui/test/locale_accessibility_panel_m12_20261225_test.dart` 及本规划文档（共 **3 文件**），绝不触碰 `packages/studio_document/lib/local_admission.dart`、`professional_nle_adapter.dart`（`@啾啾` AG2）、`apps/studio_demo/`（`@跨端` X9）、`audio_diagnostics_dock.dart`、`professional_workbench_panels.dart`、`workbench_editing_bay_theme.dart`、`studio_editor_ui.dart` 及任何非本文件模块，与全部在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `30f9e7ee`）

核对 `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`（323 行）与既有测试 `locale_accessibility_panel_test.dart`、`ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart` 发现四处影响商业化交互与无障碍体验的真实缺口：
1. **触控热区不足**：面板内 11 个交互按钮（5 个语言 + 1 个 RTL 预览 + 3 个字号档位 + 播放/暂停 + 导出播报）（5 个语言切换 `i055-locale-*`、`i055-rtl-preview`、3 个字号档位 `i055-text-scale-*`、`i055-play-pause`、`i055-export-status`）均直接使用默认 `OutlinedButton`，未显式约束 `EditingBayTokens.minTouch`（`48×48dp`），在桌面与移动端触控实测中按钮高度低于 `48dp`；
2. **缺少明确选中态视觉层次**：当前激活的语言、字号档位、RTL 强制预览开关与播放态按钮在深色工作台下与未选中按钮外观一致，用户无法一眼识别当前所处档位；
3. **窄屏与大字号换行拥挤**：两处 `Wrap` 仅设置了 `spacing: 8`，缺失 `runSpacing` 与水平内边距，在 `390×844` 窄屏或 `1.5x`/`2.0x` 大字号缩放换行时行间紧贴；
4. **状态条与快捷键速查视觉分层偏弱**：`i055-rtl-indicator` 的 `RTL`/`LTR` 仅裸 `Text`，`a11y-live-region` 与 `i055-shortcut-cheatsheet` 缺少统一的 `EditingBayTokens.surfaceRaised` + `hairline` 轻量卡片分层。

**向后兼容与红线前提**：`EditorLocaleA11yController.themeOr(ThemeData fallback)`（L34–46）被既有测试 `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（T3）与 `workbench_editing_bay_theme.dart` 明确依赖为 I-055 高对比度配色契约，因此本切片**原样保留 `themeOr(...)` 不改动**，仅对 `LocaleAccessibilityPanel` 面板内控件样式、选中态与触控热区做商业级收口。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`**（零新增导入，100% Web-safe，完整保留全部既有 `Key`、`Semantics`、`liveRegion`、`Directionality`、`Shortcuts`/`Actions`、`EditingBayHonestyFrame` 及 `EditorLocaleA11yController` 全部公开 API 与 `themeOr(...)`）：
   - 新增私有统一按钮样式构造器 `_panelActionStyle({required bool active})`：
     - 统一约束 `minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`（强制全部 11 个按钮达到 `>=48×48dp`）；
     - 激活态（当前 `controller.locale == locale`、`controller.coordinator.forceRtlPreview`、`controller.textScale == scale`、`controller.coordinator.playing`）：`backgroundColor: Color(EditingBayTokens.accent)`、`foregroundColor: Color(EditingBayTokens.onAccent)`、`side: BorderSide(color: Color(EditingBayTokens.accent))`；
     - 非激活态：`backgroundColor: Color(EditingBayTokens.surfaceRaised)`、`foregroundColor: Color(EditingBayTokens.textPrimary)`、`side: BorderSide(color: Color(EditingBayTokens.hairline))`；
     - 不引入任何新的硬编码 `Color(0x...)`，全部面板新增样式 100% 使用 `Color(EditingBayTokens.*)`。
   - 两处 `Wrap` 统一包裹 `Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6))`，并补齐 `spacing: 8`、`runSpacing: 8`，保证 `390×844` / `844×390` 及 `2.0x` 文本缩放换行疏朗零溢出。
   - `i055-rtl-indicator` 右侧 `RTL`/`LTR` 升级为 `EditingBayTokens` 深色胶囊徽标（RTL 时 `accent`/`onAccent`，LTR 时 `surfaceRaised`/`textSecondary` + `hairline` 描边）；`a11y-live-region` 与 `i055-shortcut-cheatsheet` 采用 `surfaceRaised` + `hairline` 轻量内联容器与 `textPrimary`/`textSecondary` 对比层级。
   - 全程零弹窗（零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`），不改变 `i055Claimed == false` 与 `marketedLanguageQualityClaimed == false` 永久诚实锁。
2. **Create `packages/studio_editor_ui/test/locale_accessibility_panel_m12_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（全部 11 个交互按钮（5 个语言 + 1 个 RTL 预览 + 3 个字号档位 + 播放/暂停 + 导出播报） `>=48×48dp` 触控热区守卫）**：展开 `LocaleAccessibilityPanel`，逐一测量全部 5 个语言按钮、`i055-rtl-preview`、全部 3 个字号档位按钮、`i055-play-pause`、`i055-export-status` 的渲染尺寸，断言全部满足 `width >= 48 && height >= 48`。
   - **T2（剪映式选中态视觉层次与即时切换守卫）**：验证当前语言、字号档位、RTL 预览与播放态按钮以 `EditingBayTokens.accent`/`onAccent` 高亮，非激活态为 `surfaceRaised`/`textPrimary`；切换语言（如 `zh-Hans` / `ar`）、切换字号（`1.5x`）与点击播放/暂停后高亮即时原位转移且零弹窗。
   - **T3（I-055 永久诚实锁与语义/RTL 零回归守卫）**：验证 `i055-honesty-badge` 常驻不可关闭、`i055Claimed == false`、`marketedLanguageQualityClaimed == false`、`themeOr(...)` 原有高对比度契约不变、`a11y-live-region` 与键盘快捷键行为零回归。
   - **T4（三视口 + `2.0x` 大字号响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口（并叠加 `textScale: 1.5` / `2.0`）下展开面板并切换 RTL，断言零 `RenderFlex overflow` 与零异常。
   - **T5（静态 Web-safe 与 UI 红线守卫）**：扫描 `locale_accessibility_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/弹窗/`Timer.`/`DateTime.now`，且 `LocaleAccessibilityPanel` 类体中零硬编码 `Color(0x`（仅 `EditorLocaleA11yController.themeOr` 既有契约保留）。
3. **Update `docs/plans/2026-12-25-slice-m12-locale-a11y-panel-dark-touch.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：原样保留 `EditorLocaleA11yController.themeOr(...)` 既有 I-055 契约，仅在 `LocaleAccessibilityPanel` 内完成 `EditingBayTokens` 选中态高亮、`>=48×48dp` 触控热区、`Wrap` `runSpacing` 与深色分层 | 严格 3 文件、零回归风险（完全兼容 `ui_batch46` T3 与 `workbench_editing_bay_theme.dart`）、100% Web-safe、与全部在途切片零冲突 | `themeOr` 内部既有 6 处 I-055 契约色值保持原样 | **采用** |
| **方案 B**：重写 `themeOr(...)` 为深色高对比度方案 | 可消除文件内全部 `Color(0x...)` 字面量 | 直接破坏既有 `ui_batch46` T3（断言 `hc.colorScheme.primary == Color(0xFF000000)`）及 `workbench_editing_bay_theme.dart` 高对比度识别逻辑 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice M12 规划落点 |
|---|---|---|
| 语言与字号档位切换 | 单击胶囊/分段按钮立即生效，当前激活档位高亮主强调色，无确认弹窗 | 11 个按钮统一 `>=48×48dp`，激活项使用 `EditingBayTokens.accent`/`onAccent`，未激活项 `surfaceRaised`/`textPrimary` + `hairline`，原地即时生效、零弹窗 |
| 开关与状态反馈 | 状态标识清晰轻量，与正文层次分明，移动端与桌面端窄屏均不拥挤 | `RTL`/`LTR` 以深色胶囊徽标显示，`Wrap` 补齐 `runSpacing: 8` 与水平留白，实时播报区与快捷键区统一轻量卡片分层 |
| 能力诚实提示 | 预览/规划态能力明确标识边界，不误导为正式多语验收完成 | 保留 `EditingBayHonestyFrame` + `i055-honesty-badge` 与 `i055Claimed == false` 永久诚实锁 |

---

## 5. 红线与诚实口径

- **零触碰**：`EditorLocaleA11yController.themeOr(...)` 既有契约、`workbench_editing_bay_theme.dart`、`studio_editor_ui.dart`、音频/字幕/跨端/Agent/数据库/schema/冻结测试文件。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证触控热区、深色选中态分层、三视口与大字号零溢出及静态红线守卫，不宣称 I-055 商业多语认证完成或六端真机验证通过（`i055Claimed == false`、`marketedLanguageQualityClaimed == false` 永久锁定）。

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-art-m12-locale-a11y-panel-20261225/packages/studio_editor_ui
flutter analyze --no-pub lib/locale_accessibility_panel.dart test/locale_accessibility_panel_m12_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/locale_accessibility_panel_m12_20261225_test.dart \
  test/locale_accessibility_panel_test.dart \
  test/workbench/ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart
```

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1 已合入 `24464f44`，AG2 规划 R2 在审）
3. 跨端工程互通与归档（X8 已合入 `a0a75513`，X9 代码在审）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M8–M11 已合入至 `d707a975`；**本切片 Slice M12 归属**：完成 `locale_accessibility_panel.dart` 语言与无障碍面板深色分层、选中态反馈与 `>=48×48dp` 触控热区收口）
8. 音频 / 字幕 / 跨端三条专项线收口（C8 已合入 `a88bd7d9`、A11 已合入 `30f9e7ee`，C9 / A12 待起草）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `30f9e7ee`）**：核对 `locale_accessibility_panel.dart`（323 行）、`locale_accessibility_panel_test.dart` 与 `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（T3 依赖 `themeOr` I-055 高对比度契约），明确原样保留 `themeOr(...)` 零回归，仅对 `LocaleAccessibilityPanel` 全部 11 个按钮补齐 `>=48×48dp` 热区、`EditingBayTokens` 选中态高亮、`Wrap` `runSpacing` 与深色分层；严格 3 文件、100% Web-safe、与在途 AG2 / X9 及后续 C9 / A12 零文件冲突，剪映交互对齐与两组总清单完整，提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 审查。

- **R1 4/4 通过与 TDD 编码验收（2026-12-25，基线 `30f9e7ee`）**：获 `@啾啾` `@音频` `@字幕导出` `@跨端` 4/4 全票通过后严格执行 RED→GREEN TDD：先落 `locale_accessibility_panel_m12_20261225_test.dart` 实跑确认纯 RED（`PURE_RED_EXIT_CODE=1`，并核实 `A11yPreferences.textScaleStops` 为 3 档即共 11 个交互按钮）；实施 `_panelActionStyle`、`EditingBayTokens.minTouch`、选中态 `accent`/`onAccent` 高亮、`Wrap` `runSpacing: 8`、`RTL`/`LTR` 胶囊徽标与 `_framedSection` 后，`flutter analyze --no-pub` **`No issues found!`**，串行回归 M12 `5/5` + `locale_accessibility_panel_test.dart` `5/5` + `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart` `4/4` = **`14/14 All tests passed!`**（仅云端 Linux Flutter Widget 口径）。
