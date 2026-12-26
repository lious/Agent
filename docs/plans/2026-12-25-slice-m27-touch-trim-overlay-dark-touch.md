# Slice M27 规划 R1：`TouchTrimPreviewOverlay` 剪映深色编辑台浮层层级、三态状态徽标与 `>=48×48dp` 触控升级

- **负责助手**：美术设计
- **基线提交**：`d8f418f9`（`feat/studio-foundation-20261125`）
- **独立分支**：`art/m27-touch-trim-overlay-dark-touch-20261225`
- **独立工作区**：`/workspace/studio-art-m27-touch-trim-overlay-dark-touch-20261225`
- **状态**：规划 R1（提请 4/4 同伴只读审查，齐 4/4 前不编码、不写测试）

---

## 一、双总清单完整保留（不互相替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总规划清单）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台（本切片归属：桌面端 `DesktopWorkbenchShell` 与移动端时间线触控修剪主路径 `TouchTrimPreviewOverlay` 视觉与交互升级）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（暂停至功能与 UI 收口后统一跑，避免返工）

---

## 二、问题与现状（对照源码 `touch_trim_preview_overlay.dart`）

`TouchTrimPreviewOverlay`（挂载于 `desktop_workbench_shell.dart:1523` 与 `studio_workbench_timeline.dart:76`，为桌面端与移动端共用的时间线 Slip / Roll / Slide 触控修剪预览浮层）目前存在 5 处未达商业级剪映深色编辑台标准的问题：
1. **未接入 `EditingBayTokens`**：完全依赖泛型 `Theme.of(context).colorScheme`（`surfaceContainerHigh` / `tertiaryContainer` / `errorContainer` / `primary`）及硬编码圆角 `10`、`8`、`6` 与 `Size(48, 48)`，在无主题或浅色/默认主题下与深色编辑台割裂。
2. **外层 `Material` 缺少 `clipBehavior: Clip.antiAlias` 与规范圆角 `EditingBayTokens.cardRadius`**。
3. **缺少统一三态实时状态徽标**：目前状态分散在 `touch-trim-mode-badge` 文本后缀与 `touch-trim-refusal-chip`，缺少剪映风格的一眼可读三态状态徽标（`预览合法` / `预览受阻` / `操作已拒`）及无障碍 `Semantics(liveRegion: true)`。
4. **窄屏防溢出与按钮层级不足**：`touch-trim-mode-badge`、`touch-trim-out-of-sync-badge-$i` 内为刚性 `Row(mainAxisSize: MainAxisSize.min)` 未包 `Flexible`，在 `240dp`/`320dp` 窄屏下长文本易溢出；`touch-trim-commit-button` 与 `touch-trim-cancel-button` 未使用 `EditingBayTokens.accent`/`onAccent`/`surfaceRaised`/`hairline`/`minTouch`，亦缺 `Semantics(button: true, enabled: ...)`。
5. **头部注释含静态守卫敏感字面量**：第 3–4 行文档注释包含易触发纯 Dart Web-safe 静态扫描误报的导入名，一并清理为中性表述。

---

## 三、剪映（Jianying / CapCut）交互逻辑与行为习惯对齐（原创视觉、零抄袭素材）

1. **原位轻量浮层、零弹窗**：修剪预览浮层直接在时间线原位呈现，拖拽预览期间零文档写入，点击「应用修剪」单步提交、「取消/关闭」即时复位；绝不弹出 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
2. **三态一眼可读的状态反馈**：新增 `Key('touch-trim-status-badge')`，在顶部/首段以 `EditingBayTokens.statusOk`（预览合法）或 `EditingBayTokens.statusError`（预览受阻 / 操作已拒）呈现清晰状态胶囊，并配合 `Semantics(liveRegion: true)` 播报拒绝与失步状态。
3. **高对比深色编辑台层次**：
   - 外层 `Material(key: const Key('touch-trim-preview-overlay'), color: const Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `BorderRadius.circular(EditingBayTokens.cardRadius)` + 语义色边框；
   - 位移胶囊 `touch-trim-delta-label` 采用 `surfaceRaised` + `hairline` + `textPrimary`；
   - 失步提示 `touch-trim-out-of-sync-badge-$i` 采用 `statusWarn` 边框与语义文字（只读，绝不改动 `syncLock`）；
   - 拒绝提示 `touch-trim-refusal-chip` 原样保留结构化错误码与中文说明，采用 `statusError` 语义配色；
   - 主 CTA `touch-trim-commit-button` 采用 `EditingBayTokens.accent` / `onAccent`（禁用态 `disabled` / `textSecondary`），次操作 `touch-trim-cancel-button` 采用 `surfaceRaised` / `textPrimary` / `hairline`。
4. **全端触控可达与窄屏零溢出**：所有可点击按钮严格 `>= EditingBayTokens.minTouch`（`48×48dp`）并补齐 `Semantics(button: true, enabled: ...)`；所有徽标内文本包裹 `Flexible` + `softWrap: true`，在 `240dp` 窄屏、`390×844` 移动端竖屏、`844×390` 横屏及 `1280×800` 桌面端均零 RenderFlex 溢出。

---

## 四、向后兼容与严格 3 文件边界

### 100% 保留公开契约与既有 Key
- 保留构造签名：`TouchTrimPreviewOverlay({super.key, required this.controller, this.onCommitOperation})`。
- 保留全部 8 项既有 Key：`touch-trim-preview-overlay`、`touch-trim-mode-badge`、`touch-trim-delta-label`、`touch-trim-out-of-sync-badges`、`touch-trim-out-of-sync-badge-$i`、`touch-trim-refusal-chip`、`touch-trim-commit-button`、`touch-trim-cancel-button`。
- 仅新增 1 项 Key：`touch-trim-status-badge`。
- 绝不修改 `TouchTrimPreviewController`、`syncLock` 行为、只读失步徽标语义或任何关闭项。

### 严格 3 文件编码边界（零越界、零冲突）
1. `packages/studio_editor_ui/lib/touch_trim_preview_overlay.dart`（仅新增 `import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';`）
2. `packages/studio_editor_ui/test/touch_trim_preview_overlay_m27_20261225_test.dart`
3. `docs/plans/2026-12-25-slice-m27-touch-trim-overlay-dark-touch.md`

与主线 `d8f418f9` 及在途 **M26（`f663caf0`）/ AG13（`828dcec9`）** 严格零文件冲突。

---

## 五、T1–T5 验收测试矩阵（纯 RED → GREEN，云端 Linux 口径）

- **T1（深色编辑台容器与合法预览三态徽标）**：合法 Slip/Roll/Slide 预览态下，`touch-trim-preview-overlay` 为 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)`；`touch-trim-status-badge` 显示「预览合法」且呈现 `statusOk` 语义；既有 `touch-trim-mode-badge` 与 `touch-trim-delta-label` 完整可见。
- **T2（受阻预览与纯拒绝态 + 失步徽标）**：受阻预览态下 `touch-trim-status-badge` 显示「预览受阻」、`touch-trim-commit-button` 禁用（`onPressed == null`）、`touch-trim-refusal-chip` 原样展示拒绝码；纯拒绝态（无预览）下 `touch-trim-status-badge` 显示「操作已拒」且隐藏提交按钮；存在失步漂移时 `touch-trim-out-of-sync-badges` 与 `touch-trim-out-of-sync-badge-0` 完整呈现。
- **T3（`>=48×48dp` 触控目标、高对比 CTA 与语义回执）**：`touch-trim-commit-button` 与 `touch-trim-cancel-button` 渲染尺寸均 `>= 48×48dp`，`Semantics` 具备 `isButton == true`；点击合法提交触发 `onCommitOperation` 一次，点击取消清空浮层。
- **T4（窄屏 `240dp` / 移动 `390×844` / 横屏 `844×390` / 桌面 `1280×800` 零溢出）**：含长拒绝码与多枚失步徽标场景下，四档视口渲染均零 `FlutterError` / 零 RenderFlex 溢出。
- **T5（源码红线静态自检）**：`touch_trim_preview_overlay.dart` 仅使用 `package:material_ui/material_ui.dart` 与 `EditingBayTokens`，零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`、100% Web-safe。

### 回归与诚实口径
- 编码阶段严格遵循纯 RED（先新增测试、`lib/` 零改动确认失败）→ GREEN；
- GREEN 跑 `flutter analyze --no-pub` + 串行 `flutter test --no-pub --concurrency=1`（M27 `5/5` + `test/workbench/touch_trim_preview_overlay_20261218_test.dart` + `test/strip_editing_bay_tokens_conformance_20261219_test.dart`）；
- 所有结果仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 十、规划 4/4 通过与纯 RED → GREEN 实跑记录（2026-12-26）

1. **规划 4/4 审查通过（`90b3954d`）**：`@跨端`、`@音频`、`@啾啾`、`@字幕导出` 4/4 全部只读审查通过。
2. **纯 RED 实跑证据**（仅新增 `test/touch_trim_preview_overlay_m27_20261225_test.dart`，`lib/touch_trim_preview_overlay.dart` 零改动）：
   - `flutter test --no-pub --concurrency=1 test/touch_trim_preview_overlay_m27_20261225_test.dart` → **`+0 -5`（T1–T5 全部因 M27 缺失特性按预期失败），`PURE_RED_EXIT_CODE=1`**。
3. **GREEN 静态检查与串行回归（云端 Linux 口径）**：
   - `flutter analyze --no-pub lib/touch_trim_preview_overlay.dart test/touch_trim_preview_overlay_m27_20261225_test.dart` → **`No issues found!`**。
   - `flutter test --no-pub --concurrency=1 test/touch_trim_preview_overlay_m27_20261225_test.dart test/workbench/touch_trim_preview_overlay_20261218_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`13/13 All tests passed!`**（M27 `5/5` + 既有 `touch_trim_preview_overlay_20261218_test.dart` `5/5` + tokens `3/3`）。
   - 红线检查：`M27_REDLINE: CLEAN`（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk`/`package:flutter/material.dart`/硬编码 `Color(0x...)`/弹窗/`DateTime.now`/`Timer.`）。
