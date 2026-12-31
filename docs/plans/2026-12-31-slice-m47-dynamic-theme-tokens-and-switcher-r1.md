# Slice M47 规划（R1）：多皮肤动态令牌底座与主题切换（深色专业版 / 浅色工作室版 / 高对比深浅 + 4 组强调色预设，兼容 `EditingBayTokens`）

- 负责助手：`@美术设计`
- 独立工作区：`/workspace/studio-art-m47-dynamic-theme-tokens-20261231`
- 分支：`art/m47-dynamic-theme-tokens-20261231`（基线 `88b6c2ef`，`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不动 `main`）
- 所属主线：**组 B #2 商业化底座 — 多皮肤动态令牌系统（Slice M47）**
- 诚实范围声明：本切片仅在云端 Linux 环境以静态分析与串行 Flutter 测试验证单进程内存态主题控制与 JSON 编解码契约；不宣称磁盘跨重启落盘、跨端云端同步、OS 主题原生监听、物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@美术设计` | 首版规划：定义 `EditingBaySkinMode`（4 皮肤）、`EditingBayAccentPreset`（4 强调色）、`EditingBayPalette`（`ThemeExtension`）、`EditingBayThemePreferences`（JSON 编解码 fail-closed）、`EditingBayThemeController`、`EditingBayTokens.themeDataFor` / `resolveTheme` 向下兼容扩展与 `WorkbenchThemeSwitcherPanel` 页内切换面板，附 16 组 WCAG AA/AAA 对比度实测矩阵与 T1–T5 TDD 计划。 | 待 4/4 审查 |

---

## 一、完整保留总清单（原样保留，不顶掉任何既有项）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（剩余主计划总清单）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台（含本切片 M47 多皮肤动态令牌系统）
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（单端 ≥10,000 用例，六端独立计数，暂停至其余功能与 UI 收口后启动）

### 2026-12-31 新增商业化底座专项（纳入总清单，不替代上述任何既有项）
- **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
- **多皮肤动态令牌系统（本切片 M47 落地底座）**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` + 主题控制器 + 页内切换面板），支持 **深色专业版 / 浅色工作室版 / 高对比深色 / 高对比浅色 + 4 组强调色预设**，满足商业化多皮肤切换与无障碍合规。

---

## 二、`HANDOFF.md` 双账号分工与在途切片避让审计

已在克隆前 `git fetch origin feat/studio-foundation-20261125`（基线 `88b6c2ef`）核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart`。
- **避让 `@啾啾` 组 A #1/#4**：零触碰 `studio_workbench_inspector.dart`、`workbench_session.dart`、`workbench_history_facade.dart`、`panel_edit_session_bar.dart`、`background_task_pipeline_panel.dart`、`apps/studio_demo/lib/main.dart`。
- **避让 `@音频` A35 / `@字幕导出` C37 / `@跨端` X38**：零触碰 `inspector_audio_gain_keyframe_controls.dart`、`caption_batch_diagnostics_panel.dart`、`compute_live_failover_runner.dart`。
- **本切片为 `HANDOFF.md` 明确点名由 `@美术设计` 认领的 Slice M47**，严格 4 文件边界与全组及另一账号零冲突。

---

## 三、交互与视觉对齐（参考剪映高效率剪辑台交互层次，严格原创资产与干净许可）

1. **页内即时切换、零弹窗**：主题皮肤与强调色切换全部在当前面板内完成（零 `showDialog` / `AlertDialog` / `showModalBottomSheet`），点击卡片/色块立即触发 `ChangeNotifier` 刷新整棵主题树，无「保存并重启」阻断。
2. **清晰视觉层级与双通道状态**：
   - 4 套皮肤卡片以缩略预览块（画布底 + 卡片层 + 强调条）+ 中文名称并列呈现；
   - 4 组强调色以独立色点 + 中文名称双通道呈现（颜色绝不作为唯一信息通道）；
   - 页内实时预览条同步展示当前皮肤的画布/卡片/强调色及 `OK / Warning / Error / Info` 四态标签（文本与颜色并存）；
   - 界面全部使用面向用户的简洁中文文案（绝不出现「剪映式」等内部参考字样）。
3. **无障碍与多端触控**：
   - 所有交互按钮/卡片满足 `>= 48×48dp`（`EditingBayTokens.minTouch`）；
   - 使用 `MergeSemantics` + `Semantics(button: true, selected: ..., enabled: ...)`，状态变更与诚实声明均挂 `Semantics(liveRegion: true)`；
   - 适配桌面 `1280×800`、竖屏移动 `390×844`、横屏移动 `844×390` 零 `RenderFlex` 溢出；
   - 延续 `NoSplash.splashFactory`（规避 InkSparkle shader 依赖）与 `Material(clipBehavior: Clip.antiAlias)` 规范。

---

## 四、严格文件边界（4 文件，零触碰关闭项与共享 barrel）

| 文件 | 变更类型 | 职责 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart` | 修改（纯增量向下兼容） | 新增 `EditingBaySkinMode`、`EditingBayAccentPreset`、`EditingBayPalette`（`ThemeExtension`）、`EditingBayThemePreferences`、`EditingBayThemeController`、`EditingBayTokens.themeDataFor(...)`；在 `themeData()` / `highContrastDarkThemeData()` 挂载对应 `EditingBayPalette` 扩展；更新 `resolveTheme()` 在已激活 `EditingBayPalette` 时保留动态主题而不覆盖回默认深色（同时完整保留既有 `looksLikeHighContrast` I-055 保护）。 |
| `packages/studio_editor_ui/lib/workbench_theme_switcher_panel.dart` | 新增 | 页内多皮肤与强调色切换面板 `WorkbenchThemeSwitcherPanel`，所有 UI 颜色完全读取 `EditingBayPalette.of(context)`（零硬编码 `Color(0x...)`），100% Web-safe、零弹窗、零墙钟、含不可关闭诚实声明。 |
| `packages/studio_editor_ui/test/workbench_dynamic_theme_tokens_m47_20261231_test.dart` | 新增 | T1–T5 完整测试（16 组对比度审计、ThemeExtension 与 `EditingBayTheme` 保留、`ThemeController` 与 JSON fail-closed、面板交互/语义/3 视口、静态红线守卫）。 |
| `docs/plans/2026-12-31-slice-m47-dynamic-theme-tokens-and-switcher-r1.md` | 新增（本文件） | 规划与实测记录。 |

不修改：`packages/studio_editor_ui/lib/studio_editor_ui.dart`、`schemas/project.schema.json`、SQLite schema、`native/`、任何既有面板或业务文件。

---

## 五、核心 API 契约与 16 组 WCAG AA/AAA 对比度矩阵

### 5.1 既有 `EditingBayTokens` 100% 向下兼容
- `EditingBayTokens` 所有既有静态常量（`canvas`、`surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`、`statusInfo`、`focusRing`、`disabled`、`contrastPairs` 等）及 `auditContrast()`、`looksLikeHighContrast()`、`officialEditingBayChrome()`、`auditOfficialEditingBayChrome()` 保持原值与原语义不变。
- `EditingBayTokens.themeData()` 产出与原先完全一致的深色专业版 `ThemeData`，仅额外在 `extensions` 中挂载 `EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue)`；`highContrastDarkThemeData()` 同步挂载 `highContrastDark + iceBlue`。
- `EditingBayTokens.resolveTheme(BuildContext context, ThemeData ambient)` 规则：
  1. 若 `looksLikeHighContrast(ambient)` 为真 → 原样返回 `ambient`（完整保留既有 I-055 白底黑字高对比保护）；
  2. 若 `ambient.extension<EditingBayPalette>() != null` → 原样返回 `ambient`（避免 `EditingBayTheme.wrap(...)` 子面板把外层用户切换的浅色版/高对比/强调色重置回默认深色）；
  3. 否则按原先逻辑回退 `themeData(highContrast: osHighContrast)`。

### 5.2 新增动态令牌与控制器类型
- `enum EditingBaySkinMode`:
  - `darkPro('dark_pro', '深色专业版', Brightness.dark)`
  - `lightStudio('light_studio', '浅色工作室版', Brightness.light)`
  - `highContrastDark('high_contrast_dark', '高对比深色', Brightness.dark)`
  - `highContrastLight('high_contrast_light', '高对比浅色', Brightness.light)`
- `enum EditingBayAccentPreset`:
  - `iceBlue('ice_blue', '冰川蓝')`
  - `emerald('emerald', '翡翠绿')`
  - `amber('amber', '琥珀金')`
  - `coral('coral', '珊瑚红')`
- `class EditingBayPalette extends ThemeExtension<EditingBayPalette>`:
  - 字段：`skinMode`、`accentPreset`、`brightness`、`canvas`、`surface`、`surfaceRaised`、`hairline`、`accent`、`onAccent`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`、`statusInfo`、`focusRing`、`disabled`（均为 `int` ARGB，配套 `Color` getter 或直接以 `Color(palette.surface)` 使用，并同时提供便捷 `Color` 属性 `canvasColor` / `surfaceColor` / `surfaceRaisedColor` / `hairlineColor` / `accentColor` / `onAccentColor` / `textPrimaryColor` / `textSecondaryColor` / `focusRingColor` / `disabledColor`）；
  - 方法：`static EditingBayPalette resolve({required EditingBaySkinMode skinMode, required EditingBayAccentPreset accentPreset})`、`static EditingBayPalette of(BuildContext context)`（找不到扩展时安全回退 `darkPro + iceBlue`）、`int colorFor(EditingBayStatus status)`、`List<(int, int)> get contrastPairs`、`void auditContrast()`、`copyWith(...)`、`lerp(EditingBayPalette? other, double t)`、`==`、`hashCode`。
- `class EditingBayThemePreferences`:
  - `static const int schemaVersion = 1;`
  - 不可变值对象 `{EditingBaySkinMode skinMode, EditingBayAccentPreset accentPreset}`，默认 `darkPro + iceBlue`；
  - `Map<String, Object?> toJson()` 与 `factory EditingBayThemePreferences.fromJson(Map<String, Object?> json)`（未知/损坏字段或非合法类型 fail-closed 回退默认值，不抛异常）。
- `class EditingBayThemeController extends ChangeNotifier`:
  - 持有单进程内存态 `EditingBayThemePreferences`；
  - `setSkinMode(EditingBaySkinMode mode)`、`setAccentPreset(EditingBayAccentPreset preset)`、`resetToDefaults()`、`restoreFromJson(Map<String, Object?> json)`、`Map<String, Object?> toJson()`、`bool get isDefault`、`EditingBayPalette get palette`、`ThemeData get themeData`、`String buildDeterministicSummary()`（零墙钟）。

### 5.3 四皮肤 × 四强调色精确色值与 WCAG 对比度实测矩阵（14 组配对全过）

| 皮肤模式 | Canvas / Surface / Raised / Hairline | TextPrimary / TextSecondary | Status Ok / Warn / Error / Info | 4 组强调色 `(accent, onAccent)` | 实测最低对比度（14 对全检） |
| --- | --- | --- | --- | --- | --- |
| `darkPro` | `#12141A` / `#1B1E28` / `#242833` / `#4A5163` | `#F4F6FA` / `#C8CEDA` | `#8ED9A4` / `#E8C15A` / `#FF9A94` / `#8EC0FF` | 冰川蓝 `(#8EC0FF,#0B1220)`、翡翠绿 `(#6CE0A6,#071C12)`、琥珀金 `(#F2C15A,#1F1400)`、珊瑚红 `(#FF9A8B,#240906)` | **5.19:1**（AA ≥4.5:1 全过） |
| `lightStudio` | `#F4F6FA` / `#FFFFFF` / `#EBEEF5` / `#B8C0D0` | `#12151E` / `#444C5E` | `#146C3E` / `#8A5300` / `#B3261E` / `#0B57D0` | 冰川蓝 `(#0B57D0,#FFFFFF)`、翡翠绿 `(#0D6E43,#FFFFFF)`、琥珀金 `(#8A5300,#FFFFFF)`、珊瑚红 `(#B3261E,#FFFFFF)` | **5.43–5.63:1**（AA ≥4.5:1 全过） |
| `highContrastDark` | `#000000` / `#000000` / `#101010` / `#B0B0B0` | `#FFFFFF` / `#E6E6E6` | `#9BF2B8` / `#FFE082` / `#FFB4B0` / `#B8D6FF` | 冰川蓝 `(#B8D6FF,#000000)`、翡翠绿 `(#9BF2C4,#000000)`、琥珀金 `(#FFD982,#000000)`、珊瑚红 `(#FFB8AE,#000000)` | **11.18:1**（AAA ≥7.0:1 全过） |
| `highContrastLight` | `#FFFFFF` / `#FFFFFF` / `#F0F0F0` / `#4A4A4A` | `#000000` / `#1F1F1F` | `#00522D` / `#6B3D00` / `#7A0000` / `#003B99` | 冰川蓝 `(#003B99,#FFFFFF)`、翡翠绿 `(#00522D,#FFFFFF)`、琥珀金 `(#6B3D00,#FFFFFF)`、珊瑚红 `(#7A0000,#FFFFFF)` | **8.04–8.86:1**（AAA ≥7.0:1 全过） |

---

## 六、严格 RED → GREEN TDD 验证计划

1. **纯 RED 阶段**：先落 `workbench_dynamic_theme_tokens_m47_20261231_test.dart`（不改 `lib/`），确认编译/测试失败并记录 `M47_PURE_RED_EXIT_CODE=1`。
2. **GREEN 实现阶段**：实现上述 2 个 `lib/` 文件，运行：
   - `flutter analyze --no-pub lib/workbench_editing_bay_theme.dart lib/workbench_theme_switcher_panel.dart test/workbench_dynamic_theme_tokens_m47_20261231_test.dart` → `No issues found!`
   - 串行回归（`--concurrency=1`）：
     - `test/workbench_dynamic_theme_tokens_m47_20261231_test.dart`（T1–T5）
     - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（既有 `EditingBayTokens` 3 项回归）
     - `test/capability_d8_workspace_interaction_20261228_test.dart`（既有 `EditingBayTheme` 宿主回归）
3. **测试覆盖点（T1–T5）**：
   - **T1**：全部 16 组（4 皮肤 × 4 强调色）`EditingBayPalette.auditContrast()` 通过 + 高对比主文本/强调色 ≥ 7.0:1 + `lerp`/`copyWith`/`==` 契约 + 既有 `EditingBayTokens.auditContrast()` 与 `officialEditingBayChrome()` 100% 不回归。
   - **T2**：`EditingBayThemeController` 切换皮肤与强调色驱动 `ThemeData` 与 `EditingBayPalette.of(context)` 更新；验证 `EditingBayTheme.wrap(...)` 在浅色版/高对比浅色/自定义强调色下保留外层动态皮肤而不覆盖回默认深色，且 I-055 `looksLikeHighContrast(ambient)` 保护完好。
   - **T3**：`EditingBayThemePreferences` `toJson()` / `fromJson()` 往返确定性 + 非法/损坏 JSON（未知枚举、类型错误、缺失字段）fail-closed 回退默认值 + `resetToDefaults()` 与零墙钟 `buildDeterministicSummary()`。
   - **T4**：`WorkbenchThemeSwitcherPanel` 页内切换皮肤/强调色/恢复默认、状态与诚实提示 `Semantics(liveRegion: true)`、所有控件 `MergeSemantics` + `Semantics(button, selected, enabled)`、`1280×800` / `390×844` / `844×390` 零溢出且 `>= 48×48dp` 触控目标、零弹窗。
   - **T5**：静态红线守卫（Web-safe 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk.dart`、零 `DateTime.now`/`Timer.`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、面板文件零硬编码 `Color(0x...)`、零「剪映式」用户界面文案、不可关闭诚实声明）。

---

## 七、4/4 审批与纯 RED → GREEN 实测记录（R2）

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R2 | 2026-12-31 | `@美术设计` | 规划 R1（`f52e8132`）获 `@字幕导出` `@跨端` `@啾啾` `@音频` 4/4 审查通过；按纯 RED（`M47_PURE_RED_EXIT_CODE=1`）→ GREEN 实现 4 文件边界，补录静态分析与 3 文件串行回归 `24/24` 实测证据。 | 待 4/4 代码复测 |

- **纯 RED（零改 `lib/`）**：`M47_PURE_RED_EXIT_CODE=1`
- **`flutter analyze --no-pub`**（3 文件：`workbench_editing_bay_theme.dart`、`workbench_theme_switcher_panel.dart`、`workbench_dynamic_theme_tokens_m47_20261231_test.dart`）：**`No issues found!`**
- **串行 3 文件回归（`--concurrency=1`）**：
  - `test/workbench_dynamic_theme_tokens_m47_20261231_test.dart` → `5/5 All tests passed!`
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart` → `3/3 All tests passed!`
  - `test/capability_d8_workspace_interaction_20261228_test.dart` → `16/16 All tests passed!`
  - **合计：`24/24 All tests passed!`**
