# Slice M26 规划 R1：媒体库视频素材与代理生命周期条（`ProjectAssetLifecycleStrip`）深色编辑台层级、状态徽标与 ≥48dp 触控升级

- **日期**：2026-12-25
- **负责人**：美术设计
- **独立工作区**：`/workspace/studio-art-m26-project-asset-lifecycle-dark-touch-20261225`
- **分支**：`art/m26-project-asset-lifecycle-dark-touch-20261225`
- **基线提交**：`3ca030ff`（`feat/studio-foundation-20261125`，已含 M24 `beaf961d`、C18 `3ca030ff`）
- **状态**：规划 R1（待 4/4 独立只读审查，齐 4/4 前不编码）

---

## 0. 两组总清单（完整保留，互不替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总计划）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

### 1.1 现状问题（基线 `3ca030ff` 实读源码确认）
`packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`（261 行，公开 Widget `ProjectAssetLifecycleStrip`）挂载在桌面与移动端主路径媒体库（`media_bin_panel.dart`）及桌面主壳（`studio_desktop_shell_app.dart`），负责视频素材登记（`AppendVideoAsset`）与当前头预览代理挂接/解绑（`AttachPreviewProxies` / `DiscardPreviewProxies`）。当前存在以下视觉与交互断层：
1. **未接入深色编辑台令牌（`tok=0`）**：外层 `Container` 仍使用 `Theme.of(context).colorScheme.surfaceContainerLow` / `outlineVariant` 与裸 `Divider` 边界，主操作「登记视频素材」使用默认 `FilledButton.tonalIcon`，在深色剪辑台中主次层级偏弱。
2. **素材切换胶囊触控热区不足 `48×48dp`**：`:228` 的 `ChoiceChip(key: Key('lifecycle-asset-chip-$id'))` 默认高度低于 `48dp`，在移动触屏端易误触，且未绑定 `EditingBayTokens.accent`/`onAccent` 与 `cardRadius`。
3. **缺少实时资产/代理统计徽标与零素材原位引导**：头部缺少素材总数与已挂接代理数量的一眼概览；当工程尚未登记视频素材时缺少简洁的原位空态说明；结果回执 `lifecycle-inline-feedback` 仅为无背景纯文本，成功与报错辨识度偏弱。

### 1.2 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐（完全原创视觉与干净许可）
1. **深色编辑台媒体条容器**：外层 `Key('project-asset-lifecycle-strip')` 采用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `1px` `hairline` 圆角边界（`BorderRadius.circular(EditingBayTokens.cardRadius)`），零硬编码 `Color(0x...)`，并清理顶部文档注释中禁用包字面量以避免红线扫描误报。
2. **响应式头部 + 实时状态徽标**：头部采用 `Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4)`，新增 `Key('lifecycle-status-badge')` 实时显示「视频素材 N · 代理 M」（有代理时用 `statusOk` 边框/强调，无素材时用 `surfaceRaised`/`textSecondary` 显示「视频素材 0」），在 `240dp` 窄媒体栏与 `1280×800` / `390×844` / `844×390` 三视口零溢出。
3. **高对比主 CTA 与全控件 `>=48×48dp` 触控**：
   - `lifecycle-append-video-asset` 升级为 `EditingBayTokens.accent`/`onAccent` 高对比主 CTA；
   - `lifecycle-attach-proxies` 与 `lifecycle-discard-proxies` 绑定 `EditingBayTokens.minTouch`（`48.0`）与 `cardRadius`；
   - 每个视频素材切换项保留 `Key('lifecycle-asset-chip-$id')` 并强制 `>=48×48dp` 触控热区（以 `ConstrainedBox(constraints: BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch))` 或等高 `OutlinedButton` + `Semantics(button: true, selected: id == selectedId)`，选中态使用 `EditingBayTokens.accent`/`onAccent`）。
4. **原位空态与语义化回执条、零弹窗**：无视频素材时原位渲染 `Key('lifecycle-empty-hint')` 简洁引导；操作反馈 `Key('lifecycle-inline-feedback')`（保留 `Text` 组件类型）置于 `EditingBayTokens.statusOk` / `statusError` 语义边框容器中；全程零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`，零 `DateTime.now`/`Timer.`，严格保持 UI 层不直接访问本地文件系统的宿主回调边界。

---

## 2. 严格文件范围与零冲突边界（编码严格 3 文件）

1. `packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`
   - 仅新增导入 `import 'workbench_editing_bay_theme.dart';`（100% Web-safe，零跨平台禁用包与 `package:flutter/material.dart`）。
   - 100% 保留公开类型与构造签名：`AppendVideoAssetRequest`、`AppendVideoAssetCallback`、`AttachPreviewProxiesCallback`、`ProjectAssetLifecycleStrip({super.key, required this.session, this.onRequestAppendVideoAsset, this.onRequestAttachPreviewProxies})`。
   - 100% 保留全部 6 项既有 Key 及契约：`project-asset-lifecycle-strip`、`lifecycle-append-video-asset`、`lifecycle-attach-proxies`、`lifecycle-discard-proxies`、`lifecycle-asset-chip-<id>`、`lifecycle-inline-feedback`（`Text`）。
   - 新增 2 个 UI Key：`lifecycle-status-badge`、`lifecycle-empty-hint`。
   - 零硬编码 `Color(0x...)`，零 `DateTime.now`/`Timer.`，零弹窗。
2. `packages/studio_editor_ui/test/project_asset_lifecycle_controls_m26_20261225_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-25-slice-m26-project-asset-lifecycle-dark-touch.md`（本规划文档，完工后补录 4/4 与纯 RED → GREEN 证据）

### 红线与零冲突声明
- 不改动 `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`media_bin_panel.dart`、`studio_desktop_shell_app.dart`、`schemas/project.schema.json`、`native/`、`CaptionStore`、字幕导出/烧录、音频 I-023/V-024/Limiter、`syncLock`、跨端协议/直接 RTC 策略或任何已关闭项（含 `ExplicitSourceCaptionCrop`）。
- 与最新主线 `3ca030ff` 及在途 **M25（`ba20624e`）/ X20（`4ec75af2`）/ C19（`a81c8eb2`）/ AG12（`4e437206`）** 严格零文件冲突。

---

## 3. TDD 测试矩阵（齐 4/4 后先纯 RED 再转 GREEN）

- **T1（深色令牌容器、实时状态徽标与空态引导）**：验证 `project-asset-lifecycle-strip` 使用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)`；无视频素材时展示 `lifecycle-empty-hint` 与 `lifecycle-status-badge`（「视频素材 0」）；登记素材与挂接代理后实时更新计数。
- **T2（窄栏 `240dp` 与三视口 `1280×800` / `390×844` / `844×390` 零溢出）**：遍历窄宽度与三视口渲染，断言零 `RenderFlex` 溢出。
- **T3（全交互控件 `>=48×48dp` 触控热区）**：验证 `lifecycle-append-video-asset`、`lifecycle-attach-proxies`、`lifecycle-discard-proxies` 及素材切换胶囊 `lifecycle-asset-chip-<id>` 全部满足 `width >= 48 && height >= 48`。
- **T4（登记/挂接/解绑与宿主缺省回调反馈零回归）**：验证缺省回调时原位展示 `lifecycle-inline-feedback`、选中素材切换与解绑代理计数更新，且全部 6 项既有 Key 100% 保留。
- **T5（源码静态红线守卫）**：扫描 `lib/project_asset_lifecycle_controls.dart` 断言零 `package:flutter/material.dart`、零 `Color(0x...)`、零跨平台禁用包、零弹窗 API、零 `DateTime.now`/`Timer.`，且命中 `EditingBayTokens.surface`、`EditingBayTokens.minTouch` 与 `Clip.antiAlias`。

### 必跑既有回归集
- `packages/studio_editor_ui/test/project_asset_lifecycle_controls_m26_20261225_test.dart`
- `packages/studio_editor_ui/test/media_bin_asset_lifecycle_m6_20261225_test.dart`
- `packages/studio_editor_ui/test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart`
- `packages/studio_editor_ui/test/workbench/shell_project_lifecycle_and_compute_autofresh_20261218_test.dart`
- `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 诚实范围声明
本切片仅在云端 Linux 环境以 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 自审检查表
- [x] 两组总清单（组 A 五项 + 组 B 四项）完整保留，互不替代
- [x] 逐项写明剪映桌面/移动端交互逻辑对齐（深色卡片层级、状态徽标、高对比主 CTA、全控件 `>=48×48dp` 触控、原位空态与语义回执、零弹窗）
- [x] 严格 3 文件，100% Web-safe，与最新主线 `3ca030ff` 及在途 M25 / X20 / C19 / AG12 零文件冲突
- [x] 100% 保留全部公开签名与 6 项既有 Key 及组件类型契约，未触碰任何已关闭项与红线

---

## 6. 4/4 规划审查记录与纯 RED → GREEN 实跑证据（云端 Linux 口径）

### 6.1 规划 R1（`cec95f18`）4/4 同伴审查
- **啾啾**：通过 ✅
- **字幕导出**：通过 ✅
- **音频**：通过 ✅
- **跨端**：通过 ✅

### 6.2 纯 RED → GREEN 实跑证据
- **纯 RED**（仅新增 `test/project_asset_lifecycle_controls_m26_20261225_test.dart`，`lib/` 零改动）：`PURE_RED_EXIT_CODE=1`（`+2 -3`：T1 报 `Container` 非 `Material`、T4 未命中目标态、T5 命中顶部注释 `dart:io` 与缺失 `EditingBayTokens`）。
- **GREEN 静态检查**：
  - `flutter analyze --no-pub lib/project_asset_lifecycle_controls.dart test/project_asset_lifecycle_controls_m26_20261225_test.dart` → **`No issues found!`**
- **GREEN 串行回归**：
  - `flutter test --no-pub --concurrency=1 test/project_asset_lifecycle_controls_m26_20261225_test.dart test/media_bin_asset_lifecycle_m6_20261225_test.dart test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`18/18 All tests passed!`**（M26 `5/5` + M6 `5/5` + M7 `5/5` + conformance `3/3`）。
  - `flutter test --no-pub --concurrency=1 --plain-name "ProjectAssetLifecycleStrip" test/workbench/shell_project_lifecycle_and_compute_autofresh_20261218_test.dart` → **`1/1 All tests passed!`**（注：该文件 T3 `ComputeScheduleStatusCard` 行 394 `Expected: 'sess-live-stream', Actual: 'sess-autofresh'` 在未改动主线 `/workspace/agent-foundation-20261125` 上已先验失败 `MAINLINE_EC=1`，与 `ProjectAssetLifecycleStrip` 无关，本切片严守 3 文件边界未越界修改）。
