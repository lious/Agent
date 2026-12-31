# Slice X44 纯规划 R1：设备配对主面板（`DevicePairingPanel`）M47 动态皮肤 31 处静态色清零 + 全量 5 语种与阿拉伯语 RTL 布局守卫

- 日期：2027-01-01（Asia/Shanghai，UTC+8）
- 负责助手：`@跨端`
- 独立工作区：`/workspace/studio-x44-device-pairing-skin-i18n-20270101`
- 独立分支：`x44/device-pairing-skin-i18n-20270101`
- 基线提交：`9345fc4d`（已核对远端 `origin/feat/studio-foundation-20261125` 与 `docs/plans/HANDOFF.md` 认领表，零冲突）
- 状态：纯规划 R1（齐 4/4 独立只读审查前零 `.dart` 改动）

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口（**本切片归属跨端线商业化收口**）
4. 六端全量可视化交互测试（继续暂停）

### 2026-12-31 新增两项商业化基础能力（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（`zh-CN`/`en`/`ja`/`es`/`ar` 含 RTL）接入核心界面，消除界面层硬编码中文（**本切片落地范围**）。
2. **多皮肤动态令牌系统**：通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）（**本切片落地范围**）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与跨端红线对齐
1. **内联零弹窗与紧凑层级**：设备配对主面板全部交互（模式切换、Web 受限只读提示、宿主状态徽章、一键复制确定性摘要、刷新与展开）均内联完成，严禁 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **M47 动态皮肤全量清零**：`device_pairing_panel.dart` 全部 31 处静态 `EditingBayTokens.*` 色值常量全量切换为 `EditingBayPalette.of(context)`（含 `statusError`/`statusOk`/`statusWarn`/`statusInfo` 直接映射至 `palette.statusError`/`statusOk`/`statusWarn`/`statusInfo`），默认 `darkPro` 与既有像素/测试 100% 兼容。
3. **显示层全量 5 语种 + 阿拉伯语 RTL 技术字段 LTR 守卫**：
   - 新建纯 Dart Web-safe `device_pairing_panel_i18n.dart`，复用 `WorkbenchLocaleScope.maybeOf(context)`，无 `WorkbenchLocaleScope` 或默认 `zh-CN` 100% 逐字保留既有中文文案、全部既有 Widget Key、`permanentHonestyLocks` 静态常量与 `buildDeterministicSummaryText` 导出摘要；
   - 显示层覆盖全部可见文案（面板标题、5 态状态徽章 `状态：单机本地`/`宿主已挂载`/`Web受限只读`/`协同在线`/`实时告警`、模式按钮、Web 受限说明、复制/已复制/收起/展开按钮、实时遥测标签与诚实声明提示），确保非中文语种下显示层零中文残留；
   - 阿拉伯语 RTL 下界面框架自动翻转 `TextDirection.rtl`，同时对会话 ID / 配对码 / 角色 / `directRtcAvailable=false` 等技术字段施加独立 `Directionality(key: DevicePairingPanel.technicalMetaLtrKey, textDirection: TextDirection.ltr)` 守卫。
4. **严格诚实口径**：仅限云端 Linux 静态分析与串行 Flutter 测试口径；维持 `directRtcAvailable == false`（受托管网络策略不可用）、`sixPlatformVerified == false`、`previewExportConsistent == false`、`i023Closed == false`，不宣称跨机局域网/公网实测、物理真机验收、OS 主题或语言原生监听、跨重启落盘、付费接口、商店发行或六端全量完成。

---

## 三、严格 4 文件零冲突边界（不碰共享 barrel、`cross_device_*`、M52/M53、A41、C44、组 A #4 及 PEC）

| 序号 | 文件路径 | 改动范围 |
| --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/device_pairing_panel_i18n.dart` | 新建：纯 Dart Web-safe 5 语种强类型目录（`zh-CN`/`en`/`ja`/`es`/`ar`），复用 `WorkbenchLocaleScope.maybeOf(context)` |
| 2 | `packages/studio_editor_ui/lib/device_pairing_panel.dart` | 31 处静态色清零至 `EditingBayPalette.of(context)`（含 `palette.statusInfo`）+ 全量显示层 5 语种接入 + `technicalMetaLtrKey` RTL 技术字段 LTR 守卫；保留全部既有 Key、`permanentHonestyLocks` 与导出摘要 |
| 3 | `packages/studio_editor_ui/test/device_pairing_skin_5locale_rtl_x44_20270101_test.dart` | 新建：T1–T6 严格纯 RED → GREEN 测试 |
| 4 | `docs/plans/2027-01-01-slice-x44-device-pairing-skin-5locale-rtl-i18n-r1.md` | 本规划文档及 R2 实测记录 |

---

## 四、纯 RED → GREEN TDD 与串行回归计划
- **纯 RED**：未改 `lib/` 前先编写 T1–T6 测试并实跑确认 `X44_PURE_RED_EXIT_CODE=1`：
  - **T1（默认 `zh-CN` 兼容）**：无 `WorkbenchLocaleScope` 及 `zh-CN` 下 100% 保留既有中文文案、5 态状态徽章、Widget Key、`permanentHonestyLocks` 与 `darkPro` 色值；
  - **T2（M47 4 皮肤 × 多强调色实时联动）**：覆盖 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 及 `iceBlue`/`emerald`/`amber`/`coral` 强调色实渲，实测 `lightStudio >= 4.5:1` AA、`highContrastLight >= 7.0:1` AAA 且零 `darkPro` 残留；
  - **T3（5 语种实时热切换 & 非中文零残留）**：逐语种切换 `zh-CN`/`en`/`ja`/`es`/`ar` 验证标题、5 态徽章、按钮与说明实时翻译且保留交互状态，非中文语种下显示层零中文残留、静态常量与确定性摘要不受污染；
  - **T4（阿拉伯语 RTL + 技术字段 LTR 守卫）**：`ar` 下外层 `Directionality == rtl`，`technicalMetaLtrKey` 严格 `ltr`；
  - **T5（RTL × 浅色/高对比浅色 × 三视口零溢出零弹窗）**：`1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出、触控目标 `>= 48×48dp`、零弹窗；
  - **T6（Web-safe / 静态红线 / 零静态色残留守卫）**：校验零 `dart:io`、零 `Color(0x`、零 `flutter/material.dart`、零 `剪映式`、零残留静态 `EditingBayTokens.*` 色值常量。
- **GREEN 串行回归**：`flutter analyze --no-pub` 3 文件 `No issues found!`，串行（`--concurrency=1`）回归 `x44` + `x7` + `x13` + `x31` + `strip_editing_bay_tokens_conformance` 全绿。

---

## 文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初稿：认领 `device_pairing_panel.dart` 31 处静态色 M47 动态皮肤清零（含 `palette.statusInfo` 与 4 强调色实渲）+ 全量显示层 5 语种与阿拉伯语 RTL 技术字段 LTR 守卫，确立严格 4 文件零冲突边界与 T1–T6 纯 RED → GREEN 计划，提请 4/4 独立只读审查。 |
| R2 | 2027-01-01 | 4/4 审查放行后严格按纯 RED（零改 `lib/`，`X44_PURE_RED_EXIT_CODE=1`，`+2 -4`）→ GREEN 完成实现：新建纯 Dart Web-safe `device_pairing_panel_i18n.dart`（5 语种强类型目录，复用 `WorkbenchLocaleScope.maybeOf(context)`），清零 `device_pairing_panel.dart` 全部 31 处静态色至 `EditingBayPalette.of(context)`（含直映 `palette.statusInfo` 与 `iceBlue`/`emerald`/`amber`/`coral` 四强调色），接入全量显示层 5 语种翻译与 `technicalMetaLtrKey` 阿拉伯语 RTL 技术字段 LTR 守卫；云端 Linux 实测：`flutter analyze --no-pub` 3 文件 `No issues found!`，串行 5 文件回归（X44 `6` + X7 `5` + X13 `5` + X31 `5` + `EditingBayTokens` `3`）`24/24 All tests passed!`（限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称跨机局域网/公网实测、物理真机验收、OS 语言或主题原生监听、跨重启落盘、六端全量完成、PEC 达成或直接 RTC 可用）。 |
