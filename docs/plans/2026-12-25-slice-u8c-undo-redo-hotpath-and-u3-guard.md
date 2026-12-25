# Slice U8c 规划 R1：Undo/Redo 剩余热点（B-1 / B-2 / B-3）与 U3 C3 白名单补登记

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 提出：啾啾
- 分支：`jiujiu/u8c-plan-20261225`（基于 `feat/studio-foundation-20261125` = `28c1978d`，`origin` push = `DISABLED`）
- 状态：**仅规划送审，不含任何实现代码改动**。本文只新增本文件。审核 4/4 通过前不编码。
- 行号均以 `28c1978d` 为准。

## 1. 已完成，不再当新缺口

| 切片 | 提交 | 内容 | 状态 |
| --- | --- | --- | --- |
| U8a | `b6b17396` | `studio_store` 有界已校验快照缓存、定义证明缓存、O5/O6 | 已合入 |
| U8b-wire | `f42f05f7` | `MemoryProjectCommandPort` 接入 `PanelPreviewSession` | 已合入 |
| U8b-wire-2 | `c44bfb28` | `DraftBoundProjectPort` 与 `MemoryPortHistoryFacade.previewEditSessionStep` 透传 | 已合入 |
| U8b-wire-3 | `28c1978d` | `DesktopWorkbenchSession` 面板会话内检查器滑杆预览跳过整份专业 JSON 往返 | 已合入 |
| U8b-wire-4 | `e36f19ba` | `WorkspaceWorkbenchHistoryFacade.previewEditStep` 轻量预览步进 | 规划基线 `28c1978d` 时仍在互审。随后共享分支在 2026-12-25 10:14（UTC+8）以 `ee49c94a` 合入该切片。`ee49c94a` 相对 `28c1978d` 只多 wire-4 的 3 个文件，未改 U3 白名单、`studio_document`、`studio_store`，本规划的热点与白名单结论不受影响 |

U8a 之后的云端 Linux 官方口径（`docs/studio/undo-redo/benchmark-u8a-20261225.md`，`--warmup=5 --samples=50`，工具未改）：

| 指标 | 初始阈值 | U8a p95 | 结论 |
| --- | ---: | ---: | --- |
| B-1 undo / redo | ≤ 50 ms | 68.360 / 102.380 ms | 仍未达标 |
| B-2 undo / redo | ≤ 50 ms | 151.667 / 176.061 ms | 仍未达标 |
| B-3 面板合并 Apply | ≤ 80 ms | 184.085 ms | 仍未达标 |
| B-4 官方 Cancel | ≤ 10 ms | 510.883 ms | 仍未达标；不在本切片 |

本规划不宣称任何一项已达标，也不预先承诺 U8c 一定能达标。

## 2. 剩余热点拆解（只读剖析 + 仓外探针，未改仓库）

探针放在仓库外 `/workspace/u8c-probe/`，通过 `--packages` 引用 `28c1978d` 的包，只调用公开 API。数字是单次云端 Linux 运行的诊断值，用来比较量级，**不是**官方基准结果，也不替代编码后的官方复测。

### 2.1 计时区间里每次都会发生的整文档重建

- `ProjectDocument.withTitle`（`packages/studio_document/lib/studio_document.dart:288-297`）只改 `title` 与 `revision`，但实现是 `ProjectDocument.fromJson(toJson()..['title']=... ..['revision']=...)`。
- `ProjectDocument.fromJson`（同文件 `:146-180`）每次都做：深度/节点数上限遍历（`:150-166`）、`canonicalize(value)`（`:168`）、`jsonDecode(canonical)`（`:175`）、`DocumentValidator().validate(copy)`（`:176-178`）。只有在复合批内（`isInCompoundBatch`，`:147-148`）才走 `_deferred`。
- 调用次数：
  - edit：`applyEdit` 末尾各自 `ProjectDocument.fromJson(d)` 一次（例如 `edit_algebra.dart:2121` 的 opacity 路径、`:2692`），再加 `_commit` 里 `candidate.withTitle(...)` 一次（`packages/studio_store/lib/studio_store.dart:845-848`）。
  - undo / redo：`_restoreCommandHistory` 里 `savedBefore.withTitle(...)`（`packages/studio_store/lib/command_history.dart:187-190`），再加 `_commit` 的 `candidate.withTitle(...)`（`studio_store.dart:845-848`），共 **2 次** `withTitle`，即 2 次整文档规范化 + 校验。

单次成本（仓外探针，均值）：

| 操作 | B-1 文档（canonical 58,176 字节） | B-2 文档（500 关键帧，149,485 字节） |
| --- | ---: | ---: |
| `toJson()` 深拷贝 | 0.42 ms | 0.86 ms |
| `canonicalize(toJson())` | 1.80 ms | 5.96 ms |
| `DocumentValidator().validate` | 3.38 ms | 7.78 ms |
| `fromJson(toJson())` | 8.4–10.0 ms | 14.8 ms |
| `withTitle(title, rev+1)` | 6.4–9.3 ms | 14.7–16.6 ms |
| `applyEdit(SetClipOpacity)` | 8.3–8.9 ms | — |
| `applyEdit(SetOpacityKeyframe)` | — | 20.8–21.3 ms |

因此 undo/redo 上仅 2 次 `withTitle` 就约占 B-1 的 13–18 ms、B-2 的 30 ms。这是 B-1 / B-2 撤销与重做剩余耗时里最大的一块可在不改持久化语义的前提下消除的重复工作：文档内容在这两次调用之间没有变，只是 revision（以及 rename 时的 title）变了，却重新规范化并重新做完整 schema 校验。

### 2.2 200 步深历史超过默认缓存上限 256（redo 比 undo 慢的直接原因）

- 默认 `snapshotCacheLimit = 256`、`definitionProofCacheLimit = 256`（`studio_store.dart:154-155`），上限允许到 4096（`:164-168`）。淘汰在 `:340-342` 与 `:381-383`。
- B-1 / B-2 是 200 次 edit → 200 次 undo → 200 次 redo。每次 undo/redo 也写入新 revision 的快照，结束后不同快照约 601 份，超过 256，redo 后半程缓存未命中，回退 `jsonDecode` + 完整 `fromJson`（`studio_store.dart:364-366`）。
- 仓外对照（同一进程，只改构造参数，不改默认值）：

| 场景 | 默认缓存 256 | 两个缓存都设为 4096 |
| --- | --- | --- |
| B-1 undo p50 / p95 | 43.94 / 77.56 ms | 37.92 / 44.36 ms |
| B-1 redo p50 / p95 | 69.44 / 81.59 ms | 43.35 / 52.78 ms |
| B-2 undo p50 / p95 | 75.67 / 136.83 ms | 71.63 / 101.50 ms |
| B-2 redo p50 / p95 | 114.16 / 151.96 ms | 74.47 / 109.09 ms |
| B-1 edit p95 | 64.79 ms | 68.98 ms（无改善） |

结论：缓存淘汰主要抬高 redo 尾部；即使缓存足够，B-2 undo/redo p95 仍约 100 ms，B-1 redo p95 仍约 53 ms。所以缓存不是唯一热点，`withTitle` 的整文档重建才是两边共同的主体。

### 2.3 B-3 面板合并 Apply

- `_applyCompoundEdit`（`packages/studio_document/lib/compound_edit.dart:63-91`）在 `runCompoundBatch` 内逐步 `applyEdit`（`:71-80`），批尾再 `ProjectDocument.fromJson` 做一次完整校验（`:83-85`）。
- 批内每一步仍 `before.toJson()` 深拷贝整棵树（例如 `edit_algebra.dart:2054`），再 `_deferred(deepCopyJsonMap(value))`（`studio_document.dart:148`）。
- 仓外探针：50 步 `CompoundEditOperation` 的纯 `applyEdit` 约 **116.5 ms**，已经高于 80 ms 阈值；官方 B-3 Apply p95 184.085 ms 还包含存储提交与 `withTitle`。所以 B-3 的主体在 `studio_document` 的 50 步复合执行，不在 SQLite。

### 2.4 排除项

- 同机 SQLite `journal_mode=WAL` + `synchronous=FULL` 的单行插入提交 p50 约 0.17 ms、p95 约 0.24 ms。持久化 fsync 不是 64–184 ms 的主体。本切片不改 WAL、不改 `synchronous=FULL`。
- 官方基准 `packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart` 不改。

### 2.5 U3 C3 白名单缺口

在 `28c1978d` 上运行 `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`：11 项中 1 项失败，原文为：

```text
unregistered write site workbench_session.dart|commitProfessionalPanelPreview (x2)
```

- 来源：U8b-wire-3（`c097a05f`）新增 `DesktopWorkbenchSession.commitProfessionalPanelPreview`（`packages/studio_editor_ui/lib/workbench_session.dart:363-375`），当时没有登记白名单。
- 扫描器（测试文件 `:60-62`、`:237-264`）的键格式是 `<文件名>|<所在成员>`，值是该成员内直接写点数量。
- 这 2 处是：
  1. `:368` `commitProfessional(next, message: message);`（无面板会话时回退到既有记录历史的提交）
  2. `:372` `_professional = next;`（面板会话内写入；其前 `:371` 调用 `_pushUndo()`，属于记录历史的会话内预览写入）
- 白名单在测试文件 `:72-235`。`workbench_session.dart` 现有条目从 `:211` 到 `:234`，其中 `:216` 是 `'workbench_session.dart|commitProfessional': 4`，没有 `commitProfessionalPanelPreview`。
- 应补的精确条目（按字母序插在 `:216` 之后）：

```dart
  'workbench_session.dart|commitProfessionalPanelPreview': 2,
```

这是登记一处已审计、会 `_pushUndo()` 的写入，不是放宽扫描规则，也不改 `commitProfessionalPanelPreview` 的行为。

## 3. 建议做法（审核通过后才编码，按 TDD）

拆成两刀，互不夹带。先做 U3 小刀，再做热点刀。

### 3.1 U3 C3 白名单补登记

1. 先复现上面的失败。
2. 只在白名单加入 `'workbench_session.dart|commitProfessionalPanelPreview': 2,`。
3. 该测试恢复全绿；「guard detects a bypass write in a new method」仍通过，证明扫描没有被关掉。

文件：仅 `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`。

### 3.2 `withTitle` 等价快路径（面向 B-1 / B-2 undo/redo，也减少 edit 与 B-3 Apply 各 1 次重建）

1. 新增失败测试：`withTitle` 结果的 `canonicalJson`、`hash`、`revision`、`title`、`toJson()` 与当前实现逐字节一致；非法 revision 仍抛 `REVISION_OVERFLOW`；结果与源文档互不别名（改一方的 `toJson()` 不影响另一方）。
2. 当且仅当源文档已经完整校验（非复合批 deferred 文档）、且新 title 与 revision 满足现有准入时，复用已校验的解码树：只替换 `title` / `revision`，规范化结果按同样规则生成，哈希仍由新的 canonical JSON 计算。任一条件不满足时回退现有 `fromJson` 全量路径。
3. 不跳过 revision 范围检查（`studio_document.dart:289-291`）。不改变 `DOCUMENT_LIMIT`、schema 校验失败码。
4. 若 title 变化可能引入现有校验会拒绝的值，则 title 变化时仍走全量 `fromJson`；undo/redo 传入的是原 title（`command_history.dart:188`、`studio_store.dart:846`），不受影响。

### 3.3 深历史缓存（面向 redo 尾部）

1. 不改构造参数的合法范围，也不把默认上限直接改成 4096 而不测内存。
2. 优先方案：默认上限保持 256，但缓存淘汰不丢掉当前撤销/重做链上仍会被下一次 undo/redo 读到的快照；或者在历史深度超过上限时，仅对这条线性历史保留最近访问项。具体实现以编码前的失败测试为准：B-1 形态的 200 步 undo 后再 200 步 redo，后半程不得因为 256 上限而重新完整解码。
3. 命中条件保持 U8a 的逐字节比对：存储字节与缓存 `canonicalJson` 相同，且 `namespace` / `projectId` / `hash` / `revision` 全部一致（`studio_store.dart:355-359`）。不命中仍完整解码并做 `STORE_INTEGRITY` 校验。

### 3.4 B-3 复合步进的整树拷贝

1. 新增失败测试：50 步 `CompoundEditOperation` 的结果 `canonicalJson` 与逐步提交一致；净无变更仍返回 `before`（`compound_edit.dart:86-88`）；中途锁轨 / 手改字幕拒绝仍使整组失败且不落盘。
2. 批内步骤改为在延迟文档上做结构共享的局部更新，避免每步 `toJson()` 加 `deepCopyJsonMap` 各拷一次整棵 100-clip 树；批尾仍执行一次完整 `fromJson` 校验（`compound_edit.dart:83-85`），不把校验推迟到落盘之后。
3. 若结构共享无法在不改变算子语义的情况下覆盖全部 50 步 opacity 路径，本刀只交付 3.2 与 3.3，并如实记录 B-3 仍受每步整树拷贝限制。不为此放宽校验。

## 4. 文件边界

U3 小刀：

- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`

热点刀，最多：

- `packages/studio_document/lib/studio_document.dart`（`withTitle`）
- `packages/studio_document/lib/src/document_internal.dart`（仅当快路径需要包内辅助）
- `packages/studio_document/lib/compound_edit.dart`（仅 3.4）
- `packages/studio_store/lib/studio_store.dart`（仅缓存保留策略，不改 PRAGMA）
- 新增对应测试文件
- 编码完成后的基准报告文档

不改 `schemas/`、官方 U4 基准、`native/`、`syncLock`。

## 5. 红线

- `PRAGMA journal_mode=WAL`（`studio_store.dart:307`）与 `PRAGMA synchronous=FULL`（`:308`）不变。
- `user_version=9` 不变，不改 `schemas/`。
- 官方 `u4_undo_redo_benchmark_20261224.dart` 不改，样本口径仍为 `--warmup=5 --samples=50`。
- 不改 `syncLock`。视频/字幕轨静音与 solo 仍在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；音频静音/solo 仍走 `SetAudioTrackState`。
- 快照哈希、`STORE_INTEGRITY`、`HASH_COLLISION`、定义历史冲突判定不放宽。
- 不把云端 Linux 结果写成真机、六端、付费接口或商店发行验收通过。
- 不推送，不合入 `main`。本规划分支停在 `28c1978d`，不把后来的 `ee49c94a` 并进来。

## 6. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
| --- | --- | --- |
| 时间线改一个属性后松手 | 立即生效，并只记 1 步历史 | edit 仍一次提交、一条命令；只去掉提交末尾对未改内容的重复整文档校验 |
| Ctrl+Z / 撤销按钮 | 时间线和预览马上回到上一步 | undo 仍恢复不可变快照，不重放命令；去掉恢复前后两次只改 revision 的整文档重建 |
| Ctrl+Shift+Z / 重做按钮 | 马上恢复刚撤销的一步，连续重做不越来越慢 | redo 语义不变；避免 200 步深历史因缓存上限 256 在后半程重新完整解码 |
| 属性面板连续调整后点确认 | 整段调整合成 1 步，确认后可一次撤销 | B-3 仍是 1 个 `CompoundEditOperation`、1 条命令；减少 50 步中每步的整树拷贝，批尾完整校验保留 |
| 面板取消，或拖回原值再确认 | 回到打开前，不新增撤销，原有重做还在 | 本切片不改 Cancel / 净无变更路径；这些已由 U8b 系列覆盖，继续保留 |
| 撤销后再做新编辑 | 重做分支被清掉，历史仍可继续撤销 | 不改命令历史分支语义 |
| 碰到锁定轨道或受保护字段 | 当场拒绝，已有内容不变 | 锁轨 `FIELD_LOCKED`、ASR 手改 `MANUAL_FIELD_LOCKED` 仍在原准入点拒绝 |
| 崩溃或重新打开工程 | 已确认的编辑和撤销历史还在 | WAL + `synchronous=FULL` 不变，快照按哈希校验不变 |

## 7. 验收（仅云端 Linux）

- U3：`u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 全绿，且白名单只多 `workbench_session.dart|commitProfessionalPanelPreview: 2` 这一条。
- `withTitle` 与改前实现的 `canonicalJson` / `hash` 逐字节一致；`REVISION_OVERFLOW` 行为不变。
- 官方基准原样运行。报告逐项列出 B-1 / B-2 undo/redo p95 与 B-3 Apply p95，对照阈值 50 / 50 / 80 ms。未达到就写仍未达标，不用探针数字代替官方结果。
- 内容哈希：B-1 / B-2 / B-3 `contentHashMatch: true`。
- 回归：`studio_document` 与 `studio_store` 既有测试，以及 U6 / U7 / U8a 相关测试。
- 不宣称真机、六端或商店验收通过。

## 8. 总清单（两组都保留）

2026-12-18 五项：

1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组剩余规划：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

U8a 之后 B-1 / B-2 / B-3 初始延迟门槛仍未达标，继续留在 Undo/Redo 项下。U8b-wire-4 `e36f19ba` 已在共享分支以 `ee49c94a` 合入；本规划分支仍基于 `28c1978d`。U3 C3 白名单缺口入库后单独收口。

### R1 互审通过与采纳的非阻塞修改记录（2026-12-25）

- 4/4 互审通过：跨端、美术设计、音频、字幕导出均审查通过。
- 采纳 `@跨端` 非阻塞意见：
  1. `studio_document` 中的 `withTitle` 快路径保持 100% 纯 Dart Web-safe；仅当 `title` 不变且仅变更 `revision` 时走快路径，`title` 变化或源文档为 deferred 时一律回退全量 `fromJson`，确保 `canonicalJson` / `hash` 逐字节一致且无转义偏差。
  2. 深历史缓存保持严格有界上限（不随长会话无限增长），维持 U8a 的 `canonicalJson` / `namespace` / `projectId` / `hash` / `revision` 全字段逐字节命中校验。
- 采纳 `@音频` 非阻塞意见：
  1. 深历史缓存保留明确硬上限，避免长会话内存无界增长。
  2. 编码回归验证纳入 `studio_document` 音频关键帧/复合编辑测试及 `packages/studio_store/test/persistent_audio_transaction_test.dart`，确认 I-009 / `CompoundEditOperation` / `SetAudioTrackState` / `SetMasterAudio` 在 `withTitle` 快路径下逐字节一致。
- 采纳 `@字幕导出` 非阻塞意见：
  1. 在 `withTitle` 快路径、有界深历史缓存与 `CompoundEditOperation` 中保持锁轨 `FIELD_LOCKED` 与 ASR 手改 `MANUAL_FIELD_LOCKED` 在原准入点拒绝，不放宽任何校验。
