# Slice M20 规划 R1：`inspector_basic_color_mix_controls.dart` 深色编辑台层级、剪映参数回显与 48dp 触控规范化（桌面 + 移动端核心检视器）

- **负责人**：美术设计
- **基线提交**：`9b205216`（`feat/studio-foundation-20261125`，含 X15 `85a90a16`、C14 `e56ee7d1`、A17 `9b205216`）
- **工作区 / 分支**：`/workspace/studio-art-m20-inspector-basic-color-mix-dark-touch-20261225` · `art/m20-inspector-basic-color-mix-dark-touch-20261225`（`origin push=DISABLED`）
- **优先级对齐**：聚焦桌面端 + 移动端剪辑工作台最高频的核心属性检视器（画面变换 `Transform2D`、画面裁剪 `SetClipCrop`、不透明度关键帧 `SetOpacityKeyframe/RemoveOpacityKeyframe`、基础调色 `SetClipColorBasic`、主混音 `SetMasterAudio`），100% Web-safe。

---

## §1 完整总清单（严禁删改或互相替代）

### 组 A（2026-12-18 五项核心清单）
1. **Undo/Redo**（全量编辑器命令逆操作与状态恢复矩阵）
2. **Agent 时间线路由**（自然语言指令到官方命令栈的确定性映射与差异审批）
3. **跨端工程互通与归档**（跨设备工程读写、同会话协作与归档恢复）
4. **后台任务中心**（非阻塞队列、叠加顺序、互斥规则与上游变更重算）
5. **全量测试**（单元、集成、回归与端到端诚实门禁）

### 组 B（其余总规划收口清单）
6. **时间线预览与导出一致 PEC**（预览与导出参数/帧级一致诚实门禁）
7. **美术设计与商业化 UI 工作台**（本切片归属：剪映风格深色检视器卡片分层、实时参数徽章、主次按钮层级与桌面/移动端 ≥48dp 触控）
8. **音频 / 字幕 / 跨端三条专项线收口**（I-023 音频稳定性、I-010 字幕样式/ASS/侧车导出、XD10 跨端同会话调度与协作）
9. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 用例，待其余功能与 UI 收口后启动）

---

## §2 剪映（Jianying / CapCut）交互逻辑逐项对齐（纯原创视觉、零素材抓取）

1. **属性分块深色编辑台卡片**：将 5 大核心检视器区块（`inspector-transform-section`、`inspector-crop-section`、`inspector-opacity-kf-section`、`inspector-color-basic-section`、`inspector-master-audio-section`）统一升级为 `Material(color: Color(EditingBayTokens.surface), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: Color(EditingBayTokens.hairline))), clipBehavior: Clip.antiAlias)`，与工作台深色背景 `EditingBayTokens.canvas` 形成清晰层次，彻底替代旧的泛型 `Theme.of(context).colorScheme` 卡片。
2. **剪映式标题行实时参数状态徽章**：每个分区卡片标题行采用响应式 `Wrap`，紧随分区标题原位展示当前参数状态徽章（不弹窗、窄屏自动换行零溢出）：
   - `Key('inspector-transform-status-badge')`（如 `默认 100%` / `已调 · 50% / 15°`）
   - `Key('inspector-crop-status-badge')`（如 `全画幅` / `画面裁剪 · 0.00..1.00`）
   - `Key('inspector-opacity-kf-status-badge')`（如 `帧 0 · 50%`）
   - `Key('inspector-color-basic-status-badge')`（如 `标准` / `已调 · 曝光/对比/饱和`）
   - `Key('inspector-master-audio-status-badge')`（如 `静音` → `statusWarn` / `0.0 dB` → `statusInfo` / `+3.0 dB` → `statusOk`）
3. **预设芯片与滑块深色主题统一**：
   - `ChoiceChip` 预设（复位 100% / 画中画 50%、全画幅 / 电影宽银幕、标准 / 鲜艳）采用 `EditingBayTokens.accent` 选中态与 `EditingBayTokens.surfaceRaised` 未选中态，显式约束 `>= EditingBayTokens.minTouch`（`48×48dp`）；
   - `Slider` 采用 `EditingBayTokens.accent` 激活轨道与 `EditingBayTokens.hairline` 背景轨道，数值标签统一 `textSecondary`/`textPrimary` 高对比等宽/清晰排版。
4. **主次动作分层与语义错误条**：
   - 应用动作（`inspector-transform-apply`、`inspector-crop-apply`、`inspector-opacity-kf-apply`、`inspector-color-basic-apply`、`inspector-master-audio-apply`）采用 `FilledButton`（`EditingBayTokens.accent` / `onAccent`）；移除关键帧（`inspector-opacity-kf-remove`）采用 `OutlinedButton`（`EditingBayTokens.surfaceRaised` + `EditingBayTokens.statusWarn` 描边/前景），所有操作行使用响应式 `Wrap` 且严格 `>= EditingBayTokens.minTouch`（`48×48dp`）；
   - 5 处内联错误提示（`inspector-*-error`）升级为 `EditingBayTokens.statusError` 语义描边与微弱底色卡片，零弹窗。

---

## §3 严守红线与契约边界

1. **零改动控制器与命令栈**：绝不修改 `ProfessionalWorkbenchController`、`professional_nle_adapter.dart` 或任何官方编辑器命令/逆操作逻辑。
2. **严守已关闭项与跨线边界**：
   - 画面裁剪严格仅走 `SetClipCrop`（画面裁剪），绝不引入或打开 `ExplicitSourceCaptionCrop`（源字幕裁切）；
   - 主混音严格仅走既有 `SetMasterAudio`，绝不触碰 `SetAudioTrackState`、`syncLock`、I-023 Pulse 或 limiter；
   - 零触碰字幕导出/烧录、跨端协议、Agent 路由与 schema。
3. **全部既有 26 个 `inspector-*` Key 与构造签名 100% 保留**：
   - `InspectorBasicTransformCropOpacityControls`、`InspectorBasicColorControls`、`InspectorMasterAudioControls` 构造器签名不变；
   - 保留全部既有 `inspector-transform-*`、`inspector-crop-*`、`inspector-opacity-kf-*`、`inspector-color-basic-*`、`inspector-master-audio-*` Key。
4. **Web-safe 与纯 Token 红线**：严格仅使用 `package:material_ui/material_ui.dart` 与相对导入 `workbench_editing_bay_theme.dart`；零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk/studio_sdk.dart`；零硬编码 `Color(0x...)`；零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`；零 `DateTime.now`/`Timer.`；不改 `studio_editor_ui.dart` barrel 与 `workbench_editing_bay_theme.dart`。

---

## §4 严格 3 文件改动范围与零冲突核验

1. `packages/studio_editor_ui/lib/inspector_basic_color_mix_controls.dart`
2. `packages/studio_editor_ui/test/inspector_basic_color_mix_controls_m20_20261225_test.dart`
3. `docs/plans/2026-12-25-slice-m20-inspector-basic-color-mix-dark-touch.md`

- 与主线 `9b205216` 及在途 **M19（`hw_codec_diagnostics_panel.dart`）**、**X16（`play_presentation_host.dart`）**、**AG8（`agent_approval_diff_card.dart`）** 严格零文件冲突。

---

## §5 纯 RED → GREEN TDD 验收用例设计（T1–T5）

- **T1（深色卡片、5 枚实时参数徽章与既有 Key 完整保留）**：验证选中片段时 5 个分区卡片、`inspector-*-status-badge` 及全部既有预设/滑块/开关/按钮 Key 完整渲染，切换画中画/电影宽银幕/鲜艳/静音时对应状态徽章实时更新。
- **T2（无选中态安全收起与官方命令回调透传）**：验证未选中片段时 `Transform/Crop/Opacity` 与 `ColorBasic` 安全返回 `SizedBox.shrink()`；选中片段后点击应用/移除关键帧/主混音应用仍走官方控制器且单步 Undo/Redo 正常，错误态渲染语义化 `inspector-*-error` 内联卡片。
- **T3（三视口零溢出与 ≥48×48dp 触控验收）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染全部 3 个检视器组件，确认零 `RenderFlex overflow`，且全部预设芯片与操作按钮实测尺寸均 `>= 48×48dp`。
- **T4（已关闭项红线守卫）**：确认 `inspector_basic_color_mix_controls.dart` 仅调用 `SetClipCrop` / `SetMasterAudio`，不包含 `ExplicitSourceCaptionCrop`、`syncLock` 或 `SetAudioTrackState`。
- **T5（静态 Web-safe 与 UI Token 红线守卫）**：扫描 `inspector_basic_color_mix_controls.dart`，确认零 `Color(0x...)`、零禁用 import、零弹窗、零 `DateTime.now`/`Timer.`，且正确绑定 `EditingBayTokens`、`EditingBayTokens.minTouch` 与 `EditingBayTokens.cardRadius`。

*(本切片所有验收均严格限定为云端 Linux 静态检查与 Flutter Widget 单元测试口径，不宣称物理真机、六端、PEC、I-023 关闭或商业化上线达标。)*

---

## 6. 实现与验证证据（2026-12-25）

- **纯 RED 阶段**：先落盘 `packages/studio_editor_ui/test/inspector_basic_color_mix_controls_m20_20261225_test.dart`（T1–T5），未改源码前运行串行测试，`T1`（缺少 `inspector-transform-status-badge`）与 `T5`（缺少 `EditingBayTokens`）实测失败，`PURE_RED_EXIT_CODE=1`。
- **GREEN 阶段**：改造 `packages/studio_editor_ui/lib/inspector_basic_color_mix_controls.dart`（仅新增相对导入 `workbench_editing_bay_theme.dart`，100% Web-safe），5 组检视器卡片统一采用 `EditingBayTokens` + `Material(..., clipBehavior: Clip.antiAlias)` 深色编辑台层级、新增 5 个实时状态徽标与数值胶囊读数、全部预设 Chip 与操作按钮统一 `EditingBayTokens.minTouch`（`>=48×48dp`）及响应式 `Wrap` 布局，100% 保留全部 26 个既有 `inspector-*` Key 与 3 个构造签名。
- **静态分析（云端 Linux）**：
  - `flutter analyze --no-pub lib/inspector_basic_color_mix_controls.dart test/inspector_basic_color_mix_controls_m20_20261225_test.dart` → `No issues found!`
- **串行 Widget 单测（云端 Linux，`--no-pub --concurrency=1`）**：
  - `test/inspector_basic_color_mix_controls_m20_20261225_test.dart`（5/5）+ `test/workbench_panel_mounting_m4_20261225_test.dart`（7/7）→ `12/12 All tests passed!`
  - `test/inspector_basic_color_mix_controls_m20_20261225_test.dart`（5/5）+ `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3/3）+ `test/inspector_grouping_caption_i18n_20261219_test.dart`（4/4）→ `12/12 All tests passed!`（去重共 19/19 通过）。

## 7. 诚实范围声明

- 以上仅覆盖云端 Linux 静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量交互、PEC 闭环、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。
