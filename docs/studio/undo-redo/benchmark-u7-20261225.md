# Undo/Redo Slice U7 优化后基准报告（2026-12-25）

> **云端 Linux CPU 口径，不冒充六端真机验收。** 本文所有数字逐字来自云端 Linux 容器内的实际运行输出，不代表任何真机、付费接口或商店发行验收。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/plans/2026-12-25-slice-u7-document-hotpath-latency.md`（规划 R1 已 4/4 通过）
- 分支：`jiujiu/undo-redo-u7-doc-hotpath-20261225`（`origin` push = `DISABLED`，未推送）
- 基线：`999081d1`（已合入 Slice U6 `1f2bb1c9`）
- 优化前对照：`docs/studio/undo-redo/benchmark-u4-20261224.md`（U4 基线）与 `docs/studio/undo-redo/benchmark-u6-20261225.md`（U6 基线），均为官方 `--warmup=5 --samples=50` 口径

## 1. 命令与口径

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY=/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so

dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50 --out=/tmp/u7bench/after50.json
```

- CPU：`Intel(R) Xeon(R) Processor`，8 核；Dart `3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64"`；耗时约 14.6 分钟（876.6 s，相比 U6 的 ~25 分钟大幅缩短）。
- 样本量口径与 U4 / U6 完全一致：`--warmup=5 --samples=50`（B-1 / B-2 为 1 轮 200 次测量序列 n=200；B-3 / B-4 为 n=50，分别提交/撤销 n=2500）。

## 2. 优化内容（仅 `packages/studio_document/lib/`，等价加速、零放宽校验）

1. `studio_document.dart` + `src/document_internal.dart`：`ProjectDocument` 私有缓存已校验脱附 `_decoded` 树与惰性字段（`_projectId` / `_title` / `_revision` / `_namespace` / `_hash`）；`toJson()` 通过 `deepCopyJsonMap` 返回完全隔离深拷贝；`hash` 直接对 `utf8.encode(canonicalJson)` 求 SHA-256；`fromJson` 快速 UTF-8 长度边界检查并复用已校验 `copy`。
2. `validator.dart` + `project_semantics.dart`：`DocumentValidator` 静态缓存一次解码后的 3893 行 JSON schema 并预编译为强类型 `_CompiledSchema`（直连 `$ref`、预编译 `RegExp`）；`anyOf`/`oneOf` 引入零分配 fail-fast `_matches`；`_checkInto` 复用单个 `List<ValidationIssue>` 累加器与 `pathStack`（仅报错时格式化路径）；原始类型 `const`/`enum` 直接 `==`；按需计算 `v.runes.length`；合并 `checkTimes` + `checkU64` 为单趟遍历，消除多余 `Map.from`。
3. `local_admission.dart`：`requireLocalEditingWritable` 使用包内私有只读视图并在不可变 `ProjectDocument` 上缓存已通过标记。
4. `compound_edit.dart` + `edit_algebra.dart`：`_applyCompoundEdit` 通过 `runCompoundBatch` 在批内复用脱附状态、跳过中间步重复全量校验，异常时立即退出并原子回滚，批尾统一执行一次完整 `ProjectDocument.fromJson`（含 `bounded` + `canonicalize` + 全量 `DocumentValidator.validate`）；`documentContentHashWithoutClocks` 直接只读遍历。

未改动：`packages/studio_store/`、`packages/studio_editor_ui/`、`schemas/project.schema.json`、`user_version=9`、冻结测试、U4 基准工具、canonical JSON 字节与 81/81 内容哈希。

## 3. U4 vs U6 vs U7 对照（单位 ms）

| 场景 | 操作 | n | U4 p50 | U6 p50 | U7 p50 | U4 p95 | U6 p95 | U7 p95 | U7 max | U7 mean | U6→U7 p95 | U4→U7 p95 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| B-1 | edit | 200 | 389.959 | 157.427 | 92.405 | 431.265 | 224.923 | **109.255** | 162.337 | 92.29 | -51.4% | -74.7% |
| B-1 | undo | 200 | 459.360 | 214.458 | 124.903 | 546.513 | 233.593 | **144.939** | 208.093 | 125.703 | -38.0% | -73.5% |
| B-1 | redo | 200 | 454.083 | 205.718 | 129.513 | 527.803 | 229.386 | **163.59** | 200.151 | 133.296 | -28.7% | -69.0% |
| B-2 | edit | 200 | 863.991 | 288.446 | 177.813 | 1095.067 | 325.510 | **246.044** | 289.209 | 185.205 | -24.4% | -77.5% |
| B-2 | undo | 200 | 957.536 | 411.076 | 243.66 | 1046.657 | 485.779 | **279.46** | 363.036 | 248.644 | -42.5% | -73.3% |
| B-2 | redo | 200 | 962.781 | 419.782 | 240.02 | 1037.025 | 511.268 | **288.478** | 381.986 | 245.967 | -43.6% | -72.2% |
| B-3 | 面板合并 Apply | 50 | 1107.394 | 966.250 | 191.884 | 1357.493 | 1120.429 | **219.254** | 235.533 | 193.654 | -80.4% | -83.8% |
| B-3 | 面板 undo | 50 | 265.343 | 162.674 | 98.653 | 301.134 | 211.015 | **118.643** | 127.649 | 101.295 | -43.8% | -60.6% |
| B-3 | 面板 redo | 50 | 331.596 | 159.532 | 98.099 | 361.928 | 188.495 | **116.14** | 162.717 | 100.915 | -38.4% | -67.9% |
| B-3 | 分别提交（每次） | 2500 | 261.610 | 122.208 | 76.422 | 323.894 | 158.374 | **97.111** | 185.746 | 78.648 | -38.7% | -70.0% |
| B-3 | 分别 undo（每次） | 2500 | 299.720 | 166.009 | 101.556 | 366.183 | 211.009 | **134.827** | 186.669 | 104.522 | -36.1% | -63.2% |
| B-4 | 面板 Cancel | 50 | 813.657 | 867.086 | 396.174 | 953.636 | 1115.419 | **506.52** | 535.111 | 407.739 | -54.6% | -46.9% |

内容哈希 / 效果核验：B-1 / B-2 / B-3 `contentHashMatch: true`，B-4 `zeroSqliteWritesAndRedoPreserved: true`，与 U4 / U6 完全一致。

## 4. 与初始阈值对照（如实披露）

| 阈值 | U4 p95 | U6 p95 | U7 p95 | 结论 |
| --- | ---: | ---: | ---: | --- |
| B-1 undo / redo p95 ≤ 50 ms | 546.513 / 527.803 | 233.593 / 229.386 | 144.939 / 163.59 | **仍未达标**（约 2.9×–3.3×，较 U4 累计下降 ~70%） |
| B-2 undo / redo p95 ≤ 50 ms | 1046.657 / 1037.025 | 485.779 / 511.268 | 279.46 / 288.478 | **仍未达标**（约 5.6×–5.8×，较 U4 累计下降 ~73%） |
| B-3 面板合并 Apply p95 ≤ 80 ms | 1357.493 | 1120.429 | 219.254 | **仍未达标**（约 2.7×，较 U6 下降 80.4%、较 U4 下降 83.8%） |
| B-4 Cancel p95 ≤ 10 ms | 953.636 | 1115.419 | 506.52 | **仍未达标**（较 U6 下降 54.6%；见 §5） |

如实结论：Slice U7 在不放宽任何 schema/语义校验、不改存储 schema 的前提下，把 B-3 合并 Apply p95 压低 **80.4%**（1120 → 219 ms），B-4 Cancel p95 压低 **54.6%**（1115 → 506 ms），B-1/B-2 undo/redo 再降 **29%–44%**（相对 U4 累计降幅 **69%–84%**），但四项仍未压到初始即时阈值，**不能宣称已达标**。

## 5. 剩余瓶颈（如实记录）

1. **B-1 / B-2 / B-3（存储提交与快照恢复路径）**：单次 `repo.edit` / `undoCommand` / `redoCommand` 仍需完成整份文档 canonical JSON 写入 + SQLite WAL 事务刷盘 + 多处 `ProjectDocument.fromJson` 全量校验（单次 `fromJson` 在 100 clip 工程上约 5–8 ms，500 关键帧工程更大），以及 `definition_history` 逐实体版本扫描。
2. **B-4（面板 50 步内存预览 + Cancel）**：B-4 计时区间包含 50 次独立的 `applyEdit(preview, op)`，每次都会构造新的 `ProjectDocument`（约 8 ms × 50 ≈ 400 ms）；要将 Cancel 压到 ≤ 10 ms，需要编辑器/文档层引入增量校验或轻量预览会话，而非每滑一格都对 100 clip 整包执行 `canonicalize` + 全量 `DocumentValidator.validate`。

## 6. 原始输出 JSON（`/tmp/u7bench/after50.json`）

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
      "p50Ms": 92.405,
      "p95Ms": 109.255,
      "maxMs": 162.337,
      "meanMs": 92.29
    },
    "undo": {
      "n": 200,
      "p50Ms": 124.903,
      "p95Ms": 144.939,
      "maxMs": 208.093,
      "meanMs": 125.703
    },
    "redo": {
      "n": 200,
      "p50Ms": 129.513,
      "p95Ms": 163.59,
      "maxMs": 200.151,
      "meanMs": 133.296
    },
    "contentHashMatch": true,
    "sqliteBytes": [
      {
        "initialBytes": 504608,
        "after200EditsBytes": 20881992,
        "after200UndosBytes": 36233800,
        "after200RedosBytes": 53019208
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
      "p50Ms": 177.813,
      "p95Ms": 246.044,
      "maxMs": 289.209,
      "meanMs": 185.205
    },
    "undo": {
      "n": 200,
      "p50Ms": 243.66,
      "p95Ms": 279.46,
      "maxMs": 363.036,
      "meanMs": 248.644
    },
    "redo": {
      "n": 200,
      "p50Ms": 240.02,
      "p95Ms": 288.478,
      "maxMs": 381.986,
      "meanMs": 245.967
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
      "p50Ms": 191.884,
      "p95Ms": 219.254,
      "maxMs": 235.533,
      "meanMs": 193.654
    },
    "panelUndo": {
      "n": 50,
      "p50Ms": 98.653,
      "p95Ms": 118.643,
      "maxMs": 127.649,
      "meanMs": 101.295
    },
    "panelRedo": {
      "n": 50,
      "p50Ms": 98.099,
      "p95Ms": 116.14,
      "maxMs": 162.717,
      "meanMs": 100.915
    },
    "separateCommitEach": {
      "n": 2500,
      "p50Ms": 76.422,
      "p95Ms": 97.111,
      "maxMs": 185.746,
      "meanMs": 78.648
    },
    "separateUndoEach": {
      "n": 2500,
      "p50Ms": 101.556,
      "p95Ms": 134.827,
      "maxMs": 186.669,
      "meanMs": 104.522
    },
    "sqliteGrowthBytesPanelApplyAvg": 193640,
    "sqliteGrowthBytesSeparate50Avg": 7580450,
    "contentHashMatch": true
  },
  "B4": {
    "scenario": "B-4 panel 50 preview adjustments -> Cancel",
    "warmupRuns": 5,
    "sampleRuns": 50,
    "cancel": {
      "n": 50,
      "p50Ms": 396.174,
      "p95Ms": 506.52,
      "maxMs": 535.111,
      "meanMs": 407.739
    },
    "zeroSqliteWritesAndRedoPreserved": true
  }
}
```
