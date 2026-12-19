# P1-1 UI Batch 28 纯文档规划：人物页 `CharactersPage` 接入 `CharacterLookPreview` 实景三视图/表情预览（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再基于届时最新主线进入先红后绿 TDD 编码）。
> **基线**：`023c3c30`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-art-ui-batch28-p1-characters-look-plan-20261219`，分支 `art/ui-batch28-p1-characters-look-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **来源**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §7 P1 第 6 项（P0-A/B/C 三项现已全部完成并送审/合入，按既定优先级切入 P1）。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试验证口径；`CharacterLookPreview` 为原创 2D 三视图/表情预制浏览器（`CharacterLookPreview.honestyCopy` 常驻展示：`original 2D starter placeholder / not glTF / not NeRF / I-061 and V-026 unclaimed`），**不宣称** glTF/NeRF 运行时、I-036 完整人物库、声线克隆放开、六端真机或商店发行验收通过。

---

## 1. 现状与缺口（基于 `023c3c30` 实码核实）

1. **`packages/studio_editor_ui/lib/art_reachability_surfaces.dart:856–965`（`CharactersPage`）**：
   - 当前「预制角色巷」仅渲染 3 张静态占位卡（`look-anchor` 安可 / `look-blaze` 布莱兹 / `look-cove` 寇芙），每张卡均为 `Icons.person_outline` + 文案 `'占位预制'` + 空回调 `onTap: () {}`，点击无任何反馈，且无法预览真实三视图与表情。
2. **`packages/studio_prefab_assets/lib/character_look_preview.dart:13–364`（`CharacterLookPreview`）**：
   - 已落地原创 2D 角色三视图（`front`/`side`/`back`）与表情（`neutral`/`happy`/`focused`）交互预览组件，且 `packages/studio_editor_ui/pubspec.yaml:59` 已直接依赖 `studio_prefab_assets`，`studio_prefab_assets.dart:9` 已导出 `CharacterLookPreview`，但尚未接入 `CharactersPage`。

---

## 2. 方案与改动清单（仅编码阶段修改，本提交零代码）

### 2.1 `packages/studio_prefab_assets/lib/character_look_preview.dart`（向后兼容小扩展）
- 为 `CharacterLookPreview` 新增 2 个可选参数（均默认 `null`，100% 向后兼容既有 `character_look_preview_test.dart`）：
  - `final String? selectedLookId;`（外部受控/同步选中的角色 `lookId`，`didUpdateWidget` 中响应变更）；
  - `final ValueChanged<String>? onLookSelected;`（组件内部切换角色时通知外层同步高亮）；
- 保持 `CharacterLookPreview.panelKey`、`CharacterLookPreview.honestyKey`、`CharacterLookPreview.honestyCopy` 原样锁定不可关闭。

### 2.2 `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`（`CharactersPage`）
- `CharactersPage` 新增 2 个可选参数（均默认 `null`，100% 向后兼容既有 `hub_page_shells_test.dart`、`voice_clone_character_panel_20261217_test.dart` 与 `voice_clone_drawer_consent_slice2_20261218_test.dart`）：
  - `final PrefabAssetLoader? prefabLoader;`
  - `final LookCatalog? lookCatalog;`
- **去除占位卡片与空 `onTap`**：
  - 保留既有 3 个 `Key('character-lane-look-anchor')` / `Key('character-lane-look-blaze')` / `Key('character-lane-look-cove')`；
  - 将每张角色巷卡片改为可点击选中（更新 `_selectedLookId`，零空回调 `onTap: () {}`），使用 `EditingBayTokens` 令牌区分选中/未选中边框与高亮底色（`EditingBayTokens.surfaceRaised` / `EditingBayTokens.accent` / `EditingBayTokens.hairline`），文案由 `'占位预制'` 改为真实状态提示（`'当前预览'` / `'点击预览三视图'`），并确保触控尺寸 `>= 48×48dp`；
  - 在角色巷卡片下方直接内联挂载 `CharacterLookPreview(loader: widget.prefabLoader, catalog: widget.lookCatalog, selectedLookId: _selectedLookId, onLookSelected: ...)`，实现「点击角色巷卡片 ↔ 三视图/表情预览」双向联动；
  - 「声线」区域、`VoiceConsentLedger` 与 `characters-open-voice-clone` 按钮保持 100% 原样，零触碰声线克隆门禁。

### 2.3 明确零触碰清单
- `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、28 个既有 `*_strip.dart`；
- `packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_peer_*`、`native/`；
- 字幕导出域（`CaptionStore` / 外挂零烧录）、音频域（`SetAudioTrackState` / `syncLock` / 声线克隆门禁）、跨端域（`DevicePairingPanel` / `shell_panel_host.dart`）；
- `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance` 与冻结测试。

---

## 3. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

新增测试文件：`packages/studio_editor_ui/test/characters_page_look_preview_20261219_test.dart`
- **T1（真组件挂载与去占位）**：渲染 `CharactersPage`（传入真实 `PrefabAssetLoader` 或测试 `LookCatalog`），断言 `find.byKey(CharacterLookPreview.panelKey)` 存在、`find.byKey(CharacterLookPreview.honestyKey)` 常驻展示 `CharacterLookPreview.honestyCopy`、且页面不再出现 `'占位预制'` 文案。
- **T2（角色巷卡片点击联动，零空 `onTap`）**：依次点击 `character-lane-look-blaze` 与 `character-lane-look-cove`，断言选中态切换（`'当前预览'` 跟随移动）且 `CharacterLookPreview` 同步切换当前预览角色。
- **T3（三视图/表情交互 & `>= 48×48dp` + 零弹窗）**：在 `CharactersPage` 内联操作三视图/表情切换无异常，全部角色巷卡片高度 `>= 48dp`，全程零弹窗。
- **T4（声线区域向后兼容与回归）**：既有 `hub_page_shells_test.dart`、`voice_clone_character_panel_20261217_test.dart`、`voice_clone_drawer_consent_slice2_20261218_test.dart` 与 `packages/studio_prefab_assets/test/character_look_preview_test.dart` 全部通过。
- **T5（静态门禁）**：新增测试与修改文件 `Color(0x`（新改动行）、`dart:io|dart:ffi|package:studio_sdk/studio_sdk\.dart|package:flutter/material\.dart|showDialog|AlertDialog|\bDialog\b` **0 命中**；`dart analyze` 零新增问题。

---

## 4. 自审清单

- [x] 已对照 `023c3c30` 核实 `CharactersPage`（`art_reachability_surfaces.dart:856–965`）、`CharacterLookPreview`（`character_look_preview.dart:13–84`）与 `pubspec.yaml:59` 真实依赖和导出，零虚构接口。
- [x] 全量新增参数均默认 `null`，100% 兼容既有 `hub_page_shells_test.dart`、`voice_clone_*_test.dart` 与 `character_look_preview_test.dart`。
- [x] 全量使用 `EditingBayTokens` + `package:material_ui/material_ui.dart` + `>= 48×48dp` + 零弹窗，锁死 `CharacterLookPreview.honestyCopy` 诚实徽章与云端 Linux 本机 Widget 测试口径。
- [x] 零触碰字幕导出、音频/声线克隆门禁、跨端（与 XD10 Batch 26 零文件冲突）、`studio_document`、`studio_sdk`、barrel、schema v9 与冻结测试。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 5. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `023c3c30` 起草 P1-1 UI Batch 28 纯文档规划，将已落地的 `CharacterLookPreview` 原创 2D 三视图/表情预览组件内联接入 `CharactersPage` 并移除占位卡片与空 `onTap`；送四方审核。
- **R2（2026-12-19 编码验收实证）**：
  - 基线：`5ab6b882`（含 P0-A/B/C 与 XD10 Batch 26）；独立分支 `art/ui-batch28-p1-characters-look-code-20261219`，`push=DISABLED`。
  - **RED**：先写 `packages/studio_editor_ui/test/characters_page_look_preview_20261219_test.dart`（T1–T3），实跑 **0/3（3/3 失败）**（T1 缺 `prefab-character-look-preview`，T2 缺 `当前预览` 选中态，T3 缺 `prefab-look-role-left`）。
  - **GREEN**：
    - `packages/studio_prefab_assets/lib/character_look_preview.dart` 新增可选 `selectedLookId` / `onLookSelected`（均默认 `null`，`didUpdateWidget` 同步切换且找不到 `lookId` 时安全回退首项，不抛异常）；
    - `packages/studio_editor_ui/lib/art_reachability_surfaces.dart` 将 `CharactersPage` 角色巷 3 张卡片映射至真实预制角色（`look_example_traveler` / `look_mystery_detective` / `look_urban_director`），移除 `'占位预制'` 与空 `onTap: () {}`，全走 `EditingBayTokens` + `>= 48×48dp` + 零弹窗，并在「声线」区域下方内联挂载 `CharacterLookPreview`（保留 `SingleChildScrollView` 并将「声线」按钮维持在首屏可视区，确保既有 `hub_page_shells_test.dart` 与 `voice_clone_drawer_consent_slice2_20261218_test.dart` 无需额外滚动即 100% 兼容）；
    - T1–T3（`characters_page_look_preview_20261219_test.dart`）：**3/3 全绿**；
    - T4 回归（`hub_page_shells_test.dart` + `voice_clone_character_panel_20261217_test.dart` + `voice_clone_drawer_consent_slice2_20261218_test.dart` + `character_look_preview_test.dart`）：**18/18 全绿**（合计 **21/21 全绿**）；
    - T5 静态门禁（新增/改动行 `Color(0x`/`dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`/`showDialog`/`AlertDialog`/`\bDialog\b`）：**0 命中**；
    - `dart analyze`（4 个改动与测试文件）：**`No issues found!`**。
  - **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试验证口径，不宣称 glTF/NeRF 运行时、I-036 完整人物库、声线克隆放开、六端真机或商店发行验收通过。
