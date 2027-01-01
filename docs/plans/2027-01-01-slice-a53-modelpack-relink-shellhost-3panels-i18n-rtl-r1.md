# Slice A53 纯规划 R1：模型包管理 / 离线素材重链 / 壳面板宿主 3 面板 5 语 + 阿语 RTL

> **诚实口径**：本切片设计与后续本地验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或任意 ASS 无损往返。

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
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入模型包管理、离线素材重链与壳面板宿主 3 块面板剩余未翻译文案，清零已逐行核实的 **12 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 6 文件零冲突边界

已核对最新主线 `origin/feat/studio-foundation-20261125`（`69dc1e4a`）、`docs/plans/HANDOFF.md` 及全部在途切片（`A52`、`C51`、`M67`、`X54`、`X55`、`PEC ②-c3-b3`、`PEC ②-c2-b2`），本切片严格限定以下 **6 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出、音频 underrun/I-023、官方 limiter 准入、`syncLock` 或跨端/RTC 协议）：

1. **新增** `packages/studio_editor_ui/lib/workbench_modelpack_relink_shellhost_3panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全）；模型包状态徽章与复制目录摘要反馈在 `build()` 期实时求值，支持操作后不重按双向热切全 5 语；错误码与自定义文件名原样保留。
2. **修改** `packages/studio_editor_ui/lib/model_pack_manager.dart`（清零逐行核实的 7 行非注释中文：`L17` 实验说明、`L554/557/564/569` 状态徽章、`L620/627` 复制目录摘要按钮与状态提示；补齐常驻纯技术 LTR 守卫 `Key('a53_model_pack_technical_ltr')`，仅包裹纯 `readyCount/total` 或错误码技术读数，绝不包裹自然语言）。
3. **修改** `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`（清零逐行核实的 3 行非注释中文：`L587/703/822` 后台重链/替换/批量同目录重链任务标题；补齐常驻纯技术 LTR 守卫 `Key('a53_offline_relink_technical_ltr')`，仅包裹纯离线计数技术读数）。
4. **修改** `packages/studio_editor_ui/lib/shell_panel_host.dart`（清零逐行核实的 2 行非注释中文：`L573/592` 跨端算力与工程打包交接标签；补齐常驻纯技术 LTR 守卫 `Key('a53_shell_panel_host_technical_ltr')`，仅包裹纯面板/模式 ID 技术标识）。
5. **新增** `packages/studio_editor_ui/test/workbench_modelpack_relink_shellhost_3panels_i18n_rtl_a53_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
6. **修改** `docs/plans/2027-01-01-slice-a53-modelpack-relink-shellhost-3panels-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 状态与复制反馈 `build()` 期实时求值 + 3 处常驻纯技术 LTR 守卫；与全部并行切片及共享 barrel 完全零冲突。
- **方案 B（放弃）**：改共享 barrel 或缓存已翻译字符串；会引发并行冲突且热切语言后残留旧语种。
- **剪映交互对齐**：模型包状态徽章与复制目录摘要内联反馈、离线素材重链状态条与壳面板标签均保持即时响应、零弹窗阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而计数/错误码/面板 ID 严格 LTR；产品界面零「剪映式」内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 3 块面板 100% 保持既有简体中文文案与公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 3 面板与状态反馈不重按实时刷新，`en`/`es`/`ar` 零 CJK 残留，原始错误码与技术 ID 原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，3 处常驻纯技术 LTR 守卫（`a53_model_pack_technical_ltr` / `a53_offline_relink_technical_ltr` / `a53_shell_panel_host_technical_ltr`）始终存在且仅包裹纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在窄/中/宽 3 视口下零溢出、无异常。
5. **T5**：静态守卫断言 3 份目标源码非注释中文行数为 **0**。
6. **T6**：静态守卫断言全部 4 份 A53 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有回归套件严格串行（`--concurrency=1`）全绿。

## 五、自审清单

- [x] 基线为最新远端 `69dc1e4a`，工作区独立、分支独立、`origin push=DISABLED`
- [x] 严格纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 原样保留组 A、组 B 与 2026-12-31 两项商业化总清单
- [x] 已逐行核实 3 份源码共 12 行真实未翻译中文，严格 6 文件边界与全部在途切片及共享 barrel 完全零冲突
- [x] 遵循剪映交互对齐且产品界面零「剪映式」内部术语外露

## 六、文档修改记录

- **R1（2027-01-01）**：新建纯规划文档 `docs/plans/2027-01-01-slice-a53-modelpack-relink-shellhost-3panels-i18n-rtl-r1.md`（基线 `69dc1e4a`），锁定 `model_pack_manager.dart`（7 行）/ `offline_media_relink_panel.dart`（3 行）/ `shell_panel_host.dart`（2 行）共 12 行真实未翻译中文 5 语 + 阿语 RTL 的严格 6 文件范围与 T1–T6 纯 RED → GREEN 矩阵；未改代码、未跑测试，提请 4/4 审查。
