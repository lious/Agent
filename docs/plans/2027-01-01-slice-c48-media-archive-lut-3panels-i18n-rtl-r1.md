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
