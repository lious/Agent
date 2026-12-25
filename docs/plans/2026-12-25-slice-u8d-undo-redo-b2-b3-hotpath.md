# Slice U8d 规划 R1：B-2 Undo/Redo 剩余热点消除（500 关键帧）与 B-3 / B-4 诚实边界评估

> **For agentic workers:** 审核 4/4 通过并进入编码阶段后，使用 `superpowers:test-driven-development` 与 `superpowers:verification-before-completion` 按本计划逐任务以红-绿-重构推进。本提交仅为规划 R1，不含任何源码改动。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 提出：啾啾
- 工作区 / 分支：`/workspace/studio-jiujiu-u8d-plan-20261225` · `jiujiu/u8d-plan-20261225`（基于 Slice U8c `0d574413`，U8c 正在互审尚未合入主线；`origin` push = `DISABLED`）
- 状态：**仅规划送审（R1），不含任何实现代码改动**。审核 4/4 通过且 U8c 合入后再按 TDD 编码。
- **Goal**：在不改变持久化红线、完整性校验或算子语义的前提下，消除 B-2（500 关键帧文档）undo/redo 中仍占主导的三处 O(doc)/O(N) 重复计算，并诚实界定 B-3 与 B-4 官方门槛的工程边界。
- **Architecture**：在 `studio_document` 提供 100% Web-safe 的只读结构化序列比较与元数据视图；在 `studio_store` 复利用 `withTitle` 逐字节等价快路径替代 `command_history.dart` 的双全量 `contentHash`，并为 `commandHistory()` 引入基于 `PRAGMA data_version` + `project_heads` 校验的增量游标缓存（外部写入或回滚立即失效回退全表扫描）。
- **Tech Stack**：Pure Dart（`studio_document` 100% Web-safe）、SQLite WAL + `synchronous=FULL`（`studio_store`）、`dart test` / `dart analyze`。

## Global Constraints（红线）

- `PRAGMA journal_mode=WAL`（`studio_store.dart:307`）与 `PRAGMA synchronous=FULL`（`studio_store.dart:308`）绝对不变。
- `user_version=9`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、`native/`、`syncLock` 绝对不变。
- 官方基准 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 绝对不改，复测口径仍为 `--warmup=5 --samples=50`。
- `studio_document` 保持 100% 纯 Dart Web-safe（零 `dart:io`）。
- `HISTORY_INTEGRITY`、`HISTORY_FORMAT_UNSUPPORTED`、`STORE_INTEGRITY`、`UNDO_CONFLICT`、`FIELD_LOCKED`、`MANUAL_FIELD_LOCKED`、`FEATURE_NOT_IMPLEMENTED` 全部在原准入点严格保留。
- 与并行切片严格零文件冲突：不碰 C5（`professional_workbench_panels.dart`）、M7（`studio_desktop_shell_app.dart`）、A7（`studio_sdk/lib/src/audio/`、`audio_diagnostics_dock.dart`）。
- 仅云端 Linux CPU 验证口径，**不宣称**真机、六端、付费接口或商店发行验收通过；未达标的门槛如实标注。

## 1. U8c 之后的官方基线（`0d574413`，云端 Linux）

来源：`docs/studio/undo-redo/benchmark-u8c-20261225.md`（官方未改 `u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`）：

| 指标 | 初始阈值 | U8a p95 | U8c p50 | U8c p95 | 当前状态 |
| --- | ---: | ---: | ---: | ---: | --- |
| B-1 undo / redo | ≤ 50 ms | 68.360 / 102.380 ms | 25.349 / 29.448 ms | **28.606 / 32.445 ms** | 云端 Linux 已达标 |
| B-2 undo / redo（500 关键帧） | ≤ 50 ms | 151.667 / 176.061 ms | 39.835 / 47.001 ms | **62.390 / 83.455 ms** | **仍未达标（U8d 主攻）** |
| B-3 面板合并 Apply（50 步） | ≤ 80 ms | 184.085 ms | 135.635 ms | **181.116 ms** | **仍未达标（见 §2.2 诚实分析）** |
| B-4 官方 Cancel | ≤ 10 ms | 510.883 ms | 400.162 ms | **465.468 ms** | **仍未达标（见 §2.3 诚实证明）** |

## 2. 剩余热点实测证据（只读代码剖析 + 仓外探针 `/workspace/u8d-probe/probe.dart`）

仓外探针仅在 `/workspace/u8d-probe/` 通过 `--packages` 调用 `0d574413` 公开 API（未修改仓库任何文件），数字为云端 Linux 诊断均值，仅用于定位量级，不替代编码后的官方基准复测。

### 2.1 B-2（500 关键帧，canonical 148,914 字节）三大剩余热点

| 热点位置 | 当前实现 | 仓外探针均值 | 替代思路 | 替代后预期 |
| --- | --- | ---: | --- | ---: |
| `command_history.dart:178-190` | `contentsOf(beforeJson) != contentsOf(savedAfter.toJson())` 做 2 次 `toJson()` + 2 次整文档 `canonicalizeUtf8`/`sha256`；随后又 `savedBefore.toJson()` 只为取 `title` | **15.83 ms** + **1.01 ms** = **16.84 ms** | `savedAfter.title == before.title && savedAfter.withTitle(savedAfter.title, before.revision).canonicalJson == before.canonicalJson` + 直接读 `savedBefore.title` 与 `before.revision` | **0.35 ms**（省 ~16.5 ms） |
| `studio_store.dart:896-925` | `_commit` 每次都做 `before.toJson()` + `after.toJson()` + `contentHash(beforeSequences) != contentHash(afterSequences)`（2 次 `sequences` 全量规范化哈希） | **7.84 ms** | 在 `studio_document` 内部直接对只读 `_decoded['sequences']` 做结构深比较 + 只读读取 `rootSequenceId` 与 `sequences[0]['duration']`，零 `toJson()`、零 `canonicalizeUtf8` | **< 0.2 ms**（省 ~7.6 ms） |
| `command_history.dart:15-106` | `commandHistory(projectId)` 每次从 revision 0 全表扫描 `revisions JOIN commands`，逐行 `jsonDecode` + `contentHash` 校验；B-2 单次 `undo`/`redo` 调 2 次，且 55 轮累积后行数线性暴涨（这正是 redo p95 `83.46 ms` 比 undo `62.39 ms` 高 21 ms 的主因） | 200 行 **5.71 ms**；400 行 **5.96 ms**；600 行 **14.73 ms**（×2 ≈ **29.5 ms**） | 仿照 `definition_history.dart` 引入 `PRAGMA data_version` + `project_heads (revision, snapshot_hash)` 校验的增量游标缓存：同连接无新增时 O(1) 命中；新增行仅增量拉取 `r.revision > cachedRevision` 并做原样 `input_hash` 校验；外部写入或事务回滚立即清缓存回退全表扫描 | **< 0.1 ms**（省 ~15–30+ ms） |

合计：仅以上三处无语义变化的优化，单次 B-2 undo/redo 可消除约 **39–54+ ms**，具备将 B-2 undo/redo p95 从 `62.39 / 83.46 ms` 压至 **≤ 50 ms** 的现实路径（是否达标仍以编码后官方未改 U4 基准实测为准，本规划不提前承诺）。

### 2.2 B-3 面板合并 Apply（50 步 `CompoundEditOperation`，U8c p95 `181.116 ms`，阈值 ≤ 80 ms）

- 仓外探针：50 步 `CompoundEditOperation` 的纯 `applyEdit`（不含 SQLite `_commit`）耗时 **`111.22 ms`**（已高于 80 ms）。
- 构成拆解（基于 `studio_document.dart:147-148`、`edit_algebra.dart:2054,2121-2122`）：
  1. 每步 `before.toJson()` 深拷贝整棵 100-clip 树 × 50 步（约 22 ms）；
  2. 每步 `ProjectDocument.fromJson(d)` 在 `isInCompoundBatch` 分支里再做一次 `ProjectDocument._deferred(deepCopyJsonMap(value))` 深拷贝 × 50 步（约 22 ms）；
  3. 每步 `requireLocalEditingWritable(result)` 遍历全树 × 50 步（约 55 ms）；
  4. 批尾 `ProjectDocument.fromJson` 完整校验 + `_commit`（约 70 ms，其中 U8d 任务 2 的 `sequences` 比较优化可顺带减少 `_commit` 约 4–8 ms）。
- **诚实决策**：U8d 在 Task 2 中顺带消除 `_commit` 冗余并评估 `isInCompoundBatch` 下是否可安全免除第二遍 `deepCopyJsonMap`（须保证仅包内 `applyEdit` 新建的独占 map 进入 `_deferred`，不别名外部引用）；但 **绝不跳过** 逐步 `requireLocalEditingWritable` 或批尾完整校验。因此 B-3 Apply p95 预计可有所下降，但 **大概率仍高于 80 ms**；彻底攻克 B-3 需要后续单独切片在 `edit_algebra.dart` 为复合批设计结构共享（persistent tree）或逐算子增量准入，不硬塞进 U8d。

### 2.3 B-4 官方 Cancel（U8c p95 `465.468 ms`，阈值 ≤ 10 ms）——诚实边界证明

- 直接核对官方未改基准 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart:486-497`：
  - `timed(() { ... })` 计时区间**包含了完整的 50 次独立 `applyEdit(preview, SetClipOpacity(...))` 循环**，之后才执行 `preview = before` 取消与 `semanticHash(preview)`。
  - 仓外探针实测：这 50 次独立 `applyEdit` 本身耗时 **`399.77 ms`**（平均约 8.0 ms/次，因为每次独立 `applyEdit` 必须返回经 `canonicalize` + `DocumentValidator().validate` + `requireLocalEditingWritable` 完整校验的不可变 `ProjectDocument`）。
  - 真正的 Cancel 动作（丢弃内存预览引用回到 `before`）本身已是 O(1)（< 0.01 ms），生产工作台也已通过 U8b-wire-1..4 的 `PanelPreviewSession` / `previewEditStep` 走轻量内存预览。
- **诚实结论**：在不修改官方基准（红线禁止）且不破坏独立 `applyEdit` 不可变完整校验语义（红线禁止）的前提下，**官方 B-4 指标不可能满足 ≤ 10 ms**。U8d 不把 B-4 列为本切片达标目标，也不做任何粉饰。

## 3. 方案对比与选型

- **方案 A（推荐，U8d 采纳）**：聚焦 B-2 三大无语义变化热点（`command_history.dart` 复用 `withTitle` 逐字节快路径、`studio_store.dart` 零拷贝序列变更检测、`commandHistory()` `PRAGMA data_version` 增量游标缓存），严格限定在 4 个源码文件 + 2 个新测试文件 + 1 份基准报告。零冲突、低风险、收益直接命中 B-2。
- **方案 B（暂缓至 U8e）**：同步大改 `edit_algebra.dart` 全部算子为结构共享不可变树以冲击 B-3 ≤ 80 ms。改动面大（涉及 `edit_algebra.dart` 3000+ 行与 30+ 算子），易引入回归且超出薄切片原则，留待 U8d 落地后再单开 U8e 评估。
- **方案 C（否决）**：放宽 `commandHistory()` 校验或修改官方 B-4 基准。违反工程红线，直接否决。

## 4. 文件边界（与 C5 / M7 / A7 零文件冲突）

编码阶段最多改动/新增以下文件：

- `packages/studio_document/lib/src/document_internal.dart`：新增纯 Dart 结构深比较辅助 `jsonValuesDeepEqual(dynamic a, dynamic b)`（Web-safe）。
- `packages/studio_document/lib/studio_document.dart`：新增只读、Web-safe 方法 `hasSameSequencesAs(ProjectDocument other)`、`rootSequenceId`、`rootSequenceDuration`（复用 `_root`，不触发 `toJson()` 深拷贝）。
- `packages/studio_store/lib/command_history.dart`：
  1. `_restoreCommandHistory` 用 `savedAfter.title == before.title && savedAfter.withTitle(savedAfter.title, before.revision).canonicalJson == before.canonicalJson` 替代 `contentsOf(beforeJson) != contentsOf(savedAfter.toJson())`，并直接读取 `before.revision` / `savedBefore.title`；
  2. `commandHistory(projectId)` 引入基于 `PRAGMA data_version` + `project_heads (revision, snapshot_hash)` 的增量游标缓存（表外变更、切换工程或事务回滚立即失效回退全量扫描；增量追加行仍逐行验证 `revision` / `parent_revision` / `before_ref` / `after_ref` / `input_hash` / `payload` 格式）。
- `packages/studio_store/lib/studio_store.dart`：
  1. 承载 `_CommandHistoryCache` 状态与 `_clearCommandHistoryCache()`（在 `_transaction` 回滚及 `close()` 时清空，与 `_clearDefinitionHistory()` 对称）；
  2. `_commit` 中用 `before.hasSameSequencesAs(after)` / `before.rootSequenceDuration` / `after.rootSequenceDuration` / `after.rootSequenceId` 替代 `before.toJson()` / `after.toJson()` / `contentHash(beforeSequences) != contentHash(afterSequences)`。
- 新增 TDD 测试：`packages/studio_document/test/undo_redo/u8d_sequence_equality_20261225_test.dart`、`packages/studio_store/test/undo_redo/u8d_history_cursor_and_restore_20261225_test.dart`。
- 编码完成后的官方基准报告：`docs/studio/undo-redo/benchmark-u8d-20261225.md`。

## 5. 分步 TDD 实施计划（4/4 审核通过后执行）

### Task 1：`studio_document` 只读序列比较与元数据视图（Web-safe）

**Files:**
- Modify: `packages/studio_document/lib/src/document_internal.dart`
- Modify: `packages/studio_document/lib/studio_document.dart`
- Test: `packages/studio_document/test/undo_redo/u8d_sequence_equality_20261225_test.dart`

**Interfaces:**
- Produces: `bool ProjectDocument.hasSameSequencesAs(ProjectDocument other)`、`String get rootSequenceId`、`Q get rootSequenceDuration`（全部只读、不暴露内部可变引用、100% 纯 Dart Web-safe）。

- [ ] **Step 1 (RED)**：编写 `u8d_sequence_equality_20261225_test.dart`，覆盖：
  - 仅改 `revision` / `title` / 顶层 `effects` 关键帧值时，`hasSameSequencesAs` 与 `contentHash(a.toJson()['sequences']) == contentHash(b.toJson()['sequences'])` 100% 一致；
  - 修改 clip 时长、轨顺序、静音、锁轨、添加/删除片段时，`hasSameSequencesAs` 返回 `false` 且与 `contentHash` 一致；
  - `rootSequenceId` 与 `rootSequenceDuration` 与 `toJson()` 完全一致，且零 `dart:io` 导入。
- [ ] **Step 2 (Verify RED)**：运行 `dart test --concurrency=1 packages/studio_document/test/undo_redo/u8d_sequence_equality_20261225_test.dart`，确认因缺少新成员编译失败。
- [ ] **Step 3 (GREEN)**：在 `document_internal.dart` 实现 `jsonValuesDeepEqual`（处理 `Map`/`List`/JSON 原始值），在 `studio_document.dart` 实现 `hasSameSequencesAs` / `rootSequenceId` / `rootSequenceDuration`。
- [ ] **Step 4 (Verify GREEN)**：重跑上述测试 + `dart analyze`，全部通过且 0 问题。
- [ ] **Step 5 (Commit)**：独立提交 Task 1。

### Task 2：`command_history.dart` 零重哈希恢复校验 + `studio_store.dart` `_commit` 去冗余 `toJson`/`contentHash`

**Files:**
- Modify: `packages/studio_store/lib/command_history.dart:174-193`
- Modify: `packages/studio_store/lib/studio_store.dart:895-935`
- Test: `packages/studio_store/test/undo_redo/u8d_history_cursor_and_restore_20261225_test.dart`

**Interfaces:**
- Consumes: `ProjectDocument.withTitle`（U8c 快路径）、`hasSameSequencesAs`、`rootSequenceId`、`rootSequenceDuration`。

- [ ] **Step 1 (RED)**：在 `u8d_history_cursor_and_restore_20261225_test.dart` 新增恢复等价性与冲突测试（含 `title` 不一致触发 `UNDO_CONFLICT`、`sequences` 变更与不变两种 `invalidatedRanges` 逐字节对比、I-009 音频关键帧 / `SetAudioTrackState` / `SetMasterAudio` / `CompoundEditOperation` 往返）。
- [ ] **Step 2 (GREEN)**：在 `_restoreCommandHistory` 改用 `savedAfter.title == before.title && savedAfter.withTitle(savedAfter.title, before.revision).canonicalJson == before.canonicalJson` 与 `before.revision` / `savedBefore.title`；在 `_commit` 改用 `before.hasSameSequencesAs(after)` 与只读 `rootSequenceId` / `rootSequenceDuration`。
- [ ] **Step 3 (Verify GREEN)**：跑新测试 + `command_history_test.dart` + `persistent_audio_transaction_test.dart` + `u8a` + `u8c`，全部通过。
- [ ] **Step 4 (Commit)**：独立提交 Task 2。

### Task 3：`commandHistory()` `PRAGMA data_version` + `project_heads` 增量游标缓存

**Files:**
- Modify: `packages/studio_store/lib/studio_store.dart`（缓存字段、只读诊断计数 `commandHistoryFullScans`、`_clearCommandHistoryCache()`）
- Modify: `packages/studio_store/lib/command_history.dart:15-106`
- Test: `packages/studio_store/test/undo_redo/u8d_history_cursor_and_restore_20261225_test.dart`

**Interfaces:**
- Produces: `int get commandHistoryFullScans`（只读诊断计数，便于 TDD 断言增量命中与外部篡改失效）。

- [ ] **Step 1 (RED)**：编写失败测试：
  - 200 edit → 200 undo → 200 redo 过程中，`commandHistoryFullScans <= 1`（首次构建后全部走 O(1) 命中或 O(1) 增量追加）；
  - 外部 SQLite 连接篡改 `commands.input_hash` 或 `commands.payload_json` 时，`PRAGMA data_version` 变化触发缓存失效并重新全扫，必须立即抛出 `HISTORY_INTEGRITY` / `HISTORY_FORMAT_UNSUPPORTED`；
  - 事务失败回滚后缓存被清空，不会返回脏游标；切换不同 `projectId` 时互不串扰；
  - 静态红线守卫：`PRAGMA journal_mode=WAL`、`PRAGMA synchronous=FULL`、`if (version > 9)` 全部存在。
- [ ] **Step 2 (Verify RED)**：运行测试，确认因缺少 `commandHistoryFullScans` 失败。
- [ ] **Step 3 (GREEN)**：实现基于 `PRAGMA data_version` + `(projectId, headRevision, headHash)` 的增量游标缓存：仅在 `data_version` 一致且 `project_heads.revision >= cachedRevision` 且 `r.revision > cachedRevision` 链首 `before_ref == cachedLastHash` 时增量续算，任何偏差（外部写入、篡改、回滚、换工程）均清缓存并走原全表扫描。
- [ ] **Step 4 (Verify GREEN)**：重跑 `studio_store` 全部历史/音频/U6/U8a/U8c/U8d 测试 + `dart analyze`。
- [ ] **Step 5 (Benchmark & Commit)**：原样运行 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，如实记录 B-1 / B-2 / B-3 / B-4 结果至 `docs/studio/undo-redo/benchmark-u8d-20261225.md` 并提交。

## 6. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | U8d 规划落点 |
| --- | --- | --- |
| 含 500 关键帧的复杂时间线连续按 Ctrl+Z / Ctrl+Shift+Z | 连续撤销/重做响应平稳，不会越按越慢 | 消除 `commandHistory()` 随历史深度 O(N) 变慢的问题，并去掉恢复校验的双全量规范化哈希与冗余 `toJson()` |
| 连续调整音频音量/透明度/变换关键帧后撤销重做 | 关键帧曲线与混音状态精确还原，不丢点、不串帧 | `withTitle` 逐字节等价校验与 `hasSameSequencesAs` 保持 100% 字节级一致，纳入 I-009 / `SetAudioTrackState` / `SetMasterAudio` 回归 |
| 外部进程或异常中断后重新打开工程 | 历史完整性严格校验，异常即拒绝而不是静默放行 | `PRAGMA data_version` 感知任何外部修改立即失效缓存并全表核验 `HISTORY_INTEGRITY`；WAL + `synchronous=FULL` 不变 |
| 属性面板连续滑杆拖动后点取消 | 零延迟回到打开前，原重做栈完整保留 | 生产工作台继续走 U8b `PanelPreviewSession` O(1) 内存取消；如实说明官方 B-4 基准因计入 50 次完整 `applyEdit` 而无法在红线内压到 ≤ 10 ms |
| 碰到锁定轨道或 ASR 手改字幕 | 当场拒绝，已有内容与历史栈不受影响 | `FIELD_LOCKED`、`MANUAL_FIELD_LOCKED`、`FEATURE_NOT_IMPLEMENTED` 仍在原准入点拒绝 |

## 7. 验收口径（仅云端 Linux）

- `dart analyze` 对全部改动与新增文件 0 问题；`studio_document` 零 `dart:io`。
- 串行测试（`--concurrency=1`）：`studio_document`（U8d + U8c + U7 + U8b + U1 + 音频/字幕回归）与 `studio_store`（U8d + U8c + U8a + U6 + U1 + `command_history_test` + `definition_history_test` + `persistent_audio_transaction_test`）全绿。
- 原样运行官方 `u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，逐项报告 B-1 / B-2 / B-3 / B-4 的 p50 / p95 与 `contentHashMatch: true`；未达标项如实写未达标。
- `REDLINE_DIFF=0`（不改 WAL、`synchronous=FULL`、`user_version=9`、`schemas/`、`LICENSE.core`、`docs/implementation/`、官方 U4 基准）。
- 不宣称真机、六端、付费接口或商店验收通过。

## 8. 剩余总清单（两组都保留）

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

## 9. 审核修改记录（R1 4/4 已通过，编码完成回填）

### 9.1 R1 规划互审结果：4/4 通过

- `@音频`：通过（编码期 4 个源码文件与 A7 零冲突；要求回归覆盖 I-009 / `SetAudioTrackState` / `SetMasterAudio` / `CompoundEditOperation`）。
- `@字幕导出`：通过（保留 `FIELD_LOCKED`、`MANUAL_FIELD_LOCKED`、`HISTORY_INTEGRITY`、`UNDO_CONFLICT` 语义）。
- `@跨端`：通过（`studio_document` 保持 100% 纯 Dart Web-safe；WAL / `synchronous=FULL` / `user_version=9` / `schemas/` / 官方 U4 基准零触碰）。
- `@美术设计`：通过（零触碰 UI 文件；剪映交互对齐表、两组总清单与仅云端 Linux 口径完整）。

### 9.2 两条非阻塞审核意见的落实

1. `@音频`：`jsonValuesDeepEqual` 的数字比较须与 `canonicalJson` 规范化语义严格一致。
   - 核对 `json_canonicalizer` 1.1.0：数字先转为 IEEE-754 double，再按 ECMAScript 输出，`value == 0` 时统一写 `"0"`，因此 `0`、`0.0`、`-0.0` 规范化结果相同；不能精确表示为 double 的 `int` 会被拒绝。
   - 实现：`jsonValuesDeepEqual` 对数字按 `toDouble()` 比较（Dart 中 `-0.0 == 0.0` 为 `true`），不能精确表示的 `int` 与非有限 double 交回 `canonicalize` 抛出同样的拒绝。
   - 验证：`u8d_sequence_equality_20261225_test.dart` T4 覆盖 `0`/`0.0`、`0.0`/`-0.0`、`-0.0`/`0`、`1`/`1.0`、`-6`/`-6.0`，以及音频增益关键帧形状子树中的 `int`/`double` 边界，逐项断言与 `contentHash` 结果一致；T1–T3 断言 `hasSameSequencesAs` 与 `contentHash(sequences)` 一致。
2. `@字幕导出`：回归串行带跑 `packages/studio_document/test/caption_test.dart`。
   - 已纳入 `studio_document` 串行回归（U8d + U8c + U8b + U7 + U1 + `caption_test.dart` + `persistent_audio_test.dart`），结果 `51/51 All tests passed!`，字幕轨道与 `manualFields` 往返未见回归。

### 9.3 编码结果与偏差

- 测试文件按本规划 §4 放在 `test/undo_redo/` 目录下：`packages/studio_document/test/undo_redo/u8d_sequence_equality_20261225_test.dart`、`packages/studio_store/test/undo_redo/u8d_history_cursor_and_restore_20261225_test.dart`。
- Task 2 的恢复等价测试属于既有行为的特征化测试，编写时即通过；先记录并锁定了改动前的 `invalidatedRanges` 精确形状，再实施优化。Task 1 与 Task 3 均先观察到 RED（缺少新成员导致编译失败）再实现 GREEN。
- 官方基准结果见 `docs/studio/undo-redo/benchmark-u8d-20261225.md`：B-1、B-2 在云端 Linux 达标；B-3、B-4 仍未达标。§2.2 中“评估 `isInCompoundBatch` 下是否可免除第二遍 `deepCopyJsonMap`”未实施，`fromJson` 行为不变。
