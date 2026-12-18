# PEC G16 纯文档规划：可逆 `SetSequenceBackgroundRgba` 序列画布底色编辑命令与撤销/重做闭环（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位助手（字幕导出、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 启动 TDD 编码与 Linux 本地核验。
> **基线**：`7828f614`（`feat/studio-foundation-20261125`，已合入 PEC G15 `39503834`：不透明 `sequence.backgroundRGBA` 预览↔导出一致）。
> **工作区 / 分支**：`/workspace/studio-pec-g16-plan-20261218` · `jiujiu/pec-g16-set-background-rgba-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在纯 Dart 文档编辑代数层补齐序列画布底色的可逆编辑命令，仅在云端 Linux 本地验证；**预览与导出整体仍然不一致**，不宣称 UI 检查器颜色选择器已接线，不宣称透明底色导出（`a != 1` 仍 fail-closed），不宣称六端真机或商店发行验收。

---

## 1. 背景与当前缺口（对照 `7828f614` 实码）

1. **G15 已放行不透明底色的渲染，但没有产品级编辑入口**：
   - PEC G15（已合入 `7828f614`）在 `packages/studio_document/lib/s5_video_track_stack.dart:57` 新增 `parseOpaqueSequenceBackgroundRgba(Object? raw)`：仅准入恰好 4 个有限 `num`、`0 <= r, g, b <= 1` 且 `a == 1` 的值，返回 8-bit `[R, G, B, 255]`（`u8(c) = (c * 255).round()`），否则返回 `null`；
   - `timeline_graph.dart:72–78` 用它放行不透明 `[r, g, b, 1]`，透明/越界/非有限值拒 `TIMELINE_BACKGROUND_UNSUPPORTED`；
   - 但 `packages/studio_document/lib/` 没有任何编辑命令能修改 `sequence.backgroundRGBA`，目前只能直接改原始 JSON，绕过编辑代数、版本递增与撤销/重做历史。G15 规划文档第 4 节已明确“后续如需 `SetSequenceBackground` 编辑命令……另起切片规划”，本批即该后续切片。
2. **已确认不存在同名命令**：在 `7828f614` 全仓检索 `SetSequenceBackgroundRgba` 零命中；`edit_algebra.dart` 中 `sequenceId` 仅出现在转场/文件 LUT 效果 `owner`、新增轨道及 `SetMarkers` 的 `PARENT_MISMATCH` 校验中。
3. **既有编辑代数约定（`edit_algebra.dart` 实码）**：
   - `sealed class EditOperation` 要求实现 `Map<String, Object?> toJson()`（含 `'kind'`）；
   - 分领域命令以 `part of 'edit_algebra.dart'` 形式挂接（`edit_algebra.dart:7–19`，如 G14 的 `part 'raster_keyframe_edit.dart';`），由 `applyEdit(before, operation, {required nextVersion, required newId})` 分发；
   - `applyEdit` 入口先 `requireLocalEditingWritable(before)`，结果经 `ProjectDocument.fromJson(d)` 再过 `requireLocalEditingWritable`；
   - **序列版本**：改动序列定义时必须分配新的序列版本（`seq['version'] = version(seq['id'])`，否则仓库报 `IMMUTABLE_VERSION_CONFLICT`，见 `edit_algebra.dart:2562–2581` 注释）；同值幂等时直接返回 `before`，不递增版本；
   - **分发陷阱一（音频）**：`edit_algebra.dart:2585–2613` 中，若 `sequences[0]` 含音频轨且操作不在排除清单（G14 已把 `SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe` 列入 `is!` 排除），操作会被转交 `_persistentAudioEdit`；
   - **分发陷阱二（字幕）**：`edit_algebra.dart:2665–2673` 中，若文档含字幕且操作不在排除清单，抛 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED`；
   - **序列定位**：本地可写准入要求 `sequences[0]['id'] == rootSequenceId`（`local_admission.dart`），`SetMarkers` 对不属于 `sequences[0]` 的 `sequenceId` 拒绝 `PARENT_MISMATCH`；
   - **锁**：schema v9 的 `Sequence` 没有 `locked` 字段；`locked` 在轨道上、`lockedFields` 在片段上。画布底色是序列级属性，不归任何轨道或片段所有；
   - **逆操作**：官方逆补丁类型为 `'restoreSnapshot'`（`keyframe_proposal.dart:7`，undo 恢复修改前快照而非重放逆命令）；G14 测试以快照历史实现同一语义，断言 undo 后 `hash` 与 `toJson()` 与修改前逐字节一致。

---

## 2. 目标与精确范围

在 `packages/studio_document/` 内新增纯 Dart 可逆编辑命令 `SetSequenceBackgroundRgba(sequenceId, rgba)`（零 `dart:io`/`dart:ffi`/`package:flutter/`）：

1. **复用准入**：直接调用 G15 `parseOpaqueSequenceBackgroundRgba(rgba)`；返回 `null` 时 fail-closed 抛 `TIMELINE_BACKGROUND_UNSUPPORTED`，覆盖：
   - 透明 `a != 1`（如 `[1, 0, 0, 0.5]`、`[0, 0, 0, 0]`）；
   - 长度不为 4、非 `List`、元素非 `num`；
   - 非有限值（`NaN`、`±Infinity`）；
   - 越界 `< 0` 或 `> 1`。
2. **未知序列**：`sequenceId` 不等于 `sequences[0]['id']`（含不存在的 id 与非根序列）时 fail-closed 抛 `PARENT_MISMATCH`（对齐 `SetMarkers` 既有约定），文档不变。
3. **写入语义**：
   - 通过准入后，将 `sequence['backgroundRGBA']` 写为**调用方传入的原始 4 元数值的副本**（不改写为 8-bit 量化值，保证文档值与用户意图一致，量化只发生在渲染侧）；
   - 若新值与当前值逐元素相等（数值相等），幂等返回 `before`，零版本递增；
   - 否则仅更新 `backgroundRGBA` 并 `seq['version'] = nextVersion(seq['id'])`，不触碰轨道、片段、效果、字幕、标记、音频总线；
   - 结果经 `ProjectDocument.fromJson(d)` 与 `requireLocalEditingWritable` 复核。
4. **撤销/重做逐字节可逆**：按官方 `'restoreSnapshot'` 逆补丁语义，undo 恢复修改前快照、redo 恢复修改后快照；要求 undo 后 `hash` 与 `toJson()` 与修改前完全一致（含 `backgroundRGBA` 原值与序列 `version`），redo 后与修改后完全一致。
5. **端到端一致性**：应用 `SetSequenceBackgroundRgba` 设置不透明非黑底色后，G15 预览帧与真实 `encodeS1` 导出逐像素一致；随后 undo 回到纯黑 `[0, 0, 0, 1]`，预览与导出再次一致且等于修改前的纯黑结果。

**不在范围**：UI 检查器/颜色选择器接线、透明底色、序列级锁定、非根序列/嵌套序列底色、底色关键帧动画、`syncLock`。

---

## 3. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增 `packages/studio_document/lib/sequence_background_edit.dart`（`part of 'edit_algebra.dart'`），定义专用 `final class SetSequenceBackgroundRgba extends EditOperation`，在 `applyEdit` 中单独分发，并把它加入音频持久化分支与字幕同步分支的排除清单 | 与 `raster_keyframe_edit.dart`（G14）同构；命令类型明确、可被历史/审计/协作层按 `'kind': 'setSequenceBackgroundRgba'` 识别；准入复用 G15 单一解析函数；改动面小且可独立回归 | **采用** |
| 方案 B | 复用/重载既有序列修改路径（如通用字段设置或 `SetMarkers` 式批量替换、直接改原始 JSON） | 现有命令没有通用序列字段写入；重载会把底色校验混入无关命令，绕开锁/版本/幂等规范，逆操作与审计无法区分意图，且易漏掉音频/字幕分发陷阱 | 否决 |

---

## 4. 详细设计与文件清单（编码阶段）

1. **新增** `packages/studio_document/lib/sequence_background_edit.dart`（`part of 'edit_algebra.dart'`）：
   - `final class SetSequenceBackgroundRgba extends EditOperation`，字段 `String sequenceId`、`List<num> rgba`；构造时复制 `rgba` 为不可变列表；`toJson()` 输出 `{'kind': 'setSequenceBackgroundRgba', 'sequenceId': ..., 'rgba': [...]}`；
   - `ProjectDocument _setSequenceBackgroundRgba(before, op, nextVersion)` 实现第 2 节语义。
2. **修改** `packages/studio_document/lib/edit_algebra.dart`：
   - 增加 `part 'sequence_background_edit.dart';`；
   - 在 `applyEdit` 早段（音频持久化分支与字幕同步分支之前）分发 `SetSequenceBackgroundRgba`；
   - 若分发放在两陷阱之后，则必须把 `operation is! SetSequenceBackgroundRgba` 同时加入音频持久化排除清单与字幕同步排除清单，保证含音频轨/含字幕文档可正常改底色。
3. **新增测试（编码阶段，TDD 先红后绿）**：
   - `packages/studio_document/test/preview_export_consistency/g16_set_sequence_background_rgba_edit_20261218_test.dart`：正向写入、同值幂等、undo/redo 逐字节一致、含音频轨文档、含字幕文档、负向矩阵（透明 `a != 1`、长度错误、非 `num`、`NaN`/`Infinity`、越界、未知 `sequenceId`），失败后文档哈希不变；
   - `packages/studio_sdk/test/preview_export_consistency/g16_set_sequence_background_rgba_preview_export_20261218_test.dart`：经命令写入不透明非黑底色 → 空白间隙帧与缩放/裁剪露底帧 G15 预览 == 真实 `encodeS1` 导出；undo 回纯黑 → 预览 == 导出 == 修改前结果；节目音频 PCM 不变。

---

## 5. 自审清单

- [x] 已对照 `7828f614` 确认不存在 `SetSequenceBackgroundRgba`；
- [x] 复用 G15 `parseOpaqueSequenceBackgroundRgba`，不另写一套准入规则，保证编辑入口与渲染入口准入一致；
- [x] 透明、越界、非有限、长度错误统一 fail-closed `TIMELINE_BACKGROUND_UNSUPPORTED`；
- [x] 未知/非根 `sequenceId` 拒绝 `PARENT_MISMATCH`；
- [x] 序列版本按 `nextVersion(seq['id'])` 递增，同值幂等不递增；
- [x] 已识别音频持久化分支与字幕同步分支两处分发陷阱并写入设计；
- [x] 撤销/重做采用官方 `'restoreSnapshot'` 快照语义并要求逐字节一致；
- [x] 序列无 `locked` 字段，不发明序列锁；不触碰轨道 `locked` / 片段 `lockedFields` 语义；
- [x] 零产品代码、零测试代码，本提交仅 1 份文档。

---

## 6. 全局红线与边界

- **零跨线改动**：零改动 C++（`native/studio_media/`）、UI（`studio_editor_ui`）、音频（`studio_audio_dsp`、`SetAudioTrackState`、`syncLock`）、字幕导出、跨端（`studio_peer_*`）、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/` 及任何冻结测试；
- **纯 Dart 约束**：`packages/studio_document/` 新增/修改文件零 `dart:io`/`dart:ffi`/`package:flutter/`；
- **不打开关闭项**：透明底色仍 fail-closed；不烧录字幕进 MP4/预览；
- **诚实范围**：仅云端 Linux 本地 `dart analyze` + `dart test` 验证，不宣称六端真机、UI 已接线或整包预览与导出一致。

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `set-sequence-background-rgba-edit-plan-20261218.md` | 全文新增 | G15 已放行不透明 `sequence.backgroundRGBA` 的预览↔导出渲染，但 `studio_document` 没有修改画布底色的可逆编辑命令，只能改原始 JSON | 起草 PEC G16 纯文档规划（专用 `SetSequenceBackgroundRgba(sequenceId, rgba)`，复用 `parseOpaqueSequenceBackgroundRgba`，fail-closed 与 `'restoreSnapshot'` 逐字节撤销/重做，端到端预览 == `encodeS1` 导出），送四家互审（零产品代码、未推送） | 啾啾接续 PEC G16 规划推进 |
