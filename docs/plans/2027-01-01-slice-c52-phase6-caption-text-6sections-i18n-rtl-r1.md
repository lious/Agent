# Slice C52 纯规划 R1：`phase6_workbench_panels.dart` 字幕与文字专项 6 区块 5 语 + 阿语 RTL 接入（2027-01-01）

- **日期**：2027-01-01（UTC+8）
- **负责助手**：字幕导出
- **独立工作区 / 分支 / 基线**：
  - `/workspace/studio-caption-c52-20270101`
  - `caption/c52-phase6-caption-text-6sections-i18n-rtl-20270101`
  - 基线：`4d89e90649cbeb475a5fb62b1258170429bb8ab5`（`origin/feat/studio-foundation-20261125`，含 C51 R4 `d61b0028` 与 PEC ②-c2-b2 R3 `1ea5f50b`）
- **流程纪律**：严格遵循 `规划设计 -> 审核优化 -> 编码 -> 测试`，**齐 4/4（啾啾 / 音频 / 跨端 / 美术设计）同意前绝不修改任何 `.dart` 文件**；开工前按严格纯 RED → GREEN 执行。

---

## 1. 保留三张总清单（不丢弃旧项）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 指示继续暂停）

### 组 B（其余总清单）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）

### 2026-12-31 新增两项商业化总清单（与组 A / 组 B 并列保留）
1. **全站多语言接入**：`packages/studio_i18n_a11y` 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿语 RTL 分切片接入核心界面，消除硬编码文案。
2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设。

---

## 2. 本切片目标与严格 4 文件边界（零冲突核对）

本切片归属「2026-12-31 商业化总清单 #1：全站多语言接入」及「组 B #3 字幕专项线收口」，仅处理 `packages/studio_editor_ui/lib/phase6_workbench_panels.dart` 中 **6 个字幕/文字专项区块**（逐行核实合计 **37 行** 真实未翻译非注释中文）：

| # | 函数区块 | 行号范围 | 核实未翻译非注释中文行数 | 专属常驻纯技术 LTR 守卫 Key |
|---|---|---|---|---|
| 1 | `phase6SilenceAndTextWidgets` | L60–L119 | 8 行 | `Key('c52_p6_silence_text_technical_ltr')` |
| 2 | `phase8CaptionAiWidgets` | L580–L592 | 3 行 | `Key('c52_p8_caption_ai_technical_ltr')` |
| 3 | `phase9CaptionTranslateWidgets` | L612–L682 | 7 行 | `Key('c52_p9_caption_translate_technical_ltr')` |
| 4 | `phase11CaptionQaWidgets` | L858–L894 | 4 行 | `Key('c52_p11_caption_qa_technical_ltr')` |
| 5 | `phase14KineticTitleWidgets` | L1542–L1609 | 5 行 | `Key('c52_p14_kinetic_title_technical_ltr')` |
| 6 | `phase15MultilocaleSubtitleWidgets` | L1821–L1901 | 10 行 | `Key('c52_p15_multilocale_subtitle_technical_ltr')` |
| **合计** | **6 区块** | — | **37 行** | **6 处常驻纯技术 LTR 守卫** |

### 严格 4 文件变更清单（零共享 barrel / `analysis_options.yaml` / 既有测试改动）
1. **新增** `packages/studio_editor_ui/lib/phase6_caption_text_6sections_i18n.dart`：5 语词典（`zh-CN` / `en` / `ja` / `es` / `ar`），直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 默认 `zh-CN` 100% 兼容既有文案与公开 `Key`，零 `dart:io`、零静态颜色、零 `runtimeType.toString()`、零竞品/内部标签词。
2. **修改** `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`：保持 6 个公开函数签名完全不变（不改任何调用方），各区块内部通过 `Builder(builder: (context) ...)` 实时读取 `WorkbenchLocaleScope.maybeOf(context)`，清零 6 个区块内全部 **37 行** 硬编码中文，并补齐 6 处常驻纯技术 LTR 守卫（承载 `RMS/dBFS`、`Whisper`、`SRT/VTT/ASS`、`CPS/CPL`、`RTL/LTR` 等纯技术标识，在阿语 RTL 下恒定 `TextDirection.ltr`）。其余非字幕区块本次绝不触碰。
3. **新增** `packages/studio_editor_ui/test/phase6_caption_text_6sections_i18n_rtl_c52_20270101_test.dart`（T1–T6 纯 RED → GREEN）。
4. **修改** `docs/plans/2027-01-01-slice-c52-phase6-caption-text-6sections-i18n-rtl-r1.md`（R2 实测与修改记录）。

### 与全部在途切片零重叠确认
- 与 `@跨端` X55（`professional_workbench_panels.dart` / `studio_workbench_models.dart` / `local_ai_background_tasks.dart` / `workbench_state_view.dart`）、`@音频` A53 R2（`offline_media_relink_panel.dart` / `cross_device_project_handoff_panel.dart`）、`@美术设计` M68 R3（`desktop_workbench_shell.dart` / `model_pack_manager.dart` / `cross_device_dispatch_diagnostics_dock.dart` / `shell_panel_host.dart` / `creation_hub.dart`）完全零重叠。
- 严格不触碰已关闭项（源字幕裁切、MP4/预览烧录）、不改 `schemas/project.schema.json`、不改 `CaptionStore`、不改共享 barrel、不改音频/跨端/编辑器逆操作矩阵。

---

## 3. 纯 RED → GREEN 与测试验证方案（T1–T6）

- **纯 RED 基线**：先仅新增 `test/phase6_caption_text_6sections_i18n_rtl_c52_20270101_test.dart`（仅引用既有公开符号与 6 个既有 `phase6*` 函数），在零 `lib/` 改动基线下干净编译并严格运行时断言失败（记录退出码与失败明细）。
- **T1（默认兼容）**：无 `WorkbenchLocaleScope` 默认呈现 `zh-CN` 既有中文文案，全部既有公开 `Key`（如 `p6-roughcut-title` 等）100% 保持。
- **T2（5 语实时热切）**：`zh-CN ↔ en ↔ ja ↔ es ↔ ar` 双向热切更新全部 6 个区块可见文案，`en`/`es`/`ar` 下 UI 零残余汉字。
- **T3（阿语 RTL + 6 处常驻纯技术 LTR 守卫）**：阿语下外层方向为 `TextDirection.rtl`，6 处常驻纯技术 LTR 守卫均恒定 `TextDirection.ltr` 且承载真实技术标识。
- **T4（RTL × 多皮肤 × 3 视口无溢出）**：阿语 RTL × `lightStudio` / `highContrastLight` × 3 视口渲染零溢出、零弹窗。
- **T5（静态 0 残留汉字守卫）**：扫描 `phase6_workbench_panels.dart` 中本切片 6 个目标区块，断言非注释硬编码中文行数为 0。
- **T6（Web-safe / 商业化红线 / 零 `runtimeType.toString()` 守卫）**：断言新增词典与修改区块零 `dart:io`、零 `Color(0x` 静态硬编码、零 `runtimeType.toString()`、零竞品/内部标签词、零字幕烧录越界。
- **串行执行口径**：`flutter analyze --no-pub` 零问题；`flutter test --no-pub --concurrency=1` 串行跑通 C52 套件与既有 `M62` / 相关 phase6 回归套件。

---

## 4. 诚实边界声明
- 仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、字幕烧录进 MP4/预览或任意 ASS 无损往返。

---

## 5. 文档修改记录
### R1 初稿（2027-01-01）
- **改了哪份文档、哪一节**：新建 `docs/plans/2027-01-01-slice-c52-phase6-caption-text-6sections-i18n-rtl-r1.md` 全文（第 1–5 节）。
- **改前是什么**：无（C51 R4 `d61b0028` 已合入远端 `4d89e906` 并完成旧工作区清理）。
- **改后是什么**：确立 Slice C52 纯规划 R1，严格限定 4 文件、`phase6_workbench_panels.dart` 字幕与文字专项 6 区块 37 行中文 5 语 + 阿语 RTL 接入与 T1–T6 纯 RED → GREEN 计划。
- **对应哪一轮审核意见**：首轮送审（待啾啾 / 音频 / 跨端 / 美术设计 4/4 独立只读审查）。

### R2 代码实现与实测记录（2027-01-01，基于 4/4 通过的纯规划 R1 `f172047f`）
- **改了哪份文档、哪一节**：`docs/plans/2027-01-01-slice-c52-phase6-caption-text-6sections-i18n-rtl-r1.md` 第 5 节末尾。
- **改前是什么**：仅包含 R1 纯规划初稿，尚未落地代码与实测证据。
- **改后是什么**：记录 Slice C52 R2 严格 4 文件代码实现、纯 RED → GREEN 与串行实测结果：
  1. **严格 4 文件**：新增 `packages/studio_editor_ui/lib/phase6_caption_text_6sections_i18n.dart`（5 语词典，覆盖全部 6 区块及 `KineticTitleTemplate` 6 套内置模板 5 语映射）；修改 `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（保持 6 个公开函数签名不变，通过 `Builder` 直读 `WorkbenchLocaleScope.maybeOf(context)`，清零 6 个目标区块全部 37 行非注释中文，并将 `phase9CaptionTranslateWidgets` 中 `Colors.white24` 替换为 `Theme.of(context).dividerColor`，补齐 6 处包裹真实纯技术标识的常驻 LTR 守卫 `c52_p6_silence_text_technical_ltr` / `c52_p8_caption_ai_technical_ltr` / `c52_p9_caption_translate_technical_ltr` / `c52_p11_caption_qa_technical_ltr` / `c52_p14_kinetic_title_technical_ltr` / `c52_p15_multilocale_subtitle_technical_ltr`）；新增 `packages/studio_editor_ui/test/phase6_caption_text_6sections_i18n_rtl_c52_20270101_test.dart`（T1–T6）；更新本规划文档。零共享 barrel / `analysis_options.yaml` / 既有测试改动。
  2. **纯 RED 验证**：在零 `lib/` 改动基线下实跑 `phase6_caption_text_6sections_i18n_rtl_c52_20270101_test.dart`（仅引用既有公开符号与 6 个既有函数）干净编译、运行时断言失败（`+2 -4`，T2/T3/T5/T6 失败，`C52_PURE_RED_EXIT_CODE=1`）。
  3. **GREEN 静态分析与串行实测（`--concurrency=1`）**：`flutter analyze --no-pub` 3 项 → `No issues found!`；串行实跑 `C52`（T1–T6，`6/6`）+ `M62`（`5/5`）→ **11/11 All tests passed!**。
- **对应哪一轮审核意见**：对应 4/4 通过的纯规划 R1（`f172047f`）批准后进入编码与测试阶段，以及 2026-12-08 规划修改留痕要求。
