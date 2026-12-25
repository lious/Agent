# Undo/Redo Slice U8a 优化后基准报告（2026-12-25）

> **云端 Linux CPU 口径，不冒充六端真机验收。** 本文所有数字逐字来自云端 Linux 容器内的实际运行输出，不代表任何真机、付费接口或商店发行验收。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/plans/2026-12-25-slice-u8a-store-commit-restore-latency.md`（规划 R1 `73251a42` 已 4/4 通过）
- 分支：`jiujiu/undo-redo-u8a-code-20261225`（`origin` push = `DISABLED`，未推送、未合入）
- 基线：`5e02e9b4`（已含 U6、U7、U8b、M4 R2、C3、M5）
- 优化前对照：`docs/studio/undo-redo/benchmark-u4-20261224.md`（U4）、`docs/studio/undo-redo/benchmark-u6-20261225.md`（U6）、`docs/studio/undo-redo/benchmark-u7-20261225.md`（U7），均为官方 `--warmup=5 --samples=50` 口径

## 1. 命令与口径

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY="/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so"

dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50
```

- CPU：`Intel(R) Xeon(R) Processor`，8 核；Dart `3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64"`；总耗时约 7.1 分钟（427.9 s，相比 U7 的 14.6 分钟缩短约一半）。
- 官方基准脚本 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 原封不动，样本量口径与 U4 / U6 / U7 完全一致。

## 2. 优化内容（仅 `packages/studio_store/lib/`，等价加速、零放宽校验）

1. **O1 / O2（`studio_store.dart` / `command_history.dart`）**：在 `DocumentRepository` 内增加有界 LRU 已校验快照缓存（`snapshotCacheLimit = 256`）。每次 `read()`、`_restoreCommandHistory` 的 `image()` 与 `_visitDefinitionHistory` 仍从 SQLite 实时读取存储字节，**仅当存储字节与缓存不可变文档的 `canonicalJson` 逐字节相同，且 `namespace` / `projectId` / `hash` / `revision` 全部一致时才命中**；任一条件不满足即回退原路径执行完整 `ProjectDocument.fromJson` 与完整性校验。仅在事务成功提交后写入缓存，回滚不污染缓存。
2. **O3 / O4（`definition_history.dart` / `studio_store.dart`）**：为 `_legacyDefinitions` + `_definitionProof` 增加有界 LRU 内存缓存（`definitionProofCacheLimit = 256`，按不可变文档 `hash` 索引）。`previous` 的证明直接命中上次提交的缓存；`undo` / `redo`（`restoringHistory == true`）的 `after` 仅与 `savedBefore` 差文档级 `revision`，通过 `equivalentContentSource` 复用已验证的 `savedBefore` 证明，仍完整执行 `entity_versions` 数据库查询与全部冲突 / 完整性判定。
3. **O5（`studio_store.dart`）**：`_commit` 回执哈希改用已缓存的 `before.hash` / `after.hash` 与 `after.revision`，消除每次提交对整棵树重复规范化与 SHA-256。
4. **O6（`studio_store.dart`）**：`_put` 在 `INSERT OR IGNORE` 确实插入新行（`_db.updatedRows == 1`）时省略回读；已存在行仍回读比对并在不同时抛 `HASH_COLLISION`。

**明确未改动**：`PRAGMA synchronous=FULL`、`PRAGMA journal_mode=WAL`、`user_version=9`、`schemas/project.schema.json`、`packages/studio_document/`、`packages/studio_editor_ui/`、`native/`、`LICENSE.core`、`syncLock`、官方基准工具、冻结测试及 81/81 命令哈希。

## 3. U4 vs U6 vs U7 vs U8a 对照（单位 ms）

| 场景 | 操作 | n | U7 p50 | U8a p50 | U4 p95 | U6 p95 | U7 p95 | U8a p95 | U8a max | U8a mean | U7→U8a p95 | U4→U8a p95 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| B-1 | edit | 200 | 92.405 | **49.435** | 431.265 | 224.923 | 109.255 | **64.657** | 105.438 | 50.148 | **-40.8%** | -85.0% |
| B-1 | undo | 200 | 124.903 | **43.865** | 546.513 | 233.593 | 144.939 | **68.360** | 105.605 | 51.333 | **-52.8%** | -87.5% |
| B-1 | redo | 200 | 129.513 | **77.038** | 527.803 | 229.386 | 163.590 | **102.380** | 172.230 | 68.203 | **-37.4%** | -80.6% |
| B-2 | edit | 200 | 177.813 | **85.616** | 1095.067 | 325.510 | 246.044 | **127.821** | 179.113 | 91.951 | **-48.0%** | -88.3% |
| B-2 | undo | 200 | 243.660 | **75.388** | 1046.657 | 485.779 | 279.460 | **151.667** | 236.006 | 96.871 | **-45.7%** | -85.5% |
| B-2 | redo | 200 | 240.020 | **125.627** | 1037.025 | 511.268 | 288.478 | **176.061** | 246.293 | 116.358 | **-39.0%** | -83.0% |
| B-3 | 面板合并 Apply | 50 | 191.884 | **154.329** | 1357.493 | 1120.429 | 219.254 | **184.085** | 224.100 | 157.666 | **-16.0%** | -86.4% |
| B-3 | 面板 undo | 50 | 98.653 | **30.194** | 301.134 | 211.015 | 118.643 | **38.995** | 47.229 | 31.083 | **-67.1%** | -87.1% |
| B-3 | 面板 redo | 50 | 98.099 | **33.012** | 361.928 | 188.495 | 116.140 | **43.176** | 45.700 | 33.838 | **-62.8%** | -88.1% |
| B-3 | 分别提交（每次） | 2500 | 76.422 | **41.158** | 323.894 | 158.374 | 97.111 | **61.980** | 128.434 | 43.599 | **-36.2%** | -80.9% |
| B-3 | 分别 undo（每次） | 2500 | 101.556 | **33.096** | 366.183 | 211.009 | 134.827 | **50.647** | 77.100 | 35.128 | **-62.4%** | -86.2% |
| B-4 | 面板 Cancel（官方 `runB4`） | 50 | 396.174 | 414.583 | 953.636 | 1115.419 | 506.520 | 510.883 | 686.713 | 432.362 | +0.9%（噪声，未触碰） | -46.4% |

内容哈希 / 效果核验：B-1 / B-2 / B-3 `contentHashMatch: true`，B-4 `zeroSqliteWritesAndRedoPreserved: true`。

## 4. 与初始阈值对照（如实披露）

| 阈值 | U7 p95 | U8a p95 | 结论 |
| --- | ---: | ---: | --- |
| B-1 undo / redo p95 ≤ 50 ms | 144.939 / 163.590 | **68.360 / 102.380** | **仍未达标**（1.37× / 2.05×；B-1 undo p50 已降至 43.865 ms，较 U7 p95 降 52.8% / 37.4%） |
| B-2 undo / redo p95 ≤ 50 ms | 279.460 / 288.478 | **151.667 / 176.061** | **仍未达标**（3.03× / 3.52×；较 U7 p95 降 45.7% / 39.0%） |
| B-3 面板合并 Apply p95 ≤ 80 ms | 219.254 | **184.085** | **仍未达标**（2.30×；较 U7 p95 降 16.0%；另 B-3 面板 undo/redo p95 已降至 **38.995 / 43.176 ms**，降幅 67.1% / 62.8%） |
| B-4 官方 Cancel p95 ≤ 10 ms | 506.520 | 510.883 | **仍未达标**（51.09×；官方 B-4 不调用存储层，不在 U8a 范围内） |

## 5. 剩余瓶颈观察（如实记录）

1. **`withTitle` 全量重建（属于 `packages/studio_document/`）**：edit 路径调用 1 次、undo/redo 路径调用 2 次（`_restoreCommandHistory` L187 与 `_commit` L770），每次都会 `toJson()` 深拷贝并重新执行完整 `ProjectDocument.fromJson`；这是当前 B-1/B-2/B-3 剩余开销的主要组成部分之一。
2. **200 步深 undo→redo 跨度与默认缓存上限（256）**：B-1/B-2 连续 200 次 edit → 200 次 undo → 200 次 redo 共产生 400+ 份不同快照，超过默认 `snapshotCacheLimit = 256` / `definitionProofCacheLimit = 256`，导致 redo 后半程出现缓存淘汰回退全量解码，这也是 redo p95（102.38 ms）高于 undo p95（68.36 ms）的直接原因。
3. **B-3 面板合并 Apply**：主要耗时已在 `studio_document` 的 50 步 `CompoundEditOperation` 执行本身，存储层提交开销已显著收缩。

## 6. 原始输出 JSON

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
      "p50Ms": 49.435,
      "p95Ms": 64.657,
      "maxMs": 105.438,
      "meanMs": 50.148
    },
    "undo": {
      "n": 200,
      "p50Ms": 43.865,
      "p95Ms": 68.36,
      "maxMs": 105.605,
      "meanMs": 51.333
    },
    "redo": {
      "n": 200,
      "p50Ms": 77.038,
      "p95Ms": 102.38,
      "maxMs": 172.23,
      "meanMs": 68.203
    },
    "contentHashMatch": true,
    "sqliteBytes": [
      {
        "initialBytes": 504608,
        "after200EditsBytes": 20767160,
        "after200UndosBytes": 35930552,
        "after200RedosBytes": 52638136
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
      "p50Ms": 85.616,
      "p95Ms": 127.821,
      "maxMs": 179.113,
      "meanMs": 91.951
    },
    "undo": {
      "n": 200,
      "p50Ms": 75.388,
      "p95Ms": 151.667,
      "maxMs": 236.006,
      "meanMs": 96.871
    },
    "redo": {
      "n": 200,
      "p50Ms": 125.627,
      "p95Ms": 176.061,
      "maxMs": 246.293,
      "meanMs": 116.358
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
      "p50Ms": 154.329,
      "p95Ms": 184.085,
      "maxMs": 224.1,
      "meanMs": 157.666
    },
    "panelUndo": {
      "n": 50,
      "p50Ms": 30.194,
      "p95Ms": 38.995,
      "maxMs": 47.229,
      "meanMs": 31.083
    },
    "panelRedo": {
      "n": 50,
      "p50Ms": 33.012,
      "p95Ms": 43.176,
      "maxMs": 45.7,
      "meanMs": 33.838
    },
    "separateCommitEach": {
      "n": 2500,
      "p50Ms": 41.158,
      "p95Ms": 61.98,
      "maxMs": 128.434,
      "meanMs": 43.599
    },
    "separateUndoEach": {
      "n": 2500,
      "p50Ms": 33.096,
      "p95Ms": 50.647,
      "maxMs": 77.1,
      "meanMs": 35.128
    },
    "sqliteGrowthBytesPanelApplyAvg": 193640,
    "sqliteGrowthBytesSeparate50Avg": 7584900,
    "contentHashMatch": true
  },
  "B4": {
    "scenario": "B-4 panel 50 preview adjustments -> Cancel",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "cancel": {
      "n": 50,
      "p50Ms": 414.583,
      "p95Ms": 510.883,
      "maxMs": 686.713,
      "meanMs": 432.362
    },
    "zeroSqliteWritesAndRedoPreserved": true
  }
}
```
