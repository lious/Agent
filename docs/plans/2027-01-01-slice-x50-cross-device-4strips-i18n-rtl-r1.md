# Slice X50 规划 R1：跨端节点治理与审计包 4 块诊断条（租约看门狗 / 节点排空 / 隔离冷却 / 审计包）5 语种与阿语 RTL 接入

> **阶段声明**：本文件为 **纯规划设计文档（R1）**，本提交不改动任何 `.dart` 或生产代码。遵循先规划设计 → 自我审核优化 → 4/4 同行审查通过（含 `@啾啾` 放行）→ 严格纯 RED → GREEN TDD 编码与串行验证 → 4/4 独立代码复测 → `@啾啾` 统一合入 `feat/studio-foundation-20261125` 的四步流程。

**Goal**：承接 X49（核心执行链路 4 块诊断条 5 语种 + RTL），为跨端节点治理与会话审计链路的 4 块诊断条——`CrossDeviceLeaseWatchdogStrip`、`CrossDevicePeerDrainStrip`、`CrossDevicePeerQuarantineStrip`、`CrossDeviceSessionAuditBundleStrip`（合计 185 处硬编码中文 UI 文案）——完整接入 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿语 RTL 镜像布局及技术标识 LTR 守卫，且在无 `WorkbenchLocaleScope` 时默认 `zh-CN` 100% 保持既有中文文案与全部公开 `Key` 向后兼容。

**Architecture**：新增独立纯 Dart / Web-safe 强类型文案目录 `packages/studio_editor_ui/lib/cross_device_governance_4strips_i18n.dart`，直接复用 `WorkbenchLocaleScope.maybeOf(context)` 与 `packages/studio_i18n_a11y` 的 5 语种枚举及 RTL 判断，不修改任何共享 barrel 文件。4 块诊断条仅替换用户可见文案并包裹技术标识区间为 `Directionality(textDirection: TextDirection.ltr)`，不改变既有业务算法、确定性剪贴板摘要协议、`ValueKey`、`directRtcAvailable == false` 不可关闭诚实锁及 M47 动态皮肤令牌。

**Tech Stack**：Flutter / Dart（`packages/studio_editor_ui`、`packages/studio_i18n_a11y`、`package:material_ui/material_ui.dart`），云端 Linux 串行测试（`flutter test --no-pub --concurrency=1`）。

---

## 一、保留总清单（完整继承，严禁删减或替换）

### 1. 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停）

### 2. 组 B（剩余总清单）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（继续暂停）

### 3. 2026-12-31 两项商业化总清单（增补，不替代组 A / 组 B）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、严格 7 文件范围与零冲突核验

经核对最新远端基线 `3b0053a6`（`origin/feat/studio-foundation-20261125`）及全部在途切片（`X49`、`M60`、`M61`、`C48`、`A47`、`PEC ③-b`/`②-c`），本切片严格限定以下 **7 个文件**，与其他助手全部切片及共享 barrel **零文件冲突**：

| # | 操作 | 精确路径 | 职责说明 |
| --- | --- | --- | --- |
| 1 | 新增 | `packages/studio_editor_ui/lib/cross_device_governance_4strips_i18n.dart` | 4 块节点治理与审计包诊断条的 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）强类型文案目录；复用 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时默认 `zh-CN` 100% 向后兼容 |
| 2 | 修改 | `packages/studio_editor_ui/lib/cross_device_lease_watchdog_strip.dart` | 41 处硬编码中文接入 5 语种 + `Key('x50_watchdog_technical_ltr')` 技术标识 LTR 守卫 |
| 3 | 修改 | `packages/studio_editor_ui/lib/cross_device_peer_drain_strip.dart` | 43 处硬编码中文接入 5 语种 + `Key('x50_drain_technical_ltr')` 技术标识 LTR 守卫 |
| 4 | 修改 | `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart` | 46 处硬编码中文接入 5 语种 + `Key('x50_quarantine_technical_ltr')` 技术标识 LTR 守卫 |
| 5 | 修改 | `packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart` | 55 处硬编码中文接入 5 语种 + `Key('x50_audit_bundle_technical_ltr')` 技术标识 LTR 守卫 |
| 6 | 新增 | `packages/studio_editor_ui/test/cross_device_4strips_5locale_rtl_i18n_x50_20270101_test.dart` | T1–T6 自动化验证（无 Scope 默认兼容、5 语种热切换且英文展示层零 CJK、阿语 RTL 外层翻转 + 4 处技术 LTR 守卫、阿语 RTL × `lightStudio`/`highContrastLight` × 3 视口零溢出、Fail-Closed 与诚实锁 5 语种校验、静态红线守卫） |
| 7 | 本文件 | `docs/plans/2027-01-01-slice-x50-cross-device-4strips-i18n-rtl-r1.md` | R1 纯规划设计文档（实施后补录 R2 实测结果） |

### 明确不修改边界（红线保护）
- 不修改 `studio_editor_ui.dart` / `studio_i18n_a11y.dart` 共享 barrel、`workbench_editing_bay_theme.dart`、任何确定性剪贴板摘要协议、公开 `ValueKey`、`directRtcAvailable == false` 不可关闭诚实锁、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、字幕导出（零烧录）、音频 underrun、或编辑器逆操作主路径。

---

## 三、剪映交互对齐与多语言 / RTL 设计细则

1. **剪映专业工作台多语言交互对齐**：状态徽章、节点筛选胶囊、排空/隔离/复制摘要操作按钮、Fail-Closed 阻断横幅与空筛选卡片全部随 `WorkbenchLocaleScope` 即时热切换，不丢失当前筛选态与交互状态；用户可见文案自然，严禁出现「剪映式」字样；保持 `>= 48×48dp` 触控目标、`MergeSemantics + Semantics(button, enabled, selected)`、`Semantics(liveRegion: true)` 与 `EditingBayPalette.of(context)` 零静态色。
2. **阿语 RTL（`StudioLocale.ar`）镜像与 4 处技术 LTR 守卫**：外层随 `WorkbenchLocaleHost` 翻转为 `TextDirection.rtl`，三档视口（`1280×900`、`1024×768`、`390×844`）零溢出；4 处技术标识区间显式包裹 `Directionality(key: const Key('x50_<strip>_technical_ltr'), textDirection: TextDirection.ltr, ...)`，保护 `sessionId`/`peerId`/`bundleSha256`/`directRtcAvailable=false` 不受双向重排干扰。

---

## 四、TDD 实施步骤（待 4/4 审查通过后执行）

1. **严格纯 RED**（零 `lib/` 改动）：新增 `cross_device_4strips_5locale_rtl_i18n_x50_20270101_test.dart`（T1–T6），串行实跑确认 `X50_PURE_RED_EXIT_CODE=1`（T1 通过，T2/T3/T5/T6 真实断言失败、零编译错误）。
2. **GREEN 与串行回归**：新增 `cross_device_governance_4strips_i18n.dart` 并接入 4 块诊断条；`flutter analyze --no-pub` 6 项零告警；严格串行回归（`--concurrency=1`：`x50` + `x46` + `x47` + `x23` + `x24` + `x25` + `x27` + 4 份 2026-12-18/19 基线测试）全部通过。

---

## 五、诚实口径声明

本切片验收口径仅限 **云端 Linux 静态检查与串行 Flutter 测试**，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机局域网/公网实测、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 永久锁定）或任意 ASS 无损往返。

---

## 六、R1 自我审核与修改记录

- **R1 自审（2027-01-01）**：已逐文件核对 4 份目标源码硬编码中文数（41 + 43 + 46 + 55 = 185 处）与最新远端基线 `3b0053a6`，确认零 TODO/TBD、严格 7 文件与全部在途切片零冲突、纯 RED 无需引用未建符号即可干净编译。

## 10. R2 实施与云端 Linux 串行实测记录（2027-01-01）

- **纯 RED 验证**（未改 `lib/` 前仅新增 `test/cross_device_4strips_5locale_rtl_i18n_x50_20270101_test.dart`）：`X50_PURE_RED_EXIT_CODE=1`（`+2 -4`：T2/T3/T5/T6 真实运行期断言失败、零编译错误）。
- **实现变更**：
  1. 新增 `packages/studio_editor_ui/lib/cross_device_governance_4strips_i18n.dart`（5 语 `zhHans`/`en`/`ja`/`es`/`ar` 强类型文案表，无 `WorkbenchLocaleScope` 默认简体中文）。
  2. 完成 4 份治理/审计条全量硬编码中文清零（零残留中文代码行），补齐 4 处技术字段 LTR 隔离（`x50_watchdog_technical_ltr`、`x50_drain_technical_ltr`、`x50_quarantine_technical_ltr`、`x50_audit_bundle_technical_ltr`），并将 Fail-Closed 错误文案改为 build 期按当前语种格式化。
  3. 顺带修复 T4 在 390px 阿拉伯语 RTL 下真实捕获的 2 处按钮 `Row` 溢出（`cross_device_lease_watchdog_strip.dart` 角色切换按钮与 `cross_device_peer_drain_strip.dart` 排空操作按钮改为支持 `softWrap: true` 的 `Text`）。
- **静态分析**：`flutter analyze --no-pub` 6 项 → `No issues found!`。
- **串行回归**（`flutter test --no-pub --concurrency=1`）：`x50`（`6/6`）+ `x46`/`x47`/`x48` + 4 条既有基础与剪映对齐测试共 12 份套件 → **`53/53 All tests passed!`**，零既有测试改动。
- **边界声明**：仅限云端 Linux 静态检查与串行 Flutter 测试口径；不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、六端全量完成或直接 RTC 可用（`directRtcAvailable == false` 保持不变）。
