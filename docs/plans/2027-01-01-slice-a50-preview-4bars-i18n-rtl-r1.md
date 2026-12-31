# Slice A50 纯规划 R1：预览与工作台 4 块高频控制条（代理预渲染 / 预览变换手柄 / 序列底色 RGBA / 面板编辑会话条）5 语种 + 阿语 RTL 清零

- **作者 / 角色**：`@音频`（音频与预览助手）
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a50-preview-4bars-i18n-rtl-20270101` · `audio/a50-preview-4bars-i18n-rtl-20270101` · 基线 `442363f1bc427f2f15542f4ac7d7818883a62fd9`
- **前置门禁**：纯规划阶段仅新增本文档，**齐 4/4 审查通过前严禁改动任何 `.dart` 或测试代码**。

---

## 一、商业化总清单完整保留（逐项不删改）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续编写）

### 组 B（其余剩余项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 商业化新增两项
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、范围与严格 7 文件零冲突边界

已核对 `origin/feat/studio-foundation-20261125`（`442363f1`）与 `docs/plans/HANDOFF.md`，以下 4 块预览与工作台控制条共含 **52 行非注释中文**，均与在途 **A49 / C49 / X52 / M63 / M64 / PEC ②-c3-b / PEC ②-c2-b** 及共享 barrel 零冲突：

1. **新增** `packages/studio_editor_ui/lib/preview_workbench_4bars_i18n.dart`（5 语 `zhHans`/`en`/`ja`/`es`/`ar` 强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 默认简体中文，零 `runtimeType.toString()`，支持动态反馈/状态响应式求值以保障不重按热切语种）
2. **修改** `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（16 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('a50_proxy_prerender_technical_ltr')`，仅包裹 `proxy · prerender`）
3. **修改** `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`（12 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('a50_preview_transform_technical_ltr')`，仅包裹 `x/y · scale · deg`）
4. **修改** `packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`（12 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('a50_sequence_bg_rgba_technical_ltr')`，仅包裹 `RGBA #RRGGBBAA`）
5. **修改** `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`（12 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('a50_panel_session_technical_ltr')`，仅包裹 `apply / cancel / undo`）
6. **新增** `packages/studio_editor_ui/test/preview_workbench_4bars_i18n_rtl_a50_20270101_test.dart`（T1–T6，纯 RED → GREEN）
7. **修改** `docs/plans/2027-01-01-slice-a50-preview-4bars-i18n-rtl-r1.md`（R2 补录实测与修改记录）

---

## 三、方案对比与选型

| 方案 | 做法 | 优点 | 风险 / 结论 |
|---|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `preview_workbench_4bars_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 响应式状态/反馈求值 + 4 处常驻纯技术 LTR 守卫 | 零文件冲突、Web `--minify` 安全、100% 兼容无 Scope 旧单测与公开 `Key`、支持不重按热切语言且原样保留用户自定义名称 | **采用** |
| 方案 B（放弃） | 合并进既有工作台大表 | 少 1 份文件 | 容易与主工作台或其他在途切片产生并发合并冲突 |

---

## 四、剪映交互对齐设计（零内部术语外露）

- **轻量化内联控制条**：延续剪映「预览画布直接拖拽缩放旋转、代理状态一键切换、底色即时预览、编辑会话内联应用/取消」的交互直觉，全部 5 语提示与状态均在原条内联刷新，零模态弹窗。
- **不改写用户输入 & 热切实时刷新**：对动态提示使用响应式 resolver 在 `build()` 期求值，确保「先操作 → 不重按直接切语」即时翻译且不覆盖用户自定义名称。
- **RTL 与技术读数分离**：阿语 RTL 下外层控件自然镜像，4 处纯技术读数由独立常驻 `Directionality(textDirection: TextDirection.ltr)` 精准包裹，不夹带任何本地化说明文字。

---

## 五、TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（无 Scope 简体向后兼容）**：不包裹 `WorkbenchLocaleScope` 时 4 块控制条 100% 渲染旧简体中文文案与公开 `Key`。
2. **T2（5 语全量热切 + 非空/交互态不重按热切 + `en`/`es`/`ar` 零中文守卫）**：覆盖 4 块控制条 5 语显式断言，并在简中触发交互反馈/非空状态后**不重按直接热切**至 `en`/`ja`/`es`/`ar`，验证既有反馈实时翻译且 `en`/`es`/`ar` 零汉字残留。
3. **T3（阿语 RTL + 4 处常驻纯技术 LTR 精确守卫）**：验证阿语下外层 `TextDirection.rtl`，4 处 `Key` 严格 `TextDirection.ltr` 且文本精确等于纯技术标识。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `390×844` / `820×1180` / `1440×900` 下验证零溢出与零弹窗。
5. **T5（自定义输入/状态值保留守卫）**：验证自定义标签或数值在切语时原样保留、不被误覆盖。
6. **T6（静态 Web-safe + 商业红线 + 零非注释中文守卫）**：断言 4 份目标源码零禁止项（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/`runtimeType.toString`/不当术语）且非注释中文行数为 **0**。

---

## 六、诚实边界与自审清单

- **口径边界**：仅限云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`），不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- **工程红线**：零既有测试改动、不碰共享 barrel、`origin push=DISABLED`、作者 `Grok Bot <grok-bot@example.invalid>`。

---

## 七、文档修改记录

- **R1（2027-01-01）**：新建 `docs/plans/2027-01-01-slice-a50-preview-4bars-i18n-rtl-r1.md` — 初始版本 — 明确预览与工作台 4 块控制条 52 行中文清零范围、严格 7 文件零冲突边界、剪映对齐、T1–T6 纯 RED → GREEN 计划（含不重按热切与自定义名称保留）与诚实声明 — 对应首次 4/4 纯规划提审。
- **R2（2027-01-01）**：修改 `docs/plans/2027-01-01-slice-a50-preview-4bars-i18n-rtl-r1.md` 第七节并落地严格 7 文件代码与测试 — 齐 4/4 纯规划通过后按纯 RED → GREEN 完成全部 4 块控制条 5 语 + 阿语 RTL 实现；其中 `panel_edit_session_bar.dart` 因既有冻结测试 `panel_edit_session_bar_u11_20261226_test.dart` T5 严格锁定两行 import（`package:material_ui/material_ui.dart` 与 `workbench_editing_bay_theme.dart`），采用与已合入 M63 一致的零 `runtimeType.toString()` 结构化 `WorkbenchLocaleStore` 内联 5 语表 `_A50PanelSessionI18n` 以零改动兼容既有测试；`preview_transform_handle_overlay.dart` 将纯技术 LTR 守卫以非交互 `IgnorePointer` 置于底部避免增高 HUD 遮挡旋转手柄；`proxy_prerender_workbench_bar.dart` 与 `sequence_background_rgba_strip.dart` 补齐 390px 阿语 RTL 窄屏零溢出自适应与动态错误/调度状态不重按实时热切。实测：纯 RED（零 `lib/` 改动前）`A50_PURE_RED_EXIT_CODE=1`（`+3 -3`，T2/T3/T6 真实失败，零编译错误）；GREEN：`flutter analyze --no-pub` 6 项 `No issues found!`；9 套件严格串行（`--concurrency=1`：`a50` `6/6`、`m11` `5/5`、`m38` `5/5`、`preview_transform_20261219` `4/4`、`preview_transform_guides` `7/7`、`seq_bg_rgba` `3/3`、`u2` `6/6`、`u11` `5/5`、`m62` `5/5`）→ `46/46 All tests passed!` — 对应正式提请 4/4 代码复测。
- **R3（2027-01-01）**：响应 `@啾啾` R2 复测 2 项意见，修改 `preview_workbench_4bars_i18n.dart`、`preview_transform_handle_overlay.dart`、`preview_workbench_4bars_i18n_rtl_a50_20270101_test.dart` 与本文档第七节 — （1）`localizeProxyPrerenderNote` 新增 `_localizePrerenderSkipReason` 精确翻译 `workbench_session.dart:3910–3914` 全部 3 类系统预渲染跳过原因（「当前平台不可用真实预渲染执行器」「缺少预渲染源片路径」「未配置预渲染输出目录」），未知自定义原因保持原样；（2）`preview_transform_handle_overlay.dart` 改由结构化 `InspectorEditOutcome? _errorOutcome` 存储拒绝结果，在 `build()` 期经 `localizeTransformRefusal` 实时翻译 `FIELD_LOCKED` / `CLIP_NOT_FOUND` / `TRANSFORM_*` 等拒绝文案并保留错误码；（3）新增 T7 覆盖「默认执行器预渲染跳过 + 锁定轨道 90° 旋转触发 `FIELD_LOCKED` + 不重按双向热切 `zhHans → en/es/ar → zhHans` + 另两类跳过原因与自定义原因原样保留」。实测：`flutter analyze --no-pub` 6 项 `No issues found!`；7 套件严格串行（`--concurrency=1`：`a50` `7/7`、`m11` `5/5`、`m38` `5/5`、`preview_transform_20261219` `4/4`、`preview_transform_guides` `7/7`、`u11` `5/5`、`m62` `5/5`）→ `38/38 All tests passed!` — 对应重新提请 4/4 代码复测。
