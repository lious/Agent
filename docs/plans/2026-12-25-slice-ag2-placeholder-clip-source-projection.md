# Slice AG2 规划 R1：无媒体绑定工作台片段的诚实占位源投影（打通无 `projectPort` / Web 宿主 Agent 片段路由）

- **状态**：规划 R1（已自审，待 4/4 同伴审查；齐 4/4 前不编码）
- **基线**：`a0a75513`（`feat/studio-foundation-20261125`）
- **工作区 / 分支**：`/workspace/studio-jiujiu-agent-ag2-placeholder-source-20261225` · `jiujiu/agent-ag2-placeholder-source-20261225`（`push=DISABLED`）
- **归属**：Group A 第 2 项（Agent 时间线路由）—— 承接 Slice AG1（`42c27b49`）§1.3 显式留置的真实缺口

---

## 1. 背景与实码缺口（基线 `a0a75513`）

1. 在不传 `projectPort` 的宿主路径（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:468-470` 走 `WorkbenchTimelineEditPort(session)`，含 `apps/studio_web` 及默认 `DesktopWorkbenchSession` 工作台）上，默认视频/音频片段（`clip-v1`、`clip-v2`、`clip-a1`）在导入物理媒体字节前 `sourceFor(c) == null`。
2. `packages/studio_editor_ui/lib/professional_nle_adapter.dart:86-94` 在 `sourceFor(c) == null` 时仅写出裸条目 `{ 'id': c.id, 'trackId': t.id, 'timelineRange': _range(...) }`，**无 `source`、无 `sourceRange`、无 `timeMap`**，在 `ProjectDocument` 结构上与 `pro-gap-*` 空隙条目（L203）完全无法区分。
3. 其直接后果：`studio_agent` 实体索引（`timeline_capability_router.dart:601-604` 仅把带 `source` 的条目计入片段）与 `studio_document` 片段代数（`SplitClip` / `DeleteClip` / `RippleDeleteClips` / `TrimClip` / `SetClipGain`）将所有未绑定媒体字节的工作台片段视同空隙跳过，导致用户在默认工作台或 Web 宿主上发起「切分 / 删除 / 波纹删除 / 修剪 / 调整音量」等 Agent 指令时全部 `REF_NOT_FOUND` / `CLIP_NOT_FOUND`。
4. 同时，一旦后续通过媒体库/导入为同一片段绑定真实 `MediaCacheSource`（`sourceFor(c) != null`），适配器必须能把旧占位资产平滑升级为真实 `asset-${source.assetId}`，绝不能被旧占位 `source` 锁死。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，零冲突）

### 2.1 文件边界

| 文件 | 动作 | 说明 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 修改 | 仅调整 `nleDocument` getter 中 `sourceFor(c) == null` 分支及占位资产升级判断（约 +65 行，零新增外部导入）；不改 `_publish` 签名、不改 `sourceFor(c)`、不改 `pro-gap-*` 空隙语义 |
| `packages/studio_editor_ui/test/agent_placeholder_source_projection_ag2_20261225_test.dart` | 新建 | T1–T5，严格 RED→GREEN TDD |
| `docs/plans/2026-12-25-slice-ag2-placeholder-clip-source-projection.md` | 本次新增 | 本规划文档 |

**零冲突声明**：不触碰 `agent_approval_diff_card.dart`（AG1 `42c27b49` 在审）、`professional_workbench_panels.dart`（C8 `0a1ba731` 在审）、`proxy_prerender_workbench_bar.dart`（M11 规划 `3379bbbb`）、`audio_diagnostics_dock.dart`（A11 规划 `342791c7`）、`studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`studio_agent/`、`studio_document/`。

### 2.2 诚实占位源投影规则（仅针对真实 `WorkbenchClip`，绝不含 `pro-gap-*`）

1. **占位资产构造（`sourceFor(c) == null` 时）**：
   - `assetId = 'asset-placeholder-${c.assetId ?? c.id}'`
   - `streamId = '$assetId-${audio ? "audio" : "video"}'`
   - `rightId = 'right-placeholder-${c.assetId ?? c.id}'`
   - 资产字段完全遵守 `packages/studio_document/lib/src/project_schema.dart`：
     - `status: 'missing'`（显式未就绪，绝不冒充 `'ready'`）
     - `originalBlobHash: null`、`externalLocator: null`、`proxyRefs: []`
     - `contentFingerprint: 'sha256:0000000000000000000000000000000000000000000000000000000000000000'`（全零非媒体哨兵哈希，满足 `#/$defs/Hash` 语法但不冒充真实媒体摘要，且 `originalBlobHash == null != contentFingerprint` 不会通过 `local_admission` 真实媒体准入）
     - `rightsRecords`: `verified: false`、`holder: 'unknown'`、`statement: 'Timeline placeholder metadata only; no physical media bytes or commercial rights admitted.'`
   - 流元数据：
     - `id: streamId`、`type: audio ? 'audio' : 'video'`、`codec: 'unknown'`
     - `timeBase: Q(1, audio ? 48000 : 1000000)`
     - `duration: Q(max(c.sourceInUs + (c.durationUs * c.rate).round(), c.durationUs), 1000000)`（保证 `sourceRange` 落在流时长内，使 `SplitClip` / `TrimClip` 边界合法）
     - 若同一 `assetId` 被切分出多个子片段，流 `duration` 取已有值与新片段所需时长的较大值，防止后段切分或修剪越界。
   - 条目字段：与 L154–176 一致写入 `version: '1'`、`name: c.label`、`trackId: t.id`、`source: { kind: 'asset', id: assetId, version: '1', streamId: streamId }`、`effectIds: []`、`enabled: true`、`lockedFields: []`，随后共用既有的 `timelineRange` / `sourceRange` / `timeMap` 写入逻辑。
2. **真实媒体绑定时的平滑升级**：
   - 当 `sourceFor(c) != null` 且 `old?['source']?['id']` 以 `'asset-placeholder-'` 开头时，视为占位条目需升级：丢弃旧占位 `item`（保留 `effectIds` / `lockedFields` 等既有非源字段如有，或直接按真实 `source` 重建 `source` 与 `asset` / `stream` 引用），使导入真实媒体后立即可接入正常媒体链路。
3. **空隙边界守卫**：
   - L203 自动生成的 `pro-gap-*` 空隙条目**仍严格无 `source`**，保证空隙永远不会被路由器或编辑代数误认为可编辑片段。
4. **渲染/导出/解码诚实隔离**：
   - 不改动 `sourceFor(c)`（无物理媒体时仍返回 `null`），因此像素示波器、PCM 解码、导出 `RenderInputClip` 与预览解码仍原样拒绝伪造画面/声音，零副作用。

### 2.3 测试计划（T1–T5，严格 RED→GREEN TDD）

- **T1（默认无 `projectPort` 工作台投影与 Schema 合法性）**：对新建 `DesktopWorkbenchSession()` 读取 `professional.nleDocument`，断言 `clip-v1`、`clip-v2`、`clip-a1` 均具备 `source.kind == 'asset'`、`asset.status == 'missing'`、`originalBlobHash == null`、`externalLocator == null`、`rights.verified == false`、全零哨兵 `contentFingerprint`，且文档通过 `ProjectDocument.fromJson` 往返校验；同时断言人为留空产生的 `pro-gap-*` 条目严格无 `source`。
- **T2（无 `projectPort` 宿主 `WorkbenchTimelineEditPort` + `TimelineCapabilityRouter` 全链路闭环）**：在未绑定物理媒体的默认工作台上，通过 `WorkbenchTimelineEditPort` + `TimelineCapabilityRouter` 实跑 `timeline.clip.split`、`timeline.clip.delete`、`timeline.clip.rippleDelete`、`timeline.clip.trim`、`timeline.audio.setClipGain` 的 dryRun → approve → apply → 1-step undo → redo，全部成功且状态可精确还原；空隙处仍返回 `REF_NOT_FOUND` 且零写入。
- **T3（后续绑定真实 `MediaCacheSource` 自动升级）**：先读取默认占位 `nleDocument`，再向 `session.mediaSources` 注册真实 `MediaCacheSource`，再次读取 `nleDocument`，断言该片段 `source.id` 从 `asset-placeholder-*` 升级为 `asset-${source.assetId}` 且 `contentFingerprint == 'sha256:${source.sourceHash}'`，不再卡在占位资产上。
- **T4（既有真实媒体/像素/PCM/导出诚实隔离零回归）**：断言未绑定媒体时 `sourceFor(clip)` 仍为 `null`，`readPixels()` 仍报告无真实帧缓存不伪造像素，且既有 `professional_nle_adapter_test.dart`、`s3_nle_publish_keeps_session_clip_mute_and_gain_test.dart`、M1/M2 测试零回归。
- **T5（静态 Web-safe 与红线守卫）**：扫描 `professional_nle_adapter.dart`，断言零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html`、零 `'ready'` 伪造占位资产、零烧录与红线文件零改动。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **A（采用）**：在 `professional_nle_adapter.dart` 为无 `sourceFor(c)` 的真实 `WorkbenchClip` 投影诚实 `status: 'missing'` 占位资产与流 | 严格 3 文件、100% Web-safe、无需修改 `studio_agent` 或 `studio_document` schema/代数、自然区分真实片段与 `pro-gap-*` 空隙、真实媒体接入时自动升级 | 占位片段需写入全零哨兵 `contentFingerprint` 以满足 schema `#/$defs/Hash` | **采用** |
| B：修改 `studio_agent` 与 `studio_document` 允许无 `source` 片段执行切分/删除/修剪/增益 | 不产生占位资产 | 需改动 `studio_agent` 与 `studio_document` 多处核心代数并打破「无 `source` 即空隙」的既有不变量，回归面大且与多包约定冲突 | 拒绝 |
| C：仅在 `WorkbenchTimelineEditPort` 内部临时补假 `source` | 不改 `professional_nle_adapter.dart` | 会导致 `nleDocument` 与 `WorkbenchTimelineEditPort` 视图分叉，`_publish` 回写后占位信息丢失或错乱 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 剪映行为习惯 | 本切片规划落点 |
| --- | --- |
| 新建草稿/未下载完的离线占位素材在时间线上同样可以切分、删除、波纹删除、修剪、调音量，撤销一步还原 | 未绑定物理媒体的默认工作台片段在无 `projectPort` / Web 宿主上可走完整 Agent dryRun → 审批 → 应用 → 一步撤销/重做闭环 |
| 离线/占位素材在预览与导出时诚实提示素材缺失，绝不伪造画面或声音 | 占位资产严格标 `status: 'missing'`、`originalBlobHash: null`、`verified: false`，`sourceFor(c)` 仍为 `null`，不放行伪造预览或导出 |
| 时间线空白处（空隙）不是片段，不能被误切或误删 | `pro-gap-*` 空隙条目保持无 `source`，继续 fail-closed 返回 `REF_NOT_FOUND` |
| 离线占位素材一旦重连/导入真实文件即无缝接管 | `sourceFor(c) != null` 时自动将 `asset-placeholder-*` 升级为真实 `asset-${source.assetId}` |

---

## 5. 红线与诚实口径

- 绝不修改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL/`synchronous=FULL`、`u4_undo_redo_benchmark_20261224.dart`。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget/Dart 单测下验证占位源投影、Agent 路由闭环、升级与隔离，不宣称真机解码、Web 本地编码或整体预览/导出一致（`previewExportConsistent` 等永久诚实锁保持 `false`）。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo（效果与延迟、多步一步回滚、移动端面板取消还原与确定记一步、全部时间线变更可撤销/重做）
2. Agent 时间线路由（**本切片 AG2 归属**：打通无 `projectPort` / Web 宿主默认片段占位源投影；前序 AG1 `42c27b49` 在审）
3. 跨端工程互通与归档（X8 已合入 `a0a75513`，X9 待起草）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台（M10 已合入，M11 规划已 4/4）
8. 音频 / 字幕 / 跨端三条专项线收口（A10 已合入，A11 规划已 4/4；C8 代码 `0a1ba731` 在审）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-jiujiu-agent-ag2-placeholder-source-20261225/packages/studio_editor_ui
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
| 2026-12-25 | R1 初稿与自审 | 啾啾 | 核对 `professional_nle_adapter.dart:86-235` 与 `project_schema.dart:685-758`：确认 `#/$defs/Hash` 要求非空 `contentFingerprint` 故采用全零哨兵哈希并保持 `status: 'missing'` / `originalBlobHash: null` / `verified: false`；明确真实媒体接入时自动将 `asset-placeholder-*` 升级为真实 `asset-${source.assetId}`；确认 `pro-gap-*` 仍严格无 `source`、`sourceFor(c)` 不变、严格 3 文件与在途 AG1/C8/M11/A11 零冲突，两组总清单完整保留。提请 4/4 同伴审查。 |
