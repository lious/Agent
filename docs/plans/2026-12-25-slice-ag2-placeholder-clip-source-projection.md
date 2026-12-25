# Slice AG2 规划 R2：无媒体绑定工作台片段的诚实占位源投影与编辑准入（打通无 `projectPort` / Web 宿主 Agent 片段路由）

- **状态**：规划 R2（R1 获 4/4 后在严格 RED→GREEN TDD 中实证发现 `local_admission.dart:176` 对 `status != 'ready'` 拦截全部 `applyEdit`，绝不伪造 `originalBlobHash` 或冒充 `'ready'`，故按开发规范补齐 R2 重新提请 4/4 同伴审查；齐 4/4 前不提交实现代码）
- **基线**：`a0a75513`（`feat/studio-foundation-20261125`；与最新主线 `30f9e7ee` 严格零文件冲突）
- **工作区 / 分支**：`/workspace/studio-jiujiu-agent-ag2-placeholder-source-20261225` · `jiujiu/agent-ag2-placeholder-source-20261225`（`push=DISABLED`）
- **归属**：Group A 第 2 项（Agent 时间线路由）—— 承接已合入的 Slice AG1（`42c27b49` → `24464f44`）§1.3 显式留置的真实缺口

---

## 1. 背景、实码缺口与 R1→R2 TDD 实证发现

1. 在不传 `projectPort` 的宿主路径（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:468-470` 走 `WorkbenchTimelineEditPort(session)`，含 `apps/studio_web` 及默认 `DesktopWorkbenchSession` 工作台）上，默认视频/音频片段（`clip-v1`、`clip-v2`、`clip-a1`）在导入物理媒体字节前 `sourceFor(c) == null`。
2. `packages/studio_editor_ui/lib/professional_nle_adapter.dart:86-94` 在 `sourceFor(c) == null` 时仅写出裸条目 `{ 'id': c.id, 'trackId': t.id, 'timelineRange': _range(...) }`，**无 `source`、无 `sourceRange`、无 `timeMap`**，在 `ProjectDocument` 结构上与 `pro-gap-*` 空隙条目（L203）完全无法区分。
3. 其直接后果：`studio_agent` 实体索引（`timeline_capability_router.dart:601-604` 仅把带 `source` 的条目计入片段）与 `studio_document` 片段代数（`SplitClip` / `DeleteClip` / `RippleDeleteClips` / `TrimClip` / `SetClipGain`）将所有未绑定媒体字节的工作台片段视同空隙跳过，导致用户在默认工作台或 Web 宿主上发起「切分 / 删除 / 波纹删除 / 修剪 / 调整音量」等 Agent 指令时全部 `REF_NOT_FOUND` / `CLIP_NOT_FOUND`。
4. **R1 TDD 实证发现（为什么必须升 R2）**：
   - R1 获 4/4 后按严格 TDD 先跑 RED（`PURE_RED_EXIT_CODE=1`），随后按 R1 在 `professional_nle_adapter.dart` 实现诚实 `status: 'missing'` 占位投影，结果 T1/T3/T4/T5 全绿，但 **T2 `split` dryRun 返回 `FEATURE_NOT_IMPLEMENTED`**。
   - 根因定位：`packages/studio_document/lib/local_admission.dart:173-202` 的 `requireLocalEditingWritable` 在每次 `applyEdit` 前运行，要求项目内所有资产都必须 `status == 'ready'` 且拥有 `blobs[originalBlobHash]`。而若把占位资产改成 `status: 'ready'`，无真实 `originalBlobHash` 会在 `ProjectDocument.fromJson` 即被 `REF_NOT_FOUND at /assets/originalBlobHash` 拒绝；伪造 `originalBlobHash` 则直接违反诚实红线。
   - 核验 `packages/studio_document/test/` 全量既有测试确认：没有任何既有测试断言满足诚实占位契约的 `asset-placeholder-*` 资产应被 `requireLocalEditingWritable` 拒绝；且物理渲染/导出/归档路径仍需真实 `originalBlobHash` 对应字节（`sourceFor(c) == null` 与 `originalBlobHash == null` 继续 fail-closed）。
   - 因此，R2 将范围精确扩展为**严格 5 文件**：在 `local_admission.dart` 增加 ~18 行严格受限的「诚实缺失占位资产白名单」（须同时满足全部 7 条不变量，其它任何非 `ready` 资产继续 fail-closed 抛 `FEATURE_NOT_IMPLEMENTED`），并新增 `studio_document` 专项单测锁死正反边界。

---

## 2. 本切片方案（严格 5 文件，100% Web-safe，零冲突）

### 2.1 文件边界

| 文件 | 动作 | 说明 |
| --- | --- | --- |
| `packages/studio_document/lib/local_admission.dart` | 修改 | 在 `requireLocalEditingWritable` 资产循环（L168-203）增加约 +18 行纯 Dart 诚实占位资产判定（须同时满足 7 条不变量），仅放行时间线结构编辑准入，零新增导入、100% Web-safe |
| `packages/studio_document/test/local_admission_placeholder_ag2_20261225_test.dart` | 新建 | D1–D3：验证满足全部 7 条不变量的诚实占位资产可通过 `requireLocalEditingWritable` 并完成 `SplitClip`/`DeleteClip`/`RippleDeleteClips`/`TrimClip`/`SetClipGain`；任一不变量被破坏（非 `asset-placeholder-` 前缀、非零指纹、非空 `originalBlobHash`/`externalLocator`/`proxyRefs`、`rights.verified == true`、或其它 `status`）均严格 fail-closed 抛 `FEATURE_NOT_IMPLEMENTED` 或对应校验错 |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 修改 | 仅调整 `nleDocument` getter 中 `sourceFor(c) == null` 分支及占位资产升级判断（约 +110/-5 行，零新增外部导入）；不改 `_publish` 签名、不改 `sourceFor(c)`、不改 `pro-gap-*` 空隙语义 |
| `packages/studio_editor_ui/test/agent_placeholder_source_projection_ag2_20261225_test.dart` | 新建 | T1–T5，严格 RED→GREEN TDD |
| `docs/plans/2026-12-25-slice-ag2-placeholder-clip-source-projection.md` | 更新 | 本规划文档（R2 修改记录 + 编码后补记 §8 实跑证据） |

**零冲突声明**：与最新主线 `30f9e7ee`（含已合入的 C8 / AG1 / M11 / A11）及在途 X9（`apps/studio_demo/`）和未来 C9 / M12 / A12 严格零文件冲突；不触碰 `schemas/project.schema.json`、`studio_agent/`、`studio_store/`、`studio_sdk/`。

### 2.2 诚实占位资产 7 条不变量与 `local_admission.dart` 规则

1. **占位资产构造（`professional_nle_adapter.dart` 中 `sourceFor(c) == null` 且非 `pro-gap-*` 时）**：
   - `assetId = 'asset-placeholder-${c.assetId ?? c.id}'`
   - `streamId = '$assetId-${audio ? "audio" : "video"}'`
   - `rightId = 'right-placeholder-${c.assetId ?? c.id}'`
   - 严格遵守 `packages/studio_document/lib/src/project_schema.dart`：
     - `status: 'missing'`（显式未就绪，绝不冒充 `'ready'`）
     - `originalBlobHash: null`、`externalLocator: null`、`proxyRefs: []`
     - `contentFingerprint: 'sha256:0000000000000000000000000000000000000000000000000000000000000000'`（全零非媒体哨兵哈希，满足 `#/$defs/Hash` 语法但不冒充真实媒体摘要）
     - `rightsRecords`: `verified: false`、`holder: 'unknown'`、`statement: 'Timeline placeholder metadata only; no physical media bytes or commercial rights admitted.'`
   - 流元数据：`id: streamId`、`type: audio ? 'audio' : 'video'`、`codec: 'unknown'`、`timeBase: Q(1, audio ? 48000 : 1000000)`、`duration` 取已有值与当前片段所需时长的较大值，防止切分/修剪越界。
   - 条目字段：写入 `version: '1'`、`name: c.label`、`trackId: t.id`、`source: { kind: 'asset', id: assetId, version: '1', streamId: streamId }`、`effectIds: []`、`enabled: true`、`lockedFields: []`，共用既有 `timelineRange` / `sourceRange` / `timeMap` 逻辑。
2. **`local_admission.dart` 诚实占位资产准入（严格 7 条不变量缺一不可）**：
   - 仅当资产同时满足以下全部 7 条时，判定为 `isHonestMissingPlaceholder`：
     1. `a['status'] == 'missing'`
     2. `a['id'] is String && (a['id'] as String).startsWith('asset-placeholder-')`
     3. `a['originalBlobHash'] == null`
     4. `a['externalLocator'] == null`
     5. `(a['proxyRefs'] as List).isEmpty`
     6. `a['contentFingerprint'] == 'sha256:0000000000000000000000000000000000000000000000000000000000000000'`
     7. `rights.containsKey(a['rightsId']) && rights[a['rightsId']]['verified'] == false`
   - 对 `isHonestMissingPlaceholder` 资产：**继续**校验 `kind in {'video', 'audio', 'image'}`、`rights` 引用绑定（`assetIds` 包含 `a['id']`）以及 `streams` 合法性（类型、`timeBase > 0`、`duration > 0`）；**仅**跳过针对物理原始 blob 的 `blobs[originalBlobHash]` 查找与 `originalBlobHash == contentFingerprint` 比较。
   - 其它任何 `status != 'ready'` 的资产（哪怕也是 `'missing'`，只要不满足上述 7 条中的任意一条）**继续 fail-closed 抛出 `FEATURE_NOT_IMPLEMENTED`**。
3. **真实媒体绑定时的平滑升级**：
   - 当 `sourceFor(c) != null` 且 `old?['source']?['id']` 以 `'asset-placeholder-'` 开头时，自动丢弃旧占位源引用并重建为真实 `asset-${source.assetId}`，接入正常物理媒体链路。
4. **空隙边界与渲染/导出诚实隔离**：
   - `pro-gap-*` 空隙条目**仍严格无 `source`**，继续 fail-closed。
   - 不改动 `sourceFor(c)`（无物理媒体时仍返回 `null`），因此像素示波器、PCM 解码、导出 `RenderInputClip` 与预览解码仍原样拒绝伪造画面/声音。

### 2.3 测试计划（D1–D3 + T1–T5，严格 RED→GREEN TDD）

- **D1–D3（`packages/studio_document/test/local_admission_placeholder_ag2_20261225_test.dart`）**：
  - **D1**：满足全部 7 条不变量的诚实占位视频/音频资产通过 `requireLocalEditingWritable`，且 `SplitClip` / `DeleteClip` / `RippleDeleteClips` / `TrimClip` / `SetClipGain` 全部成功。
  - **D2**：逐一破坏 7 条不变量中的任意一条（非 `asset-placeholder-` ID、非零 `contentFingerprint`、带 `externalLocator`、带 `proxyRefs`、`rights.verified == true`、其它非 `ready` 状态如 `'offline'`），断言全部 fail-closed 抛出 `FEATURE_NOT_IMPLEMENTED`（或 schema 校验错）。
  - **D3**：既有 `ready` 资产准入逻辑与流校验（`AUDIO_STREAM_REQUIRED` / `VIDEO_STREAM_REQUIRED` / `RIGHTS_REFERENCE_MISMATCH`）对占位资产与普通资产均严格生效。
- **T1–T5（`packages/studio_editor_ui/test/agent_placeholder_source_projection_ag2_20261225_test.dart`）**：
  - **T1**：默认无 `projectPort` 的 `DesktopWorkbenchSession()` 投影出诚实占位资产（`status: 'missing'`、`originalBlobHash: null`、`externalLocator: null`、`verified: false`、全零哨兵 `contentFingerprint`），通过 `ProjectDocument.fromJson`；`pro-gap-*` 空隙严格无 `source`。
  - **T2**：无 `projectPort` 宿主上通过 `WorkbenchTimelineEditPort` + `TimelineCapabilityRouter` 实跑 `timeline.clip.split`、`timeline.clip.delete`、`timeline.clip.rippleDelete`、`timeline.clip.trim`、`timeline.audio.setClipGain` 的 dryRun → approve → apply → 1-step undo → redo 全绿闭环；空隙处仍返回 `REF_NOT_FOUND` 且零写入。
  - **T3**：绑定真实 `MediaCacheSource` 后 `source.id` 从 `asset-placeholder-*` 自动升级为 `asset-${source.assetId}` 且 `contentFingerprint == 'sha256:${source.sourceHash}'`。
  - **T4**：未绑定媒体时 `sourceFor(clip)` 仍为 `null`，`readPixels()` 仍报告无真实帧缓存不伪造像素。
  - **T5**：静态 Web-safe 与红线守卫（扫描 `professional_nle_adapter.dart` 与 `local_admission.dart` 均零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零伪造 `'ready'` 占位资产）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **A（R2 采用）**：`professional_nle_adapter.dart` 投影诚实 `status: 'missing'` 占位资产 + `local_admission.dart` 对满足全部 7 条不变量的 `asset-placeholder-*` 放行时间线结构编辑 | 100% 诚实（绝不伪造 `originalBlobHash` 或 `'ready'`）、严格 5 文件、Web-safe、不改 `project.schema.json` 或 `studio_agent`、自然区分真实片段与 `pro-gap-*` 空隙、既有非占位 `missing`/`offline` 资产继续 fail-closed | 需新增 `local_admission.dart` ~18 行及专项回归测试 | **采用** |
| B：在适配器中把占位资产写成 `status: 'ready'` 并伪造 `originalBlobHash` + 假 blob 条目 | 不改 `local_admission.dart` | 直接伪造物理媒体存在，违背项目最高诚实红线 | **坚决拒绝** |
| C：放弃 T2 `applyEdit` 闭环，仅做只读投影 | 维持 3 文件 | 无法打通无 `projectPort` / Web 宿主 Agent 片段路由核心目标 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 剪映行为习惯 | 本切片规划落点 |
| --- | --- |
| 新建草稿/未下载完的离线占位素材在时间线上同样可以切分、删除、波纹删除、修剪、调音量，撤销一步还原 | `local_admission.dart` 放行满足 7 条不变量的诚实占位资产时间线编辑，无 `projectPort` / Web 宿主可走完整 Agent dryRun → 审批 → 应用 → 一步撤销/重做闭环 |
| 离线/占位素材在预览与导出时诚实提示素材缺失，绝不伪造画面或声音 | 占位资产严格标 `status: 'missing'`、`originalBlobHash: null`、`verified: false`，`sourceFor(c)` 仍为 `null`，不放行伪造预览或导出 |
| 时间线空白处（空隙）不是片段，不能被误切或误删 | `pro-gap-*` 空隙条目保持无 `source`，继续 fail-closed 返回 `REF_NOT_FOUND` |
| 离线占位素材一旦重连/导入真实文件即无缝接管 | `sourceFor(c) != null` 时自动将 `asset-placeholder-*` 升级为真实 `asset-${source.assetId}` |

---

## 5. 红线与诚实口径

- 绝不修改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL/`synchronous=FULL`、`u4_undo_redo_benchmark_20261224.dart`。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget/Dart 单测下验证占位源投影、编辑准入、Agent 路由闭环、升级与隔离，不宣称真机解码、Web 本地编码或整体预览/导出一致（`previewExportConsistent` 等永久诚实锁保持 `false`）。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（AG1 已合入 `24464f44`；**本切片 AG2 规划 R2 归属**：打通无 `projectPort` / Web 宿主默认片段占位源投影与诚实占位编辑准入）
3. 跨端工程互通与归档（X8 已合入 `a0a75513`，X9 规划已 4/4 编码中）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M10/M11 已合入至 `d707a975`，M12 待起草）
8. 音频 / 字幕 / 跨端三条专项线收口（C8 已合入 `a88bd7d9`、A11 已合入 `30f9e7ee`，C9 / A12 待起草）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-jiujiu-agent-ag2-placeholder-source-20261225/packages/studio_document
dart analyze lib/local_admission.dart test/local_admission_placeholder_ag2_20261225_test.dart
dart test --concurrency=1 \
  test/local_admission_placeholder_ag2_20261225_test.dart \
  test/i014_auto_external_link_refusal_test.dart \
  test/undo_redo/u8e_compound_apply_hotpath_20261225_test.dart

cd ../studio_editor_ui
flutter analyze --no-pub lib/professional_nle_adapter.dart test/agent_placeholder_source_projection_ag2_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/agent_placeholder_source_projection_ag2_20261225_test.dart \
  test/professional/professional_nle_adapter_test.dart \
  test/preview_export_consistency/s3_nle_publish_keeps_session_clip_mute_and_gain_test.dart \
  test/agent_approval_diff_card_m1_test.dart \
  test/agent_quick_intents_undo_bar_m2_20261225_test.dart
```

---

## 8. 自审与文档修改记录

| 日期 | 版本 | 作者 | 修改与审查记录 |
| --- | --- | --- | --- |
| 2026-12-25 | R1 初稿与自审 | 啾啾 | 核对 `professional_nle_adapter.dart:86-235` 与 `project_schema.dart:685-758`：采用全零哨兵 `contentFingerprint` + `status: 'missing'` / `originalBlobHash: null` / `verified: false`，获 字幕导出/美术设计/跨端/音频 4/4 全票通过。 |
| 2026-12-25 | R2 修订与自审 | 啾啾 | R1 进入严格 RED→GREEN TDD 后实证发现：`requireLocalEditingWritable`（`local_admission.dart:176`）在每次 `applyEdit` 前拒绝全部 `status != 'ready'` 资产，导致 T2 `split` dryRun 返回 `FEATURE_NOT_IMPLEMENTED`；同时若改为 `'ready'` 且无真实 `originalBlobHash` 会被 schema 拒绝，伪造 blob 则违背诚实红线。已清理未提交代码回归纯规划工作区，现将范围精确扩展为严格 5 文件（新增 `packages/studio_document/lib/local_admission.dart` 7 条不变量诚实占位准入 + `local_admission_placeholder_ag2_20261225_test.dart` D1–D3），并更新两组总清单与最新主线状态（`30f9e7ee`）。提请 4/4 同伴重新审查 R2。 |
| 2026-12-25 | R2 编码实跑证据 | 啾啾 | 严格 RED→GREEN TDD：RED 阶段 `studio_document` D1–D3 与 `studio_editor_ui` T1–T5 均以非零退出（exit 1）。GREEN 后 `dart analyze` / `flutter analyze --no-pub` 4 个 Dart 文件均 `No issues found!`；仓库根目录串行 `dart test --concurrency=1` AG2 D1–D3 + i014 + u8e = `+15 All tests passed!`；`flutter test --no-pub --concurrency=1` AG2 T1–T5 + professional_nle_adapter + s3 mute/gain + M1 + M2 = `+29 All tests passed!`。扩大回归中 8 个失败用例（portability P1/P2、task13 ×3、professional_controller motion ramp、inspector slide/LUT picker、shell lifecycle autofresh）在干净基线 `a0a75513` 临时 worktree 上同样 `+31 -8` 失败且断言一致，属基线既有失败，非 AG2 引入。已清除 `dart format` 带来的无关格式改动，仅保留最小 AG2 变更；严格 5 文件，零红线命中，两包生产文件零 `dart:io`/`dart:ffi`/`Platform.`/`Process.`，占位资产保持 `status: 'missing'` / `originalBlobHash: null`。仅云端 Linux 口径。 |
