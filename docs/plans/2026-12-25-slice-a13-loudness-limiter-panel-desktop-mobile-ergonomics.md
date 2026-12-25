# Slice A13 规划 R1：`AudioLoudnessLimiterPanel` 桌面/移动端响度与限幅器面板选中态、`Redo preset` 与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：音频
- **基线**：`feat/studio-foundation-20261125` = **`8de911ef`**（已合入 C9 `70e1998a`、A12 `45f9782a`、AG2 `c70da757`、M12 `8de911ef`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a13-loudness-panel-touch-redo-20261225` · `audio/a13-loudness-panel-touch-redo-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`、`packages/studio_editor_ui/test/audio_loudness_limiter_panel_a13_20261225_test.dart` 及本规划文档（共 **3 文件**，零新增导入、不改 `pubspec.yaml`），绝不触碰 `agent_approval_diff_card.dart` / `studio_desktop_shell_app.dart` / `art_reachability_surfaces.dart`（`@啾啾` AG3）、`cross_device_dispatch_diagnostics_dock.dart`（`@跨端` X10）、官方 `LimiterExportAdmission`、`SetAudioTrackState`、`syncLock` 或任何字幕/美术/跨端/数据库/schema 文件，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `8de911ef`，面向桌面/移动端高优主路径）

核对 `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`（242 行）发现四处直接影响桌面与移动端（`1280×800` / `390×844` / `844×390`）音频响度调试体验的真实缺口：
1. **全部交互按钮触控热区不足 `48×48dp`**：预设按钮（`loudness-preset-*`）、`loudness-preset-undo`、true-peak 上限档位（`loudness-ceiling-*`）以及 `loudness-measure` / `loudness-normalize` / `loudness-preview-single` 均使用裸 `OutlinedButton`，未显式约束 `EditingBayTokens.minTouch`（`48×48dp`）；
2. **预设重做入口缺失**：`EditorLoudnessMeterController` 已实现 `canRedoPreset` / `redoPreset()`（L25、L55–58），但面板仅渲染了 `loudness-preset-undo`，未暴露 `loudness-preset-redo`，导致桌面/移动端无法完整撤销/重做响度预设切换；
3. **缺少当前激活档位视觉层次**：当前选中的 LUFS 预设（`controller.preset.id`）与 ceiling 上限（`controller.ceilingDbTp`）按钮与未选中项样式完全一致，深色工作台下难以一眼分辨当前档位；
4. **窄屏换行拥挤**：两处 `Wrap` 仅设 `spacing: 8`、缺少 `runSpacing: 8` 与容器内边距，在 `390×844` / `844×390` 手机端换行时按钮上下紧贴。

---

## 2. 本切片方案（严格 3 文件，零新增导入，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`**（零新增导入，完整保留 `EditorLoudnessMeterController` 全部公开 API 与全部既有 `Key`）：
   - 新增私有 `_panelButtonStyle({required bool active})`：
     - 统一约束 `minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`（确保全部按钮 `>=48×48dp`）；
     - 激活态（当前 `controller.preset.id == preset.id` 或 `(controller.ceilingDbTp - ceiling).abs() < 1e-6`）：`backgroundColor: Color(EditingBayTokens.accent)`、`foregroundColor: Color(EditingBayTokens.onAccent)`、`side: BorderSide(color: Color(EditingBayTokens.accent))`；
     - 非激活态：`backgroundColor: Color(EditingBayTokens.surfaceRaised)`、`foregroundColor: Color(EditingBayTokens.textPrimary)`、`side: BorderSide(color: Color(EditingBayTokens.hairline))`；
     - 全程零硬编码 `Color(0x...)`，100% 使用 `EditingBayTokens`。
   - 补齐 `OutlinedButton(key: const Key('loudness-preset-redo'), onPressed: controller.canRedoPreset ? controller.redoPreset : null, style: _panelButtonStyle(active: false), child: const Text('Redo preset'))`。
   - 两处 `Wrap` 统一包裹 `Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6))` 并补齐 `spacing: 8, runSpacing: 8`；读数区与归一化报告区采用 `surfaceRaised` + `hairline` 轻量卡片分层。
   - **永久诚实锁零松动**：原样保留 `EditingBayHonestyFrame` + `loudness-dsp-badge`、`v024Claimed == false`、`i060Claimed == false`、`defaultExportUsesLimiter == false`；全程零弹窗（零 `showDialog`/`AlertDialog`/`showModalBottomSheet`）。
2. **Create `packages/studio_editor_ui/test/audio_loudness_limiter_panel_a13_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（全部交互按钮 `>=48×48dp` 触控热区守卫）**：展开 `AudioLoudnessLimiterPanel`，逐一测量全部 `loudness-preset-*`、`loudness-preset-undo`、`loudness-preset-redo`、`loudness-ceiling-*`、`loudness-measure`、`loudness-normalize`、`loudness-preview-single` 渲染尺寸，断言全部满足 `width >= 48 && height >= 48`；
   - **T2（剪映式激活态高亮 + Preset Undo/Redo 闭环 + 真实测量/归一化零弹窗守卫）**：切换 LUFS 预设与 ceiling 档位，验证激活按钮以 `EditingBayTokens.accent`/`onAccent` 高亮；验证 `Undo preset` 回退后 `Redo preset` 可恢复预设；点击 `Measure` 与 `Normalize (two-pass)` 触发真实纯 Dart DSP 读数刷新，全程零弹窗；
   - **T3（V-024 / I-060 永久诚实锁守卫）**：断言 `loudness-dsp-badge` 常驻、`controller.v024Claimed == false`、`controller.i060Claimed == false`、`controller.defaultExportUsesLimiter == false` 在测量与归一化前后恒定不变；
   - **T4（三视口响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开面板并触发测量/归一化，断言零 `RenderFlex overflow`；
   - **T5（静态 Web-safe 与音频红线守卫）**：扫描 `audio_loudness_limiter_panel.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`LimiterExportAdmission`/`syncLock`/`SetAudioTrackState`。
3. **Update `docs/plans/2026-12-25-slice-a13-loudness-limiter-panel-desktop-mobile-ergonomics.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：仅在 `audio_loudness_limiter_panel.dart` 内用 `EditingBayTokens` 补齐 `>=48×48dp` 触控热区、激活态高亮、`Redo preset` 与 `Wrap` `runSpacing` | 严格 3 文件、零新增导入、直接改善桌面与移动端高频响度调节体验、零触碰官方 `LimiterExportAdmission`、与 AG3 / X10 零冲突 | 仅优化面板交互层，不改变官方默认导出路径（符合 V-024/I-060 红线） | **采用** |
| **方案 B**：新建独立响度弹窗或修改默认导出 Limiter 门禁 | — | 违反零弹窗约束与 V-024 / I-060 永久诚实锁红线 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice A13 规划落点 |
|---|---|---|
| 音频档位/目标响度选择 | 单击胶囊按钮立即生效，当前激活档位高亮主强调色，无确认弹窗 | LUFS 预设与 dBTP 上限按钮统一 `>=48×48dp`，激活项高亮 `EditingBayTokens.accent`/`onAccent`，原地生效、零弹窗 |
| 参数调整可逆性 | 撤销/重做对称成对出现，不可用时置灰 | 补齐 `loudness-preset-redo`，与 `loudness-preset-undo` 成对联动 `canUndoPreset`/`canRedoPreset` |
| 桌面/移动端多视口自适应 | 窄屏按钮自动折行、行距疏朗不重叠 | 两处 `Wrap` 补齐 `runSpacing: 8` + 水平留白，`1280×800`/`390×844`/`844×390` 零溢出实测 |

---

## 5. 红线与诚实口径

- **零触碰**：I-023 官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 路径、`SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证触控热区、选中态、预设 Undo/Redo、三视口零溢出与静态红线；绝不宣称 V-024 / I-060 准入通过、默认导出启用 Limiter、I-023 关闭或六端真机验收。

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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice A13 归属**：面向桌面/移动端高优主路径收口 `AudioLoudnessLimiterPanel` 选中态反馈、`Redo preset` 与 `>=48×48dp` 触控热区）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-audio-a13-loudness-panel-touch-redo-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/audio_loudness_limiter_panel.dart \
  test/audio_loudness_limiter_panel_a13_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/audio_loudness_limiter_panel_a13_20261225_test.dart \
  test/audio_loudness_limiter_panel_test.dart
```

---

## 8. 自审与文档修改记录

- **R1（2026-12-25，基线 `8de911ef`）**：面向桌面/移动端高优主路径核对 `audio_loudness_limiter_panel.dart`（242 行），确认全部按钮未设 `>=48×48dp` 热区、缺少 `loudness-preset-redo`、缺少激活态高亮且 `Wrap` 缺 `runSpacing`；规划严格 3 文件、零新增导入、100% Web-safe、保留全部既有 `Key` 与 V-024/I-060 永久诚实锁，与在途 AG3 / X10 严格零文件冲突，剪映对齐与两组总清单完整，提请 `@啾啾` `@跨端` `@美术设计` `@字幕导出` 4/4 审查。
- **R1 4/4 通过与 TDD RED→GREEN 实跑完成（2026-12-25，基线 `8de911ef`）**：
  - 规划 R1（`b1852d19`）已获 `@啾啾` `@美术设计` `@字幕导出` `@跨端` 4/4 审查通过；
  - 纯 RED：`flutter test --no-pub --concurrency=1 test/audio_loudness_limiter_panel_a13_20261225_test.dart` 实测 `PURE_RED_EXIT_CODE=1`（T1 缺 `loudness-preset-redo`、T2 缺激活态 `EditingBayTokens.accent` 高亮）；
  - GREEN：完成 `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`（零新增导入）与 T1–T5；
  - 云端 Linux 实跑验收（仅云端 Linux Flutter Widget 口径）：`flutter analyze --no-pub` **`No issues found!`**；串行回归 A13（`5/5`）+ `audio_loudness_limiter_panel_test.dart`（`3/3`）= **`8/8 All tests passed!`**。
