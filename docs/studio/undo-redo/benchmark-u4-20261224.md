# Undo/Redo Slice U4 效果与耗时基准报告（2026-12-24）

> **云端 Linux CPU 口径，不冒充六端真机验收。**
> 本报告所有数字均逐字来自云端 Linux 容器内的实际运行输出（`/tmp/u4bench/b14.json` 与 B-5 测试 stdout），不代表任何真机、付费接口或商店发行验收，也不代表全局预览 / 导出一致性通过。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/studio/undo-redo/transactional-undo-redo-workbench-unification-plan-20261224.md` §3.4（Slice U4）
- 分支：`jiujiu/undo-redo-u4-benchmarks-full-roundtrip-20261224`
- 基线：`8df052ca`（Undo/Redo U3 合入）
- 隔离工作区：`/workspace/studio-undo-redo-u4-20261224`（`origin` push = `DISABLED`，未推送）

---

## 1. 运行环境与命令

| 项目 | 值 |
| --- | --- |
| `uname -a` | `Linux grok-bot-vm-429889734 6.12.115+ #1 SMP PREEMPT_DYNAMIC Thu Dec  3 10:58:39 UTC 2026 x86_64 GNU/Linux` |
| CPU | Intel(R) Xeon(R) Processor，8 核 |
| 内存 | MemTotal 16386408 kB（约 15.6 GiB） |
| Dart | 3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64" |
| Flutter | 3.50.1 stable，framework revision ae9b586f34 |
| SQLite | `/workspace/toolchains/sqlite-3.54.1`（经 `LD_LIBRARY_PATH`） |
| 范围 | 仅云端 Linux CPU |

环境变量：

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY=/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so
```

命令：

```bash
# B-1..B-4（仓库根目录；pid 477711，2026-12-25 02:16 前后启动，03:04:09 结束，real 48m4.875s）
dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50 --out=/tmp/u4bench/b14.json

# B-5
cd packages/studio_editor_ui && flutter test --no-pub --concurrency=1 test/undo_redo/u4_workbench_draft_benchmark_20261224_test.dart

# U4 全操作 SQLite 往返
dart test --concurrency=1 packages/studio_store/test/undo_redo/u4_all_edit_operations_store_roundtrip_20261224_test.dart
```

同一台机器上还有其他助手的任务在运行，离群值按实测保留。

---

## 2. B-1..B-5 指标汇总

延迟单位 ms。B-1..B-4 工具输出的统计字段为 `p50Ms / p95Ms / maxMs / meanMs`，**未输出 p99**；B-5 输出含 `p99Ms`。

| 场景 | 操作 | n | p50 | p95 | p99 | max | mean |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| B-1 | edit | 200 | 389.959 | 431.265 | — | 458.778 | 367.005 |
| B-1 | undo | 200 | 459.36 | 546.513 | — | 611.255 | 431.779 |
| B-1 | redo | 200 | 454.083 | 527.803 | — | 696.973 | 437.956 |
| B-2 | edit | 200 | 863.991 | 1095.067 | — | 1485.529 | 898.721 |
| B-2 | undo | 200 | 957.536 | 1046.657 | — | 1295.346 | 969.595 |
| B-2 | redo | 200 | 962.781 | 1037.025 | — | 1226.85 | 973.146 |
| B-3 | 面板合并 Apply（1 条 compoundEdit） | 50 | 1107.394 | 1357.493 | — | 1489.045 | 1143.134 |
| B-3 | 面板 undo | 50 | 265.343 | 301.134 | — | 350.788 | 269.192 |
| B-3 | 面板 redo | 50 | 331.596 | 361.928 | — | 440.82 | 332.703 |
| B-3 | 分别提交（每次） | 2500 | 261.61 | 323.894 | — | 1756.088 | 264.522 |
| B-3 | 分别 undo（每次） | 2500 | 299.72 | 366.183 | — | 526.878 | 303.81 |
| B-4 | 面板 Cancel | 50 | 813.657 | 953.636 | — | 1071.93 | 834.661 |
| B-5 | 草稿面板 Apply | 50 | 0.097 | 0.146 | 0.167 | 0.167 | — |
| B-5 | 草稿面板 undo | 50 | 0.065 | 0.145 | 0.235 | 0.235 | — |
| B-5 | 草稿面板 redo | 50 | 0.047 | 0.099 | 0.114 | 0.114 | — |
| B-5 | 分别提交（每次） | 2500 | 0.011 | 0.023 | 0.047 | 0.437 | — |
| B-5 | 分别 undo（每次） | 2500 | 0.023 | 0.042 | 0.077 | 0.749 | — |
| B-5 | 草稿面板 Cancel | 50 | 0.002 | 0.004 | 0.328 | 0.328 | — |

内容哈希 / 效果核验：

| 场景 | 字段 | 结果 |
| --- | --- | --- |
| B-1 | `contentHashMatch` | `true` |
| B-2 | `contentHashMatch`（`keyframeCount: 500`） | `true` |
| B-3 | `contentHashMatch` | `true` |
| B-4 | `zeroSqliteWritesAndRedoPreserved`（B-4 输出不含 `contentHashMatch` 字段，以该字段核验取消零写入且 redo 栈保留） | `true` |
| B-5 | `contentHashMatch` / `cancelRestoredAndStacksPreserved` | `true` / `true` |

SQLite 文件大小（db + wal + shm，字节）：

| 场景 | 数值 |
| --- | --- |
| B-1 | initial 504608 → 200 edits 20894376 → 200 undos 36242088 → 200 redos 52945576 |
| B-2 | beforeRandomEdits 619968 → afterAllRuns 129582168 |
| B-3 | 面板合并 Apply 平均增长 193640；分别提交 50 次平均增长 7582592 |

### 与规划初始阈值对照（R1 提议）

| 阈值 | 实测 p95 | 结论 |
| --- | ---: | --- |
| 单次 undo / redo p95 ≤ 50 ms（B-1） | undo 546.513 / redo 527.803 | **未达标** |
| 单次 undo / redo p95 ≤ 50 ms（B-2） | undo 1046.657 / redo 1037.025 | **未达标** |
| 面板合并应用 p95 ≤ 80 ms（B-3） | 1357.493 | **未达标** |
| 取消 p95 ≤ 10 ms（B-4） | 953.636 | **未达标** |

存储层（SQLite）路径的 undo / redo / 合并应用 / 取消延迟比 R1 初始阈值高一个数量级以上；工作台草稿内存路径（B-5）远低于阈值。这是实测结论，不粉饰；后续需要单独定位存储层每次提交的耗时构成（文档序列化、快照写入、校验等），不在本片内修改生产存储代码。

### 采样口径说明

- B-1、B-2 的 JSON 记录 `sampleRuns: 50`，但工具实现对这两个场景只执行 1 轮测量序列（各 200 次 edit / undo / redo，预热为 5 次单操作），因此延迟样本数 n = 200，满足「采样 ≥ 50」。
- B-3、B-4、B-5 为 5 次预热 + 50 次采样。

---

## 3. 全操作往返核验中发现的缺陷修复

U4 全 `EditOperation` 子类 SQLite 往返测试（`u4_all_edit_operations_store_roundtrip_20261224_test.dart`）发现：`RemoveSpeedCurve` 删除速度曲线效果时，从所属片段的 `effectIds` 中移除该效果，但没有推进该片段的实体版本，存储层提交被拒 `IMMUTABLE_VERSION_CONFLICT`。

修复：`packages/studio_document/lib/edit_algebra.dart` 的 `_speedCurveEdit` 中新增 4 行（3 行注释 + `c['version'] = version(ownerId);`），使所属片段版本随 `effectIds` 变化推进。修复后往返测试全部通过。

```diff
@@ -1326,6 +1326,10 @@ ProjectDocument _speedCurveEdit(
           for (final i in c['effectIds'] as List)
             if (i != op.effectId) i,
         ];
+        // Immutable entity versions: the owning clip changed (effectIds),
+        // so its version must advance or the store rejects the commit with
+        // IMMUTABLE_VERSION_CONFLICT.
+        c['version'] = version(ownerId);
       }
```

---

## 4. 测试与静态检查（云端 Linux 本机）

| 命令 | 结果 |
| --- | --- |
| U4 全操作 SQLite 往返 | 30/30 All tests passed |
| B-5 工作台草稿基准 | 1/1 All tests passed |
| U1 + U3 + `command_history_test.dart` | 16/16 All tests passed |
| U2 面板会话 + 工作台历史门面 | 13/13 All tests passed |
| `dart analyze` U4 两个 studio_store 文件 | No issues found! |
| `flutter analyze --no-pub` B-5 测试 | No issues found! |
| `dart analyze packages/studio_document/lib/edit_algebra.dart` | 2 条 `unnecessary_cast` 警告（第 1506、1522 行），基线 `8df052ca` 同文件同样存在这 2 条（第 1502、1518 行），为既有问题，非本片引入 |

---

## 5. 原始输出

### 5.1 `/tmp/u4bench/b14.json`（逐字）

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
      "p50Ms": 389.959,
      "p95Ms": 431.265,
      "maxMs": 458.778,
      "meanMs": 367.005
    },
    "undo": {
      "n": 200,
      "p50Ms": 459.36,
      "p95Ms": 546.513,
      "maxMs": 611.255,
      "meanMs": 431.779
    },
    "redo": {
      "n": 200,
      "p50Ms": 454.083,
      "p95Ms": 527.803,
      "maxMs": 696.973,
      "meanMs": 437.956
    },
    "contentHashMatch": true,
    "sqliteBytes": [
      {
        "initialBytes": 504608,
        "after200EditsBytes": 20894376,
        "after200UndosBytes": 36242088,
        "after200RedosBytes": 52945576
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
      "p50Ms": 863.991,
      "p95Ms": 1095.067,
      "maxMs": 1485.529,
      "meanMs": 898.721
    },
    "undo": {
      "n": 200,
      "p50Ms": 957.536,
      "p95Ms": 1046.657,
      "maxMs": 1295.346,
      "meanMs": 969.595
    },
    "redo": {
      "n": 200,
      "p50Ms": 962.781,
      "p95Ms": 1037.025,
      "maxMs": 1226.85,
      "meanMs": 973.146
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
      "p50Ms": 1107.394,
      "p95Ms": 1357.493,
      "maxMs": 1489.045,
      "meanMs": 1143.134
    },
    "panelUndo": {
      "n": 50,
      "p50Ms": 265.343,
      "p95Ms": 301.134,
      "maxMs": 350.788,
      "meanMs": 269.192
    },
    "panelRedo": {
      "n": 50,
      "p50Ms": 331.596,
      "p95Ms": 361.928,
      "maxMs": 440.82,
      "meanMs": 332.703
    },
    "separateCommitEach": {
      "n": 2500,
      "p50Ms": 261.61,
      "p95Ms": 323.894,
      "maxMs": 1756.088,
      "meanMs": 264.522
    },
    "separateUndoEach": {
      "n": 2500,
      "p50Ms": 299.72,
      "p95Ms": 366.183,
      "maxMs": 526.878,
      "meanMs": 303.81
    },
    "sqliteGrowthBytesPanelApplyAvg": 193640,
    "sqliteGrowthBytesSeparate50Avg": 7582592,
    "contentHashMatch": true
  },
  "B4": {
    "scenario": "B-4 panel 50 preview adjustments -> Cancel",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "cancel": {
      "n": 50,
      "p50Ms": 813.657,
      "p95Ms": 953.636,
      "maxMs": 1071.93,
      "meanMs": 834.661
    },
    "zeroSqliteWritesAndRedoPreserved": true
  }
}
```

### 5.2 B-5 测试 stdout `U4_B5` 行（逐字）

```json
{"scenario":"B-5 DesktopWorkbenchSession / DesktopSessionHistoryFacade draft history","warmup":5,"samples":50,"panelApply":{"n":50,"p50Ms":0.097,"p95Ms":0.146,"p99Ms":0.167,"maxMs":0.167},"panelUndo":{"n":50,"p50Ms":0.065,"p95Ms":0.145,"p99Ms":0.235,"maxMs":0.235},"panelRedo":{"n":50,"p50Ms":0.047,"p95Ms":0.099,"p99Ms":0.114,"maxMs":0.114},"separateTweakEach":{"n":2500,"p50Ms":0.011,"p95Ms":0.023,"p99Ms":0.047,"maxMs":0.437},"separateUndoEach":{"n":2500,"p50Ms":0.023,"p95Ms":0.042,"p99Ms":0.077,"maxMs":0.749},"panelCancel":{"n":50,"p50Ms":0.002,"p95Ms":0.004,"p99Ms":0.328,"maxMs":0.328},"contentHashMatch":true,"cancelRestoredAndStacksPreserved":true}
```
