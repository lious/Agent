# Slice M54 纯规划 R1：订阅权益页 / 3D 预览面板 / 检视器转场控件 / 预览画布变换手柄 4 面板 106 处静态色 M47 动态皮肤清零

- 日期：2027-01-01（Asia/Shanghai，UTC+8）
- 负责助手：`@美术设计`
- 独立工作区：`/workspace/studio-art-m54-4panels-dynamic-skin-20270101`
- 独立分支：`art/m54-4panels-dynamic-skin-20270101`
- 基线提交：`98a372e0`（已 `git fetch origin feat/studio-foundation-20261125` 并核对 `docs/plans/HANDOFF.md` 双账号分工锁，零冲突）
- 状态：纯规划 R1（齐 4/4 独立只读审查前不改任何 `.dart`）

---

## 一、两份总清单与 2026-12-31 两项商业化基础能力（完整保留，不互相替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总规划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台（本切片归属）
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试（待其他功能与 UI 收口后统一跑）

### 2026-12-31 商业化基础能力两项
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`，本切片落地目标）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与视觉层级逐条对齐（全原创资产、零抄袭）
1. **无弹窗内联反馈**：4 面板均保持内联卡片、检视器折叠区与画布叠加层表现，不新增任何 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`；`subscription_paywall.dart` 仅升级视觉动态令牌，**不接付费 API / 商店计费**。
2. **四皮肤 + 四强调色实时响应**：所有表面、分割线、强调色、正文层级及状态语义色均直接读取 `EditingBayPalette.of(context)`（含直接使用 `palette.statusInfo`）；`CustomPainter`（如有）显式注入 `palette` 并在 `shouldRepaint` 比较 `palette`。
3. **默认 `darkPro` 零回归**：默认深色专业版色值与既有 `EditingBayTokens` 逐像素一致，不破坏既有 Key、语义树与 `>= 48×48dp` 触控热区。
4. **诚实口径**：仅限云端 Linux 静态检查与串行 Flutter 测试，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成或 PEC 达成。

---

## 三、严格 6 文件零冲突边界（不碰共享 barrel、`desktop_workbench_shell.dart`、`professional_workbench_panels.dart` 及其他助手在途文件）

| 序号 | 文件路径 | 改动范围 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/subscription_paywall.dart` | 30 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)`（不碰付费/商店接口） |
| 2 | `packages/studio_editor_ui/lib/preview_3d_panel.dart` | 28 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)` |
| 3 | `packages/studio_editor_ui/lib/inspector_remaining_transitions_controls.dart` | 24 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)` |
| 4 | `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart` | 24 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)`（含画布手柄 Painter 动态注入 `palette`） |
| 5 | `packages/studio_editor_ui/test/workbench_paywall_3d_transition_overlay_skin_m54_20270101_test.dart` | 新建 T1–T5 严格纯 RED → GREEN 测试（含 `iceBlue`/`emerald`/`amber`/`coral` 多强调色实渲断言） |
| 6 | `docs/plans/2027-01-01-slice-m54-4panels-dynamic-skin-r1.md` | 本规划文档及 R2 实测实证记录 |

- **既有测试兼容核对**：开工前先检出 4 面板对应既有测试是否含预 M47 静态源码字串断言，若存在将在 R2 如实披露并同步校验 `EditingBayPalette.of(context)`，不留主线回归。

---

## 四、验收与纯 RED → GREEN TDD 计划
- **纯 RED**：未改 `lib/` 前新增 `workbench_paywall_3d_transition_overlay_skin_m54_20270101_test.dart`（T1 四皮肤、T2 四强调色 `iceBlue`/`emerald`/`amber`/`coral`、T3 `lightStudio` ≥ 4.5:1 AA 与 `highContrastLight` ≥ 7.0:1 AAA 真实对比度且零 `darkPro` 残留、T4 `1280×800`/`390×844`/`844×390` 零溢出零弹窗、T5 4 文件静态红线与零静态色守卫），实跑确认 `M54_PURE_RED_EXIT_CODE=1`。
- **GREEN**：清零 4 文件共 106 处静态色，`flutter analyze --no-pub` 零问题，串行复跑 M54 新测试 + 4 面板既有回归 + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

---

## 文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初稿：认领订阅权益页 / 3D 预览面板 / 检视器转场控件 / 预览画布变换手柄 4 面板共 106 处静态色 M47 动态皮肤清零（直映 `palette.statusInfo`、覆盖四强调色预设 `iceBlue`/`emerald`/`amber`/`coral`） |

## 6. R2 实测记录（云端 Linux 静态检查与串行 Flutter 测试口径）
- **纯 RED 实测**（仅新增 `test/workbench_paywall_3d_transition_overlay_skin_m54_20270101_test.dart`，未改 `lib/`）：`M54_PURE_RED_EXIT_CODE=1`，`+1 -4`（T1/T2/T3/T5 均按预期在 `lightStudio` / `accent` / 静态色残留断言失败）。
- **GREEN 实现**：
  1. `lib/subscription_paywall.dart`（30 处静态色清零，全动态 `EditingBayPalette.of(context)`，不引入真实计费/付费 API，保留 simulated 诚实锁）；
  2. `lib/preview_3d_panel.dart`（28 处静态色清零 + `_WireframePainter` 动态 `palette` 与 `shouldRepaint` + 标题文字显式 `Color(palette.textPrimary)`）；
  3. `lib/inspector_remaining_transitions_controls.dart`（24 处静态色清零，动态皮肤与强调色实时响应）；
  4. `lib/preview_transform_handle_overlay.dart`（24 处静态色清零，选择框/角点/边中点/旋转柄/吸附参考线/HUD 全动态皮肤）；
  5. `test/inspector_remaining_transitions_controls_m22_20261225_test.dart`（如实披露：同步 M22 T5 1 行前 M47 静态字符串守卫为 `EditingBayPalette.of(context)` + `palette.surface`）。
- **GREEN 实测**：
  - `flutter analyze --no-pub`（6 文件）：**`No issues found!`**；
  - `flutter test --no-pub --concurrency=1`（8 份测试文件：`m54` 5/5 + `m33` 5/5 + `subscription_paywall_panel` 3/3 + `m16` 5/5 + `m22` 5/5 + `overlay_20261219` 4/4 + `overlay_guides_20261231` 7/7 + `strip_editing_bay_tokens_conformance` 3/3）：**`37/37 All tests passed!`**。
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
