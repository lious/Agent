# 组 B #1（PEC）：产品预览与导出快照接入复合片段内部配置（R2）

- 状态：R2（已闭合音频与跨端共同指出的 1 项节目音频 `clipRetimeByClipId` 对称性必改项及跨端非阻塞提醒），待 4/4 复核；获 4/4 同意前不编码。
- R1 → R2 修订摘要：①（必改 #1，音频 + 跨端）同步扩展预览节目音频准备 `P:712-715`（复用 `P:695-697` 已序列化的 `project`，自动对齐 `:726` 指纹与 `:772-788` `prepareProgramAudio`；`P:708-711` 增益曲线保持仅根片段与 `C:1656-1661` 对称）以及导出无固定任务回退 `C:1902-1905`（复用 `workbenchProgramDocument?.call() ?? _nleDocumentIfPresent()`），彻底消除纯音频/内部音频叶子重定时在预览与导出之间的 PEC 分裂，并在 T3 补齐纯音频复合片段预览/导出对称拒绝断言；②（非阻塞采纳）§3.1.1 明确跳过非 `List` 的 `tracks`/`items` 并妥善处理缺失根序列 ID；§5 补充披露 `exportCloneTimelineFromSession()` 更早解析文档对畸形文档的影响，以及经 `snapshotBytes` 还原的历史子序列不在当前 `sequences` 遍历范围内。
- 分支：`feat/studio-foundation-20261125`；基线 `ae05c761283da352c1f0b1298b49441eaadf31e6`，`main` 为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。不合入 `main`。
- 前置：`2df4ed148653ffbe54f05662d5efc6a45e55e238` 的单层复合片段调色 R2，已由 `44694f1e`..`9148e58a` 实现。
- 下文 `P` = `packages/studio_editor_ui/lib/program_compositor_monitor.dart`，`C` = `packages/studio_editor_ui/lib/professional_workbench_controller.dart`。

## 1. 问题与商业价值

剪映用户会先给素材调色、加蒙版或变速，再创建复合片段。当前先调色再建复合片段，产品路径会丢掉内部调色；同样，内部无效 LUT、蒙版、调节层和变速守卫也会被绕过。本切片让两个产品入口用同一集合读取内部配置。

审计基线中的全部逐片段快照映射：

| 映射 | 产品预览 | 产品导出 | 本切片 |
| --- | --- | --- | --- |
| `clipColorGradesByClipId` | P:612-615 | C:1631-1636 | 扩展 |
| `clipMotionMasksByClipId`（蒙版与动效/变换合并存储，无独立 `clipMasksByClipId` / `clipMotionFxByClipId`） | P:616-619 | C:1637-1642 | 扩展 |
| `clipAdjustmentLayersByClipId` | P:620-623 | C:1643-1648 | 扩展 |
| `clipRetimeByClipId`（含倒放、定格、`preservePitch`） | P:624-627（视频快照）与 P:712-715（节目音频准备） | C:1649-1654（冻结导出）与 C:1902-1905（无固定任务回退） | 扩展（四处对称） |
| `mediaVersionsByClipId` | P:591-594 | C:1619-1622 | 不变；直接来自 `WorkbenchClip.assetId` |
| `clipGainsByClipId` | P:601-604 | C:1624-1626 | 不变；直接来自会话静态增益 |
| `trackGainsByTrackId` | 音频准备 P:700-702 | C:1628-1630 | 不变；按轨道存储 |
| `clipAudioGainCurvesByClipId` | 独立音频准备 P:708-711 | C:1656-1661 | 不变（预览/导出对称保持仅根片段）；见 §5 |
| 字幕条目、字体、`captionMotionByCaptionId` / `captionStylesByCaptionId` / `captionWordsByCaptionId` | P:575-600 | C:1614-1618、:1623、:1686-1713 | 不变；来自项目文档 |
| 顶层 `clips`、`programEffects`、音频混音及其他任务参数 | P:579-585、:605-611 | C:1600-1613、:1655、:1662-1670 | 不变；不把内部片段加入顶层时间线 |

## 2. 现状与改动范围

- `editorial_apply.dart:544-550` 复制原内部片段，仅更新 `trackId` 与 `timelineRange`，保留原 ID。复合片段引用子序列的真实字段是 `source['kind'] == 'sequence'` 与 **`source['id']`**（:576-585、:656-660），不是 `source['sequenceId']`。
- `professional_nle_adapter.dart:1057-1120` 只把根序列片段发布到 `session.clips`；:1111-1116 以 `...data` 提交专业数据，替换 `nleDocument` 并保留其余专业数据。
- 专业配置集中存于 `_professional['clips']`，键为片段 ID；`workbench_session.dart:779-787` 的 `professionalData` 是深拷贝，`professionalPanelPreview` 是实时预览。调色提取器 `clip_color_grade.dart:105-116` 按传入的 `clipIds` 过滤；因此配置仍在，只是快照未读取。两个构建器不另设逐项 `clipColorGrade(clipId)` / `clipMask(clipId)` 调用。
- `clip_retime.dart:55-85` 表明没有独立的产品快照 `clipPreservePitchByClipId`；保调与倒放、定格同在 `clipRetimeByClipId`。
- P 预览在 P:568-570 读取 `widget.session.professional.nleDocument.toJson()`；根序列读取方式见 P:114-126、:194-205。C 在 :1966-1976、:15787-15797 以相同文档结构选取序列。
- 导出开始时 C:1682 使用 `workbenchProgramDocument?.call() ?? _nleDocumentIfPresent()`，随后写入 `projectDocument` 并冻结（:1715-1727）。C:1916-1943、:2000-2046 的冻结导出读取已存映射，原样传递。
- P:31 已导入 C，并复用 C:45 定义的 `extractMappedClipAudioGainCurvesByClipId`；C 不因此反向依赖预览页面。
- `docs/plans/HANDOFF.md` 前 35 行：当前账号登记的下一步正是本切片，无进行中独占文件；另一账号认领美工、字幕侧栏、快捷键与画布交互文件，与 P、C 零重叠。
- 文件范围：修改 P、C；新增 `packages/studio_editor_ui/lib/reachable_document_clip_ids.dart` 和 1 份新测试。零 `pubspec.yaml`、零新增 `dart:io`、零 UI/文案/Key/布局改动、零既有测试修改。

## 3. 设计

### 3.1 共享纯 Dart 辅助函数

新建无 Flutter 依赖的 `reachable_document_clip_ids.dart`，仅导入已有依赖 `package:studio_document/studio_document.dart`（:21 已导出 `nest.dart`；异常类型若需 `studio_contracts` 则使用包内已有依赖）。P、C 各自导入，不新增循环依赖。

```dart
Set<String> collectReachableDocumentClipIds(
  Map<String, dynamic>? nleDocument,
  Iterable<String> rootClipIds,
)
```

1. 初始化有序集合为 `rootClipIds.toSet()`，传入 `session.clips.map((c) => c.id)`。`nleDocument == null` 或 `sequences` 不是非空列表时，直接返回该集合。
2. 按 `rootSequenceId` 选择根序列；根 ID 缺失或未匹配时回退到第一个序列，与 P:114-126 一致。
3. 遍历 `sequences[].tracks[].items[]`（:3235-3245 同样使用此结构），所有轨道类型都遍历，包括视频与音频。跟随 `item['source']` 中 `kind == 'sequence'` 的 `source['id']`。
4. 根序列片段保持由调用方 `rootClipIds` 决定；只额外收集从根可达的**子序列**片段 ID，包含中间复合片段自身。这样无嵌套工程的快照完全不变。若根反查到某一会话片段是复合片段，按文档链接继续展开。
5. 不按播放头、启用状态或静音过滤，避免非活动配置在后续帧绕过守卫。跳过非字符串 ID 及非 Map 结构项；缺失子序列不自行创建内容，交由既有文档/投影校验报错。
6. 共享子序列只重复收集去重后的 ID；不可达孤立序列的配置绝不加入。
7. 深度沿用 `NestResolver.maxDepth = 8`（`nest.dart:24-60`，根深度为 1，`depth > 8` 抛 `NEST_DEPTH`）。为正确发现环，使用活动路径检测环并透传既有 `NEST_CYCLE`；为发现经较长路径才超深的共享子序列，记录每个序列已访问的最大深度。遍历为只读，不修改文档。
8. 只有确认根序列至少存在一个序列引用后才继续构建遍历索引；保持预览每帧构建快照的开销与工程规模线性相关。

### 3.1.1 遍历实现约束

- 根序列的类型检查与既有函数一致；根回退到非 Map 的首项时返回原根集合，交由既有渲染校验处理。遍历中跳过非 `List` 的 `tracks` / `items`，并在缺失根序列 ID（`rootSequenceId` 为空或非字符串）时以首序列自身的 `id`（若为非空字符串）作为活动路径起点。
- 对每条序列引用边，先判断目标是否位于当前活动路径：是则为环，抛既有 `NEST_CYCLE`；不是则检查目标深度是否大于 8，超过即抛既有 `NEST_DEPTH`。
- 非环的共享序列若本次深度不大于已记录深度，停止向下重复遍历；若本次更深，则继续检查以发现更长路径上的超深问题。
- 退出每个序列时从活动路径移除该序列，保证钻石形共享嵌套不被误判为环。
- 不设置「遍历到 8 层后静默停止」的行为，避免错误文档被导出为缺少配置的快照。

### 3.4.1 兼容性不变量

- 每个构建函数只计算一次扩展集合，四个提取器共享结果；不把 `clipIds` 设为 null，因为提取器会因此读取所有专业配置，包括已删除或不可达片段。
- 同一 ID 若同时存在于根集合和子序列，集合自然去重，配置值仍只有一份。
- 导出侧保留各提取器后接 `?? <String, Map<String, dynamic>>{}` 的写法，预览侧保留提取器原返回值。
- 不改变导出任务中 `clips` 列表、片段数量、媒体版本或付费标记，避免影响时间线长度、媒体绑定及计费相关判断。

### 3.2 接入产品预览

- 在 P:568-590 之间计算一次 `effectClipIds = collectReachableDocumentClipIds(projectJson, clips.map((c) => c.id))`，复用已序列化的 `projectJson`。
- P:614、:618、:622、:626 四处改为传入同一个 `effectClipIds`；数据源仍为 `widget.session.professionalPanelPreview['clips']`，保留面板实时预览与取消行为。预览仍不设置 `fixedProjectJson`（P:607-608）。
- **预览节目音频 `clipRetime` 对称接入（R2 必改 #1）**：在 P:712-715 复用 P:695-697 已序列化的 `project`，将 `extractClipRetimeByClipId` 的 `clipIds` 同步改为 `collectReachableDocumentClipIds(project, clipIds)`，使 `:726` 指纹与 `:772-788` `prepareProgramAudio` 自动与导出侧一致（P:708-711 的 `clipAudioGainCurves` 仍保持仅根片段，与 C:1656-1661 对称）。

### 3.3 接入产品导出与冻结

- C 使用与 C:1682 完全相同的文档：`workbenchProgramDocument?.call() ?? _nleDocumentIfPresent()`。两者都无文档时传 null，返回原根集合；不改用 `liveProgramDocument`，避免冻结字幕/画面所用文档与效果集合不一致。
- 将 C:1597-1671 的构建逻辑提取为接收已解析文档 JSON 的私有方法；公开 `exportCloneTimelineFromSession()` 自行解析文档后调用它。`bindExportCloneForExportStart` 只解析、序列化一次文档，把同一 JSON 同时用于私有构建和写入 `payload['projectDocument']`（C:1678-1687）。保留该文档无效时的既有异常。
- C:1634、:1640、:1646、:1652 四处传入同一扩展集合；保留导出空值为空 Map 的既有行为。
- C:1858-1906 的任务固定音频/变速克隆优先读取已冻结内容；**无固定任务时的 `_clipRetimeForExportJob` 回退（C:1902-1905，R2 必改 #1）**同步传入 `collectReachableDocumentClipIds(workbenchProgramDocument?.call() ?? _nleDocumentIfPresent(), {for (final c in session.clips) c.id})`，保持固定任务与回退路径完全一致（C:1877-1880 的增益曲线回退保持仅根片段不变）。已冻结的旧导出任务不重新计算。任务开始后修改工程，不影响已冻结导出。

### 3.4 链接组、重复与内部配置

- 创建复合片段时，视频与音频复合片段会新建 `linkGroupId`（`editorial_apply.dart:609-624`）；内部原片段整体克隆，保留其原有链接字段。
- 集合只沿序列引用遍历，**不沿 `linkGroups` 扩展**，防止把不可达片段带入快照。两个根复合片段引用同一子序列时，同一个叶子 ID 只出现一次。
- 内部片段在专业数据中的非空配置原样交给既有提取器，不复制到外层复合片段，不删除或迁移 `_professional['clips']`。已删除或不可达片段的残留配置继续排除。撤销复合、拆解复合后重新计算集合，原 ID 配置仍可读取。

## 4. Fail-Closed 边界

- 内部叶子无效 LUT：预览与导出都传递配置，由 SDK 抛 `CLIP_COLOR_GRADE_LUT_INVALID`；无效调节层抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
- 内部蒙版、动效/变换、内部或直接附加调节层、快照变速、倒放、定格：均传递后沿用 SDK 的 `UNSUPPORTED_EDIT_TECHNIQUE / NEST_SNAPSHOT_EFFECT_UNSUPPORTED`（记为 `N`）。
- 仍仅渲染单层透明内部背景复合片段：内容层 `pathClipIds.length == 2`。收集集合会覆盖可达的更深序列，但不会开放更深渲染；`length > 2` 且带相关效果时仍由 SDK 在采样前拒绝。
- 默认新建复合片段的内部背景 `[0,0,0,1]`：若叶子带调色，两条产品路径均明确拒绝，而不是静默输出未调色画面；`[0,0,0,0]` 放行。
- 内部转场继续 `NEST_TRANSITION_UNSUPPORTED`；Web 导出继续 `WEB_WASM_EXPORT_NEST_UNSUPPORTED`，字幕继续 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`。Web 预览守卫不变。
- 失败时不返回部分帧，不回退为根片段快照，不丢弃无效配置后继续导出。

## 5. 诚实边界

- 0-LSB 仅指桌面/SDK 中，单层、内部背景 `[0,0,0,0]` 的复合片段，在 `S1ProgramCompositor` 预览与 `encodeS1ProgramFrameSequence` 编码前 RGBA 的宽、高及全部字节一致；不代表有损 MP4 编码后或 Web 逐字节一致。不新增片段调色关键帧插值。
- 由于创建复合片段默认生成 `[0,0,0,1]` 内部背景，本切片对多数新建复合片段的直接效果是把静默丢效果改为明确报错。默认黑背景的内部调色仍需后续多层合成切片。
- 音频（R2 必改 #1 对齐）：`clipRetimeByClipId` 在视频预览（P:624-627）、节目音频预览准备（P:712-715）、冻结导出（C:1649-1654）与无固定任务导出回退（C:1902-1905）四处严格对称，均包含可达内部音频叶子的重定时/倒放/定格/保调配置，确保内部音频重定时在预览与导出两端对称触发 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 而不出现预览静默放行、导出报错的 PEC 分裂。`clipAudioGainCurvesByClipId`（P:708-711、C:1656-1661、C:1877-1880）与混音页离线提取（C:3389-3405）保持仅根片段不变，不承诺内部音频增益曲线新支持。
- 文档解析时机与历史快照披露（R2 非阻塞补充）：`exportCloneTimelineFromSession()` 新增解析文档步骤后，畸形存储文档会更早抛出既有文档异常；此外，音频经 `snapshotBytes` 还原的历史固定子序列不在当前文档 `sequences` 遍历范围内。
- `mediaVersionsByClipId` 与静态 `clipGainsByClipId` 来自会话对象，内部片段已不在会话根列表中，不能仅靠扩大 ID 集合补出；本切片不伪造这些值。
- 既有测试若因扩展快照而失败，停止并提交修订规划，不直接修改既有测试。

### 5.1 编码前复核

- 若远端在审核期间修改了 P、C 或 SDK 嵌套守卫，先比对本稿涉及的行与语义；仅行号变化时按实际位置接入，行为变化则提交修订复审。
- 编码时确认共享辅助文件在 Flutter Web 目标可编译，且新增文件中没有 `dart:io`。

## 6. 验收测试

新增 `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart`。使用真实编辑操作创建复合片段，并通过产品预览 `ProgramCompositorMonitor` 与 `exportCloneTimelineFromSession()` / `bindExportCloneForExportStart()` / `debugExportComposeSnapshot()` 取得快照；不手工拼接叶子供被测快照。

- **T1**：先设置叶子 LUT、色轮、HSL 或曲线，再创建复合片段；断言内部 ID 不变、专业数据仍保留该键、两侧快照都含内部调色。将内部背景设为透明后，两侧驱动 SDK，叶子→外层调色→根调节层结果 0-LSB 一致。
- **T2**：外层单独调色、内外同时调色、取消面板实时预览；比较四个映射 `clipColorGradesByClipId`、`clipMotionMasksByClipId`、`clipAdjustmentLayersByClipId`、`clipRetimeByClipId` 在两侧的内容（允许空 Map 与 null 视为等价）。
- **T3**：内部视频叶子分别带无效 LUT、蒙版、动效、内部调节层、倒放、定格；断言两侧快照均含配置，且预览与导出以相同 `StudioException.code` 拒绝（单轨、多轨底轨、多轨上轨均在采样前失败，不返回部分帧）。**同步覆盖纯音频复合片段（R2 必改 #1）**：内部音频叶子带倒放、定格或 `preservePitch` 时，断言预览节目音频准备（`P:712-715` / `prepareProgramAudio`）与导出（固定任务及无固定任务回退 `_clipRetimeForExportJob`）传入完全一致的 `clipRetimeByClipId` 并对称触发 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
- **T4**：视频与音频轨道、共享子序列、递归三层（只收集、渲染仍拒绝）、孤立序列、已删除片段残留配置。跨不可达序列的链接组不扩大集合。环与超深文档明确报错。
- **T5**：默认 `[0,0,0,1]` 内部背景且叶子有调色时，两侧均报 `N`；透明背景半透明复合片段的透明度只应用一次。
- **T6**：`nleDocument == null` 返回原集合；无嵌套工程的全部快照与原行为一致；根 ID 缺失回退首序列；导出工作台文档优先于存储文档。冻结导出后修改实时工程，冻结快照不变。撤销或拆解复合后配置仍可读。
- **T7 回归**：`packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`、`packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`、嵌套与调色相关测试、`clip_preserve_pitch_program_audio_pec_20261231_test.dart`、`group_b_pec_native_transition_retime_20261231_test.dart`、`u3` 守卫；对修改文件运行 `dart analyze`。

## 7. 文件边界与发布

- 允许修改：P、C。允许新增：`packages/studio_editor_ui/lib/reachable_document_clip_ids.dart`、§6 的新测试。除独立接力台账外不改其他文件。
- 不改 SDK、文档格式、C++/WASM、Web、音频 DSP、`pubspec.yaml` 或永久诚实锁。回滚上述文件即可，无需迁移工程。
- 4/4 同意后才编码。开工与推送前均 `git fetch`，核对并发提交；重叠文件先合并再重测，禁止覆盖。台账更新保留另一账号内容。
- 验证通过后仅推送 `feat/studio-foundation-20261125`，不合入 `main`。
- 后续切片：默认不透明内部背景的逐层调色、递归/多叶子复合片段渲染、内部音频增益曲线与保调对齐。
