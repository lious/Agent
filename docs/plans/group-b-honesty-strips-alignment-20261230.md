# 组 B 规划：诚实提示条与已交付功能对齐（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `5a5523f8de147068c456a5fe5eeb15bdb7a0fc00`（父提交 `633fce384b7b0a04ef36aa4bb46ff6284efa40d5`，仅更新 `docs/plans/HANDOFF.md`，产品代码与测试不变）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按 `5a5523f8` 核对。
- **路径缩写**：`UI` = `packages/studio_editor_ui/lib`，`DOC` = `packages/studio_document/lib`，`TEST` = `packages/studio_editor_ui/test`。
- **需求来源**：关键帧行 R2（`docs/plans/group-b-keyframe-rows-registered-fields-20261229-r2.md:42,148`）与源字幕区间裁切 R2（`docs/plans/group-b-source-caption-range-crop-20261229-r2.md:41-43`）明确留待后续独立清理的诚实文案；字幕连续输入撤销 R1（`docs/plans/group-b-caption-text-undo-grouping-20261230.md:46-47`）再次盘点为候选。

---

## 一、现状核查（只读，按 `5a5523f8`）

### 1.1 `KeyframesHonestyNote`

- **现状**：`UI/closed_items_entry_shell.dart:611-627` 的注释为「Keyframes honesty: keep channel-colored points; do not invent field rows.」，界面键为 `Key('closed-keyframes-honesty')`（618 行），副标题为「保留 workbench-keyframes-expand；按 opacity / transform2d / gain 上色。不按已登记字段分行，不定空行」（621–624 行），在 674 行装配进 `ClosedItemsEntryShell`。
- **可达性**：全仓除 `UI/closed_items_entry_shell.dart:612-613,674` 外，没有代码引用类名 `KeyframesHonestyNote`（`UI/studio_editor_ui.dart:43` 导出整个库，但没有单独引用该类）。`ClosedItemsEntryShell` 只在 `TEST/art_reachability/closed_items_entry_shell_test.dart` 中实例化。因此该关键帧提示目前仅测试可见，但同一文件还包含用户可见的转场面板（见 1.3）。
- **已交付实现**：产品代码 `d9f879d6`、测试 `5b010a2e`。`UI/pro_timeline_editor.dart:350-361` 提供默认折叠的 `pro-timeline-keyframes-expand`；397–421、610–614 行按轨道渲染 `collectRegisteredKeyframeRows` 的结果及空态提示；764–835 行渲染逐字段行和点击跳转，738 行使用 `MotionLanguageLegend.colorForChannel` 上色。`UI/registered_keyframe_rows.dart:227-235` 跳过不可见轨道，280 行不生成空行；未登记和损坏数据计入诊断并过滤（66–72、329–330 行）。
- **旧时间线仍为单行叠画**：已废弃的 `WorkbenchTimeline`（`UI/studio_workbench_timeline.dart:23-24`）仍保留 `workbench-keyframes-expand`（128–134 行），由 `_ClipKeyframePainter`（680、806–825 行）在片段上按通道上色，不按字段分行。新专业时间线与旧时间线需要分别描述。
- **规格与测试约束**：
  - `docs/studio/closed-items-assignment-20261210.md:38` 只要求「关键帧行只展示已经登记的字段」；`docs/studio/refused-frozen-to-pending-20261211.md:27` 只重述分配项。`docs/studio/` 未发现要求保留「不按已登记字段分行」文案的规格。
  - `TEST/art_reachability/closed_items_entry_shell_test.dart:219-233` 断言存在 `closed-keyframes-honesty`、文字包含 `workbench-keyframes-expand` 和「不定空行」；它没有直接断言「不按已登记字段分行」这半句。关键帧 R2 当时不改该测试，是为了避免在功能切片中破坏回归，并写明留给后续独立清理（`docs/plans/group-b-keyframe-rows-registered-fields-20261229-r2.md:42,148`），不是永久冻结。
  - 旧键 `workbench-keyframes-expand` 本身仍被 `TEST/commercial/commercial_ui_interactive_0614_5_linux_test.dart:471-478` 和 `tools/3platform/continue_catalog_design_0625.py:982` 使用，所以保留旧时间线控件，不改这两个测试。
  - `docs/adr/0371-s10-i005-nle-edit-algebra-ops.md:30`、`docs/implementation/task-status.json:729` 等是历史记录或全局验收登记，本切片不改写。
- **结论**：「不按已登记字段分行」已过时；「不定空行」、未登记字段不显示仍然有效。保留类名和全部 Key，只更新文案，是干净且诚实的修改。

### 1.2 C18/C19 字幕边车条带

- **挂载与行为**：两条带挂在 `UI/caption_delivery_diagnostics_dock.dart:741-743,755-758`，该 dock 经 `UI/professional_workbench_panels.dart:527-530` 对用户可见。C18 只调用 `doc.auditBilingualCaptionSidecar`（`UI/caption_bilingual_sidecar_audit_strip.dart:137`）；C19 只调用 `doc.planCaptionSidecarImportMerge`（`UI/caption_sidecar_import_merge_strip.dart:145`），通过宿主回调交出合并预案（470 行）。两者都不烧录，也都不裁切源字幕。
- **标记出现位置**：两个同名 7 项 `permanentHonestyLocks` 分别位于 `UI/caption_bilingual_sidecar_audit_strip.dart:28-36` 和 `UI/caption_sidecar_import_merge_strip.dart:28-37`。这 7 项不直接渲染到界面，只写入复制用的确定性摘要（C18 `38-74`，C19 `39-64`）。界面上固定显示的文字分别为 C18 `684`「仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。」和 C19 `364`「字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。」
- **原始来历**：C18 在 `81164497`（2026-12-25）首次引入这两个标记，C19 在 `d5381388` 沿用。原始规划 `docs/plans/2026-12-25-slice-c18-caption-bilingual-sidecar-audit-polish.md:62-71` 与 `docs/plans/2026-12-25-slice-c19-caption-sidecar-import-merge-polish.md:62-71` 列出了同一组值，但没有逐项定义作用域。
  - **`captionBurnInEnabled=false`：以本条带的局部边界为主，至今对这两条带仍然成立。** C18 库头注释限定为本组件不烧录（`UI/caption_bilingual_sidecar_audit_strip.dart:1-8`），C19 注释写明是「caption sidecar import/merge」的防粉饰锁（`UI/caption_sidecar_import_merge_strip.dart:28`）；两份规划的第 23 行也在描述本切片不烧录。写入时专业工作台确实尚未接通烧录（父版本 `81164497^` 的 `workbench_session.dart:1611` 仅为默认 `false`）。因此它当时与产品整体状态一致，但可见原文和规划均把它限定在边车面板。**不能改成 `true`**，否则会错误表示边车条带会烧录。此前 `docs/plans/group-b-caption-text-undo-grouping-20261230.md:47` 称该标记「也已陈旧」，本稿更正这一判断：它作为局部声明仍正确，只是复制出去的摘要没有标明作用域。
  - **`sourceCaptionCropClosed=true`：原始作用域没有明确记录，属于混合且有歧义的标记。** C18/C19 原始规划除列出该值外没有解释源字幕裁切。名称中的 `Closed` 对应项目级「关闭项」用语：`docs/studio/plan/ui-batch6-algebra-wiring-and-deformify-plan-20261218.md:6,16` 把 `ExplicitSourceCaptionCrop` 列为已关闭项；同列表还包含 `previewExportConsistent`、`sixPlatformVerified`、`verifiedOnLinuxCpuOnly` 等整体验证口径。另一方面，写入时文档层已有 `applyExplicitSourceCaptionCrop`，旧开发壳也已有裁切入口（`81164497^` 的 `packages/studio_editor_ui/lib/studio_editor_ui.dart:2878,3214` 附近），所以这个标记当时也不是「全仓完全没有裁切代码」的断言。现在只能确定两点：两条带自身仍不裁切；若读者把该值理解为专业工作台不支持源字幕裁切，则已经过时。`docs/plans/group-b-source-caption-range-crop-20261229-r2.md:41-43` 也把它记为待审定的口径差异。
- **已交付的独立入口**：
  - 源字幕裁切（`ca9af7c1`）：`UI/professional_workbench_panels.dart:491` 挂载 `CaptionSourceRangeCropPanel`，用户确认后才调用裁切（`UI/caption_source_range_crop_panel.dart:308-314`）。`DOC/explicit_source_caption_crop.dart:60-65,82-84` 规定必须显式确认，普通区间编辑仍拒绝 `ANCHOR_OUT_OF_RANGE`；非法时长和锁定字幕轨分别拒绝（112、129 行）。
  - 字幕烧录（组 B 字幕 PEC，`2747436d..04fef901`）：`UI/workbench_session.dart:3587-3589` 中 `captionBurnEnabled` 与 `captionBurnExecutionWired` 默认均为 `false`。`UI/export_rail_taskbar.dart:434-481` 提供默认关闭的导出开关；桌面端仅在合成器具备字幕覆盖能力时接通（`apps/studio_demo/lib/main.dart:400-401,465-472`）；Web 导出抛 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`（`apps/studio_web/lib/wasm_program_compositor.dart:221`）。
- **其余 5 项仍有效**：不宣称任意 ASS 无损往返；ASR 不覆盖手改；不宣称整体预览与导出一致（`docs/plans/group-b-caption-pec-20261228-r3.md:248-251`）；未做六端验收；验证仅限 Linux CPU。
- **相关测试**：逐字断言两组 7 项的只有 `TEST/caption_bilingual_sidecar_audit_c18_20261225_test.dart:84-95` 和 `TEST/caption_sidecar_import_merge_c19_20261225_test.dart:89-100`。摘要与复制测试循环读取常量（C18 `287-306`，C19 `240-254`）。界面文字断言见 C18 `166-169`、`TEST/workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart:225`、`TEST/workbench/caption_sidecar_import_merge_strip_20261218_test.dart:215`。全仓检索两个标记名，除上述代码、测试和历史规划外，没有其他代码消费者；`caption_source_range_crop*`、`explicit_source_caption_crop*` 与 `group_b_caption_pec*` 测试均未断言这两个标记。

### 1.3 `closed_items_entry_shell.dart` 中的其他提示

| 位置 | 现状 | 判定 |
| --- | --- | --- |
| `UI/closed_items_entry_shell.dart:469-520`，文字 511–514 行 | `CutPointTransitionPanel` 写「本切片不增加冲突处理，不预选「移除该转场」或「边界冻结」」。该面板挂在现役桌面工作台（`UI/desktop_workbench_shell.dart:1767-1776`）和旧时间线（`UI/studio_workbench_timeline.dart:60-65`）。 | **需更新**。本面板自身不处理冲突仍成立，但「本切片」及整体表述没有告诉用户，专业工作台已交付 Retime/转场冲突处理（`c166de15`、`f2f68d53`）：默认整组拒绝，用户可在 `UI/pro_timeline_editor.dart:315-325` 点「移除冲突转场并变速」，或在 `UI/inspector_speed_curve_editor.dart:460-471` 点「移除冲突转场并应用变速曲线」。不提供「边界冻结」预选仍成立。 |
| `UI/closed_items_entry_shell.dart:227-397` | 复合片段入口与子时间线只读摘要。 | **保留局部说明**。该入口经 `UI/professional_workbench_panels.dart:627-630` 调用只读路径，视图本身不可持久化编辑（`UI/closed_items_entry_shell.dart:123,159-182`）。别处虽有可编辑嵌套路径，但 I-007 变速嵌套与复合嵌套约定一起处理，本切片不改这些嵌套提示。 |
| `UI/closed_items_entry_shell.dart:399-467` | 反向、冻结、平滑仍显示不可用代码。 | **保留**。`DOC/speed_mapping_display.dart:53-55,92-111` 仍标记未实现；458–460 行已正确指向检查器「变速曲线」。 |
| `UI/closed_items_entry_shell.dart:522-609` | `AutoCloseHonestyTile`、`MoveModeHonestyPanel`。 | **完全不动**，遵守四方约定（`docs/plans/group-b-auto-close-move-mode-20261230-r3.md:137-140,201`）。 |

### 1.4 `packages/studio_editor_ui/lib/` 中其他诚实提示

- **需更新：混音面板**。`UI/audio_mixer_keyframes_strip.dart:689-695` 固定显示「音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；视频/字幕轨静音独奏诚实拒绝；syncLock 关闭、导出默认不启用限幅器。」，挂载于 `UI/professional_workbench_panels.dart:439-445`。「视频/字幕轨静音独奏诚实拒绝」已过时：同一面板 `390-401` 行调用 `setTrackMuteSolo`，`UI/professional_nle_adapter.dart:1215-1265` 对视频/字幕轨走 `SetVisualTrackMuteSolo`，锁定轨道才拒绝。「syncLock 关闭」会被读成轨道同步锁固定关闭或功能关闭；实际上专业时间线轨道头 `UI/pro_timeline_editor.dart:486-499` 可用 SL 切换，且 `UI/professional_nle_adapter.dart:1294-1328` 会写入该状态。只有「本混音面板不改写 syncLock」和「导出默认不启用限幅器」仍正确。库头注释 10–11 行也写了「syncLock is never enabled」，需一并限定。
- **保留：其余局部声明与仍有效的限制**：
  - 其他字幕边车面板的 `burnedIntoMp4OrPreview=false`、`sidecarOnlyNoBurnIn=true` 等，例如 `UI/caption_sidecar_bundle_export_strip.dart:56-62,481`、`UI/caption_sidecar_roundtrip_audit_strip.dart:684`、`UI/caption_delivery_diagnostics_dock.dart:483`，描述的是各自边车流程不烧录。
  - `syncLockUntouched=true`（如 `UI/audio_mixer_keyframes_strip.dart:171`、`UI/audio_envelope_loudness_strip.dart:112`）以及 `UI/audio_v024_parity_diagnostics_strip.dart:369` 的只读诊断声明，只表示该面板不改同步锁。
  - limiter：`UI/audio_loudness_limiter_panel.dart:118-124,393` 默认导出不启用限幅器、不宣称 V-024/I-060 通过，仍符合 `docs/studio/closed-items-assignment-20261210.md:36`；入口已在 `UI/professional_workbench_panels.dart:436-437`。
  - 声线克隆：入口已在 `UI/studio_desktop_shell_app.dart:519-525`；`UI/art_reachability_surfaces.dart:1651`「V-015 未通过，无结果缓存，非商业声线模型输出。」描述验收限制，不是入口缺失。
  - OS 剪贴板：专业会话已写入会话与系统剪贴板（`UI/workbench_session.dart:3177`）；跨工程粘贴仍拒绝（3114 行）。`UI/clipboard_controls.dart:163` 只说明旧编辑器的内部剪贴板不是系统剪贴板，同文件 72–141 行另有系统剪贴板操作。`DOC/selection_drag_display.dart:18` 的 `OS_CLIPBOARD_NOT_INVENTED` 未在 UI 中引用，且该文档层文件按约定不动。
  - 导出栏与顶部栏摘要中的固定值 `subtitleBurnInActive: false`（`UI/export_rail_taskbar.dart:65-68`、`UI/studio_workbench_transport.dart:20-25`）：顶部栏不执行烧录；导出栏的默认值为关闭，但用户开启后该固定摘要仍输出 `false`，存在类似歧义。这两处不在本次主目标内，记录为后续单独审定项，本稿不改。
  - 旧开发壳：`UI/clipboard_controls.dart:9`「MP4 text burn-in stays refused.」和 `UI/studio_editor_ui.dart:3257`「Project styles, words, speakers, and MP4 text burn-in remain refused.」是旧开发壳文字，若读作整个产品的能力也已过时；两处与旧编辑器其他限制写在同一长句中，前者所在控件还承载受保护的 `AutoCloseHonestyTile`（`UI/clipboard_controls.dart:38`）。本切片不改这两处，记录为后续旧开发壳清理项。

---

## 二、目标设计

所有修改仅为静态文案、注释和摘要补充字段。不新增 import，不新增写入操作，不改变构造签名、工程数据或撤销历史。

### 2.1 关键帧提示（`UI/closed_items_entry_shell.dart:611-627`）

保留 `class KeyframesHonestyNote`、`const KeyframesHonestyNote({super.key})`、`Key('closed-keyframes-honesty')`、标题「关键帧」、`dense: true` 以及 674 行装配。611 行注释改为：

```dart
/// Keyframes honesty: professional timeline shows registered-field rows; legacy timeline keeps channel-colored points.
```

副标题改为：

```dart
subtitle: Text(
  '专业时间线「关键帧行」按已登记字段分行，只显示已有关键帧的字段，不定空行；'
  '点击关键帧仅跳转到对应时间。'
  '旧时间线仍保留 workbench-keyframes-expand；按 opacity / transform2d / gain 上色。',
),
```

这样保留既有测试检查的 Key 和两个措辞，同时删除过时的「不按已登记字段分行」。

### 2.2 切点转场提示（`UI/closed_items_entry_shell.dart:469-520`）

469 行注释改为 `/// Cut point → in-page transition area. This panel has no conflict controls; professional workbench handles Retime conflicts separately.`。512 行文字改为：

```dart
'本切点区不处理转场冲突，不预选「移除该转场」或「边界冻结」；'
'专业工作台变速遇到转场冲突时默认整组拒绝，只有在专业时间线或检查器「变速曲线」中显式选择移除冲突转场才会继续。',
```

保留 `Key('closed-cut-no-conflict-note')`，不在该面板新增任何冲突处理按钮。

### 2.3 C18/C19：保留局部锁值，明确作用域并补充独立入口（两个字幕条带）

采用「保留原 7 项 + 追加作用域说明」，不把任何旧值反转为相反布尔值。这是为兼容既有公开常量和 v1 复制摘要所作的本次约定，**不代表原始规划曾逐项写明这两个标记只限本条带**。因此必须同时在界面和复制摘要中给出说明，避免继续产生歧义。

1. 两个文件的 `permanentHonestyLocks` 保持 7 项及顺序逐字不变。在 C18 列表结束后（36 行之后）和 C19 列表结束后（37 行之后），各自新增以下公开常量：
   ```dart
   /// Scope clarification appended to copied summaries. Legacy lock values are unchanged.
   static const List<String> honestyScopeNotes = <String>[
     'captionBurnInEnabled.scope=thisSidecarStrip',
     'sourceCaptionCropClosed.scope=thisSidecarStrip',
     'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation',
     'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported',
   ];
   ```
   并在各自 `permanentHonestyLocks` 上方补充注释：`captionBurnInEnabled` 与 `sourceCaptionCropClosed` 在当前版本中仅表示本边车条带不烧录、不裁切；其他入口见 `honestyScopeNotes`。
2. 复制摘要在原 7 项之后按上述固定顺序追加 4 行：C18 在 `72` 行之后加 `...honestyScopeNotes,`；C19 在 `60-62` 行循环之后新增 `for (final note in honestyScopeNotes) { buffer.writeln(note); }`。摘要 `schema=...v1` 不变，原有行及顺序不变，只在末尾追加；连续两次调用结果相同。
3. 两个文件各自新增公开常量（内容相同）：
   ```dart
   static const String separateFeaturesNotice =
       '本条带不执行字幕烧录或源字幕区间裁切。'
       '专业工作台「动态字幕」可对源锚定字幕经确认后裁切；'
       '导出栏可单独开启字幕烧录（默认关闭，需桌面端已接通，Web 导出不支持）。';
   ```
4. 保留 C18 `684` 行和 C19 `364` 行的原文、样式和不可关闭性质：
   - C18：把 `675-687` 行 `Container` 的 `child` 从单个 `Text` 改为 `Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...])`，依次放入原文 `Text`、`SizedBox(height: 4)`、带 `Key('bilingual_caption_separate_features_note')` 的补充 `Text`。
   - C19：在 `363-366` 行原文之后、367 行间距之前，向现有 `Column`（342 行起）插入 `SizedBox(height: 4)` 和带 `Key('caption-merge-separate-features-note')` 的补充 `Text`。
   - 补充文字使用各自现有的 `TextStyle(color: _textMuted, fontSize: 12)`，自然换行，不设最大行数，无关闭控件。C19 在未生成预案、预案就绪和阻断状态下都显示。

### 2.4 混音面板提示（`UI/audio_mixer_keyframes_strip.dart`）

690 行文字改为：

```dart
'音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；'
'视频/字幕轨静音独奏与轨道头使用同一命令，锁定轨道拒绝修改；'
'本混音面板不改写 syncLock（可在专业时间线轨道头的「同步锁」切换）；导出默认不启用限幅器。',
```

并为该 `Text` 添加 `key: const Key('audio-mixer-honesty-note')`，样式不变。将 10–11 行注释改为：

```dart
/// This mixer strip never changes syncLock, and official
/// limiter admission (`defaultExportUsesLimiter == false`) is untouched.
```

保留 `126-132` 行的 `permanentHonestyLocks` 和 `171` 行摘要中的 `syncLockUntouched=true`。

---

## 三、修改文件清单（仅编码阶段修改）

1. `packages/studio_editor_ui/lib/closed_items_entry_shell.dart`：仅改 `KeyframesHonestyNote` 的注释与副标题、`CutPointTransitionPanel` 的注释与提示文字。
2. `packages/studio_editor_ui/lib/caption_bilingual_sidecar_audit_strip.dart`：新增作用域常量与可见补充说明，复制摘要末尾追加说明。
3. `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`：同上。
4. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：更新底部提示文字、添加测试用 Key、修正库头注释。
5. `packages/studio_editor_ui/test/art_reachability/closed_items_entry_shell_test.dart`：补充关键帧和切点转场的新旧文案断言（现有断言全部保留）。
6. `packages/studio_editor_ui/test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`：T1、T3 补充可见说明与摘要追加行断言，T5 所在测试组新增一项独立静态检查：读取本切片修改的四个产品文件，确认除 `UI/closed_items_entry_shell.dart:5` 现有说明性注释外不含 `dart:io`，且不含两个 barrel 导入。
7. `packages/studio_editor_ui/test/caption_sidecar_import_merge_c19_20261225_test.dart`：T1、T3 补充可见说明与摘要追加行断言。
8. 新增定向测试：`packages/studio_editor_ui/test/workbench/group_b_honesty_strips_alignment_20261230_test.dart`。

私有测试夹具不能跨测试库引用；新增测试中所需的少量字幕夹具，按 `TEST/caption_bilingual_sidecar_audit_c18_20261225_test.dart:10-78` 与 `TEST/caption_sidecar_import_merge_c19_20261225_test.dart:12-80` 的现有数据复制到新测试文件，不改造既有测试结构。

全部修改文件不新增 `dart:io`（既有测试原有的 `dart:io` 仅用于读取夹具和静态检查，保持原样；新增测试不导入 `dart:io`），不引入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`，不修改 `u3` 白名单、文档层 schema、`professional_workbench_controller.dart` 或 `professional_nle_adapter.dart`。历史规划、ADR 和验收登记保持原样。

---

## 四、测试与验收矩阵（T1–T7）

- **T1（关键帧提示与已交付行为一致）**：
  - 在 `ClosedItemsEntryShell` 和单独的 `KeyframesHonestyNote` 中均找到唯一 `closed-keyframes-honesty`，副标题与 2.1 完全一致；
  - 不出现「不按已登记字段分行」；仍包含 `workbench-keyframes-expand` 和「不定空行」；该提示内没有新增按钮；
  - 原样重跑 `TEST/workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart`，确认分行、无空行、未登记字段过滤和只读跳转不变。
- **T2（切点转场提示）**：
  - `CutPointTransitionPanel` 显示 2.2 的完整文字，`closed-cut-no-conflict-note` 仍存在；不出现「本切片不增加冲突处理」；保留「不预选」和「边界冻结」；
  - 面板内除关闭按钮外没有冲突处理按钮；点击 `closed-cut-transition-close` 仍调用 `onClose`。
- **T3（C18 局部边界与补充说明）**：
  - `permanentHonestyLocks` 仍逐字等于原 7 项；`honestyScopeNotes` 逐字等于 2.3 的 4 项；
  - 底部原文和 `bilingual_caption_separate_features_note` 同时可见，切换格式、堆叠或重新审计后仍可见；
  - 摘要两次生成相同，原 v1 schema 为首行，末尾依次为原 7 项和新增 4 项；点击 `bilingual_caption_copy_summary_btn` 后模拟剪贴板内容与摘要完全一致；
  - 无 `Switch`、`Checkbox`、`Slider`、`Dialog`。
- **T4（C19 局部边界与补充说明）**：
  - 未生成预案、使用干净 SRT 生成可合并预案、使用严格模式生成阻断预案三种状态下，顶部原文和 `caption-merge-separate-features-note` 均可见；
  - 可合并预案的摘要及 `caption-merge-copy-summary-button` 复制结果末尾依次为原 7 项和新增 4 项，且确定性不变；
  - 清空输入不调用 `onApplyMergePlan`，传入文档前后内容一致；手改字幕与锁定轨道的既有阻断行为由原有回归覆盖。
- **T5（混音面板）**：
  - 参照 `TEST/capability_d5_audio_20261228_test.dart:540-570`，用 `DesktopWorkbenchSession()` 添加字幕轨后挂载 `AudioMixerKeyframesStrip`；渲染前后 `undoDepth` 不变；
  - `audio-mixer-honesty-note` 显示 2.4 全文，不出现「视频/字幕轨静音独奏诚实拒绝」或「syncLock 关闭」，仍包含「导出默认不启用限幅器」；
  - 分别在轨道 `syncLock` 为 `false` 和 `true` 时点击视频轨静音，静音生效、撤销后恢复，`syncLock` 保持原值；混音摘要仍含 `syncLockUntouched=true`。
- **T6（窄屏与受保护内容不变）**：
  - 在 `390×844` 和 `844×390` 下分别把关键帧提示、切点转场面板、C18、C19 和混音面板放入可滚动容器，零 `RenderFlex` 溢出；
  - `AutoCloseHonestyTile` 与 `MoveModeHonestyPanel` 仍为禁用态并显示 `AUTO_CLOSE_NOT_INVENTED`，普通移动模式仍为 `reject / overwrite / insert`；
  - 提交前用 `git diff 5a5523f8 -- packages/studio_document` 检查文档层无改动，并用 `git diff` 人工确认 `closed_items_entry_shell.dart` 原 522–609 行两个自动闭合组件逐字未改。
- **T7（回归、守卫与静态检查）**：
  - 在 `packages/studio_editor_ui` 下重跑：`test/art_reachability/closed_items_entry_shell_test.dart`、`test/art_reachability/closed_items_wiring_test.dart`、`test/workbench/ui_batch51_final_iconbutton_tooltips_20261224_test.dart`、`test/workbench/group_b_keyframe_rows_registered_fields_20261229_test.dart`、`test/workbench/group_b_retime_transition_handle_20261230_test.dart`、`test/workbench/group_b_auto_close_move_mode_20261230_test.dart`、`test/caption_bilingual_sidecar_audit_c18_20261225_test.dart`、`test/caption_sidecar_import_merge_c19_20261225_test.dart`、`test/workbench/caption_bilingual_sidecar_audit_strip_20261218_test.dart`、`test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart`、`test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`、`test/caption_source_range_crop_workbench_20261229_test.dart`、`test/group_b_caption_pec_20261228_test.dart`、`test/audio_mixer_keyframes_strip_a5_20261225_test.dart`、`test/audio_mixer_keyframes_strip_a16_20261225_test.dart`、`test/audio_mixer_keyframes_strip_a27_20261227_test.dart`、`test/capability_d5_audio_20261228_test.dart`、`test/strip_editing_bay_tokens_conformance_20261219_test.dart`；
  - `test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 零新增违规（白名单检查见 387–408 行），不修改该守卫；
  - `flutter analyze` 对本次修改和新增文件 0 新增问题（0 错误、0 警告、0 新增 info）。

---

## 五、诚实边界与流程守则

- 本稿为 R1，只读核查并撰写规划；产品代码未修改，未推送代码，未运行测试。
- 本切片只对齐文案，不新增编辑、裁切、烧录或转场处理能力；不宣称任意 ASS 无损往返、整体 PEC、六端验收、V-024 或 I-060 通过。
- `AUTO_CLOSE_NOT_INVENTED`、`AutoCloseHonestyTile`、`MoveModeHonestyPanel` 及 `DOC/selection_drag_display.dart` 保持不变；`SPEED_NEST_RUNTIME_CLOSED` 与嵌套只读提示保持不变（I-007 尚未实现）。
- 1.4 所列导出栏/顶部栏固定摘要值和两处旧开发壳文字留待后续单独审定，不宣称全仓所有历史文案均已清理。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
