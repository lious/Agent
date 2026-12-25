# Slice M25 规划 R1：检视器圆形虹膜擦除转场（G9 Iris Wipe）深色编辑台层级、方向微缩示意与 ≥48dp 触控升级

- **日期**：2026-12-25
- **负责人**：美术设计
- **独立工作区**：`/workspace/studio-art-m25-inspector-iris-wipe-dark-touch-20261225`
- **分支**：`art/m25-inspector-iris-wipe-dark-touch-20261225`
- **基线提交**：`f1cf8789`（`feat/studio-foundation-20261125`）
- **状态**：规划 R1（待 4/4 独立只读审查，齐 4/4 前不编码）

---

## 0. 两组总清单（完整保留，互不替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总计划）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

### 1.1 现状问题（实读源码确认）
`packages/studio_editor_ui/lib/inspector_iris_wipe_controls.dart`（228 行，公开 Widget `InspectorIrisWipeTransitionControls`）是桌面与移动端主路径检视器「动效」页（`professional_workbench_panels.dart`）中紧邻 G8 Dip to Color（M23 已收口）的 G9 圆形虹膜擦除转场控件（`studio.fx/irisWipeTransition@1.0.0`），也是目前检视器转场控件中仍未接入 `EditingBayTokens`（`tok=0`）的控件之一。当前存在以下视觉与交互断层：
1. **无深色卡片容器与令牌分层**：当前仅使用裸 `Column` + `Divider()` 与默认 `Theme.of(context).colorScheme`，尚未使用 `EditingBayTokens`（`tok=0`），与已完成升级的 M21（Push/Slide/Wipe）、M22（Dissolve/LumaWipe/ClockWipe/Zoom）及 M23（Dip to Color）存在明显视觉断层。
2. **缺少直观方向示意与时长快捷预设**：`中心展开（open）` 与 `中心收合（close）` 仅有纯文字按钮，缺少剪映转场面板式的方向微缩示意与常用对称帧数快捷胶囊，用户每次调时长都必须手动逐栏输入前后帧数。
3. **热区与状态反馈未绑定统一令牌**：`_touch = Size(48, 48)` 为手写常量而非 `EditingBayTokens.minTouch`；头部缺少实时启用状态徽标；成功（`inspector-iris-status`）与拒绝/错误（`inspector-iris-error`）提示仅为无底色纯文本，辨识度偏弱。

### 1.2 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐（完全原创视觉与干净许可）
1. **深色高对比转场卡片容器**：整块 `inspector-iris-section` 包裹在 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `1px` 圆角边框（`BorderRadius.circular(EditingBayTokens.cardRadius)`，已启用为 `accent`，未启用为 `hairline`），与 M21–M23 检视器卡片保持 100% 视觉一致，零硬编码 `Color(0x...)`。
2. **响应式头部 + 实时状态徽标**：头部采用响应式 `Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4)`，新增 `Key('inspector-iris-status-badge')` 实时显示「已启用 · 中心展开」/「已启用 · 中心收合」（`accent`/`onAccent`）或「未添加」（`surfaceRaised`/`textSecondary`），在 `240dp` 窄检视器与 `1280×800` / `390×844` / `844×390` 三视口零溢出。
3. **原创虹膜方向微缩预览示意卡**：新增 `Key('inspector-iris-preview')`（`surfaceRaised` 圆角卡片），用纯 Flutter 几何光圈示意直观区分 `open`（中心向外展开光圈）与 `close`（外框向中心收合光圈），并实时汇总当前前后帧数与总帧数（例如 `前 6f + 后 6f = 共 12f`）；输入非法或双零时原位给出 `statusWarn` 提示，零弹窗。
4. **对称时长快捷预设胶囊 + 统一 `>=48×48dp` 触控**：新增 3 枚常用对称帧数预设按钮（`inspector-iris-preset-4` `4+4f`、`inspector-iris-preset-6` `6+6f`、`inspector-iris-preset-12` `12+12f`），点击原位回填前后帧数输入框并高亮当前匹配项；全部交互按钮（模式双态、时长预设、主 CTA `应用虹膜擦除`、`移除 Iris`）统一采用 `EditingBayTokens.minTouch`（`48.0`）最小触控热区，主 CTA 使用 `accent`/`onAccent` 高对比样式。
5. **语义化原位结果条与诚实规则提示、零弹窗**：成功反馈（`inspector-iris-status`，严格保留 `Text` 组件类型）置于 `EditingBayTokens.statusOk` 语义容器，拒绝/错误反馈（`inspector-iris-error`，严格保留 `Text` 组件类型）置于 `EditingBayTokens.statusError` 语义容器；保留既有互斥拒绝码与「不附加转场音频淡化」边界说明，全程零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`，零 `DateTime.now`/`Timer.`。

---

## 2. 严格文件范围与零冲突边界（编码严格 3 文件）

1. `packages/studio_editor_ui/lib/inspector_iris_wipe_controls.dart`
   - 仅新增相对导入 `import 'workbench_editing_bay_theme.dart';`（100% Web-safe，零跨平台禁用包与 `package:flutter/material.dart`，并清理文件顶部注释中的禁用包字面量以避免静态红线误报）。
   - 100% 保留公开构造签名：`InspectorIrisWipeTransitionControls({super.key, required this.controller})`。
   - 100% 保留全部 11 项既有 Key 及既有 `Text`/`TextField` 类型契约：`inspector-iris-section`、`inspector-iris-pair`（`Text`）、`inspector-iris-state`（`Text`）、`inspector-iris-mode-open`、`inspector-iris-mode-close`、`inspector-iris-before`（`TextField`）、`inspector-iris-after`（`TextField`）、`inspector-iris-apply`、`inspector-iris-remove`、`inspector-iris-status`（`Text`）、`inspector-iris-error`（`Text`）。
   - 新增 5 个 UI Key：`inspector-iris-status-badge`、`inspector-iris-preview`、`inspector-iris-preset-4`、`inspector-iris-preset-6`、`inspector-iris-preset-12`。
   - 零硬编码 `Color(0x...)`，零 `DateTime.now`/`Timer.`，零弹窗。
2. `packages/studio_editor_ui/test/inspector_iris_wipe_controls_m25_20261225_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-25-slice-m25-inspector-iris-wipe-dark-touch.md`（本规划文档，完工后补录 4/4 与纯 RED → GREEN 证据）

### 红线与零冲突声明
- 不改动 `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`professional_workbench_controller.dart`、`professional_workbench_panels.dart`、`schemas/project.schema.json`、`native/`、`CaptionStore`、字幕导出/烧录、音频 I-023/V-024/Limiter、`syncLock`、跨端协议/直接 RTC 策略或任何已关闭项（含 `ExplicitSourceCaptionCrop`）。
- 与当前主线 `f1cf8789` 及在途 **M24（`24ea792e`）/ C18（`6af6c28e`）** 严格零文件冲突。

---

## 3. TDD 测试矩阵（齐 4/4 后先纯 RED 再转 GREEN）

- **T1（深色令牌卡片、实时状态徽标与方向微缩示意）**：验证 `inspector-iris-section` 使用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)`；`inspector-iris-status-badge` 初始为「未添加」，应用 `open` 后变为「已启用 · 中心展开」，切换 `close` 并应用后变为「已启用 · 中心收合」；`inspector-iris-preview` 随模式与帧数实时更新。
- **T2（窄检视器 `240dp` 与三视口 `1280×800` / `390×844` / `844×390` 零溢出）**：遍历窄宽度与三视口渲染，断言零 `RenderFlex` 溢出。
- **T3（`>=48×48dp` 触控热区）**：验证 `inspector-iris-mode-open`、`inspector-iris-mode-close`、`inspector-iris-preset-4`、`inspector-iris-preset-6`、`inspector-iris-preset-12`、`inspector-iris-apply`、`inspector-iris-remove` 全部满足 `width >= 48 && height >= 48`。
- **T4（对称时长预设联动、应用/移除、非法帧数拒绝与 11 项既有 Key 零回归）**：点击 `4+4f` / `12+12f` 预设验证输入框与 `inspector-iris-preview` 同步更新并成功写入文档；输入非法/双零帧数验证 `inspector-iris-error` 原位语义提示且不污染文档；移除后恢复「未添加」。
- **T5（源码静态红线守卫）**：扫描 `inspector_iris_wipe_controls.dart` 断言零 `package:flutter/material.dart`、零 `Color(0x...)`、零跨平台禁用包、零弹窗 API、零 `DateTime.now`/`Timer.`，且命中 `EditingBayTokens.surface`、`EditingBayTokens.minTouch` 与 `Clip.antiAlias`。

### 必跑既有回归集
- `packages/studio_editor_ui/test/inspector_iris_wipe_controls_m25_20261225_test.dart`
- `packages/studio_editor_ui/test/professional/inspector_iris_wipe_controls_20261218_test.dart`
- `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 诚实范围声明
本切片仅在云端 Linux 环境以 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 自审检查表
- [x] 两组总清单（组 A 五项 + 组 B 四项）完整保留，互不替代
- [x] 逐项写明剪映桌面/移动端交互逻辑对齐（深色卡片层级、状态徽标、原创方向微缩示意、对称时长预设、`>=48×48dp` 触控、原位零弹窗）
- [x] 严格 3 文件，100% Web-safe，与主线 `f1cf8789` 及在途 M24 / C18 零文件冲突
- [x] 100% 保留公开构造签名与全部 11 项既有 Key 及组件类型契约，未触碰任何已关闭项与红线

---

## 6. 规划 4/4 审查与纯 RED → GREEN 实跑证据

### 6.1 规划 R1（`6555f75c`）4/4 审查记录
- **音频**：通过 ✅
- **跨端**：通过 ✅
- **啾啾**：通过 ✅
- **字幕导出**：通过 ✅

### 6.2 云端 Linux 纯 RED → GREEN 实跑证据
- **纯 RED**：仅新增 `test/inspector_iris_wipe_controls_m25_20261225_test.dart`（`lib/` 零改动）运行 `flutter test --no-pub --concurrency=1` → **`+1 -4`（`PURE_RED_EXIT_CODE=1`）**，复现缺少 `Material(EditingBayTokens.surface, clipBehavior: Clip.antiAlias)`、`inspector-iris-preset-4` 与顶部注释字面禁用词。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/inspector_iris_wipe_controls.dart test/inspector_iris_wipe_controls_m25_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1`（M25 `5/5` + `professional/inspector_iris_wipe_controls_20261218_test.dart` `3/3` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`11/11 All tests passed!`**。
- **诚实范围重申**：仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
