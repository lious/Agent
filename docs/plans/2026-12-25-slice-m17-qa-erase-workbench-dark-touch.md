# Slice M17 规划 R1：`QaAndEraseWorkbenchPanel` 深色分层、响应式提案卡片与 `>=48×48dp` 触控目标

> **状态**：Plan R1 已 4/4 审查通过，已完成 RED → GREEN TDD 编码与串行回归，待 4/4 独立只读复测。
> **负责人**：美术设计
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `d8e883eb`（已含 M16 `257c0106`、C12 `bc3e3bf6`、X13 `d8e883eb`）。
> **工作区 / 分支**：`/workspace/studio-art-m17-qa-erase-workbench-20261225` · `art/m17-qa-erase-workbench-dark-touch-20261225` · `origin push=DISABLED`
> **本阶段产物**：仅本规划文档 1 个文件，不含生产代码与测试改动。
> **切片名**：Slice M17（已核对 `docs/plans/2026-12-25-*.md`，无重名）。

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。本切片保持 `qa-undo` 与 `erase-undo` 单步撤销入口及既有语义，不改撤销栈核心或基准测试。
2. Agent 时间线路由：保留。本切片不改 `agent_approval_diff_card.dart`，与在途 AG6（`985f3149`）严格零冲突。
3. 跨端工程互通与归档：保留。本切片不改归档协议或跨端面板。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。本切片不宣称 PEC 通过。
7. 美术设计与商业化 UI 工作台：**本切片所在主线**，补齐 `QaAndEraseWorkbenchPanel`（`packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart`）深色分层、`EditingBayTokens` 语义色彩、移动端响应式提案卡片（消除 `ListTile.trailing` 窄屏挤压）与全量 `>=48×48dp` 触控目标。
8. 音频 / 字幕 / 跨端三条专项线收口：保留。与在途 A15（`acc9c154`）、U10（`778c4aff`）严格零文件冲突。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

M17 完成后，不把第一组或第二组中的任何一项标成完成。

---

## 2. 现状问题与基线盘点（`d8e883eb`）

文件：`packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart`（326 行，100% Web-safe，已导入 `workbench_editing_bay_theme.dart` 与 `workbench_editing_bay_components.dart`）。

当前 UI 与移动端可达性缺口：
1. **零深色令牌分层（`tok=0`）**：展开后的 QA 动作区、提案列表、错误提示、擦除会话动作区与暂存/提交状态均为裸 `ListTile` + 裸 `OutlinedButton`，缺少 `EditingBayTokens`（`surface` / `surfaceRaised` / `hairline` / `accent` / `statusOk` / `statusWarn` / `statusError` / `statusInfo`）层级。
2. **全量按钮未达 `>=48×48dp`（`minTouch=0`）**：共 12 类按钮（`qa-evaluate`、`qa-undo`、每条提案的 `qa-accept-*` / `qa-reject-*`、`erase-lock`、`erase-propose-brush`、`erase-propose-polygon`、`erase-propose-smart`、`erase-review`、`erase-accept`、`erase-reject`、`erase-undo`）均为默认高度，在手机竖屏 `390×844` 与横屏 `844×390` 上触控热区偏小。
3. **窄屏提案行挤压风险**：第 232 行将两个按钮放在 `ListTile.trailing: Wrap(...)` 中；升级到 `>=48×48dp` 后，在 `390×844` 窄屏下会严重挤压左侧 `title`/`subtitle` 甚至导致溢出。
4. **标题栏缺少即时状态反馈**：折叠态无法一眼看出当前 QA 检查是否已跑、待处理提案数、擦除会话处于暂存/已对照/已提交还是拒绝态。

---

## 3. 设计方案与剪映（Jianying / CapCut）交互语汇对齐（纯原创视觉，许可干净）

1. **高对比深色编辑台层级（剪映暗色工具卡习惯）**：
   - 使用 `EditingBayTokens.surface` / `surfaceRaised` + `hairline` + `cardRadius` 构建「QA 检查区」与「擦除会话区」两张清晰分区卡片（统一使用 `Material` 包裹 `ListTile` / 按钮组，避免 `DecoratedBox` 干扰水波纹或断言）。
   - 折叠标题改为响应式 `Wrap`，附带实时状态徽章 `Key('qa-erase-status-badge')`：
     - 有错误时高亮 `statusError`：`Refused`；
     - 擦除已提交且无错误时高亮 `statusOk`：`Erase committed`；
     - 擦除已暂存时显示 `statusInfo`（已对照：`Erase reviewed`）或 `statusWarn`（未对照：`Erase staged`）；
     - 已有 QA 报告时显示 `QA · <N> proposals`；
     - 初始态显示 `Idle`。
2. **主动作视觉焦点（剪映单主按钮引导习惯）**：
   - 尚未运行 QA 检查时，主按钮 `qa-evaluate`（`Run QA checks`）使用 `EditingBayTokens.accent` / `onAccent` 高亮；
   - 擦除暂存后：未对照前突出 `erase-review`（`Review before/after`），已对照未提交时突出 `erase-accept`（`Accept erase`），引导用户遵循「先对照再确认」的安全流，**绝不绕过门禁或自动接受**。
3. **提案卡片化与手改字幕防误伤显性提示**：
   - 每条提案 `Key('qa-proposal-${proposal.id}')` 改为 `Material` 分层卡片：上方展示 `summary` 与状态说明，下方以 `Wrap(spacing: 8, runSpacing: 8)` 横排 `>=48×48dp` 的 `Accept` / `Reject` 按钮，彻底避免 `ListTile.trailing` 在 `390×844` 窄屏下挤压或溢出。
   - 对 `proposal.mutatesLockedCaption == true` 的提案使用 `statusWarn` 边框与清晰文案，保持点击 `Accept` 仍走既有 `QA_LOCKED_CAPTION_PROTECTED` 拒绝路径（零静默改写、零吞错）。
4. **语义反馈卡（内联完成，零弹窗）**：
   - `qa-error`、`erase-error`：`Material` + `statusError` 描边内联错误卡；
   - `erase-staged`：`Material` + `statusInfo`（已对照）/ `statusWarn`（待对照）内联状态卡；
   - `erase-committed`：`Material` + `statusOk` 内联成功卡。
5. **全量 `>=48×48dp` 触控目标与响应式换行**：
   - 所有交互按钮统一使用 `minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 与 `tapTargetSize: MaterialTapTargetSize.padded`，按钮组统一 `Wrap(spacing: 8, runSpacing: 8)`，覆盖 `1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出。
6. **既有 Key 与永久诚实锁 100% 完整保留**：
   - 保留 `qa-erase-workbench-panel`、`qa-erase-honesty-badge`（及精确文案 `code-layer QA & erase wiring / I-035 planned, I-045 partial`）、`qa-evaluate`、`qa-undo`、`qa-error`、`erase-error`、`qa-proposal-${id}`、`qa-accept-${id}`、`qa-reject-${id}`、`erase-lock`、`erase-propose-brush`、`erase-propose-polygon`、`erase-propose-smart`、`erase-review`、`erase-accept`、`erase-reject`、`erase-undo`、`erase-staged`、`erase-committed` 共 19 类既有 Key 与全部控制器契约（`i035Claimed == false`、`autoPassEnabled == false`、`i045Claimed == false`、`proposeSmartMaskInvoked == false`）。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，零新增 import）

1. `packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart`：深色分层卡片、实时状态徽章、响应式提案卡片、主动作视觉焦点、全量 `>=48×48dp` 触控目标。**零新增 import，100% Web-safe。**
2. `packages/studio_editor_ui/test/qa_erase_workbench_panel_m17_20261225_test.dart`：新建 TDD 专项测试（T1–T5）。
3. `docs/plans/2026-12-25-slice-m17-qa-erase-workbench-dark-touch.md`：本规划文档（后续补录 4/4 审查与 RED → GREEN 实跑记录）。

**冲突核对**：与在途 Slice A15（`audio_envelope_loudness_strip.dart`）、Slice AG6（`agent_approval_diff_card.dart`）、Slice U10（`desktop_workbench_shell.dart`）严格零文件交集；不碰 barrel `studio_editor_ui.dart` 或 `workbench_editing_bay_theme.dart`。

---

## 5. 红线与诚实边界

- 仅使用 `package:material_ui/material_ui.dart`，禁止 `package:flutter/material.dart`；零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk.dart` barrel；零 `Color(0x...)` 硬编码色值；零 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`；零 `DateTime.now` / `Timer.`。
- 不触碰 `schemas/project.schema.json`、SQLite `user_version=9`、`WAL` / `synchronous=FULL`、`LICENSE.core`、`docs/implementation/`、`CaptionStore`、`native/` 及任何已关闭项（不烧录字幕、不开 `syncLock`、不宣称 I-035 / I-045 达标）。
- 仅报告云端 Linux 下的 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 结果，不宣称真机、六端、PEC、付费接口或商店发行验收通过。

---

## 6. 规划同行互审记录（4/4）

- **音频**：审查通过 ✅（2026-12-25）
- **字幕导出**：审查通过 ✅（2026-12-25）
- **跨端**：审查通过 ✅（2026-12-25）
- **啾啾**：审查通过 ✅（2026-12-25）

---

## 7. 修订记录与 TDD 实测记录位

### 7.1 修订记录
- **R1（2026-12-25）**：初版，基于主线 `d8e883eb` 提交 4/4 审查，齐 4/4 前不编码、不写测试。

### 7.2 拟定 TDD 用例（T1–T5，严格先纯 RED 后 GREEN）
- **T1**：实时状态徽章 `Key('qa-erase-status-badge')` 随 Idle → QA 报告 → 拒绝错误 → 擦除暂存/对照/提交完整切换，且永久诚实锁与 `i035Claimed/autoPassEnabled/i045Claimed/proposeSmartMaskInvoked` 全部为 `false`。
- **T2**：QA 提案卡片化（含锁定字幕提案 `statusWarn` 边界提示与 `QA_LOCKED_CAPTION_PROTECTED` 拒绝）+ 可撤销接受闭环，零弹窗。
- **T3**：擦除会话门禁（未对照拒绝 `ERASE_REVIEW_REQUIRED` → 对照 → 单事务提交 → 撤销）与语义边框状态卡完整呈现。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）展开并加载全部 QA 提案与擦除状态，验证零 `RenderFlex` 溢出、且所有交互按钮均 `>=48×48dp`。
- **T5**：静态守卫：验证 `lib/qa_erase_workbench_panel.dart` 100% Web-safe、无禁用 import、无 `Color(0x...)`、无弹窗、无 `DateTime.now`/`Timer.`、完整使用 `EditingBayTokens`。

### 7.3 RED / GREEN / 串行回归证据（云端 Linux 静态检查与 Widget 单元测试口径）
- **纯 RED 阶段**（仅新增 `test/qa_erase_workbench_panel_m17_20261225_test.dart`，未改 `lib/`）：
  - `flutter test --no-pub --concurrency=1 test/qa_erase_workbench_panel_m17_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（`+2 -3`，T1 缺 `qa-erase-status-badge`、T2 提案非 `Material` 卡片、T5 缺 `EditingBayTokens` 令牌）。
- **GREEN 阶段 + 静态分析 + 串行回归**：
  - `flutter analyze --no-pub lib/qa_erase_workbench_panel.dart test/qa_erase_workbench_panel_m17_20261225_test.dart` → **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1 test/qa_erase_workbench_panel_m17_20261225_test.dart test/qa_erase_workbench_panel_test.dart test/workbench/editing_bay/editing_bay_components_test.dart` → **`12/12 All tests passed!`**（M17 `5/5` + `qa_erase_workbench_panel_test.dart` `4/4` + `editing_bay_components_test.dart` `3/3`）。
- **诚实边界**：仅代表云端 Linux 下的静态分析与 Widget 单元测试结果，不宣称真机、六端、PEC、I-035/I-045 达标或商店发行验收通过。
