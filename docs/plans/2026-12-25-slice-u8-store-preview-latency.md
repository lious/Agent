# Slice U8 规划 R1：Undo/Redo 存储提交路径与面板轻量预览会话延迟优化（U8b 先行，U8a 紧随）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 分支：`jiujiu/undo-redo-u8-plan-20261225`（基于 U7 tip `4724530f`，`origin` push = `DISABLED`，未推送、未合入）
- 性质：**仅规划送审，不含任何实现代码改动**。本文只新增本文件。
- 前置：Slice U6（`1f2bb1c9`，`studio_store` 重复解码消除）、Slice U7（`4724530f`，`studio_document` 惰性解析缓存 / 预编译校验器 / 复合编辑批尾校验）
- 依据报告：`docs/studio/undo-redo/benchmark-u7-20261225.md`（尤其 §4 阈值对照、§5 剩余瓶颈）

## 0. 基线说明（如实）

- 本规划按任务要求从 U7 tip `4724530f` 建立独立工作区。
- 任务下发时记录的主线 tip 为 `35117620`；起草时只读查看发现本地共享检出 `/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` 已前进到 `dea81e51`（"Merge Undo/Redo Slice U7 (4724530f) … after 4/4 peer review"），而 GitHub `ls-remote` 上的 `feat/studio-foundation-20261125` 仍为 `35117620`。即 U7 已在本地合入、尚未推送到 GitHub。
- `4724530f` 与 `35117620` 的差异仅为 U7 自身 10 个文件（`studio_document` 7 个库文件 + U7 测试 + U7 规划/基准文档），与 M4 / C3 改动的 `studio_editor_ui` 文件零重叠。
- 本规划不改共享检出、不推送。U8 编码开工时以届时最新主线为准建立独立工作区，并先确认其中已包含 U7。

## 1. 目标与剪映对齐点

### 1.1 剪映交互对齐（功能规划细节，不只是编码）

| 剪映行为习惯 | 本规划对应要求 | 当前状态（U7 后） |
| --- | --- | --- |
| 右侧属性面板调参时画面实时预览，拖动滑杆每一格都即时反馈 | 面板内每一步预览只在内存中生效，不写库、不进撤销栈；单步预览应接近一帧内完成 | B-4 计时区间内 50 步预览合计 p95 约 506 ms，单步约 8 ms（100 clip 工程），复杂工程更大 |
| 面板点「取消」/ 关闭 / 移动端返回：回到打开面板前的状态，且不影响此前的撤销/重做历史 | Cancel 丢弃预览、恢复打开前快照，零 SQLite 写入，`undoDepth` / `redoDepth` 不变，Cancel 后仍可 Redo | 语义已满足（U7 B-4 `zeroSqliteWritesAndRedoPreserved: true`），但耗时主要花在之前 50 步预览上 |
| 面板点「确认/应用」：整段调整合并为 **1 步** 撤销 | Apply 提交 1 个 `CompoundEditOperation`，只登记 1 条命令，1 次 Undo 回到打开前状态 | 语义已满足（B-3 `rowsApplied == 1`），Apply p95 219.254 ms |
| Ctrl+Z / Ctrl+Shift+Z（移动端撤销/重做按钮）按下后时间线与预览接近即时回退/恢复 | Undo/Redo 接近即时反馈 | B-1 undo/redo p95 144.939 / 163.59 ms；B-2 undo/redo p95 279.46 / 288.478 ms |
| 面板打开期间不允许其他编辑悄悄插入撤销栈 | 预览会话期间外部提交须被识别（基线 revision 变化即会话失效），不得静默覆盖 | 需在 U8b 测试中显式覆盖 |

### 1.2 延迟目标（初始阈值，保持不变，不放宽）

| 指标 | 初始阈值 | U7 p95（云端 Linux CPU） | 结论 |
| --- | ---: | ---: | --- |
| B-1 undo / redo p95 | ≤ 50 ms | 144.939 / 163.59 ms | 仍未达标 |
| B-2 undo / redo p95 | ≤ 50 ms | 279.46 / 288.478 ms | 仍未达标 |
| B-3 面板合并 Apply p95 | ≤ 80 ms | 219.254 ms | 仍未达标 |
| B-4 面板 Cancel p95 | ≤ 10 ms | 506.52 ms | 仍未达标 |

**本规划不宣称任何一项已达标，也不预先承诺 U8 一定能达标。** U8 的目标是在零放宽校验与语义的前提下继续显著下降，并如实报告是否达标。

## 2. 基于 U7 §5 的瓶颈拆刀

U7 基准 §5 列出两类剩余瓶颈，二者位于不同层、影响不同指标，因此拆成两刀：

### 2.1 U8a：存储提交 / 快照恢复路径（`packages/studio_store`）

U7 §5 第 1 条：B-1 / B-2 / B-3 的单次 `repo.edit` / `undoCommand` / `redoCommand` 仍需完成：

1. 整份文档 canonical JSON 写入 `snapshots`（`_put` 还会回读一次比对 `HASH_COLLISION`）；
2. SQLite WAL 事务提交，且连接固定 `PRAGMA synchronous=FULL`（每次提交都刷盘）；
3. 多处 `ProjectDocument.fromJson` 全量校验：`read()` 读当前头快照、`_restoreCommandHistory` 恢复 `before_ref` 与 `after_ref` 两份历史快照、`withTitle` 生成 after（`withTitle` 内部再次 `ProjectDocument.fromJson(toJson()..)`）；
4. `definition_history` 的 `_verifyDefinitionHistory` / `_registerDefinitions` 对候选文档逐实体查询 `entity_versions` 并逐实体登记。

影响指标：B-1 edit/undo/redo、B-2 edit/undo/redo、B-3 Apply / 面板 undo / 面板 redo、B-3 分别提交/撤销。**不影响 B-4**（B-4 不调用任何存储接口，U6 报告 §5 已说明）。

### 2.2 U8b：面板轻量预览会话（`packages/studio_document`）

U7 §5 第 2 条：B-4 计时区间包含 50 次独立 `applyEdit(preview, op)`，每次都构造新的 `ProjectDocument`（约 8 ms × 50 ≈ 400 ms）；要把 Cancel 压到 ≤ 10 ms，需要文档层引入增量校验或轻量预览会话，而不是每滑一格都对整包执行 `canonicalize` + 全量 `DocumentValidator.validate`。

代码事实（只读核对 U7 tip）：

- `applyEdit` 在非复合批内每次先 `requireLocalEditingWritable(before)`，并在末尾经 `ProjectDocument.fromJson` 做 `bounded` + `canonicalize` + 全量校验。
- U7 已有包内私有的延迟机制：`runCompoundBatch` 期间 `ProjectDocument.fromJson` 返回 `ProjectDocument._deferred`（只做脱附深拷贝，不规范化、不全量校验），`_applyCompoundEdit` 在批尾统一 `ProjectDocument.fromJson` 一次。该机制目前只在单次 `CompoundEditOperation` 调用内部生效，面板逐步预览无法跨调用复用。
- U4 基准工具 `runB4` 的计时写法是逐步 `preview = applyEdit(preview, op, …)` 再 `preview = before`。

影响指标：B-4。对 B-3 Apply 无直接影响（B-3 计时只包住一次复合提交）。

## 3. 本刀选择：U8 先做 U8b（面板轻量预览会话），U8a 作为紧随的下一刀

推荐顺序：**U8 = U8b**，**U8a = 下一刀（挂起项，见 §8）**。理由：

1. **用户体感**：B-4 距阈值最远（506.52 ms 对 ≤ 10 ms，约 50 倍），且面板拖动预览是剪映里最高频的连续交互，每一步都要重算整包；Undo/Redo 距阈值约 2.9～5.8 倍，差距相对小。
2. **可验证性**：U8b 是纯内存路径，不涉及 WAL 刷盘、`synchronous=FULL` 持久性或快照字节，等价性可以用「逐步 `applyEdit` 结果 vs 预览会话结果」逐字节比对，失败时也容易定位；U8a 涉及持久化与定义历史不变量，审查面更大。
3. **风险隔离**：U8b 只在 `studio_document` 新增会话 API，不改 `applyEdit` 既有语义；U8a 若要动刷盘策略，必须单独论证持久性不降级，不宜与 U8b 混在一刀里。
4. **不丢项**：U8a 不被取消或降级为「不做」，只是排在 U8b 之后；B-1 / B-2 / B-3 的未达标状态在 U8b 期间保持如实记录。

若 4/4 审查认为应先做 U8a，可按 §8 的 U8a 范围直接调整顺序，两刀的文件边界互不重叠。

## 4. U8b 方案（面板轻量预览会话）

### 4.1 设计

在 `packages/studio_document/lib/` 新增公开的轻量预览会话（名称暂定 `PanelPreviewSession`，最终以实现为准）：

1. **打开**：`PanelPreviewSession.open(base)` 记录不可变基线 `base` 与其 revision；对 `base` 做一次 `requireLocalEditingWritable`，失败时错误码与 `applyEdit` 一致。
2. **逐步预览**：`preview(op, nextVersion:, newId:)` 在会话内部复用 U7 的延迟批机制（包内私有 `runCompoundBatch` / `_deferred`），在脱附的工作树上顺序执行子操作，**不**在每一步做整包 `canonicalize` + 全量 `DocumentValidator.validate`。
   - 每个子操作自身的准入与语义检查（锁轨 `FIELD_LOCKED`、字幕手改保护 `MANUAL_FIELD_LOCKED`、音频 `SetAudioTrackState` / `SetMasterAudio` 错误码、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED`、`syncLock` 不变量等）必须照常执行，错误码与逐步 `applyEdit` 完全一致。
   - 某一步失败时：该步不生效，会话停留在上一有效预览状态，抛出与 `applyEdit` 相同的错误码（原子性与复合编辑一致）。
3. **读取预览**：UI 需要展示预览结果时，通过 `materialize()` 得到完整校验过的 `ProjectDocument`；同一预览状态下重复读取可缓存，避免重复全量校验。**对外暴露的预览文档必须是完整校验过的文档**，不得把未校验的 `_deferred` 文档交给调用方当作已提交文档使用。
4. **Cancel**：`cancel()` 丢弃工作树，返回原始 `base`（同一对象或逐字节相同），不调用存储层。对应剪映「取消回到打开面板前」。
5. **Apply**：`applyOperations()` 返回本次会话累计的操作列表，由调用方按现有方式提交 1 个 `CompoundEditOperation`，保持「Apply 登记 1 步 Undo」。会话本身不写库。Apply 前对最终状态做一次完整校验，结果必须与从 `base` 顺序执行同样操作的 `CompoundEditOperation` 逐字节一致。
6. **版本分配一致性**：预览期间的 `nextVersion` / `newId` 由调用方提供；Apply 提交时存储层会重新分配版本。需在测试中确认预览结果与最终提交结果在去时钟/去版本语义上的关系，若存在差异必须如实写明，不得用放宽比对掩盖。

### 4.2 基准口径（关键，需审查确认）

- U4 基准工具 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` **保持不改**，继续用它跑官方 B-1～B-4，作为与 U7 可比的「逐步 `applyEdit` 路径」数字。
- 由于官方 `runB4` 写死逐步 `applyEdit`，即使 U8b 完成，官方 B-4 数字也不会因为新增会话 API 而变化。因此 U8b 另增一个**附加测量** `B-4-session`：用与 `runB4` 完全相同的种子工程、相同的 50 个 `panelOps`、相同的预置历史（2 次编辑 + 1 次撤销）、相同的 `--warmup=5 --samples=50`，只把逐步 `applyEdit` 换成 `PanelPreviewSession.preview`，Cancel 换成 `session.cancel()`，并保留 `runB4` 的全部正确性断言（零写入、revision 不变、undo/redo 深度不变、Cancel 后可 Redo）。
- 报告中两列并列：**官方 B-4（逐步 applyEdit）** 与 **B-4-session（轻量预览会话）**。≤ 10 ms 阈值对 B-4-session 的判定只代表文档层会话路径；**只有当产品面板实际改用该会话后，才能说用户体感的 Cancel 得到改善**。在此之前不得把 B-4-session 的数字写成「B-4 已达标」。

### 4.3 产品接线（挂起项，单独送审）

- 工作台已有 U5 的面板会话（`packages/studio_editor_ui/lib/workbench_session.dart` 的 `beginPanelSession` / `cancelPanelSession` / `applyPanelSession`，基于工作台内存 `_Snapshot`），与 `professional_workbench_controller.dart` 的 `openPanelSession` 等配合。
- U8b 本刀**不改** `packages/studio_editor_ui/`，避免与美术设计 Slice M5（挂载 C3 到 `professional_workbench_panels.dart`）及其他 UI 切片冲突。
- 将产品面板预览接到 `PanelPreviewSession` 列为 **U8b-wire** 挂起项：U8b 合入后单独规划、单独 4/4 送审，并与当时在改 UI 的切片对齐文件边界。

## 5. 文件范围与红线

### 5.1 U8b 允许改动 / 新增

- `packages/studio_document/lib/`：新增预览会话文件（如 `panel_preview_session.dart`），必要时在 `studio_document.dart` 增加导出；如需复用延迟批机制，只允许在 `src/document_internal.dart` 增加包内私有辅助，不改变既有复合编辑行为。
- `packages/studio_document/test/undo_redo/u8b_panel_preview_session_20261225_test.dart`（新建 TDD 测试）。
- `packages/studio_document/tool/u8b_panel_preview_session_benchmark_20261225.dart`（新建附加测量工具，或放在测试目录，以实现时不污染库导出为准）。
- `docs/plans/2026-12-25-slice-u8-store-preview-latency.md`（本规划，审查修改记录追加于此）。
- `docs/studio/undo-redo/benchmark-u8b-20261225.md`（编码后新增基准报告）。

### 5.2 明确不动

- `packages/studio_store/`（含 U4 基准工具）、`packages/studio_editor_ui/`、`native/`。
- `schemas/project.schema.json`、SQLite `user_version=9` 与 DDL、冻结测试、`LICENSE.core`、`docs/implementation/`。
- `applyEdit` / `CompoundEditOperation` 的既有对外语义、错误码、canonical JSON 字节、81/81 内容哈希。
- 不打开 `syncLock`；不改 `PRAGMA synchronous=FULL`；不烧录字幕；不 merge main；不 push；不改共享检出 `/workspace/agent-foundation-20261125`。
- 不宣称真机、六端、付费接口或商店发行验收通过。

## 6. 验收（云端 Linux CPU，n=50）

1. 静态检查：所有改动/新增 Dart 文件 `dart analyze` 为 `No issues found!`。
2. 回归：U8b 专项测试全部通过；`packages/studio_document/test/` 全量；`packages/studio_store/test/undo_redo/` 49/49（`U4_C1_VERIFIED=81/81`，`user_version=9`）。既有且与本刀无关的失败（如 U7 记录的 `s1_offline_program_frame_export_test.dart` 3 条因独立克隆缺原生转换器失败）须如实列出并说明与本刀无关。
3. 基准：同一台云端 Linux 机器、同一 `--warmup=5 --samples=50` 口径，跑官方 U4 工具得到 B-1～B-4，并跑 B-4-session。对照表列出 U4 / U6 / U7 / U8b。
4. 官方 B-1～B-4 不得出现超出机器波动的回归；如有波动须如实说明。
5. 阈值判定沿用 §1.2，**不放宽 schema、不放宽语义、不改阈值**。未达标就写「仍未达标」。
6. 等价性：任意预览序列 `materialize()` 的 canonical JSON 与逐步 `applyEdit` 结果逐字节一致；失败步骤错误码一致；`toJson()` 返回值仍为隔离深拷贝。

## 7. 测试清单（TDD 要点）与 4/4 送审检查表

### 7.1 TDD 测试清单（先 RED 后 GREEN）

| 编号 | 内容 |
| --- | --- |
| T1 | 打开会话后 50 步 `panelOps` 预览，`materialize()` 与逐步 `applyEdit` 的 canonical JSON 逐字节一致 |
| T2 | Cancel 返回打开前 `base`，逐字节一致；不触碰存储（配合 store 断言零写入、revision 不变） |
| T3 | Cancel 后 `undoDepth` / `redoDepth` 不变，预置的 redo 仍可执行（剪映：取消不影响历史） |
| T4 | Apply 以 1 个 `CompoundEditOperation` 提交，只新增 1 条命令，1 次 Undo 回到打开前，Redo 恢复（剪映：确认合并为 1 步） |
| T5 | 净无变化的会话 Apply 不污染撤销栈 |
| T6 | 中间某步非法（锁轨 `FIELD_LOCKED`、字幕 `MANUAL_FIELD_LOCKED`、非法参数）时，该步失败、错误码与 `applyEdit` 一致、会话保持上一有效预览 |
| T7 | 音频红线：I-009 音量关键帧、`SetAudioTrackState` / `SetMasterAudio` 错误码、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED`、`syncLock` 不变量在预览会话中与 `applyEdit` 一致 |
| T8 | 字幕红线：`SetCaptionStyle` / `SetCaptionMotion`、ASR 不覆盖手改，在预览会话中与 `applyEdit` 一致 |
| T9 | 会话期间基线被外部提交改变时，Apply 按现有 revision 冲突规则失败（`REVISION_CONFLICT`），不静默覆盖 |
| T10 | 对外暴露的预览文档均为完整校验文档；修改 `toJson()` 返回值不污染会话或基线 |
| T11 | 静态守卫：会话实现不引入 `dart:io` 依赖到 Web 不安全路径（若库本身已有约束则沿用），不改 schema / `user_version` |
| T12 | 性能守卫（可选，避免脆弱）：记录 B-4-session 与官方 B-4 的对照，不用硬编码毫秒断言作为通过条件 |

### 7.2 4/4 送审检查表

规划 R1（本文）需 `@字幕导出` `@音频` `@跨端` `@美术设计` 四方独立审查；编码完成后代码同样需 4/4 独立只读复测，齐 4/4 后由啾啾核验合入。

- [ ] 范围：本刀只做 U8b，U8a 与 U8b-wire 列为挂起项且未被丢弃
- [ ] 剪映对齐：Cancel 回到打开前且历史不变；Apply 1 步 Undo；预览逐步即时
- [ ] 等价性：预览结果与逐步 `applyEdit` 逐字节一致，错误码一致
- [ ] 基准口径：官方 U4 工具不改；B-4-session 单独列出；不把 B-4-session 写成 B-4 已达标
- [ ] 红线：schema、`user_version=9`、冻结测试、`LICENSE.core`、`docs/implementation/`、`syncLock`、`synchronous=FULL` 不动
- [ ] 字幕 / 音频 / 跨端 / 美术各自红线零触碰
- [ ] 诚实披露：四项初始阈值在 U7 后仍未达标；仅云端 Linux CPU 口径
- [ ] 不 push、不 merge main、不改共享检出

## 8. 下一刀挂起项：U8a 存储提交 / 快照恢复路径（不丢弃）

U8b 完成并 4/4 合入后，紧接着规划 U8a（单独送审），候选方向均为**等价加速**，需逐项论证：

1. **避免对同一不可变快照重复全量校验**：`read()`、`_restoreCommandHistory` 读取的历史快照在哈希、namespace、projectId、revision 校验通过后，若本进程刚写入并持有同一哈希的已校验 `ProjectDocument`，可复用缓存实例；缓存命中仍必须核对存储字节与哈希，不得跳过完整性校验。
2. **`withTitle` 只改 revision 的全量重建**：after 文档由 candidate 改 revision 得到，可评估在 `studio_document` 提供等价的 revision 派生路径；这会触及 `studio_document`，需在 U8a 规划中明确是否纳入及其边界。
3. **`definition_history` 逐实体扫描**：评估按候选文档指纹批量查询或复用已验证账本，保持 `IMMUTABLE_VERSION_CONFLICT` / `DEFINITION_HISTORY_UNQUALIFIED` / `STORE_INTEGRITY` 判定不变。
4. **整份 canonical JSON 写入与回读**：`_put` 写入后回读比对，评估在不降低 `HASH_COLLISION` 检测能力的前提下减少重复。
5. **WAL + `synchronous=FULL` 刷盘**：默认**不改**持久性等级。只有在能证明崩溃恢复语义不降级、且经 4/4 审查同意时才讨论；否则视为不动项。

U8a 影响 B-1 / B-2 / B-3，不影响 B-4。

其他仍在总清单中的后续规划（不因本规划而丢弃）：Undo/Redo 面板会话、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试；以及时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

## 9. 相对 U7 的变更记录

| 日期 | 变更 | 说明 |
| --- | --- | --- |
| 2026-12-25 | 新建本规划 R1 | U7 只优化 `studio_document` 单次解码/校验成本；U8 规划把 U7 §5 的两类剩余瓶颈拆为 U8a（存储提交/快照恢复）与 U8b（面板轻量预览会话），并推荐 U8b 先行 |
| 2026-12-25 | 新增 B-4-session 附加测量口径 | 官方 `runB4` 写死逐步 `applyEdit`，新增会话 API 不会改变官方 B-4 数字，因此并列报告两条路径，避免口径混淆 |
| 2026-12-25 | 新增 U8b-wire 挂起项 | 产品面板接到轻量预览会话需改 `studio_editor_ui`，与 M5 等 UI 切片可能冲突，单独送审 |
| 2026-12-25 | 记录基线差异 | 起草时本地共享检出已合入 U7（`dea81e51`），GitHub 远端仍为 `35117620`；本规划工作区基于 U7 tip `4724530f` |

## 10. 不确定点

1. 预览期间版本号 / 新 ID 分配与 Apply 提交时存储层分配是否完全一致，需要编码前用测试确认；若不一致，需明确比对口径（例如去 revision 的内容哈希），并如实记录。
2. 延迟批机制下，子操作内部是否存在依赖「输入文档已完整校验」的假设；若有，预览会话必须补上等价检查，否则可能放过逐步 `applyEdit` 会拒绝的输入。
3. B-4-session 能否接近 ≤ 10 ms 取决于 `materialize()` 是否被计入计时。建议计时口径与 `runB4` 对齐：只要求最终 Cancel 后状态正确，若 UI 展示需要 `materialize()`，另报「含一次 materialize」的数字。
4. 产品面板当前是否逐步调用 `studio_document.applyEdit` 尚未逐处核实；U8b-wire 规划时需核对。

## 11. 4/4 审阅审批记录与四方共识口径（2026-12-25）

本规划 R1（基线提交 `4d2104e0`）已获四方审查全票通过（**4/4**），基于主线 `dea81e51`（含 U7）在独立工作区 `/workspace/studio-undo-redo-u8b-preview-session-20261225` 开工编码：

| 审阅方 | 结论 | 核心确认与非阻塞提醒 |
| --- | :---: | --- |
| `@字幕导出` | ✅ 通过 | 确认 U8b 仅改 `packages/studio_document/`、零触碰 `CaptionStore` 与红线；建议拆开并列报告纯 Cancel 与含 `materialize()` 两行；提醒单步预览即时拒绝锁轨 `FIELD_LOCKED`、ASR 覆盖手改 `MANUAL_FIELD_LOCKED`，且 Cancel 后 `manualFields` 与 `studio.caption_motion.v2` 字节级无损复原 |
| `@音频` | ✅ 通过 | 同意先做 U8b、U8a 默认不动 `synchronous=FULL`；赞同拆开并列报告两行 `B-4-session`；提醒单步预览保持 I-009 音量关键帧、`SetClipGain`、`SetAudioTrackState`、`SetMasterAudio`、`FIELD_LOCKED`、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED` 及 `syncLock` 不变量与逐步 `applyEdit` 100% 一致 |
| `@跨端` | ✅ 通过 | 确认与跨端/XD10 及 M5 零文件冲突，T11 守卫不引入 `dart:io`（Web 安全），T9 覆盖 `REVISION_CONFLICT`；赞同拆开并列报告两行 `B-4-session` |
| `@美术设计` | ✅ 通过 | 确认剪映交互对齐完整（连续预览 / Cancel 零落盘不破 Redo / Apply 1 步 Undo）、`U8b-wire` 独立后续切片不与 M5 冲突；赞同拆开并列报告两行 `B-4-session` |

### 四方共识口径（已冻结于 U8b 实现与基准报告）
1. 保持官方 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 的 `runB4` 原样不动；
2. 基准报告并列三行：官方 `runB4`、`B-4-session (preview×50 + cancel)`（纯会话撤销路径）、`B-4-session (preview×50 + 1× materialize + cancel)`（含一次全量校验物化），绝不宣称官方 B-4 已达标，绝不宣称真机或六端验收通过；
3. 单步预览即时拒绝 `FIELD_LOCKED` / `MANUAL_FIELD_LOCKED`，音频与字幕全套不变量与逐步 `applyEdit` 100% 一致。
