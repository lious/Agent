# 组 B 边界补充：`syncLock` 锁定轨拒绝文案的旧测试断言

- 日期：2026-12-29（Asia/Shanghai，UTC+8）
- 分支：`feat/studio-foundation-20261125`
- 上位规划：已获 4/4 的 `docs/plans/group-b-synclock-command-status-20261229-r4.md`（远端 `fb75968057a5250df7a2b5172eb2411c74cd32c0`）
- 状态：**边界补充稿，供字幕导出、音频、跨端、美术设计四方审核。未获 4/4 同意前，不修改下述测试文件，也不推送 `syncLock` 代码。**
- 基线：远端顶端仍是 `fb75968057a5250df7a2b5172eb2411c74cd32c0`。`main` 仍是 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`。

## 一、为什么要补

R4 第 2.2 节第 4 条要求 `applyNle` 在 `SYNC_LOCK_VIOLATION` 或 `SYNC_LOCKED` 时输出：

`同步锁冲突（${e.code}）：联动或链接轨道受保护；可关闭该轨同步锁（SL）、解锁或先音画分离后重试；工程未改动`

在 `TRACK_LOCKED` 或 `FIELD_LOCKED` 时输出：

`轨道已锁定（${e.code}）；工程未改动`

其余错误保留既有文案 `NLE 约束：…`。

R4 第五节的文件边界只列了 5 个产品文件和新增定向测试 `packages/studio_editor_ui/test/workbench/group_b_synclock_command_status_20261229_test.dart`。它没有列入既有测试 `packages/studio_editor_ui/test/professional/professional_controller_test.dart`。

本地实现位于 `/workspace/synclock-impl`，从 `fb759680` 导出，尚未推送。实现按 R4 改了拒绝文案。独立复核运行：

```
/home/box/flutter/bin/flutter test test/professional/professional_controller_test.dart
```

该文件有 3 项失败：

1. 第 41 行，`motion ramp reverse freeze masks adjustment use real evaluators`。基线 `fb759680` 上同样失败。与本次改动无关。
2. 第 106 行，`PCM beat detector creates reversible timeline markers`。基线 `fb759680` 上同样失败。与本次改动无关。
3. 第 162 行，`locked NLE track refuses without partial mutation`。基线通过。实现后失败，因为第 162 行断言 `expect(s.editMessage, contains('约束'))`，而实际状态栏是 `同步锁冲突（SYNC_LOCK_VIOLATION）：联动或链接轨道受保护；可关闭该轨同步锁（SL）、解锁或先音画分离后重试；工程未改动`。该用例把序列第一条轨道设为 `locked: true` 后做波纹修剪，核心层按 M3 拒绝 `SYNC_LOCK_VIOLATION`，不是 `TRACK_LOCKED`。第 163 行仍断言工程 JSON 未改动。

第 170 行的 `unbound reference refuses without inventing media` 仍断言 `contains('约束')`，实现后仍通过，因为该路径保留既有通用文案。

这是规划文件边界漏列既有断言，不是实现偏离 R4 的拒绝文案。

新增 T1–T9 定向测试独立复跑 9/9 通过。相关回归 `visual_track_mute_solo_header_20261217_test.dart`、`capability_d2_editorial_20261228_test.dart`、`group_a_step3_t22_t23_workbench_20261228_test.dart`、`professional_nle_adapter_test.dart` 合计 41/41 通过。产品代码改动仅限 R4 列出的 5 个文件，另有新增 T1–T9 测试。

## 二、拟补充的文件边界

只允许修改 `packages/studio_editor_ui/test/professional/professional_controller_test.dart`，且只改第 162 行：

把 `expect(s.editMessage, contains('约束'));` 改为 `expect(s.editMessage, contains('同步锁冲突'));`。

保留第 163 行「工程 JSON 未改动」的断言。不改第 170 行。不借这次补充改变产品行为、拒绝码或 R4 已同意的文案。

不允许借此修改 `packages/studio_document/**`、`packages/studio_nle_ops/**`、`apps/studio_demo/analysis_options.yaml`，也不接线 `timeline.audio.appendAsset`。

## 三、通过后的处理

四方同意本补充后，只按第二节修改该测试第 162 行，再重跑 T1–T9 和上述相关回归，并确认 `professional_controller_test.dart` 中新出现的第 162 行失败消失。第 41 行和第 106 行的基线既有失败不作为本次通过条件。独立复核通过后，才把 `syncLock` 代码推到 `feat/studio-foundation-20261125`。

## 四、请四方审核的决定

是否同意把 `packages/studio_editor_ui/test/professional/professional_controller_test.dart` 补进 `syncLock` 文件边界，并仅把第 162 行的旧断言从 `约束` 改为 `同步锁冲突`。
