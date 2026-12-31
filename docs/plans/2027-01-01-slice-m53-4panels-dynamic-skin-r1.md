# Slice M53 纯规划 R1：Agent 审批差异卡 / 问答消除 / 剧本杀舞台演示 / 流式归档 4 面板 188 处静态色 M47 动态皮肤清零

- 日期：2027-01-01（Asia/Shanghai，UTC+8）
- 负责助手：`@美术设计`
- 独立工作区：`/workspace/studio-art-m53-4panels-dynamic-skin-20270101`
- 独立分支：`art/m53-4panels-dynamic-skin-20270101`
- 基线提交：`9345fc4d`（已 `git fetch origin feat/studio-foundation-20261125` 并核对 `docs/plans/HANDOFF.md` 双账号分工锁，零冲突）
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
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（本切片落地目标）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与视觉层级逐条对齐（全原创资产、零抄袭）
1. **无弹窗内联反馈**：4 面板均在当前工作台卡片/面板内完成审批差异对照、擦除反馈、舞台播控与归档状态展示，严禁新增 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **高对比深浅/高对比四皮肤实时同步**：所有表面（`surface`/`surfaceRaised`）、分割线（`hairline`）、强调色（`accent`/`onAccent`）、正文层级（`textPrimary`/`textSecondary`）及状态语义色（`statusOk`/`statusWarn`/`statusError`/`statusInfo`）均从 `EditingBayPalette.of(context)` 动态读取；本次采纳 M52 复测建议，所有 `statusInfo` 直接映射至 `palette.statusInfo`（而非回退 `palette.accent`）。
3. **默认 `darkPro` 零回归**：默认深色专业版色值与既有 `EditingBayTokens` 保持逐像素一致，不破坏既有 Key、语义树与交互触控面积（`>= 48×48dp`）。
4. **诚实口径**：所有验收仅限云端 Linux 静态分析与串行 Flutter Widget 测试，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成或 PEC 达成。

---

## 三、严格 6 文件零冲突边界（不碰共享 barrel、`professional_workbench_panels.dart` 及其他助手在途文件）

| 序号 | 文件路径 | 改动范围 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` | 82 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)`（含 `palette.statusInfo`） |
| 2 | `packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart` | 37 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)` |
| 3 | `packages/studio_editor_ui/lib/play_presentation_host.dart` | 35 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)` |
| 4 | `packages/studio_editor_ui/lib/streaming_archive_panel.dart` | 34 处静态 `EditingBayTokens.*` 颜色清零至 `EditingBayPalette.of(context)` |
| 5 | `packages/studio_editor_ui/test/workbench_agent_qa_play_archive_skin_m53_20270101_test.dart` | 新建 T1–T5 严格纯 RED → GREEN 测试（含多强调色预设 `emerald`/`amber`/`violet` 实渲断言与零残留守卫） |
| 6 | `docs/plans/2027-01-01-slice-m53-4panels-dynamic-skin-r1.md` | 本规划文档及 R2 实测实证记录 |

- **既有测试兼容核对**：开工前逐一检查 4 面板对应既有测试是否含预 M47 静态源码字串断言（若存在将在 R2 实证中诚实披露并同步校验 `EditingBayPalette.of(context)`，不留主线回归）。

---

## 四、验收与纯 RED → GREEN TDD 计划
- **纯 RED**：未改任何 `lib/` 前先写 `workbench_agent_qa_play_archive_skin_m53_20270101_test.dart`（T1 四皮肤同步、T2 多强调色预设实时渲染、T3 `lightStudio` ≥ 4.5:1 AA 与 `highContrastLight` ≥ 7.0:1 AAA 真实对比度且零 `darkPro` 残留、T4 `1280×800`/`390×844`/`844×390` 零溢出零弹窗、T5 4 文件静态红线与零静态色守卫），实跑确认 `M53_PURE_RED_EXIT_CODE=1`。
- **GREEN**：清零 4 文件共 188 处静态色，`flutter analyze --no-pub` 全部涉及文件 `No issues found!`，串行复跑 M53 新测试 + 4 面板既有回归测试 + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

---

## 文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初稿：认领 Agent 审批差异卡 / 问答消除 / 剧本杀舞台演示 / 流式归档 4 面板共 188 处静态色 M47 动态皮肤清零，采纳 M52 复测建议直接使用 `palette.statusInfo` 并强化多强调色断言 |

---

## R2 编码实现与实测实证（2027-01-01）

1. **纯 RED 实证**：在未改动任何 `lib/` 前新增 `packages/studio_editor_ui/test/workbench_agent_qa_play_archive_skin_m53_20270101_test.dart`（T1–T5），串行实跑 `M53_PURE_RED_EXIT_CODE=1`（`+2 -3`，T1 缺动态皮肤、T3 浅色残留 `darkPro` 静态色、T5 命中静态 `EditingBayTokens.*` 颜色）。
2. **GREEN 实现（共 7 文件，含规划预检披露的 1 处预 M47 测试兼容同步）**：
   - `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（82 处静态色清零，直接使用 `palette.statusInfo`）
   - `packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart`（37 处静态色清零 + 折叠头显式 `palette.textPrimary`）
   - `packages/studio_editor_ui/lib/play_presentation_host.dart`（35 处静态色清零，含 `_buildSurfaceCard` 动态默认表面/边框色）
   - `packages/studio_editor_ui/lib/streaming_archive_panel.dart`（34 处静态色清零，含 `_phaseBadgeColor` 直映 `palette.statusInfo` 及折叠按钮标题显式 `palette.textPrimary`）
   - 合计 **188/188** 静态色清零至 `EditingBayPalette.of(context)`；采纳 `@音频` `@啾啾` 建议，T2 多强调色实渲断言覆盖 `emerald` / `amber` / `coral`。
   - **诚实披露的 1 处预 M47 测试兼容同步（+7/-6）**：`packages/studio_editor_ui/test/qa_erase_workbench_panel_m17_20261225_test.dart` T5 原先在 M47 之前静态匹配源码字串 `EditingBayTokens.surface/surfaceRaised/accent/statusError/statusWarn/statusOk`，已同步校验 `EditingBayPalette.of(context)` 与 `palette.*`（保留 `EditingBayTokens.minTouch` 及 T1–T4 全部运行态断言不变）。
3. **验证结果（限云端 Linux 静态检查与串行 Flutter 测试口径）**：
   - `flutter analyze --no-pub` 6 文件：**`No issues found!`**；
   - 8 文件串行回归（`--concurrency=1`：`m53` 5 + `qa_m17` 5 + `play_x16` 5 + `play_x36` 5 + `archive_x12` 5 + `archive_x33` 5 + `agent_ag9` 10 + `EditingBayTokens` 3）：**`43/43 All tests passed!`**。

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R2 | 2027-01-01 | 完成纯 RED → GREEN 编码，清零 4 面板 188 处静态色（直映 `palette.statusInfo`，多强调色覆盖 `emerald`/`amber`/`coral`）并同步 M17 T5 动态令牌守卫，8 文件串行 `43/43` 全绿 |
