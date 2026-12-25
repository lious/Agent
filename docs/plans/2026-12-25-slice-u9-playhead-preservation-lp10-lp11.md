# Slice U9 规划 R1：`DesktopWorkbenchSession` 撤销 / 重做与面板取消默认保留播放头位置（关闭 LP-10 / LP-11 与面板空改指纹污染，2026-12-25 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅含 1 份纯规划文档，零产品代码、零测试代码；须获 `Studio开发` 4/4 审阅通过后方可按严格 RED → GREEN TDD 编码。
> **工作区 / 分支 / 基线**：`/workspace/studio-jiujiu-u9-playhead-plan-20261225` · 分支 `jiujiu/u9-playhead-preservation-20261225` · 基线 **`0626a701`**（Slice U8e 合入后最新主线）· `push=DISABLED`。
> **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/workbench_session.dart` 与 1 个全新测试文件，与在途 **M9**（`desktop_workbench_shell.dart`）、**A9**（`studio_desktop_shell_app.dart` / `shell_panel_host.dart` / `desktop_workbench_shell.dart` / `professional_workbench_panels.dart`）、**X7**（`device_pairing_panel.dart`）严格**零文件冲突**。

---

## 1. 背景与实码缺口核对（基线 `0626a701`）

`docs/studio/preview-export-consistency/g54-live-playback-consistency-plan-20261224.md` §1.3 明确记录了两项归属 Undo/Redo 线的未关闭缺口，并在今日实码（`0626a701`）中逐行复核确认依然存在：

1. **LP-10（撤销 / 重做回退播放头）**：
   - `packages/studio_editor_ui/lib/workbench_session.dart:3011-3031` 的 `undo()` / `redo()` 均调用 `_restore(...)`。
   - `workbench_session.dart:3290-3308` 的 `_restore(_Snapshot snap)` 第 `3299` 行无条件执行 `playheadUs = snap.playheadUs;`，导致用户在时间线上移动播放头后按撤销/重做时，播放头被强行拉回历史快照时刻。
2. **LP-11（面板会话取消回退播放头）**：
   - `workbench_session.dart:1646-1657` 的 `cancelPanelSession()` 调用 `_restore(active.base)`，若用户在打开参数面板期间拖拽过播放头或保持连续播放，点击「取消」时播放头会被强行拉回打开面板时的旧位置，进而触发 L1652 的 `playbackClock.stop()` 强制停表重锚。
3. **关联缺陷（面板 Apply 空改指纹被 `playheadUs` 污染）**：
   - `workbench_session.dart:1633-1674` 的 `beginPanelSession()` 与 `applyPanelSession()` 直接用 `jsonEncode(toProjectJson())` 计算 `baseFingerprint` / `currentFingerprint`。
   - 但 `workbench_session.dart:2414` 的 `toProjectJson()` 包含 `'playheadUs': playheadUs`。因此用户打开面板后若未修改任何编辑参数、仅移动了播放头或让时间线继续播放了一段，再点「应用」会被误判为有真实编辑，向 `_undo` 压入一条无实质改动的空撤销记录并清空 `_redo`。

---

## 2. 目标与剪映交互对齐明细（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 基线 `0626a701` 现状 | Slice U9 规划落点 |
| --- | --- | --- | --- |
| 移动播放头后按「撤销 / 重做」 | 只还原时间线内容与参数，不把播放头拉回旧位置；若还原后总时长变短，播放头钳到新结尾 | `_restore` 覆盖 `playheadUs = snap.playheadUs`，播放头跳回旧点（LP-10） | `_restore` 保留当前 `playheadUs`，仅执行 `playheadUs = playheadUs.clamp(0, timelineDurationUs)` |
| 播放中或拖动播放头后取消参数面板 | 参数立刻回退到打开面板前，播放头停在当前位置不跳动、连续播放不被打断 | `cancelPanelSession` 拉回 `active.base.playheadUs` 并触发停表（LP-11） | 保留当前 `playheadUs`（仅超长时钳位）；仅当钳位确实改变了 `playheadUs` 且 `isPlaying == true` 时才重锚 `playbackClock` |
| 打开面板未改参数、仅移动播放头/播放后点「应用」 | 视为无修改，不新增撤销步、不清空已有重做栈 | `toProjectJson()` 含 `playheadUs`，导致指纹变化并污染 `_undo` / 清空 `_redo` | 面板指纹 helper `_panelEditFingerprint()` 剥离顶层 `'playheadUs'` 后比较；`toProjectJson()` 公开序列化格式不变 |
| 播放中按「撤销 / 重做」导致时间线缩短 | 播放头钳位到新总时长且时钟不漂移；未缩短时继续在当前位置播放 | `_restore` 跳回旧 `playheadUs` 且 `undo()`/`redo()` 未同步检查 `playbackClock` | `undo()` / `redo()` 同样在 `isPlaying && playheadUs != prevPlayheadUs` 时执行 `playbackClock.stop(); _lastClockDeliveryFrameIndex = null;` |

---

## 3. 精确文件范围（严格 3 文件）

1. **计划文档（本文件）**：`docs/plans/2026-12-25-slice-u9-playhead-preservation-lp10-lp11.md`
2. **源码改动（100% 纯 Dart / Web-safe，仅 1 文件）**：`packages/studio_editor_ui/lib/workbench_session.dart`
   - 新增私有 helper `String _panelEditFingerprint()`：取 `toProjectJson()` 后移除顶层 `'playheadUs'` 再 `jsonEncode`，供 `beginPanelSession()` 与 `applyPanelSession()` 使用（不改变 `toProjectJson()` 返回结构与字段）。
   - 修改 `_restore(_Snapshot snap)`：移除 `playheadUs = snap.playheadUs;`，改为 `playheadUs = playheadUs.clamp(0, timelineDurationUs);`（保留 `_Snapshot.playheadUs` 字段或仅不覆盖，不破坏快照构造）。
   - `cancelPanelSession()`、`undo()`、`redo()`：在 `_restore(...)` 前记录 `prevPlayheadUs = playheadUs`，调用 `_restore(...)` 后若 `isPlaying && playheadUs != prevPlayheadUs`（仅当时间线缩短触发钳位），执行 `playbackClock.stop(); _lastClockDeliveryFrameIndex = null;`。
3. **新增测试文件**：`packages/studio_editor_ui/test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart`

---

## 4. TDD 验收矩阵（编码阶段先确认纯净 RED，再 GREEN）

- **T1（LP-10 常规撤销/重做保留播放头）**：修改片段参数/时长后移动 `playheadUs` 到新位置，执行 `undo()` 再 `redo()`：内容按预期回退/重做，两次操作后 `playheadUs` 均保持在用户移动后的位置不变。
- **T2（LP-10 缩短时间线时安全钳位与播放时钟重锚）**：添加超出原 10 s 末尾的片段使 `timelineDurationUs` 变长，将 `playheadUs` 移至新尾部（如 `14s`）并开启 `isPlaying`，执行 `undo()` 使 `timelineDurationUs` 缩回更短长度：`playheadUs` 被钳位至新 `timelineDurationUs`（不越界、也不跳回 0），且 `playbackClock` 状态安全重置。
- **T3（LP-11 面板取消保留播放头，含播放中连续播放场景）**：打开面板会话 → 修改参数 → 拖动/推进 `playheadUs` → `cancelPanelSession()`：参数回退至打开面板前，`undoDepth` / `redoDepth` 不变，`playheadUs` 保持在取消前位置不被拉回，且在 `isPlaying == true` 且未发生越界钳位时不打断连续播放时钟。
- **T4（面板 Apply 空改不因 `playheadUs` 变化污染撤销栈）**：已有一次历史并执行一次 `undo()` 使 `redoDepth == 1`；打开面板会话 → 不改任何编辑参数、仅移动 `playheadUs` → `applyPanelSession()` 返回 `false`，`undoDepth` 不增、`redoDepth` 保持 `1`；确认 `toProjectJson()['playheadUs']` 仍正常序列化当前播放头。
- **T5（静态 Web-safe 与红线守卫）**：`workbench_session.dart` 零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `showDialog`；既有 `u2_*`、`u3_*`、`u8b_*`、`g54_*`、`g55_*`、`g56_*` 全绿不回归。

**编码后云端 Linux 实跑回归命令（仅云端 Linux 口径）**：

```bash
flutter analyze --no-pub lib/workbench_session.dart test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart \
  test/u2_panel_edit_session_ux_20261224_test.dart \
  test/u2_workbench_history_facade_20261224_test.dart \
  test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart \
  test/u8b_wire3_desktop_session_slider_preview_20261225_test.dart \
  test/pec/g54_live_playback_clock_and_stepping_20261224_test.dart \
  test/preview_export_consistency/g55_l2_scrub_coalesce_20261224_test.dart \
  test/preview_export_consistency/g56_l3_drop_proxy_yield_20261224_test.dart
```

---

## 5. 红线与诚实边界

- 零触碰：`remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、SQLite `user_version=9`、`PRAGMA journal_mode=WAL` / `PRAGMA synchronous=FULL`、官方 U4 基准、`native/`。
- 永久诚实锁不变：`previewExportConsistent=false`、`i023Closed=false`、`sixPlatformVerified=false`、`directRtcAvailable=false`、`syncLock=false`、字幕零烧录。
- 仅云端 Linux Flutter/Dart 口径，不宣称真机、六端、物理音画同步、付费接口或商店发行验收通过。
- 独立工作区 `push=DISABLED`，不推送、不改 `main`、不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区。

---

## 6. 剩余总清单（两组完整保留，互不顶掉）

**Group A（2026-12-18/24 五项核心能力）**：
1. Undo/Redo（B-1/B-2/B-3 已在 U8e 达标；B-4 官方 Cancel 为诚实未达标边界；本切片 U9 关闭 LP-10 / LP-11 与面板空改指纹污染）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致（PEC）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条互不相同用例；等其他功能与 UI 工作完成后再继续编写）

---

## 7. 审核修改记录

- **R1（2026-12-25）**：基于主线 `0626a701` 实码核对起草纯文档规划，提请 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 审阅。

---

## 8. 编码与实跑记录（Stage 3 编码 / Stage 4 测试）

- **审查结论**：Slice U9 规划 R1（`7268ccb3`）已获 `Studio开发` 群 `@字幕导出` `@音频` `@跨端` `@美术设计` 4/4 同伴审查通过，按严格 RED → GREEN TDD 进入编码。
- **编码范围**：严格 3 文件——`packages/studio_editor_ui/lib/workbench_session.dart`、新建 `packages/studio_editor_ui/test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart`、本规划文档（仅本节补记）。
- **RED（源码未改，仅新增测试）**：`flutter test --no-pub --concurrency=1 test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`，6/6 均为断言失败（非编译错误）：
  - T1：undo 后 `Expected: <6500000> Actual: <1000000>`（LP-10 播放头被拉回快照）；
  - T2：undo 缩短时间线后 `Expected: <10000000> Actual: <6000000>`（播放头回到快照 6 s，而非钳到新结尾 10 s）；
  - T3：cancel 后 `Expected: <4500000> Actual: <1000000>`（LP-11 播放头被拉回打开面板时位置）；
  - T3b：面板内插入延长时间线后取消，`Expected: <10000000> Actual: <6000000>`；
  - T4：仅移动播放头后 `activePanelSessionHasChanges` `Expected: false Actual: <true>`；
  - T5：`_panelEditFingerprint()` 尚不存在。
- **GREEN（最小源码改动）**：
  - `_restore` 不再执行 `playheadUs = snap.playheadUs;`，改为 `playheadUs = playheadUs.clamp(0, timelineDurationUs);`（保留 `_Snapshot.playheadUs` 字段与快照构造）；
  - 新增 `_panelEditFingerprint()`（`toProjectJson()` 副本移除顶层 `'playheadUs'` 后 `jsonEncode`），`beginPanelSession()`、`applyPanelSession()` 与 `activePanelSessionHasChanges` 改用它；`toProjectJson()` 公开序列化格式不变，仍输出 `'playheadUs'`；
  - `undo()` / `redo()` 在 `_restore` 前记录 `prevPlayheadUs`，之后调用新增 `_reanchorClockIfPlayheadClamped(prevPlayheadUs)`：仅当 `isPlaying && playheadUs != prevPlayheadUs` 时 `playbackClock.stop(); _lastClockDeliveryFrameIndex = null;`；`cancelPanelSession()` 基线已有同等判断，行为随 `_restore` 保留播放头后自然变为「仅钳位时重锚」。
  - 说明：`activePanelSessionHasChanges` 一并改用剥离播放头的指纹，避免仅移动播放头时面板栏误显示「未应用修改」，与 Apply 空改判定保持一致（仍在同一源码文件内）。
- **GREEN 实跑（仅云端 Linux Flutter 口径）**：
  - `flutter test --no-pub --concurrency=1 test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart` → U9 `6/6 All tests passed!`；
  - `flutter analyze --no-pub lib/workbench_session.dart test/undo_redo/u9_playhead_preservation_lp10_lp11_20261225_test.dart` → `No issues found!`；
  - 串行回归 `flutter test --no-pub --concurrency=1` U9 + `u2_panel_edit_session_ux` + `u2_workbench_history_facade` + `u3_workbench_coverage_and_bypass_guard` + `u8b_wire3_desktop_session_slider_preview` + `pec/g54_live_playback_clock_and_stepping` + `preview_export_consistency/g55_l2_scrub_coalesce` + `preview_export_consistency/g56_l3_drop_proxy_yield` → `59/59 All tests passed!`；
  - 追加串行回归 `test/undo_redo/`（含 U4 / U5）+ U2 ×2 + U3 + U8b wire ×4 → `61/61 All tests passed!`；
  - 包级 `flutter analyze --no-pub` 改动前后均为 `122 issues found`，问题清单逐条一致，且无一涉及 `workbench_session.dart` 或 U9 测试（均为既有其他文件问题）。
- **红线**：零触碰 `remainingAcceptance`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`u4_undo_redo_benchmark_20261224.dart`；`workbench_session.dart` 零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`。仅云端 Linux 口径，不宣称真机、六端或整体预览/导出一致通过。
- **剩余总清单（两组完整保留）**：Group A：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试；Group B：时间线预览与导出一致（PEC）、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。
