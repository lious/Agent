# P0-C UI Batch 27：主壳真实编辑入口接线规划（序列背景 RGBA / 光栅关键帧 / 音频音量关键帧）

- **日期**：2026-12-19（Asia/Shanghai）
- **责任助手**：美术设计（纯 UI 与可逆编辑命令接线层，不改 `studio_document` 既有编辑代数）
- **主线基线**：`f6207a1d`（`feat/studio-foundation-20261125`；编码阶段将基于包含 P0-A Batch 26 `1d234e46` 的最新主线开展）
- **对应全局缺口审计**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §P0-C（Batch 27）

---

## 1. 目标与范围（3 项已落地核心能力的主壳可达化）

在不修改 `studio_document`、`studio_sdk`、SQLite `user_version=9`、`schemas/project.schema.json` 或冻结测试的前提下，把以下 3 项**已在文档命令栈实现但主壳尚无入口**的真实编辑能力，以高对比深色 `EditingBayTokens`、内联无弹窗、`>= 48×48dp` 触控目标接入 `ProfessionalInspector`：

1. **序列背景 RGBA（`SetSequenceBackgroundRgba` + `SequenceBackgroundRgbaStrip`）**
   - 挂载位置：`ProfessionalInspector` `'基础'` 页签（内联折叠卡，与 Batch 26 折叠头样式一致，使用 `material_ui` 自定义头，零 `flutter/material.dart`）。
   - 真实数据流：直接复用既有 `packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`（主壳挂载率由此达到 **28/28 = 100%**），读取 `controller.nleDocument` 并在 `onEmitOperation` 中调用 `controller` 的统一可逆编辑桥接执行 `doc.applyEdit(before, op, ...)`，完整进入撤销/重做栈。
   - 红线锁死：仅允许不透明 `a == 1.0`（无 Alpha 滑杆），非法值内联提示 `TIMELINE_BACKGROUND_UNSUPPORTED`，绝不放行透明背景。

2. **`crop` 与 `colorBasic` 光栅关键帧（`SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe`）**
   - 挂载位置：
     - `ProfessionalInspector` `'基础'` 页签：`crop` 关键帧内联编辑条（参数：`left` / `top` / `right` / `bottom` ∈ `[0, 1]`，插值：`linear` / `hold`）；
     - `ProfessionalInspector` `'调色'` 页签：`colorBasic` 关键帧内联编辑条（参数：`exposureStops` ∈ `[-8, 8]`、`contrast` ∈ `[0, 2]`、`saturation` ∈ `[0, 2]`，插值：`linear` / `hold`）。
   - 真实数据流：新增纯 Flutter `packages/studio_editor_ui/lib/inspector_raster_keyframe_controls.dart`，按序列帧率 `doc.FrameRate.quantize(localTime, doc.Rounding.tiesToEven)` 自动对齐当前片段局部帧时间，直接派发 `doc.SetRasterEffectKeyframe` / `doc.RemoveRasterEffectKeyframe`，经 `doc.applyEdit` 入撤销/重做栈；命中 `FIELD_LOCKED`、`KEYFRAME_OUT_OF_RANGE`、`CROP_RANGE`、`UNSUPPORTED_EDIT_TECHNIQUE` 等 `StudioException` 时原样内联展示错误码，绝不吞错或直接改写 JSON。

3. **音频片段音量关键帧（`SetGainKeyframe` / `RemoveGainKeyframe`）**
   - 挂载位置：`ProfessionalInspector` `'混音'` 页签（位于 `AudioDiagnosticsDock` 上方，内联折叠条）。
   - 真实数据流：新增纯 Flutter `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`，按片段局部帧时间派发 `doc.SetGainKeyframe(clipId, time, gainDb, interpolation: 'linear' | 'hold')`（`gainDb` ∈ `[-96, 12]`）与 `doc.RemoveGainKeyframe(clipId, time)`，完整走 `doc.applyEdit` 可逆命令栈；若片段命中 `officialManualGainLocked` / `FIELD_LOCKED` / `AUDIO_PARAMETER_RANGE`，内联展示真实拒绝码。
   - 音频域边界锁死：绝不触碰 `packages/studio_document/lib/clip_gain_edit.dart` 或任何音频 DSP/native 代码；音轨静音/独奏继续严格走 `SetAudioTrackState`；绝不打开 `syncLock`、官方 Limiter 导出门禁翻转或声线克隆。

---

## 2. 计划改动文件清单（仅编码阶段修改，本规划提交零代码）

| 文件 | 变更类型 | 说明 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 扩展 | 新增统一可逆文档操作执行入口 `StudioDocumentOpResult applyDocumentEditOperation(doc.EditOperation op)`（经 `doc.applyEdit` 更新 `nleDocument`、记录可撤销快照、捕获 `doc.StudioException` 返回结构化错误码，向后兼容零破坏既有 API） |
| `packages/studio_editor_ui/lib/inspector_raster_keyframe_controls.dart` | 新增 | `crop` 与 `colorBasic` 光栅关键帧内联编辑组件（`EditingBayTokens`、`>= 48×48dp`、零弹窗、零硬编码 `Color(0x`） |
| `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart` | 新增 | 音频片段音量关键帧内联编辑组件（`SetGainKeyframe` / `RemoveGainKeyframe`，`EditingBayTokens`、`>= 48×48dp`、零弹窗） |
| `packages/studio_editor_ui/lib/professional_workbench_panels.dart` | 扩展 | 在 `'基础'` 挂载 `SequenceBackgroundRgbaStrip` + `crop` 关键帧条；在 `'调色'` 挂载 `colorBasic` 关键帧条；在 `'混音'` 挂载音量关键帧条 |
| `packages/studio_editor_ui/test/main_shell_p0c_editing_entrypoints_20261219_test.dart` | 新增 | T1–T6 严格先红后绿 Widget 与可逆编辑测试 |

**明确零触碰清单**：
- `packages/studio_document/`（含 `sequence_background_edit.dart`、`raster_keyframe_edit.dart`、`clip_gain_edit.dart`、`edit_algebra.dart`）
- `packages/studio_sdk/`、`packages/studio_peer_ui/`、`native/`
- `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`、`packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart` 本体
- `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试

---

## 3. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

- **T1（序列背景 RGBA 主壳可达 + 可逆）**：在 `ProfessionalInspector` `'基础'` 页签展开序列背景条，点击不透明预设触发 `SetSequenceBackgroundRgba` 并更新 `nleDocument` 背景色，支持撤销还原；确认无 Alpha 滑杆，非法 RGB 内联报 `TIMELINE_BACKGROUND_UNSUPPORTED`。
- **T2（`crop` 光栅关键帧主壳可达 + 可逆）**：在 `'基础'` 页签选中视频片段并添加/移除 `crop`（`left`）关键帧（`linear`/`hold`），验证 `nleDocument` 关键帧真实写入与移除及撤销还原；锁定轨道时内联展示 `FIELD_LOCKED`。
- **T3（`colorBasic` 光栅关键帧主壳可达 + 可逆）**：在 `'调色'` 页签选中视频片段并添加/移除 `colorBasic`（`exposureStops` / `contrast` / `saturation`）关键帧，验证真实写入/移除与越界内联拒绝。
- **T4（音频音量关键帧主壳可达 + 边界保护）**：在 `'混音'` 页签选中音频片段并添加/移除 `SetGainKeyframe` / `RemoveGainKeyframe`（`[-96, 12]` dB），验证真实写入/移除；`officialManualGainLocked` 或越界时内联展示真实拒绝码，且未触碰 `SetAudioTrackState` / `syncLock`。
- **T5（视觉 Token、触控目标与 28/28 覆盖率）**：所有新增交互控件 `>= 48×48dp`、使用 `EditingBayTokens`、零弹窗；`StudioDesktopShellApp` 传递导入闭包覆盖 **28/28（100%）** `*_strip.dart`。
- **T6（静态门禁与零回归）**：新增文件 `Color(0x` **0 命中**；`dart:io|dart:ffi|package:studio_sdk/studio_sdk\.dart|package:flutter/material\.dart|showDialog|AlertDialog|\bDialog\b` **0 命中**；`dart analyze` 零新增问题；既有 strip / theme / Batch 26 / inspector 测试全绿。

---

## 4. 自审清单

- [x] 已对照 `f6207a1d` 核实 `SetSequenceBackgroundRgba`、`SetRasterEffectKeyframe`、`RemoveRasterEffectKeyframe`、`SetGainKeyframe`、`RemoveGainKeyframe` 的真实构造函数与异常码，无虚构接口。
- [x] 已明确零触碰 `studio_document`（尤其是音频 `clip_gain_edit.dart` 与字幕 `CaptionStore`）、`studio_sdk`、`workbench_editing_bay_theme.dart`、barrel、schema v9 与冻结测试。
- [x] 已沿用 Batch 26 经验：统一 `package:material_ui/material_ui.dart`、自定义 `>= 48×48dp` 折叠头（零 `flutter/material.dart`）、零弹窗、仅守 `package:studio_sdk/studio_sdk.dart` barrel。
- [x] 诚实口径：仅限云端 Linux 本机 Widget 测试验证，不宣称六端真机验收或商业许可完备。
- [x] 本提交纯文档、零产品/测试代码、`push=DISABLED`、未推送。

---

## 5. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `ui-batch27-p0c-editing-entrypoints-plan-20261219.md` | 全文新增（R1） | `SetSequenceBackgroundRgba`（含 `sequence_background_rgba_strip.dart`）、`SetRasterEffectKeyframe`/`RemoveRasterEffectKeyframe` 与 `SetGainKeyframe`/`RemoveGainKeyframe` 均已实现但主壳 `ProfessionalInspector` 尚无可达入口 | 基于 `f6207a1d` 起草 P0-C UI Batch 27 纯文档规划，定义 3 项真实可逆编辑入口的挂载位、异常内联展示、28/28 strip 全覆盖目标、T1–T6 矩阵与零触碰红线，送四方审核 | 执行全局审计 P0-C 切片，推进全量功能主壳可达 |
- **R2（2026-12-19 编码与自验完成）**：基于最新主线 `3930aa65` 在隔离工作区 `/workspace/studio-art-ui-batch27-p0c-code-20261219`（分支 `art/ui-batch27-p0c-editing-entrypoints-code-20261219`，`push=DISABLED`）按严格 RED→GREEN 完成实现与自验：
  - 新增 `inspector_raster_keyframe_controls.dart`（`crop` / `colorBasic` 内联关键帧设置与移除，原样展示 `FIELD_LOCKED` / `UNSUPPORTED_EDIT_TECHNIQUE` / `TIME_OUT_OF_RANGE`）、`inspector_audio_gain_keyframe_controls.dart`（复用 `SetGainKeyframe` / `RemoveGainKeyframe`，`[-96, 12]` dB，`linear`/`hold`，原样展示 `AUDIO_PARAMETER_RANGE` / `FIELD_LOCKED` / `UNSUPPORTED_EDIT_TECHNIQUE`）与 `main_shell_p0c_editing_entrypoints_20261219_test.dart`（T1–T5）；
  - 扩展 `professional_nle_adapter.dart` 增加统一可逆桥接 `applyDocumentEditOperation(...)` 并补齐 clip 级 `_nextVersionFor`，在 `professional_workbench_panels.dart` 的 `'基础'`（`SequenceBackgroundRgbaStrip` + `crop` 关键帧）、`'调色'`（`colorBasic` 关键帧）、`'混音'`（音频音量关键帧，`AudioDiagnosticsDock` 上方）挂载真实编辑入口；
  - 验证结果（仅限云端 Linux 本机 Widget 测试口径）：RED 阶段失败确认后 GREEN 阶段 T1–T5 **4/4 全绿**；Batch 27 + Batch 26 + 全部 `*_strip*_test.dart` + `EditingBayTokens` 回归共 **56/56 全绿**；`StudioDesktopShellApp` 传递导入闭包达成 **28/28（100%）** `*_strip.dart` 主壳全挂载；T6 静态门禁扫描 0 命中；`dart analyze` 在全部新增文件与 `professional_nle_adapter.dart` 上 **0 issues**；零触碰 `studio_document`、`studio_sdk`、`native/`、`workbench_editing_bay_theme.dart`、`studio_editor_ui.dart` barrel、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。
