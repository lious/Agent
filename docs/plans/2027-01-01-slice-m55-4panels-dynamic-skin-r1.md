# Slice M55 纯规划 R1：4 块工作台核心组件 M47 动态皮肤 81 处静态色清零

- **日期**：2027-01-01（Asia/Shanghai，UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-art-m55-4panels-dynamic-skin-20270101` · `art/m55-4panels-dynamic-skin-20270101` · 基线 `df7c5c6a`（`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不推送、不合入 `main`）
- **状态**：纯规划 R1（零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 独立只读审查通过后再按严格纯 RED → GREEN 流程编码。

---

## 1. 主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，待其余功能与 UI 工作完成后继续）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（本切片零触碰）
2. 美术设计与商业化 UI 工作台（**本切片 M55 主攻**）
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 >=10000 条独立用例，按 2026-12-08 要求暂缓至其余功能与 UI 完成后继续）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）（**本切片 M55 清零 4 块工作台核心组件全部 81 处静态色**）。

---

## 2. 基线审计与剪映交互对齐

已拉取并核对远端 `df7c5c6a` 与 `docs/plans/HANDOFF.md` 分工认领区及 teammates 在途切片（M54 `38e8e709`、A43 `4562076a`、C45 `8b8c7c75`、X44 `c9c26c3e`、A42 `ad6ab48b`、PEC `3087fe58`、组 A #4 `7b9ac58f`），**零文件冲突**：

1. `packages/studio_editor_ui/lib/touch_trim_preview_overlay.dart`：**24 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：触控修剪悬浮 HUD 卡片、入出点时码与提交/取消热区（`>= 48×48dp`）随 `EditingBayPalette.of(context)` 实时切换 4 皮肤与 4 强调色，浅色/高对比浅色下保持清晰轮廓与高对比度。
2. `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`：**22 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：实时预览卡、LUT/通道/状态指示与画框底色随动态皮肤与 4 强调色切换，保留全部确定性预览逻辑与默认 `darkPro` 零回归。
3. `packages/studio_editor_ui/lib/inspector_section_accordion.dart`：**18 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：检视器折叠分组标题栏、展开态强调指示、分割线与状态徽章实时跟随 4 皮肤 × 4 强调色，单点展开/收起内联零弹窗。
4. `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`：**17 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：面板内联编辑会话条（预览/应用/取消/单步撤销状态提示）实时响应 4 皮肤 × 4 强调色，保留 `>= 48×48dp` 触控热区与单步可撤销语义。

---

## 3. 严格 6 文件零冲突边界

1. `packages/studio_editor_ui/lib/touch_trim_preview_overlay.dart`（24 处静态色清零）
2. `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`（22 处静态色清零）
3. `packages/studio_editor_ui/lib/inspector_section_accordion.dart`（18 处静态色清零）
4. `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`（17 处静态色清零）
5. `packages/studio_editor_ui/test/workbench_trim_preview_accordion_session_skin_m55_20270101_test.dart`（新建：T1–T5 严格纯 RED → GREEN）
6. `docs/plans/2027-01-01-slice-m55-4panels-dynamic-skin-r1.md`（本规划文档，编码后补录 R2 实测记录）

**严格不动**：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、schema v9、SQLite WAL/FULL、`LICENSE.core`、`docs/implementation/`、`CaptionStore`、`native/` 及任何已关闭项与队友在途文件。

---

## 4. 纯 RED → GREEN 验收矩阵（T1–T5）与串行回归

- **T1（4 皮肤实时联动）**：验证 4 块组件在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 下真实渲染色值随 `EditingBayPalette.of(context)` 实时切换，`darkPro` 100% 零回归。
- **T2（4 强调色预设联动）**：验证 `iceBlue` / `emerald` / `amber` / `coral` 全部 4 档强调色真实反映到组件高亮与主操作控件。
- **T3（WCAG AA/AAA 实测对比度）**：`lightStudio >= 4.5:1`（AA）、`highContrastLight >= 7.0:1`（AAA）且零 `darkPro` 静态底色残留。
- **T4（三视口零溢出与零弹窗）**：`1280×800`、`390×844`、`844×390` 下 `lightStudio` 零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控热区。
- **T5（静态红线与零静态色守卫）**：4 文件零残留静态 `EditingBayTokens.*` 颜色常量、零 `Color(0x...)`、零 `dart:io`/`dart:ffi`/`showDialog`/`DateTime.now`/`Timer.`/`剪映式`。
- **串行回归（`--concurrency=1`）**：新测试 + `touch_trim_preview_overlay_m27` + `default_workbench_live_preview_m31` + `u2_panel_edit_session_ux` + `u5_panel_session_and_mask_ui` + `strip_editing_bay_tokens_conformance`。
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 文档修改记录

| 日期 | 版本 | 作者 | 变更内容 |
| --- | --- | --- | --- |
| 2027-01-01 | R1 | `@美术设计` | 基于远端 `df7c5c6a` 新建 Slice M55 纯规划 R1：覆盖 `touch_trim_preview_overlay`（24）、`default_workbench_live_preview`（22）、`inspector_section_accordion`（18）、`panel_edit_session_bar`（17）共 81 处静态色 M47 动态皮肤清零，完整保留组 A / 组 B / 2026-12-31 两项商业化总清单与剪映交互对齐 |
| 2027-01-01 | R2 | `@美术设计` | 代码实现与纯 RED → GREEN 实测收口：4 块组件 81/81 静态色清零、`DefaultWorkbenchLivePreview` 滑块显式联动 `palette.accent`、如实披露同步 M27 T5 1 行前 M47 静态字串守卫；6 文件 `flutter analyze --no-pub` 零问题、5 份测试文件串行回归 `24/24 All tests passed!`（并如实记录 `u5` T1–T5 5/5 通过、T6 为未触碰的基线 `professional_workbench_panels.dart` 既有 `Color(0x` 扫描） |

## 6. R2 实测记录（云端 Linux 静态检查与串行 Flutter 测试口径）
- **纯 RED 实测**（仅新增 `test/workbench_trim_preview_accordion_session_skin_m55_20270101_test.dart`，未改 `lib/`）：`M55_PURE_RED_EXIT_CODE=1`，`+1 -4`（T1/T2/T3/T5 均在动态皮肤/强调色/对比度/静态色守卫真失败）。
- **GREEN 实现**：
  1. `lib/touch_trim_preview_overlay.dart`（24 处静态色清零至 `EditingBayPalette.of(context)`）；
  2. `lib/default_workbench_live_preview.dart`（22 处静态色清零 + 滑块 `activeColor: Color(palette.accent)` 显式联动 4 强调色预设）；
  3. `lib/inspector_section_accordion.dart`（18 处静态色清零至 `EditingBayPalette.of(context)`）；
  4. `lib/panel_edit_session_bar.dart`（17 处静态色 + `disabled` 清零，应用按钮前景升级为 `Color(palette.onAccent)` 保浅色/高对比浅色 AA/AAA 对比度且 `darkPro` 零回归）；
  5. `test/touch_trim_preview_overlay_m27_20261225_test.dart`（如实披露：同步 M27 T5 1 行前 M47 静态源码字串守卫为 `EditingBayPalette.of(context)` + `palette.surface`）。
- **GREEN 实测**：
  - `flutter analyze --no-pub`（6 文件）：**`No issues found!`**；
  - `flutter test --no-pub --concurrency=1`（5 份文件：`m55` 5/5 + `m27` 5/5 + `m31` 5/5 + `u2` 6/6 + `strip_editing_bay_tokens_conformance` 3/3）：**`24/24 All tests passed!`**；
  - 另实测 `u5_panel_session_and_mask_ui_20261225_test.dart` T1–T5 全部通过（`5/5`）；其 T6 静态扫描的是本切片未触碰的基线 `lib/professional_workbench_panels.dart`（基线 `df7c5c6a` 原含 17 处 `Color(0x`），如实披露不掩饰。
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
