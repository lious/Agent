# 组 B 规划：专业工作台智能字幕面显式源字幕区间裁切接线

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方审核**。修订自 R1 `docs/plans/group-b-source-caption-range-crop-20261229.md`（远端 `9406cc74`）。只写规划，未修改产品代码，未推送。须经 **字幕导出、音频、跨端、美术设计 4/4** 全部审核同意后方可编码。
- **源码基线**：远端 `origin/feat/studio-foundation-20261125` 顶端 `f47bc17f7f21abdde49cd12eda6389e5beb40bd9`（仅更新 `docs/plans/HANDOFF.md`，产品与测试代码与 `776e1bd2213f18ca13ebb2c61c124130bf5b8ccd` 一致）。`origin/main` 保持 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`。
- **任务来源**：`docs/studio/closed-items-assignment-20261210.md`（字幕导出关闭项「源字幕区间裁切」）、`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`。
- **沿用的已通过显式合同（不新造裁切规则，不新造拒绝码）**：
  - 分配与口径：`docs/studio/closed-items-assignment-20261210.md:12,35`、`docs/studio/CURRENT-PROGRESS.md:12,92,107`（原仓库外 `/workspace/studio-closed-items-commercial-plan/plan.md` §4.1 在本机不存在，且进度记录已明确以其审核通过的显式合同为准）。
  - 文档层合同实现：`packages/studio_document/lib/explicit_source_caption_crop.dart`（含 G3 变速曲线对齐 `docs/studio/plan/caption-motion-and-speedcurve-crop-plan-20261217.md` 与字幕 PEC 扩展表同步 `docs/plans/group-b-caption-pec-20261228-r3.md:19,45,159-165,197`）。
  - SDK 只读确认预览合同：`packages/studio_sdk/lib/explicit_source_caption_crop_preview.dart`（纯 Dart、无 `dart:io`，镜像关闭项方案 §4.1 确认信息）。
  - 历史参考实现（旧开发壳）：`packages/studio_editor_ui/lib/studio_editor_ui.dart:2865-3025` 与 `packages/studio_editor_ui/test/explicit_source_caption_crop_ui_test.dart`。

---

## 一、现状核对（对照远端 `f47bc17f7f21abdde49cd12eda6389e5beb40bd9`）

### 1.1 底层合同、确认预览与旧开发壳已就位

1. **文档层显式裁切算法与命令（`packages/studio_document`）**：
   - `packages/studio_document/lib/explicit_source_caption_crop.dart:13-45,66-351` 实现 `applyExplicitSourceCaptionCrop`：
     - 坐标语义（L60-65）：`removeStart` 与 `removeDuration` 是相对宿主片段 `sourceRange.start` 的偏移，与源锚定字幕 `anchor.range` 同一坐标系；必须显式传入 `confirmed: true` 才会写入；不调用 `applyCaptionIntervalEdit`，普通区间编辑保持对源锚定字幕整组拒绝 `ANCHOR_OUT_OF_RANGE`。
     - 3 类无拒绝码拒绝（L13-17,82-84,94-96,120-122）：`notConfirmed`、`notSourceAnchored`、`noSourceIntersection`，返回原文档不变，不新造错误码。
     - 6 类已有拒绝码拒绝（抛出 `StudioException`）：`REF_NOT_FOUND`（L90,101）、`TIME_MAP_MISMATCH`（L104，非正线性速率）、`SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`（L107-109，宿主挂有 `studio.fx/speedCurve`）、`INVALID_TIME_RANGE`（L112，时长 `<= 0`）、`FIELD_LOCKED`（L129，字幕轨已锁定）、`DUPLICATE_ID`（L203，中间拆分新 id 冲突）。
     - 4 种裁切形态（L21-26,189-219）：`trimmedStart`、`trimmedEnd`、`split`（生成 `rightCaptionId`）、`croppedEmpty`（整条裁空删除）。
     - 扩展表与词级时间一致（L221-351，按 `group-b-caption-pec-20261228-r3.md`）：`split` 时右半段继承 `studio.caption_motion.v2` 与 `studio.caption_style.v1`，词级时间 `studio.caption_words.v1` 先把源切口投影为字幕本地时间线时间再裁切并重排索引；`croppedEmpty` 时同步清理三张扩展表。
   - `packages/studio_document/lib/edit_algebra.dart:2242-2260,2630-2656,2681,2991` 已注册 `ExplicitSourceCaptionCrop extends EditOperation`：当 `result.applied == false` 时返回 `before`（不写命令历史）；当 `result.applied == true` 时为变动的字幕条目与序列分配新 `version`。
2. **SDK 只读确认预览（`packages/studio_sdk/lib/explicit_source_caption_crop_preview.dart:1-192`）**：
   - 只依赖 `package:studio_contracts/studio_contracts.dart` 与 `package:studio_document/studio_document.dart`，**不含 `dart:io`**，Web 可直接导入。
   - `buildExplicitSourceCaptionCropPreview` 在不修改文档与撤销历史的前提下，产出：`captionId`、`text`、`beforeSourceRange`、`beforeTimelineRange`、`removeSourceRange`、`canApply`、`shape`、`afterPieces`（每段含 `captionId`、`sourceRange`、`timelineRange`）、`splitWarning`（中间拆分为两条时的显式警告）、`refusal` / `refusalCode` / `refusalMessage`。
3. **旧开发壳对话框（`packages/studio_editor_ui/lib/studio_editor_ui.dart:2865-3025`）**：
   - 仅挂在旧 `StudioWorkspace` 开发壳中，且 `studio_editor_ui.dart:56` 导入 `dart:io`、L62 导入 `package:studio_sdk/studio_sdk.dart`（该 barrel 自身在 `packages/studio_sdk/lib/studio_sdk.dart:34` 导入 `dart:io`），**不能被 Web 或专业工作台直接导入**。

### 1.2 专业工作台智能字幕面的实际缺口（缺口仍未关闭）

1. **专业智能字幕面无任何显式源区间裁切入口**：
   - 专业工作台智能字幕面由 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1481-1534`（`WorkbenchRightRailKind.smartCaptions`）、L197（`WorkbenchWorkspacePreset.captions => '动态字幕'`）、L354（`CompactBottomCategory.text => '动态字幕'`）及 L1583-1623（`pro-tab-动态字幕`）共同渲染 `ProfessionalInspector(controller: session.professional, tab: '动态字幕', ...)`。
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:486-533` 与 `_caption`（L1195-1375）以及折叠面板 `CaptionTimelineDeliveryPanel`（`packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart:120-715`）均**未**提供源锚定字幕筛选/选中的「源区间裁切」按钮与确认流。
2. **专业适配器缺少显式源区间裁切方法**：
   - `packages/studio_editor_ui/lib/professional_nle_adapter.dart` 仅在 L2915 注释说明画面裁切 `SetClipCrop` 不触碰 `ExplicitSourceCaptionCrop`，没有封装 `previewExplicitSourceCaptionCrop` 与 `explicitSourceCaptionCrop`。
   - 现有通用入口 `_runInspectorEdit`（`professional_nle_adapter.dart:2060-2088`）在 `after.canonicalJson == before.canonicalJson` 时返回 `InspectorEditOutcome.ok('...（无变化）')`（L2077-2079）。若直接把 `ExplicitSourceCaptionCrop` 塞给 `_runInspectorEdit`，三种无拒绝码拒绝（`notConfirmed`、`notSourceAnchored`、`noSourceIntersection`）会被误报成 `ok（无变化）`，无法给出诚实的拒绝说明。
3. **已有文档/条带口径矛盾（须在规划阶段透明记录）**：
   - `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart:32` 与 `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart:33` 的 `permanentHonestyLocks` 仍写 `'sourceCaptionCropClosed=true'`，且被单测 `caption_bilingual_sidecar_audit_c18_20261225_test.dart:90` 与 `caption_sidecar_import_merge_c19_20261225_test.dart:95` 逐字断言。
   - 本切片不改动 C18/C19 旁路审计条带及其既有单测（避免在单切片里破坏既有旁路交付门禁断言），将该口径差异明确列为后续审定项：若四方审核要求同步更新这两条声明，则在后续独立清理切片中统一调整。本 R2 仍不改这两处。

---

## 二、方案设计

### 2.1 专业工作台适配器接线（`packages/studio_editor_ui/lib/professional_nle_adapter.dart`）

在 `ProfessionalInspectorSliceBAdapter` 上新增两个只面向显式源字幕裁切的方法，**只导入 Web 安全的 `package:studio_sdk/explicit_source_caption_crop_preview.dart`**，不导入 `studio_sdk.dart` 或 `studio_editor_ui.dart`：

1. **只读预览方法 `previewExplicitSourceCaptionCrop`**：
   ```dart
   ExplicitSourceCaptionCropPreview previewExplicitSourceCaptionCrop({
     required String captionId,
     required doc.Q removeStart,
     required doc.Q removeDuration,
   })
   ```
   - 直接对当前 `nleDocument` 调用 `buildExplicitSourceCaptionCropPreview(nleDocument, captionId: captionId, removeStart: removeStart, removeDuration: removeDuration)`。
   - 纯只读：不写 `nleDocument`，不调用 `_publish`，不增长撤销栈。
2. **显式执行方法 `explicitSourceCaptionCrop`**：
   ```dart
   ({
     bool ok,
     String message,
     String? errorCode,
     doc.ExplicitSourceCaptionCropRefusal? refusal,
     doc.ExplicitSourceCaptionCropShape? shape,
     String? rightCaptionId,
   }) explicitSourceCaptionCrop({
     required String captionId,
     required doc.Q removeStart,
     required doc.Q removeDuration,
     required bool confirmed,
     String idPrefix = 'pro-src-crop',
   })
   ```
   - 校验与执行流程：
     1. 读取 `final before = nleDocument;`。
     2. 在 `try` 中调用 `doc.applyExplicitSourceCaptionCrop(before, captionId: captionId, removeStart: removeStart, removeDuration: removeDuration, confirmed: confirmed, newId: () => '$idPrefix-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}')`。
     3. **若 `!result.applied`**（无拒绝码拒绝：`notConfirmed` / `notSourceAnchored` / `noSourceIntersection`）：
        - 不调用 `_publish`，不写文档，不推入撤销历史；
        - `errorCode` 保持 `null`（绝不新造拒绝码），`refusal` 返回对应枚举，状态栏写入与 `explicit_source_caption_crop_preview.dart` 一致的中文诚实拒绝说明。
     4. **若捕获 `StudioException e`**（已有拒绝码拒绝：`REF_NOT_FOUND` / `TIME_MAP_MISMATCH` / `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE` / `INVALID_TIME_RANGE` / `FIELD_LOCKED` / `DUPLICATE_ID`）：
        - 不调用 `_publish`，不写文档，不推入撤销历史；
        - `errorCode: e.code`，`refusal: null`，状态栏写入含 `e.code` 的中文拒绝说明。
     5. **若 `result.applied == true`**：
        - 按 `edit_algebra.dart:2639-2655` 同样规则更新发生变化的字幕条目与序列 `version`（或直接再通过确定性 `newId` 走 `doc.applyEdit(before, doc.ExplicitSourceCaptionCrop(...))` 获得已递增版本的 `ProjectDocument`——**实现时优先复用 `doc.applyEdit` 保证版本递增逻辑单一来源**：先用 `result.rightCaptionId` 或同一预分配 `rightId` 传给 `doc.applyEdit`，避免手写双份版本递增代码）。
        - 调用一次 `_publish(after, okMsg, operation: 'ExplicitSourceCaptionCrop', baselineDocument: before)`，并调用 `syncExportCaptionsHaveMotion()` 同步导出侧动效标记。
        - 返回 `ok: true`、`shape: result.shape`、`rightCaptionId: result.rightCaptionId`。

### 2.2 专业智能字幕面显式用户路径（新增独立 Web 安全组件 `packages/studio_editor_ui/lib/caption_source_range_crop_panel.dart`）

挂载位置：`packages/studio_editor_ui/lib/professional_workbench_panels.dart:486` 的 `'动态字幕'` 分支中，置于 `..._caption(context, c)` 与 `InspectorCaptionStyleControls(controller: c)` 之后、折叠面板之前（默认展开可见，无需在折叠区里翻找，从而同时覆盖 `WorkbenchRightRailKind.smartCaptions`、`pro-tab-动态字幕`、`WorkbenchWorkspacePreset.captions` 与移动端 `CompactBottomCategory.text`）。

严格遵守已通过显式路径：**「选中一条源锚定字幕 → 打开源区间裁切 → 查看预览并确认 → 执行裁切」**：

1. **字幕条目列表与选中态**：
   - 读取 `controller.nleDocument.toJson()['captions']` 中的全部时间线字幕（按 `timelineRange.start`、再按 `id` 排序），每条展示 `id`、文本摘要、时间线区间与锚点类型标签（`source` / `clipLocal` / `absolute`）。
   - 所有条目按钮满足 `minWidth >= EditingBayTokens.minTouch (48)`、`minHeight >= EditingBayTokens.minTouch (48)`。
   - 若草稿切换、撤销/重做或外部编辑导致先前选中的 `captionId` 不再存在于 `nleDocument`，自动清除失效选中态，避免陈旧引用。
2. **「打开源区间裁切」触发按钮（Key：`pro-caption-source-crop-open`）**：
   - 尺寸 `>= 48×48`。
   - **仅当当前选中字幕存在且 `anchor.kind == 'source'` 时可点击**；未选中字幕、或选中的是 `clipLocal` / `absolute` 字幕时禁用，并在旁侧给出诚实提示：「仅源锚定（source）字幕支持显式源区间裁切；非显式时间线编辑仍整组拒绝 `ANCHOR_OUT_OF_RANGE`」。
3. **显式确认对话框（Key：`pro-caption-source-crop-dialog`）**：
   - 仅由用户点击 `pro-caption-source-crop-open` 打开，**不在输入变更、切换选中或页面挂载时自动执行裁切**。
   - 两个输入框（均沿用源锚定坐标系：相对宿主 `sourceRange.start` 的毫秒）。`Q` 是有理秒，不是毫秒。输入的整数毫秒必须按旧开发壳同一换算变成 `Q`：`Q.of(ms, 1000)`。不得把毫秒整数直接当作 `Q.of(ms)` 传入预览或执行。
     - `pro-caption-crop-remove-start-ms`：拟去掉源区间起点（ms，默认取 `anchor.range.start` 对应毫秒，算法与旧壳一致：`(start.n * 1000) ~/ start.d`）；
     - `pro-caption-crop-remove-duration-ms`：拟去掉源区间时长（ms，默认取 `anchor.range.duration / 2` 对应毫秒，至少 1ms）。
     - 起点不是非负整数，或时长不是整数时，不调用预览，显示「请输入合法的非负起始毫秒与时长毫秒。」，并禁用「确认裁切」。
     - 时长是整数但小于等于 0 时，也不调用 `buildExplicitSourceCaptionCropPreview`。该预览在进入合同拒绝之前执行 `TimeRange(removeStart, removeDuration)`（`explicit_source_caption_crop_preview.dart:99`），而 `TimeRange` 在时长 `<= 0` 时抛出 `StudioException('INVALID_RANGE')`（`time.dart:99`），不是合同拒绝码 `INVALID_TIME_RANGE`。弹窗不得让这个异常冒出来。此时显示诚实拒绝，文案包含 `INVALID_TIME_RANGE`，并禁用「确认裁切」。不新造拒绝码，也不把 `INVALID_RANGE` 展示给用户。
     - 直接调用适配器 `explicitSourceCaptionCrop` 时，仍由 `applyExplicitSourceCaptionCrop` 对时长 `<= 0` 抛出 `INVALID_TIME_RANGE`。这一条不改文档层合同。
   - 每次输入变更只调用只读 `controller.previewExplicitSourceCaptionCrop(...)`，实时展示 §4.1 合同要求的全部确认信息：
     - 字幕编号（`preview.captionId`）、原文（`preview.text`）；
     - 裁切前源区间（`beforeSourceRange`）与裁切前时间线区间（`beforeTimelineRange`）；
     - 拟去掉源区间（`removeSourceRange`）；
     - 若 `!preview.canApply`：展示 `preview.refusalMessage`（Key：`pro-caption-crop-preview-refusal`），**禁用「确认裁切」按钮**；
     - 若 `preview.shape == croppedEmpty`：明确提示「裁切后：整条字幕裁空删除（撤销可恢复）」（Key：`pro-caption-crop-preview-after`）；
     - 若 `preview.shape == split`：明确展示 `preview.splitWarning`（Key：`pro-caption-crop-preview-split-warning`）及拆出后的左右两段 `sourceRange` 与 `timelineRange`；
     - 若 `trimmedStart` / `trimmedEnd`：展示保留段的 `sourceRange` 与 `timelineRange`。
   - 对话框底部两个 `>= 48×48` 按钮：
     - 「取消」（Key：`pro-caption-crop-cancel`）：关闭对话框，文档与撤销历史零变化；
     - 「确认裁切」（Key：`pro-caption-crop-confirm`）：仅在输入合法且 `preview != null && preview.canApply` 时启用；点击后返回确认区间，并在真正写入前对当前 `controller.nleDocument` 执行 `controller.explicitSourceCaptionCrop(..., confirmed: true)`。
   - 若在对话框打开期间文档状态发生变化（例如草稿切换、字幕被删除或字幕轨被锁定），`explicitSourceCaptionCrop` 会按当前文档实时校验并诚实拒绝（`REF_NOT_FOUND` / `FIELD_LOCKED` / `notSourceAnchored` 等），绝不写入错误文档。
   - 结果状态区使用 `Semantics(liveRegion: true)`（Key：`pro-caption-source-crop-status`），播报裁切成功（含形态与新段 id）或拒绝原因。

### 2.3 非显式路径的拒绝行为（严禁静默裁切）

本切片**不修改**任何非显式路径的保护逻辑，并在定向测试中做回归守卫：

- **普通时间线编辑**：`MoveClips`、`SplitClip`、`TrimClip`（含 leave-gap 与 ripple）、`RippleDelete`、`PasteClips`、`Overwrite` 等凡会裸露或跨越源锚定字幕源窗口的操作，继续整组拒绝 **`ANCHOR_OUT_OF_RANGE`**，文档保持不变。
- **画面裁切**：检查器基础面板的画面裁切继续仅走 `SetClipCrop`（`professional_nle_adapter.dart:2915`），绝不触碰源字幕。
- **字幕普通编辑 / ASR / 侧车导入 / 体检自动修复**：不调用 `ExplicitSourceCaptionCrop`，不静默裁切或丢弃源锚定字幕。
- **未确认调用**：直接调用 `explicitSourceCaptionCrop(..., confirmed: false)` 或在确认弹窗点「取消」时，返回 `notConfirmed`（无错误码），文档不变、撤销栈不变。
- **音频与宿主片段边界**：源字幕区间裁切只更新 `captions`、三张字幕扩展表及对应 `version`，**绝不修改**宿主视频/音频片段的 `sourceRange`、`timelineRange`、`gainDb`、`muted`、音频总线或响度/限幅设置。

---

## 三、撤销 / 重做（Undo / Redo）作为单一事务步

- `explicitSourceCaptionCrop` 仅在 `result.applied == true` 时调用**一次** `_publish(after, ..., operation: 'ExplicitSourceCaptionCrop', baselineDocument: before)`，底层走 `session.commitProfessional(...)`（`professional_nle_adapter.dart:495-527`），将本次裁切（无论 `trimmedStart`、`trimmedEnd`、`split` 生成新段并继承动效/样式/词级时间，还是 `croppedEmpty` 删除原字幕并清理扩展表）记为**一步撤销 / 重做**。
- 撤销一步（`session.undo()`）：完整恢复裁切前的字幕条数、原 `anchor.range`、`timelineRange`、以及 `studio.caption_motion.v2` / `studio.caption_style.v1` / `studio.caption_words.v1` 扩展表，且宿主音视频片段 `gainDb` / `muted` 与时间线区间不受影响。
- 重做一步（`session.redo()`）：完整恢复裁切后的形态（含 `split` 的右半段 `rightCaptionId` 与扩展表，或 `croppedEmpty` 的删除结果）。
- 任何拒绝（3 类无码拒绝、6 类有码拒绝、或对话框点击「取消」）均**不**调用 `_publish`，`session.canUndo` 与历史深度保持不变。

---

## 四、跨端与 Web 兼容边界

- **Web 红线**：`packages/studio_editor_ui/lib/caption_source_range_crop_panel.dart`、`professional_nle_adapter.dart`、`professional_workbench_panels.dart` 及 `apps/studio_web/` **严禁导入** `package:studio_editor_ui/studio_editor_ui.dart`（L56 含 `dart:io`）或 `package:studio_sdk/studio_sdk.dart`（L34 含 `dart:io`）。预览模型仅通过 `package:studio_sdk/explicit_source_caption_crop_preview.dart` 导入（经核对仅依赖 `studio_contracts` 与 `studio_document`，零 `dart:io`）。
- **六端覆盖口径**：桌面、紧凑移动端与 Web 共享 `ProfessionalInspector(tab: '动态字幕')`。本切片编码与验证仅在云端 Linux 环境运行 Flutter 单测/Widget 测试与 Web 静态导入守卫，**不宣称** macOS、Windows、iOS、Android 真机或浏览器真机验收通过。

---

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（3 个文件：1 新增 + 2 修改）
1. **修改** `packages/studio_editor_ui/lib/professional_nle_adapter.dart`：导入 `package:studio_sdk/explicit_source_caption_crop_preview.dart`，在 `ProfessionalInspectorSliceBAdapter` 新增 `previewExplicitSourceCaptionCrop` 与 `explicitSourceCaptionCrop`（复用 `doc.applyExplicitSourceCaptionCrop` + `doc.applyEdit` 版本递增 + 单次 `_publish` + `syncExportCaptionsHaveMotion`）。
2. **新增** `packages/studio_editor_ui/lib/caption_source_range_crop_panel.dart`：纯 Flutter / Web 安全（零 `dart:io`）的源字幕列表选区 + 「打开源区间裁切」按钮 + 确认对话框组件，使用 `EditingBayTokens` 与 `>= 48×48` 触控目标。
3. **修改** `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：在 `'动态字幕'` 分支（L486 附近）挂载 `CaptionSourceRangeCropPanel(controller: c)`。

### 定向测试（1 个文件：新增）
4. **新增** `packages/studio_editor_ui/test/caption_source_range_crop_workbench_20261229_test.dart`：覆盖下方 T1–T9 定向测试矩阵（含 Web 零 `dart:io` / 零 barrel 导入静态守卫）。

### 明确不改的文件
- `packages/studio_document/lib/explicit_source_caption_crop.dart`、`packages/studio_document/lib/edit_algebra.dart`、`packages/studio_sdk/lib/explicit_source_caption_crop_preview.dart`（已通过的底层合同不重写）。
- `packages/studio_editor_ui/lib/studio_editor_ui.dart`（旧开发壳与 `dart:io` barrel 不动）。
- `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`、`caption_sidecar_import_merge_strip.dart`（保留既有 C18/C19 旁路审计条带与单测，口径差异已在一、1.2 第 3 点注明）。
- 导出烧录（MP4 / 预览烧录）、音频 `timeline.audio.appendAsset` / I-023 / V-024 limiter、跨端 `syncLock` / OS 剪贴板、`schemas/project.schema.json`、`native/`。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（显式路径全流程：选中源字幕 → 打开确认弹窗 → 预览 → 确认裁切 + 单步撤销/重做）**：在专业工作台智能字幕面（`ProfessionalInspector(tab: '动态字幕')`）挂载含 `source` 锚定字幕（附带 `studio.caption_motion.v2`、`studio.caption_style.v1`、`studio.caption_words.v1`）与自定义音频 `gainDb`/`muted` 的工程；选中该源字幕，断言 `pro-caption-source-crop-open` 可点且尺寸 `>= 48×48`；打开弹窗断言展示字幕 id、原文、裁切前源/时间线区间、拟去掉源区间与保留段预览；测试 `trimmedStart`、`trimmedEnd`、`split`（断言展示 `splitWarning` 且右半段继承动效/样式并正确裁切词级时间）与 `croppedEmpty`（断言删空并清理三张扩展表）；确认后断言一步 `undo()` 完整恢复文档与扩展表、一步 `redo()` 完整重放，且宿主片段 `gainDb`/`muted` 与源/时间线区间未被改动。
- **T2（取消与未确认零写入）**：打开确认弹窗修改输入框数值后点击「取消」，断言 `nleDocument` 与撤销栈深度不变；直接调用 `controller.explicitSourceCaptionCrop(..., confirmed: false)`，断言返回 `ok == false`、`refusal == ExplicitSourceCaptionCropRefusal.notConfirmed`、`errorCode == null`、文档与撤销栈不变。
- **T3（非源锚定字幕禁用与诚实拒绝）**：选中 `clipLocal` 与 `absolute` 字幕时，断言 `pro-caption-source-crop-open` 处于禁用态且显示提示文案；直接调用 `explicitSourceCaptionCrop` 对 `clipLocal` / `absolute` 字幕传 `confirmed: true`，断言返回 `ok == false`、`refusal == notSourceAnchored`、`errorCode == null`、文档与撤销栈不变。
- **T4b（弹窗非正时长不抛异常）**：在确认弹窗的时长框分别输入 `0` 和 `-1`，断言弹窗构建不抛出 `INVALID_RANGE`，显示包含 `INVALID_TIME_RANGE` 的拒绝说明，`pro-caption-crop-confirm` 禁用，文档与撤销栈不变。直接调用适配器并传入时长 `<= 0` 且 `confirmed: true` 时，仍断言 `errorCode == INVALID_TIME_RANGE`，文档与撤销栈不变。
- **T4（无交集诚实拒绝）**：在弹窗中输入与字幕源窗口无交集的区间，断言预览显示无交集拒绝文案且 `pro-caption-crop-confirm` 禁用；直接调用适配器断言 `refusal == noSourceIntersection`、`errorCode == null`、文档与撤销栈不变。
- **T5（6 类有码拒绝全覆盖）**：分别构造并断言以下 6 类拒绝在适配器调用（`ok == false`、返回精确 `errorCode`、文档与撤销栈不变）下全部成立：`REF_NOT_FOUND`（字幕或宿主不存在）、`INVALID_TIME_RANGE`（时长 `<= 0`）、`FIELD_LOCKED`（字幕轨锁定）、`TIME_MAP_MISMATCH`（非正线性速率）、`SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`（宿主挂 `studio.fx/speedCurve`）、`DUPLICATE_ID`（中间拆分生成的 `rightCaptionId` 与已有编号冲突）。前 5 类若能在确认前由只读预览判定，还要断言预览 `canApply == false` 且确认按钮禁用。`DUPLICATE_ID` 发生在执行分配新编号时，不要求预览提前禁用确认按钮。
- **T6（非显式路径回归守卫：整组拒绝 `ANCHOR_OUT_OF_RANGE`）**：在同一专业工作台控制器上对含源锚定字幕的宿主片段执行普通剪辑（如 `SplitClip` 跨越源字幕窗口或 `TrimClip` 裸露源字幕窗口），断言仍整组拒绝 `ANCHOR_OUT_OF_RANGE`、文档不变；画面裁切 `SetClipCrop` 仅改画面 `crop` 效果、不触碰源字幕。
- **T7（陈旧选中态与弹窗期间文档变更保护）**：打开弹窗后在确认前删除该字幕或锁定字幕轨，点击「确认裁切」后断言按当前文档诚实拒绝（`REF_NOT_FOUND` / `FIELD_LOCKED`），不写入损坏文档；草稿切换或撤销删掉选中字幕后，面板自动清理失效选中态。
- **T8（Web 安全与 barrel 导入守卫）**：静态断言新增 `caption_source_range_crop_panel.dart` 与改动的 `professional_nle_adapter.dart`、`professional_workbench_panels.dart` 均不包含 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- **T9（既有回归）**：重跑 `packages/studio_document/test/explicit_source_caption_crop_test.dart`、`packages/studio_sdk/test/explicit_source_caption_crop_sdk_test.dart`、`packages/studio_document/test/group_b_caption_pec_20261228_test.dart` 与 `packages/studio_editor_ui/test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`、`caption_sidecar_import_merge_c19_20261225_test.dart`，确认零回归。

---

## 七、明确不做与共同约束

- **不做 MP4 / 预览字幕烧录**：本切片只完成专业智能字幕面显式源字幕区间裁切接线，不把 MP4 烧录或预览烧录混入本切片（已通过合同未要求同切片烧录）。
- **不恢复已暂停的全量测试与六端可视化测试**：只跑本切片定向测试与既有相关回归。
- **不触碰 `timeline.audio.appendAsset`**、音频 I-023 / V-024 limiter、不合入 `main`。
- **不自动编码、不自动推送**：本 R1 规划须经字幕导出、音频、跨端、美术设计 **4/4 审核同意** 后，方可进入编码与测试阶段。
