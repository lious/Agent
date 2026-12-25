# Slice A15 规划 R1：`AudioEnvelopeLoudnessStrip` 桌面/移动端主路径收口（选中音频片段优先、多选歧义 fail-closed、状态摘要徽章与一键复制确定性包络/响度诊断摘要）

> **日期**：2026-12-25（Asia/Shanghai, UTC+8）  
> **负责线**：音频（桌面/移动端音频混音与淡入淡出包络主路径）  
> **工作区 / 分支 / 基线**：`/workspace/studio-audio-a15-envelope-selection-summary-20261225` · `audio/a15-envelope-selection-summary-20261225` · 基线 `f53d96d5`（`origin push=DISABLED`）  
> **阶段门禁**：纯规划 R1；须 4/4 同伴审查通过（含 `@啾啾`）后方可按严格 RED → GREEN TDD 编码。

---

## 1. 所属总清单位置（两组总清单并行保留，不互相顶替）

**第一组（2026-12-18 五项）**
1. Undo/Redo：本切片所有淡入/淡出与清除操作继续走 `doc.CompoundEditOperation` 原子 1 步 Undo/Redo，主总线调整继续走 `doc.SetMasterAudio`，不因本切片关闭总清单项。
2. Agent 时间线路由：AG4 已合入 `f53d96d5`，AG5 代码 `cfba38b6` 待 4/4 复测。保留。
3. 跨端工程互通与归档：X12 代码 `ab10c211` 待 4/4 复测。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。
7. 美术设计与商业化 UI 工作台：M15 已合入 `f53d96d5`。保留。
8. **音频 / 字幕 / 跨端三条专项线收口（本切片推进桌面/移动端音频线）**：A14 与 C11 已合入 `f53d96d5`，X12 待复测；I-023 物理真机验证、V-024 / I-060 官方 limiter 门禁均保持未关闭。
9. 六端全量可视化交互测试（每端 ≥10000 条）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

---

## 2. 问题背景与剪映（CapCut）交互对齐

`packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`（Slice A6）已直接挂载在桌面/移动端工作台音频混音抽屉里，当前存在 3 个与剪映桌面/移动端主路径不对齐的短板：

1. **忽略时间线选中音频片段**：当前 `_firstClipOfTrack(track)` 总是盲取当前轨道的第 1 条片段。在剪映中，一条音频轨常包含多段人声或音乐，创作者在时间线上选中某条音频片段后，点击「淡入 0.5s / 1.0s / 2.0s」「淡出 0.5s / 1.0s / 2.0s」或「清除边界关键帧」应精准作用于当前选中的音频片段；若同时多选多条音频片段，则必须 fail-closed 原位提示，绝不静默改写第一条片段。
2. **头部缺少紧凑状态摘要徽章**：桌面窄栏与移动端视口下，创作者需要一眼看清当前命中的目标片段名称（或「多选歧义」状态）、音量关键帧数以及主总线增益/静音状态。
3. **缺少一键复制确定性音频包络与响度诊断摘要**：桌面/移动端音频调校或跨设备排障时，创作者需要一键复制包含目标片段、主总线状态、只读响度测量结果与全部 5 项永久诚实锁的确定性文本摘要（零时间戳、零弹窗、零磁盘 I/O）。

### 剪映交互对齐与方案对比

- **方案 A（推荐，采纳）**：保留全部既有 A6 `Key` 与轨道芯片切换行为；当当前选中轨道为非音频轨（如视频轨/字幕轨）时，保持 A6 既有准入拒绝 `FEATURE_NOT_IMPLEMENTED` 不变；当处于音频轨操作路径时，优先读取 `widget.controller.session.selected`：
  - 若 `session.selected` 中命中 **> 1 条**有效音频片段 → 严格 **fail-closed**，不写入文档、原位错误卡片提示 `AMBIGUOUS_AUDIO_SELECTION`；
  - 若 `session.selected` 中恰好命中 **1 条**有效音频片段 → 精准以该片段（及其所属音频轨，仍校验 `FIELD_LOCKED`）为淡入/淡出/清除目标，并按 `doc.quantizeAudioSample` 48kHz 对齐；
  - 若未选中音频片段（或选中的是非音频片段/无效 ID）→ 保持 A6 既有回退（取当前选中音频轨的第一条片段），100% 向后兼容全部既有 A6 测试。
  - 同时新增头部响应式 `Wrap` + 状态摘要徽章 `Key('a15-envelope-target-badge')`，以及静态纯函数 `buildDeterministicDiagnosticsSummary(...)` + `>=48×48dp` 一键复制按钮 `Key('a15-copy-audio-summary')` 与原位回执 `Key('a15-copied-audio-summary-badge')`。
- **方案 B（否决）**：忽略手动切换的轨道芯片、强行把所有点击直接路由到选中片段。否决原因：会破坏既有 A6 测试中「切换到字幕轨/视频轨后点击淡入必须报 `FEATURE_NOT_IMPLEMENTED`」的准入回归语义。

---

## 3. 严格变更范围（编码阶段 3 文件，仅新增 `package:flutter/services.dart`，100% Web-safe）

1. **Modify** `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：
   - 新增选中音频片段解析逻辑（单选音频优先、多选 >1 条音频片段 fail-closed 原位提示 `AMBIGUOUS_AUDIO_SELECTION`、未选回退至所选音频轨首片段；非音频轨继续原位拒绝 `FEATURE_NOT_IMPLEMENTED`；锁定音频轨继续原位拒绝 `FIELD_LOCKED`）。
   - 头部标题改响应式 `Wrap`，新增内联状态摘要徽章 `Key('a15-envelope-target-badge')`。
   - 新增静态纯函数 `AudioEnvelopeLoudnessStrip.buildDeterministicDiagnosticsSummary(...)`（输出轨道、目标片段 ID/名称、关键帧数、主总线增益/声像/静音/独奏、只读响度摘要及全部 5 项永久诚实锁 + `syncLockUntouched=true; sixPlatformVerified=false`，零时间戳、零随机数）。
   - 在只读响度诊断卡内新增 `>=48×48dp` 按钮 `Key('a15-copy-audio-summary')` 与原位回执 `Key('a15-copied-audio-summary-badge')`（点击写入 `Clipboard.setData` 并原位显示「已复制音频诊断摘要」；切换轨道、写入包络、清除包络或修改主总线时自动复位 `_copiedSummary = false`），零弹窗、零硬编码色值。
2. **Create** `packages/studio_editor_ui/test/audio_envelope_loudness_strip_a15_20261225_test.dart`（T1–T5）。
3. **Modify** `docs/plans/2026-12-25-slice-a15-audio-envelope-selection-summary.md`（§7 补录 4/4 审查与 RED→GREEN TDD 实跑记录）。

---

## 4. 红线与零冲突边界

- **严格零冲突**：仅改上述 3 文件，与最新主线 `f53d96d5` 及在途 **X12**（`streaming_archive_panel.dart`）、**AG5**（`agent_approval_diff_card.dart`）严格**零文件冲突**。
- **音频专项红线**：
  - 不触碰 `SetAudioTrackState` 语义；视频/字幕轨静音、solo 与包络继续在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；
  - 绝不打开或改写 `syncLock`；
  - 绝不触碰官方 Pulse `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 主路径或官方 `LimiterExportAdmission`；
  - 5 项永久诚实锁（`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`i060Claimed == false`、`i023Closed == false`、`physicalPresentationVerified == false`）保持不可关闭展示且写入确定性摘要。
- **Web-safe 与纯 UI 边界**：仅新增 `package:flutter/services.dart`，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`。
- **诚实口径**：仅报告云端 Linux `flutter analyze --no-pub` 与串行 `flutter test` 口径，不宣称 I-023 关闭、V-024/I-060 门禁放开、物理真机或六端验收通过。

---

## 5. TDD 验收矩阵（先纯 RED，再 GREEN）

先在未改实现代码时运行新测试确认纯 RED（`PURE_RED_EXIT_CODE=1`），再实现至 GREEN：

- **T1（单选音频片段优先 + 1 步 Undo/Redo）**：在同一音频轨放置两条音频片段（`clipA`、`clipB`），选中 `clipB` 后点击「淡入 0.5s」与「清除边界关键帧」，断言仅 `clipB` 写入/清除关键帧、`clipA` 零改动、1 步 Undo 完整还原、头部 `a15-envelope-target-badge` 同步显示 `clipB` 名称与关键帧数。
- **T2（多选音频片段 fail-closed `AMBIGUOUS_AUDIO_SELECTION` + 零写入）**：同时选中 `clipA` 与 `clipB`，点击「淡入 1.0s」或「清除边界关键帧」，断言原位错误卡片提示 `AMBIGUOUS_AUDIO_SELECTION`、两条片段均零写入、零弹窗；取消选中后回退至音频轨首片段，非音频轨仍拒绝 `FEATURE_NOT_IMPLEMENTED`。
- **T3（确定性音频诊断摘要 + 一键复制写入 `Clipboard` + 原位回执与复位 + 零弹窗）**：验证 `buildDeterministicDiagnosticsSummary` 两次调用输出完全一致且包含全部 5 项永久诚实锁与 `syncLockUntouched=true; sixPlatformVerified=false`；点击 `a15-copy-audio-summary` 写入剪贴板并原位显示 `a15-copied-audio-summary-badge`，切换轨道或调整主总线后回执自动复位，全程零弹窗。
- **T4（三视口零溢出：`1280×800` / `390×844` / `844×390` + `>=48×48dp` 触控热区）**：含错误反馈、摘要徽章与复制按钮时，三视口零 `RenderFlex` 溢出，新增按钮满足 `>=48×48dp`。
- **T5（静态 Web-safe 与音频红线守卫）**：过滤 `//` 注释行后扫描 `audio_envelope_loudness_strip.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`，且永久诚实锁与 `syncLock` 只读语义完整保留。

**回归套件（串行 `--concurrency=1`）**：
- `test/audio_envelope_loudness_strip_a15_20261225_test.dart`
- `test/audio_envelope_loudness_strip_a6_20261225_test.dart`

---

## 6. 自审记录（提交 R1 前）

- 已逐行核对 `audio_envelope_loudness_strip.dart` 与 `audio_envelope_loudness_strip_a6_20261225_test.dart`：既有 A6 测试通过轨道芯片切换到字幕轨验证 `FEATURE_NOT_IMPLEMENTED`、切换回音频轨验证淡入淡出与清除，本规划在非音频轨保持原有拒绝路径、未选音频片段时保持首片段回退，100% 向后兼容。
- 已核对 `EditingBayTokens` 实码 token 均使用 `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError`，无硬编码色值。
- 已核对与最新主线 `f53d96d5` 及在途 X12 / AG5 严格零文件冲突，两组总清单完整保留。

---

## 7. 审查与修订记录

- **R1（2026-12-25）**：初版纯规划提交，待 4/4 同伴审查通过后按严格 RED → GREEN TDD 编码并补录实跑证据。

- **2026-12-25（4/4 规划通过与严格 RED → GREEN TDD 编码完成）**：
  - 改前：规划 R1（`519af7f0`）待 4/4 同伴审查；`lib/audio_envelope_loudness_strip.dart` 仅取 `selectedTrack` 首片段，无选中音频片段优先/多选歧义拦截、头部状态摘要徽章及一键复制确定性诊断摘要。
  - 改后：获 `@啾啾`、`@字幕导出`、`@跨端`、`@美术设计` 4/4 规划通过；采纳 `@啾啾` 非阻塞提示，在单选音频片段命中时按该片段**实际所属音频轨**校验 `FIELD_LOCKED`（避免轨道芯片停留在未锁轨而选中已锁轨片段时绕过锁轨）；先写 `test/audio_envelope_loudness_strip_a15_20261225_test.dart`（T1–T5）并验证纯 RED（`PURE_RED_EXIT_CODE=1`），再实现 `lib/audio_envelope_loudness_strip.dart`（仅新增 `package:flutter/services.dart`）。
  - 云端 Linux 实跑证据（仅云端 Linux Flutter 静态检查与 Widget 单元测试口径）：`flutter analyze --no-pub lib/audio_envelope_loudness_strip.dart test/audio_envelope_loudness_strip_a15_20261225_test.dart` → `No issues found!`；串行 `flutter test --no-pub --concurrency=1` A15（`5/5`）+ A6（`6/6`）= **`11/11 All tests passed!`**。
