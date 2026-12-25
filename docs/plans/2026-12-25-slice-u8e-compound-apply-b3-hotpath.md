# Slice U8e 规划 R1：B-3 面板合并 Apply（50 步）复合批热点消除

> **For agentic workers:** 审核 4/4 通过并进入编码阶段后，使用 `superpowers:test-driven-development` 与 `superpowers:verification-before-completion` 按本计划逐任务以红-绿-重构推进。本提交仅为规划 R1，不含任何源码改动。

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 提出：啾啾
- 工作区 / 分支：`/workspace/studio-jiujiu-u8e-plan-20261225` · `jiujiu/u8e-plan-20261225`（基于主线 `feat/studio-foundation-20261125` @ `738e6ad6`，已含 U8d 与 M8；`origin` push = `DISABLED`）
- 状态：**仅规划送审（R1），不含任何实现代码改动，等待 4/4 审核**。审核 4/4 通过后再按 TDD 编码。
- **Goal**：在不跳过逐步准入 `requireLocalEditingWritable`、不跳过批尾完整校验、不改变持久化红线与算子语义的前提下，消除 B-3（面板 50 步调整 → 1 次 `CompoundEditOperation` Apply）中每步两次整文档深拷贝，并把每步准入改为“仍逐步执行、但对已证明未触及的部分复用上一步准入结论”的等价快速路径，使云端 Linux B-3 面板合并 Apply 具备压到 **≤ 80 ms** 的路径。B-4 官方 Cancel ≤ 10 ms 继续如实记为未达标边界。
- **Architecture**：在 `studio_document` 内部（100% Web-safe）为复合批引入“批内独占工作树”：批开始时只做一次整树拷贝，之后每步只对算子实际改写的路径做路径拷贝（写时复制），`ProjectDocument.fromJson` 在复合批内对批内独占树不再做第二次 `deepCopyJsonMap`；`requireLocalEditingWritable` 每步照常调用，复合批内若本步算子登记的改动足迹只落在已声明的字段集合内，则只重查与这些字段相关的准入规则，其余规则沿用上一步已通过的结论，任何不确定情况立即回退完整扫描。批尾 `ProjectDocument.fromJson` 完整校验、`_equalsWithoutClocks` 净无变化判定、错误码与抛出顺序全部不变。
- **Tech Stack**：Pure Dart（`studio_document` 100% Web-safe）、SQLite WAL + `synchronous=FULL`（`studio_store`）、`dart test` / `dart analyze`。

## Global Constraints（红线）

- `PRAGMA journal_mode=WAL` 与 `PRAGMA synchronous=FULL` 绝对不变。
- `user_version=9`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、`native/`、`syncLock` 绝对不变。
- 官方基准 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 绝对不改，复测口径仍为 `--warmup=5 --samples=50`。
- `studio_document` 保持 100% 纯 Dart Web-safe（零 `dart:io`）。
- 每步 `requireLocalEditingWritable` 调用点不删除、不合并、不延后；批尾完整校验（`bounded` 深度/节点上限、`canonicalize`、32 MiB 上限、`DocumentValidator().validate`）不跳过。
- `HISTORY_INTEGRITY`、`HISTORY_FORMAT_UNSUPPORTED`、`STORE_INTEGRITY`、`UNDO_CONFLICT`、`FIELD_LOCKED`、`MANUAL_FIELD_LOCKED`、`FEATURE_NOT_IMPLEMENTED`、`OPACITY_RANGE`、`UNSUPPORTED_EDIT_TECHNIQUE`、`ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT`、`CLIP_NOT_FOUND` 等全部在原准入点严格保留，错误码与优先级不变。
- 复合操作失败时整体失败、不产生部分写入；净无变化时仍返回 `before`（`noDocumentChange` 语义不变）。
- 对外 `ProjectDocument.toJson()` 仍返回独立深拷贝；批内工作树不得泄漏给调用方，也不得与调用方传入的 `before` 别名。
- 与并行切片严格零文件冲突：不碰 C6（`caption_qa_autofix_panel.dart` 及其测试与规划）、X6（`cross_device_dispatch_diagnostics_dock.dart` 及其测试与规划）。
- 仅云端 Linux CPU 验证口径，**不宣称**真机、六端、付费接口或商店发行验收通过；未达标的门槛如实标注。

## 1. 官方基线（`738e6ad6`，云端 Linux）

来源：官方未改 `u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，结果保存在仓外 `/workspace/u8e-probe/official-baseline-738e6ad6.json`：

| 指标 | 阈值 | p50 | p95 | 当前状态 |
| --- | ---: | ---: | ---: | --- |
| B-1 undo / redo | ≤ 50 ms | 5.470 / 5.320 ms | 8.208 / 10.078 ms | 云端 Linux 已达标 |
| B-2 undo / redo（500 关键帧） | ≤ 50 ms | 9.108 / 9.047 ms | 18.289 / 17.638 ms | 云端 Linux 已达标 |
| B-3 面板合并 Apply（50 步） | ≤ 80 ms | 123.944 ms | **139.822 ms** | **仍未达标（U8e 主攻）** |
| B-4 官方 Cancel | ≤ 10 ms | 375.942 ms | **418.859 ms** | **仍未达标（诚实边界，见 §2.3）** |

B-3 的步数核对：官方基准 `panelOps` 定义在第 393 行；B-3 在第 **417** 行以 `panelOps(seed, 50)` 做 50 次内存预览，在第 **421** 行以 `timed(() => s.edit(CompoundEditOperation(panelOps(seed, 50), label: 'Panel Apply')))` 计时合并 Apply；第 462 行场景说明为 “B-3 panel 50 adjustments -> Apply 1 CompoundEditOperation -> 1 undo / 1 redo”。B-4 同样是 50 步（第 500 行 `panelOps(seed, 50)`）。`panelOps` 生成的每一步都是 `SetClipOpacity`。

## 2. 热点实测证据（只读代码核对 + 仓外探针 `/workspace/u8e-probe/`）

仓外探针仅在 `/workspace/u8e-probe/` 通过 `--packages` 调用 `738e6ad6` 公开 API（未修改仓库任何文件），warmup 5、samples 40，取中位数。数字为云端 Linux 诊断值，只用于定位量级，不替代编码后的官方基准复测。

### 2.1 代码路径核对

- `compound_edit.dart` `_applyCompoundEdit`：在 `runCompoundBatch` 内逐步 `applyEdit`；批结束后若结果是 deferred 文档，则 `ProjectDocument.fromJson(internalDecodedCache[raw] ?? raw.toJson())` 做一次完整校验；再用 `_equalsWithoutClocks` 判断净无变化，净无变化返回 `before`。
- `edit_algebra.dart` `applyEdit`：复合批内跳过入口处对 `before` 的 `requireLocalEditingWritable`，但 `_setOpacity` 在每步末尾仍调用 `requireLocalEditingWritable(result)`（`edit_algebra.dart:2122`），所以逐步准入实际每步都执行。
- `_setOpacity`：`final d = before.toJson()` 整树深拷贝一次；随后 `ProjectDocument.fromJson(d)`。
- `studio_document.dart:159-160`：复合批内 `fromJson` 走 `ProjectDocument._deferred(deepCopyJsonMap(value))`，即每步第二次整树深拷贝。
- `local_admission.dart:8-9`：`requireLocalEditingWritable` 只按 `ProjectDocument` 实例做 `Expando` 缓存；每步产生新的 deferred 文档实例，因此每步都是未命中的完整扫描。

### 2.2 B-3 热点拆解（50 步）

| 组成 | 实测中位数 | 说明 |
| --- | ---: | --- |
| 纯 50 步复合 `applyEdit`（不含 SQLite） | **~100.3 ms**（约 1.9 ms/步） | 步数扩展：1 / 2 / 5 / 10 / 25 / 50 步 = 7.158 / 9.516 / 15.512 / 23.356 / 50.623 / 100.266 ms，基本随步数线性增长 |
| `PanelPreviewSession` 50 步（不含末尾校验） | 94.322 ms | 与复合批逐步路径一致 |
| 批尾 `materialize()` / 完整 `fromJson` 校验 | 5.924 ms（50 步后文档完整 `fromJson` 6.099 ms） | 必须保留 |
| 每步 `before.toJson()` 整树深拷贝 | 0.200–0.267 ms/步（起始文档）；50 步后文档 0.360 ms | 特效数从 0 增长到 50，拷贝成本随之上升 |
| 每步复合批内 `deepCopyJsonMap` 第二次深拷贝 | 与上一项同量级（约 0.2–0.4 ms/步） | 50 步“toJson + 深拷贝”合计 20.426 ms |
| 每步 `requireLocalEditingWritable`（未命中缓存） | 0.815 ms/步（起始 0.796 ms，50 步后 1.041 ms）；命中缓存 0.001 ms | 50 步约 41–50 ms，是最大单项 |
| 算子本体（查找 clip、`admittedClipEffects`、重建 `effects` / `effectIds`） | 50 步合计约 0.127 ms | 可忽略 |
| 批尾 `_equalsWithoutClocks` | 约 0.023 ms | 可忽略 |
| `contentHash` | 2.338 ms | 不在复合批逐步路径上 |
| 50 次独立 `applyEdit` | 373.948 ms | 对照：B-4 计时区间的主体 |
| 存储层 `edit(CompoundEditOperation)` | 约 129 ms（探针）/ 官方 p50 123.944 ms | 比纯 `applyEdit` 多约 24–29 ms：读头、版本分配查询、快照写入、`synchronous=FULL` 提交等，本切片不改持久化路径 |

结论：每步约 1.9 ms 中，两次整树深拷贝合计约 0.5–0.75 ms，逐步准入约 0.8–1.0 ms，算子本体与其余开销很小。此前估计的“剩余约 0.9 ms/步”主要就是复合批内 `fromJson` 的第二次 `deepCopyJsonMap`，加上随特效增长而上升的拷贝与准入成本；算子本体（0.127 ms / 50 步）和批尾等价比较（0.023 ms）都不是热点。

因此：只去掉两次深拷贝，纯复合约从 100 ms 降到约 75 ms，加上存储层约 24 ms，官方 B-3 仍约 95–100 ms，**不足以达到 ≤ 80 ms**。必须同时降低逐步准入的重复全树扫描成本，且不能跳过逐步准入。

### 2.3 B-4 官方 Cancel（p95 418.859 ms，阈值 ≤ 10 ms）——诚实边界

- 官方基准第 497–507 行的 `timed` 区间包含完整的 50 次独立 `applyEdit(preview, SetClipOpacity(...))`，之后才执行 `preview = before`。
- 50 次独立 `applyEdit` 实测 373.948 ms；真正的取消动作（丢弃预览引用回到 `before`）本身是 O(1)。
- 在不修改官方基准、不破坏独立 `applyEdit` 完整校验语义的前提下，官方 B-4 无法满足 ≤ 10 ms。U8e 不把 B-4 列为本切片达标目标，也不做任何粉饰。

## 3. 方案对比与选型

- **方案 A（采纳）**：复合批内独占工作树 + 路径拷贝，去掉每步两次整树深拷贝；同时让每步 `requireLocalEditingWritable` 照常执行，但在复合批内、且本步改动足迹已登记并只落在声明字段集合内时，只重查与改动字段相关的准入规则，其余规则沿用上一步已通过的结论；足迹未知、批外调用、或任何不确定情况一律走原完整扫描。预期：两次深拷贝省约 20–30 ms；逐步准入若大部分规则可沿用，50 步准入从约 41–50 ms 降到个位数毫秒。合计有机会把官方 B-3 p50 123.9 / p95 139.8 ms 压到 ≤ 80 ms。**是否达标只以编码后官方未改 U4 基准实测为准，本规划不提前承诺。**
- **方案 B（不采纳）**：把 `edit_algebra.dart` 全部 30+ 算子改成持久化结构共享树。改动面大、回归风险高，超出薄切片原则。
- **方案 C（不采纳，收益不足）**：只免除复合批内第二次 `deepCopyJsonMap`。最多省约 10–15 ms，官方 B-3 仍明显高于 80 ms。
- **方案 D（否决）**：跳过逐步 `requireLocalEditingWritable`、跳过批尾完整校验、放宽 WAL / `synchronous=FULL`、或修改官方基准。违反红线，直接否决。

### 3.1 方案 A 的正确性约束（编码时必须逐条满足）

1. **不别名调用方文档**：批开始后的第一次写入前，工作树必须是 `before` 的独立拷贝；`before` 在整个复合操作期间保持不变，包括中途某步抛错的情况。
2. **失败原子性**：某步在改写工作树后抛错时，异常原样向外传播，工作树被丢弃，不写库、不产生部分结果；错误码与当前实现一致。
3. **路径拷贝只复制被改写的脊柱**：`_setOpacity` 会原地改写 clip（`effectIds`、`version`）与 sequence（`version`），并替换 `effects` 列表，因此这些节点必须先复制再改写，其余子树共享。未登记足迹的算子继续走原 `toJson()` 全量拷贝路径，行为不变。
4. **第二次拷贝只对批内独占树省略**：只有由本批工作树产生、且此后不再被外部持有的 map 才能直接交给 `_deferred`；其他来源的 map 仍做 `deepCopyJsonMap`。
5. **对外 `toJson()` 契约不变**：公开 `toJson()` 始终返回独立深拷贝；deferred 文档不会从 `applyEdit` 或 `materialize()` 泄漏到调用方。
6. **逐步准入仍逐步执行**：每步仍调用 `requireLocalEditingWritable(result)`。快速路径只在以下条件全部成立时启用：处于复合批内；上一步结果已通过准入；本步算子登记的足迹属于已声明集合（首批只登记 `SetClipOpacity`：`effects` 中 clip 拥有的 opacity 特效、该 clip 的 `effectIds`、clip / effect / sequence 的 `version`）。快速路径必须重查所有会读取这些字段的规则（特效被引用与准入判定、opacity 特效自身合法性等），并确认版本字段不参与准入判定；其余规则的输入未变，结论沿用。任何条件不满足即完整扫描。
7. **错误一致性**：对同一输入，快速路径与完整扫描必须给出相同的通过/拒绝结果和相同的错误码。若某条规则的错误优先级依赖扫描顺序，快速路径必须保持同样的优先级，否则该情形回退完整扫描。
8. **批尾不变**：批尾完整 `fromJson` 校验与 `_equalsWithoutClocks` 净无变化判定保持原样。
9. **`PanelPreviewSession`**：它同样使用 `runCompoundBatch`，会共享这条路径，因此必须纳入回归，保证预览、`materialize()`、`cancel()` 与 Apply 生成的单个 `CompoundEditOperation` 语义不变。

## 4. 文件边界（与 C6 / X6 零文件冲突）

编码阶段最多改动 / 新增以下文件，全部位于 `studio_document`（必要时只读核对 `studio_store`，不改其源码）：

- `packages/studio_document/lib/src/document_internal.dart`：批内独占树标记、足迹登记、路径拷贝辅助（Web-safe）。
- `packages/studio_document/lib/studio_document.dart`：复合批内 `fromJson` 对批内独占树省略第二次 `deepCopyJsonMap`；公开 `toJson()` 行为不变。
- `packages/studio_document/lib/compound_edit.dart`：批开始时建立独占工作树，批结束时照常完整校验。
- `packages/studio_document/lib/edit_algebra.dart`：仅 `_setOpacity` 在复合批内改用路径拷贝并登记足迹；其他算子不变。
- `packages/studio_document/lib/local_admission.dart`：`requireLocalEditingWritable` 增加复合批内的等价快速路径，保留完整扫描作为默认与回退。
- 新增 TDD 测试：`packages/studio_document/test/undo_redo/u8e_compound_apply_hotpath_20261225_test.dart`、`packages/studio_store/test/undo_redo/u8e_compound_apply_store_20261225_test.dart`。
- 编码完成后的官方基准报告：`docs/studio/undo-redo/benchmark-u8e-20261225.md`。

冲突核对：C6（`d2a06697`）只涉及 `caption_qa_autofix_panel.dart`、其测试与规划；X6（`375f092a`）只涉及 `cross_device_dispatch_diagnostics_dock.dart`、其测试与规划。U8e 只涉及上述 `studio_document` 文件与新增测试 / 报告，**零文件冲突**。

## 5. 分步 TDD 实施计划（4/4 审核通过后执行）

### Task 1：复合批内独占工作树与路径拷贝（去掉每步两次整树深拷贝）

**Files:**
- Modify: `packages/studio_document/lib/src/document_internal.dart`
- Modify: `packages/studio_document/lib/studio_document.dart`
- Modify: `packages/studio_document/lib/compound_edit.dart`
- Modify: `packages/studio_document/lib/edit_algebra.dart`（仅 `_setOpacity`）
- Test: `packages/studio_document/test/undo_redo/u8e_compound_apply_hotpath_20261225_test.dart`

- [ ] **Step 1 (RED)**：编写特征化与等价测试：
  - 50 步 `SetClipOpacity` 复合 Apply 的结果 `canonicalJson` 与逐字节基线一致（基线在改动前记录）；
  - 复合操作前后，调用方持有的 `before.toJson()` 逐字节不变；
  - 中途某步失败（锁轨 `FIELD_LOCKED`、`OPACITY_RANGE`、`CLIP_NOT_FOUND`、动画透明度 `ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT`）时，错误码不变，`before` 不变；
  - 净无变化的复合操作仍返回 `before`；
  - 结果文档的 `toJson()` 被调用方修改后，文档自身不受影响；
  - 混合算子复合（含未登记足迹的算子）结果与基线一致；
  - `PanelPreviewSession` 50 步预览、`materialize()`、`cancel()` 结果与基线一致。
- [ ] **Step 2 (Verify RED)**：运行 `dart test --concurrency=1 packages/studio_document/test/undo_redo/u8e_compound_apply_hotpath_20261225_test.dart`。特征化用例可能直接通过，需记录；针对新内部标记 / 计数的用例应因缺少成员失败。
- [ ] **Step 3 (GREEN)**：实现独占工作树、`_setOpacity` 路径拷贝、批内独占树省略第二次深拷贝。
- [ ] **Step 4 (Verify GREEN)**：重跑上述测试 + `u1_compound_edit_operation_20261224_test.dart` + `u8b_panel_preview_session_20261225_test.dart` + `u8c_with_title_and_compound_hotpath_20261225_test.dart` + `dart analyze`。
- [ ] **Step 5 (Commit)**：独立提交 Task 1。

### Task 2：逐步准入的等价快速路径（仍逐步调用 `requireLocalEditingWritable`）

**Files:**
- Modify: `packages/studio_document/lib/local_admission.dart`
- Modify: `packages/studio_document/lib/src/document_internal.dart`
- Modify: `packages/studio_document/lib/edit_algebra.dart`（足迹登记）
- Test: `packages/studio_document/test/undo_redo/u8e_compound_apply_hotpath_20261225_test.dart`

- [ ] **Step 1 (RED)**：编写测试：
  - 复合批内每步都调用了准入（用只读诊断计数断言调用次数等于步数，而不是被跳过）；
  - 在复合批的某一步之后构造会触发准入拒绝的文档状态（例如未准入特效、`FEATURE_NOT_IMPLEMENTED` 表非空、音频总线异常），快速路径与完整扫描的拒绝结果和错误码一致；
  - 足迹未知或混合算子时回退完整扫描；
  - 批外单独调用 `requireLocalEditingWritable` 行为不变；
  - 静态检查 `studio_document` 零 `dart:io`。
- [ ] **Step 2 (Verify RED)**：运行测试，确认因缺少诊断计数或快速路径而失败。
- [ ] **Step 3 (GREEN)**：实现快速路径与回退。
- [ ] **Step 4 (Verify GREEN)**：重跑 `studio_document` 串行回归（U8e + U8d + U8c + U8b + U7 + U1 + `caption_test.dart` + `persistent_audio_test.dart`）+ `dart analyze`。
- [ ] **Step 5 (Commit)**：独立提交 Task 2。

### Task 3：存储层往返回归与官方基准

**Files:**
- Test: `packages/studio_store/test/undo_redo/u8e_compound_apply_store_20261225_test.dart`
- Report: `docs/studio/undo-redo/benchmark-u8e-20261225.md`

- [ ] **Step 1**：编写存储层测试：50 步面板 Apply 只写 1 条命令，1 次 undo 回到 Apply 前，1 次 redo 回到 Apply 后，`contentHash` 一致；失败的复合 Apply 不写库；红线守卫断言 `PRAGMA journal_mode=WAL`、`PRAGMA synchronous=FULL`、`user_version` 相关检查仍存在。
- [ ] **Step 2**：串行回归 `studio_store`（U8e + U8d + U8c + U8a + U6 + U1 + `command_history_test` + `persistent_audio_transaction_test`）。
- [ ] **Step 3**：原样运行 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，如实记录 B-1 / B-2 / B-3 / B-4 的 p50 / p95 与 `contentHashMatch`，写入报告并提交。B-3 若仍高于 80 ms，如实写未达标；B-4 如实写未达标边界。

回归命令汇总：

```
dart analyze
dart test --concurrency=1 packages/studio_document/test/undo_redo/
dart test --concurrency=1 packages/studio_document/test/caption_test.dart
dart test --concurrency=1 packages/studio_store/test/undo_redo/
dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50
```

## 6. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | U8e 规划落点 |
| --- | --- | --- |
| 属性面板连续拖动透明度 / 参数后点“应用” | 多次调整合并为一步，按一次撤销即回到打开面板前 | 50 步仍合成 1 个 `CompoundEditOperation`，只写 1 条命令，1 次 undo / 1 次 redo；只优化耗时，不改变合并语义 |
| 面板中点“取消” | 回到打开面板前的状态，原有重做栈保留 | `PanelPreviewSession.cancel()` 语义不变并纳入回归；官方 B-4 因计时包含 50 次独立完整 `applyEdit`，继续如实记为未达标边界 |
| 面板调整过程中遇到锁定轨道或非法参数 | 当场拒绝，已有内容与历史栈不受影响 | 每步准入与算子自身校验照常执行，`FIELD_LOCKED`、`OPACITY_RANGE` 等在原位置拒绝，失败整体不写入 |
| 任何会改变时间线的操作 | 都可以撤销 / 重做 | 不改变命令历史、undo / redo 路径；B-1 / B-2 已达标结果须在回归中保持 |
| 连续多次面板 Apply | 响应平稳，不随调整次数明显变慢 | 去掉每步两次整树深拷贝，并让逐步准入复用未变部分的结论，降低随步数线性增长的成本 |

## 7. 验收口径与诚实边界（仅云端 Linux）

- `dart analyze` 对全部改动与新增文件 0 问题；`studio_document` 零 `dart:io`。
- 上述串行测试全绿。
- 原样运行官方 `u4_undo_redo_benchmark_20261224.dart --warmup=5 --samples=50`，逐项报告 B-1 / B-2 / B-3 / B-4 的 p50 / p95 与 `contentHashMatch`。
- B-3 目标 ≤ 80 ms，但是否达标只以编码后官方实测为准；未达标就如实写未达标。
- B-4 ≤ 10 ms 继续如实记为未达标边界。
- `REDLINE_DIFF=0`。
- 仅云端 Linux CPU 口径，不宣称真机、六端、付费接口或商店发行验收通过。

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

## 9. 审核修改记录

- R1（`c81e9f6b`）：初稿送审，已获 `@字幕导出`、`@音频`、`@美术设计`、`@跨端` **4/4 全部审查通过**。
- R1 非阻塞补充项落地（来源：`@字幕导出`）：
  - **改前**：回归命令仅覆盖 `packages/studio_document/test/undo_redo/` 与 `packages/studio_store/test/undo_redo/`。
  - **改后**：因改动触及 `edit_algebra.dart` 与 `local_admission.dart`，在编码回归中显式纳入 `packages/studio_document/test/caption_test.dart` 并实跑全绿验证。
