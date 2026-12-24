# Slice U7 规划：studio_document 热路径解码与复合编辑延迟优化（方案 A）

- 日期：2026-12-25（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 分支：`jiujiu/undo-redo-u7-doc-hotpath-20261225`（基线 `999081d1`，`origin` push = `DISABLED`）
- 前置：Slice U6（`1f2bb1c9`，SQLite 存储层延迟优化，已 4/4 合入主线 `999081d1`）

## 1. 背景与根因

Slice U6 已消除 `packages/studio_store/lib/` 内的重复整包解码，将 B-1 / B-2 undo/redo p95 约减半，但 B-1～B-4 仍未达到剪映式即时撤销目标（B-1/B-2 ≤ 50 ms、B-3 Apply ≤ 80 ms、B-4 Cancel ≤ 10 ms）。U6 基准报告（`docs/studio/undo-redo/benchmark-u6-20261225.md` §5）已定位剩余主瓶颈在 `packages/studio_document/lib/`：

1. `ProjectDocument` 每次访问 `projectId` / `title` / `revision` / `namespace` / `hash` / `toJson()` 均对 `_canonical` 重新执行整包 `jsonDecode`；`hash` 甚至额外对解码结果重新做 `canonicalizeUtf8`。
2. `ProjectDocument.fromJson` 每次构造都实例化 `DocumentValidator()`，重复 `jsonDecode(projectSchemaJson)`（3893 行 schema），并在 `_check` 中对每个字符串字段现场编译 `RegExp`、对每个原始类型 `enum`/`const` 调 `canonicalize`、对每个 JSON 节点分配新的 `List<ValidationIssue>`。
3. `requireLocalEditingWritable` 与 `documentContentHashWithoutClocks` 每次调用都先深拷贝整份 `toJson()`，且对同一不可变 `ProjectDocument` 实例重复校验。
4. `CompoundEditOperation`（`_applyCompoundEdit`）在 50 步复合编辑中对每个中间步都执行一次完整的 `requireLocalEditingWritable` + `canonicalize` + `jsonDecode` + `DocumentValidator.validate`。

## 2. 方案 A（严格限定在 `packages/studio_document/lib/`）

1. **`ProjectDocument` 惰性不可变解析缓存**：
   - 在 `ProjectDocument` 内部私有持有已校验的脱附 `_decoded` 树与惰性缓存字段（`_projectId` / `_title` / `_revision` / `_namespace` / `_hash` / `_localWritableVerified`）；
   - `toJson()` 必须继续返回完全隔离的深拷贝（`_deepCopyMap`），调用方修改返回 Map 或嵌套 List/Map 绝不污染 `ProjectDocument`；
   - `hash` 直接对 `utf8.encode(_canonical)` 求 SHA-256 并缓存，与 `contentHash(toJson())` 逐字节等价；
   - `fromJson` 快速 UTF-8 长度边界检查，复用已校验的 `copy` 作为 `_decoded`。
2. **`DocumentValidator` 等价零放宽加速**：
   - 静态缓存一次解码后的 `_sharedSchema` / `_sharedDefs` 与单体实例；
   - 静态缓存编译后的 `RegExp`（`_regexCache`、`_u64Pattern`、`_dateTimeTzPattern`）；
   - 原始类型 `const`/`enum` 直接 `==` 比较，仅 `Map`/`List` 回退 `canonicalize`；
   - `_checkInto` 复用单个 `List<ValidationIssue>` 累加器，避免全树每节点分配列表；`minLength`/`maxLength` 存在时才计算 `v.runes.length`；合并 `checkTimes` 与 `checkU64` 为单趟遍历，避免对已是 `Map<String, dynamic>` 的 `Q` 做多余 `Map.from`。
3. **`applyEdit` / `CompoundEditOperation` 与 `requireLocalEditingWritable` 热路径优化**：
   - 包内私有只读视图供 `requireLocalEditingWritable`、`documentContentHashWithoutClocks` 直接只读访问，消除多余整包深拷贝，并在不可变 `ProjectDocument` 上缓存已通过的 `requireLocalEditingWritable` 标记；
   - `_applyCompoundEdit` 在包内私有批处理上下文中顺序执行子操作并复用脱附状态，异常时立即退出批处理并原子回滚（错误码不变），批尾统一执行一次完整的 `ProjectDocument.fromJson`（含 `bounded` + `canonicalize` + 全量 `DocumentValidator.validate`）再做去时钟内容哈希判等。

## 3. 文件边界（严守）

仅修改 / 新增：
- `packages/studio_document/lib/`（`studio_document.dart`、`validator.dart`、`project_semantics.dart`、`local_admission.dart`、`edit_algebra.dart`、`compound_edit.dart`、`src/document_internal.dart`）
- `packages/studio_document/test/undo_redo/u7_document_hotpath_latency_20261225_test.dart`
- `docs/plans/2026-12-25-slice-u7-document-hotpath-latency.md`
- `docs/studio/undo-redo/benchmark-u7-20261225.md`

绝不触碰 `packages/studio_store/`、`packages/studio_editor_ui/`、`schemas/project.schema.json`、冻结测试、`LICENSE.core`、`docs/implementation/` 或共享检出目录。

## 4. R1 4/4 审查与修改记录表

| 轮次 | 审查方 | 结论 | 审查意见与非阻塞提醒 | 落入情况 |
| --- | --- | --- | --- | --- |
| 规划 R1 | 字幕导出 | 通过 ✅ | 与 Slice C3 / M4 零冲突；守住 `toJson()` 外部隔离副本、canonical JSON 逐字节一致、不放宽校验与 81/81 往返哈希不变。**非阻塞提醒**：回归 `packages/studio_document/test/` 下的字幕样式、动效与 ASR 手改保护（`MANUAL_FIELD_LOCKED` / `FIELD_LOCKED`）用例，确保 fail-closed 不变量完全一致。 | 已落入：U7 专属测试覆盖 `MANUAL_FIELD_LOCKED` / `FIELD_LOCKED` / `SetCaptionStyle` / `SetCaptionMotion`，并跑 `packages/studio_document/test/` 全量套件 |
| 规划 R1 | 跨端 | 通过 ✅ | 与 M4 / C3 / 跨端/XD10 零冲突；坚守不可变文档隔离、异常原子回滚、错误码、canonical JSON 逐字节一致与 81/81 往返哈希不变。 | 已落入：U7 测试 + `studio_store/test/undo_redo/` 49/49（`U4_C1_VERIFIED=81/81`） |
| 规划 R1 | 音频 | 通过 ✅ | 与 M4 / C3 零冲突。**非阻塞提醒**：守住音频相关代数语义不变：A6 使用的 `CompoundEditOperation` 批尾校验与原子回滚、I-009 音量关键帧与 `SetAudioTrackState` / `SetMasterAudio` 错误码、视频/字幕轨静音独奏 `FEATURE_NOT_IMPLEMENTED` 准入拒绝，以及 `syncLock` 不变量。 | 已落入：U7 专属测试显式覆盖上述全部音频与 `syncLock` 不变量，并跑全量 `studio_document/test/` |
| 规划 R1 | 美术设计 | 通过 ✅ | 方案 A 仅改 `packages/studio_document/lib/` 与 U7 测试/基准，与 M4 / C3 零冲突，守住 `toJson()` 隔离副本、异常回滚、canonical JSON 逐字节一致与 81/81 往返哈希不变。 | 已落入 |

## 5. 编码、验证与基准记录（2026-12-25，啾啾）

| 步骤 | 结果 |
| --- | --- |
| RED | 优化前 `u7_document_hotpath_latency_20261225_test.dart`：5 条行为不变量测试通过，3 条热路径静态守卫失败（RED 确认） |
| GREEN | 新增包内私有 `src/document_internal.dart`；优化 `studio_document.dart`（惰性解析/哈希缓存 + `deepCopyJsonMap` 隔离）、`validator.dart` + `project_semantics.dart`（预编译 `_CompiledSchema` + fail-fast `_matches` + 零分配 `pathStack` + `_regexCache`）、`local_admission.dart`（只读视图 + 不可变校验缓存）、`compound_edit.dart` + `edit_algebra.dart`（`runCompoundBatch` 批尾统一校验）；U7 测试 **8/8 通过** |
| 静态检查 | `dart analyze` 全部 8 个修改/新增文件：**`No issues found!`**（顺手清理了改动文件内 6 处既有 `unnecessary_cast` 告警） |
| 回归测试 | `packages/studio_store/test/undo_redo/`：**49/49 通过**（`U4_C1_VERIFIED=81/81`，`user_version=9`）；`packages/studio_document/test/` 全量：**3561/3564 通过**（仅 `s1_offline_program_frame_export_test.dart` 3 条既有用例因独立克隆缺原生 YUV420 转换器报 `S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE`，与 U7 无关） |
| 基准（n=50） | 详见 `docs/studio/undo-redo/benchmark-u7-20261225.md`（云端 Linux CPU 口径）。B-1 edit/undo/redo p95 `224.9→109.255` / `233.6→144.939` / `229.4→163.59` ms；B-2 edit/undo/redo p95 `325.5→246.044` / `485.8→279.46` / `511.3→288.478` ms；B-3 Apply p95 `1120.4→219.254` ms（-80.4%）；B-4 Cancel p95 `1115.4→506.52` ms（-54.6%）。**四项均仍高于初始阈值，如实披露。** |
