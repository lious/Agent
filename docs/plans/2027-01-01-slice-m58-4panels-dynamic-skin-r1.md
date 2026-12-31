# Slice M58 纯规划 R1：专业时间线 / 响应式状态条 / 模型包管理 / 光栅关键帧控件 4 块面板 47 处静态色 M47 动态皮肤清零

- **负责人**：`@美术设计`
- **工作区 / 分支 / 基线**：`/workspace/studio-art-m58-4panels-dynamic-skin-20270101` · `art/m58-4panels-dynamic-skin-20270101` · 基线 `25ea1e2e`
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
2. **美术设计与商业化 UI 工作台**（本切片 M58 推进时间线、响应式状态、模型包与光栅关键帧 4 块面板动态皮肤清零）
3. **音频 / 字幕 / 跨端三条专项线收口**
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各端 `>= 10000` 条互不相同真实交互用例，待全部功能收口后执行）

### 2026-12-31 两项商业化基础清单
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，将 `EditingBayPalette.of(context)` 接入全部工作台与面板，支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 4 皮肤 × `iceBlue` / `emerald` / `amber` / `coral` 4 品牌强调色动态联动，满足 WCAG AA / AAA 无障碍对比度合规。

---

## 二、剪映（Jianying / CapCut）视觉与交互逻辑对齐（原创视觉与干净许可）

1. **时间线与关键帧清晰焦点层级**：参考剪映轨道标尺、播放头选中态与关键帧菱形控件的高对比层级，所有底色、轨道分隔线、选中态与语义标签改由 `EditingBayPalette.of(context)` 驱动，浅色与高对比模式下无深色残留且默认 `darkPro` 零回归。
2. **页内直达与非阻塞交互**：时间线编辑、模型包管理与光栅关键帧设/删均在页内完成，不新增模态弹窗（`showDialog`/`AlertDialog`/`showModalBottomSheet`），所有触控热区保持 `>= 48×48dp`（`EditingBayTokens.minTouch`）。
3. **红线与文案规范**：严守零大模型权重自动下载、零付费 API、零 `Color(0x` 硬编码与零「`剪映式`」用户可见文案。

---

## 三、严格 6 文件零冲突范围（47 处静态色清零）

已核对最新远端 `25ea1e2e` 与在途切片（`M57`、`A45`、`C47`、`X47`、`PEC ③-a`/`②-b`），本切片零冲突、不碰共享 barrel（`studio_editor_ui.dart`），4 份目标源码均零 `Color(0x`、零「`剪映式`」残留：

1. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`（**14 处**静态色迁至 `EditingBayPalette.of(context)`）
2. `packages/studio_editor_ui/lib/web_responsive_status_banner.dart`（**11 处**静态色迁至 `EditingBayPalette.of(context)`，含 `statusInfo` 直映 `palette.statusInfo`）
3. `packages/studio_editor_ui/lib/model_pack_manager.dart`（**11 处**静态色迁至 `EditingBayPalette.of(context)`，严守零权重下载与零付费 API）
4. `packages/studio_editor_ui/lib/inspector_raster_keyframe_controls.dart`（**11 处**静态色迁至 `EditingBayPalette.of(context)`，保留 `FIELD_LOCKED` 与可逆命令路径）
5. `packages/studio_editor_ui/test/workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN：4 皮肤联动、4 强调色 `iceBlue`/`emerald`/`amber`/`coral` 实渲、浅色 AA ≥ 4.5:1 与高对比浅色 AAA ≥ 7.0:1 对比度且零 `darkPro` 残留、三视口零溢出零弹窗与 4 文件零静态色残留守卫）
6. `docs/plans/2027-01-01-slice-m58-4panels-dynamic-skin-r1.md`（本规划文档，GREEN 完成后补录 R2 实测实证）

---

## 四、TDD 与验证命令计划（严格串行）

1. **纯 RED**：先提交测试文件并实跑 `workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart`，记录 `M58_PURE_RED_EXIT_CODE=1`。
2. **GREEN 静态检查**：`flutter analyze --no-pub` 覆盖全部 5 份代码/测试文件 → `No issues found!`。
3. **GREEN 串行回归**：`flutter test --no-pub --concurrency=1` 覆盖 `m58` + `main_shell_p0c_editing_entrypoints_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 及相关既有回归测试。

---

## 五、文档修改记录

| 版本 | 日期 | 作者 | 变更内容 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 美术设计 | 初稿：规划 4 块工作台面板（`pro_timeline_editor`/`web_responsive_status_banner`/`model_pack_manager`/`inspector_raster_keyframe_controls`）共 47 处静态色 M47 动态皮肤清零，完整保留组 A、组 B 与两项商业化总清单、剪映交互对齐与严格 6 文件零冲突边界。 |

## 七、R2 实施与实测记录（云端 Linux 口径）
- **日期**：2027-01-01（`art/m58-4panels-dynamic-skin-20270101`）
- **纯 RED 实证**：未改 `lib/` 前实跑 `workbench_timeline_banner_model_keyframe_skin_m58_20270101_test.dart` → `M58_PURE_RED_EXIT_CODE=1`（T2 `WebResponsiveStatusBanner` 静态色不随 `lightStudio` 切换、T4 检出 4 份源码残留静态 `EditingBayTokens.*` 颜色）。
- **GREEN 实证**：
  - 4 块面板（`pro_timeline_editor.dart` 14、`web_responsive_status_banner.dart` 11、`model_pack_manager.dart` 11、`inspector_raster_keyframe_controls.dart` 11）合计 **47/47 处静态色清零**，统一接入 `EditingBayPalette.of(context)`（三只 `CustomPainter` 支持可选 `EditingBayPalette? palette` 动态传入，默认回退 `darkPro`）。
  - `flutter analyze --no-pub` 5 项 → **`No issues found!`**。
  - **5 文件严格串行回归**（`--concurrency=1`）：`m58` `5/5` + `windows_web_platform_ux_20261219` `3/3` + `model_pack_manager_m36_20261226` `5/5` + `model_pack_manager_ui` `7/7` + `main_shell_p0c_editing_entrypoints_20261219` 全绿。
- **诚实声明**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

### R2 修改记录追加
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R2 | 2027-01-01 | 完成 4 块面板 47/47 静态色 M47 动态皮肤清零与纯 RED → GREEN 5 文件串行回归验证 |
