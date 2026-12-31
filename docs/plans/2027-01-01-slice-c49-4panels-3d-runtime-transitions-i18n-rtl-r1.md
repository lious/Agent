# Slice C49 纯规划 R1：NeRF/3DGS L1 检视 + 本地模型运行时设置 + 转场与虹膜划像 4 份面板 5 语种 + 阿语 RTL 全量接入

- **作者 / 角色**：`@字幕导出`
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c49-20270101` · `caption/c49-4panels-3d-runtime-transitions-i18n-rtl-20270101` · 基线 `6142df5535d3a7206c50c0b44df0c78482356159`（`origin/feat/studio-foundation-20261125`）
- **前置门禁**：纯规划阶段仅新增本文档，**齐 4/4 审查通过前不改任何 `.dart` 或测试文件**；`origin push=DISABLED`。

---

## 一、项目总清单完整保留（不删改、不互相替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停，待其余功能与 UI 收口后再编写）

### 组 B（其余主计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口（全部活跃字幕专项 UI 已随 C41–C47 收官，C48 媒体/归档/LUT 3 面板已合入主线 `6142df55`，本切片继续推进全站多语言商业化清零）
4. 六端全量可视化交互测试（按 2026-12-08 要求继续暂停）

### 2026-12-31 商业化新增两项（与组 A/B 并列保留）
1. **全站多语言接入（本切片推进项）**：将 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）分切片接入主工作台、检视器、转场、模型运行时设置与 3D 资产元数据检视界面，消除用户可见硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化（4 份目标面板均已随 M50/M52/M54/M56/M62 完成动态皮肤接入）。

---

## 二、目标范围与严格 7 文件零冲突边界（合计 105 行非注释中文清零）

已核对主线 `6142df55`、`docs/plans/HANDOFF.md` 与全部在途切片（`A48`/`A49`/`X52`/`M63`/`PEC ②-c2-a`），以下 4 份活跃面板均未被任何在途切片认领，且与共享 barrel（`studio_editor_ui.dart` / `studio_i18n_a11y.dart`）零重叠：

1. **新增** `packages/studio_editor_ui/lib/inspector_3d_runtime_transitions_4panels_i18n.dart`
   - 5 语种（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直接通过 `WorkbenchLocaleScope.maybeOf(context)` 读取 `StudioLocale`，零 `runtimeType.toString()`（Dart Web `--minify` 安全）；无 Scope 时默认 `zhHans`，100% 保持既有简体中文文案、语义与全部公开 `Key`。
2. **修改** `packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（**42 行**非注释中文清零）
   - 接入 5 语种文案表；保留 L1 只读元数据检视诚实边界（不开放运行时渲染、不下载模型权重、零付费 API）。
   - 新增常驻纯技术 LTR 守卫 `Key('c49-nerf-3dgs-technical-ltr')`，仅包裹 `PLY / NeRF · L1` 纯技术标识，绝不包裹本地化说明文字。
3. **修改** `packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`（**21 行**非注释中文清零）
   - 接入 5 语种文案表；保留 7.03/8.03/9.04 路由契约、不下载权重、不声称真机 CoreML/DirectML/NNAPI 或跨机网络实测等诚实边界。
   - 新增常驻纯技术 LTR 守卫 `Key('c49-model-runtime-technical-ltr')`，仅包裹 `7.03 / 8.03 / 9.04` 纯技术契约标识。
4. **修改** `packages/studio_editor_ui/lib/inspector_remaining_transitions_controls.dart`（**22 行**非注释中文清零）
   - 接入 5 语种文案表（Dissolve / Luma Wipe / Clock Wipe / Zoom 等转场参数、帧数标签与状态反馈）。
   - 新增常驻纯技术 LTR 守卫 `Key('c49-transitions-technical-ltr')`，仅包裹 `Dissolve · Luma · G10` 纯技术转场标识。
5. **修改** `packages/studio_editor_ui/lib/inspector_iris_wipe_controls.dart`（**20 行**非注释中文清零）
   - 接入 5 语种文案表（虹膜划像展开/收合、前后帧数、错误码 `CLIP_NOT_FOUND`/`TRANSITION_RANGE` 保留前缀 + 多语言说明）。
   - 新增常驻纯技术 LTR 守卫 `Key('c49-iris-wipe-technical-ltr')`，仅包裹 `Iris Wipe (open/close)` 纯技术标识。
6. **新增** `packages/studio_editor_ui/test/inspector_3d_runtime_transitions_4panels_i18n_rtl_c49_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
7. **修改** `docs/plans/2027-01-01-slice-c49-4panels-3d-runtime-transitions-i18n-rtl-r1.md`（本规划文档，GREEN 后补录 R2 实测与修改记录）。

---

## 三、方案对比与选型

| 方案 | 做法 | 优点 | 风险 / 结论 |
|---|---|---|---|
| **方案 A（采用）** | 新建独立强类型 5 语表 `inspector_3d_runtime_transitions_4panels_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 4 处常驻纯技术 LTR 守卫 | 零文件冲突、零 `runtimeType.toString()`（Dart Web `--minify` 安全）、100% 兼容无 Scope 旧测试与公开 `Key` | **采用**：最小改动清零 4 份面板 105 行硬编码中文 |
| 方案 B（放弃） | 在 `studio_i18n_a11y` 共享目录扩充全局词条 | 集中存放 | 会触碰共享 barrel 与其他助手在途多语言切片，增加合并冲突风险 |

---

## 四、交互对齐与工程红线

- **内联零弹窗与触控可达**：4 份面板均保持内联卡片/分段交互，零新增 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`，可点击控件保持 `>= 48×48dp` 触控区；全部 5 语文案自然表达，零「剪映式」等内部代称。
- **精准 RTL 镜像与纯技术 LTR 隔离**：阿语（`ar`）下外层 `Directionality.rtl` 自动镜像布局，4 处 LTR 守卫严格只包裹纯技术标识，使用 `Wrap` 或自适应行防止 390px 窄屏溢出。
- **工程红线**：不改 `schemas/project.schema.json`、SQLite `user_version = 9`、`studio_editor_ui.dart` barrel、`apps/studio_demo/analysis_options.yaml`、任何既有测试、音频主路径、跨端协议/RTC 或字幕烧录关闭项；零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/`runtimeType.toString()`。

---

## 五、TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（默认兼容）**：无 `WorkbenchLocaleScope` 时 4 份面板默认渲染既有 `zh-CN` 文案并完整保留全部公开 `Key`。
2. **T2（全 5 语种热切换）**：在 `zhHans`/`en`/`ja`/`es`/`ar` 下逐面板显式断言标题、按钮与状态反馈切换生效，且 `en`/`es`/`ar` 展示层零 CJK 泄漏。
3. **T3（阿语 RTL + 4 处常驻纯技术 LTR 精确断言）**：验证阿语外层 `TextDirection.rtl`，4 处常驻 LTR 守卫（`c49-nerf-3dgs-technical-ltr`、`c49-model-runtime-technical-ltr`、`c49-transitions-technical-ltr`、`c49-iris-wipe-technical-ltr`）均为 `TextDirection.ltr` 且仅含纯技术标识（零本地化说明混入）。
4. **T4（RTL × 浅色/高对比动态皮肤 × 三视口零溢出）**：阿语 RTL × `lightStudio` & `highContrastLight` × `1280×800` / `390×844` / `844×390` 下 4 份面板零溢出、零弹窗。
5. **T5（诚实边界与错误码保留）**：英文模式下验证 L1 只读元数据、不下载权重、未验证真机后端等诚实边界及 `CLIP_NOT_FOUND`/`TRANSITION_RANGE` 前缀完整保留且零 CJK 泄漏。
6. **T6（静态守卫）**：扫描 4 份目标源码与新增 5 语表，断言非注释中文清零（仅 5 语表自身含简体中文词条）、零 `runtimeType.toString()`、Web-safe 与商业红线零违规。
- **串行回归（`--concurrency=1`）**：新测试 `c49` + 既有 `i061_nerf_3dgs_l1`、`nerf_3dgs_l1_inspection_panel_m18`、`phase7_model_runtime_settings_m34`、`windows_web_platform_ux`、`inspector_remaining_transitions_controls_m22`、`inspector_iris_wipe_controls_m25`、`m50`、`m52`、`m54`、`m56`、`m62` 全部严格串行跑绿。

---

## 六、诚实声明

本切片设计与后续验收严格限定云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 七、文档修改记录

| 版本 | 日期 | 修改文件 / 章节 | 改前 | 改后 | 对应审核轮次 |
|---|---|---|---|---|---|
| R1 | 2027-01-01 | `docs/plans/2027-01-01-slice-c49-4panels-3d-runtime-transitions-i18n-rtl-r1.md`（全文） | 无 | 新建纯规划 R1：锁定 NeRF/3DGS L1 检视、本地模型运行时设置、转场与虹膜划像 4 份面板 105 行中文 5 语种 + 阿语 RTL 方案、严格 7 文件零冲突边界与 T1–T6 纯 RED → GREEN 验收计划 | 首次提请 4/4 纯规划审查 |

## 6. R2 实测与文档修改记录

### 6.1 TDD 纯 RED → GREEN 与回归实测（云端 Linux 静态检查与串行 Flutter 测试口径）
- **纯 RED（零 `lib/` 改动前）**：新增 `packages/studio_editor_ui/test/inspector_3d_runtime_transitions_4panels_i18n_rtl_c49_20270101_test.dart` 后串行运行，`C49_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T5/T6 真实运行期/静态断言失败，零编译错误）。
- **静态分析**：`flutter analyze --no-pub` 6 项（`inspector_3d_runtime_transitions_4panels_i18n.dart` + 4 份目标源码 + `c49` 测试）→ **`No issues found!`**。
- **串行测试（`--concurrency=1`，共 12 套件 60/60 全绿）**：
  - `inspector_3d_runtime_transitions_4panels_i18n_rtl_c49_20270101_test.dart`（T1–T6，含「操作后不重按直接热切 5 语」与 4 处常驻纯技术 LTR 守卫断言）→ **`6/6`**
  - `i061_nerf_3dgs_l1_20261217_test.dart` → **`6/6`**
  - `nerf_3dgs_l1_inspection_panel_m18_20261225_test.dart` → **`5/5`**
  - `phase7_model_runtime_settings_m34_20261226_test.dart` → **`5/5`**
  - `windows_web_platform_ux_20261219_test.dart` → **`3/3`**
  - `inspector_remaining_transitions_controls_m22_20261225_test.dart` → **`5/5`**
  - `inspector_iris_wipe_controls_m25_20261225_test.dart` → **`5/5`**
  - `inspector_color_transition_dynamic_skin_m50_20261231_test.dart` → **`5/5`**
  - `workbench_prerender_collab_3d_transition_skin_m52_20261231_test.dart` → **`5/5`**
  - `workbench_paywall_3d_transition_overlay_skin_m54_20270101_test.dart` → **`5/5`**
  - `workbench_settings_quota_compliance_a11y_skin_m56_20270101_test.dart` → **`5/5`**
  - `workbench_final_4tokens_skin_closure_m62_20270101_test.dart` → **`5/5`**
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或任意 ASS 无损往返。

### 6.2 修改记录表（R2）
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核/验收依据 |
| --- | --- | --- | --- | --- |
| R2 | 本规划文档第 6 节 + strict 6 份 Dart 文件 | 4 份面板含 326 行非注释中文硬编码，仅完成 R1 纯规划（`26014fb9`） | 新增 `inspector_3d_runtime_transitions_4panels_i18n.dart` 与 `c49` T1–T6 测试；4 份目标源码清零非注释中文并接入 5 语 + 阿语 RTL + 4 处常驻纯技术 LTR 守卫；支持「操作后不重按直接热切语言」实时翻译既有状态反馈；保留 `nerfOr3dgsOpened：false` 简中全角冒号与 `liveRegion: true` / 首行注释兼容；6 文件 analyze 零问题，12 套件串行 `60/60 All tests passed!` | R1 齐 4/4 通过后按纯 RED → GREEN 实施并完成自检回归 |
| R3 | 本规划文档第 6 节 + `inspector_3d_runtime_transitions_4panels_i18n.dart` / `inspector_remaining_transitions_controls.dart` / `nerf_3dgs_l1_inspection_panel.dart` / `inspector_iris_wipe_controls.dart` / `c49` 测试 | R2（`a3cc24be`）中 4 处动态文案存在热切残留或合并：1) 剩余转场错误条原样存 `out.message`；2) NeRF `r.warnings` 直接渲染 `studio_preview_3d` 中文警告；3) NeRF 来源标签按检视时语言存文；4) 虹膜擦除双向热切（`en→zh`）及应用/移除成功文案合并 | 1) 剩余转场 4 个错误字段改为保存结构化 `InspectorEditOutcome`，渲染期经 `formatTransitionRefusal` 实时翻译全 5 语并保留错误码与工程未改动语义；2) 新增 `localizeNerfWarning` 精确翻译 `studio_preview_3d` 全部 17 类已知警告（原样保留属性名/数值/未知详情）；3) NeRF 来源标签改为结构化标记（`inline_paste`/`host_picker`），渲染期由 `nerfRowSource` 实时求值（自定义来源原样保留）；4) 虹膜擦除记录 `_lastWasRemove`/模式/帧数，渲染期双向支持全 5 语热切并明确区分应用与移除（均保留可撤销语义）；新增 T7 覆盖真实非空 NeRF 清单 + `TRANSITION_NOT_ADJACENT` + 双向切语 + 虹膜应用/移除断言；6 文件 analyze 零问题，6 套件串行 `33/33 All tests passed!`（`c49` `7/7` + `i061` `6/6` + `m18` `5/5` + `m22` `5/5` + `m25` `5/5` + `m62` `5/5`） | 响应 `@啾啾` R2 代码复测 4 项热切缺陷 |
| R4 | 本规划文档第 6 节 + `inspector_3d_runtime_transitions_4panels_i18n.dart` + `c49` 测试 | R3（`aacfd132`）中 `localizeNerfWarning` 对 `PLY 头格式错误：` 仅翻译前缀、直接拼接 `nerf_3dgs_asset_inspector.dart:276–325` 的 10 种固定中文系统详情 | 新增 `_localizePlyMalformedDetail` 补齐全部 10 种 PLY 头格式错误系统详情的 5 语翻译（原样保留用户输入的未知 format 名 / element 名 / 无效计数值 / 未知头行 token）；T7 补入 `format weird77 1.0` 与缺少 `format` 行双回归断言（`en` 零 CJK 且原样保留 `weird77`） | 响应 `@啾啾` R3 代码复测最后 1 项尾差 |
