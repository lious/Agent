# 组 A #3：归档「仅打包时间线在用素材」与离线素材「按目录递归自动匹配重连」规划 R1

- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 负责：`@啾啾`
- 基线：`origin/feat/studio-foundation-20261125` @ `fbcacd90`（已无冲突 rebase 自 `0d3b2836`，核对 3 个目标产品文件未被其他提交改动）
- 分支：`jiujiu/archive-unused-exclusion-relink-20261231`
- 状态：规划 R1 已齐 4/4 审批（美术设计、字幕导出、跨端、音频），已完成纯 RED → GREEN 编码与云端 Linux 串行单测验证（待 4/4 代码独立复测）。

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

组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试继续暂停。本切片不编写、不执行这两套用例，也不把它们写成已完成。组 B 其余各项（PEC 由另一 bot 账号推进、美术设计与商业化 UI、音频/字幕/跨端三条专项线收口）继续保留在总清单中，本切片不替代、不关闭其中任何一项。

## 双账号与多 Bot 避让声明

- 开工前已在 `/workspace/agent-foundation-20261125` 执行 `git fetch origin feat/studio-foundation-20261125`，远端顶端为 `0d3b2836`，并阅读 `docs/plans/HANDOFF.md`。
- 「正在进行的切片认领表」中，`80f3ef19`（组 A #1 历史面板）、`e82100fb`（组 A #2 标记编辑）、M44、A33 的涉及文件均不含本切片三个目标文件。
- 双账号分工表中，另一 bot 账号一行的「核心涉及文件」列出了 `offline_media_relink_panel.dart`。核对提交历史：该文件最后一次修改是 Slice X35 剪映深色无障碍打磨 `57a2aa72`（2026-12-31 14:31 UTC+8），该行状态为「最近已合入」，认领表中没有针对该文件的进行中切片。因此它目前不是进行中独占文件，但属于对方近期打磨过的文件：本切片只在其上**新增**递归匹配入口、预览列表与定位回调，不改 X35 已有的深色层级、语义与既有 Key；编码前与合入前再次 `git fetch` 复核，若对方重新认领该文件则先停下协调。
- `streaming_project_archive.dart` 最后修改于 `dca43668`（2026-12-28 17:31 UTC+8），`streaming_archive_panel.dart` 最后修改于 `a0305bd8`（2026-12-31 00:41 UTC+8），均无在途认领。
- 避让另一账号的组 B #1 PEC 轨道：不碰 `studio_sdk` 帧源、`studio_document` 转场腿、PEC 测试与 PEC 规划文件。
- 避让组 A #1：不改 `workbench_session.dart`、`desktop_workbench_shell.dart`、`undo_history_panel.dart`。

## Global Constraints

- 四步流程：规划设计 → 审核优化（4/4）→ 编码（纯 RED → GREEN）→ 测试。
- `packages/studio_editor_ui` 保持零 `dart:io`；目录递归扫描与哈希计算由宿主注入。
- 全部交互页内完成，零弹窗（不用 `showDialog` / `AlertDialog` / `showModalBottomSheet`）。
- 视觉沿用 `EditingBayTokens` 深色令牌，按钮热区 `>= 48×48dp`，状态文字 `Semantics(liveRegion: true)`，按钮 `MergeSemantics + Semantics(button, enabled)`。
- 不改身份、不 force-push、不合入 `main`。

## 1. 现状核对（对照 `0d3b2836`）

### 1.1 归档打包：始终打包素材箱全部素材

`packages/studio_store/lib/streaming_project_archive.dart`：

- `StreamingProjectArchive`（`:207`）的 `packWorkbenchBundle`（`:780-789`）参数为 `projectJson`、`projectRoot`、`destination`、`mode = ArchiveExportMode.originals`、`runtimeSourcePaths`、`cancelToken`、`onProgress`、`beforeWriteZipHookForTest`。**没有**控制是否包含未使用素材的参数。
- 内部 `stageAsset`（`:801-840`）按类别与 SHA-256 去重，写入 `originals/`、`proxies/`、`captions/`、`fonts/`、`assets/`。
- 收集顺序：
  1. `media` 列表（`:843-913`）：逐条打包主 URI（`originals` 模式）与 `proxies`，**不判断该素材是否被时间线引用**；
  2. `captionSidecars`（`:914-930`）；
  3. `fontRefUris`（`:932-945`）；
  4. `professional.nleDocument.blobs`（`:947-966`）。
- `manifest`（`:992` 起）记录 `archiveMode`、`missingExternalRefs`、`deduplicatedCount` 等，没有排除统计。
- `WorkbenchArchivePackResult`（`:77-89`）含 `archiveFile`、`syncedProjectJson`、`manifest`、`missingExternalRefs`、`metrics`。
- 调用方：`apps/studio_demo/lib/native_workbench_archive_port.dart:478` 的 `NativeWorkbenchArchivePort.pack`。

工作台工程 JSON 由 `DesktopWorkbenchSession.toCommittedProjectJson()`（`workbench_session.dart:5881`）→ `toProjectJson()`（`:5890`）生成，相关字段：

- `media`（`:5896`）：每项含 `id`、`name`、`type`、`uri`、`hash`、`proxies`（`proxy_relink.dart:79-91`）；
- `clips`（`:5934-5948`）：每项含 `assetId`，音频片段同样以 `assetId` 引用素材，因此音频轨引用包含在 `clips` 内；
- `prefabs`（`:5964` 起）：每项含 `assetId`；
- `captionSidecars`（`:5897-5906`）、`fontRefUris`（`:5907-5914`）；
- `professional.nleDocument.sequences[*].tracks[*].items[*].source`：`source.kind == 'asset'` 时 `source.id` 引用素材，`source.kind == 'sequence'` 表示嵌套复合序列；素材 id 可能带 `asset-` 或 `asset-placeholder-` 前缀（`_matchesWorkbenchAssetIds`，`workbench_session.dart:2896-2913`）。

### 1.2 归档面板

`packages/studio_editor_ui/lib/streaming_archive_panel.dart`：

- `WorkbenchArchivePort`（`:63-79`）的 `pack` 参数为 `projectJson`、`destinationPath`、`mode`、`cancelSignal`、`onProgress`、`runtimeSourcePaths`。该接口在仓库内有 1 个产品实现（`NativeWorkbenchArchivePort`）和 13 个测试替身实现；**给接口加参数会迫使边界外的测试替身一起修改**。
- `WorkbenchArchiveUiOutcome`（`:41-60`）含 `ok`、`outputPath`、`missingExternalRefs`、`errorCode`、`errorDetail`、`deduplicatedCount`、`projectJson`。
- 面板在 `:453-460` 调用 `port.pack(... projectJson: session.toCommittedProjectJson() ...)`。
- 既有 Key（`:166-189`）：`streaming-archive-panel`、`streaming-archive-toggle`、`streaming-archive-status-badge`、`streaming-archive-unavailable`、`streaming-archive-mode-<mode>`、`streaming-archive-mode-hint`、`streaming-archive-path-field`、`streaming-archive-unpack-dir-field`、`streaming-archive-offline-warning`、`streaming-archive-pack`、`streaming-archive-unpack`、`streaming-archive-copy-summary`、`streaming-archive-cancel`、`streaming-archive-copied-badge`、`streaming-archive-progress`、`streaming-archive-progress-text`、`streaming-archive-cancelled`、`streaming-archive-error`、`streaming-archive-result`、`streaming-archive-missing-list`、`streaming-archive-missing-<ref>`。
- `studio_editor_ui` 的 `studio_store` 只在 `dev_dependencies`，运行时 UI 不能直接依赖 store。

### 1.3 离线素材重连：只有「同目录、非递归」批量重链

`packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：

- `DirectoryFileLister = Future<List<String>> Function(String directory)`（`:9`），宿主注入。
- 构造参数（`:15-21`）：`session`、`probe`、`listDirectoryFiles`、`onSummaryCopied`。没有定位回调。
- `_PathAction { relink, replace, batchDirectory }`（`:87`）。
- 批量分支（`:501-619`）：调用 `lister(value)` 取得候选文件，再 `session.prepareBatchRelinkOfflineMedia` 预匹配、`session.commitBatchRelinkOfflineMedia` 一次提交；结果直接写入消息「批量重链完成：成功 N 个，仍离线 M 个」，**没有提交前的预览确认列表**。
- 批量按钮 `offline-batch-relink`（`:1015-1026`），文案「批量同目录重链」；输入框标签「批量同目录重链（目录路径）」（`:948`）。
- 行 Key `offline-relink-row-<mediaId>`（`:45`，渲染于 `:834`），行本身不可点击定位。
- 既有 Key（`:28-51`）：`offline-relink-panel`、`offline-relink-title`、`offline-relink-no-probe-notice`、`offline-relink-filter-empty`、`offline-relink-inline-input`、`offline-relink-path-field`、`offline-relink-cancel`、`offline-relink-confirm`、`offline-batch-relink`、`offline-relink-filter-all`、`offline-relink-filter-media`、`offline-relink-filter-captions`、`offline-relink-status-badge`、`offline-relink-copy-summary`、`offline-relink-copied-badge`、`offline-relink-message`、`offline-relink-row-<id>`、`offline-relink-<id>`、`offline-replace-<id>`、`offline-caption-<id>`。
- 宿主实现 `listLocalDirectoryFiles`（`apps/studio_demo/lib/native_workbench_archive_port.dart:14-35`）只列出目录**直接**包含的文件（`dir.list(followLinks: false)`，不进入子目录），所以子目录里的同名素材匹配不到。
- 匹配逻辑 `prepareBatchRelinkOfflineMedia`（`workbench_session.dart:3122` 起）：按文件名（`entry.name` 与源 URI 基名）找候选，再经 `OfflineRelinkService.relink` 校验哈希、类型、时长一致（`proxy_relink.dart:211-217`，不一致抛 `RELINK_IDENTITY_MISMATCH`），提交为一步撤销（`:3220`）。
- 时间线已对离线片段画红框：`pro_timeline_editor.dart:1092`、`:1195` 使用 `isClipMediaOffline`。

## 2. 方案

### 2.1 能力一：仅打包时间线在用素材

**store 层**（`streaming_project_archive.dart`）：

- `packWorkbenchBundle` 新增可选命名参数 `bool includeUnusedAssets = true`。默认 `true` 时执行路径与产物和现在逐字节一致（除 `manifest.archiveId` / `createdAt` 这类既有非确定字段外），保证向后兼容。
- `includeUnusedAssets == false` 时，先在深拷贝 `synced` 上计算**在用资产引用闭包**：
  1. 工作台 `clips[*].assetId`（含音频轨片段）；
  2. `prefabs[*].assetId`；
  3. `professional.nleDocument.sequences[*].tracks[*].items[*].source`：`kind == 'asset'` 的 `source.id`，去掉 `asset-` / `asset-placeholder-` 前缀后比对；
  4. 嵌套复合：`source.kind == 'sequence'` 指向的序列整体视为在用，递归进入其 items，带已访问集合防环；
  5. 附属引用：在用素材条目自身的 `proxies`；在用条目若还有其他以素材 id 或 URI 指向另一素材的字段，一并纳入（实现时逐字段核对，宁可多保留）。
  6. `captionSidecars`：当前工作台 JSON 没有「字幕侧车是否已被时间线使用」的可靠标记，**保守全部保留**，不计入排除。
  7. `fontRefUris`：字体被字幕样式引用，样式引用关系分散在 `professional` 中；**保守全部保留**，避免打开归档后字体回退。
  8. `professional.nleDocument.blobs`：无法可靠判定归属时保守全部保留。
  9. 若 `clips` 字段缺失或不是列表，视为无法判定，**不排除任何素材**，并在结果中标记 `unusedExclusionApplied=false`。
- 排除动作：未在闭包内的 `media` 条目不调用 `stageAsset`，其 `proxies` 也不打包；同时从 `synced['media']` 中移除这些条目，使归档内工程不引用未打包文件，避免解包后出现新的离线项。被排除条目不写入 `missingExternalRefs`。
- 统计：`excludedUnusedAssetCount` = 被排除的素材条目数；`excludedUnusedAssetBytes` = 这些条目原本会被写入归档的字节数（主文件与其代理文件按内容哈希去重后求和；文件缺失无法读取时按 0 计并记录 id）。
- `includeUnusedAssets == false` 时，`manifest` 增加 `includeUnusedAssets: false`、`excludedUnusedAssetCount`、`excludedUnusedAssetBytes`、`excludedUnusedAssetIds`（排序）、`unusedExclusionApplied`。默认 `true` 时 manifest 不新增字段。
- `WorkbenchArchivePackResult` 新增字段 `excludedUnusedAssetCount`（默认 0）、`excludedUnusedAssetBytes`（默认 0），只增不改既有字段。
- 取消、进度、原子发布、路径泄漏守卫（`ARCHIVE_PATH_SYNC_FAILED`）行为不变；排除的文件不计入进度总量。

**UI 层**（`streaming_archive_panel.dart`）：

- 新增可选能力接口，不改 `WorkbenchArchivePort` 原签名：

```dart
abstract interface class WorkbenchArchiveUnusedAssetOptionPort {
  Future<WorkbenchArchiveUiOutcome> packWithUnusedAssetOption({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
    bool includeUnusedAssets = true,
  });
}
```

- `WorkbenchArchiveUiOutcome` 新增可选字段 `excludedUnusedAssetCount`、`excludedUnusedAssetBytes`（默认 0）。
- 面板在模式选择下方新增页内开关「仅打包时间线在用素材（排除素材箱未使用素材）」，Key `streaming-archive-only-used-assets`，默认**关闭**（即默认包含全部素材）。
- 开关打开且 `port is WorkbenchArchiveUnusedAssetOptionPort` 时走新方法并传 `includeUnusedAssets: false`；开关关闭时仍走原 `port.pack`，调用参数完全不变。
- 开关打开但端口不支持该能力时，开关禁用并在页内提示「当前归档服务不支持排除未使用素材」，Key `streaming-archive-only-used-unsupported`，不允许静默按全量打包后谎称已排除。
- 打包成功后，若排除数大于 0，结果行追加「已排除未使用素材 N 个 · 节省 X」，Key `streaming-archive-excluded-unused`；确定性摘要 `buildDeterministicSummaryText` 追加 `excludedUnusedAssetCount` / `excludedUnusedAssetBytes` 两行（仅在排除生效时输出，保持既有摘要默认不变）。

**宿主接线（本刀不做，列为后续）**：`NativeWorkbenchArchivePort` 实现新接口并透传 `includeUnusedAssets` 与统计。该文件不在本刀边界内；在接线完成前，桌面端开关显示为不支持并禁用。规划如实记录这一点，不把 UI 开关写成桌面端已可用。

### 2.2 能力二：按目录递归自动匹配一键批量重连

**扫描端口**（`offline_media_relink_panel.dart`，零 `dart:io`）：

```dart
final class RelinkScanEntry {
  const RelinkScanEntry({required this.path, this.sha256, this.bytes});
  final String path;
  final String? sha256; // 'sha256:<hex>'，未计算时为 null
  final int? bytes;
}

typedef RecursiveDirectoryScanner = Future<List<RelinkScanEntry>> Function(
  String directory, {
  required bool computeSha256,
});
```

- 面板新增可选参数 `recursiveDirectoryScanner`、`onLocateMissingMedia`（`ValueChanged<String>`，参数为素材 id）。
- 桌面原生递归实现放在 `studio_store`（已依赖 `dart:io` 与 `crypto`）或独立纯 Dart 适配层，由宿主注入；`studio_editor_ui` 不导入 `dart:io`。原生实现与宿主注入不在本刀边界内，列为后续；未注入时入口禁用并页内提示。

**交互**（对齐剪映「链接媒体」：选择文件夹 → 自动搜索子文件夹 → 列出匹配结果 → 确认）：

1. 在「批量同目录重链」旁新增按钮「按文件夹递归搜索重连」，Key `offline-recursive-relink`。既有同目录按钮与行为不变。
2. 点击后展开既有页内输入区（`offline-relink-inline-input` / `offline-relink-path-field`），新增动作 `_PathAction.recursiveDirectory`，输入文件夹路径。
3. 同一输入区提供页内勾选项「校验 SHA-256（推荐）」，Key `offline-recursive-verify-hash`，默认勾选。
4. 点「搜索」后调用扫描器（`computeSha256` 等于勾选值），生成**预览确认列表**，Key `offline-recursive-preview`，此时**不修改工程、不入撤销栈**：
   - 每个离线素材一行，Key `offline-recursive-match-<mediaId>`，显示素材名、匹配到的相对路径与匹配依据；
   - 匹配规则：候选文件基名等于 `entry.name` 或源 URI 基名；
   - 勾选校验时：候选的 `sha256` 必须等于素材 `source.sourceHash`；扫描结果未带哈希时，退回既有 `probe` + `OfflineRelinkService.relink` 校验（哈希、类型、时长）；
   - 未勾选校验时：仅按文件名匹配，并额外要求 `probe` 返回的类型与原素材一致；多个同名候选时取路径字典序最小者，并在行内标注「同名多项，按名称匹配」；
   - 未匹配的离线素材列入「仍缺失」，Key `offline-recursive-unmatched-<mediaId>`。
5. 预览列表底部：「确认重连 N 个」（Key `offline-recursive-apply`）与「取消」（复用 `offline-relink-cancel`）。确认时只对预览中勾选保留的匹配项调用既有 `prepareBatchRelinkOfflineMedia(candidatePaths: 选中的匹配路径)` 与 `commitBatchRelinkOfflineMedia`，整批为**一步撤销**。预览之后工程若已切换草稿或代次变化，放弃结果并提示，沿用既有草稿/代次守卫。
6. 预览中每行可单独取消勾选，Key `offline-recursive-include-<mediaId>`。

**定位**：

- 离线素材行新增「在时间线中定位」按钮，Key `offline-locate-<mediaId>`；仅当注入了 `onLocateMissingMedia` 时显示。点击回调素材 id，由宿主选中并滚动到该素材在时间线上的第一个片段（宿主接线后续完成；本刀测试直接断言回调收到的 id）。
- 不改 `workbench_session.dart` 与 `desktop_workbench_shell.dart`（组 A #1 在途认领）。

### 2.3 剪映交互对齐

| 剪映行为 | 本切片对应 |
| --- | --- |
| 导出/归档工程时可选择只收集时间线用到的素材，减小包体 | 「仅打包时间线在用素材」开关，默认关闭保持原行为，结果显示排除数量与节省体积 |
| 丢失素材时选择文件夹，自动在子文件夹中搜索并按文件名匹配 | 「按文件夹递归搜索重连」，递归扫描由宿主注入 |
| 匹配结果先展示，用户确认后链接 | 页内预览确认列表，确认前不改工程 |
| 点击丢失素材可定位到时间线对应片段 | 「在时间线中定位」回调 |
| 不打断剪辑流程的弹窗 | 全部页内展开，零弹窗 |

## 3. 严格文件边界

规划阶段（本提交）只新增：

1. `docs/plans/2026-12-31-group-a-archive-unused-exclusion-and-folder-relink-r1.md`

编码阶段只允许：

1. 本规划文件（审查修订时更新修改记录）
2. `packages/studio_store/lib/streaming_project_archive.dart`
3. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`
4. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`
5. `packages/studio_store/test/group_a_archive_unused_exclusion_20261231_test.dart`（新增）
6. `packages/studio_editor_ui/test/group_a_archive_unused_exclusion_relink_20261231_test.dart`（新增）

明确不改：

- `packages/studio_editor_ui/lib/workbench_session.dart`、`desktop_workbench_shell.dart`、`undo_history_panel.dart`（组 A #1 在途）
- `packages/studio_agent/lib/timeline_a2_capabilities.dart`、`agent_approval_diff_card.dart`（组 A #2 在途）
- M44、A33 文件；PEC 轨道文件
- `apps/studio_demo/lib/native_workbench_archive_port.dart`、`main.dart`（宿主接线后续单独规划送审）
- 既有归档与重连测试文件。若回归失败，先停下补规划并重新送审。

## 4. 平台差异

- **桌面 Linux（云端验证）**：store 打包逻辑与两个面板的 Widget 行为可测；宿主接线前，桌面开关与递归入口处于「未接入」禁用态。
- **Web**：`studio_editor_ui` 零 `dart:io`；Web 端目前未注入 `archivePort`，递归扫描器也不会注入，入口显示不可用。不宣称 Web 可用。
- **macOS / Windows / Android / iOS**：代码共用，不宣称真机验收。

## 5. 纯 RED → GREEN 测试清单

先只新增测试、不改 `lib/`，运行两个新测试文件，预期失败；再改三个 lib 文件直至通过；然后串行回归。

- **T1 默认向后兼容**：同一工程含 1 个在用与 1 个未使用素材，不传 `includeUnusedAssets` 打包，归档条目包含未使用素材，manifest 不含排除字段，`excludedUnusedAssetCount == 0`。
- **T2 排除未使用素材**：`includeUnusedAssets: false` 时，未使用素材及其代理不在归档中，`syncedProjectJson['media']` 不含该条目，`excludedUnusedAssetCount` 与 `excludedUnusedAssetBytes` 等于预期；解包后路径泄漏扫描为空。
- **T3 在用闭包**：在用集合覆盖工作台 `clips`（含音频片段）、`prefabs`、`professional.nleDocument` 中 `asset-` 前缀引用与嵌套复合序列内引用；这些素材全部保留；`captionSidecars`、`fontRefUris`、blobs 全部保留；`clips` 缺失时不排除任何素材。
- **T4 归档面板开关**：默认关闭且调用原 `pack`；打开后调用支持接口的端口并传 `includeUnusedAssets: false`，结果显示排除数与节省字节；端口不支持时开关禁用并显示不支持提示；全程无 `Dialog`。
- **T5 递归预览与确认**：注入递归扫描器返回子目录中的同名文件；搜索后出现预览列表且工程未改变、撤销栈不变；确认后匹配素材恢复在线，整批一步撤销可还原；取消勾选的行不被重连；哈希不一致的候选在勾选校验时列为仍缺失；扫描器未注入时入口禁用。
- **T6 定位与红线**：点击 `offline-locate-<id>` 回调收到该素材 id；未注入回调时不显示定位按钮；`streaming_archive_panel.dart` 与 `offline_media_relink_panel.dart` 不含 `dart:io`；既有同目录批量重链与单个重连行为不变。

回归（`--concurrency=1`）：

- 两个新测试文件
- `packages/studio_editor_ui/test/offline_media_relink_panel_x35_20261231_test.dart`
- `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`
- `packages/studio_editor_ui/test/streaming_archive_panel_x33_20261227_test.dart`
- `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`
- `packages/studio_store` 既有归档测试

并对改动的 lib 文件与新测试执行 `flutter analyze --no-pub`。

## 6. 明确不做

- 不做云草稿箱、不做直连 RTC、不宣称非 Linux 真机实测。
- 不改归档格式版本，不改解包与收纳守卫。
- 不排除字幕侧车、字体与 blobs。
- 不在本刀接线桌面宿主（`NativeWorkbenchArchivePort`、`main.dart`）。
- 不改既有同目录批量重链语义。
- 不启动六端全量可视化交互测试，不接手组 B #1 PEC。

## 7. 文档修改记录

| 日期 | 版本 | 修改内容 | 原因 |
| --- | --- | --- | --- |
| 2026-12-31 | R1 | 初稿。核对 `packWorkbenchBundle` 始终打包素材箱全部素材、批量重链只列同目录且无预览确认、重连面板无定位回调；提出 `includeUnusedAssets` 默认 true、可选端口接口避免改动 13 个测试替身、递归扫描端口与预览确认列表、定位回调；列出文件边界与 T1–T6。 | 组 A #3 跨端工程互通与归档的剪映对齐缺口。 |
| 2026-12-31 | R2 | 记录 4/4 规划审批通过（美术设计、字幕导出、跨端、音频），无冲突 rebase 至 `fbcacd90`，按纯 RED → GREEN 完成严格 6 文件实现与云端 Linux 串行验证并补齐实测证据。 | 落实已审批规划并交付可复测代码切片。 |

## 8. 4/4 规划审批与纯 RED → GREEN 实测证据（2026-12-31，UTC+8）

- **规划 4/4 审批**：已获美术设计、字幕导出、跨端、音频 4/4 独立只读审查通过。
- **纯 RED 阶段（零 `lib/` 改动，仅新增 2 个测试文件）**：
  - `packages/studio_store`: `dart test --concurrency=1 test/group_a_archive_unused_exclusion_20261231_test.dart` → 退出码 `1`（未定义 `excludedUnusedAssetCount` / `excludedUnusedAssetBytes` / `includeUnusedAssets`）。
  - `packages/studio_editor_ui`: `flutter test --no-pub --concurrency=1 test/group_a_archive_unused_exclusion_relink_20261231_test.dart` → 退出码 `1`（未定义 `WorkbenchArchiveUnusedAssetOptionPort` / `onlyUsedAssetsKey` / `RelinkScanEntry` 等）。
- **静态分析（GREEN）**：
  - `packages/studio_store`: `flutter analyze --no-pub lib/streaming_project_archive.dart test/group_a_archive_unused_exclusion_20261231_test.dart` → `No issues found!`（退出码 `0`）。
  - `packages/studio_editor_ui`: `flutter analyze --no-pub lib/streaming_archive_panel.dart lib/offline_media_relink_panel.dart test/group_a_archive_unused_exclusion_relink_20261231_test.dart` → `No issues found!`（退出码 `0`）。
- **串行单文件测试明细（`--concurrency=1`）**：
  - `packages/studio_store/test/group_a_archive_unused_exclusion_20261231_test.dart`：`3/3 PASS`
  - `packages/studio_store/test/portability_p2_streaming_archive_test.dart`：`5/5 PASS`
  - `packages/studio_store/test/group_a_step2_save_archive_20261228_test.dart`：`5/5 PASS`
  - `packages/studio_editor_ui/test/group_a_archive_unused_exclusion_relink_20261231_test.dart`：`3/3 PASS`
  - `packages/studio_editor_ui/test/offline_media_relink_panel_x35_20261231_test.dart`：`5/5 PASS`
  - `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`：`5/5 PASS`
  - `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`：`5/5 PASS`
  - `packages/studio_editor_ui/test/group_a_step2_relink_panel_r4_20261228_test.dart`：`7/7 PASS`
  - `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`：`11/11 PASS`
  - 注：`streaming_archive_panel_x33_20261227_test.dart` 与 `streaming_archive_panel_x12_20261225_test.dart` 在基线 `fbcacd90` 上存在既有主线编译错误（测试替身未补齐此前主线新增的 `runtimeSourcePaths` 命名参数），本切片未修改 `WorkbenchArchivePort.pack` 且遵守严格 6 文件边界未触碰既有测试文件。
- **静态红线**：`streaming_archive_panel.dart` 与 `offline_media_relink_panel.dart` 均使用 `package:material_ui/material_ui.dart`，零 `import 'dart:io'`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零 `Color(0x...)`、零 `DateTime.now`、零 `Timer.`。

## 诚实边界

限云端 Linux 静态检查与串行单测口径；本刀未接线桌面宿主（`NativeWorkbenchArchivePort` / `main.dart`），未宣称桌面宿主开关或原生递归扫描已接线，不宣称云草稿箱、直连 RTC、物理真机验收、付费接口、商店发行、六端全量完成或 PEC 达成。
