# Slice U6：SQLite 存储层 Undo / Redo / 面板 Apply / Cancel 延迟优化（2026-12-25）

- 基线：`d1f98c3b`（`origin/feat/studio-foundation-20261125`，含 U5 与 A6 合入）
- 独立工作区：`/workspace/studio-undo-redo-u6-sqlite-latency-20261225`
- 分支：`jiujiu/undo-redo-u6-sqlite-latency-20261225`（`remote.origin.pushurl = DISABLED`，不推送、不合 main）
- 流程：规划设计 → 审核优化（规划 R1 已在 Studio开发 群按原文送审并 4/4 通过）→ 编码（RED → GREEN TDD）→ 测试（verification-before-completion）。

## 1. 背景与目标

U4 基准（`docs/studio/undo-redo/benchmark-u4-20261224.md`）暴露 SQLite 存储层延迟未达标：

| 场景 | U4 实测 p95 | 目标 |
| --- | ---: | ---: |
| B-1 undo / redo | 546.513 / 527.803 ms | ≤ 50 ms |
| B-2 undo / redo | 1046.657 / 1037.025 ms | ≤ 50 ms |
| B-3 面板合并 Apply | 1357.493 ms | ≤ 80 ms |
| B-4 面板 Cancel | 953.636 ms | ≤ 10 ms |

工作台内存草稿路径 B-5 为 0.146 ms。剪映的撤销 / 重做是即时响应的，存储层路径需要向这一体验靠拢。

目标：在 **SQLite `user_version=9`、`schemas/project.schema.json`、冻结测试与 81/81 全操作往返内容哈希一致 100% 不变** 的前提下，剖析 `studio_store` 事务路径（例如减少事务内重复的全量快照反序列化 / 重复 PRAGMA / 逐项重复计算、索引优化），把 B-1..B-4 p95 拉回目标；若无法达标，如实记录实测瓶颈与优化后数据。

## 2. 剖析结论（基线 `d1f98c3b`，临时插桩，插桩不入库）

对 100 片段工程的单次 `edit`（约 230–300 ms）分段计时，主要构成：

| 段 | 约耗时 | 原因 |
| --- | ---: | --- |
| `read()` 读取当前快照 | 18–30 ms | `ProjectDocument.fromJson` 校验 |
| `applyEdit` / undo 快照恢复 | 15–20 ms（undo 约 55–90 ms） | 文档代数 / 恢复两份历史快照并校验 |
| `withTitle` 生成 after | 11–20 ms | 重新 `fromJson` 校验 |
| 结果回执构造 | 15–26 ms | `before.toJson()` / `after.toJson()` 被重复调用约 10 次，每次都 `jsonDecode` 全量 canonical JSON |
| 定义历史校验：逐实体查 `entity_versions` | 45–65 ms | 循环内每次 `candidate.projectId` 都触发一次全量 `toJson()` 解码（约 0.45 ms × 约 105 个实体）；SQL 本身每次仅约 6–9 µs |
| 定义登记：逐实体 `_registerVersion` | 40–60 ms | 同上，循环内每次 `project.projectId` 全量解码 |
| 其余写入 | 约 20 ms | 快照、命令、修订、事件、回执 |

根因：`ProjectDocument.projectId` / `revision` / `title` / `namespace` / `toJson()` 每次访问都会对整份 canonical JSON 做一次 `jsonDecode`；存储层在逐实体循环和回执构造中反复访问它们。

B-4 计时区间（见 U4 工具 `runB4`）是「面板内 50 次内存预览 `applyEdit` + 丢弃预览」，**不调用任何存储层接口**；单独复现该区间约 820–960 ms，即每次 `applyEdit` 约 16 ms × 50。该耗时位于 `studio_document` 的 `applyEdit`，不在本片文件边界内，因此 B-4 预计无法通过本片改善，只能如实记录。

## 3. 方案

仅在 `packages/studio_store/lib/` 内做**等价的重复计算消除**，不改变任何写入内容、哈希、校验顺序或错误码：

1. `definition_history.dart`：逐实体查询 `entity_versions` 的循环外只取一次 `candidate.projectId`。
2. `studio_store.dart` `_registerDefinitions`：登记循环外只取一次 `project.projectId`；`_pinBlobs` 同理只取一次 `projectId` / `revision`。
3. `studio_store.dart` `_commit`：回执构造中 `before.toJson()` / `after.toJson()` 各只解码一次并复用；`after.hash` / `before.hash` 等重复求值在局部变量中复用（哈希输入不变，结果逐字节一致）。
4. 不做 schema / 索引 / `user_version` 变更（剖析显示索引命中，SQL 不是瓶颈；新增索引需要改 `user_version` 或 DDL 校验和，违反红线）。
5. 不缓存跨调用的文档对象，不放宽任何完整性校验（快照哈希、历史链、定义不可变版本校验全部保留）。

不采用的方案：降低 `synchronous=FULL`（改变持久性保证）；改 `studio_document` 的 `projectId` 为缓存字段（超出文件边界）；改 U4 基准工具计时口径（超出边界且会改变对照口径）。

## 4. 文件边界

- `packages/studio_store/lib/`
- `packages/studio_store/test/undo_redo/`
- `docs/plans/2026-12-25-slice-u6-sqlite-undo-latency.md`（本文）
- `docs/studio/undo-redo/benchmark-u6-20261225.md`

不触碰：`remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、SQLite `user_version`（保持 9）、U4 基准工具、`studio_document`。

## 5. TDD 与验证

1. RED：新增 `packages/studio_store/test/undo_redo/u6_sqlite_undo_latency_20261225_test.dart`：
   - 静态守卫：上述逐实体循环与回执构造中不再出现循环内 / 重复的 `projectId` / `toJson()` 访问（优化前失败）；
   - 行为守卫：`PRAGMA user_version == 9`；edit → undo → redo 后内容哈希回到预期；复合 Apply 为 1 条命令且 1 步 undo；幂等回执重放不变。
2. GREEN：实现第 3 节优化。
3. 用与 U4 完全相同的命令重跑 B-1..B-4，记录优化前后 p50 / p95。
4. 运行 `packages/studio_store/test/undo_redo/` 全部测试（含 81/81 全操作往返）与 `dart analyze`。

## 6. 审核与修改记录

| 版本 | 审核方 | 结论 | 说明 |
| --- | --- | --- | --- |
| 规划 R1 | 音频 | 通过 ✅ | 文件边界仅 `packages/studio_store/lib/`、`packages/studio_store/test/undo_redo/` 与 `docs/`；保持 `user_version=9`、schema、冻结测试及 81/81 往返哈希一致，如实披露实测瓶颈与优化后数据 |
| 规划 R1 | 字幕导出 | 通过 ✅ | 与字幕导出 UI / 文档层零冲突；81/81 往返含 5 条字幕操作哈希一致；优化前后实测数据如实落盘 |
| 规划 R1 | 跨端 | 通过 ✅ | 按群内发布原文通过 |
| 规划 R1 | 美术设计 | 通过 ✅ | 按群内发布原文通过 |

规划 R1 按 Studio开发 群内发布的原文获得 4/4 通过，之后才开始编码。


## 7. 编码与测试记录（2026-12-25，啾啾）

| 步骤 | 结果 |
| --- | --- |
| RED | 优化前 U6 测试 4 条失败：3 条静态守卫 + 1 条行为断言。该行为断言要求 redo 后 head 快照哈希等于原编辑的 afterImageRef，但 redo 提交新的单调 revision（→3），快照哈希必然不同，属于测试本身写错；已改为断言内容哈希回到 h1、revision == 3、最后一条命令 kind 为 redo |
| GREEN | `definition_history.dart` 循环外提 `candidate.projectId` 并复用预编译语句；`studio_store.dart` `_registerDefinitions` / `_pinBlobs` 外提 `projectId` / `revision`；`_commit` 回执构造 before / after 各解码一次并复用哈希与 revision；`command_history.dart` undo / redo 快照恢复与 `invertCommand` 合并重复 `toJson()` |
| 静态检查 | `dart analyze` 4 个修改 / 新增文件：No issues found |
| 测试 | `packages/studio_store/test/undo_redo/` 49/49 通过，`U4_C1_VERIFIED=81/81`；`packages/studio_store/test/` 全量 202/202 通过；`user_version == 9` |
| 基准 | 优化前后均为 `--samples=50`，详见 `docs/studio/undo-redo/benchmark-u6-20261225.md`。B-1 undo p95 546.513 → 233.593 ms，B-2 undo p95 1046.657 → 485.779 ms，B-3 合并 Apply p95 1357.493 → 1120.429 ms，B-4 p95 953.636 → 1115.419 ms（B-4 计时区间不含存储层调用）。**全部仍未达到初始阈值，如实记录** |
