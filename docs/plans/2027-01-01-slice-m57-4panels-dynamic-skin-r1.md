# Slice M57 纯规划 R1：专业工作台 / 算力调度 / AI 动作 / 工作台状态 4 块核心面板 130 处静态色 M47 动态皮肤清零

- **负责人**：`@美术设计`
- **工作区 / 分支 / 基线**：`/workspace/studio-art-m57-4panels-dynamic-skin-20270101` · `art/m57-4panels-dynamic-skin-20270101` · 基线 `f2199311`
- **状态**：**纯规划 R1（零 `.dart` 改动）**，齐 4/4 独立只读审查前不编码，之后严格按纯 RED → GREEN TDD 执行。
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径；**不宣称**物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；**不合入 `main`**。

---

## 一、完整保留全部总清单（严禁丢项）

### 组 A（2026-12-18 定下的五项）
1. **Undo/Redo**（面板会话撤销/重做、历史面板多步跳转、快捷键局部路由与语义化历史标签）
2. **Agent 时间线路由**（时间线能力接入、审批 Diff 卡、标记编辑与安全执行）
3. **跨端工程互通与归档**（流式归档、仅打包时间线在用素材、离线素材递归重连与宿主接线）
4. **后台任务中心**（多效果依赖级联失效、本地 AI 后台任务持久化与顶栏进度徽章）
5. **全量测试**（所有功能与 UI 收口后启动）

### 组 B（其余剩余规划四项）
1. **时间线预览与导出一致（PEC）**
2. **美术设计与商业化 UI 工作台**（本切片 M57 推进 4 块高频工作台核心面板动态皮肤清零）
3. **音频 / 字幕 / 跨端三条专项线收口**
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各端 `>= 10000` 条互不相同真实交互用例，待全部功能收口后执行）

### 2026-12-31 两项商业化基础清单
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，将 `EditingBayPalette.of(context)` 接入全部工作台与面板，支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 4 皮肤 × `iceBlue` / `emerald` / `amber` / `coral` 4 品牌强调色动态联动，满足 WCAG AA / AAA 无障碍对比度合规。

---

## 二、剪映（Jianying / CapCut）视觉与交互逻辑对齐（原创视觉与干净许可）

1. **工具栏与专业面板高对比层级**：参考剪映顶部工具栏、效果/转场/画中画卡片与状态条的主次分层，所有底色、分隔线、选中态与语义徽章改由 `EditingBayPalette.of(context)` 驱动，浅色与高对比度下保持清晰焦点层级且默认 `darkPro` 零回归。
2. **页内直达与非阻塞反馈**：算力调度状态、AI 动作触发与工作台状态切换全部保持页内更新，不新增任何模态弹窗（`showDialog`/`AlertDialog`/`showModalBottomSheet`），所有触控热区保持 `>= 48×48dp`（`EditingBayTokens.minTouch`）。
3. **诚实边界与文案规范**：保留所有本地仿真/无付费 API/无直连 RTC 诚实提示，用户可见文案严禁出现「`剪映式`」或内部术语。

---

## 三、严格 6 文件零冲突范围（130 处静态色清零）

已核对 `origin/feat/studio-foundation-20261125` 与在途切片（`M56`、`X45`/`X46`、`A44`、`C46`、`PEC ②-a`/`③-a`），本切片零冲突、不碰共享 barrel（`studio_editor_ui.dart`），4 份目标源码均零「`剪映式`」残留，且既有测试均无前 M47 静态源码字串颜色守卫（均为运行时默认 `darkPro` 色值校验，零回归）：

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（**53 处**静态 `EditingBayTokens.*` 颜色迁至 `EditingBayPalette.of(context)`；仅迁 UI 壳色，保留素材/预设色卡演示色值与原有布局常量 `cardRadius`/`minTouch`）
2. `packages/studio_editor_ui/lib/compute_schedule_status_card.dart`（**39 处**静态色迁至 `EditingBayPalette.of(context)`，含 `statusInfo` 直映 `palette.statusInfo`）
3. `packages/studio_editor_ui/lib/ai_workbench_actions.dart`（**23 处**静态色迁至 `EditingBayPalette.of(context)`，不引入付费 API 或权重下载）
4. `packages/studio_editor_ui/lib/workbench_state_view.dart`（**15 处**静态色迁至 `EditingBayPalette.of(context)`）
5. `packages/studio_editor_ui/test/workbench_pro_compute_ai_state_skin_m57_20270101_test.dart`（新增 T1–T5：T1 四皮肤联动、T2 四强调色 `iceBlue`/`emerald`/`amber`/`coral` 实渲、T3 `lightStudio` AA ≥ 4.5:1 与 `highContrastLight` AAA ≥ 7.0:1 真实对比度且零 `darkPro` 残留、T4 三视口 `1280×800`/`390×844`/`844×390` 零溢出零弹窗、T5 4 文件零静态 `EditingBayTokens` 颜色残留与 Web-safe 红线守卫）
6. `docs/plans/2027-01-01-slice-m57-4panels-dynamic-skin-r1.md`（本规划文档，GREEN 完成后补录 R2 实测实证）

---

## 四、TDD 与验证命令计划（严格串行）

1. **纯 RED**：先提交测试文件并实跑 `workbench_pro_compute_ai_state_skin_m57_20270101_test.dart`，记录 `M57_PURE_RED_EXIT_CODE=1`。
2. **GREEN 静态检查**：`flutter analyze --no-pub` 覆盖全部 5 份代码/测试文件 → `No issues found!`。
3. **GREEN 串行回归**：`flutter test --no-pub --concurrency=1` 覆盖 `m57` + `professional_editing_toolbar_m10_20261225_test.dart` + `ai_workbench_actions_m35_20261226_test.dart` + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + `main_shell_p0c_editing_entrypoints_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 五、文档修改记录

| 版本 | 日期 | 作者 | 变更内容 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 美术设计 | 初稿：规划 4 块核心工作台面板（`professional_workbench_panels`/`compute_schedule_status_card`/`ai_workbench_actions`/`workbench_state_view`）共 130 处静态色 M47 动态皮肤清零，完整保留组 A、组 B 与两项商业化总清单、剪映交互对齐与严格 6 文件零冲突边界。 |
| R2 | 2027-01-01 | 美术设计 | 完成严格纯 RED（`M57_PURE_RED_EXIT_CODE=1`，`+1 -4`）→ GREEN 实现：4 块核心工作台面板 130/130 处静态色全部清零为 `EditingBayPalette.of(context)`；`flutter analyze --no-pub` 5 项 `No issues found!`，5 文件串行回归 `21/21 All tests passed!`（另 `m10` T1–T4 均通过，T5 命中既有色轮画笔 `Color(0x` 未改动，诚实披露；限云端 Linux 口径）。 |
