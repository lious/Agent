# Slice C2 规划：剪映式字幕批量列表编辑与 I-010 诊断/导出预览面板

- **基线提交**：`fb30c01b`（`feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c2-20261225` / `caption/c2-batch-diagnostics-panel-20261225`（`remote.origin.pushurl = DISABLED`）
- **文件边界（纯新增 3 文件，与 U5 / M2 / A5 / X2 零冲突）**：
  1. `docs/plans/2026-12-25-slice-c2-caption-batch-diagnostics-panel.md`
  2. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
  3. `packages/studio_editor_ui/test/caption_batch_diagnostics_panel_c2_20261225_test.dart`
- **明确不触碰**：`professional_workbench_panels.dart`、`compact_workbench_drawer.dart`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`CaptionStore` 准入、`schemas/`、`LICENSE.core`、`docs/implementation/`、`native/`、`apps/`。

## 1. 剪映（CapCut）交互逻辑逐条对齐
1. **剪映「文本 → 批量编辑」字幕列表**：
   - 单一真相源直读 `controller.nleDocument` 的 `captions` 列表，按条目展示时间码范围、正文内容及手改保护徽标（`manualFields`）。
   - 点击任意一条字幕即选中并回填至内联多行输入框，完整保留 Emoji、RTL 阿拉伯/希伯来文本与多行换行（`\n`）。
   - 点击「保存手改」仅更新目标条目正文（经 `cue.withText(..., automatic: false)` 写入 `'text'` 到 `manualFields`），其余条目所有字段与既有 `manualFields` 原样保留，并通过 `controller.applyDocumentEditOperation(SetCaptions(..., automatic: false))` 提交，支持 1 步 Undo/Redo。
   - 若字幕轨已锁定，内联状态栏展示 `FIELD_LOCKED` 拒绝信息，零文档改动、零弹窗。
   - 提供「模拟 ASR 自动重跑」入口，调用 `SetCaptions(..., automatic: true)` 验证对已手改条目返回 `MANUAL_FIELD_LOCKED` 并内联提示，绝不覆盖用户手改文本。
2. **剪映「字幕检查 / 诊断徽标」**：
   - **重叠诊断**：直连 `diagnoseCaptionOverlaps(cues)`（纯函数精确有理数 `Q` 区间检测，不放松 `CaptionStore` fail-closed 准入）。
   - **非整数帧 `Q` 往返**：读取 `timeline.fps`（如 `30000/1001`）展示精确有理数帧率，不经过浮点舍入。
   - **字体回退与样式告警**：实时汇总当前旁挂导出告警数并经 `describeCaptionSidecarWarnings` 展示带原始告警码的中文说明。
   - **零烧录守卫**：校验字幕样式扩展 `styleEffectId == null`，明确标注「独立旁挂 · 零烧录」，不向 MP4 或预览帧烧录字幕。
3. **剪映「导出字幕（SRT / VTT / ASS）」内存只读预览**：
   - 提供 `SRT`、`VTT`、`ASS 静态`、`ASS 动效` 四枚 `>=48×48dp` 切换芯片，直连 `exportCaptionSidecar(document, format, fontPolicy: ..., includeMotion: ...)` 纯内存只读生成。
   - ASS 未提供字体策略时捕获 `ASS_EXPORT_FONT_POLICY_REQUIRED` 并在内联错误栏展示，零弹窗；SRT/VTT 含动效或样式字体策略时诚实展示 `CAPTION_MOTION_DROPPED_FOR_FORMAT:` 与 `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:` 告警。

## 2. 视觉令牌、跨端与红线约束
- 100% Web-safe 纯 Dart/Flutter：零 `dart:io`、零 `flutter/material.dart`、零 `showDialog`/`AlertDialog`、零 `studio_sdk.dart`、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`。
- 全控件满足 `>=48×48dp` 触控，适配 `1280×800`、`390×844`、`844×390` 三视口零溢出。
- 仅限云端 Linux Flutter Widget 本机口径，不宣称任意 ASS 无损往返、六端真机验证或整体预览/导出一致性（`previewExportConsistent` 维持 `false`）。

## 3. 审核修改记录表
| 轮次 | 审核人 | 文档与章节 | 改前 | 改后 | 状态 |
|---|---|---|---|---|---|
| R1 | `@美术设计` | 第 2 节 视觉令牌与诊断徽标配色 | 4 类诊断徽标与预览区未细化具体 `EditingBayTokens` 分色 | 明确重叠/样式降级告警用 `EditingBayTokens.statusWarn`，`ASS_EXPORT_FONT_POLICY_REQUIRED`/`MANUAL_FIELD_LOCKED`/`FIELD_LOCKED` 用 `EditingBayTokens.statusError`，非整数帧 `Q` 与零烧录守卫用 `EditingBayTokens.statusInfo`/`statusOk`，预览区用 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline` | 已落地 |
| R1 | `@啾啾` | 第 1 节 批量字幕列表编辑 | 仅说明单条保存手改走 `SetCaptions(..., automatic: false)` | 明确多条字幕下「保存手改」仅更新目标条目正文，保持其余条目既有字段与 `manualFields` 不丢失，并在 T1 测试中增加双字幕保留断言 | 已落地 |
| R1 | `@音频` / `@跨端` | 全文边界与 Web-safe 口径 | 3 文件纯新增、纯内存只读预览、零音频/跨端触碰 | 无修改项，审查通过 | 已确认 |
| R2 | `@啾啾` | 第 1 节 批量字幕列表编辑 & 诊断徽标 | `_onControllerChanged` 在会话播放头移动/步进触发 `notifyListeners()` 时无条件用已保存正文覆写输入框，导致未保存草稿丢失；T3 仅直接调用 `diagnoseCaptionOverlaps` 未在面板 UI 断言「发现 1 处重叠」徽标 | 新增 `_lastSyncedCueText` 追踪上次同步的已保存正文，仅当选中条目切换或文档已保存正文实际变化（保存/撤销/重做/外部变更）时才回填输入框，播放头步进/拖动保留未保存草稿（新增 T7 覆盖）；为 `CaptionBatchDiagnosticsPanel` 增加可选只读 `diagnosticCuesOverride` 并在 T3 断言 UI 渲染「发现 1 处重叠」徽标（不放松 `CaptionStore` fail-closed 准入） | 已落地 |
