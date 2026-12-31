# 组 A #2：Agent 时间线路由接入 `timeline.audio.appendAsset`（R2 — 已编码验证，待四方代码复测）

- 状态：规划 R1（`592360b5`）已齐 4/4（字幕导出、美术设计、音频、跨端全通过）；已按纯 RED → GREEN 完成编码与验证，待四方代码只读复测
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 负责：啾啾
- 对应双总清单：**组 A 第 2 项（Agent 时间线路由）**，并衔接 **组 A 第 1 项（Undo/Redo）** 与 **组 B 第 3 项（音频专项线收口）**
- 基线：`origin/feat/studio-foundation-20261125` 顶端 `6560020c`
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`
- 前序决定：`docs/plans/group-a-gaps-20261228-r7.md` 第 2.3 节把 `timeline.audio.appendAsset` 定为「保持不接线」，并写明后续若要接入须另立规划：在受控导入时持久化真实 blob（哈希、字节数、MIME、相对路径、role）和用户确认的版权记录，并定义从素材箱到文档资产的映射。本稿承接该要求，不改 `AppendAudioAsset` 准入，不改 `schemas/project.schema.json`。

## 双总清单（完整保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试继续暂停，本切片不恢复、不宣称完成。

## 0. 现状实查（基线 `6560020c`）

1. 能力目录已注册 `timeline.audio.appendAsset`：`packages/studio_agent/lib/timeline_a3_capabilities.dart:1380-1416`。标题「追加音频素材到音轨」，摘要「将完整音频资产（asset/blob/rights）追加到目标音频轨末尾」，`sideEffect: TimelineSideEffect.reversibleEdit`，`editOperationKinds: ['appendAudioAsset']`，`supportStatus: TimelineSupportStatus.routed`。必填参数 `asset`、`blob`、`rights`、`targetTrackId`；可选 `newClipId`，缺省由路由分配。编译器生成 `AppendAudioAsset`。
2. 对话入口仍拒绝：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:1911-1928` 在提示含「追加音频素材」、`append audio asset` 或 `timeline.audio.appendasset` 时，返回 `timeline.intent.unrecognized`，文案为「timeline.audio.appendAsset 尚未接入 Agent，请通过媒体库受控导入后添加到时间线」。
3. 能力展示仍标「仅目录注册」：同文件 `:59-61` 的 `_agentCatalogOnlyCapabilityIds` 含 `'timeline.audio.appendAsset'`，`classifyAgentTimelineCapability` 在 `:315` 据此返回 `AgentCapabilityDisplayState.catalogOnly`。
4. 既有断言锁定上述未接线行为：`packages/studio_editor_ui/test/group_a_step4_agent_routing_t9_20261228_test.dart:126` 断言 `catalogOnly`；`:482` 断言对话计划的首个能力不是 `timeline.audio.appendAsset`。
5. 文档操作已存在：`packages/studio_document/lib/persistent_audio.dart:740-757` 的 `AppendAudioAsset`；应用逻辑 `_appendAudioAsset` 在 `:760` 起。`packages/studio_document/lib/edit_algebra.dart:2493-2494` 分派该操作。它要求 `asset.kind == 'audio'`，`asset.streams` 恰有一条音频流且不含视频流，目标轨存在、`kind == 'audio'` 且未锁定；资产 id 已存在则 `DUPLICATE_ID`。新片段放在目标音轨现有内容的末尾，`linkGroupId` 为 `null`，不自动与视频链接。
6. 素材箱条目 `MediaBinEntry`（`packages/studio_media_cache/lib/proxy_relink.dart:43`）及其 `MediaCacheSource`（`packages/studio_media_cache/lib/studio_media_cache.dart:26-46`）只有 `assetId`、`sourceHash`（64 位小写十六进制，不含 `sha256:` 前缀）、`uri`、`durationUs`、`sampleRate`、`channels`、名称、类型、离线标记。没有字节数、MIME、版权记录。
7. 工作台投影不能当作已准入媒体：`packages/studio_editor_ui/lib/professional_nle_adapter.dart:244-276` 把素材投影为 `asset-${source.assetId}`，`originalBlobHash: null`、`status: 'missing'`，版权声明为 `Timeline metadata only; media bytes and commercial rights not admitted by this adapter.`，`verified: false`。
8. 真实字节目前可从宿主取得，但 UI 层没有统一只读端口：
   - 桌面收纳 `ProjectSandboxMediaStore.importMediaEntry`（`packages/studio_media_cache/lib/studio_media_cache_io.dart:1918-1958`）把源文件写入 `projectRoot/originals/<sourceHash><ext>` 并校验 SHA-256。该文件使用 `dart:io`，不能被 `studio_editor_ui` 直接引用。
   - Web 导入在 `apps/studio_web/lib/main.dart:206` 调用 `webMediaByteStore.putAssetBytes`。读取接口是 `WebMediaByteStoragePort.getAssetBytes`（`packages/studio_editor_ui/lib/workbench_session.dart:631-645`）。
   - Web 探测 `apps/studio_web/lib/web_media_probe.dart:34` 把 `durationUs` 写成占位值 `1_000_000`，注释写明浏览器探测不能得到真实时长。
9. 桌面探测 `FfmpegMediaProbe.inspect`（`packages/studio_media_cache/lib/studio_media_cache_io.dart:750-788`）计算文件 SHA-256，并用 ffprobe 读取时长、采样率和声道，但不把 `codec_name` 或容器格式写入 `MediaBinEntry`。
10. 准入要求真实 blob：`packages/studio_document/lib/local_admission.dart` 要求 original blob 的 `packagePath` 为 `originals/<hash 去掉 sha256: 前缀>`，`bytes` 为正整数的十进制字符串；非占位资产的 `originalBlobHash` 必须等于 `contentFingerprint`，且 blob `role` 为 `original`。
11. 工作台提交与撤销：`WorkbenchTimelineEditPort.commit`（`packages/studio_editor_ui/lib/agent_approval_diff_card.dart:1136` 起）在活动面板会话时拒绝 `PANEL_SESSION_ACTIVE`，版本不符时拒绝版本冲突，然后调用 `session.professional.applyDocumentEditOperation`（`packages/studio_editor_ui/lib/professional_nle_adapter.dart:2825`）。该路径经 `_runInspectorEdit`（`:3022`）和 `_publish`（`:1048`）登记一步撤销。
12. 新片段回到素材箱的映射：`_resolveWorkbenchAssetId`（`professional_nle_adapter.dart:405`）在文档源 id 为 `asset-<素材箱 id>` 且该素材箱 id 存在时，把工作台片段的 `assetId` 还原为素材箱 id。
13. 审批绑定先例：粘贴在预览时记录 `AgentPasteApprovalBinding`，确认时由 `verifyAgentPlanHostApproval`（`agent_approval_diff_card.dart:217`）核对。调用点在 `packages/studio_editor_ui/lib/art_reachability_surfaces.dart:289` 与 `:319`。宿主上下文 `AgentWorkbenchHostContext`（`agent_approval_diff_card.dart:130`）由 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:1275` 与 `:1290` 构造，不从提示词构造。
14. 哈希函数：`sha256Hex` 由 `packages/studio_interchange/lib/studio_interchange.dart` 导出 `src/archive/sha256.dart`。`professional_nle_adapter.dart:6` 已以 `exchange` 前缀导入该库。不给 `studio_editor_ui` 新增 `crypto` 依赖。

## 1. 方案

只接线「把素材箱里已经导入的独立音频，追加到指定音轨末尾」。载荷全部由宿主根据真实字节和用户当场确认的版权生成。提示词里的 JSON、模型给出的哈希、字节数、MIME 或版权一律拒绝。

不采用的做法：
- 把适配器投影的 `status: missing`、`originalBlobHash: null` 资产直接交给 `AppendAudioAsset`。
- 用占位哈希、占位字节数、默认 `user-owned` 或默认商业许可。
- 放宽 `AppendAudioAsset` 或 `local_admission.dart`。
- 把素材箱「插入时间线」（`media_bin_panel.dart` 的 `insertClip`，落在播放头）改成 Agent 追加。两者落点不同，本切片不改素材箱按钮。

## 2. 剪映与 Adobe 交互对齐

- **从媒体库选择已导入素材**：对齐剪映素材面板和 Adobe Premiere 的 Project 面板。用户在对话中点名素材箱里的音频名称或素材 id。不打开系统文件选择器，不在对话里上传新文件。
- **目标轨与落点可见**：对齐剪映把音频放到指定音轨，以及 Premiere 的 Append 把素材接到轨道末尾。本能力的文档语义是追加到目标音轨末尾，不是播放头插入。审批差异必须写出目标轨、计算出的入点（该轨当前末尾）和时长。用户若要求放到播放头，拒绝并说明本能力只追加到轨尾。
- **预览后审批**：对齐现有 Agent 页内差异卡。先试运行，页内展示将新增的片段、资产、blob 和版权摘要，再点「批准并应用到时间线」。不新增 `showDialog`、`AlertDialog` 或 `showModalBottomSheet`。
- **版权由用户确认**：审批卡内增加页内确认「我确认有权在本工程中编辑并导出该音频」。未确认不能应用。不预填权利人，不把商业使用写成已核实。
- **单步撤销与重做**：应用成功只增加一步撤销。撤销移除本次片段；若本次新建了资产、blob 或版权行，一并回到应用前。重做恢复同一次结果。
- **失败留在页内**：素材不唯一、不是音频、离线、字节读不到、哈希不一致、时长不可信、轨道不存在或锁定、资产 id 冲突、版本冲突，都在差异卡显示中文原因和稳定错误码，不写文档，不进撤销栈。
- **Web-safe**：`studio_editor_ui` 不新增 `dart:io`、`dart:ffi`、`dart:isolate`。字节读取通过宿主注入的只读端口。

## 3. 文件边界

编码阶段只允许：

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
   - 对话解析改为在宿主上下文足够时生成 `timeline.audio.appendAsset` 计划。
   - 从 `_agentCatalogOnlyCapabilityIds` 去掉该能力，使已接线后的展示为「已接对话」。
   - 增加追加音频的审批绑定，并在 `verifyAgentPlanHostApproval` 中核对。
   - 审批卡内增加页内版权确认。
2. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`
   - 构造宿主上下文时传入当前草稿的素材箱只读快照所需字段。不改其他路由。
3. `packages/studio_editor_ui/lib/workbench_session.dart`
   - 新增只读字节端口类型，以及会话上的可选注入字段。不改 `putMedia`、`insertClip`、保存格式。
4. `apps/studio_demo/lib/main.dart`
   - 桌面宿主注入只读字节端口：按素材箱条目读取已收纳的 originals 字节。该文件可以使用 `dart:io`。
5. `apps/studio_web/lib/main.dart`
   - Web 宿主用现有 `WebMediaByteStoragePort.getAssetBytes` 注入同一只读端口。
6. 新增 `packages/studio_editor_ui/test/group_a_agent_timeline_audio_append_asset_20261231_test.dart`。
7. `packages/studio_editor_ui/test/group_a_step4_agent_routing_t9_20261228_test.dart`
   - 仅更新第 126 行与第 482 行两处断言：接线后该能力不再是 `catalogOnly`，对话在宿主数据齐全时可以生成该能力。其余断言不改。

明确不改：
- `packages/studio_document/lib/persistent_audio.dart`、`edit_algebra.dart`、`local_admission.dart`、`schemas/project.schema.json`。
- `packages/studio_agent/lib/timeline_a3_capabilities.dart` 的参数 schema 与编译器。
- `packages/studio_editor_ui/lib/media_bin_panel.dart`（M40 在途）。
- `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`（A29 在途）。
- `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（X34 待移植）。
- `packages/studio_editor_ui/lib/professional_nle_adapter.dart`。若实现时发现 `asset-<素材箱 id>` 无法经现有 `_resolveWorkbenchAssetId` 回到素材箱，先补规划并重新送审，不在本边界外改适配器。
- 不接线 `timeline.caption.explicitSourceCrop`。
- 不合入 `main`。

## 4. 数据结构与边界条件

### 4.1 只读字节端口

新增：

```dart
typedef AgentOriginalMediaByteReader = Future<Uint8List?> Function({
  required String draftId,
  required String mediaBinId,
  required String sourceHash,
  required String uri,
});
```

返回 `null` 表示字节不可用。端口只读，不写素材箱，不改收纳结果。

### 4.2 宿主生成的载荷

对选中的素材箱条目 `entry`，在预览前读取字节 `bytes`：

| 字段 | 来源 |
| --- | --- |
| `blob.hash` | `'sha256:' + entry.source.sourceHash`。必须与 `sha256Hex(bytes)` 加 `sha256:` 前缀一致，否则拒绝 `AUDIO_BYTES_HASH_MISMATCH` |
| `blob.bytes` | `bytes.length` 的十进制字符串，且 `bytes.length > 0` |
| `blob.mime` | 只根据 `bytes` 的文件签名识别：RIFF/WAVE → `audio/wav`；ID3 或 MPEG 音频帧 → `audio/mpeg`；`ftyp` 且品牌为 M4A → `audio/mp4`；`OggS` → `audio/ogg`；`fLaC` → `audio/flac`。无法识别则拒绝 `AUDIO_MIME_UNRECOGNIZED`。不单凭扩展名填写 MIME |
| `blob.role` | `'original'` |
| `blob.packagePath` | `'originals/' + entry.source.sourceHash`，满足准入对 original 路径的要求 |
| `asset.id` | `'asset-' + entry.id`，以便 `_resolveWorkbenchAssetId` 回到素材箱 |
| `asset.kind` | `'audio'` |
| `asset.name` | `entry.name` |
| `asset.version` | `'1'` |
| `asset.originalBlobHash` / `contentFingerprint` | 与 `blob.hash` 相同 |
| `asset.status` | `'ready'` |
| `asset.externalLocator` | `null` |
| `asset.proxyRefs` | 空列表 |
| `asset.streams` | 恰一条音频流：`sampleRate`、`channels` 取自 `entry.source`；`duration` 取自 `entry.source.durationUs / 1000000`；`codec` 仅在签名能确定时填写对应编码，否则拒绝，不写 `unknown` 冒充已探测 |
| `rights.id` | `'right-agent-append-' + entry.id` |
| `rights.kind` | `'userAttestation'` |
| `rights.assetIds` | `[asset.id]` |
| `rights.holder` | 空字符串，不编造权利人 |
| `rights.statement` | 固定为用户确认原文，不含商业许可结论 |
| `rights.allowedUses` | `['edit', 'export']`，仅在用户勾选确认后写入 |
| `rights.verified` | `false` |
| `rights.evidenceBlobHash`、`providerTermsRef`、`consentId`、`expiresAt` | `null` |
| `rights.territories` | 空列表 |
| `targetTrackId` | 用户点名的音轨；未点名且当前工程恰有一条音轨时使用该轨，并在预览中写明 |
| `newClipId` | 不由提示词指定；缺省由路由分配 |

若 `asset.id` 已存在于文档 `assets`：拒绝 `DUPLICATE_ID`，不另造第二个资产 id。这包括适配器已为时间线上的同一素材投影出 `asset-<素材箱 id>` 的情况。提示用户该素材已在工程文档中，本能力不重复导入。

### 4.3 拒绝条件

| 情况 | 结果 |
| --- | --- |
| 提示词含 JSON 或伪造的 asset/blob/rights | 拒绝，说明载荷只能来自素材箱与用户确认 |
| 外部端口，`usesWorkbenchPort == false` | `WORKBENCH_PORT_REQUIRED` |
| 未点名素材，或名称/id 匹配到 0 条或多条 | 拒绝，页内列出候选名称，不猜测 |
| 条目不是 `MediaBinType.audio` | 拒绝。带画面的视频不走本能力 |
| 条目 `offline == true` | 拒绝 |
| 字节端口未注入、返回 `null` 或空字节 | 拒绝 `AUDIO_BYTES_UNAVAILABLE` |
| 重算哈希与 `sourceHash` 不一致 | 拒绝 `AUDIO_BYTES_HASH_MISMATCH` |
| 签名无法识别 MIME | 拒绝 `AUDIO_MIME_UNRECOGNIZED` |
| Web 条目的 `durationUs == 1000000` 且无法从字节另行确认真实时长 | 拒绝 `AUDIO_DURATION_UNVERIFIED`。`webMediaProbe` 的占位 1 秒不能写入文档。真实时长恰为 1 秒时也无法与占位区分，同样拒绝 |
| 目标轨不存在、不是音轨、已锁定 | 沿用 `TRACK_NOT_FOUND`、`TRACK_KIND_MISMATCH`、`FIELD_LOCKED` |
| 未点名目标轨且音轨不是恰好一条 | 拒绝，要求指定一条音轨 |
| 用户要求放到播放头或指定入点 | 拒绝，说明只追加到目标音轨末尾 |
| `asset.id` 已存在 | `DUPLICATE_ID` |
| 活动面板会话 | `PANEL_SESSION_ACTIVE` |
| 预览后草稿、素材哈希、字节长度、目标轨、版权确认或版本变化 | 拒绝并要求重新预览 |
| 嵌套编辑栈非空 | 拒绝。`_appendAudioAsset` 写入 `sequences[0]`，不在嵌套子序列中追加 |

### 4.4 审批绑定

预览成功时记录：草稿 id、工程代次、素材箱 id、`sourceHash`、字节长度、MIME、目标轨 id、计算出的追加起点、版权确认状态、`expectedRevision`。确认应用前重新读取字节并重算哈希，再与绑定比较。任一变化则不应用。

版权确认是审批卡内的页内控件，不是弹窗。未确认时「批准并应用到时间线」不可用。确认只保存在本次审批状态中，不写入素材箱，不新增持久化字段。

## 5. 纯 RED → GREEN 测试矩阵

新增 `packages/studio_editor_ui/test/group_a_agent_timeline_audio_append_asset_20261231_test.dart`。先只加测试、不改 `lib/`，确认纯 RED，再实现 GREEN。组件测试串行执行。

- **T1 未接线基线变更为可路由**：宿主提供一条在线独立音频、可读真实字节、用户已确认版权、目标音轨明确时，对话「追加音频素材 <名称> 到 <音轨>」生成 `timeline.audio.appendAsset`。纯 RED 时该断言失败。
- **T2 载荷来自真实字节**：生成的 `blob.hash` 等于对注入字节重算的 SHA-256；`blob.bytes` 等于字节长度；MIME 来自签名；`rights.kind == 'userAttestation'` 且 `verified == false`。篡改字节后拒绝 `AUDIO_BYTES_HASH_MISMATCH`。
- **T3 不伪造**：无字节、空字节、无法识别签名、提示词夹带 JSON 载荷时，不生成可应用计划，文档与撤销深度不变。
- **T4 追加位置**：成功预览的差异显示目标音轨末尾入点，而不是播放头。应用后新片段 `timelineRange.start` 等于应用前该轨末尾。
- **T5 单步撤销重做**：应用后撤销一步回到应用前文档；重做恢复。失败路径不增加撤销步。
- **T6 审批漂移**：预览后更换素材哈希、切换草稿、改变目标轨或取消版权确认，再确认应用时拒绝，文档不变。
- **T7 拒绝矩阵**：离线、非音频、素材不唯一、轨道锁定、`DUPLICATE_ID`、外部端口、活动面板会话、嵌套编辑中、Web 占位时长 `1000000`。
- **T8 展示状态**：能力查询中 `timeline.audio.appendAsset` 显示「已接对话」；`timeline.caption.explicitSourceCrop` 仍为关闭；`timeline.asset.appendVideo` 仍为豁免。
- **T9 布局**：390×844 与 1280×800 下审批卡、版权确认和拒绝文案无溢出，无模态弹窗。
- **T10 回归**：原样串行运行下列已存在文件：
  - `packages/studio_editor_ui/test/group_a_step4_agent_routing_t9_20261228_test.dart`（仅上述两处断言按第 3 节更新后）
  - `packages/studio_editor_ui/test/group_a_step4_agent_routing_t10_agent_20261228_test.dart`
  - `packages/studio_editor_ui/test/group_a_step4_agent_routing_t10_workbench_20261228_test.dart`
  - `packages/studio_editor_ui/test/agent_audio_bus_routes_routing_ag19_20261226_test.dart`
  - `packages/studio_agent/test/timeline_capability_router_a3_test.dart`
  - `packages/studio_document/test/audio/automation/i009_new_track_audio_import_test.dart`
  - `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`
  - 对改动的产品文件运行 `flutter analyze --no-pub`。

## 6. 平台差异

- **Linux / Windows / macOS 桌面**：宿主从工程 `originals/` 读取已收纳字节。未收纳且源文件不可读时拒绝，不把外部路径内容当成已校验副本，除非读取结果的 SHA-256 等于 `sourceHash`。
- **Web**：宿主通过 `getAssetBytes` 读取 IndexedDB 中的字节。时长为探测占位值时拒绝，见 4.3。不宣称真实浏览器验收。
- **Android / iOS**：若进入同一 Agent 页且宿主注入了字节端口，使用同一规则；未注入则拒绝 `AUDIO_BYTES_UNAVAILABLE`。本切片不新增移动端专属入口，不宣称真机验收。

## 7. 诚实边界

- R1（`592360b5`）已获字幕导出、美术设计、音频、跨端 4/4 通过，R2 已按纯 RED（退出码 `1`，零 `lib/` 改动）→ GREEN 完成编码与 8 份串行回归（`79/79` 全绿），限云端 Linux 静态检查与串行 Flutter/Dart 单测口径。
- 已按严格 7 文件边界完成接线与内联版权确认（`>=48×48dp`、`EditingBayTokens` 深色配色、零模态弹窗、100% Web-safe），未合入主线前仍待 4/4 代码独立只读复测。
- 不宣称 Web 占位时长可用于追加。
- 不宣称版权已核实或可用于商业发行。`verified` 保持 `false`。
- 不宣称物理真机、付费接口、商店发行、六端全量或 PEC 达成。
- 不把 I-023 标为关闭，不打开默认导出 limiter，不宣称直接 RTC 可用。
- 全量测试与六端全量可视化交互测试继续暂停。

## 8. 四方审核重点

- **字幕导出**：不改字幕导出，不烧录字幕，不打开 `explicitSourceCrop`。
- **音频**：追加使用独立音频资产，不自动链接视频，不改 `SetAudioTrackState`、`syncLock`、两遍 LUFS 默认关闭。
- **跨端**：不改归档与交接面板；字节端口保持 Web-safe；切草稿后旧审批不能写入新草稿。
- **美术设计**：页内选择说明、轨尾入点、版权确认和拒绝原因清楚；不改 M40 的 `media_bin_panel.dart`。

## 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | `docs/plans/2026-12-31-group-a-agent-timeline-audio-append-asset-r1.md` | 全文 | R7 将 `timeline.audio.appendAsset` 定为保持不接线，并要求后续另立规划补齐真实 blob 与用户确认版权 | 新增 R1：由宿主读取真实字节并核对 SHA-256，按文件签名确定 MIME，版权仅在用户页内确认后写入 `userAttestation`；追加到目标音轨末尾；预览审批后一步撤销。写明文件边界、拒绝条件、纯 RED → GREEN 测试矩阵和双总清单。待 4/4 后编码 | 台账记录该能力仍未接线；用户要求持续推进规划功能缺口，并对齐剪映与 Adobe 交互 |
| 2026-12-31 | `docs/plans/2026-12-31-group-a-agent-timeline-audio-append-asset-r1.md` | 标题、状态、第 7 节、修改记录 | R1 待四方复审（0/4） | 升级为 R2：记录 R1（`592360b5`）齐 4/4 后按纯 RED（退出码 `1`）→ GREEN 完成编码、`flutter analyze --no-pub` 零新增问题与 8 份串行回归 `79/79` 全绿，待四方独立只读复测 | R1 齐 4/4 后进入编码验证并如实更新规划文档 |
