# Slice U8c 官方 Undo/Redo 基准复测报告（2026-12-25）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 环境：云端 Linux x64（Intel Xeon 8 核，Dart 3.14.0，仅云端 Linux CPU 单机口径；**不宣称**真机、六端或商店验收通过）
- 官方基准工具：`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`（**原样未改**）
- 样本口径：`--warmup=5 --samples=50`
- 持久化红线：`PRAGMA journal_mode=WAL`、`PRAGMA synchronous=FULL`、`user_version=9`、`schemas/project.schema.json` 全部未改；快照逐字节缓存命中校验与 `STORE_INTEGRITY` 全部保留。

## 1. U8a vs U8c 官方指标对照（云端 Linux）

| 指标 | 初始阈值 | U8a p95 | U8c p50 | U8c p95 | 变化（p95） | 诚实结论 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| B-1 undo | ≤ 50 ms | 68.360 ms | 25.349 ms | **28.606 ms** | **-58.2%** | **云端 Linux 达标** |
| B-1 redo | ≤ 50 ms | 102.380 ms | 29.448 ms | **32.445 ms** | **-68.3%** | **云端 Linux 达标** |
| B-2 undo (500 keyframes) | ≤ 50 ms | 151.667 ms | 39.835 ms | **62.390 ms** | **-58.9%** | **仍未达标**（p50 已低于 50 ms，p95 仍高 12.4 ms） |
| B-2 redo (500 keyframes) | ≤ 50 ms | 176.061 ms | 47.001 ms | **83.455 ms** | **-52.6%** | **仍未达标**（p50 已低于 50 ms，p95 仍高 33.5 ms） |
| B-3 面板合并 Apply (50 步) | ≤ 80 ms | 184.085 ms | 135.635 ms | **181.116 ms** | -1.6% | **仍未达标**（主体仍在 50 步 `applyEdit` 每步整树深拷贝，按 §3.4 第 3 条未放宽校验） |
| B-4 官方 Cancel | ≤ 10 ms | 510.883 ms | 400.162 ms | **465.468 ms** | -8.9% | **仍未达标**（不在本切片范围） |

附加指标：
- B-1 `contentHashMatch: true`；edit p50 / p95 = `40.070 / 55.886 ms`。
- B-2 `contentHashMatch: true`；edit p50 / p95 = `62.545 / 94.084 ms`。
- B-3 `contentHashMatch: true`；`panelUndo` p95 = `20.196 ms`、`panelRedo` p95 = `21.389 ms`、`separateUndoEach` p95 = `23.100 ms`。
- B-4 `zeroSqliteWritesAndRedoPreserved: true`。

## 2. 剩余瓶颈诚实说明

- **B-1 undo / redo** 已在默认 256 有界缓存与 `withTitle` 逐字节等价快路径下于云端 Linux 降至 `28.606 / 32.445 ms`（≤ 50 ms）。
- **B-2 undo / redo** p95 仍高于 50 ms（`62.390 / 83.455 ms`），剩余耗时主要来自 `command_history.dart` 中 `contentsOf(beforeJson) != contentsOf(savedAfter.toJson())` 的两次全量 `canonicalizeUtf8` 与 `studio_store.dart` 的 `before.toJson()` / `after.toJson()`（超出 U8c 文件边界，留待后续切片评估）。
- **B-3 Apply** p95 为 `181.116 ms`，主体仍在 `edit_algebra.dart` 中 50 步逐次 `before.toJson()` 整树深拷贝与逐步 `requireLocalEditingWritable`（按 U8c §3.4 第 3 条，不改算子语义也不放宽校验，如实记录仍未达标）。
