# Slice U8d 官方 Undo/Redo 基准复测报告（2026-12-25）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 环境：云端 Linux x64（Intel Xeon 8 核，Dart 3.14.0，仅云端 Linux CPU 单机口径；**不宣称**真机、六端或商店验收通过）
- 官方基准工具：`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`（**原样未改**，相对 `0d574413` 无差异）
- 运行方式：在仓库根目录 `/workspace/studio-jiujiu-u8d-plan-20261225` 执行 `dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`（基准按相对路径读取 `fixtures/project/local-video.json`，因此必须在仓库根目录运行；未创建符号链接，未修改基准文件）
- 被测代码：Slice U8d Task 1（`14db5a6e`）+ Task 2（`5c2aed1a`）+ Task 3（增量游标缓存，随本报告一并提交）
- 持久化红线：`PRAGMA journal_mode=WAL`、`PRAGMA synchronous=FULL`、`user_version=9`、`schemas/project.schema.json` 全部未改；`HISTORY_INTEGRITY`、`HISTORY_FORMAT_UNSUPPORTED`、`STORE_INTEGRITY`、`UNDO_CONFLICT` 校验全部保留。

## 1. U8c vs U8d 官方指标对照（云端 Linux）

| 指标 | 初始阈值 | U8c p50 | U8c p95 | U8d p50 | U8d p95 | p95 变化 | 诚实结论 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| B-1 undo | ≤ 50 ms | 25.349 ms | 28.606 ms | 5.715 ms | **8.510 ms** | -70.3% | **云端 Linux 达标** |
| B-1 redo | ≤ 50 ms | 29.448 ms | 32.445 ms | 5.672 ms | **9.142 ms** | -71.8% | **云端 Linux 达标** |
| B-2 undo（500 关键帧） | ≤ 50 ms | 39.835 ms | 62.390 ms | 8.581 ms | **13.790 ms** | -77.9% | **云端 Linux 达标**（U8c 时未达标） |
| B-2 redo（500 关键帧） | ≤ 50 ms | 47.001 ms | 83.455 ms | 8.991 ms | **17.083 ms** | -79.5% | **云端 Linux 达标**（U8c 时未达标） |
| B-3 面板合并 Apply（50 步） | ≤ 80 ms | 135.635 ms | 181.116 ms | 130.538 ms | **148.416 ms** | -18.1% | **仍未达标**（p95 仍高约 68.4 ms） |
| B-4 官方 Cancel | ≤ 10 ms | 400.162 ms | 465.468 ms | 405.430 ms | **472.908 ms** | +1.6% | **仍未达标**（不在本切片达标目标内） |

附加指标（U8d 本次实测）：
- B-1 `contentHashMatch: true`；edit p50 / p95 = `33.649 / 44.972 ms`。
- B-2 `contentHashMatch: true`；edit p50 / p95 = `56.803 / 78.850 ms`；undo max `30.675 ms`，redo max `71.571 ms`（max 不计入 p95 门槛，但如实记录：redo 存在一次 71.571 ms 的离群样本）。
- B-3 `contentHashMatch: true`；`panelUndo` p50 / p95 = `4.974 / 6.496 ms`、`panelRedo` p50 / p95 = `4.390 / 6.398 ms`、`separateUndoEach` p50 / p95 = `4.308 / 6.537 ms`。
- B-4 `zeroSqliteWritesAndRedoPreserved: true`；cancel max `567.522 ms`。

## 2. 诚实说明

- **B-2**：Task 2（`withTitle` 恢复校验替代双全量 `contentHash`、`_commit` 零拷贝 `hasSameSequencesAs`）与 Task 3（`PRAGMA data_version` + `project_heads` 增量游标缓存）落地后，B-2 undo / redo p95 在本次云端 Linux 运行中为 `13.790 / 17.083 ms`，低于 50 ms。这是单次运行结果，未做多次重复运行的方差评估；redo max `71.571 ms` 说明仍有偶发长尾。
- **B-3**：Apply p95 从 `181.116 ms` 降至 `148.416 ms`，但仍高于 80 ms。主体仍是 50 步 `applyEdit` 的逐步整树深拷贝与逐步 `requireLocalEditingWritable`，需要后续单独切片做结构共享或增量准入；本切片未跳过任何逐步准入或批尾完整校验。规划 §2.2 提到的“评估 `isInCompoundBatch` 下是否可安全免除第二遍 `deepCopyJsonMap`”**本次未实施评估改动**，`fromJson` 行为保持不变。
- **B-4**：p95 为 `472.908 ms`，与 U8c `465.468 ms` 基本持平（+1.6%，属运行波动范围）。官方基准计时区间包含 50 次完整独立 `applyEdit`，在不修改官方基准且不破坏独立 `applyEdit` 完整校验语义的前提下无法达到 ≤ 10 ms，如实记录仍未达标。
- 仅云端 Linux CPU 口径；不宣称真机、六端、付费接口或商店验收通过。

## 3. 剩余总清单（两组都保留）

2026-12-18 五项（Group A）：

1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组剩余规划（Group B）：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）
