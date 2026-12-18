# PEC G14 纯文档规划：裁剪（crop）与基础调色（colorBasic）关键帧可逆编辑命令与撤销/重做闭环（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含纯规划文档，零产品代码修改，不推送**）。待 `Studio开发` 群四位助手（字幕导出、音频、跨端、美术设计）互审 4/4 通过，且 PEC G13（`6168599a`）合入 `feat/studio-foundation-20261125` 后，再基于合入 G13 后的最新基线启动 TDD 编码与 Linux 本地核验。
> **当前基线**：`origin/feat/studio-foundation-20261125` = `0618dd7a`。
> **工作区 / 分支**：`/workspace/studio-pec-g14-plan-20261218` · `jiujiu/pec-g14-raster-keyframe-edit-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在纯 Dart 文档编辑代数层补齐 `crop`/`colorBasic` 关键帧的可逆编辑命令，仅在云端 Linux 本地执行纯 Dart 测试；**不宣称全平台/真机验收、不宣称 UI 已接线、也不宣称整包预览与导出一致**。

---

## 1. 背景与当前缺口（对照实码）

1. **既有关键帧命令对照**：当前 `packages/studio_document/lib/` 已为三类属性提供可逆 `EditOperation` 命令：
   - 变换：`SetTransformKeyframe` / `RemoveTransformKeyframe`（`transform_edit.dart`）；
   - 音频增益：`SetGainKeyframe` / `RemoveGainKeyframe`（`clip_gain_edit.dart`）；
   - 不透明度：`SetOpacityKeyframe` / `RemoveOpacityKeyframe`（`edit_algebra.dart:1777–1808`）。
2. **PEC G13 暴露的产品写路径缺口**：PEC G13（`6168599a`）已实现 `crop` 与 `colorBasic` 关键帧（`hold`/`linear`）的逐帧采样与预览↔导出一致性，但 `studio_document` 尚无对应的产品级可逆编辑命令——G13 测试被迫通过剪贴板原始 JSON 粘贴构造关键帧，美术设计侧 Inspector 也无法通过标准撤销/重做链路增删 `crop`/`colorBasic` 关键帧。
3. **本批目标**：在 `packages/studio_document/` 内严格复用 `transform_edit.dart` 的编辑代数与锁保护规范，新增纯 Dart 可逆编辑命令 `SetRasterEffectKeyframe` 与 `RemoveRasterEffectKeyframe`，打通“添加/更新/删除关键帧 → Undo/Redo 字节级可逆 → G13 逐帧采样与预览↔导出”的完整产品链路。

---

## 2. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增 `packages/studio_document/lib/raster_keyframe_edit.dart`（`part of 'edit_algebra.dart'`），暴露统一且强校验的 `SetRasterEffectKeyframe` 与 `RemoveRasterEffectKeyframe`（限定 `effectType` ∈ `{'crop', 'colorBasic'}`），复用 G13 `validatedRasterPoints` 与 `clipRasterEffects` | 与 `transform_edit.dart` 同构，零 `dart:io`/`dart:ffi`/`package:flutter/`，零 schema v9 / C++ / UI 改动，命令面精简且便于 Inspector 一次接入两类效果 | **采用** |
| 方案 B | 拆成 4 个命令（`SetCropKeyframe` / `RemoveCropKeyframe` / `SetColorBasicKeyframe` / `RemoveColorBasicKeyframe`） | 逻辑几乎完全重复，增加调用方与逆操作分发样板代码 | 否决 |
| 方案 C | 直接在 `studio_editor_ui` 组装剪贴板 JSON 绕过编辑代数 | 破坏锁保护、帧格校验与统一逆操作规范 | 否决 |

---

## 3. 详细设计与接口契约（编码阶段仅限 `packages/studio_document/`）

### 3.1 文件清单（编码阶段仅 3 文件）
1. **新增**：`packages/studio_document/lib/raster_keyframe_edit.dart`（`part of 'edit_algebra.dart'`，纯 Dart 零 `dart:io`/`dart:ffi`/`package:flutter/`）。
2. **更新**：`packages/studio_document/lib/edit_algebra.dart`（增加 `part 'raster_keyframe_edit.dart';` 与 `apply` / 逆操作分发分支）。
3. **新增**：`packages/studio_document/test/preview_export_consistency/g14_raster_keyframe_edit_commands_20261218_test.dart`（TDD 先红后绿）。

### 3.2 命令契约
```dart
final class SetRasterEffectKeyframe extends EditOperation {
  const SetRasterEffectKeyframe(
    this.clipId,
    this.effectType,
    this.time,
    this.param,
    this.value, {
    this.interpolation = 'linear',
  });
  final String clipId;
  final String effectType; // 仅允许 'crop' | 'colorBasic'
  final Q time;
  final String param;
  final double value;
  final String interpolation; // 仅允许 'hold' | 'linear'
}

final class RemoveRasterEffectKeyframe extends EditOperation {
  const RemoveRasterEffectKeyframe(
    this.clipId,
    this.effectType,
    this.time,
    this.param,
  );
  final String clipId;
  final String effectType; // 仅允许 'crop' | 'colorBasic'
  final Q time;
  final String param;
}
```

### 3.3 强约束与 fail-closed 准入规则
1. **效果类型与参数校验**：
   - `effectType` 仅接受 `'crop'` 与 `'colorBasic'`，其余一律拒绝 `RASTER_ANIMATION_NOT_IMPLEMENTED`；
   - `param` 必须属于对应默认参数集合（`crop`: `left`/`top`/`right`/`bottom`；`colorBasic`: `exposure`/`contrast`/`saturation`/`temperature`/`tint`），否则拒绝 `RASTER_ANIMATION_NOT_IMPLEMENTED`；
   - `interpolation` 仅接受 `'hold'` 或 `'linear'`，否则拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - 单点参数值校验：`crop` 复用 `CROP_RANGE`（有限且 `[0, 1]`），`colorBasic` 复用 `COLOR_BASIC_RANGE`（有限且在既有合法区间内）。
2. **轨道与锁保护**：
   - `clipId` 在任意视频轨查找（支持多视频轨 / G12 上轨 PiP 片段），未找到拒绝 `CLIP_NOT_FOUND`；
   - 非视频轨（音频/字幕轨）拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `track['locked'] == true` 或 `clip['lockedFields']` 含 `'*'` / `'effects'` / `'effectIds'` / `'effects.*'` / `'effectIds.*'` 时拒绝 `FIELD_LOCKED`。
3. **时间与数量边界**：
   - `time < 0` 或 `time > clip.timelineRange.duration` 拒绝 `KEYFRAME_OUT_OF_RANGE`；
   - `fps.quantize(time, Rounding.tiesToEven) != time` 拒绝 `KEYFRAME_NOT_ON_FRAME`；
   - 单效果关键帧总数 `> 256` 拒绝 `RASTER_KEYFRAME_LIMIT`；
   - `RemoveRasterEffectKeyframe` 目标效果或 `(param, time)` 不存在时拒绝 `KEYFRAME_NOT_FOUND`。
4. **幂等性、创建与交叉边保护**：
   - 若同 `(param, time)` 已存在且 `value` 与 `interpolation` 均相同，`SetRasterEffectKeyframe` 直接返回 `before`（零冗余版本递增）；
   - 片段尚无该 `effectType` 时，`SetRasterEffectKeyframe` 自动按默认参数创建效果并按 `visualEffectOrder` 排序 `effectIds`；
   - 写入后调用 G13 `validatedRasterPoints(effect, selected)`，并对该效果上所有关键帧时刻（含刚写入的 `time`）调用 `clipRasterEffects(d, selected, t)`，若导致 `crop` 左右或上下边交叉则 fail-closed 拒绝 `CROP_RANGE`（绝不静默夹紧）。
5. **Undo / Redo 可逆性**：
   - 完整接入 `edit_algebra.dart` 的可逆编辑历史；新增关键帧（含首次自动建效）、原地修改关键帧与删除关键帧均须支持 Undo 后文档哈希与 `toJson()` 与修改前完全一致、Redo 后与修改后完全一致。

---

## 4. TDD 测试计划（先红后绿，Linux 本地纯 Dart）

在 `packages/studio_document/test/preview_export_consistency/g14_raster_keyframe_edit_commands_20261218_test.dart` 覆盖：
1. **正向与可逆链路**：`crop` 与 `colorBasic` 首次写入自动建效、原地更新、同值幂等、`hold`/`linear` 删除、多视频轨上轨 PiP 片段写入、以及每步 `History` Undo/Redo 文档字节级一致，并直接接 G13 `clipRasterEffects` 验证逐帧采样值；
2. **负向 fail-closed 矩阵**：`CLIP_NOT_FOUND`、音频/字幕轨 `UNSUPPORTED_EDIT_TECHNIQUE`、锁轨与 `lockedFields` `FIELD_LOCKED`、`KEYFRAME_OUT_OF_RANGE`、`KEYFRAME_NOT_ON_FRAME`、非法 `effectType`/`param`/`interpolation`、`CROP_RANGE`（含交叉边拒绝）、`COLOR_BASIC_RANGE`、`RASTER_KEYFRAME_LIMIT`（257 条拒绝）与 `KEYFRAME_NOT_FOUND`。

---

## 5. 全局红线与边界

- **零跨线改动**：零改动 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`native/studio_media/`、`studio_editor_ui`、`studio_peer_*`、`studio_audio_dsp`、字幕导出及任何冻结测试；
- **纯 Dart 约束**：`packages/studio_document/lib/raster_keyframe_edit.dart` 零 `dart:io`/`dart:ffi`/`package:flutter/`；
- **不打开关闭项**：不触碰 `ExplicitSourceCaptionCrop`、不改音频静音/solo 或 `syncLock`、不改视频/字幕轨静音/solo 拒绝。

---

## 6. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `raster-keyframe-edit-commands-plan-20261218.md` | 全文新增 | PEC G13 已支持 `crop`/`colorBasic` 关键帧逐帧采样与预览↔导出，但 `studio_document` 尚缺对应的产品级可逆编辑命令（与 `SetTransformKeyframe`/`SetOpacityKeyframe` 存在缺口） | 起草 PEC G14 纯文档规划（`SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe`，严格限定 `packages/studio_document/` 纯 Dart），送四家互审（零产品代码、未推送） | 啾啾接续 PEC G14 规划推进 |
