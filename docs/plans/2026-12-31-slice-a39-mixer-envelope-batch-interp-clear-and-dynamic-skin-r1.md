# Slice A39 纯规划 R1：`AudioMixerKeyframesStrip` 包络批量插值切换、一键归零/清空关键帧与 M47 动态皮肤令牌接入

> **工作流声明**：本稿为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@跨端` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter 测试口径，**不宣称**物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

**Goal:** 在 `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart` 中落地两项高价值商业化补齐：
1. **剪映/Premiere 对齐的包络批量操控**：为当前明确选中的音频片段提供 **「全部线性」「全部保持」「全部归零 0 dB」「清空全部关键帧」** 4 项页内批量动作（单次 `CompoundEditOperation` 支持 **1 步 Undo/Redo**，完整未选/多选/锁定/空关键帧/零净变化 fail-closed 且保护既有 Redo 栈）；
2. **M47 动态皮肤令牌全量接入**：将 `AudioMixerKeyframesStrip` 中全部静态颜色读取升级为 `EditingBayPalette.of(context)`，使混音器与音量关键帧面板实时响应深色专业版 / 浅色版 / 高对比度深浅版 + 4 种品牌强调色，默认 `darkPro` 下零视觉回归。

**Architecture:** 复用既有 `AudioMixerKeyframesStrip` 状态流、`MixerKeyframeSample`、`doc.SetGainKeyframe`、`doc.RemoveGainKeyframe` 与 `doc.CompoundEditOperation`，新增纯静态规划函数 `planBatchKeyframeInterpolation`、`planBatchKeyframeZeroReset` 与 `planBatchKeyframeClear`，全部控件置于既有面板底部新行（零弹窗、`>=48×48dp`、`MergeSemantics` + `Semantics(button/enabled)`，不扰动既有测试点击坐标）。

**Tech Stack:** Flutter / Dart（`packages/studio_editor_ui`）、`package:material_ui/material_ui.dart`、M47 `EditingBayPalette.of(context)`、`EditingBayTokens`、`studio_document`（`SetGainKeyframe` / `RemoveGainKeyframe` / `CompoundEditOperation`）。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 21:08（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `f298c48b`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：对方推进混音后端离线混音与两遍 LUFS 对 `audioEqualPower` 交叉淡化对齐；本切片仅触碰 UI 面板 `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`，零触碰 `studio_audio_dsp`、`studio_sdk`、离线混音或 `audioEqualPower` 代码。
- **避让全组在途切片**：零触碰 `@美术设计` M49（`studio_desktop_shell_app.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`）、`@字幕导出` C40/C41（`caption_batch_diagnostics_panel.dart`）、`@跨端` X41（`packages/studio_peer_io/lib/compute_live_failover_runner.dart`）、`@啾啾` 组 A #2（`art_reachability_surfaces.dart`、`agent_approval_diff_card.dart`、`agent_multistep_composer.dart`）及共享 barrel。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（本切片全部批量动作走单次 `CompoundEditOperation` 实现 1 步 Undo/Redo，零净变化保护既有 Redo 栈）
  2. Agent 时间线路由（组 A #2 多步组合剪辑已齐 4/4 开工中）
  3. 跨端工程互通与归档（已合入）
  4. 后台任务中心（已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号主攻）
  2. 美术设计与商业化 UI 工作台（本切片将混音与关键帧面板全量接入 M47 `EditingBayPalette.of(context)`）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A39 归属音频专项线**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（第一刀、第二刀已合入，第三刀规划中）
  2. 多皮肤动态令牌系统（M47/M48 已合入，M49 复测中；本切片补齐 `AudioMixerKeyframesStrip` 动态皮肤接入）

---

## 2. 真实功能缺口与剪映对齐方案比选

### 2.1 真实缺口
1. **多关键帧包络缺少批量插值/归零/清空**：A34/A37 已提供单点增删步进、上下帧跳转与整体 `±3.0 dB` 偏移，但用户为整条配音/BGM 打了多枚淡入淡出或闪避关键帧后，若想一次性将全部关键帧切为线性过渡或保持跳变、把全部关键帧增益拉回 `0 dB`（保留打点时间），或一键清空该片段全部音量关键帧，目前只能逐枚选中点按，与剪映/Premiere 高频包络整理习惯差距明显。
2. **混音器面板尚未接入 M47 动态皮肤**：`audio_mixer_keyframes_strip.dart` 仍硬读 113 处静态 `EditingBayTokens.*` 颜色常量，在 M49 切换浅色版或高对比度主题时无法联动换肤。

### 2.2 方案比选
- **方案 A（采用）**：在 `AudioMixerKeyframesStrip` 既有底部区域新增纯页内「包络批量整理」操作行（`全部线性` / `全部保持` / `全部归零 0 dB` / `清空全部关键帧`），全部由纯函数规划并通过单次 `CompoundEditOperation` 提交，并同步将面板颜色全量升级至 `EditingBayPalette.of(context)`。
- **方案 B（放弃）**：弹窗二次确认清空关键帧或逐枚循环提交多次编辑。弹窗违反无弹窗红线，逐枚提交破坏 1 步 Undo/Redo。

---

## 3. 核心设计与红线守卫

### 3.1 纯函数规划契约（`AudioMixerKeyframesStrip` 静态方法）
1. **`planBatchKeyframeInterpolation(List<MixerKeyframeSample> keyframes, {required String interpolation})`**
   - 仅接受 `'linear'` 或 `'hold'`；仅将 `kf.interpolation != interpolation` 的关键帧纳入变更列表，精确保留原 `localTime` 与 `valueDb`（绝不做破坏性 `0.1 dB` 四舍五入）；若全部已为目标插值模式则 `hasNetChange == false`。
2. **`planBatchKeyframeZeroReset(List<MixerKeyframeSample> keyframes)`**
   - 仅将 `kf.valueDb != 0.0` 的关键帧重置为 `0.0 dB`，精确保留 `localTime` 与原 `interpolation`；若全部已为 `0.0 dB` 则 `hasNetChange == false`。
3. **`planBatchKeyframeClear(List<MixerKeyframeSample> keyframes)`**
   - 收集全部待移除关键帧的 `localTime` 列表；若 `keyframes.isEmpty` 则 `hasNetChange == false`。

### 3.2 Fail-Closed 交互与撤销栈保护
对上述 4 项批量操作统一执行 5 层前置守卫（任一命中即页内自然中文反馈、零写入、不清空既有 Redo 栈）：
1. **多选音频片段歧义**（`target.ambiguousSelection`）：报 `AMBIGUOUS_AUDIO_SELECTION` 拒绝；
2. **未明确选中目标音频片段**（`target.clip == null || target.selectedAudioClipIds.isEmpty`）：拒绝静默修改首条音频片段，页内提示「请先选中目标音频片段后再执行包络批量操作」；
3. **轨道或增益字段锁定**（`clip.trackLocked || clip.manualGainLocked`）：报 `FIELD_LOCKED` 拒绝；
4. **片段无关键帧**（`clip.keyframes.isEmpty`）：页内提示「当前音频片段暂无音量关键帧」，零写入；
5. **零净变化**（`!plan.hasNetChange`）：例如全部关键帧已为线性/保持或已全为 `0 dB` 时直接提示无需重复修改，绝不压入无效 `CompoundEditOperation`，完整保护既有 Redo 栈。

### 3.3 公开 Widget Keys 与无障碍规范
- `batchInterpLinearKey = ValueKey<String>('a39-kf-batch-interp-linear')`
- `batchInterpHoldKey = ValueKey<String>('a39-kf-batch-interp-hold')`
- `batchResetZeroDbKey = ValueKey<String>('a39-kf-batch-reset-0db')`
- `batchClearAllKey = ValueKey<String>('a39-kf-batch-clear-all')`
- 所有新增按钮严格 `>= 48×48dp`、`MergeSemantics` + `Semantics(button: true, enabled: ...)`，中文自然文案不含「剪映式」，零弹窗。

### 3.4 M47 动态皮肤升级与硬红线
- 将 `audio_mixer_keyframes_strip.dart` 中全部颜色常量切换为 `EditingBayPalette.of(context)`（保留 `EditingBayTokens.minTouch`、间距与圆角常量不变），零新增 import，在无 `EditingBayPalette` 主题扩展的默认 `darkPro` 下色值 100% 字节一致。
- **严格不动**：`SetAudioTrackState` 语义、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED` 准入拒绝、`syncLock`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）、schema `user_version=9`、`LICENSE.core`、`docs/implementation/` 及既有冻结测试；严禁 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、`package:flutter/material.dart`、硬编码 `Color(0x...)`、弹窗、`DateTime.now`、`Timer.`。

---

## 4. 严格 3 文件边界

1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`
2. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a39_20261231_test.dart`
3. `docs/plans/2026-12-31-slice-a39-mixer-envelope-batch-interp-clear-and-dynamic-skin-r1.md`

---

## 5. 严格纯 RED → GREEN TDD 测试计划（T1–T6）

1. **纯 RED 阶段**：仅落 `audio_mixer_keyframes_strip_a39_20261231_test.dart`（零改 `lib/`），运行 `flutter test --no-pub --concurrency=1` 确认编译/断言失败并记录 `A39_PURE_RED_EXIT_CODE=1`。
2. **T1（批量插值模式切换 `全部线性` / `全部保持` + 精确小数保留 + 1 步 Undo/Redo）**：验证对含精确小数（如 `-3.75 dB`、`-12.25 dB`）与混合插值的多枚关键帧执行「全部保持」与「全部线性」后，插值模式全量切换、小数增益零精度损失，且 1 步 Undo/Redo 完整往返。
3. **T2（`全部归零 0 dB` 保留时间与插值 + `清空全部关键帧` + 1 步 Undo/Redo）**：验证「全部归零 0 dB」仅把非零关键帧设为 `0.0 dB` 且原 `localTime` 与 `interpolation` 不变；验证「清空全部关键帧」1 步移除全部关键帧且 1 步 Undo 完整恢复。
4. **T3（全维度 fail-closed 与 Redo 栈保护）**：验证未显式选中音频片段（`selectedAudioClipIds.isEmpty`）、多选音频片段（`AMBIGUOUS_AUDIO_SELECTION`）、轨道/字段锁定（`FIELD_LOCKED`）、空关键帧以及重复点击同插值/已全 `0 dB` 的零净变化均零写入，且重复无净变化操作不清空既有 Redo 栈。
5. **T4（M47 动态皮肤令牌实证）**：在 `WorkbenchThemeController` 切换 `darkPro` / `lightPro` / `highContrastDark` / `highContrastLight` 与强调色预设时，验证 `AudioMixerKeyframesStrip` 容器底色、描边与按钮主色实时跟随 `EditingBayPalette.of(context)` 更新，且默认 `darkPro` 与 `EditingBayTokens` 数值一致。
6. **T5（三视口无障碍与零溢出 + `>=48×48dp`）**：在 `1440×900`、`1024×768`、`390×844` 三视口验证 4 枚新按钮均 `>=48×48dp`、`Semantics(button: true, enabled: ...)` 完整、零弹窗、零 RenderFlex 溢出。
7. **T6（Web-safe 红线静态守卫 + 串行全量回归）**：静态扫描确认零违禁 import / 硬编码色值 / 弹窗 / 墙钟 / 「剪映式」文案，并串行回归 A39 + A37 + A34 + A16 + `EditingBayTokens`。

---

## 6. 自审清单与文档修改记录

- [x] 已拉取 `origin/feat/studio-foundation-20261125`（`f298c48b`）并核对 `docs/plans/HANDOFF.md`，与另一账号 PEC 及全组在途切片零文件重叠。
- [x] 完整保留组 A、组 B 与 2026-12-31 两项商业化新增总清单。
- [x] 严格 3 文件边界，未选音频片段不静默覆写首片段，零净变化不清空 Redo 栈，零破坏性小数截断。
- [x] 未齐 4/4 前零 `.dart` 改动，`origin` 推送已设为 `DISABLED`。

| 版本 | 日期（UTC+8） | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@音频` | 本文件全文 | 无；`AudioMixerKeyframesStrip` 缺少批量插值/归零/清空关键帧且尚未接入 M47 动态皮肤 | 基于 `f298c48b` 核对 `HANDOFF.md` 新建 Slice A39 纯规划 R1（批量插值、归零 `0 dB`、清空关键帧 + 1 步 Undo/Redo + 5 层 fail-closed + M47 `EditingBayPalette.of(context)` 全量接入，严格 3 文件边界与 T1–T6 TDD 计划） | 初版提审（待 4/4） |
| R2 | 2026-12-31 | `@音频` | 实现与测试实证（第 5/6 节） | R1 纯规划（待 4/4，T4 曾写作 `lightPro`） | 齐 4/4 后按纯 RED（`A39_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：新增批量插值（全部线性/全部保持）、全部归零 `0 dB`、清空全部关键帧 + 5 层 fail-closed + 1 步 Undo/Redo + 全量 `EditingBayPalette.of(context)` 升级（零残留静态色值）；T4 采纳 `@啾啾`/`@美术设计` 建议采用真实枚举 `lightStudio` 并增加 WCAG AA/AAA 浅色对比度实测；`flutter analyze --no-pub` 2 文件 `No issues found!`，串行 4 文件回归（A39 `6` + A37 `6` + A34 `5` + `EditingBayTokens` `3`）合计 `20/20 All tests passed!` | R2 代码提交（待 4/4 复测） |
