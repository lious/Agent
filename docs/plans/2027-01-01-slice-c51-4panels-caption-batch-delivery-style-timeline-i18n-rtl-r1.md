# Slice C51 纯规划 R3：字幕批量诊断 / 专业时间线 2 面板 5 语 + 阿语 RTL（含 C50 关键帧行接入与右键菜单稳定 ID 改造）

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
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）分切片接入字幕批量诊断面板与专业时间线 2 块尚未接入 5 语的核心界面，合计清零 **154 行** 界面/诊断/状态硬编码中文，并一次性完成 C50 `registeredKeyframeRowLabel` 在专业时间线的调用侧接入与右键菜单稳定动作 ID 改造。
2. **多皮肤动态令牌系统**：保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

---

## 2. 目标范围与严格 5 文件零冲突边界

已核对最新主线 `origin/feat/studio-foundation-20261125`（`9ac0f08d`）、`docs/plans/HANDOFF.md` 及 `@啾啾` 最终仲裁（`pro_timeline_editor.dart` 唯一归属 `@字幕导出` Slice C51）：
- **移出已有翻译表覆盖的 2 个文件**：`caption_timeline_delivery_panel.dart`（已于 C45 接入 `caption_qa_timeline_i18n.dart` 与 `c45-delivery-technical-ltr`，剩余为枚举默认标签/回退文案及新建字幕默认文本 `'新字幕 $newId'`）与 `inspector_caption_style_controls.dart`（已通过 `strings.outlineLabel` 覆盖），不再重复改造，亦不把新建字幕默认内容误标为中文清零。
- **收敛为严格 5 个文件（2 块真正未 5 语化的核心面板，合计 154 行非注释中文，与 `A52`/`M67`/`X54`/`PEC ②-c3-b3` 及共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart` 完全零冲突）**：

1. **新增** `packages/studio_editor_ui/lib/caption_batch_pro_timeline_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`），零 `runtimeType.toString()`，Web-safe；全部交互提示与诊断结果均以结构化状态保存并于 `build()` 期实时求值（支持不重按直接双向热切全 5 语），并原样保留用户自定义字幕文本、片段标签、样式 ID、文件名与技术错误码。
2. **修改** `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`：
   - 将全部 115 行非注释界面/按钮/筛选/诊断/状态中文接入 `caption_batch_pro_timeline_i18n.dart`，交互状态改为结构化状态在 `build()` 期实时求值；
   - 明确区分界面文案与默认新建字幕内容（纯函数 `planInsertCaptionAtPlayhead` 保持向后兼容默认参数语义，组件调用侧按当前 `locale` 传入本地化默认新字幕文本，不误伤用户自定义字幕内容）；
   - 新增常驻纯技术 LTR 守卫 `Key('c51_caption_batch_technical_ltr')`（仅包裹 `SRT/VTT/ASS`、时间戳、错误码等纯技术标识），严格保持 sidecar-only 零烧录诚实边界。
3. **修改** `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：
   - 清零全部 39 行非注释中文（工具栏按钮、磁吸/关键帧行开关、加轨按钮、撤销/重做、空关键帧提示、同步锁 Tooltip、切点、未生成 PCM 波形、片段静音/波形进度/真实抽取帧/参考帧瓦片、离线徽章等）；
   - 接入 C50 `registeredKeyframeRowLabel(row, locale: locale)`，同步覆盖 `:814` 关键帧行无障碍标签、`:834` 关键帧行可见文本，以及 `:876` 关键帧点 Tooltip 与 `:880` 关键帧点无障碍标签（同时 5 语化其中的 `值`/`秒`/`形状` 文案）；
   - 重构 `:1430–1454` 右键菜单：将 `PopupMenuItem` 的 `value` 从中文字符串改为稳定动作 ID（`split` / `duplicate` / `mute` / `lift_delete` / `extract_delete` / `gain_up_3db` / `gain_down_3db`），`switch` 按稳定 ID 分发，展示文本按当前 `locale` 5 语渲染；
   - 新增常驻纯技术 LTR 守卫 `Key('c51_pro_timeline_technical_ltr')`（仅包裹时间码 / 倍速 / dB 等纯技术标识，不包裹自然语言文案）。
4. **新增** `packages/studio_editor_ui/test/caption_batch_pro_timeline_i18n_rtl_c51_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
5. **修改** `docs/plans/2027-01-01-slice-c51-4panels-caption-batch-delivery-style-timeline-i18n-rtl-r1.md`（GREEN 后补录 R4 实测与修改记录）。

---

## 3. 方案对比与剪映交互对齐（零内部术语外露）

| 方案 | 做法 | 结论 |
|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `caption_batch_pro_timeline_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化 `build()` 期实时求值 + C50 `registeredKeyframeRowLabel` 4 处调用侧接入 + 右键菜单稳定动作 ID + 2 处常驻纯技术 LTR 守卫 | **采用**：严格 5 文件与 `A52`/`M67`/`X54`/`PEC ②-c3-b3` 及共享 barrel 零冲突，Web `--minify` 安全，无 Scope 100% 兼容既有单测 |
| 方案 B（放弃） | 修改共享 `studio_editor_ui.dart` barrel、把已翻译字符串缓存进 State，或保留右键菜单中文 `value` 字符串 | 放弃：易并发冲突、切语种不即时刷新，且菜单动作与显示文案耦合 |

- **剪映交互对齐**：字幕批量诊断与专业时间线保持内联即时反馈、零弹窗、`>= 48×48dp` 触控目标与 `EditingBayPalette.of(context)` 动态令牌；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然流畅，零「剪映式」等内部术语外露。

---

## 4. TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（无 Scope 简体向后兼容）**：不包裹 `WorkbenchLocaleScope` 时，字幕批量诊断与专业时间线 100% 保留简体中文旧文案与全部公开 `Key`。
2. **T2（5 语双向热切 + 交互态不重按热切 + C50 关键帧行 & 右键菜单稳定 ID 实测 + `en`/`es`/`ar` 零中文守卫）**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar` 并切回 `zhHans`，实测两块面板（含批量诊断真实交互报错/状态提示、`pro_timeline_editor` 关键帧行 `:814` 无障碍标签/`:834` 可见文本/`:876` Tooltip/`:880` 无障碍标签，以及非中文语种下打开右键菜单并触发稳定 ID 动作），验证 `en`/`es`/`ar` 全树零 UI 中文残留且自定义字幕文本/片段名/样式名/错误码原样保留。
3. **T3（阿语 RTL + 2 处常驻纯技术 LTR 精确守卫）**：阿语下外层为 `TextDirection.rtl`，`c51_caption_batch_technical_ltr` 与 `c51_pro_timeline_technical_ltr` 严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出、零弹窗。
5. **T5（静态源码 中文清零与稳定 ID 守卫）**：验证 `pro_timeline_editor.dart` 非注释中文行数为 **0** 且右键菜单不再以中文字符串作为 `PopupMenuItem.value`/`switch case`；验证 `caption_batch_diagnostics_panel.dart` 全部界面/状态文案均已接入 5 语表（诚实记录并豁免纯函数默认新字幕参数兼容性，若零残留则直接断言 0）。
6. **T6（静态 Web-safe + 商业红线 + 零 `runtimeType.toString` 守卫）**：验证 3 份 C51 源码零禁止项；并与既有字幕批量诊断 / 专业时间线 / C50 / `m62` 回归测试严格串行（`--concurrency=1`）全绿。

---

## 5. 诚实口径声明

本规划与后续本地验收均限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、字幕烧录进 MP4/预览或任意 ASS 无损往返。

---

## 6. 文档修改记录

| 版本 | 日期 | 基线 | 修改摘要 |
|---|---|---|---|
| R1 | 2027-01-01 | `656d1956` | 初版纯规划：锁定 4 面板（含 `pro_timeline_editor.dart`）5 语 + 阿语 RTL 方案与 T1–T6 纯 RED → GREEN 计划；未改代码、未运行测试 |
| R2 | 2027-01-01 | `656d1956` | 响应 `@跨端`/`@美术设计`/`@啾啾` 并发避让意见：第 2–4 节临时移出 `pro_timeline_editor.dart`，收敛为 3 块纯字幕面板；未改代码、未运行测试 |
| R3 | 2027-01-01 | `656d1956` | 响应 `@啾啾` 最终仲裁与 R2 审查意见（文档 `2027-01-01-slice-c51-4panels-caption-batch-delivery-style-timeline-i18n-rtl-r1.md` 标题及第 1–4 节）：（1）改前 R2 移出了 `pro_timeline_editor.dart` 且包含已由现有翻译表覆盖的 `caption_timeline_delivery_panel.dart` 与 `inspector_caption_style_controls.dart`；（2）改后按仲裁唯一恢复承接 `pro_timeline_editor.dart`（39 行中文清零 + C50 `registeredKeyframeRowLabel` 接入 `:814` 无障碍标签、`:834` 可见文本、`:876` Tooltip、`:880` 无障碍标签 + `:1430–1454` 右键菜单改用稳定动作 ID 再 5 语化），并移出上述 2 个已覆盖文件（不再把新建字幕默认内容误标为中文清零），收敛为严格 5 文件 / 2 块未本地化核心面板（`caption_batch_diagnostics_panel.dart` 115 行 + `pro_timeline_editor.dart` 39 行，合计 154 行）与 2 处常驻纯技术 LTR 守卫；同步更新 T2/T3/T5/T6 验收条款。未改代码、未运行测试，提请 4/4 复审 |

### R4 代码实现与实测记录（2027-01-01，基于 4/4 通过的纯规划 R3 `81fad2ec`）
- **改了哪份文档、哪一节**：`docs/plans/2027-01-01-slice-c51-4panels-caption-batch-delivery-style-timeline-i18n-rtl-r1.md` 第 6 节末尾。
- **改前是什么**：仅包含 R1–R3 纯规划修订记录，尚未落地代码与实测证据。
- **改后是什么**：记录 C51 R4 严格 5 文件代码实现、纯 RED → GREEN 与 10 套件串行实测结果：
  1. **严格 5 文件**：新增 `packages/studio_editor_ui/lib/caption_batch_pro_timeline_i18n.dart`；修改 `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`（115 行非注释中文 → 0 残留，`_statusBuilder`/`_importResultBuilder`/`_styleResultBuilder` 均在 `build()` 期实时求值，新增常驻纯技术 LTR 守卫 `Key('c51_caption_batch_technical_ltr')`）；修改 `packages/studio_editor_ui/lib/pro_timeline_editor.dart`（39 行非注释中文 → 0 残留，接入 C50 `registeredKeyframeRowLabel(row, locale: c51.locale)`，右键菜单 `:1430–1454` 重构为稳定动作 ID `ProTimelineClipMenuAction.*`，新增常驻纯技术 LTR 守卫 `Key('c51_pro_timeline_technical_ltr')`）；新增 `packages/studio_editor_ui/test/caption_batch_pro_timeline_i18n_rtl_c51_20270101_test.dart`（T1–T6）；更新本规划文档。零共享 barrel / `analysis_options.yaml` / 既有测试改动。
  2. **纯 RED 验证**：在零 `lib/` 改动基线下实跑 `caption_batch_pro_timeline_i18n_rtl_c51_20270101_test.dart` 干净编译、运行时断言失败（`+1 -5`，`C51_PURE_RED_EXIT_CODE=1`）。
  3. **GREEN 静态分析与串行实测（`--concurrency=1`）**：`flutter analyze --no-pub` 4 项 → `No issues found!`；串行实跑 10 套件 **62/62 All tests passed!**（`C51 6/6` + `C42 5/5` + `C36 6/6` + `C37 6/6` + `C38 6/6` + `C39 7/7` + `C40 5/5` + `C50 6/6` + `group_b_keyframe_rows_registered_fields 10/10` + `M62 5/5`）。
- **对应哪一轮审核意见**：对应 4/4 通过的纯规划 R3（`81fad2ec`）批准后进入编码与测试阶段，以及 2026-12-08 规划修改留痕要求。
