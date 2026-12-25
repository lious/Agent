# Slice A14 规划 R2：桌面/移动端检查器「混音 → 音量关键帧」播放头局部时间打点、选中音频片段优先、插值选中态与快捷音量档位（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：音频
- **基线**：`feat/studio-foundation-20261125` = **`751b2748`**（与最新主线 `dec0a528` 严格零文件冲突）
- **独立工作区 / 分支**：`/workspace/studio-audio-a14-gain-kf-playhead-presets-20261225` · `audio/a14-gain-kf-playhead-presets-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R2（仅 1 份文档，零源码改动；已逐条吸纳 `@啾啾` R1 全部 3 条审查意见，齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`、`packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a14_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`、`studio_document/`、任何红线文件），与最新主线 `dec0a528` 及在途 **C10 / X11** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `751b2748`，桌面/移动端高优主路径）

核对挂载于桌面/移动端右侧 `ProfessionalInspector`「混音」Tab 的 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（203 行），发现 4 个直接影响剪辑效率的真实缺口：
1. **打点时间硬编码为 `0s`**：`_quantizedLocalTime`（L54–62）恒返回 `fps.quantize(doc.Q.of(0), ...)`，完全忽略 `widget.controller.session.playheadUs`，用户在时间线上移动播放头后无法在播放头位置打下第 2 个音量关键帧；
2. **忽略当前选中的音频片段**：`_resolveAudioClipId`（L38–52）总是盲取第一条音频轨的第一个音频片段，不支持优先命中 `widget.controller.session.selected` 中单选的音频片段，也未在多选多个音频片段时 fail-closed；
3. **插值模式缺少选中态与静态 `Key`**：`线性` / `定格` 按钮（L157–167）无静态 `Key` 且未按 `_interpolation == mode` 高亮，切换后看不出当前选中的插值模式；
4. **缺少常用音量快捷档位与已有关键帧状态回显**：滑块范围 `[-96, 12] dB` 难以精确归零到 `0.0 dB`；界面也不显示目标片段 ID、当前播放头换算出的局部时间及已有关键帧数。

---

## 2. 本切片方案（严格 3 文件，零新增导入，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`**（零新增导入，保留既有 `panelKey`/`addButtonKey`/`removeButtonKey` 公开契约）：
   - 新增静态 `Key`：
     - `summaryKey = Key('p0c-audio-gain-kf-summary')`
     - `interpLinearKey = Key('p0c-audio-gain-kf-interp-linear')`、`interpHoldKey = Key('p0c-audio-gain-kf-interp-hold')`
     - 快捷音量档位 `Key('p0c-audio-gain-kf-preset-0')`（`0 dB` 复原）、`Key('p0c-audio-gain-kf-preset-neg6')`（`-6 dB`）、`Key('p0c-audio-gain-kf-preset-neg12')`（`-12 dB`）、`Key('p0c-audio-gain-kf-preset-neg96')`（`-96 dB` 静音）。
   - **选中音频片段解析规则（与 AG3 多选 fail-closed 口径完全对齐）**：
     - 收集 `widget.controller.session.selected` 中在 `nleDocument` 音频轨上且含 `source` 的有效音频片段列表 `selectedAudioClips`；
     - `selectedAudioClips.length > 1`：**fail-closed**，不默默取第一个；写入/移除操作拒绝并原位提示 `AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段`；摘要区同步诚实显示多选提示；
     - `selectedAudioClips.length == 1`：命中该单选音频片段；
     - `selectedAudioClips.isEmpty`：回退 `nleDocument` 首个音频轨上的首个音频片段（保持 100% 向后兼容）。
   - **播放头局部时间校验（fail-closed 不钳位）+ 帧量化后再对齐 48kHz 音频采样点**：
     - 累加目标音频轨前置条目时长得到目标片段起点 `clipStartQ` 与时长 `clipDurationQ`，并将 `playheadUs` 表示为有理数 `playheadQ = doc.Q(BigInt.from(playheadUs), BigInt.from(1000000))`；
     - 局部时间 `localQ = playheadQ - clipStartQ`；
     - **严禁钳位写入**：若 `localQ < doc.Q.of(0)` 或 `localQ > clipDurationQ`（播放头未落在目标音频片段范围内），写入/移除操作 **fail-closed 拒绝**并原位反馈 `PLAYHEAD_OUT_OF_CLIP：播放头不在目标音频片段范围内，请先将播放头移至该片段内`，零文档改动；摘要区同步显示「播放头不在当前片段内」；
     - **两级量化防止 29.97fps 抛 `KEYFRAME_NOT_ON_SAMPLE`**：先按序列帧率 `fps.quantize(localQ, doc.Rounding.tiesToEven)`，再调用 `studio_document.dart` 已导出的 `doc.quantizeAudioSample(frameQuantized, doc.Rounding.tiesToEven)` 对齐 48kHz 官方采样网格（零新增导入），并确保量化后仍位于 `[0, clipDurationQ]`（极边界处如超出 `clipDurationQ` 则以 `doc.Rounding.floor` 对齐采样点以防越界）；`playheadUs == 0` 且首片段从 `0` 开始时结果仍为 `doc.Q.of(0)`，与既有行为 100% 等价。
   - **选中态高亮与 `>=48×48dp` 触控热区**：
     - 新增 `_buttonStyle({required bool active})`：统一 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`；激活态使用 `EditingBayTokens.accent`/`onAccent`，非激活态使用 `surfaceRaised`/`textPrimary`/`hairline`；全程零硬编码 `Color(0x...)`、零弹窗。
   - **原位状态摘要（`summaryKey`）**：
     - 从 `nleDocument` 读取目标音频片段已写入的 `gainKeyframes` 数量，原位展示目标片段 ID、播放头局部时间（或「播放头不在片段内」/「多选请单选」状态）与当前关键帧数。
   - **音频红线零触碰**：严格复用既有 `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe` 与 `applyDocumentEditOperation`（天然支持 1 步 Undo/Redo），绝不触碰 `SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、I-023 Pulse 官方路径或 schema v9。
2. **Create `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a14_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（播放头局部时间打点 + 29.97fps `30000/1001` 48kHz 采样对齐 + 单步 Undo/Redo 闭环）**：
     - 30fps 序列下在 `0s` 与 `1.5s` 分别写入关键帧，验证两个局部时间点均持久化、摘要计数递增、单步 `undo()`/`redo()` 完整回滚与恢复、移除仅删除当前播放头点；
     - **29.97fps（`30000/1001`）序列**下将播放头移至第 1 帧附近（非整数采样点 `1001/30000 s = 1601.6 samples`），验证经 `fps.quantize` + `doc.quantizeAudioSample` 后成功写入且不抛 `KEYFRAME_NOT_ON_SAMPLE`，写入时间满足 `doc.quantizeAudioSample(t) == t`。
   - **T2（单选音频片段优先 + 播放头越界 fail-closed 不钳位 + 多选音频片段 fail-closed）**：
     - 双音频片段序列（片段 A `[0, 2s]`，片段 B `[2s, 4s]`）：单选 B 且播放头在 `2.5s` 时命中 B 写入局部 `0.5s`；单选 B 但播放头在 `0.5s`（不在 B 内）时 **fail-closed 拒绝**、原位提示 `PLAYHEAD_OUT_OF_CLIP` 且文档零改动（绝不钳位到 `0s`）；同时选中 A 与 B 时 **fail-closed 拒绝**、原位提示 `AMBIGUOUS_AUDIO_SELECTION` 且文档零改动；清空选中且播放头在 `0.5s` 时回退片段 A。
   - **T3（插值模式选中态高亮 + 快捷音量档位 `0 / -6 / -12 / -96 dB` 联动 + 零弹窗）**：切换「线性」/「定格」与各快捷音量档位，断言按钮以 `EditingBayTokens.accent`/`onAccent` 高亮、`_gainDb` 精确更新且写入关键帧携带对应 `interpolation` 与 `gainDb`，全程零弹窗。
   - **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出 + 全部按钮 `>=48×48dp` 触控热区）**。
   - **T5（静态 Web-safe 与音频红线守卫）**：扫描 `inspector_audio_gain_keyframe_controls.dart`（去注释代码行），断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`LimiterExportAdmission`/`syncLock`/`SetAudioTrackState`。
3. **Update `docs/plans/2026-12-25-slice-a14-gain-keyframe-playhead-and-presets.md`**：编码完成后在 §8 补记 R2 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：读取 `session.playheadUs` 与 `session.selected`；帧量化后再调用 `doc.quantizeAudioSample`；播放头越界与多选音频均 fail-closed 原位拒绝 | 严格 3 文件、零新增导入、兼容 29.97fps 非整数帧率且不静默误打点、与剪映与 AG3 语义完全一致、零文件冲突 | 播放头未在片段内时需先移播放头（符合剪映操作习惯） | **采用** |
| **方案 B**：播放头越界时钳位到片段起止点并多选时默默取第一个 | — | 与剪映「播放头落在该片段才打点」和 AG3 多选 fail-closed 语义冲突，容易误改错片段或端点 | 拒绝（R2 已按审查意见移除） |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice A14 规划落点 |
|---|---|---|
| 音量关键帧打点位置 | 播放头落在目标音频片段上才可在播放头处添加/移除关键帧；播放头不在该片段上不静默在端点误打 | 计算 `playheadQ - clipStartQ`；越界 fail-closed 原位提示 `PLAYHEAD_OUT_OF_CLIP`；范围内先帧量化再 `doc.quantizeAudioSample` 对齐 48kHz 采样 |
| 目标片段锁定 | 单选哪条音频片段就调哪条；多选不静默误改某一条；未选时默认回退主音频片段 | 单选命中该片段；多选 `>1` 条有效音频 fail-closed 原位提示 `AMBIGUOUS_AUDIO_SELECTION`；未选回退首条音频 |
| 音量快捷复原与插值高亮 | 提供 `0 dB` 一键复原及常用档位，当前激活插值/档位以强调色高亮，原位无弹窗 | 4 档音量快捷按钮（`0/-6/-12/-96 dB`）+ 插值高亮（`accent`/`onAccent`），全部 `>=48×48dp`、零弹窗 |

---

## 5. 红线与诚实口径

- **零触碰**：I-023 官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`、`SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证播放头局部时间关键帧写入/撤销（含 29.97fps 48kHz 采样对齐）、越界与多选 fail-closed、高亮与热区、三视口零溢出与静态红线；绝不宣称 I-023 关闭、V-024/I-060 准入通过或六端真机验收。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice A14 归属**：桌面/移动端检查器「混音 → 音量关键帧」播放头局部时间打点、29.97fps 采样对齐、越界/多选 fail-closed、插值高亮与快捷音量档位）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-audio-a14-gain-kf-playhead-presets-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/inspector_audio_gain_keyframe_controls.dart \
  test/inspector_audio_gain_keyframe_a14_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/inspector_audio_gain_keyframe_a14_20261225_test.dart \
  test/main_shell_p0c_editing_entrypoints_20261219_test.dart
```

---

## 8. 自审与文档修改记录

| 日期 | 轮次 | 提出方 | 修改文档与章节 | 改前 | 改后 | 状态 |
|---|---|---|---|---|---|---|
| 2026-12-25 | R1 初稿 | 音频 | `docs/plans/2026-12-25-slice-a14-gain-keyframe-playhead-and-presets.md` 全文 | 无 | 基于 `751b2748` 起草 Slice A14 规划 R1（`94358189`） | 已完成 R1 评审 |
| 2026-12-25 | R2 修订 | `@啾啾` R1 意见 #1 | 本文 §2 / §4 / §5 / §6（T1） | 仅按序列 `frameRate.quantize` 量化局部时间，未对齐 48kHz 音频采样网格 | 帧量化后再调用 `doc.quantizeAudioSample`（`studio_document.dart` 已导出，零新增导入）对齐 48kHz 采样，并在 T1 实测覆盖 29.97fps（`30000/1001`）防止 `KEYFRAME_NOT_ON_SAMPLE` | R2 4/4 通过并已实现 |
| 2026-12-25 | R2 修订 | `@啾啾` R1 意见 #2 | 本文 §2 / §3 / §4（T2） | 将 `playheadUs - clipStartUs` 钳位至 `[0, clipDurationUs]` 后继续写入 | 播放头不在目标音频片段范围内时 **fail-closed 拒绝**并原位提示 `PLAYHEAD_OUT_OF_CLIP`，零文档改动、绝不静默钳位端点，并在 T2 实测覆盖 | R2 4/4 通过并已实现 |
| 2026-12-25 | R2 修订 | `@啾啾` R1 意见 #3 | 本文 §1 / §2 / §3 / §4（T2） | 未写明多选多个音频片段时的处理策略 | 与 AG3 口径一致：命中 `>1` 条有效文档音频片段时 **fail-closed 拒绝**并原位提示 `AMBIGUOUS_AUDIO_SELECTION`，不默默取第一条，并在 T2 实测覆盖 | R2 4/4 通过并已实现 |
| 2026-12-25 | 编码验收 | 音频 | `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`、`packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a14_20261225_test.dart` | 硬编码 `0s`、盲取首片段、无插值高亮与快捷档位 | R2 获 4/4 后严格按 RED (`PURE_RED_EXIT_CODE=1`) → GREEN TDD 实现：帧量化+`doc.quantizeAudioSample` 48kHz 对齐（含 29.97fps）、越界 `PLAYHEAD_OUT_OF_CLIP` 与多选 `AMBIGUOUS_AUDIO_SELECTION` fail-closed、插值高亮与 4 档音量预设、`>=48×48dp` 与三视口零溢出；云端 Linux 实跑 `flutter analyze --no-pub` 0 issues，串行 A14 (5/5) + `main_shell_p0c_editing_entrypoints_20261219_test` (4/4) = 9/9 全绿 | 待 4/4 代码复测 |
