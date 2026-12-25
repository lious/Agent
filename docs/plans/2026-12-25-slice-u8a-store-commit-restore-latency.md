# Slice U8a 规划 R1：`studio_store` 存储提交与快照恢复路径等价加速（面向 B-1 / B-2 / B-3）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 分支：`jiujiu/undo-redo-u8a-plan-20261225`（基于主线 `feat/studio-foundation-20261125` 最新提交 `5e02e9b4`，已含 U6、U7、U8b、M4 R2、C3、M5；`origin` push = `DISABLED`，未推送、未合入）
- 性质：**仅规划送审，不含任何实现代码改动**。本文只新增本文件。
- 前置：Slice U6（`1f2bb1c9`，`studio_store` 重复解码消除）、Slice U7（`4724530f`，`studio_document` 惰性解析缓存 / 预编译校验器 / 复合编辑批尾校验）、Slice U8b（`0470f7d2`，`PanelPreviewSession` 面板轻量预览会话）
- 依据报告：`docs/studio/undo-redo/benchmark-u7-20261225.md` §4 / §5；U8 规划 `docs/plans/2026-12-25-slice-u8-store-preview-latency.md` §2.1 与 §8（U8a 挂起项）

## 1. 目标与剪映交互对齐

### 1.1 剪映交互对齐

| 剪映行为习惯 | 本刀对应要求 | 当前状态（U7 / U8b 后，主线 `5e02e9b4`） |
| --- | --- | --- |
| 时间线上每一次拖动 / 属性修改松手后立即生效并登记 1 步历史 | 单次 `repo.edit` 提交延迟继续下降，语义、错误码、落盘字节不变 | B-1 edit p95 109.255 ms；B-2 edit p95 246.044 ms；B-3 分别提交 p95 97.111 ms |
| Ctrl+Z / Ctrl+Shift+Z（移动端撤销 / 重做按钮）按下后时间线与预览接近即时回退 / 恢复 | `undoCommand` / `redoCommand` 延迟继续下降，仍为「恢复不可变快照」语义 | B-1 undo / redo p95 144.939 / 163.59 ms；B-2 undo / redo p95 279.46 / 288.478 ms |
| 属性面板点「确认」后整段调整合并为 1 步，随后 1 次撤销回到打开前 | 1 个 `CompoundEditOperation` 只登记 1 条命令，Apply 与随后的 undo / redo 延迟下降 | B-3 面板合并 Apply p95 219.254 ms；面板 undo / redo p95 118.643 / 116.14 ms |
| 撤销 / 重做后内容必须与历史完全一致，崩溃或重启后历史不丢 | 零放宽校验、零降级崩溃安全性：WAL + `synchronous=FULL` 不变，快照哈希校验不变 | 语义已满足；本刀只做等价加速 |

### 1.2 延迟目标（初始阈值保持不变，不放宽）

| 指标 | 初始阈值 | U7 p95（云端 Linux CPU） | 结论 |
| --- | ---: | ---: | --- |
| B-1 undo / redo p95 | ≤ 50 ms | 144.939 / 163.59 ms | 仍未达标 |
| B-2 undo / redo p95 | ≤ 50 ms | 279.46 / 288.478 ms | 仍未达标 |
| B-3 面板合并 Apply p95 | ≤ 80 ms | 219.254 ms | 仍未达标 |
| B-4 面板 Cancel p95 | ≤ 10 ms | 506.52 ms（官方 `runB4`） | 仍未达标；U8b 的 `B-4-session` 为附加口径，不代表官方 B-4 达标 |

**本规划不宣称任何一项已达标，也不预先承诺 U8a 一定能达标。** U8a 只针对 B-1 / B-2 / B-3；B-4 不调用任何存储接口，不受 U8a 影响。

## 2. 只读热路径剖析（主线 `5e02e9b4`，行号以该提交为准）

### 2.1 官方基准计时区间内实际调用的存储入口

`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`：

- `Store.edit`（L115–128）：先 `doc.revision`，即 `repo.read(projectId)`（L112、L121），再 `repo.edit`（L117）。
- `Store.undo`（L130–141）：先 `repo.commandHistory(projectId)`（L131），再 `doc.revision` → `repo.read`（L137），再 `repo.undoCommand`（L133）。
- `Store.redo`（L143–154）：同 undo，`commandHistory`（L144）+ `read`（L150）+ `redoCommand`（L146）。

因此每次计时的 edit 含 **1 次计时区间内的 `read()`**，每次 undo / redo 含 **1 次 `commandHistory()` + 1 次 `read()`**，这些都发生在 `_commit` 之外。

### 2.2 `_commit` 路径（`packages/studio_store/lib/studio_store.dart` L662–893）

| 步骤 | 位置 | 说明 |
| --- | --- | --- |
| 幂等回执查询 | L686–695 | 命中且 `input_hash` 相同则原样返回已存回执；不同则 `IDEMPOTENCY_KEY_REUSED` |
| 读取当前头快照 | L702 `read(writer.projectId)` → `read()` L373–393 | `jsonDecode` 存储 JSON 后 `ProjectDocument.fromJson` 全量校验（L383–385），再核对 namespace / projectId / `p.hash` / revision（L386–391） |
| 计算候选 | edit：L729 `applyEdit`；undo / redo：L736 `_restoreCommandHistory`；invert：L738；legacy undoLatest：L754 `fromJson` + L764 `withTitle` | |
| 变化判定 | L766 `candidate.canonicalJson != before.canonicalJson` | 已缓存，≈0 ms |
| 生成 after | L770–773 `candidate.withTitle(candidate.title, …)` | `studio_document.dart` L288–297：`toJson()` 深拷贝后再次 `ProjectDocument.fromJson` 全量校验 |
| 回执哈希 | L783–787 `before.toJson()` / `after.toJson()`，`contentHash(beforeJson)` / `contentHash(afterJson)` | 对整棵树重新规范化并 SHA-256 |
| 写快照 | L825 `_put(afterHash, after.canonicalJson)`、L832 `_put(inverseHash, …)` → `_put` L350–361 | `INSERT OR IGNORE` 后**回读整份 JSON** 比对，不同则 `HASH_COLLISION` |
| 定义历史 | L826–830 `_registerDefinitions(after, previous: before, restoringHistory: operation == null)` | 见 §2.4 |
| 事务提交 | `_transaction` L319–341，最外层 `COMMIT`（L326）；连接 `PRAGMA journal_mode=WAL`（L297）、`PRAGMA synchronous=FULL`（L298） | |

### 2.3 undo / redo 快照恢复（`packages/studio_store/lib/command_history.dart`）

- `undoCommand` L112–122、`redoCommand` L124–134 都进入 `_commit`，payload `kind` 为 `undo` / `redo`。
- `_restoreCommandHistory` L136–191：
  - L140 再次调用 `commandHistory(before.projectId)` 校验撤销 / 重做目标是否为栈顶（`HISTORY_INTEGRITY` 全量扫描，L16–110）；
  - L155–173 局部函数 `image()` 分别读取 `before_ref` 与 `after_ref` 两份历史快照，各做一次 `ProjectDocument.fromJson`（L162–164）、`p.hash` 等完整性核对（L165–170）与 `requireLocalEditingWritable`（L171）；
  - L177 读取 `savedAfter`，L183 比较当前内容与 `savedAfter` 内容（`UNDO_CONFLICT`）；
  - L187–190 `savedBefore.withTitle(...)` 再次全量 `fromJson`。

### 2.4 `definition_history`（`packages/studio_store/lib/definition_history.dart` 与 `studio_store.dart`）

- `_registerDefinitions`（`studio_store.dart` L591–618）：L596 `_legacyDefinitions(project)`（L515–589，`project.toJson()` 后对每个声明的版本化实体求 `contentHash`）；L597 `_definitionProof(project, legacy)`（`definition_history.dart` L71–93，构造 `DefinitionFingerprinter` 并 `registerSnapshot`）；L598–603 `_verifyDefinitionHistory`；L606–616 对每个实体调用 `_registerVersion`（L620–644，再逐实体查一次 `entity_versions`）。
- `_verifyDefinitionHistory`（`definition_history.dart` L144–241）：L150–151 `PRAGMA data_version`；仅当工程变化或 `data_version` 变化时才在 L164 `_visitDefinitionHistory` 重建账本（冷路径）；L175–193 逐实体预编译查询 `entity_versions`；L218 `_definitionProof(previous, _legacyDefinitions(previous))` **对上一份文档重新计算一遍 legacy 定义与指纹证明**。

### 2.5 分段计时（诊断用，非正式基准）

为确认各步骤占比，在**另一个一次性草稿克隆** `/workspace/u8a-plan-probe/clone` 中对 `studio_store` 插入 `Stopwatch` 分段计时（本规划工作区未改任何代码），使用与官方 B-1 相同的 `seed100()`（100 clip，canonical JSON 58,176 字符），先做 60 次编辑，再分别测 edit / undo / redo 各 30 次。计时方式与基准一致：edit 前含 1 次 `read()`，undo / redo 前含 `commandHistory()` + `read()`。**这是插桩后的单次诊断数据，只用于定位热点，不作为验收数字。**

| 分段 | edit (ms/op) | undo (ms/op) | redo (ms/op) | 调用次数/op |
| --- | ---: | ---: | ---: | ---: |
| 整次操作 | 90.98 | 118–126 | 124 | 1 |
| `read.fromJson`（计时区间内预读 + `_commit` L702） | 16.31 | 16.15 | 17.02 | 2 |
| `read.hashCheck`（`p.hash`） | 2.00 | 2.06 | 2.03 | 2 |
| `applyEdit`（L729，文档层） | 9.59 | — | — | 1 |
| `restoreCommandHistory` 合计 | — | 36.96 | 40.20 | 1 |
| ├ `restore.image.fromJson`（`before_ref` + `after_ref`） | — | 15.46 | 16.84 | 2 |
| ├ `restore.image.hashCheck` | — | 1.88 | 2.04 | 2 |
| ├ `restore.withTitle`（L187） | — | 7.72 | 8.07 | 1 |
| └ `restore.commandHistory`（L140） | — | 1.46 | 2.22 | 1 |
| `after.withTitle`（L770） | 7.53 | 7.74 | 7.79 | 1 |
| `contentHash(beforeJson)` + `contentHash(afterJson)`（L785、L787） | 6.27 | 6.25 | 6.32 | 1 |
| `_registerDefinitions` 合计 | 34.01 | 34.18 | 35.34 | 1 |
| ├ `reg.legacyDefs(after)`（L596） | 6.12 | 6.11 | 6.20 | 1 |
| ├ `reg.proof(after)`（L597） | 9.91 | 10.15 | 10.36 | 1 |
| ├ `reg.verify`（L598） | 16.29 | 16.41 | 17.26 | 1 |
| │  ├ `verify.legacy(previous)`（L218） | 6.45 | 6.44 | 6.44 | 1 |
| │  └ `verify.proof(previous)`（L218，含上一行 legacy） | 15.55 | 15.64 | 16.40 | 1 |
| └ `reg.registerVersionLoop`（L606） | 1.49 | 1.34 | 1.34 | 1 |
| `verifyDefinitionTransition`（L824，仅 edit） | 1.08 | — | — | 1 |
| `_put` ×2（L825、L832） | 0.40 | 0.41 | 0.44 | 2 |
| `_pinBlobs`（L831） | 0.54 | 0.50 | 0.48 | 1 |

补充诊断（未插桩克隆，B-1 种子）：`ProjectDocument.fromJson(seed.toJson())` 约 8.8–11.8 ms；`withTitle` 约 5.9–7.2 ms；`toJson()` 深拷贝约 0.23–0.35 ms；`contentHash(toJson())` 约 2.6–2.8 ms；`repo.read` 约 8.0–8.3 ms；`commandHistory`（170 行）约 2.0 ms；单独用 SQLite 在 WAL + `synchronous=FULL` 下插入一份快照并提交约 0.5–0.7 ms。另实测 `p.hash == contentHash(p.toJson())` 为 `true`。

**结论（如实）**：

1. U7 §5 所说的「`definition_history` 逐实体版本扫描」在热路径上**并不是**主要成本：账本已在内存中复用，逐实体 SQL 查询（`reg.verify` 扣除 previous 证明后约 0.7 ms，`reg.registerVersionLoop` 约 1.4 ms）很小。真正的成本是**每次提交对 after 与 previous 各算一遍 legacy 定义与指纹证明**，合计约 32 ms。
2. WAL + `synchronous=FULL` 提交与 `_put` 回读合计约 1 ms 量级，**不是**主要瓶颈；因此没有理由为性能去动 `synchronous=FULL`。
3. 重复的全量 `ProjectDocument.fromJson`：edit 路径 2 次 `read()`；undo / redo 路径 2 次 `read()` + 2 次历史快照 `image()`。
4. `withTitle` 的全量重建（edit 1 次，undo / redo 2 次）每次约 7–8 ms，但它依赖 `studio_document` 的私有构造，若要消除必须改 `packages/studio_document/`，本刀不纳入（见 §3.3）。

## 3. 优化点清单（均为等价加速，零放宽校验）

### 3.1 纳入本刀（仅 `packages/studio_store/`）

| 编号 | 热点（文件:行） | 方案 | 为何等价安全 | 预计节省（B-1 诊断口径，非承诺） |
| --- | --- | --- | --- | --- |
| O1 | `read()` `studio_store.dart` L383–391；`_commit` L702；基准预读 | 在 `DocumentRepository` 内增加**有界的已校验快照缓存**：键为 `(ns, snapshot_hash)`，值为本进程已完整 `fromJson` 校验过的不可变 `ProjectDocument` 及其 `canonicalJson`。命中条件：本次从 SQLite 读出的 `s.json` 与缓存的 `canonicalJson` **逐字节相同**，且缓存文档的 namespace / projectId / revision 与本次行中的 namespace / projectId / `h.revision` 一致。任一条件不满足即走原路径完整 `fromJson` + 原有核对。 | 每次 `read()` 仍查询 `project_heads` / `snapshots` 并取出存储字节；字节相同意味着与当初通过全量校验并核对过哈希的文档完全一致，因此不会放过损坏或被篡改的快照。存储字节不是 canonical 形式但语义相同的情况会缓存未命中，回到原路径，结果不变。返回的是不可变 `ProjectDocument`，`toJson()` 仍返回隔离深拷贝。其他连接改写头部时，本次读到的是新行，哈希不同即未命中。 | edit 约 2 × 8–9 ms；undo / redo 同 |
| O2 | `_restoreCommandHistory` 的 `image()`，`command_history.dart` L155–173（`fromJson` L162–164，核对 L165–171） | 历史快照读取复用 O1 的同一缓存与同一命中条件（存储 `json` 与缓存 `canonicalJson` 逐字节相同，且 `p.hash == ref`、namespace、projectId、revision 核对全部保留）。`requireLocalEditingWritable(p)` 照常调用（U7 已对其结果按文档实例缓存）。 | 同上；`before_ref` / `after_ref` 指向的快照在其被提交时已由本进程校验并写入缓存，undo / redo 读取时字节一致即可复用。 | undo / redo 约 17 ms；edit 无 |
| O3 | `_verifyDefinitionHistory` `definition_history.dart` L218：`_definitionProof(previous, _legacyDefinitions(previous))` | 为 `_legacyDefinitions` + `_definitionProof` 的结果增加**有界内存缓存**，键为文档 `hash`（即 canonical JSON 的 SHA-256）。`previous` 是上一次提交写入的 after（或 `create()` 写入的种子），其证明在当时已被计算，可直接复用。缓存只保存纯函数结果，命中后仍照常执行 L175–193 的逐实体 `entity_versions` 查询、账本比对与 L220–239 的全部判定。 | legacy 定义与指纹证明只依赖文档内容；同一 `hash` 对应同一 canonical 内容。判定逻辑、错误码（`IMMUTABLE_VERSION_CONFLICT` / `DEFINITION_HISTORY_UNQUALIFIED` / `STORE_INTEGRITY`）与顺序不变。缓存有上限，超限时退回重新计算，不影响正确性。事务回滚不需要清除该缓存，因为它不依赖数据库状态；`entity_versions` 仍每次从数据库读取。 | 约 15–16 ms（edit / undo / redo 均有） |
| O4 | `_registerDefinitions` `studio_store.dart` L596–597：对 after 计算 legacy 定义与证明 | 同一缓存：after 的证明计算后写入缓存，供下一次提交作为 previous 使用。另外评估（**可选项，需实测决定**）：undo / redo 产生的 after 与历史快照内容只差 `revision`，若能证明 legacy 定义与指纹证明不依赖文档级 `revision`，可按「去掉 `revision` 后的内容哈希」作为附加键复用历史快照的证明。该项只有在差分测试证明键等价、且计算附加键的成本低于重算成本时才纳入；否则不做。 | 同 O3。可选项若无法严格证明等价，一律不纳入。 | 必选项 0（after 通常是新内容）；可选项若成立，undo / redo 约再省 10 ms 左右 |
| O5 | `_commit` `studio_store.dart` L785、L787：`contentHash(beforeJson)` / `contentHash(afterJson)` | 改为 `before.hash` / `after.hash`。`hash` getter（`studio_document.dart` L285–286）对已缓存的 `canonicalJson` 求 SHA-256 并缓存；`contentHash` 则对整棵树重新规范化。 | `hash` 定义为 `sha256(utf8(canonicalJson))`，`contentHash(x)` 定义为 `sha256(canonicalizeUtf8(x))`；`toJson()` 返回 canonical 解码树的深拷贝，故二者相等（U6 报告 §2 第 4 条已说明同一定义；本次诊断实测相等）。实现时以测试逐一比对。 | 约 4–5 ms |
| O6 | `_put` `studio_store.dart` L350–361 | 可选项：`INSERT OR IGNORE` 后若 `_db.updatedRows == 1`，说明本语句刚写入的就是传入的 `json`，可跳过回读；若为 0（已存在），仍回读比对并在不同时抛 `HASH_COLLISION`。 | 仅在「本次确实插入」时可省略比对；已存在行的碰撞检测完全保留。诊断显示 `_put` 两次合计约 0.4 ms，收益很小，若实现上有任何不确定性则不做。 | < 0.4 ms |

### 3.2 明确不做（避免误解）

- **不改 `PRAGMA synchronous=FULL`（L298）与 WAL（L297）**：保留每次提交刷盘与崩溃恢复语义。诊断显示提交成本约 1 ms 量级，不是瓶颈。
- **不缓存 `commandHistory()` 结果**：它每次都做 `HISTORY_INTEGRITY` 全量校验（`command_history.dart` L16–110），成本约 2 ms；缓存游标会削弱历史完整性检查，不做。
- **不跳过 `read()` / `image()` 的 SQLite 查询**：缓存只省去重复的解析与校验计算，存储字节每次都重新读取并比对。
- **不改幂等回执路径**（L686–695）：命中回执时直接返回，不读写缓存。

### 3.3 不纳入本刀（需改 `studio_document`，另行论证）

- `withTitle`（`studio_document.dart` L288–297）每次都 `toJson()` 深拷贝并完整 `fromJson`；`_commit` L770 调用 1 次，`_restoreCommandHistory` L187 再调用 1 次，legacy undoLatest L764 调用 1 次。每次约 7–8 ms。要在保持全量校验语义的前提下省去它，需要 `studio_document` 提供只改 `revision` / `title` 的等价派生路径，属于 `packages/studio_document/` 改动。本刀严格限于 `packages/studio_store/`，将其列为**后续候选**，不在 U8a 编码中触碰。
- `applyEdit`（L729，约 9–10 ms）属于文档层算子成本，U7 已优化，本刀不动。

### 3.4 预计收益（仅估算，不作承诺）

按 §2.5 诊断口径粗估：

- B-1 edit：O1（约 17 ms，含哈希核对）+ O3（约 15 ms）+ O5（约 4–5 ms）≈ 36 ms，约 91 ms → 约 55 ms 量级；
- B-1 undo / redo：O1 + O2（约 34 ms）+ O3（约 15 ms）+ O5（约 4–5 ms）≈ 53 ms，约 120 ms → 约 67 ms 量级；若 O4 可选项成立可再降。

据此，**U8a 预计能显著下降，但不能据此宣称 B-1 / B-2 undo / redo p95 ≤ 50 ms 或 B-3 Apply p95 ≤ 80 ms 可达标**。B-2（500 关键帧，文档更大）各项成本按比例更大，需以实测为准。

## 4. 允许改动范围与明确不动红线

### 4.1 允许改动 / 新增

- `packages/studio_store/lib/studio_store.dart`：`read()`、`_commit` 回执哈希、可选 `_put`、缓存字段声明。
- `packages/studio_store/lib/command_history.dart`：`_restoreCommandHistory` 的 `image()` 复用缓存。
- `packages/studio_store/lib/definition_history.dart`：定义证明缓存。
- `packages/studio_store/test/undo_redo/u8a_store_commit_restore_latency_20261225_test.dart`（新建 TDD 测试）。
- `docs/plans/2026-12-25-slice-u8a-store-commit-restore-latency.md`（本规划，审查记录追加于此）。
- `docs/studio/undo-redo/benchmark-u8a-20261225.md`（编码后新增基准报告）。

### 4.2 明确不动

- **`PRAGMA synchronous=FULL` 明确保持不变**；`PRAGMA journal_mode=WAL` 不变。
- **SQLite `user_version=9` 与全部 DDL 明确保持不变**；`schemas/project.schema.json` 不变。
- `packages/studio_document/`（含 `withTitle`、`applyEdit`、`PanelPreviewSession`）、`packages/studio_editor_ui/`、`native/`。
- 冻结测试、`LICENSE.core`、`docs/implementation/`。
- 官方基准工具 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 及其规则（`--warmup=5 --samples=50`）不改。
- 写入 `snapshots` 的字节、内容哈希、canonical JSON 字节、错误码与校验顺序、81/81 命令哈希。
- 不打开 `syncLock`；视频 / 字幕轨静音独奏仍在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频静音 / 独奏仍走 `SetAudioTrackState`。
- 不 push、不 merge main、不 force-push、不改共享检出 `/workspace/agent-foundation-20261125`。

## 5. 验收与诚实基准口径

1. 静态检查：所有改动 / 新增 Dart 文件 `dart analyze` 为 `No issues found!`。
2. 回归：U8a 专项测试全部通过；`packages/studio_store/test/undo_redo/` 全部通过（含 `U4_C1_VERIFIED=81/81` 与 `user_version=9`）；`packages/studio_store/test/command_history_test.dart`、`definition_history_test.dart`、`transactions_test.dart` 等存储测试全部通过。与本刀无关的既有失败须如实列出并说明原因。
3. 基准：同一台云端 Linux 机器，运行
   `dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，
   将 B-1 / B-2 / B-3 与 `docs/studio/undo-redo/benchmark-u7-20261225.md` 的 U7 基线逐项对照（U4 / U6 / U7 / U8a 并列）。官方 B-4 原样报告，不因 U8a 改变口径。
4. 阈值判定沿用 §1.2，**不放宽 schema、不放宽语义、不改阈值**。如实披露 B-1 / B-2 undo / redo p95 是否压到 ≤ 50 ms、B-3 面板合并 Apply p95 是否压到 ≤ 80 ms；未达标就写「仍未达标」并给出倍数。
5. 若出现超出机器波动的回归，如实说明。
6. 仅云端 Linux CPU 口径，不宣称真机、六端、付费接口或商店发行验收通过。

## 6. TDD 测试清单（先 RED 后 GREEN）

| 编号 | 内容 |
| --- | --- |
| T1 | 缓存命中与未命中时 `read()` 返回文档的 canonical JSON 与哈希逐字节一致；修改返回文档的 `toJson()` 不污染缓存 |
| T2 | 篡改检测：直接改写 SQLite 中头快照 `json`（内容改变）后 `read()` 仍抛 `STORE_INTEGRITY`；改写 `snapshot_hash` 或 `revision` 同样被拒；缓存中存在旧文档时也不得命中 |
| T3 | 篡改历史快照 `before_ref` / `after_ref` 后，`undoCommand` / `redoCommand` 仍抛 `STORE_INTEGRITY` |
| T4 | 另一连接提交新版本后，本连接 `read()` 读到新头部，不返回缓存中的旧文档 |
| T5 | undo → redo → undo 多轮后，内容哈希与未优化路径一致；`HISTORY_INTEGRITY` 在人为破坏 `revisions` / `commands` 链时仍被抛出 |
| T6 | 幂等回执重放：同一 `receiptKey` + 同一输入返回完全相同的已存回执，不新增 revision；同一 `receiptKey` 不同输入仍 `IDEMPOTENCY_KEY_REUSED`；`COMMAND_ID_REUSED` 不变 |
| T7 | `definition_history` 等价性：对同一操作序列，缓存开启与关闭（通过 `definitionHistoryCacheLimit` 或测试钩子）得到相同的 `entity_versions` 行；`IMMUTABLE_VERSION_CONFLICT`、`DEFINITION_HISTORY_UNQUALIFIED`、`STORE_INTEGRITY` 的触发条件与错误码一致；`restoringHistory` 分支（undo / redo）判定不变 |
| T8 | 事务回滚后缓存不导致错误结果：制造提交失败（如 `REVISION_CONFLICT` / `WRITER_FENCED`），随后读取与再次提交结果正确 |
| T9 | 崩溃安全：保持 `PRAGMA synchronous=FULL` 与 `journal_mode=WAL`（测试中读取 PRAGMA 断言 `synchronous=2`、`journal_mode=wal`）；关闭并重新打开数据库后头部、历史与定义账本可恢复且一致 |
| T10 | `user_version=9` 不变；`schema_migrations` 校验和不变 |
| T11 | `U4_C1_VERIFIED=81/81`：全部编辑命令的存储往返与哈希一致 |
| T12 | 字幕红线：ASR 不覆盖手改（`MANUAL_FIELD_LOCKED`）、锁轨 `FIELD_LOCKED`，undo / redo 后 `manualFields` 与 `studio.caption_motion.v2` 字节级一致 |
| T13 | 音频红线：I-009 音量关键帧、`SetClipGain`、`SetAudioTrackState`、`SetMasterAudio`、视频 / 字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED`、`syncLock` 不变量在 edit / undo / redo 后不变 |
| T14 | 复合编辑：B-3 面板合并 Apply 仍只登记 1 条命令，1 次 undo 回到 Apply 前 |
| T15 | 缓存有界：超过上限后淘汰，结果不变，内存不无限增长 |
| T16 | 性能只记录，不用硬编码毫秒作为通过条件 |

## 7. 4/4 送审检查表

规划 R1（本文）需 `@字幕导出` `@音频` `@跨端` `@美术设计` 四方独立审查；编码完成后代码同样需 4/4 独立只读复测，齐 4/4 后由啾啾核验合入。

- [ ] 范围：仅 `packages/studio_store/` 与本规划 / 测试 / 基准报告；`studio_document`、`studio_editor_ui` 不动
- [ ] 热点清单中的每个函数与行号均能在 `5e02e9b4` 上对应找到
- [ ] 等价性：缓存命中必须逐字节比对存储字节，所有哈希 / namespace / projectId / revision 核对保留
- [ ] `definition_history` 判定与错误码不变；`HISTORY_INTEGRITY` 不变
- [ ] 红线：`synchronous=FULL` 与 WAL 不变、`user_version=9` 不变、schema 不变、冻结测试、`LICENSE.core`、`docs/implementation/`、`syncLock` 不动
- [ ] 官方基准工具与规则不改；对照 U7 基线；如实披露是否达到 50 / 50 / 80 ms
- [ ] 字幕 / 音频 / 跨端 / 美术各自红线零触碰
- [ ] 仅云端 Linux CPU 口径，不宣称真机或六端验收
- [ ] 不 push、不 merge main、不改共享检出

## 8. 剩余总清单（不丢项）

- 2026-12-18 五项：Undo/Redo 面板会话、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- 时间线预览与导出一致 PEC。
- 美术设计与商业化 UI 工作台。
- 音频 / 字幕 / 跨端三条专项线收口。
- 六端全量可视化交互测试。
- Undo/Redo 线内挂起项：**U8b-wire**（将 `PanelPreviewSession` 接入产品面板，需改 `studio_editor_ui`，单独规划送审）；U8a 之后若 `withTitle` 重建仍是主要成本，再单独论证是否需要 `studio_document` 提供等价派生路径。

## 9. 相对 U7 / U8b 的变更记录

| 日期 | 变更 | 说明 |
| --- | --- | --- |
| 2026-12-25 | U7（`4724530f`） | 只优化 `studio_document` 单次解码 / 校验成本；§5 记录 B-1 / B-2 / B-3 存储提交与快照恢复瓶颈 |
| 2026-12-25 | U8 规划 R1（`4d2104e0`） | 拆为 U8a（存储）与 U8b（面板预览会话），U8b 先行，U8a 挂起不丢 |
| 2026-12-25 | U8b（`0470f7d2`，合入后主线 `5e02e9b4`） | `PanelPreviewSession` 落地；`B-4-session` 纯 Cancel p95 128.084 ms、含 1 次 `materialize()` p95 135.715 ms；官方 B-4 未宣称达标 |
| 2026-12-25 | 新建本规划 R1 | 基于主线 `5e02e9b4` 只读剖析 `studio_store` 热路径并分段计时；修正 U7 §5 的描述：热路径上 `definition_history` 的主要成本是对 after 与 previous 重复计算 legacy 定义与指纹证明，而非逐实体 SQL 扫描；WAL + `synchronous=FULL` 提交不是主要瓶颈，保持不变 |
| 2026-12-25 | 划定 `withTitle` 为后续候选 | 消除它需改 `studio_document`，本刀不纳入 |

## 10. 不确定点

1. §2.5 为插桩诊断数据，绝对值受插桩开销与机器负载影响；验收以官方工具 n=50 实测为准。
2. O4 可选项（按去掉 `revision` 的内容哈希复用证明）是否等价，需要编码前用差分测试确认；不能证明则不做。
3. O1 / O2 的缓存命中需要存储字节与 canonical 形式逐字节相同；若存在写入非 canonical 形式快照的路径，该路径只会缓存未命中，不影响正确性，但收益会下降。
4. 预计收益是估算，B-2 的实际比例可能不同。
