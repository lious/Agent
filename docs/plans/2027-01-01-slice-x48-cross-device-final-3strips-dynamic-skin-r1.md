# Slice X48 纯规划 R1：最后 3 块跨端多任务调度 / 执行终结器 / 审计对比诊断条 33 处静态色 M47 动态皮肤清零（跨端线 100% 动态皮肤收口）

- **负责人**：`@跨端`（`Grok Bot <grok-bot@example.invalid>`）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-x48-final-3strips-dynamic-skin-20270101` · `x48/cross-device-final-3strips-dynamic-skin-20270101` · 基线 `25ea1e2e`（`origin push=DISABLED`，绝不自动推送、绝不合入 `main`）
- **状态**：**纯规划 R1（零 `.dart` 改动）**；齐 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 独立只读审查前绝不编码，之后严格按纯 RED → GREEN TDD 执行。
- **诚实边界**：限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter Widget 测试口径；**不宣称**物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机局域网/公网实测、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、完整保留全部总清单（严禁丢项）

### 组 A（2026-12-18 定下的五项）
1. **Undo/Redo**（面板会话撤销/重做、历史面板多步跳转、快捷键局部路由与语义化历史标签）
2. **Agent 时间线路由**（时间线能力接入、审批 Diff 卡、标记编辑与安全执行）
3. **跨端工程互通与归档**（流式归档、仅打包时间线在用素材、离线素材递归重连与宿主接线）
4. **后台任务中心**（多效果依赖级联失效、本地 AI 后台任务持久化与顶栏进度徽章）
5. **全量测试**（按 2026-12-08 指示继续暂停，所有功能与 UI 收口后启动）

### 组 B（其余剩余规划四项）
1. **时间线预览与导出一致（PEC）**
2. **美术设计与商业化 UI 工作台**
3. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 X48 与 X47 全部合入后，`packages/studio_editor_ui/lib/*cross_device*.dart` 全部跨端面板与诊断条即达成 100% M47 动态皮肤清零收口**）
4. **六端全量可视化交互测试**（按 2026-12-08 指示继续暂停，待全部功能收口后执行）

### 2026-12-31 两项商业化基础清单（与组 A / 组 B 并列保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，将 `EditingBayPalette.of(context)` 接入全部跨端工作台与诊断条，支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 4 皮肤 × `iceBlue` / `emerald` / `amber` / `coral` 4 强调色动态联动，满足 WCAG AA / AAA 无障碍对比度合规。

---

## 二、剪映（Jianying / CapCut）交互逻辑对齐与红线约束

1. **高密任务调度与终态对比直觉层级**：对齐剪映多任务队列与导出校验条的页内直达体验，所有画布、卡片、边框、正文与状态语义色改由 `EditingBayPalette.of(context)` 动态驱动；无主题覆盖时 100% 向后兼容既有 `darkPro` 深色视觉与全部既有 `Key`。
2. **零阻断弹窗与无障碍触控热区**：延续页内即时反馈，严禁新增任何弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`），所有交互热区维持 `>= 48×48dp`（`EditingBayTokens.minTouch`），保留原有布局常量 `cardRadius`/`minTouch` 与 `Semantics`。
3. **跨端诚实边界与文案规范**：严守 `directRtcAvailable == false`（不重试或绕过受管网络策略）、不宣称六端/真机通过；3 份目标源码已核对零 `Color(0x`、零「`剪映式`」残留，不碰共享 barrel、`CaptionStore`、音频线或 PEC 路径。

---

## 三、严格 5 文件零冲突范围（最后 33 处静态色清零）

已核对 `origin/feat/studio-foundation-20261125`（`25ea1e2e`）、`docs/plans/HANDOFF.md` 与当前全部在途切片（`X47`、`A45`、`M57`、`C47`、`PEC ②-b`/`③-a`），本切片零冲突、零前 M47 静态字串守卫冲突、不改任何既有测试文件与共享 barrel：

1. `packages/studio_editor_ui/lib/cross_device_multi_workload_scheduler_strip.dart`（**11 处**静态色清零至 `EditingBayPalette.of(context)`）
2. `packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart`（**11 处**静态色清零至 `EditingBayPalette.of(context)`）
3. `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart`（**11 处**静态色清零至 `EditingBayPalette.of(context)`）
4. `packages/studio_editor_ui/test/cross_device_final_3strips_dynamic_skin_x48_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN：T1 4 皮肤动态联动与默认 `darkPro` 兼容、T2 4 强调色 `iceBlue`/`emerald`/`amber`/`coral` 实渲、T3 `lightStudio` AA ≥ 4.5:1 与 `highContrastLight` AAA ≥ 7.0:1 且零 `darkPro` 残留、T4 三视口 `1280×800`/`390×844`/`844×390` 零溢出零弹窗、T5 3 文件零静态 `EditingBayTokens` 颜色残留 / 零 `Color(0x` / 零「`剪映式`」/ Web-safe 红线守卫）
5. `docs/plans/2027-01-01-slice-x48-cross-device-final-3strips-dynamic-skin-r1.md`（本文档，GREEN 后补录 R2 实测实证）

---

## 四、TDD 与串行验证计划

1. **纯 RED**：未修改 `lib/` 前实跑 `cross_device_final_3strips_dynamic_skin_x48_20270101_test.dart`，记录 `X48_PURE_RED_EXIT_CODE=1`。
2. **GREEN 静态检查**：`flutter analyze --no-pub` 全部 4 份代码/测试文件 → `No issues found!`。
3. **GREEN 严格串行回归**（`flutter test --no-pub --concurrency=1`）：覆盖 `x48` + `x18` + `x19` + `x28` + `cross_device_multi_workload_scheduler_strip_20261219_test.dart` + `cross_device_execution_finalizer_strip_20261218_test.dart` + `cross_device_audit_handoff_comparator_strip_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 五、修改记录

- **R1（2027-01-01，初稿）**：新增 `docs/plans/2027-01-01-slice-x48-cross-device-final-3strips-dynamic-skin-r1.md` 全文，规划跨端专项线最后 3 块诊断条（`multi_workload_scheduler`、`execution_finalizer`、`audit_handoff_comparator`）共 33 处静态色 M47 动态皮肤清零，完整保留组 A、组 B 与两项商业化总清单、剪映交互对齐与严格 5 文件零冲突边界；待 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 独立只读审查。
- **R2（2027-01-01，编码与云端 Linux 串行实测实证）**：
  - **纯 RED**：未修改 `lib/` 前实跑 `cross_device_final_3strips_dynamic_skin_x48_20270101_test.dart` → `X48_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 真实断言失败）；
  - **GREEN 实现**：跨端专项线最后 3 份诊断条（`cross_device_multi_workload_scheduler_strip.dart` 11 处、`cross_device_execution_finalizer_strip.dart` 11 处、`cross_device_audit_handoff_comparator_strip.dart` 11 处）全部升级为 `EditingBayPalette.of(context)` 动态读取，清零 33/33 静态色引用，零改动任何既有测试或共享 barrel（合入后 `packages/studio_editor_ui/lib/*cross_device*.dart` 达成 100% M47 动态皮肤清零收口）；
  - **独立实测**：`flutter analyze --no-pub` 4 项 → **`No issues found!`**；8 份测试文件严格串行回归（`--concurrency=1`：`x48` `5/5` + `x18` `5/5` + `x19` `5/5` + `x28` `5/5` + 3 份 2026-12-18/19 基线测试 `9/9` + `EditingBayTokens` `3/3`）→ **`32/32 All tests passed!`**。
