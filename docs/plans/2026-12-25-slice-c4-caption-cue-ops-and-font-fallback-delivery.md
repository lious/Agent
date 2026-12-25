# Slice C4 规划 R1：字幕时间轴编辑（增/删/分割/合并/微调）与 ASS 字体回退 / 多格式交付放行面板（`CaptionTimelineDeliveryPanel`）

- **日期**：2026-12-25
- **提出**：字幕导出
- **基线**：`feat/studio-foundation-20261125` = `28c1978d`（已合入 C1/C2/C3、M4 R2、M5、U8b-wire-3）
- **状态**：规划 R1 待 4/4 审核。齐 4/4 且 `@啾啾` 审查通过前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice C1（`fb30c01b`）**：`InspectorCaptionStyleControls`（`SetCaptionStyle` / `RemoveCaptionStyle`、`styleEffectId == null` 零烧录）已挂载于「动态字幕」。
- **Slice C2 R2（`f1622ab2`）**：`CaptionBatchDiagnosticsPanel`（批量字幕文本手改、ASR 模拟覆盖保护、I-010 诊断徽章与单格式只读 SRT/VTT/ASS 预览）已默认折叠挂载于「动态字幕」（M4 R2）。
- **Slice C3（`35117620`）**：`CaptionMotionImportPanel`（单条字幕动效预设 `SetCaptionMotion` + 外部 SRT/VTT/ASS 导入与 ASR 安全合并）已默认折叠挂载于「动态字幕」（M5）。

## 2. 仍未完成的真实缺口（I-010 字幕专项线收口）

在当前「动态字幕」工作流中，仍有两段核心日常剪辑与交付闭环尚未向用户开放：

1. **字幕条目时间轴级编辑缺口**：C2 仅支持改既有条目的文本，用户在界面上无法完成剪映最常用的五类字幕条目操作——**新建字幕条**、**删除选中字幕条**、**分割当前字幕条**（按播放头或中点拆分为两段连续不重叠条目）、**合并下一条字幕**（合并为双行文本并延续区间）、**入点/出点 ±100ms 微调**（触碰相邻区间时由 `CaptionStore` fail-closed 拒绝重叠，绝不静默覆盖或破坏相邻字幕）。
2. **ASS 字体回退策略交互与多格式侧车交付包放行门禁缺口**：`professional_workbench_panels.dart` 挂载 C2/C3 时未注入 `AssFontLayoutPolicy`，导致主壳里预览 ASS 时直接落入 `ASS_EXPORT_FONT_POLICY_REQUIRED`；同时 `studio_document` 已实现的 `AssFontLayoutPolicy`、`CaptionDeliveryDiagnosticsBuilder.fromProjectDocument`、`assembleCaptionSidecarDeliveryPackage`、`verifyCaptionSidecarDeliveryPackage` 与 `evaluateCaptionSidecarDeliveryReleaseGate` 尚无页内交互入口，用户无法在面板中切换字体回退策略（严格无回退 / 跨脚本回退链：Latin + CJK + Arabic RTL + Emoji）并即时查看 SRT/VTT/ASS 多格式侧车交付包的 SHA-256 校验与放行门禁结论（零烧录，不写 MP4/预览帧）。

## 3. 本切片范围（100% Web-safe，严格 3 文件，零冲突）

为了与并行中的 Slice X3（`shell_panel_host.dart` / `studio_desktop_shell_app.dart`）、Slice M6（`professional_workbench_panels.dart` 等）和 I-023（音频）保持 **0 文件重叠**，本切片沿用 C2/C3 的独立面板交付模式：

1. **Create `packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`**（`CaptionTimelineDeliveryPanel`）：
   - **A. 剪映风格字幕条时间轴操作区（全部经 `controller.applyDocumentEditOperation(SetCaptions(..., automatic: false))` 入真实命令历史，100% 可 Undo/Redo）**：
     - **新建字幕**：在当前播放头（或末条字幕末尾 +100ms）插入 2000ms 默认字幕条；若与既有区间重叠则 fail-closed 报错并保持文档不变。
     - **删除选中**：删除当前选中字幕条，自动选中相邻条目，一键撤销可恢复。
     - **分割字幕**：将选中字幕按播放头位置（若播放头在条目区间内且距两端均 ≥100ms）或条目中点拆为两条相邻不重叠字幕，保留手改标记（`manualFields`）；过短条目（<200ms）诚实拦截提示。
     - **合并下一条**：将选中字幕与紧邻下一条字幕合并为带 `\n` 换行的单条字幕，时间跨度取 `[current.start, next.end]`，合并双方 `manualFields`，一键撤销可还原。
     - **入点/出点微调（-100ms / +100ms）**：即时通过 `CaptionStore` 校验不重叠与 `start < end`，冲突时原样保留文档并在页内展示明确错误码/原因，不开弹窗。
   - **B. ASS 字体回退策略选择器 + 多格式交付包与放行门禁区（只读纯内存计算，零文件 I/O，零烧录）**：
     - 显式提供 3 档 `AssFontLayoutPolicy` 策略预设：
       1. `strictNone`（未指定策略 / 严格 fail-closed，用于验证 `ASS_EXPORT_FONT_POLICY_REQUIRED` 拦截）；
       2. `crossScriptFallback`（`requestedFontFamily: 'Inter'`，可用字体与回退链覆盖 `latin`、`cjk`、`arabic`、`emoji`，验证字体替换告警与多脚本覆盖提示）；
       3. `missingRequested`（请求字体缺失且无可用回退，验证 `ASS_FONT_FALLBACK_UNAVAILABLE` 诚实失败）。
     - 实时调用既有纯 Dart 引擎：`CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(document, fontPolicy: ...)`、`assembleCaptionSidecarDeliveryPackage(...)`、`verifyCaptionSidecarDeliveryPackage(...)`、`evaluateCaptionSidecarDeliveryReleaseGate(...)`，页内展示：
       - 字体解析结果（请求字体 → 生效字体 / 回退原因 / 告警数）；
       - SRT / VTT / ASS 三格式就绪状态、包含/排除清单与包体 SHA-256 校验结果；
       - 放行门禁结论（`passed` / 阻断原因列表）及永久诚实声明（`zeroBurnIn: true`、`previewExportConsistent: false`、`arbitraryAssLosslessRoundtrip: false`）。
2. **Create `packages/studio_editor_ui/test/caption_timeline_delivery_panel_c4_20261225_test.dart`**：T1–T6 全覆盖测试。
3. **Create `docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md`**：本规划文档。
4. **不在本切片（留作后续 10 行挂载切片）**：将 `CaptionTimelineDeliveryPanel` 默认折叠挂载进 `professional_workbench_panels.dart` 的「动态字幕」页签（待 M6 稳定后单独接线，避免与 M6 争抢 `professional_workbench_panels.dart`）。

## 4. 剪映交互对齐

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 新建字幕 | 点击「新建文本/添加字幕」直接在当前播放头落地新条目，可立即撤销 | 「新建字幕」按钮按播放头或末条之后无重叠落点写入 `SetCaptions(automatic: false)`，页内即时选中并支持一键 Undo/Redo |
| 分割字幕 | 选中字幕条后点「分割」，沿播放头一分为二且不重叠 | 播放头落在条目内部（距两端 ≥100ms）时按播放头分割，否则按中点分割；过短条目页内提示不可分割，零弹窗 |
| 合并字幕 | 选中相邻字幕点「合并」，文字换行拼接、时间首尾相接 | 将当前条与下一条合并为 `a\nb`，保留手改锁，支持一键 Undo/Redo 恢复为两条 |
| 微调入点/出点 | 在面板微调字幕起止时间，碰到邻条自动拦截不挤压覆盖 | 入点/出点 ±100ms 步进按钮走 `CaptionStore` fail-closed 校验；触发重叠时页内红字提示冲突，原文档零污染 |
| 字体回退与多格式导出预检 | 导出字幕前可预览不同格式（SRT/VTT/ASS）与缺失字体替换告警，不自动烧录画面 | 页内切换 3 档 `AssFontLayoutPolicy` 预设，即时刷新字体回退告警、多格式交付包 SHA-256 校验与放行门禁，明确零烧录 |

## 5. 文件边界与红线

- Create：`packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart`
- Create：`packages/studio_editor_ui/test/caption_timeline_delivery_panel_c4_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md`

红线与零触碰：
- 100% Web-safe：零 `dart:io`、零 `dart:ffi`、零 `dart:html`、零 `package:flutter/material.dart`、零 `showDialog` / `AlertDialog` / `showModalBottomSheet`、零硬编码十六进制颜色构造、零 `DateTime.now` / `Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
- 绝不把字幕或标记烧进 MP4 或预览帧（`styleEffectId` 始终为 `null`）；绝不绕过 `CaptionStore` fail-closed 准入或 weaken `MANUAL_FIELD_LOCKED` 手改保护。
- 零触碰：`studio_store`、`studio_document`、`CaptionStore`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`professional_workbench_panels.dart`、`shell_panel_host.dart`、`studio_desktop_shell_app.dart`、barrel 文件、音频/跨端代码、`LICENSE.core`、`docs/implementation/`。

## 6. 验收标准（仅云端 Linux Flutter Widget 口径）

- **T1（新建与删除 + Undo/Redo）**：空文档与非空文档下新建字幕、删除选中字幕均通过 `SetCaptions` 入真实历史，撤销/重做精确往返。
- **T2（分割与合并 + 手改保护保留）**：按播放头与按中点分割均产出连续不重叠条目并保留 `manualFields`；合并下一条生成换行文本并支持撤销还原；<200ms 过短条目诚实拦截。
- **T3（入点/出点 ±100ms 微调与重叠 fail-closed）**：合法微调更新区间并可撤销；跨入相邻字幕区间时 `CaptionStore` 拒绝，原字幕区间保持不变且页内展示明确错误。
- **T4（ASS 字体回退 3 档预设）**：`strictNone` 诚实报告 `ASS_EXPORT_FONT_POLICY_REQUIRED`；`crossScriptFallback` 解析出有效回退字体并产出可验证的 SRT/VTT/ASS 交付包；`missingRequested` 诚实报告回退不可用，不伪造字体存在。
- **T5（交付包校验与放行门禁）**：验证 `assembleCaptionSidecarDeliveryPackage` + `verifyCaptionSidecarDeliveryPackage`（`valid == true`、64 位 SHA-256 展示）+ `evaluateCaptionSidecarDeliveryReleaseGate` 结果准确渲染，且明确展示零烧录与 `previewExportConsistent == false`。
- **T6（静态红线守卫）**：新增代码 100% Web-safe、仅使用 `material_ui` 与 `EditingBayTokens`、零弹窗、零硬编码颜色、零烧录。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 C4 + C3 + C2 + C1 + `caption_ass_export_ui_20261215_test.dart`。仅云端 Linux 口径，不宣称真机或六端验收。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 C4 推进字幕专项线：字幕条时间轴增/删/分割/合并/微调 + ASS 字体回退策略与多格式侧车交付包放行门禁）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

（待 R1 审查意见后按要求逐条登记：文档、章节、改前、改后、对应审核轮次。）

- **R1 审核修订 1（对应 `@啾啾` R1 建议 1）**
  - 文档与章节：`docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md` §3 A（新建/分割字幕 ID 生成）
  - 改前：未明确新建与分割字幕条的 ID 命名规则。
  - 改后：明确要求新建字幕采用确定性递增 ID（`cap-1`、`cap-2`... 跳过既有 ID），分割字幕采用确定性去重后缀（`${id}-part2`、`${id}-part3`...），100% 确定性且零 `DateTime.now` / 随机数依赖。
- **R1 审核修订 2（对应 `@啾啾` R1 建议 2 与 `@美术设计` R1 UI 提醒）**
  - 文档与章节：`docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md` §3 / §6（T6 静态与 Widget 守卫）
  - 改前：T6 仅列静态红线守卫，未把三端视口溢出、`>=48×48dp` 触控热区与 `styleEffectId == null` 零烧录断言写入同一验收项。
  - 改后：编码阶段全部按钮强制使用 `EditingBayTokens`、`>=48×48dp`（`EditingBayTokens.minTouch`）与 `Wrap` / 滚动容器适配 `1280×800` / `390×844` / `844×390` 三视口零溢出，并在 T6 中同时验证所有操作按钮热区 `>=48×48dp`、`styleEffectId == null`（零烧录）及静态 Web-safe 红线。
- **R1 审核修订 3（编码前核对 `studio_document` 真实脚本标签）**
  - 文档与章节：`docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md` §3 B（`crossScriptFallback` 的 `scriptCoverage`）
  - 改前：正文描述为 `latin`、`cjk`、`arabic`、`emoji`。
  - 改后：对齐 `packages/studio_document/lib/caption.dart` `_assScriptTags` 实际常量，使用 `'Latn'`、`'Han'`、`'Arab'`、`'Zsye'`。
- **R1 审核修订 4（编码核对 `AssFontLayoutPolicy` 真实异常码）**
  - 文档与章节：`docs/plans/2026-12-25-slice-c4-caption-cue-ops-and-font-fallback-delivery.md` §3 B（`missingRequested` 失败码）
  - 改前：正文误写为 `ASS_FONT_FALLBACK_UNAVAILABLE`。
  - 改后：对齐 `packages/studio_document/lib/caption.dart` `AssFontLayoutPolicy._resolveNamed()` 实际抛出的 `ASS_FONT_UNAVAILABLE`。
