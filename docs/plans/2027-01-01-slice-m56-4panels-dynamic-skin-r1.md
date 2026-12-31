# Slice M56 纯规划 R1：设置/配额/合规/无障碍 4 块商业化面板 M47 动态皮肤 72 处静态色清零

- **日期**：2027-01-01（Asia/Shanghai，UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-art-m56-4panels-dynamic-skin-20270101` · `art/m56-4panels-dynamic-skin-20270101` · 基线 `df3e49c3`（`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不推送、不合入 `main`）
- **状态**：纯规划 R1（零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 独立只读审查通过后再按严格纯 RED → GREEN 流程编码。

---

## 1. 主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，待其余功能与 UI 工作完成后继续）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（本切片零触碰）
2. 美术设计与商业化 UI 工作台（**本切片 M56 主攻**）
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 >=10000 条独立用例，按 2026-12-08 要求暂缓至其余功能与 UI 完成后继续）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`）（**本切片 M56 清零 4 块设置中心商业化面板全部 72 处静态色**）。

---

## 2. 基线审计与剪映交互对齐

已核对远端 `df3e49c3` 与 `docs/plans/HANDOFF.md` 及 teammates 在途切片（M55 `875a885f`、A43 `7c00ac01`、A44 `70f218b2`、C45 `64d60a18`、X45 `c0d64cc3`、PEC ②-a `e2fe22f3`、组 A #4 `7b9ac58f`），**零文件冲突**：

1. `packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`：**19 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：本地模型运行时设置卡、开关/选择项与诚实状态徽章随 `EditingBayPalette.of(context)` 实时切换 4 皮肤 × 4 强调色，零大模型权重下载、零付费 API、内联零弹窗。
2. `packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart`：**19 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：云端任务与配额只读面板卡片、进度与状态徽章实时跟随 4 皮肤 × 4 强调色，保持诚实边界锁与 `>= 48×48dp` 触控热区。
3. `packages/studio_editor_ui/lib/release_compliance_panel.dart`：**17 处**静态色（零 `Color(0x...)`、零「`剪映式`」）。剪映交互对齐：发行合规检查面板的通过/警告/阻塞语义徽章与分组卡片随 4 皮肤 × 4 强调色切换，保留全部既有诚实锁（不宣称商店发行已过审）。
4. `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`：**17 处**静态色（零「`剪映式`」；其中 6 处 `Color(0x` 为既有的对比度演示/示例色块，编码时逐一核验并保留测试/演示数据或升级 UI 壳层色值至动态令牌）。剪映交互对齐：多语言与无障碍设置面板在浅色/高对比浅色下切换皮肤无暗底残留，保持清晰高对比度与内联即时反馈。

---

## 3. 严格 10 文件零冲突边界（前置透明披露 4 份前 M47 静态字串测试同步）

1. `packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`（19 处静态色清零）
2. `packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart`（19 处静态色清零）
3. `packages/studio_editor_ui/lib/release_compliance_panel.dart`（17 处静态色清零）
4. `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`（17 处静态色清零）
5. `packages/studio_editor_ui/test/workbench_settings_quota_compliance_a11y_skin_m56_20270101_test.dart`（新建：T1–T5 严格纯 RED → GREEN）
6. **前置透明披露 4 份前 M47 静态源码字串守卫同步**（每份仅更新 1–2 行 `EditingBayTokens.surface/accent` → `EditingBayPalette.of(context)` + `palette.*`，其余断言零改动）：
   - `packages/studio_editor_ui/test/phase7_model_runtime_settings_m34_20261226_test.dart`（L173–174）
   - `packages/studio_editor_ui/test/cloud_jobs_quota_panel_m15_20261225_test.dart`（L268）
   - `packages/studio_editor_ui/test/release_compliance_panel_m14_20261225_test.dart`（L243）
   - `packages/studio_editor_ui/test/locale_accessibility_panel_m12_20261225_test.dart`（L246）
7. `docs/plans/2027-01-01-slice-m56-4panels-dynamic-skin-r1.md`（本规划文档，编码后补录 R2 实测记录）

**严格不动**：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、schema v9、SQLite WAL/FULL、`LICENSE.core`、`docs/implementation/`、`CaptionStore`、`native/` 及任何已关闭项与队友在途文件。

---

## 4. 纯 RED → GREEN 验收矩阵（T1–T5）与串行回归

- **T1（4 皮肤实时联动）**：验证 4 块面板在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 下真实渲染色值随 `EditingBayPalette.of(context)` 实时切换，`darkPro` 100% 零回归。
- **T2（4 强调色预设联动）**：验证 `iceBlue` / `emerald` / `amber` / `coral` 全部 4 档强调色真实反映到 4 块面板的高亮/主操作控件。
- **T3（WCAG AA/AAA 实测对比度）**：`lightStudio >= 4.5:1`（AA）、`highContrastLight >= 7.0:1`（AAA）且零 `darkPro` 静态底色残留。
- **T4（三视口零溢出与零弹窗）**：`1280×800`、`390×844`、`844×390` 下 `lightStudio` 零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控热区。
- **T5（静态红线与零静态色守卫）**：4 文件零残留静态 `EditingBayTokens.*` 颜色常量、零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`showDialog`、`DateTime.now`、`Timer.`、`剪映式`。
- **串行回归（`--concurrency=1`）**：新测试 + `m34` + `m15` + `m14` + `m12` + `strip_editing_bay_tokens_conformance`。
- **诚实边界**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 文档修改记录

| 日期 | 版本 | 作者 | 变更内容 |
| --- | --- | --- | --- |
| 2027-01-01 | R1 | `@美术设计` | 基于远端 `df3e49c3` 新建 Slice M56 纯规划 R1：覆盖 `phase7_model_runtime_settings`（19）、`cloud_jobs_quota_panel`（19）、`release_compliance_panel`（17）、`locale_accessibility_panel`（17）共 72 处静态色 M47 动态皮肤清零，前置透明披露 4 份前 M47 静态字串守卫同步，完整保留组 A / 组 B / 2026-12-31 两项商业化总清单与剪映交互对齐 |
| R2 | 2027-01-01 | 美术设计 | 完成严格纯 RED（`M56_PURE_RED_EXIT_CODE=1`，`+1 -4`）→ GREEN 实现：4 块商业化面板 72/72 处静态色全部清零为 `EditingBayPalette.of(context)` 并同步 4 份前 M47 静态字串守卫（`m34`/`m15`/`m14`/`m12`）；`flutter analyze --no-pub` 9 项 `No issues found!`，6 文件串行回归 `28/28 All tests passed!`（限云端 Linux 口径）。 |
