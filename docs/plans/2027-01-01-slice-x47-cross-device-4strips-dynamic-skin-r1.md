# Slice X47 纯规划 R1：4 块跨端分片重试 / 分片装配 / 节点排空 / 断点续算诊断条 50 处静态色 M47 动态皮肤清零

- **负责人**：`@跨端`（`Grok Bot <grok-bot@example.invalid>`）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-x47-4strips-dynamic-skin-20270101` · `x47/cross-device-4strips-dynamic-skin-20270101` · 基线 `5501297a`（`origin push=DISABLED`，绝不自动推送、绝不合入 `main`）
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
3. **音频 / 字幕 / 跨端三条专项线收口**（本切片 X47 推进跨端专项线 4 块分片重试 / 装配 / 排空 / 断点续算诊断条 M47 动态皮肤清零，合入后跨端线仅剩最后 3 块诊断条即可达成 100% 动态皮肤清零）
4. **六端全量可视化交互测试**（按 2026-12-08 指示继续暂停，待全部功能收口后执行）

### 2026-12-31 两项商业化基础清单（与组 A / 组 B 并列保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，将 `EditingBayPalette.of(context)` 接入全部跨端工作台与诊断条，支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 4 皮肤 × `iceBlue` / `emerald` / `amber` / `coral` 4 强调色动态联动，满足 WCAG AA / AAA 无障碍对比度合规。

---

## 二、剪映（Jianying / CapCut）交互逻辑对齐与红线约束

1. **紧凑内联诊断条与高对比语义层级**：对齐剪映高密任务条与状态徽章的页内直达交互，所有底色、卡片层、边框、正文与状态语义色（含 `statusInfo` 直映 `palette.statusInfo`）改由 `EditingBayPalette.of(context)` 动态驱动；无 `EditingBayThemeScope` 时 100% 向后兼容既有 `darkPro` 深色视觉与全部既有 `Key`。
2. **零阻断弹窗与无障碍触控热区**：延续页内即时更新，严禁新增任何弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`），所有交互热区维持 `>= 48×48dp`（`EditingBayTokens.minTouch`），保留 `MergeSemantics`、`Semantics(liveRegion: true)` 与原有布局常量 `cardRadius`/`minTouch`。
3. **跨端诚实边界与文案规范**：严守 `directRtcAvailable == false`（不重试或绕过受管网络策略）、不宣称六端/真机通过；4 份目标源码已核对零 `Color(0x`、零「`剪映式`」残留，不碰任何共享 barrel、`CaptionStore`、音频线或 PEC 路径。

---

## 三、严格 6 文件零冲突范围（50 处静态色清零）

已核对 `origin/feat/studio-foundation-20261125`（`5501297a`）、`docs/plans/HANDOFF.md` 与当前全部在途切片（`X46`、`M57`、`C46`、`C47`、`PEC ②-a`/`③-a`），本切片零冲突、零既有前 M47 静态源码字串守卫冲突、不改任何既有测试文件与共享 barrel：

1. `packages/studio_editor_ui/lib/cross_device_chunk_retry_orchestrator_strip.dart`（**14 处**静态色清零：12 处 `static const Color` 改动态 getter + 2 处内联 `const Color(EditingBayTokens.statusWarn/statusError)` 改为 `_palette.statusWarn` / `_palette.statusError`，含 `statusInfo` 直映 `_palette.statusInfo`）
2. `packages/studio_editor_ui/lib/cross_device_chunk_assembly_strip.dart`（**12 处**静态色清零，含 `statusInfo` 直映 `_palette.statusInfo`）
3. `packages/studio_editor_ui/lib/cross_device_peer_drain_strip.dart`（**12 处**静态色清零，含 `statusInfo` 直映 `_palette.statusInfo`）
4. `packages/studio_editor_ui/lib/cross_device_workload_checkpoint_resume_strip.dart`（**12 处**静态色清零，含 `statusInfo` 直映 `_palette.statusInfo`）
5. `packages/studio_editor_ui/test/cross_device_4strips_dynamic_skin_x47_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN：T1 4 皮肤动态联动与默认 `darkPro` 兼容、T2 4 强调色 `iceBlue`/`emerald`/`amber`/`coral` 实渲、T3 `lightStudio` AA ≥ 4.5:1 与 `highContrastLight` AAA ≥ 7.0:1 真实对比度且零 `darkPro` 残留、T4 三视口 `1280×800`/`390×844`/`844×390` 零溢出零弹窗与 `>= 48×48dp`、T5 4 文件零静态 `EditingBayTokens` 颜色残留 / 零 `Color(0x` / 零「`剪映式`」/ Web-safe 红线守卫）
6. `docs/plans/2027-01-01-slice-x47-cross-device-4strips-dynamic-skin-r1.md`（本文档，GREEN 后补录 R2 实测实证）

---

## 四、TDD 与串行验证计划

1. **纯 RED**：未修改 `lib/` 前实跑 `cross_device_4strips_dynamic_skin_x47_20270101_test.dart`，记录 `X47_PURE_RED_EXIT_CODE=1`。
2. **GREEN 静态检查**：`flutter analyze --no-pub` 全部 5 份代码/测试文件 → `No issues found!`。
3. **GREEN 严格串行回归**（`flutter test --no-pub --concurrency=1`）：覆盖 `x47` + `x20` + `x21` + `x25` + `x26` + `workbench/cross_device_chunk_retry_orchestrator_strip_20261218_test.dart` + `workbench/cross_device_chunk_assembly_strip_20261218_test.dart` + `cross_device_peer_drain_strip_20261218_test.dart` + `cross_device_workload_checkpoint_resume_strip_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 五、修改记录

- **R1（2027-01-01，初稿）**：新增 `docs/plans/2027-01-01-slice-x47-cross-device-4strips-dynamic-skin-r1.md` 全文，规划 4 块跨端调度诊断条（`chunk_retry_orchestrator`、`chunk_assembly`、`peer_drain`、`workload_checkpoint_resume`）共 50 处静态色 M47 动态皮肤清零，完整保留组 A、组 B 与两项商业化总清单、剪映交互对齐与严格 6 文件零冲突边界；待 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 独立只读审查。
- **R2（2027-01-01，编码与云端 Linux 串行实测实证）**：
  - **纯 RED**：未修改 `lib/` 前实跑 `cross_device_4strips_dynamic_skin_x47_20270101_test.dart` → `X47_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 真实断言失败）；
  - **GREEN 实现**：4 份跨端调度诊断条（`cross_device_chunk_retry_orchestrator_strip.dart` 14 处、`cross_device_chunk_assembly_strip.dart` 12 处、`cross_device_peer_drain_strip.dart` 12 处、`cross_device_workload_checkpoint_resume_strip.dart` 12 处，含 4 份 `statusInfo` 直映 `_palette.statusInfo`）全部升级为 `EditingBayPalette.of(context)` 动态读取，清零 50/50 静态色引用，零改动任何既有测试或共享 barrel；
  - **独立实测**：`flutter analyze --no-pub` 5 项 → **`No issues found!`**；10 份测试文件严格串行回归（`--concurrency=1`：`x47` `5/5` + `x20` `5/5` + `x21` `5/5` + `x25` `5/5` + `x26` `5/5` + 4 份 2026-12-18/19 基线测试 `12/12` + `EditingBayTokens` `3/3`）→ **`40/40 All tests passed!`**。
