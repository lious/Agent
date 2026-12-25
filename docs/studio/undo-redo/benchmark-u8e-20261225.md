# Slice U8e 官方 Undo/Redo 基准复测报告（2026-12-25）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 环境：云端 Linux x64（Intel(R) Xeon(R) Processor 8 核，Dart 3.14.0，Linux 6.12.115+，仅云端 Linux CPU 单机口径；**不宣称**真机、六端、付费接口或商店发行验收通过）
- 官方基准工具：`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`（**原样未改**，相对 `738e6ad6` 无差异）
- 运行方式：在仓库根目录 `/workspace/studio-jiujiu-u8e-plan-20261225` 执行 `dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`
- 被测代码：Slice U8e Task 1（`3a4d0ed3`：复合批内 `SetClipOpacity` 路径拷贝 + 批内独占 map 免除第二次深拷贝）+ Task 2（`fbe3d598`：逐步 `requireLocalEditingWritable` 增量等价快速路径，遇未知足迹或多序列 fail-closed 回退完整扫描）
- 持久化与准入红线：`PRAGMA journal_mode=WAL`、`PRAGMA synchronous=FULL`、`user_version=9`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、`native/`、`apps/` 全部未改；`studio_document` 保持 100% 纯 Dart Web-safe（零 `dart:io` / `dart:ffi` / `dart:isolate`）；每步仍调用 `requireLocalEditingWritable`，批尾完整校验与错误码全部保留。

## 1. 基线（`738e6ad6`）vs U8e 官方指标对照（云端 Linux）

| 指标 | 阈值 | 基线 `738e6ad6` p50 | 基线 `738e6ad6` p95 | U8e p50 | U8e p95 | p95 变化 | 诚实结论 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| B-1 undo | ≤ 50 ms | 5.470 ms | 8.208 ms | 5.633 ms | **8.750 ms** | +6.6% | **云端 Linux 达标** |
| B-1 redo | ≤ 50 ms | 5.320 ms | 10.078 ms | 5.708 ms | **9.049 ms** | -10.2% | **云端 Linux 达标** |
| B-2 undo（500 关键帧） | ≤ 50 ms | 9.108 ms | 18.289 ms | 9.122 ms | **14.655 ms** | -19.9% | **云端 Linux 达标** |
| B-2 redo（500 关键帧） | ≤ 50 ms | 9.047 ms | 17.638 ms | 8.914 ms | **17.857 ms** | +1.2% | **云端 Linux 达标** |
| B-3 面板合并 Apply（50 步） | ≤ 80 ms | 123.944 ms | 139.822 ms | 61.005 ms | **77.537 ms** | **-44.5%** | **云端 Linux 达标**（本次主攻） |
| B-4 官方 Cancel | ≤ 10 ms | 375.942 ms | 418.859 ms | 380.170 ms | **417.811 ms** | -0.3% | **仍未达标（诚实边界）** |

附加指标（U8e 本次实测）：
- B-1：`contentHashMatch: true`；edit p50 / p95 / max = `32.735 / 40.673 / 69.471 ms`；undo max `13.546 ms`；redo max `15.627 ms`。
- B-2：`contentHashMatch: true`；edit p50 / p95 / max = `54.638 / 77.185 / 108.147 ms`；undo max `23.023 ms`；redo max `23.705 ms`。
- B-3：`contentHashMatch: true`；`panelCompoundApply` max `80.243 ms`（mean `61.641 ms`）；`panelUndo` p50 / p95 = `5.087 / 7.877 ms`；`panelRedo` p50 / p95 = `4.562 / 7.118 ms`；`separateCommitEach` p50 / p95 = `27.851 / 41.535 ms`；`separateUndoEach` p50 / p95 = `4.404 / 7.452 ms`；`sqliteGrowthBytesPanelApplyAvg` = `193,640` vs `sqliteGrowthBytesSeparate50Avg` = `7,582,757`。
- B-4：`zeroSqliteWritesAndRedoPreserved: true`；cancel max `432.501 ms`（mean `383.225 ms`）。

## 2. 诚实说明与边界

- **B-3 面板合并 Apply（50 步）**：本次云端 Linux 官方实测 p50 = `61.005 ms`、p95 = `77.537 ms`（较 `738e6ad6` 基线 `139.822 ms` 下降 44.5%），低于 80 ms 门槛，且 `contentHashMatch: true`。但这是云端 Linux CPU 单次运行结果（未做多次重复运行的方差评估），且 `maxMs` 为 `80.243 ms`（p95 距 80 ms 仍有约 2.5 ms 余量，受宿主瞬时抖动影响存在轻微波动可能）。
- **B-1 / B-2**：undo / redo p95 分别维持在 `8.750 / 9.049 ms` 与 `14.655 / 17.857 ms`，均远低于 50 ms 门槛，`contentHashMatch: true`。
- **B-4 官方 Cancel**：p50 = `380.170 ms`、p95 = `417.811 ms`，`zeroSqliteWritesAndRedoPreserved: true`。因官方基准计时区间包含 50 次独立完整 `applyEdit`，在不修改官方基准且不削弱独立 `applyEdit` 校验红线的前提下仍高于 10 ms，如实记为**仍未达标边界**。
- 仅云端 Linux CPU 口径；不宣称真机、六端、付费接口或商店发行验收通过。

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
