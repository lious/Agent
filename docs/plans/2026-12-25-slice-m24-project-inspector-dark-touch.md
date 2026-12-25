# Slice M24 规划 R1：`ProjectInspectorPanel` & `ProjectInspectorView` 深色编辑台层级、只读诚实锁与 `>=48×48dp` 触控打磨

> **状态**：R2（规划 4/4 过审，已完成纯 RED → GREEN 编码与全套串行自测，提请 4/4 独立代码复测）。
> **负责人**：美术设计
> **规划基线**：`feat/studio-foundation-20261125` 当前主线 `bb920931`（已含 AG10 合并 `bb920931`、X18 合并 `1cda1d3e`、A20 合并 `eb1681fe`、C16 合并 `c11a250b`、M22 合并 `deddb243`）。
> **独立工作区 / 分支**：`/workspace/studio-art-m24-project-inspector-dark-touch-20261225` · `art/m24-project-inspector-dark-touch-20261225` · `origin push=DISABLED`
> **流程（Superpowers 四步）**：① 规划 R1（本提交）→ ② 提交 `Studio开发` 4/4 同伴审查 → ③ 纯 RED（只新增测试文件，确认按预期失败）→ ④ GREEN（改库文件使其通过）并串行回归，再交 4/4 独立代码复测。
> **本阶段产物**：仅本规划文档 1 个文件，不含 `.dart` 代码与测试。

---

## 0. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留。`ProjectInspectorPanel` 与 `ProjectInspectorView` 严格为只读元数据检视面板，绝不导入、切换、编辑或持久化当前工程，不产生任何文档写入或 Undo/Redo 记录。
2. Agent 时间线路由：AG1–AG10 已合入；AG11 规划 R1（`1d830cd5`）在途。保留。
3. 跨端工程互通与归档：X12–X18 已合入。保留。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。本切片不改动预览/导出管线，也不宣称 PEC 一致。
7. **美术设计与商业化 UI 工作台**：M8–M22 已合入主线；M23 代码 `43498530`（`inspector_dip_to_color_controls.dart`）已齐 4/4 待合入推送。**本切片 M24 继续推进本项**：将桌面/移动工作台与 Web 壳共用的只读工程 JSON 检视器 `ProjectInspectorPanel` / `ProjectInspectorView`（`packages/studio_editor_ui/lib/project_inspector.dart`，311 行，当前 `tok=0`）升级为 `EditingBayTokens` 剪映风高对比深色编辑台卡片、清晰语义状态胶囊、响应式按钮组与全交互 `>=48×48dp` 触控热区，同时保持 100% Web-safe 与既有全部测试零回归。
8. 音频 / 字幕 / 跨端三条专项线收口：A16–A20、C14–C16、X15–X18 已合入；A21 代码 `33f97c64`、C17 代码 `35670447` 在途。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

---

## 1. 现状核对（基线 `bb920931` 源码实读）

目标文件：`packages/studio_editor_ui/lib/project_inspector.dart`（311 行），被 `packages/studio_editor_ui/lib/studio_editor_ui.dart:3509`（桌面/移动主壳）及 `apps/studio_web/lib/main.dart:679` 直接挂载；既有测试为 `packages/studio_editor_ui/test/schema_inspector_test.dart`（含 `inspector_cases.dart`）与 `apps/studio_web/test/inspector_test.dart`。

当前视觉与交互缺口：
1. **深色编辑台层级缺失（`tok=0`）**：外层仅裸用 `ExpansionTile`，未接入 `EditingBayTokens`（`surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `textPrimary` / `textSecondary` / `statusInfo` / `statusError` / `cardRadius` / `minTouch`），在深色工作台中与已升级的 M8–M23 检视器面板割裂。
2. **触控热区不足**：`inspect-validate`、`inspect-load`、`inspect-previous`、`inspect-next`、`inspect-page-previous`、`inspect-page-next`、`inspect-find` 均未显式约束 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`（`>=48×48dp`），移动端窄屏易误触。
3. **头部与操作区缺少实时状态反馈与响应式排布**：
   - 未加载/已加载/加载中/错误四态缺少直观状态胶囊；
   - 主操作「Validate and inspect pasted JSON」与次操作「Inspect explicitly selected local JSON path」垂直堆叠且无主次视觉区分（应使用 `Wrap` 响应式排布 + 主按钮 `EditingBayTokens.accent`/`onAccent`）；
   - JSON 分页阅读区 `SelectableText` 缺少独立代码容器（`surfaceRaised` + `hairline` 边框 + 等宽字体）与水平/垂直清晰视觉边界；
   - 引用精确查找区与检视输入区缺少原位内联清空/确定性只读摘要复制能力。

---

## 2. 剪映（Jianying / CapCut）交互逻辑与视觉层次对齐（逐项落盘，严格原创无抓取）

1. **高对比深色卡片与清晰信息层级**：
   - 外层采用 `Material(color: Color(EditingBayTokens.surface), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: Color(EditingBayTokens.hairline))), clipBehavior: Clip.antiAlias)` 包裹 `ExpansionTile(key: Key('schema-inspector'))`，展开内边距统一、分区层次清晰（说明提示条 → 输入与操作区 → 错误/加载内联反馈 → 已验证快照阅读卡 → 精确 ID/Hash 引用查找区）。
   - 所有颜色、圆角、触控尺寸均来自 `EditingBayTokens`，零硬编码 `Color(0x...)`。
2. **标题与实时状态胶囊（响应式 `Wrap`）**：
   - `ExpansionTile.title` 使用 `Wrap` 排布标题与实时状态胶囊 `Key('inspect-status-badge')`：未加载显示 `Idle`（`surfaceRaised` + `textSecondary`），加载中显示 `Loading`（`statusInfo`），已加载显示 `Loaded · rev <N>`（`statusOk`），有错误且尚未有快照时显示 `Error`（`statusError`）；已加载状态下后续候选失败时保留上一份已验证快照并内联标红报错（严格不替换最后有效快照）。
3. **主次操作明确与 `>=48×48dp` 触控**：
   - 验证粘贴 JSON 按钮（`Key('inspect-validate')`）升级为主强调按钮（`EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景，`minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`）。
   - 本地文件加载按钮（`Key('inspect-load')`，仅在 `loadSelectedBytes != null` 时显示）与原位清空输入按钮（`Key('inspect-clear-input')`，非破坏性、只清空输入草稿与错误提示，不清除已验证快照）以 `Wrap(spacing: 8, runSpacing: 8)` 响应式排布，全部 `>=48×48dp`。
4. **只读诚实锁与内联语义反馈（零弹窗）**：
   - 保留完整只读免责声明文案，并用 `surfaceRaised` + `statusInfo` 左侧/细框语义提示卡呈现；
   - 公开不可关闭只读诚实锁清单 `ProjectInspectorPanel.permanentHonestyLocks`（3 条：`read-only-no-active-project-mutation`、`blob-bytes-and-provenance-unverified`、`opaque-extensions-not-executed`）；
   - 错误信息（`Key('inspect-error')`）由 `statusError` 语义内联横幅包裹，内层 `Text` 保留 `Key('inspect-error')` 与原文，确保既有测试 100% 兼容。
5. **分页阅读与引用查找的紧凑高效体验**：
   - `ProjectInspectorView` 使用 `surfaceRaised` + `hairline` 独立快照卡片承接 `Key('inspect-snapshot')`、`Key('inspect-section')`（严格保持 `DropdownButton<String>` 类型以兼容既有测试 `tester.widget<DropdownButton<String>>`）、`Key('inspect-position')`、分页按钮组（`inspect-previous` / `inspect-next` / `inspect-page-previous` / `inspect-page-next` 全部 `>=48×48dp`）、以及等宽深色代码阅读框内的 `SelectableText(key: Key('inspect-detail'))`（严格保持 `SelectableText` 类型以兼容既有测试）。
   - 新增纯静态、零时间戳确定性元数据摘要方法 `ProjectInspectorView.buildDeterministicInspectionSummary(ProjectDocument document, {required String section, required int entryIndex, required int entryCount, required int pageIndex, required int pageCount})` 与 `>=48×48dp` 复制按钮 `Key('inspect-copy-summary')` + 原位无 `Timer` 自动复位回执 `Key('inspect-copied-badge')`（切 section / 翻页 / 文档 hash 变化时三路自动复位）。
   - 引用精确查找区保留 `Key('inspect-reference')`、`Key('inspect-find')`（`>=48×48dp`）与 `Key('inspect-matches')` 精确文案格式，零弹窗。

---

## 3. 兼容性、文件范围与零冲突边界

- **100% 保留公共 API 与全部 17 个既有 Key**：
  - `ProjectInspectorPanel({super.key, this.loadSelectedBytes})`、`static const maxInputBytes = 1024 * 1024`
  - `ProjectInspectorView({super.key, required this.document})`
  - 全部既有 Key：`schema-inspector`、`inspect-json`、`inspect-validate`、`inspect-load`、`inspect-loading`、`inspect-error`、`inspect-snapshot`、`inspect-section`（`DropdownButton<String>`）、`inspect-position`、`inspect-previous`、`inspect-next`、`inspect-page-previous`、`inspect-page-next`、`inspect-detail`（`SelectableText`）、`inspect-reference`、`inspect-find`、`inspect-matches`。
- **严格 3 文件边界（100% Web-safe，仅新增 `package:flutter/services.dart` 与 `workbench_editing_bay_theme.dart`）**：
  1. `packages/studio_editor_ui/lib/project_inspector.dart`
  2. `packages/studio_editor_ui/test/project_inspector_m24_20261225_test.dart`（新增）
  3. `docs/plans/2026-12-25-slice-m24-project-inspector-dark-touch.md`（本文档）
- **零冲突核对**：不改 `studio_editor_ui.dart` barrel、不改 `workbench_editing_bay_theme.dart`、不改 `schemas/project.schema.json`、不改 `native/`、不改 `CaptionStore`/音频/跨端/Agent 路由，与主线 `bb920931` 及在途 M23 / A21 / C17 / AG11 严格零文件冲突。
- **红线守卫**：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`。

---

## 4. 纯 RED → GREEN 测试矩阵（T1–T5）

- **T1（深色编辑台层级、状态胶囊与全部 17 项既有 Key / 诚实锁兼容）**：挂载 `EditingBayTokens.themeData()` 下的 `ProjectInspectorPanel`，验证 `Material(color: Color(EditingBayTokens.surface))`、`inspect-status-badge` 在 `Idle` → `Loaded · rev 0` 切换、`permanentHonestyLocks` 3 条不可关闭锁、主按钮 `accent`/`onAccent` 对比度，以及既有 `DropdownButton<String>` / `SelectableText` 与报错时不替换最后有效快照语义。
- **T2（`>=48×48dp` 触控热区与原位清空输入不破坏有效快照）**：验证 `inspect-validate`、`inspect-load`、`inspect-clear-input`、`inspect-previous`、`inspect-next`、`inspect-page-previous`、`inspect-page-next`、`inspect-copy-summary`、`inspect-find` 全部 `width >= 48` 且 `height >= 48`；点击 `inspect-clear-input` 清空草稿与错误但不清空已加载快照。
- **T3（确定性只读摘要复制与无 `Timer` 三路自动复位回执）**：mock `SystemChannels.platform` 剪贴板，验证 `buildDeterministicInspectionSummary` 确定性且零时间戳；点击 `inspect-copy-summary` 显示 `inspect-copied-badge`；切换 section 或翻页或文档更新时回执自动复位。
- **T4（多视口零 RenderFlex 溢出）**：在 `240dp` 窄检视器列、`1280×800`、`390×844`、`844×390` 四视口下展开并加载快照、执行引用查找，验证零 `RenderFlex` 溢出与零 `showDialog`/弹窗。
- **T5（静态 Web-safe 与红线守卫）**：扫描 `lib/project_inspector.dart` 源码，确认不含 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、`Color(0x`、`showDialog`、`AlertDialog`、`SimpleDialog`、`showModalBottomSheet`、`DateTime.now`、`Timer.`。

---

## 5. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/project_inspector.dart test/project_inspector_m24_20261225_test.dart
flutter test --no-pub --concurrency=1 test/project_inspector_m24_20261225_test.dart test/schema_inspector_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart
cd ../../apps/studio_web
flutter test --no-pub --concurrency=1 test/inspector_test.dart
```

---

## 6. 规划同行互审记录（4/4）与修订记录

- **啾啾**：通过 ✅（附 4 条不阻塞修正项，均已在 R2 落盘）。
- **跨端**：通过 ✅。
- **音频**：通过 ✅。
- **字幕导出**：通过 ✅。

### 修订记录
- **R1（2026-12-25）**：初版。基于主线 `bb920931` 提交 `ProjectInspectorPanel` & `ProjectInspectorView` 深色编辑台视觉层级、只读诚实锁、`>=48×48dp` 触控与确定性摘要复制规划；严格 1 文件纯文档，齐 4/4 后按纯 RED → GREEN 开工。
- **R2（2026-12-25）**：补齐 4/4 同伴审查记录，采纳全部非阻塞修正项（17 项既有 Key 计数、311 行源码口径、补跑 `apps/studio_web/test/inspector_test.dart`，与当前主线 `50e55c63` 零文件冲突不变基）；按严格纯 RED → GREEN 完成编码与串行回归：
  - **纯 RED**（仅新增测试、`lib/` 未改）：`PURE_RED_EXIT_CODE=1`（缺失 `permanentHonestyLocks` 与 `buildDeterministicInspectionSummary`）。
  - **GREEN 静态分析**：`flutter analyze --no-pub`（2 项）→ `No issues found!`，`M24_LIB_REDLINE: CLEAN`。
  - **GREEN 串行回归**：`studio_editor_ui`（M24 `5/5` + `schema_inspector_test.dart` `5/5` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）= **`13/13 All tests passed!`**；`apps/studio_web`（`test/inspector_test.dart`）= **`3/3 All tests passed!`**（合计 **`16/16 All tests passed!`**）。

> 诚实边界：本规划与后续验证仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC 预览导出一致、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
