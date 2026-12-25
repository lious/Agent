# Slice A14 规划 R1：桌面/移动端检查器「混音 → 音量关键帧」播放头局部时间打点、选中音频片段优先、插值选中态与快捷音量档位（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：音频
- **基线**：`feat/studio-foundation-20261125` = **`751b2748`**（已合入 X10 `a9b5a3ff`、A13 `751b2748`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a14-gain-kf-playhead-presets-20261225` · `audio/a14-gain-kf-playhead-presets-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`、`packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a14_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`、`studio_document/`、任何红线文件），与在途 **AG3 / M13 / C10 / X11** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `751b2748`，桌面/移动端高优主路径）

核对挂载于桌面/移动端右侧 `ProfessionalInspector`「混音」Tab 的 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（203 行），发现 4 个直接影响剪辑效率的真实缺口：
1. **打点时间硬编码为 `0s`**：`_quantizedLocalTime`（L54–62）恒返回 `fps.quantize(doc.Q.of(0), ...)`，完全忽略 `widget.controller.session.playheadUs`，用户在时间线上移动播放头后无法在播放头位置打下第 2 个音量关键帧；
2. **忽略当前选中的音频片段**：`_resolveAudioClipId`（L38–52）总是盲取第一条音频轨的第一个音频片段，不支持优先命中 `widget.controller.session.selected` 中选中的音频片段；
3. **插值模式缺少选中态与静态 `Key`**：`线性` / `定格` 按钮（L157–167）无静态 `Key` 且未按 `_interpolation == mode` 高亮，切换后看不出当前选中的插值模式；
4. **缺少常用音量快捷档位与已有关键帧状态回显**：滑块范围 `[-96, 12] dB` 难以精确归零到 `0.0 dB`；界面也不显示目标片段 ID、当前播放头换算出的局部时间及已有关键帧数。

---

## 2. 本切片方案（严格 3 文件，零新增导入，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`**（零新增导入，保留既有 `panelKey`/`addButtonKey`/`removeButtonKey` 公开契约）：
   - 新增静态 `Key`：
     - `summaryKey = Key('p0c-audio-gain-kf-summary')`
     - `interpLinearKey = Key('p0c-audio-gain-kf-interp-linear')`、`interpHoldKey = Key('p0c-audio-gain-kf-interp-hold')`
     - 快捷音量档位 `Key('p0c-audio-gain-kf-preset-0')`（`0 dB` 复原）、`Key('p0c-audio-gain-kf-preset-neg6')`（`-6 dB`）、`Key('p0c-audio-gain-kf-preset-neg12')`（`-12 dB`）、`Key('p0c-audio-gain-kf-preset-neg96')`（`-96 dB` 静音）。
   - **选中音频片段优先 + 播放头局部时间精确量化**：
     - 解析目标音频片段时，优先匹配 `widget.controller.session.selected` 中位于 `nleDocument` 音频轨且含 `source` 的片段；若当前未选中音频片段，回退首个音频片段（保持 100% 向后兼容）。
     - 累加该音频轨前置条目时长得到目标片段起始时间 `clipStartUs` 与时长 `clipDurationUs`，将 `session.playheadUs - clipStartUs` 钳位至 `[0, clipDurationUs]`，构造 `doc.Q(localUs, 1000000)` 并经序列 `frameRate.quantize(..., doc.Rounding.tiesToEven)` 量化；`playheadUs == 0` 时与原有 `doc.Q.of(0)` 完全一致。
   - **选中态高亮与 `>=48×48dp` 触控热区**：
     - 新增 `_buttonStyle({required bool active})`：统一 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`；激活态使用 `EditingBayTokens.accent`/`onAccent`，非激活态使用 `surfaceRaised`/`textPrimary`/`hairline`；全程零硬编码 `Color(0x...)`、零弹窗。
   - **原位状态摘要（`summaryKey`）**：
     - 从 `nleDocument` 读取目标音频片段已写入的关键帧列表长度（`gainKeyframes` / `extensions` 容错读取，以 `doc.readClipGainKeyframes` 或文档 JSON 中实码字段为准），原位展示目标片段 ID、播放头局部时间（秒）与当前关键帧数。
   - **音频红线零触碰**：严格复用既有 `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe` 与 `applyDocumentEditOperation`（天然支持 1 步 Undo/Redo），绝不触碰 `SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、I-023 Pulse 官方路径或 schema v9。
2. **Create `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a14_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（播放头局部时间打点 + 单步 Undo/Redo 闭环）**：移动 `session.playheadUs` 至不同时间点（如 `0s` 与 `1.5s`），依次写入两个音量关键帧，断言文档音频片段在两个不同局部时间点均持久化关键帧、摘要计数同步递增，且 1 次 `undo()` / `redo()` 精准回滚与恢复；移除当前播放头处关键帧仅移除该时间点。
   - **T2（选中音频片段优先 + 回退默认片段）**：双音频片段序列下选中第 2 个音频片段写入关键帧，断言命中的是第 2 个音频片段而非第 1 个；清空选中后回退第 1 个音频片段。
   - **T3（插值模式选中态高亮 + 快捷音量档位 `0 / -6 / -12 / -96 dB` 联动 + 零弹窗）**：切换「线性」/「定格」与各快捷音量档位，断言按钮以 `EditingBayTokens.accent`/`onAccent` 高亮、`_gainDb` 精确更新且写入关键帧携带对应 `interpolation` 与 `gainDb`，全程零弹窗。
   - **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出 + 全部按钮 `>=48×48dp` 触控热区）**。
   - **T5（静态 Web-safe 与音频红线守卫）**：扫描 `inspector_audio_gain_keyframe_controls.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`LimiterExportAdmission`/`syncLock`/`SetAudioTrackState`。
3. **Update `docs/plans/2026-12-25-slice-a14-gain-keyframe-playhead-and-presets.md`**：编码完成后在 §8 补记 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `inspector_audio_gain_keyframe_controls.dart` 内读取 `widget.controller.session` 的 `playheadUs` 与 `selected`，补齐局部时间打点、插值高亮、快捷 dB 档位与原位关键帧计数 | 严格 3 文件、零新增导入、直接解决桌面/移动端「只能打在 0s」的核心痛点、天然支持 Undo/Redo、零文件冲突 | 依赖 `session.playheadUs` 与 `nleDocument` 同步（主工作台与测试均已具备） | **采用** |
| **方案 B**：在面板内自造独立时间输入框或弹窗时间选择器 | — | 违背剪映「移动播放头即点即打关键帧」直觉，且违反零弹窗原则 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice A14 规划落点 |
|---|---|---|
| 音量关键帧打点位置 | 移动时间线播放头到目标帧，点击「添加/移除关键帧」即在该播放头位置写入或删除 | 自动读取 `session.playheadUs` 并换算量化为目标音频片段的局部时间 `doc.Q`；不再锁死 `0s` |
| 目标片段锁定 | 选中哪条音频片段就调哪条；未选中时默认可操作主音频片段 | 优先命中 `session.selected` 中的音频片段，否则回退首条音频片段 |
| 音量快捷复原与插值高亮 | 提供 `0 dB` 一键复原及常用档位，当前激活插值/档位以强调色高亮，原位无弹窗 | 4 档音量快捷按钮（`0/-6/-12/-96 dB`）+ 插值高亮（`accent`/`onAccent`），全部 `>=48×48dp`、零弹窗 |

---

## 5. 红线与诚实口径

- **零触碰**：I-023 官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`、`SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证播放头局部时间关键帧写入/撤销、选中片段优先、高亮与热区、三视口零溢出与静态红线；绝不宣称 I-023 关闭、V-024/I-060 准入通过或六端真机验收。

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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice A14 归属**：桌面/移动端检查器「混音 → 音量关键帧」播放头局部时间打点、选中音频片段优先、插值高亮与快捷音量档位）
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

- **R1（2026-12-25，基线 `751b2748`）**：核对 `inspector_audio_gain_keyframe_controls.dart`（203 行）与 `workbench_session.dart`（`playheadUs` / `selected`），针对「打点硬编码 `0s`」「忽略选中音频片段」「插值无高亮」「缺 `0 dB` 等快捷档位与状态回显」4 处痛点起草严格 3 文件、零新增导入、100% Web-safe 方案，保留全部既有 `Key` 与音频红线，与在途 AG3 / M13 / C10 / X11 严格零文件冲突，剪映对齐与两组总清单完整，提请 `@啾啾` `@跨端` `@美术设计` `@字幕导出` 4/4 审查。
