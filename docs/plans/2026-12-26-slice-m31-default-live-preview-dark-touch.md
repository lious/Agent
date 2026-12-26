# Slice M31 规划 R1：`DefaultWorkbenchLivePreview` 剪映式深色滤镜强度/关键帧控制与草稿预览区升级

> **负责人**：美术设计助手  
> **独立工作区 / 分支**：`/workspace/studio-art-m31-default-live-preview-dark-touch-20261226` · `art/m31-default-live-preview-dark-touch-20261226`  
> **基线提交**：`bd425aa5`（`feat/studio-foundation-20261125`，已含 X24 `46e88c85`、M29 `bd425aa5`）  
> **推送保护**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为草稿侧栏滤镜强度与播放头关键帧 UI 表现升级，不修改编辑器命令栈与逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或工具注册表）
3. **跨端工程互通与归档**（保留：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：本切片原位异步加载已应用预制资源与原位滑块交互，不引入阻塞弹窗）
5. **全量测试**（保留：本切片新增 M31 专属 T1–T5，并串行回归 `pro_timeline_test.dart`、`task7_center_preview_no_prefab_schematic_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口；严守 `task7` 约束，不将示意预览塞入中心监视器）
7. **美术设计与商业化 UI 工作台**（**本切片 M31 直接推进桌面/移动主路径工作台草稿滤镜强度、关键帧通道曲线与预览框的剪映式高对比深色视觉与触控升级**）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：本切片零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore` 及 XD10/跨端协议）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`DefaultWorkbenchLivePreview`（`packages/studio_editor_ui/lib/default_workbench_live_preview.dart`，162 行）是桌面/移动主路径产品壳侧栏（`controls: true`）绑定 `DesktopWorkbenchSession` 的滤镜强度滑块、三通道播放头关键帧（`opacity` / `transform2d` / `gain`）曲线迷你图与滑块区，以及独立示意预览帧（`controls: false`）。对照主线 `bd425aa5` 源码存在四项高优先级视觉与触控缺口：

1. **错误回退态缺少深色告警容器与无障碍 `liveRegion`**：资源加载失败仅输出裸 `Text('预览资源不可用；未替换为其他效果')`，缺少 `EditingBayTokens.surfaceRaised` + `statusError` 描边卡片与稳定 Key。
2. **`controls: true` 控制区缺少剪映深色编辑台层级与 `>=48dp` 触控包裹**：LUT 强度滑块、迷你曲线图与各通道关键帧滑块直接堆叠在裸 `Column` 中，无 `EditingBayTokens.surface` 外框与 `surfaceRaised` 分区卡片，无实时数值徽标，且滑块行未显式保证 `minHeight: EditingBayTokens.minTouch`（`48dp`）。
3. **底部诚实声明未卡片化与语义化**：`'曲线绑定当前草稿；未添加关键帧时保持静态'` 为裸文本，未置于 `Semantics(liveRegion: true)` + `statusInfo` 不可关闭诚实徽标中。
4. **`controls: false` 预览帧缺少深色画布边框**：裸 `SizedBox(height: 140)` 缺少 `EditingBayTokens.canvas` 底色与 `hairline` 描边框架。

### 剪映（CapCut / Jianying）视觉与交互层级对齐（100% 原创资产与 Token）
- **高对比深色编辑台分层**：外层控制面板使用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` + `cardRadius`，LUT 强度与各关键帧通道分别收口为 `surfaceRaised` 卡片，当前值徽标使用 `statusOk`/`statusInfo` 高对比色，零硬编码 `Color(0x...)`。
- **原位交互与 `>=48×48dp` 触控**：全部滑块行满足 `minHeight >= 48dp`，响应式 `Wrap` 标题与实时值胶囊避免 `240dp` 窄侧栏及三视口（`390×844` / `844×390` / `1280×800`）溢出；零弹窗。
- **诚实边界不可关闭**：完整保留 `'预览资源不可用；未替换为其他效果'` 与 `'曲线绑定当前草稿；未添加关键帧时保持静态'` 精确文案，且严格维持 `task7_center_preview_no_prefab_schematic_test.dart` 契约（`controls: false` 不自动挂载到中心监视器）。

---

## 2. 详细设计（100% 向后兼容既有构造签名与全部既有 Key）

- **100% 保留项**：
  - `DefaultWorkbenchLivePreview({super.key, required this.session, this.controls = false, this.loader})` 构造签名不变。
  - 全部既有 Key 与核心文案 100% 保留：`Key('default-lut-strength')`、`Key('default-keyframe-${channel.name}')`、`'${channel.name} · 播放头关键帧'`、`'预览资源不可用；未替换为其他效果'`、`'曲线绑定当前草稿；未添加关键帧时保持静态'`。
- **新增稳定 Key 与深色视觉升级**：
  - `Key('default-live-preview-error-card')`：加载异常态 `Material(surfaceRaised)` + `statusError` 描边 + `Semantics(liveRegion: true)`。
  - `Key('default-live-preview-controls-panel')`：`controls: true` 外层 `Material(surface)` + `hairline` + `cardRadius`。
  - `Key('default-live-preview-lut-card')`：已挂载 LUT 时的 `surfaceRaised` 滤镜强度卡片（`Wrap` 标题 + 百分比值胶囊 + `minHeight: 48dp` 滑块行）。
  - `Key('default-live-preview-channel-${channel.name}')`：每个 `AdmittedKeyframeChannel` 的 `surfaceRaised` 卡片（含 `KeyframeCurveMiniGraph`、`Wrap` 通道标题与当前值胶囊、`minHeight: 48dp` 关键帧滑块行）。
  - `Key('default-live-preview-honesty-badge')`：底部不可关闭诚实声明（`Semantics(liveRegion: true)` + `surfaceRaised` + `statusInfo` 描边）。
  - `Key('default-live-preview-canvas-frame')`：`controls: false` 预览帧外层 `Material(canvas)` + `hairline` + `cardRadius`（保持 `height: 140`）。

---

## 3. 严格变更范围与零冲突核对（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`（仅新增 `package:studio_editor_ui/workbench_editing_bay_theme.dart` 导入；100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk`，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）
2. `packages/studio_editor_ui/test/default_workbench_live_preview_m31_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-m31-default-live-preview-dark-touch.md`（本规划文档，R2 补录审批与纯 RED → GREEN 证据）

**零文件冲突核验**：与最新主线 `bd425aa5` 及在途 **AG15 / M30 / C22 / X25** 严格零文件重叠；不触碰 `studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、音频/字幕/跨端协议或 `schemas/project.schema.json`。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（`controls: true` 深色面板、通道卡片、LUT 卡片与不可关闭诚实徽标）**：验证 `default-live-preview-controls-panel` 使用 `EditingBayTokens.surface`，`default-live-preview-lut-card` 与三枚 `default-live-preview-channel-*` 使用 `EditingBayTokens.surfaceRaised`，保留 `default-lut-strength`、`default-keyframe-*` 与 `default-live-preview-honesty-badge`（含 `liveRegion` 与精确文案）。
- **T2（加载异常态 Fail-Closed 深色错误卡片）**：通过失败 `PrefabAssetLoader` 验证渲染 `default-live-preview-error-card`（`Semantics(liveRegion: true)` + `'预览资源不可用；未替换为其他效果'`），无弹窗。
- **T3（`controls: false` 深色画布外框与交互回调保真）**：验证已应用 LUT 时渲染 `default-live-preview-canvas-frame`（`EditingBayTokens.canvas`）；在 `controls: true` 下拖动/修改 LUT 强度与关键帧滑块正确写回 `DesktopWorkbenchSession`。
- **T4（四视口 `240dp` 窄侧栏 / `390×844` / `844×390` / `1280×800` 零溢出与 `>=48dp` 触控高度）**：断言零 `RenderFlex` 溢出，所有滑块行触控高度 `>= 48dp`。
- **T5（静态红线守卫）**：扫描 `lib/default_workbench_live_preview.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`。

串行回归清单（GREEN）：`default_workbench_live_preview_m31_20261226_test.dart` + `workbench/pro_timeline/pro_timeline_test.dart` + `preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `bd425aa5` 撰写 Slice M31 规划初稿：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、T1–T5 矩阵与严格 3 文件边界，完成自审清零，提请 4/4 只读审查 |

---

## 六、R2 编码实现与实跑证据（云端 Linux 口径）

- **4/4 规划审批完成**：啾啾 ✅ + 跨端 ✅ + 音频 ✅ + 字幕导出 ✅（基于 `251772c4`）。
- **纯 RED 验证**：先新增 `test/default_workbench_live_preview_m31_20261226_test.dart`（不改 `lib/default_workbench_live_preview.dart`），串行运行返回 `+1 -4`（T1 / T2 / T3 / T5 按预期失败，`PURE_RED_EXIT_CODE=1`）。
- **GREEN 实跑证据**：
  - `flutter analyze --no-pub lib/default_workbench_live_preview.dart test/default_workbench_live_preview_m31_20261226_test.dart` → **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`：
    - `test/default_workbench_live_preview_m31_20261226_test.dart`（`5/5`）
    - `test/workbench/pro_timeline/pro_timeline_test.dart`（`17/17`）
    - `test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart`（`1/1`）
    - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`3/3`）
    - 合计 → **`26/26 All tests passed!`**
  - 静态红线守卫：`M31_REDLINE: CLEAN`（100% Web-safe，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）。

| R2 | 2026-12-26 | 齐 4/4 后完成纯 RED（`+1 -4`）→ GREEN（`flutter analyze` 无问题，串行回归 `26/26 All tests passed!`），补录实跑证据，提请 4/4 代码复测 |
