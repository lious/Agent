# Undo/Redo Slice U8b 面板轻量预览会话基准报告（2026-12-25）

> **仅云端 Linux CPU 口径，不宣称官方 B-4 已达标，不宣称真机或六端验收通过。** 本文所有数字逐字来自云端 Linux 容器内实际运行输出，不代表任何真机、付费接口或商店发行验收。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/plans/2026-12-25-slice-u8-store-preview-latency.md`（规划 R1 已 4/4 通过）
- 分支：`jiujiu/undo-redo-u8b-preview-session-20261225`（基线 `dea81e51`，`origin` push = `DISABLED`，未推送、未合入）
- 对照基线：`docs/studio/undo-redo/benchmark-u7-20261225.md`（同机 U7 官方 `runB4` 口径；`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` **原样未改动**）

## 1. 环境与运行命令

- CPU：`Intel(R) Xeon(R) Processor`，8 核
- Dart：`3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64"`
- OS：`Linux 6.12.115+ #1 SMP PREEMPT_DYNAMIC Thu Dec  3 10:58:39 UTC 2026`
- 口径：与官方 `runB4` 使用完全相同的 `seed100()`（100 clip：2 视频轨×25 + 2 音频轨×25）、相同的 50 步 `panelOps` 序列、相同的 `--warmup=5 --samples=50`。

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
dart run packages/studio_document/tool/u8b_preview_session_benchmark_20261225.dart --warmup=5 --samples=50
```

## 2. 三行并列延迟对照（单位 ms，n = 50）

| 口径 | 工具/路径 | n | p50 (ms) | p95 (ms) | max (ms) | mean (ms) | 相对官方 `runB4` p95 | 正确性断言 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 官方 `runB4`（U7 同机口径，原工具未改动） | `u4_undo_redo_benchmark_20261224.dart`（50× 独立 `applyEdit` + Cancel） | 50 | 396.174 | **506.520** | 535.111 | 407.739 | 基线（1.00×） | `zeroSqliteWritesAndRedoPreserved: true` |
| `B-4-session (preview×50 + cancel)` | `u8b_preview_session_benchmark_20261225.dart`（`PanelPreviewSession` 纯会话撤销路径） | 50 | 110.007 | **128.084** | 147.458 | 112.042 | **-74.7%**（3.95× 加速） | `baselineRestoredAndExact: true` |
| `B-4-session (preview×50 + 1× materialize + cancel)` | `u8b_preview_session_benchmark_20261225.dart`（含 1 次全量校验 `materialize()` 后 Cancel） | 50 | 123.476 | **135.715** | 141.983 | 125.023 | **-73.2%**（3.73× 加速） | `baselineRestoredAndMaterializeByteParity: true` |

## 3. 诚实结论与瓶颈分析

1. **显著提速但仍未达标（不粉饰）**：
   - `PanelPreviewSession` 复用 U7 的包内私有 `runCompoundBatch` / `_deferred` 机制，跳过 50 步预览中每一步的整包 `canonicalize` + 全量 `DocumentValidator.validate`，将 50 步预览 + Cancel 的 p95 从 **506.520 ms** 降至 **128.084 ms**（下降 **74.7%**，单步均值约 **2.24 ms**，远低于 60fps 16.6 ms 帧预算）；
   - 含 1 次完整校验 `materialize()` 的路径 p95 为 **135.715 ms**（下降 **73.2%**），单次全量校验物化成本约 **13.5 ms**（p50 差值 13.469 ms）。
   - **明确声明**：官方 `runB4` 原样未改，**绝不宣称官方 B-4 已达标（≤ 10 ms）**；即便是 `B-4-session` 50 步累计耗时（128.084 ms）也仍高于 10 ms，且产品面板尚未接线（`U8b-wire` 挂起为独立 UI 切片）。
2. **剩余耗时来源（为何 50 步仍需 ~110 ms）**：
   - 每次 `previewStep` 调用 `applyEdit` 仍会执行一次 `before.toJson()`（深拷贝整棵 100-clip JSON 树）、`ProjectDocument.fromJson(d)` 内的 `deepCopyJsonMap(d)`，以及算子末尾的 `requireLocalEditingWritable(after)`（遍历 100 个 clip 校验准入）。若后续要进一步把 50 步累计压近 ≤ 10 ms，需要算子级增量更新（避免每步深拷贝整棵 100-clip 文档树），同时不破坏任何既有单步语义与红线。
3. **不变量与边界确认**：
   - 50 步预览后 `materialize()` 与 50 次逐步 `applyEdit` 的 `canonicalJson` 及内容哈希逐字节一致；
   - 单步预览即时拒绝锁轨 `FIELD_LOCKED`、ASR 覆盖手改 `MANUAL_FIELD_LOCKED` 及音频全套错误码与不变量（I-009 音量关键帧、`SetClipGain`、`SetAudioTrackState`、`SetMasterAudio`、`syncLock`）；
   - `cancel()` 返回打开前基线且零落盘，`manualFields` 与 `studio.caption_motion.v2` 字节级无损复原；
   - `panel_preview_session.dart` 零 `dart:io`（Web 安全）。
4. **挂起项（未丢）**：
   - **Slice U8a**（`packages/studio_store` 存储提交与快照恢复路径，面向 B-1/B-2/B-3）；
   - **Slice U8b-wire**（将 `PanelPreviewSession` 接入产品面板，单独排期以避免与美术设计 M5 冲突）。
