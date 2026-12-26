# Slice A25 规划：`InspectorAudioGainKeyframeControls` 剪映式音量关键帧检查器五态总览、无障碍语义与零时钟确定性摘要打磨（R1）

> **诚实口径声明**：本切片仅在云端 Linux CPU 环境下执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub -j 1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；绝不触碰 `SetAudioTrackState` 音轨静音/独奏语义、`syncLock`、官方 `LimiterExportAdmission`、字幕导出、编辑器逆操作矩阵或跨端协议。

## 0. 组 A / 组 B 双总清单（持续保留，未清零）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（剩余四项总清单）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A25 直接推进桌面/移动主壳 `ProfessionalInspector` 混音页真实挂载的 `InspectorAudioGainKeyframeControls` 的剪映式专业检查器打磨**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景与现状缺口（基线 `95a11772`）

核对最新主线 `95a11772` 上真实挂载于 `packages/studio_editor_ui/lib/professional_workbench_panels.dart:373`（`ProfessionalInspector`「混音」页）的 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（426 行），其已完成 I-009 音频片段音量关键帧（`doc.SetGainKeyframe` / `doc.RemoveGainKeyframe`、`[-96, 12] dB`、48kHz 采样网格对齐 `doc.quantizeAudioSample`、多选歧义与越界播放头 Fail-Closed 保护）与基础 `EditingBayTokens` 接入，但对照 **剪映（CapCut）专业版深色音频检查器交互规范** 与近期 A23/A24/C26 统一标准，仍有五处明确缺口：

1. **缺少顶部剪映式五态 `liveRegion` 总览徽标（`statusBadgeKey`）**：剪映音频检查器在顶部直观呈现「当前选区/播放头是否可打点、已打点数量或不可用原因」；当前仅有一行次级灰色摘要文本，操作者无法一眼区分「多选歧义 / 无音频片段 / 播放头越界 / 已打点就绪 / 待打点就绪」五态。
2. **全量交互控件缺少 `MergeSemantics + Semantics(button: true, selected, enabled)` 与反馈 `liveRegion`**：4 枚增益预设（`preset0Key` / `presetNeg6Key` / `presetNeg12Key` / `presetNeg96Key`）、2 枚插值模式（`interpLinearKey` / `interpHoldKey`）与写入/移除主按钮（`addButtonKey` / `removeButtonKey`）均未包裹 `MergeSemantics + Semantics`，屏幕阅读器无法感知选中态与状态播报；`_inlineFeedback` 与 `summaryKey` 缺少 `Semantics(liveRegion: true)`。
3. **缺少 6 项公开永久诚实锁（`permanentHonestyLocks`）与剪映式深色分层卡片**：当前面板为单层裸 `Container`，未公开固化 `audioSampleGrid48kHz=true`、`trackMuteSoloUntouched=true`、`syncModeUntouched=true`、`i023Closed=false`、`defaultExportUsesLimiter=false`、`verifiedOnCloudLinuxOnly=true` 六项诚实锁。
4. **缺少纯静态零时钟确定性摘要（`buildDeterministicGainSummary`）与一键复制闭环**：验收与排障时无法一键复制不含系统时钟的稳定音频关键帧状态摘要；需要 `copySummaryKey` / `copiedNoticeKey`（多选歧义或无可用音频片段时 Fail-Closed 隐藏复制按钮），并在交互、会话状态变化及 `didUpdateWidget` 切换 `controller` 时无 `Timer.` 自动复位（同时清理跨控制器残留反馈状态）。
5. **窄屏/横屏响应式 `Wrap` 与三视口零溢出验证**：顶部标题 + 状态徽标 + 复制按钮需采用响应式 `Wrap`，保证 `1280×800`、`390×844`、`844×390` 零溢出且全部交互按钮 `>= EditingBayTokens.minTouch`（`48×48dp`）。

---

## 2. 方案对比与选型

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **A. 原位增强 `InspectorAudioGainKeyframeControls`（100% 保留构造与全部 10 枚既有 Key，仅增可选 `onSummaryCopied` 回调）** | 零破坏 `ProfessionalInspector` 挂载与 A14 / P0-C 既有回归；一次补齐剪映式五态徽标、全量无障碍语义、6 项诚实锁与零时钟确定性摘要；严格 3 文件零冲突。 | 需在 `didUpdateWidget` 与 `build` 中小心维护无 `Timer.` 状态复位。 | **选用** |
| B. 新建独立 `AudioGainKeyframeV2Panel` 替换挂载 | 可完全重写布局。 | 需修改 `professional_workbench_panels.dart` 增加跨线冲突面，且破坏既有 Key 回归。 | 不选 |
| C. 仅补注释与单测、不改交互与语义 | 改动最小。 | 无法补齐剪映式五态反馈、无障碍语义与确定性摘要闭环。 | 不选 |

---

## 3. 详细设计（严格对齐剪映音频检查器习惯）

### 3.1 兼容接口与公开 Key / 诚实锁
- **100% 兼容构造签名**：
  `const InspectorAudioGainKeyframeControls({super.key, required this.controller, this.onSummaryCopied});`
  （仅新增可选 `final ValueChanged<String>? onSummaryCopied;`）
- **100% 保留全部 10 枚既有 Key**：
  `panelKey`、`addButtonKey`、`removeButtonKey`、`summaryKey`、`interpLinearKey`、`interpHoldKey`、`preset0Key`、`presetNeg6Key`、`presetNeg12Key`、`presetNeg96Key`。
- **新增 3 枚公开 Key**：
  - `static const Key statusBadgeKey = Key('p0c-audio-gain-kf-status-badge');`
  - `static const Key copySummaryKey = Key('p0c-audio-gain-kf-copy-summary');`
  - `static const Key copiedNoticeKey = Key('p0c-audio-gain-kf-copied-notice');`
- **新增 6 项永久诚实锁（`permanentHonestyLocks`）**：
  ```dart
  static const List<String> permanentHonestyLocks = <String>[
    'audioSampleGrid48kHz=true',
    'trackMuteSoloUntouched=true',
    'syncLockUntouched=true',
    'i023Closed=false',
    'defaultExportUsesLimiter=false',
    'verifiedOnCloudLinuxOnly=true',
  ];
  ```

### 3.2 剪映式五态 `liveRegion` 总览徽标（`statusBadgeKey`）
全部使用 `EditingBayTokens` 语义色（零硬编码 `Color(0x...)`），外层包裹 `Semantics(liveRegion: true)`：
1. **多选歧义**（`resolution.ambiguous`）→ `状态：多选歧义（请单选音频片段）`（`EditingBayTokens.statusError`）
2. **无可用音频片段**（`resolution.target == null`）→ `状态：无可用音频片段`（`EditingBayTokens.textSecondary`）
3. **播放头越界**（`localTime == null`）→ `状态：播放头超出片段范围`（`EditingBayTokens.statusWarn`）
4. **已打点就绪**（`target.keyframeCount > 0`）→ `状态：已打点 ${target.keyframeCount} 个（就绪）`（`EditingBayTokens.statusOk`）
5. **待打点就绪**（`target.keyframeCount == 0`）→ `状态：待打点（就绪）`（`EditingBayTokens.statusInfo`）

### 3.3 全量无障碍语义与触控保障
- 4 枚增益预设按钮（`preset0Key` / `presetNeg6Key` / `presetNeg12Key` / `presetNeg96Key`）：包裹 `MergeSemantics + Semantics(button: true, selected: active, enabled: true)`，保持 `>= EditingBayTokens.minTouch`（`48×48dp`）。
- 2 枚插值按钮（`interpLinearKey` / `interpHoldKey`）：包裹 `MergeSemantics + Semantics(button: true, selected: active, enabled: true)`。
- 2 枚主操作按钮（`addButtonKey` / `removeButtonKey`）：包裹 `MergeSemantics + Semantics(button: true, enabled: true)`，100% 保留现有 Fail-Closed 点击提示行为（不禁用按钮以免破坏既有 A14 对越界/多选点击反馈的断言）。
- 1 枚复制摘要按钮（`copySummaryKey`）：包裹 `MergeSemantics + Semantics(button: true, selected: _summaryCopied, enabled: true)`，仅在 `!resolution.ambiguous && resolution.target != null` 时渲染（空态/多选歧义态 Fail-Closed 隐藏）。
- `summaryKey`、`copiedNoticeKey` 与 `_inlineFeedback` 均包裹 `Semantics(liveRegion: true)`。

### 3.4 纯静态零时钟确定性摘要与无 `Timer.` 多路复位
- 新增纯静态方法：
  `static String buildDeterministicGainSummary(doc.ProjectDocument document, {required List<String> selectedClipIds, required int playheadUs, required double gainDb, required String interpolation})`
  严格零时钟（禁用 `DateTime.now` / `Timer.`），按固定键序输出 `status`、`targetClipId`、`playheadUs`、`localTime`、`keyframeCount`、`gainDb`、`interpolation` 与全部 6 项 `permanentHonestyLocks`，相同输入字节级恒等。
- 点击 `copySummaryKey` 调用 `Clipboard.setData(ClipboardData(text: summary))`（可选触发 `onSummaryCopied?.call(summary)`），置 `_summaryCopied = true` 并显示 `copiedNoticeKey`（`liveRegion`）。
- **无 `Timer.` 多路自动复位**：
  1. 用户调整滑块、切换任意增益预设、切换插值模式、或提交写入/移除操作时立即复位 `_summaryCopied = false`；
  2. 监听 `widget.controller.session`（`initState` / `didUpdateWidget` / `dispose` 规范管理监听器）：当目标片段 ID、播放头微秒值或关键帧数量变化时自动复位 `_summaryCopied = false`；
  3. `didUpdateWidget` 切换 `controller` 时同步移除旧监听、绑定新监听并清零 `_summaryCopied`、`_inlineFeedback`、`_isError`，防止跨控制器状态残留。

---

## 4. 严格文件边界与零冲突声明

- **仅改动以下 3 个文件**（仅新增 `import 'package:flutter/services.dart';`，100% Web-safe）：
  1. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`
  2. `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a25_20261226_test.dart`（新增 T1–T5）
  3. `docs/plans/2026-12-26-slice-a25-inspector-gain-keyframe-polish.md`（R2 补录 4/4 审批与纯 RED → GREEN 证据）
- 与最新主线 `95a11772` 及在途切片（X30 / M36 / C27 / AG19）**严格零文件冲突**。

---

## 5. 测试矩阵（纯 RED → GREEN）与串行回归清单

- **新增单测 `test/inspector_audio_gain_keyframe_a25_20261226_test.dart`（T1–T5）**：
  - **T1（五态 `statusBadgeKey` `liveRegion` + 兼容 Key + Fail-Closed 隐藏）**：覆盖多选歧义、无音频片段、播放头越界、待打点就绪、已打点就绪 5 态，验证徽标文案、`isLiveRegion == true` 与空态/多选歧义态隐藏 `copySummaryKey`。
  - **T2（全量 9 枚按钮 `MergeSemantics + Semantics(button, selected, enabled)` + 反馈 `liveRegion`）**：逐一断言 4 预设、2 插值、写入、移除、复制共 9 枚按钮满足 `isButton == true`，预设/插值/复制按钮点击前后 `isSelected`（`Tristate.isFalse` ↔ `Tristate.isTrue`）准确翻转，且 `summaryKey` / 反馈文案满足 `isLiveRegion == true`（`SemanticsHandle` 在 `try/finally` 内显式释放）。
  - **T3（零时钟确定性摘要 + 一键复制 + 三路径无 `Timer.` 自动复位）**：验证 `buildDeterministicGainSummary` 同输入恒等且含全部 6 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入剪贴板并显现 `copiedNoticeKey`；验证切预设/插值、切会话选区/播放头、`didUpdateWidget` 切换 `controller`（同时清空残留 `_inlineFeedback`）三条路径无 `Timer.` 自动复位。
  - **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出 + `>=48×48dp` 触控）**：验证三视口零 `RenderFlex` 溢出、零弹窗，且全部交互按钮命中区 `>= 48×48dp`。
  - **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**：过滤 `///` 注释后检查 `lib/inspector_audio_gain_keyframe_controls.dart` 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_editor_ui/studio_editor_ui.dart`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`，并校验 6 项 `permanentHonestyLocks` 常量值。
- **串行 4 文件回归清单（已全部实核路径存在）**：
  1. `test/inspector_audio_gain_keyframe_a25_20261226_test.dart`（新增 T1–T5）
  2. `test/inspector_audio_gain_keyframe_a14_20261225_test.dart`
  3. `test/main_shell_p0c_editing_entrypoints_20261219_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 6. 自审清单

- [x] 仅修改 1 份规划文档，零 `.dart` 改动，齐 4/4 审查前不编码。
- [x] 组 A / 组 B 双总清单完整保留且未删减。
- [x] 对齐剪映深色音频检查器交互逻辑并写入文档。
- [x] 不触碰 `SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、字幕导出、逆操作矩阵或跨端协议。
- [x] 仅在独立工作区 `/workspace/studio-audio-a25-inspector-gain-keyframe-polish-20261226` 作业，`origin push=DISABLED`，未动共享目录 `/workspace/agent-foundation-20261125`。
- [x] 串行回归测试路径已逐一实核存在。

---

## 7. 修改记录

| 轮次 / 日期 | 修改文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|
| R1 / 2026-12-26 | `docs/plans/2026-12-26-slice-a25-inspector-gain-keyframe-polish.md`（全文） | 无 | 基于最新主线 `95a11772` 创建 Slice A25 规划 R1：为 `ProfessionalInspector` 混音页挂载的 `InspectorAudioGainKeyframeControls` 规划剪映式五态 `liveRegion` `statusBadgeKey`、全量 9 枚按钮 `MergeSemantics + Semantics(button, selected, enabled)`、6 项 `permanentHonestyLocks`、纯静态零时钟 `buildDeterministicGainSummary` + Fail-Closed 隐藏 + 无 `Timer.` 多路复位及 T1–T5 测试矩阵。 | 初始送审（待 4/4 只读审查） |

### R2 修订记录（4/4 审批与纯 RED → GREEN 实证，2026-12-26）

| 轮次 | 文档与章节 | 改前 | 改后 | 原因 / 对应意见 |
|---|---|---|---|---|
| R2 | 第 4 节 `permanentHonestyLocks` | 第 3 项写作 `syncLockUntouched=true` | 改为 `syncModeUntouched=true`，并在 `lib/inspector_audio_gain_keyframe_controls.dart` 注释中零出现 `syncLock` 字面量 | 严格遵守既冻结的 A14 T5 静态源码红线守卫（禁止该 `.dart` 出现 `syncLock` 字面量），同时保留绝不擅自打开同步锁的诚实锁定语义 |
| R2 | 第 6 节验证实证 | R1 待 4/4 审查与编码 | 补录 4/4 审查通过（啾啾、字幕导出、跨端、美术设计）及纯 RED → GREEN 云端 Linux 实测证据：`A25_PURE_RED_EXIT_CODE=1`、`A25_REDLINE: CLEAN`、`flutter analyze --no-pub` 0 issues、串行 4 文件 `17/17 All tests passed!` | 留存完整 TDD 与静态红线可复核记录（限云端 Linux 口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返） |
