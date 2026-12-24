# Undo/Redo Slice U6 优化后基准报告（2026-12-25）

> **云端 Linux CPU 口径，不冒充六端真机验收。** 本文所有数字逐字来自云端 Linux 容器内的实际运行输出，不代表任何真机、付费接口或商店发行验收。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/plans/2026-12-25-slice-u6-sqlite-undo-latency.md`（规划 R1 已 4/4 通过）
- 分支：`jiujiu/undo-redo-u6-sqlite-latency-20261225`（`origin` push = `DISABLED`，未推送）
- 基线：`d1f98c3b`
- 优化前对照：`docs/studio/undo-redo/benchmark-u4-20261224.md`（官方 50 样本基线）

## 1. 命令与口径

环境变量与 U4 相同：

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY=/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so
```

优化后（仓库根目录，2026-12-25 04:41 启动，约 05:06 结束，Asia/Shanghai）：

```bash
dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50 --out=/tmp/u6bench/after50.json
```

- 前后均为 `--warmup=5 --samples=50`，样本量口径一致（n=50）。B-1 / B-2 与 U4 相同：工具对这两个场景只执行 1 轮测量序列，延迟样本数 n = 200。
- 运行前已结束后台残留的基线基准进程并清理 `/tmp/u6bench/baseline*`。同一台机器上可能还有其他助手任务，离群值按实测保留。
- CPU：Intel(R) Xeon(R) Processor，8 核；Dart 3.14.0。

## 2. 优化内容（仅 `packages/studio_store/lib/`，等价的重复计算消除）

根因：`ProjectDocument.projectId` / `revision` / `title` / `namespace` / `toJson()` / `hash` 每次访问都会对整份 canonical JSON 做一次 `jsonDecode`。

1. `definition_history.dart` `_verifyDefinitionHistory`：逐实体查询 `entity_versions` 的循环外只取一次 `candidate.projectId`，并复用一条预编译语句（`finally` 中释放）。
2. `studio_store.dart` `_registerDefinitions`：登记循环外只取一次 `project.projectId`。
3. `studio_store.dart` `_pinBlobs`：只解码一次 blobs / `projectId` / `revision`。
4. `studio_store.dart` `_commit`：回执构造前 `before.toJson()` / `after.toJson()` 各只解码一次；`before.hash` / `after.hash` 改为对同一份解码结果求 `contentHash`（与 `hash` getter 的定义 `contentHash(toJson())` 完全相同）；`after.revision` 用 `BigInt.parse(afterJson['revision'])`，与 getter 定义一致。`invalidatedRanges` 的短路求值顺序保持不变。
5. `command_history.dart` `_restoreCommandHistory`（undo / redo 快照恢复）：`before` 只解码一次，内容比较与 `withTitle` 复用已解码结果；`_invertCommand`：`current.toJson()` 由约 8 次降为 1 次。

未改动：写入的字节与哈希、校验顺序、错误码、SQLite `user_version=9`、DDL、`schemas/project.schema.json`、冻结测试、U4 基准工具、`studio_document`。

## 3. 优化前后对照（单位 ms）

| 场景 | 操作 | n | 前 p50 | 后 p50 | 前 p95 | 后 p95 | 前 max | 后 max | 前 mean | 后 mean | p95 变化 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| B-1 | edit | 200 | 389.959 | 157.427 | 431.265 | 224.923 | 458.778 | 296.759 | 367.005 | 158.624 | −47.8% |
| B-1 | undo | 200 | 459.36 | 214.458 | 546.513 | 233.593 | 611.255 | 274.114 | 431.779 | 207.905 | −57.3% |
| B-1 | redo | 200 | 454.083 | 205.718 | 527.803 | 229.386 | 696.973 | 316.426 | 437.956 | 200.76 | −56.5% |
| B-2 | edit | 200 | 863.991 | 288.446 | 1095.067 | 325.51 | 1485.529 | 398.888 | 898.721 | 292.812 | −70.3% |
| B-2 | undo | 200 | 957.536 | 411.076 | 1046.657 | 485.779 | 1295.346 | 678.263 | 969.595 | 418.358 | −53.6% |
| B-2 | redo | 200 | 962.781 | 419.782 | 1037.025 | 511.268 | 1226.85 | 613.991 | 973.146 | 429.916 | −50.7% |
| B-3 | 面板合并 Apply | 50 | 1107.394 | 966.25 | 1357.493 | 1120.429 | 1489.045 | 1271.844 | 1143.134 | 986.26 | −17.5% |
| B-3 | 面板 undo | 50 | 265.343 | 162.674 | 301.134 | 211.015 | 350.788 | 248.888 | 269.192 | 167.615 | −29.9% |
| B-3 | 面板 redo | 50 | 331.596 | 159.532 | 361.928 | 188.495 | 440.82 | 211.988 | 332.703 | 162.448 | −47.9% |
| B-3 | 分别提交（每次） | 2500 | 261.61 | 122.208 | 323.894 | 158.374 | 1756.088 | 275.294 | 264.522 | 125.685 | −51.1% |
| B-3 | 分别 undo（每次） | 2500 | 299.72 | 166.009 | 366.183 | 211.009 | 526.878 | 401.349 | 303.81 | 169.371 | −42.4% |
| B-4 | 面板 Cancel | 50 | 813.657 | 867.086 | 953.636 | 1115.419 | 1071.93 | 1173.554 | 834.661 | 902.18 | +17.0%（变慢，见 §5） |

内容哈希 / 效果核验：B-1 / B-2 / B-3 `contentHashMatch: true`，B-4 `zeroSqliteWritesAndRedoPreserved: true`，与 U4 一致。

SQLite 文件大小（字节）：

| 场景 | U4 优化前 | U6 优化后 |
| --- | --- | --- |
| B-1 | 504608 → 20894376 → 36242088 → 52945576 | 504608 → 20861416 → 36078056 → 52740584 |
| B-2 | 619968 → 129582168 | 619968 → 129582168 |
| B-3 | 面板 Apply 平均增长 193640；分别提交 50 次 7582592 | 193640；7582345 |

B-1 与 B-3 分别提交的文件大小有几十 KB 的差异（WAL / checkpoint 时点差异），初始大小一致；内容一致性以 `contentHashMatch` 与 81/81 往返测试为准。

## 4. 与规划初始阈值对照

| 阈值 | 优化前 p95 | 优化后 p95 | 结论 |
| --- | ---: | ---: | --- |
| B-1 undo / redo p95 ≤ 50 ms | 546.513 / 527.803 | 233.593 / 229.386 | **仍未达标**（约为阈值的 4.6 倍） |
| B-2 undo / redo p95 ≤ 50 ms | 1046.657 / 1037.025 | 485.779 / 511.268 | **仍未达标**（约为阈值的 10 倍） |
| B-3 面板合并 Apply p95 ≤ 80 ms | 1357.493 | 1120.429 | **仍未达标** |
| B-4 Cancel p95 ≤ 10 ms | 953.636 | 1115.419 | **仍未达标**（本片边界外，见 §5） |

如实结论：本片把存储层路径的 undo / redo 延迟大约减半，但离剪映式即时撤销（≤ 50 ms）仍有明显差距，**不能宣称达标**。

## 5. 剩余瓶颈（如实记录）

- **B-4**：U4 工具 `runB4` 的计时区间是「面板内 50 次内存预览 `studio_document.applyEdit` + 丢弃预览」，**不调用任何存储层接口**。该耗时位于 `studio_document`，不在本片文件边界内，本片不可能改善它；本次 p95 由 953.636 变为 1115.419 ms，属于机器负载波动，不是存储层回归。
- **B-3 面板合并 Apply**：`timed` 只包住一次 `compoundEdit`（50 个子操作）的存储提交；复合操作在 `studio_document` 内顺序执行 50 个子编辑，每次都要重新校验 / 规范化整份文档，因此改善幅度（p95 −17.5%）明显小于单次编辑。
- **存储层剩余耗时**：每次提交仍需多次 `ProjectDocument.fromJson` 全量校验（`read()` 读当前快照、undo / redo 恢复两份历史快照、`withTitle` 生成 after）、定义指纹计算（`DefinitionFingerprinter`）、以及 `synchronous=FULL` 的多次落盘。其中 `ProjectDocument` 每次访问都重新 `jsonDecode` 的问题根源在 `studio_document`，本片只能在 `studio_store` 调用侧消除重复访问；要进一步接近 50 ms，需要在 `studio_document` 侧缓存解码结果或降低全量校验成本，属于后续切片范围。工作台内存草稿路径 B-5（U4 实测 p95 0.146 ms）说明即时撤销在内存路径上已经可达。

## 6. 验证（云端 Linux 本机）

| 命令 | 结果 |
| --- | --- |
| RED：`dart test --concurrency=1 packages/studio_store/test/undo_redo/u6_sqlite_undo_latency_20261225_test.dart`（优化前） | 3 条静态守卫失败；另 1 条行为断言失败（见下） |
| `dart analyze` 修改 / 新增的 4 个文件 | No issues found |
| `dart test --concurrency=1 packages/studio_store/test/undo_redo/`（U1 / U3 / U4 / U6） | 49/49 All tests passed；`U4_C1_VERIFIED=81/81` |
| `dart test --concurrency=1 packages/studio_store/test/`（studio_store 全量） | 202/202 All tests passed |
| SQLite `user_version` | U6 测试断言 `user_version == 9` 通过 |

U6 测试修正：原行为守卫断言 redo 后 `head.hash == 原编辑的 afterImageRef`。redo 会提交新的单调递增 revision（0→1 编辑、→2 undo、→3 redo），快照哈希包含 revision，因此该断言在基线上必然失败。已改为断言内容哈希回到编辑后的 h1、revision 前进到 3、最后一条命令 kind 为 `redo`。

## 7. 优化后原始输出（逐字）

```json
{
  "environment": {
    "cpu": "Intel(R) Xeon(R) Processor",
    "cores": 8,
    "dart": "3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on \"linux_x64\"",
    "os": "Linux 6.12.115+ #1 SMP PREEMPT_DYNAMIC Thu Dec  3 10:58:39 UTC 2026",
    "scope": "cloud Linux CPU only"
  },
  "B1": {
    "scenario": "B-1 100 clips (2 video + 2 audio tracks), 200 edits -> 200 undos -> 200 redos",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "edit": {
      "n": 200,
      "p50Ms": 157.427,
      "p95Ms": 224.923,
      "maxMs": 296.759,
      "meanMs": 158.624
    },
    "undo": {
      "n": 200,
      "p50Ms": 214.458,
      "p95Ms": 233.593,
      "maxMs": 274.114,
      "meanMs": 207.905
    },
    "redo": {
      "n": 200,
      "p50Ms": 205.718,
      "p95Ms": 229.386,
      "maxMs": 316.426,
      "meanMs": 200.76
    },
    "contentHashMatch": true,
    "sqliteBytes": [
      {
        "initialBytes": 504608,
        "after200EditsBytes": 20861416,
        "after200UndosBytes": 36078056,
        "after200RedosBytes": 52740584
      }
    ]
  },
  "B2": {
    "scenario": "B-2 500 keyframes (opacity/transform/gain), 200 random keyframe edits -> 200 undos -> 200 redos",
    "keyframeCount": 500,
    "warmupRuns": 5,
    "sampleRuns": 50,
    "edit": {
      "n": 200,
      "p50Ms": 288.446,
      "p95Ms": 325.51,
      "maxMs": 398.888,
      "meanMs": 292.812
    },
    "undo": {
      "n": 200,
      "p50Ms": 411.076,
      "p95Ms": 485.779,
      "maxMs": 678.263,
      "meanMs": 418.358
    },
    "redo": {
      "n": 200,
      "p50Ms": 419.782,
      "p95Ms": 511.268,
      "maxMs": 613.991,
      "meanMs": 429.916
    },
    "contentHashMatch": true,
    "sqliteBytes": {
      "beforeRandomEdits": 619968,
      "afterAllRuns": 129582168
    }
  },
  "B3": {
    "scenario": "B-3 panel 50 adjustments -> Apply 1 CompoundEditOperation -> 1 undo / 1 redo, vs 50 separate commits + 50 undos",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "panelCompoundApply": {
      "n": 50,
      "p50Ms": 966.25,
      "p95Ms": 1120.429,
      "maxMs": 1271.844,
      "meanMs": 986.26
    },
    "panelUndo": {
      "n": 50,
      "p50Ms": 162.674,
      "p95Ms": 211.015,
      "maxMs": 248.888,
      "meanMs": 167.615
    },
    "panelRedo": {
      "n": 50,
      "p50Ms": 159.532,
      "p95Ms": 188.495,
      "maxMs": 211.988,
      "meanMs": 162.448
    },
    "separateCommitEach": {
      "n": 2500,
      "p50Ms": 122.208,
      "p95Ms": 158.374,
      "maxMs": 275.294,
      "meanMs": 125.685
    },
    "separateUndoEach": {
      "n": 2500,
      "p50Ms": 166.009,
      "p95Ms": 211.009,
      "maxMs": 401.349,
      "meanMs": 169.371
    },
    "sqliteGrowthBytesPanelApplyAvg": 193640,
    "sqliteGrowthBytesSeparate50Avg": 7582345,
    "contentHashMatch": true
  },
  "B4": {
    "scenario": "B-4 panel 50 preview adjustments -> Cancel",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "cancel": {
      "n": 50,
      "p50Ms": 867.086,
      "p95Ms": 1115.419,
      "maxMs": 1173.554,
      "meanMs": 902.18
    },
    "zeroSqliteWritesAndRedoPreserved": true
  }
}
```
