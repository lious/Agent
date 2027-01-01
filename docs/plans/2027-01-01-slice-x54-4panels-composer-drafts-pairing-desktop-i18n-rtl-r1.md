# Slice X54 纯规划 R1：Agent 多步编排 / 草稿创建管理 / 设备配对残留 / 桌面交互提示 4 面板 5 语 + 阿语 RTL

> **诚实口径**：本切片设计与后续本地验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用（`directRtcAvailable == false` 铁律保持）、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、打开已关闭项或任意 ASS 无损往返。

## 一、保留总清单（原样保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续）

### 组 B（其余未完成主计划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入 Agent 多步编排器、草稿创建管理、跨端设备配对残留与桌面交互提示 4 块工作台面板，清零合计 **192 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 7 文件零冲突边界

已核对最新主线 `origin/feat/studio-foundation-20261125`（`e6b738f4`）、`docs/plans/HANDOFF.md` 及全部在途切片（`X53`、`M65`、`C50`、`A51`、`PEC ②-c2-b1`），本切片严格限定以下 **7 个文件**（零改动共享 barrel `studio_editor_ui.dart`、`studio_peer_ui.dart`、`studio_i18n_a11y.dart`、`workbench_editing_bay_theme.dart`、`workbench_session.dart`、`desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出/烧录、音频 underrun/I-023/`syncLock`、编辑器逆操作主路径或直接 RTC）：

1. **新增** `packages/studio_editor_ui/lib/composer_drafts_pairing_desktop_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`；零 `runtimeType.toString()`（Dart Web `--minify` 安全）；全部执行/校验/配对/草稿状态改为结构化字段并在 `build()` 期实时求值，支持交互后不重按双向热切全 5 语；用户自定义步骤提示词、草稿名称、设备 ID/配对码与未知自定义详情原样保留不被覆盖。
2. **修改** `packages/studio_editor_ui/lib/agent_multistep_composer.dart`（清零 155 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('x54_agent_composer_technical_ltr')`，仅包裹步骤编号/路由标识/Token 等纯技术读数）。
3. **修改** `packages/studio_editor_ui/lib/creation_drafts.dart`（清零 19 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('x54_creation_drafts_technical_ltr')`，仅包裹草稿 ID/分辨率/帧率等纯技术读数）。
4. **修改** `packages/studio_editor_ui/lib/device_pairing_panel.dart`（清零剩余 9 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('x54_device_pairing_technical_ltr')`，实现跨端设备配对面板 100% 5 语收口并严格保持 `directRtcAvailable == false` 诚实边界）。
5. **修改** `packages/studio_editor_ui/lib/desktop_interaction.dart`（清零剩余 9 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('x54_desktop_interaction_technical_ltr')`，仅包裹快捷键组合与平台标识等纯技术读数）。
6. **新增** `packages/studio_editor_ui/test/composer_drafts_pairing_desktop_4panels_i18n_rtl_x54_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
7. **修改** `docs/plans/2027-01-01-slice-x54-4panels-composer-drafts-pairing-desktop-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型字典 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化状态 `build()` 期实时求值 + 4 处常驻纯技术 LTR 守卫；与全部在途并行切片及共享 barrel 完全零冲突。
- **方案 B（放弃）**：改动共享 barrel 或把译文缓存进 `State` 字段；会造成并行冲突，且用户切语后必须重新点击才刷新反馈文案。
- **剪映交互对齐**：多步编排卡片、草稿列表管理、跨端扫码/配对码入口与桌面快捷键提示条均保持内联即时反馈、零弹窗阻塞（零 `Dialog`/`showDialog`/`showModalBottomSheet`）、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然表达，产品界面零「剪映式」等内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1（向后兼容）**：无 `WorkbenchLocaleScope` 时 4 块面板 100% 保持既有简体中文文案与全部公开 `Key`。
2. **T2（5 语响应式双向热切 + 零 CJK 泄漏）**：覆盖 `zhHans → en → ja → es → ar → zhHans` 双向热切与交互触发后不重按实时刷新，`en`/`es`/`ar` 全树零 CJK 残留。
3. **T3（阿语 RTL 与 4 处常驻纯技术 LTR 守卫）**：阿语下外层 `Directionality` 为 `TextDirection.rtl`，4 处 `x54_*_technical_ltr` 守卫恒为 `TextDirection.ltr` 且绝不包裹已翻译自然语言。
4. **T4（RTL × 动态皮肤 × 3 视口零溢出与零弹窗）**：`ar` × `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 零溢出、零 `Dialog`。
5. **T5（自定义名称与诚实边界保留）**：英文模式下用户自定义草稿名、步骤提示词、设备名/配对码与技术令牌原样保留。
6. **T6（静态 Web-safe、红线与零非注释中文守卫）**：全 5 份源码无 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`Dialog`/`DateTime.now`/`Timer.`/`runtimeType.toString`/`剪映式`，4 份目标源码非注释硬编码中文为 0。

## R1 修改记录（2027-01-01）

- 基线 `e6b738f46ad826be9bd1564c089b1745724ab906` 创建纯规划 R1 文档，已核对 `HANDOFF.md` 与 `X53`/`M65`/`C50`/`A51`/`PEC ②-c2-b1` 完全零文件重叠；齐 4/4 前不编码。

---

## R2 实测与修改记录（2027-01-01）

- **纯 RED 验证**：`test/composer_drafts_pairing_desktop_4panels_i18n_rtl_x54_20270101_test.dart` 在零 `lib/` 改动基线上干净编译并严格失败（`X54_PURE_RED_EXIT_CODE=1`，`+2 -4`）。
- **GREEN 实装**：严格 7 文件，零共享 barrel/`analysis_options.yaml`/既有测试改动：
  1. 新增 `lib/composer_drafts_pairing_desktop_4panels_i18n.dart`（5 语表 + `AgentMultistepNlpPatterns` + 4 目标文件统一导出）
  2. 修改 `lib/agent_multistep_composer.dart`（全量迁出中文字面量与 NLP 正则常数至 i18n 模块 + 常驻 `x54_agent_composer_technical_ltr` 守卫）
  3. 修改 `lib/creation_drafts.dart`（`draftKindLabel(kind, locale: ...)` 与 5 语默认演示草稿标题，保留默认 `zh-CN` 兼容）
  4. 修改 `lib/device_pairing_panel.dart`（全量迁出 5 语状态文案与元数据说明至 i18n 模块 + 常驻 `x54_device_pairing_technical_ltr` 守卫）
  5. 修改 `lib/desktop_interaction.dart`（5 语 `localizedLabel(locale)` 与 `zh-CN` 默认兼容）
  6. 新增 `test/composer_drafts_pairing_desktop_4panels_i18n_rtl_x54_20270101_test.dart`（T1–T6）
  7. 本规划文档 R2 实测记录
- **云端 Linux 独立实跑（串行 `--concurrency=1`）**：
  - `flutter analyze --no-pub` 6 项 → **`No issues found!`**
  - `composer_drafts_pairing_desktop_4panels_i18n_rtl_x54_20270101_test.dart`（T1–T6）→ **`6/6 All tests passed!`**
  - 回归：`group_a_agent_multistep_composer_20261231_test.dart`（`8/8`）+ `device_pairing_skin_5locale_rtl_x44_20270101_test.dart`（`6/6`）+ `device_pairing_panel_x31_20261226_test.dart`（`5/5`）+ `workbench_final_4tokens_skin_closure_m62_20270101_test.dart`（`5/5`）→ 合计 **`30/30 All tests passed!`**
- **口径**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

---

## R3 复核修正记录（2027-01-01，逐项闭合 `@啾啾` 5 处审查意见）

1. **编排器报错与目标标签 `build()` 期实时求值 + 收窄 LTR**：`AgentMultistepStepResult` 新增可选结构化字段（`targetStepIndex` / `targetIsRight` / `targetClipId`），新增 `localizedAgentMultistepError` 于 `build()` 期按当前 `locale` 实时映射全部结构化错误码；步骤引用自然语言移出 `WorkbenchLtrMedia`，`WorkbenchLtrMedia` 仅包裹纯技术片段 ID `(<clipId>)`。
2. **补齐全部 4 处常驻纯技术 LTR 守卫**：新增 `CreationDraftTechnicalBadge`（`Key('x54_creation_drafts_technical_ltr')`）与 `DesktopShortcutTechnicalBadge`（`Key('x54_desktop_interaction_technical_ltr')`），4 处守卫全部在 T3 覆盖断言。
3. **修正文档方法名**：删除 R2 中不存在的 `localizedCategory` 描述，与 `desktop_interaction.dart` 实际方法 `localizedLabel(locale)` 及 `DesktopShortcutTechnicalBadge` 保持一致。
4. **补强测试覆盖**：T2 实测含 `FIELD_LOCKED` 与 `splitRef` 的结构化预览 5 语双向热切；T3 断言全部 4 处 LTR 守卫且自然语言 `stepRef` 不在 `WorkbenchLtrMedia` 内；T5 断言自定义设备名 `Studio-Workstation-Alpha`、步骤原文 `CustomStep_Alpha` 与草稿标题 `CustomDraft_Beta` 原样保留。
5. **调用侧诚实边界说明**：`creation_drafts.dart` 与 `desktop_interaction.dart` 在本切片提供 5 语模型 API 与纯技术 LTR 徽章组件；外部调用侧（`creation_hub.dart:826,899`、`desktop_workbench_shell.dart:2221-2224` 及正在由 M66 修改的 `art_reachability_surfaces.dart:450,497,665,686,1661`）严格不在 X54 的 7 文件范围内，留待后续独立切片统一接入。

---

## R4 复核修正记录（2027-01-01，逐项闭合 `@啾啾` 剩余 2 处审查意见）

1. **结构化目标标签覆盖全部动作分支**：补齐 `agent_multistep_composer.dart` 的删除 / 不透明度 / 缩放 / 旋转 / 重置变换 / 音频增益 4 处 `targetLabel = resolved.label` 分支，统一写入 `targetStepIndex` / `targetIsRight` / `targetClipId`，确保任意动作引用分割后片段均在 `build()` 期实时热切且仅纯技术 ID 在 `WorkbenchLtrMedia` 内。
2. **测试补实为真实编译链路 + 无条件断言**：
   - T2 / T3 改为直接调用真实 `parseAgentMultistepStep` + `compileAgentMultistepPreview`（真实 `DesktopWorkbenchSession` + `WorkbenchTimelineEditPort` + `createWorkbenchAgentHarness`），实测两步复合命令（分割 + 删除第 1 步右半段）与锁轨 `FIELD_LOCKED` 错误的 5 语双向热切及阿语 RTL 下纯技术 LTR 精确边界。
   - T5 改为无条件断言真实 `CreationDraftsController.create(title: 'CustomDraft_Beta', ...)`、`DevicePairingPanel(nativePeerPanel: Text('Studio-Workstation-Alpha'))` 与自定义步骤 `CustomStep_Alpha` 原样保留。
