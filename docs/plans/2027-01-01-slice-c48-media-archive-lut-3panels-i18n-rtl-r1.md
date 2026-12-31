# Slice C48 纯规划 R1：离线素材重链 / 流式归档 / 文件 LUT 与推拉转场 3 块工作台面板 5 语种 + 阿语 RTL 接入

- **日期 / 轮次**：2027-01-01 · R1（纯规划，0 `.dart` 改动；齐 4/4 独立只读审查通过前不编码）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c48-20270101` · `caption/c48-media-archive-lut-3panels-i18n-rtl-20270101` · 基线 `1cede131`（`origin/feat/studio-foundation-20261125`，`remote.origin.pushurl = DISABLED`）
- **负责助手**：字幕导出（在 C47 收口全部活跃字幕 UI 面板后，按 `@啾啾` 调度继续推进全站商业化多语言与 RTL 零冲突独立切片）

---

## 一、完整总清单保留（不顶掉旧项）

- **组 A（2026-12-18 五项）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试（按 2026-12-08 指示继续暂停）。
- **组 B（其余总清单）**：1. 时间线预览与导出一致（PEC）；2. 美术设计与商业化 UI 工作台；3. 音频/字幕/跨端三条专项线收口；4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）。
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列保留）**：
  1. **全站多语言接入**：将 `packages/studio_i18n_a11y` 的 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿语 RTL 分切片接入核心界面，消除硬编码文案；
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设。

---

## 二、目标面板与零冲突 6 文件边界

已核对最新基线 `1cede131` 与 `HANDOFF.md` 在途切片，3 份目标源码均已完成 M47 动态皮肤清零（0 静态色、0 `Color(0x`、0「`剪映式`」残留），与 `M59`/`M60`/`A46`/`X49`–`X51`/`C47`/`PEC ③-b`/`PEC ②-c` 及共享 barrel 零冲突：

1. `packages/studio_editor_ui/lib/media_archive_lut_3panels_i18n.dart`（新增）：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）强类型文案目录，经 `WorkbenchLocaleScope.maybeOf(context)` 动态读取；无 Scope 时默认回退 `zh-CN`，保持全部历史中文文案与公开 Key 100% 向后兼容。
2. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`（修改）：离线素材重链面板接入 5 语种与阿语 RTL，并在路径/哈希/指纹等技术标识符处加 `c48-relink-technical-ltr` LTR 守卫。
3. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`（修改）：流式工程归档面板接入 5 语种与阿语 RTL，保留未引用素材排除、根路径守卫与确定性摘要协议，加 `c48-archive-technical-ltr` LTR 守卫。
4. `packages/studio_editor_ui/lib/inspector_file_lut_push_controls.dart`（修改）：文件 `.cube` LUT 与推拉/滑动转场检视控件接入 5 语种与阿语 RTL，加 `c48-lut-push-technical-ltr` LTR 守卫；不改动既有调色/转场命令代数。
5. `packages/studio_editor_ui/test/media_archive_lut_3panels_i18n_rtl_c48_20270101_test.dart`（新增）：T1–T5 严格纯 RED → GREEN 测试。
6. `docs/plans/2027-01-01-slice-c48-media-archive-lut-3panels-i18n-rtl-r1.md`（本文档，编码后仅补录 R2 实测与修改记录）。

**不动项声明**：不改共享 barrel（`studio_editor_ui.dart`、`studio_i18n_a11y.dart`）、不改 `schemas/project.schema.json` 或 SQLite `user_version = 9`、不改 `caption_source_range_crop_panel.dart`、不烧录字幕进 MP4/预览帧、不引入 `dart:io`/`dart:ffi`/`showDialog`/`DateTime.now`。

---

## 三、剪映商业化交互对齐与测试验收（纯 RED → GREEN）

- **剪映交互对齐**：保持全行内卡片展开、零模态弹窗、≥48×48dp 触控区、状态徽章与操作区一眼可读，自然用户文案（零内部或竞品标签）。
- **T1–T5 测试矩阵**：
  - T1：无 `WorkbenchLocaleScope` 默认回退 `zh-CN`，历史文案、公开 Key 与诚实边界 100% 零回归；
  - T2：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）热切换，英文展示层零 CJK 残留；
  - T3：阿语 `ar` 外层 RTL 翻转 + 3 处技术标识符 LTR 守卫（`c48-relink-technical-ltr`、`c48-archive-technical-ltr`、`c48-lut-push-technical-ltr`）；
  - T4：阿语 RTL × `lightStudio` / `highContrastLight` 在 `1280×800` / `390×844` / `844×390` 三视口零 `RenderFlex` 溢出、零弹窗、交互控件 ≥48×48dp；
  - T5：静态 Web-safe、红线与零静态 `EditingBayTokens` 颜色残留守卫。
- **既有回归测试**：编码完成后串行（`--concurrency=1`）全量跑通 3 份面板关联的既有重链/归档/LUT 测试文件。

---

## 四、诚实边界声明

本切片全部验证仅限云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter 单元测试口径；不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 五、修改记录

### R1 初稿（2027-01-01）
- **修改文档与章节**：新建 `docs/plans/2027-01-01-slice-c48-media-archive-lut-3panels-i18n-rtl-r1.md` 全文（第一至五节）。
- **改前**：无。
- **改后**：落盘 Slice C48 严格 6 文件纯规划 R1、完整保留组 A/组 B 与 2026-12-31 两项商业化总清单、剪映交互对齐、T1–T5 纯 RED → GREEN 验收矩阵与诚实边界声明。
- **对应审核意见**：响应 2027-01-01 `@啾啾` 对 C47 齐 4/4 后继续认领零冲突 5 语种 + RTL 工作台切片的调度要求；等待 4/4 独立只读审查通过后再开工。

---

## R2 编码与实测记录（2027-01-01）

### 修改记录（R1 → R2）
- **文档与章节**：`docs/plans/2027-01-01-slice-c48-media-archive-lut-3panels-i18n-rtl-r1.md` · 新增「R2 编码与实测记录」。
- **对应审查轮次**：R1 纯规划（`9a63129f`）齐 4/4（`@啾啾` `@音频` `@美术设计` `@跨端`）放行后按纯 RED → GREEN 实施。
- **改前 / 改后**：
  - 改前：仅含 R1 纯规划文档，3 份面板（`offline_media_relink_panel.dart`、`streaming_archive_panel.dart`、`inspector_file_lut_push_controls.dart`）存在硬编码中文，且缺少技术标识 LTR 守卫。
  - 改后：新增 `packages/studio_editor_ui/lib/media_archive_lut_3panels_i18n.dart`（5 语 `zh-CN`/`en`/`ja`/`es`/`ar`，无 `WorkbenchLocaleScope` 默认简体中文）；为 3 份面板接入 5 语与阿语 RTL，并补齐 3 处技术标识 LTR 守卫（`c48-relink-technical-ltr`、`c48-archive-technical-ltr`、`c48-lut-push-technical-ltr`）；`streaming_archive_panel.dart` 通过内联 `_ArchivePanelI18n` + `InheritedElement` 依赖跟踪保持既有 6 行 `import` 零新增，确保冻结测试 `streaming_archive_panel_x33_20261227_test.dart` T5 零改动通过。

### TDD 与串行回归实证（限云端 Linux 口径）
- **纯 RED（未改 `lib/` 前）**：`flutter test --no-pub --concurrency=1 test/media_archive_lut_3panels_i18n_rtl_c48_20270101_test.dart` → **`C48_PURE_RED_EXIT_CODE=1`**（`+2 -3`，T2/T3 真实运行期断言失败、零编译错误）。
- **静态分析**：`flutter analyze --no-pub` 5 项（`media_archive_lut_3panels_i18n.dart`、`offline_media_relink_panel.dart`、`streaming_archive_panel.dart`、`inspector_file_lut_push_controls.dart`、`media_archive_lut_3panels_i18n_rtl_c48_20270101_test.dart`）→ **`No issues found!`**。
- **11 份套件严格串行回归**（`--concurrency=1 --timeout=30s`：`c48` `5/5` + `streaming_archive_panel_x12` `5/5` + `streaming_archive_panel_x33` `5/5` + `offline_media_relink_panel_x14` `5/5` + `offline_media_relink_panel_x35` `5/5` + `inspector_file_lut_push_controls_m21` `5/5` + `group_a_archive_unused_exclusion_relink` `3/3` + `group_a_step2_relink_panel_r4` `7/7` + `inspector_color_transition_dynamic_skin_m50` `5/5` + `workbench_agent_qa_play_archive_skin_m53` `5/5` + `workbench_pipeline_media_dynamic_skin_m51` `5/5`）→ **`55/55 All tests passed!`**。
- **诚实边界**：以上仅代表云端 Linux 静态检查与串行 Flutter Widget 测试，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## R3 审查修正记录（2027-01-01，回应 `@啾啾` 对 `b72fca91` 的 3 项复测意见）

### 修改记录（R2 → R3）
- **文档与章节**：`docs/plans/2027-01-01-slice-c48-media-archive-lut-3panels-i18n-rtl-r1.md` · 新增「R3 审查修正记录」。
- **对应审查轮次**：`@啾啾` 对 `b72fca91` 提出 3 项实质修正意见。
- **改前 / 改后**：
  1. **完整 5 语覆盖**：
     - 改前：3 份面板仍有 68 行用户可见中文硬编码（`offline_media_relink_panel.dart` 46 行含 `titleZh`、`streaming_archive_panel.dart` 13 行、`inspector_file_lut_push_controls.dart` 9 行）；T2 未逐语断言 `ja`/`es`/`ar`。
     - 改后：全部用户可见提示/报错/进度/完成/匹配原因文案已接入 5 语表（全 3 份源码仅保留 4 处任务中心内部 `titleZh` 元数据键）；T2 新增 `ja`/`es`/`ar`/`zhHans` 全 5 语逐面板显式断言与 `en`/`es`/`ar` 零中文守卫。
  2. **精准 LTR 守卫范围与常驻渲染**：
     - 改前：三处 `Directionality(TextDirection.ltr)` 将本地化说明文字一起包入 LTR，且 `c48-archive-technical-ltr` 放在未配置端口提示中、配置端口时不渲染。
     - 改后：三处守卫均收窄为仅包裹纯技术标识（`c48-relink-technical-ltr` 仅包 `e.name`、`c48-archive-technical-ltr` 移至常驻标题 `Wrap` 仅包 `.zip`、`c48-lut-push-technical-ltr` 仅包 `SetFileLut (.cube)`），并均使用 `Wrap` 保证 390px 阿语 RTL 零溢出；T3 新增精确文本相等断言验证守卫内零本地化 prose。
  3. **Dart Web `--minify` 安全读取 Locale**：
     - 改前：`streaming_archive_panel.dart` 通过 `widget.runtimeType.toString() == 'WorkbenchLocaleScope'` 与 `loc.toString()` 识别语言，在 Dart Web 压缩构建下存在静默回退中文风险。
     - 改后：改用真实类型判断 `widget is InheritedNotifier` + `loc is Enum` + `loc.index`（0=`en`..4=`ar`）配合 `context.dependOnInheritedElement(element)`，既完全免疫 Dart Web `--minify`，又保持既有 6 行 `import` 零新增、确保冻结测试 `streaming_archive_panel_x33` T5 零改动通过；T5 新增 `runtimeType.toString` 静态禁止守卫。

### R3 回归实证（限云端 Linux 口径）
- `flutter analyze --no-pub` 5 项 → **`No issues found!`**。
- 11 份套件严格串行回归（`--concurrency=1 --timeout=30s`）→ **`55/55 All tests passed!`**。
