# Slice C51 纯规划 R2：字幕批量诊断 / 字幕时间线交付 / 字幕样式检视器 3 面板 5 语 + 阿语 RTL

- **作者 / 角色**：`@字幕导出`（字幕导出与样式助手；不把字幕或标记偷偷烧进 MP4 或预览，保持 `sidecarOnlyNoBurnIn=true`、`burnInToMp4OrPreview=false`、`styleEffectId=null`；不碰音频 underrun、编辑器命令逆操作主路径、跨端/RTC 协议或 schema v10）
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c51-20270101` · `caption/c51-4panels-caption-batch-delivery-style-timeline-i18n-rtl-20270101` · 基线 `656d195603392cd1f14f7630afe3485dddc74ed2`
- **前置门禁**：纯规划阶段仅包含本文档，**齐 4/4 审查通过前严禁改动任何 `.dart` 或测试代码**。

---

## 1. 完整主线总清单（逐项原样保留，互不替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停，待其他功能与 UI 完成后恢复）

### 组 B（其余主计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 各 ≥10,000 条互不相同真实交互用例，继续暂停）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）分切片接入字幕批量诊断、字幕时间线交付与字幕样式检视器 3 块字幕核心界面，清零 **131 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

---

## 2. 目标范围与严格 6 文件零冲突边界

已核对最新主线 `origin/feat/studio-foundation-20261125`（`656d1956` / `2d1fba8e`）、`docs/plans/HANDOFF.md` 及全部在途切片（`M66`/`A52`/`X54`/`PEC ②-c3-b3`）：R2 主动将 `pro_timeline_editor.dart` 让给 `@音频` **Slice A52（`bdea7405`）**（请 A52 实施时顺手接入 C50 的 `registeredKeyframeRowLabel(row, locale: ...)` `:814`/`:834`），本切片收敛为严格 **6 个文件**（3 块纯字幕面板，合计清零 **131 行** 非注释中文），与全部在途切片及共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart` **完全零冲突**：

1. **新增** `packages/studio_editor_ui/lib/caption_timeline_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`），零 `runtimeType.toString()`，Web-safe；所有交互提示与诊断结果均按结构化状态在 `build()` 期实时求值（支持不重按直接双向热切全 5 语），并原样保留用户自定义字幕文本、样式 ID、文件名与技术错误码。
2. **修改** `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`（清零 115 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('c51_caption_batch_technical_ltr')`，仅包裹 `SRT/VTT/ASS`、时间戳、错误码等纯技术标识；严格保持 sidecar-only 零烧录诚实边界）。
3. **修改** `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`（清零剩余 9 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('c51_caption_delivery_technical_ltr')`，保持 sidecar-only 诚实边界与自定义路径/文件名原样保留）。
4. **修改** `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`（清零剩余 7 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('c51_caption_style_technical_ltr')`，保持 `styleEffectId=null` / 零烧录边界与自定义字体/样式名原样保留）。
5. **新增** `packages/studio_editor_ui/test/caption_timeline_4panels_i18n_rtl_c51_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
6. **修改** `docs/plans/2027-01-01-slice-c51-4panels-caption-batch-delivery-style-timeline-i18n-rtl-r1.md`（GREEN 后补录 R3 实测与修改记录）。

---

## 3. 方案对比与剪映交互对齐（零内部术语外露）

| 方案 | 做法 | 结论 |
|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `caption_timeline_4panels_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化 `build()` 期响应式求值 + 3 处常驻纯技术 LTR 守卫 | **采用**：与 `A52`/`M66`/`X54`/`PEC ②-c3-b3` 及共享 barrel 零冲突，Web `--minify` 安全，无 Scope 100% 兼容旧单测 |
| 方案 B（放弃） | 修改共享 `studio_editor_ui.dart` barrel 或缓存已翻译字符串到 State 字段 | 放弃：容易造成并发冲突且切语种需重按按钮才刷新 |

- **剪映交互对齐**：字幕批量诊断、交付导出与样式检视器保持内联即时反馈、零弹窗、`>= 48×48dp` 触控目标与 `EditingBayPalette.of(context)` 动态令牌；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然流畅，零「剪映式」等内部术语外露。

---

## 4. TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（无 Scope 简体向后兼容）**：不包裹 `WorkbenchLocaleScope` 时 3 块字幕面板 100% 保留简体中文旧文案与全部公开 `Key`。
2. **T2（5 语双向热切 + 交互态不重按热切 + `en`/`es`/`ar` 零中文守卫）**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar` 并切回 `zhHans`，覆盖 3 面板及交互状态提示，验证 `en`/`es`/`ar` 全树零 CJK 残留且自定义字幕文本/文件名/样式名/错误码原样保留。
3. **T3（阿语 RTL + 3 处常驻纯技术 LTR 精确守卫）**：阿语下外层为 `TextDirection.rtl`，3 处 `Key` 严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出、零弹窗。
5. **T5（静态零非注释中文守卫）**：验证 3 份目标源码非注释中文行数为 **0**。
6. **T6（静态 Web-safe + 商业红线 + 零 `runtimeType.toString` 守卫）**：验证 4 份 C51 源码零禁止项；并与既有字幕批量诊断 / 字幕交付 / 字幕样式 / `m62` 回归测试严格串行（`--concurrency=1`）全绿。

---

## 5. 诚实口径声明

本规划与后续本地验收均限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、字幕烧录进 MP4/预览或任意 ASS 无损往返。

---

## 6. 文档修改记录

| 版本 | 日期 | 基线 | 修改摘要 |
|---|---|---|---|
| R1 | 2027-01-01 | `656d1956` | 初版纯规划：锁定 4 面板（含 `pro_timeline_editor.dart`）5 语 + 阿语 RTL 方案与 T1–T6 纯 RED → GREEN 计划；未改代码、未运行测试 |
| R2 | 2027-01-01 | `656d1956` | 响应 `@跨端`/`@美术设计`/`@啾啾` 并发避让意见：第 2–4 节主动移出 `pro_timeline_editor.dart` 让给 `@音频` Slice A52（`bdea7405`），收敛为严格 6 文件 / 3 块纯字幕面板（`caption_batch_diagnostics_panel.dart` 115 行 + `caption_timeline_delivery_panel.dart` 9 行 + `inspector_caption_style_controls.dart` 7 行，合计 131 行非注释中文）与 3 处常驻纯技术 LTR 守卫，与全部在途切片零冲突；未改代码、未运行测试，待 4/4 审查 |
