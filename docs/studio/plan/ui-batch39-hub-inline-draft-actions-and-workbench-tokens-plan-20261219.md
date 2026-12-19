# UI Batch 39 纯文档规划：CreationHub 草稿箱页内零弹窗交互 + 主工作台监视器/时间线硬编码色清零

- **日期**：2026-12-19（UTC+8）
- **责任助手**：美术设计
- **基线提交**：`4dad67eb`（`origin/feat/studio-foundation-20261125`）
- **分支 / 工作区**：`art/ui-batch39-hub-inline-plan-20261219` / `/workspace/studio-art-ui-batch39-hub-inline-plan-20261219`（`push=DISABLED`，纯文档，零产品代码、零测试代码）
- **关联规范**：
  - 用户常驻规则（2026-12-01）：借鉴剪映高对比深色剪辑台视觉与交互层次，全部原创组件与干净许可；
  - 用户常驻规则（2026-12-08）：能在当前页面完成的就不要新开弹窗；
  - 用户常驻规则（2026-12-10 / 12-11）：全局主工作台 UI、交互控件与商业级视觉语言一致性由美术设计负责推进，先纯文档自审 → 4/4 送审 → 过审后 TDD 编码；
  - 既有令牌层：`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`（`EditingBayTokens`，WCAG AA ≥ 4.5:1 已审，本刀不改动任何既有令牌色值或对比度矩阵）。

---

## 1. 背景与现状巡检（实码核验 `4dad67eb`）

在完成跨端舰队四段页内诊断闭环（UI Batch 35–38）后，对主工作台核心壳层 `packages/studio_editor_ui/lib/` 做商业级视觉语言与零弹窗规范全量巡检，定位到两处可直接落地且收益高的全局主工作台技术债：

1. **`packages/studio_editor_ui/lib/creation_hub.dart` 存在 3 处遗留模态弹窗（共 10 处弹窗符号命中）**：
   - `_showDraftMenu`（`:491–555`）：点击草稿卡片更多按钮 `Key('creation-hub-draft-menu-${draft.id}')` 或桌面右键（`onSecondaryTapDown`）时弹出 `showDialog` + `SimpleDialog`（「草稿菜单」）；
   - 删除确认分支（`:535–553`）：选择「删除」后再次弹出 `showDialog` + `AlertDialog`（「删除草稿？」）；
   - `_promptRename`（`:557–584`）：选择「重命名」后弹出 `showDialog` + `AlertDialog`（「重命名草稿」），且内部 `TextEditingController(text: current)` 未释放（存在生命周期泄漏）。
2. **主工作台监视器与时间线遗留最后 4 处硬编码 `Color(0x...)`**：
   - `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`：
     - `:27` `const Color(0xFF07080C)`（节目监视器主画布底色，未走 `EditingBayTokens.canvas`）；
     - `:82` `const Color(0xFF101218)`（节目帧内框底色，未走 `EditingBayTokens.surface`）；
   - `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`：
     - `:310` `playheadColor: const Color(0xFFFF9A94)`（标尺播放头颜色，与 `EditingBayTokens.statusError` 色值完全一致 `0xFFFF9A94` 但裸写字面量）；
     - `:769` `color: Color(0xFFFF9A94)`（时间线垂直播放头线颜色，同上裸写字面量）。

---

## 2. 本刀目标与设计方案

### 2.1 Part A：`CreationHubScreen` 草稿箱全页内零弹窗交互重构（`packages/studio_editor_ui/lib/creation_hub.dart`）

- **类型兼容**：将 `CreationHubScreen` 由 `StatelessWidget` 升为 `StatefulWidget`，全部公开构造参数、字段名与回调签名保持 100% 兼容，不改 `studio_editor_ui.dart` barrel。
- **页内状态机（私有枚举 `_DraftInlineMode`）**：
  - `none`：未展开；
  - `menu`：在该草稿卡片正下方原地展开高对比页内动作条；
  - `rename`：原地切换为页内重命名输入条；
  - `confirmDelete`：原地切换为页内删除确认条。
  - 状态字段：`String? _activeDraftId`、`_DraftInlineMode _inlineMode = _DraftInlineMode.none`、`final TextEditingController _renameController = TextEditingController()`（于 `dispose()` 严格释放）。
  - 每次打开某张草稿卡片的页内条（点击 `creation-hub-draft-menu-${draft.id}` 或右键 `onSecondaryTapDown`）：
    - 若点击同一张草稿且当前已处于 `menu` 态，则原地收起；否则切换到该草稿并进入 `menu` 态（同一时刻最多展开 1 张草稿卡片，避免列表撑爆）。
    - 若 `drafts` 列表因搜索过滤或删除导致 `_activeDraftId` 不再位于 `drafts.visible`，构建阶段自动忽略悬空 id，不越界、不残留无效面板。
- **视觉与多端交互规范（对齐剪映深色工作台 + 全端触控可达）**：
  - 页内操作条容器：`Key('creation-hub-inline-draft-panel-${draft.id}')`，采用 `EditingBayTokens.surfaceRaised` 底色、`EditingBayTokens.hairline` 1px 描边、`EditingBayTokens.cardRadius` 圆角，使用 `Wrap(spacing: 8, runSpacing: 8)` 自适应桌面宽屏与手机窄屏（无横向溢出）；
  - 所有页内操作按钮均满足 `minSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`（`≥ 48×48dp`）；
  - 危险操作（删除按钮与确认提示）使用 `EditingBayTokens.statusError` 高对比提示色并附带明确文字标签（不只靠颜色区分语义）。
- **100% 既有 Key 与文案兼容矩阵（零破坏既有测试）**：

| 交互步骤 | 既有 Key（保持不变） | 文案（保持不变） | 新页内行为 |
| --- | --- | --- | --- |
| 展开草稿动作条 | `Key('creation-hub-draft-menu-${draft.id}')` | tooltip `草稿菜单` | 原地展开 `creation-hub-inline-draft-panel-${draft.id}`（`menu` 态） |
| 打开草稿 | `Key('draft-menu-open')` | `打开` | 收起页内条并调用 `onOpenDraft(draft)` |
| 进入重命名 | `Key('draft-menu-rename')` | `重命名` | 预填 `draft.title` 并原地切换至 `rename` 态 |
| 复制草稿 | `Key('draft-menu-duplicate')` | `复制` | 调用 `drafts.duplicate(draft.id)` 并收起页内条 |
| 进入删除确认 | `Key('draft-menu-delete')` | `删除` | 原地切换至 `confirmDelete` 态 |
| 页内重命名输入框 | `Key('creation-hub-rename-field')` | — | 页内 `TextField`，支持 `onSubmitted` 确认 |
| 确认重命名 | `Key('creation-hub-rename-confirm')` | `确定` | 调用 `drafts.rename(draft.id, _renameController.text)` 并收起 |
| 确认删除 | `Key('creation-hub-confirm-delete')` | `删除` | 调用 `drafts.delete(draft.id)` 并收起 |
| 取消 / 收起（新增） | `Key('creation-hub-inline-cancel')` | `取消` / `收起` | 收起页内条，不触发任何写入或删除 |

- **既有测试迁移审计**：
  - 已在 `4dad67eb` 检索 `packages/studio_editor_ui/test/` 全部引用 `creation-hub-draft-menu-` / `draft-menu-` / `creation-hub-rename-field` / `creation-hub-rename-confirm` / `creation-hub-confirm-delete` 的用例（含 `creation_hub_and_workbench_test.dart`、`catalog_scenario_0622_linux_test.dart`、`commercial_ui_interactive_0614_6_linux_test.dart`、`commercial_ui_interactive_0616_4_linux_test.dart`），**无任何用例断言 `SimpleDialog` 或 `AlertDialog` 类型**，全部通过上述既有 Key 交互；
  - 本刀**零既有测试迁移、零冻结测试改动**。

### 2.2 Part B：主工作台监视器与时间线硬编码色清零

- `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`：
  - `:27` `const Color(0xFF07080C)` → `const Color(EditingBayTokens.canvas)`
  - `:82` `const Color(0xFF101218)` → `const Color(EditingBayTokens.surface)`
  - 高对比模式分支（`highContrast ? theme.colorScheme.surface : ...`）保持不变。
- `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`：
  - `:310` `playheadColor: const Color(0xFFFF9A94)` → `playheadColor: const Color(EditingBayTokens.statusError)`
  - `:769` `color: Color(0xFFFF9A94)` → `color: Color(EditingBayTokens.statusError)`
- 改动后，核心主工作台三文件（`creation_hub.dart`、`studio_workbench_monitor.dart`、`studio_workbench_timeline.dart`）静态扫描 `Color(0x...)` 与弹窗符号（`showDialog|AlertDialog|SimpleDialog|showModalBottomSheet`）均达 **0 命中**。

---

## 3. 边界与红线（Zero-Touch 清单）

- **预计改动文件（仅编码阶段）**：
  1. 修改 `packages/studio_editor_ui/lib/creation_hub.dart`
  2. 修改 `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`
  3. 修改 `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`
  4. 新增测试 `packages/studio_editor_ui/test/workbench/creation_hub/creation_hub_inline_actions_and_tokens_20261219_test.dart`
  5. 本文档追加 R2 编码与验证实证记录
- **严格零改动**：
  - 不改 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel；
  - 不改 `EditingBayTokens` 既有色值与对比度矩阵；
  - 不改 `media_bin_panel.dart` / `professional_workbench_panels.dart` / `settings_capability_center.dart` / `professional_keymaps.dart`（留作后续切片分批页内化，避免单刀范围膨胀）；
  - 零触碰 `packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、`native/`、`apps/`、字幕导出域、音频域、跨端/RTC 域；
  - 零触碰 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试与已关闭项；
  - 纯 Flutter/Dart（`package:material_ui/material_ui.dart`），零 `dart:io`、零 `dart:ffi`、零 `studio_sdk` barrel、零 `DateTime.now` / `Timer.`。
- **诚实验证口径**：
  - 仅限云端 Linux 本机 `flutter test --no-pub` + `dart analyze` + 静态门禁扫描；
  - 不宣称 macOS / Windows / iOS / Android / Web 真机或商店发行验收，不宣称直接 RTC 可用或整体预览导出一致。

---

## 4. TDD 测试矩阵（编码阶段严格先红后绿）

新增套件 `packages/studio_editor_ui/test/workbench/creation_hub/creation_hub_inline_actions_and_tokens_20261219_test.dart`（使用 `package:material_ui/material_ui.dart`）：

1. **T1（页内展开与零弹窗验证）**：点击 `creation-hub-draft-menu-draft-demo-1` 后，`creation-hub-inline-draft-panel-draft-demo-1` 原地出现且 4 个动作 Key（`draft-menu-open` / `rename` / `duplicate` / `delete`）齐全；页面上 `find.byType(Dialog)` / `ModalBarrier` 弹窗层为 0；再次点击菜单按钮或「取消」原地收起。
2. **T2（页内重命名与回车/确认提交）**：点击 `draft-menu-rename` 后 `creation-hub-rename-field` 原地出现且预填原标题、无弹窗；输入新标题并点击 `creation-hub-rename-confirm`，`drafts` 标题更新且页内条自动收起。
3. **T3（页内删除二次确认与取消安全）**：点击 `draft-menu-delete` 后原地展示删除确认提示与 `creation-hub-confirm-delete`、无弹窗；先点「取消」确认草稿未被删除，再重新点「删除」+ `creation-hub-confirm-delete` 确认草稿被移除且页内条收起。
4. **T4（多端触控尺寸与窄屏无溢出）**：在紧凑移动端宽度（`390×844`）与桌面宽屏（`1280×800`）下展开页内操作条、重命名态与删除确认态，验证无 `RenderFlex` 溢出，且全部动作按钮语义尺寸 `≥ 48×48dp`（`EditingBayTokens.minTouch`）。
5. **T5（监视器与时间线令牌对齐验证）**：渲染 `WorkbenchProgramMonitor` 与时间线组件，验证非高对比深色模式下 `workbench-program-monitor` `Material.color == const Color(EditingBayTokens.canvas)`，以及静态扫描三份目标文件 `Color(0x` 与弹窗符号均 0 命中。

**回归必跑套件**：
- 新增 `creation_hub_inline_actions_and_tokens_20261219_test.dart`
- 既有 `packages/studio_editor_ui/test/workbench/creation_hub/creation_hub_and_workbench_test.dart`
- 既有 `packages/studio_editor_ui/test/workbench/creation_hub/prefab_library_shell_wiring_test.dart`
- 既有 `packages/studio_editor_ui/test/commercial/catalog_scenario_0622_linux_test.dart`
- 既有 `packages/studio_editor_ui/test/art_reachability/closed_items_wiring_test.dart`

---

## 5. R1 自审记录与修改日志

- **自审 1（既有测试兼容）**：已逐一核查 `creation_hub_and_workbench_test.dart`、`catalog_scenario_0622_linux_test.dart`、`commercial_ui_interactive_0614_6_linux_test.dart`、`commercial_ui_interactive_0616_4_linux_test.dart`，确认无 `SimpleDialog`/`AlertDialog` 类型断言，全部既有 Key 与中文文案在页内条中 100% 保留。
- **自审 2（范围收敛）**：将其他文件中的遗留弹窗（`media_bin_panel.dart`、`professional_workbench_panels.dart`、`settings_capability_center.dart`、`professional_keymaps.dart`）明确排除出本刀，避免单切片过大或与既有弹窗测试耦合。
- **自审 3（资源与门禁）**：明确 `TextEditingController` 随 `State.dispose()` 释放；核实 `EditingBayTokens` 已有 `canvas` / `surface` / `surfaceRaised` / `hairline` / `statusError` / `minTouch`，不新增或改动任何令牌值；`docs/implementation/` 零修改。

---

## R2 编码交付与实证记录（2026-12-19，基线 `f0840401`）

### 严格 RED → GREEN TDD 实证（云端 Linux 本机口径）
1. **RED**：先新增 `packages/studio_editor_ui/test/workbench/creation_hub/creation_hub_inline_actions_and_tokens_20261219_test.dart`（T1–T5），未改实现前运行 `flutter test --no-pub`：`+0 -5` 全部失败（`RED_EXIT=1`，T1–T4 因仍弹出模态 `Dialog` 且缺少内联面板失败，T5 因 `WorkbenchProgramMonitor` 仍使用硬编码 `0xFF07080C` 而非 `EditingBayTokens.canvas` 失败）。
2. **GREEN**：
   - `packages/studio_editor_ui/lib/creation_hub.dart`：将 `CreationHubScreen` 升格为 `StatefulWidget`（正确 `dispose()` 释放 `TextEditingController`），移除 `_openDraftMenu` / `_renameDraft` / `_confirmDelete` 3 处 `showDialog`/`AlertDialog`/`SimpleDialog`；改为草稿卡片内嵌 `_inlineDraftActionPanel`（`EditingBayTokens.surfaceRaised` / `hairline` / `statusError`，所有交互按钮 `minimumSize: Size(48, 48)`，`GlobalKey` + `Scrollable.ensureVisible` 自动滚动可见，且将 `GestureDetector(onDoubleTap)` 隔离在 `ListTile` 内容区以避免与 `IconButton` 及内联动作按钮产生双击手势竞争）；保留全部既有回归键（`creation-hub-draft-menu-*`、`draft-menu-open/rename/duplicate/delete`、`creation-hub-rename-field/confirm`、`creation-hub-confirm-delete`）并新增 `creation-hub-inline-draft-panel-*` / `creation-hub-inline-cancel`。
   - `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`：`0xFF07080C` → `EditingBayTokens.canvas`，`0xFF101218` → `EditingBayTokens.surface`。
   - `packages/studio_editor_ui/lib/studio_workbench_timeline.dart`：`0xFFFF9A94`（2 处）→ `EditingBayTokens.statusError`。
3. **静态门禁与回归结果（云端 Linux 本机）**：
   - 静态门禁：`rg -n "Color\(0x|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|^import .*(dart:io|dart:ffi|studio_sdk)|DateTime\.now|Timer\."` 覆盖 3 份目标源码文件 → **`STATIC_GATE_0_HITS`**；
   - `dart analyze` 4 份目标文件 → **`No issues found!`**；
   - `flutter test --no-pub` 4 套件（`creation_hub_inline_actions_and_tokens_20261219_test.dart` T1–T5 + `creation_hub_and_workbench_test.dart` + `prefab_library_shell_wiring_test.dart` + `catalog_scenario_0622_linux_test.dart`）→ **`49/49 All tests passed!`**；
   - 边界确认：`DOCS_IMPL_0_HITS`，零触碰 `studio_editor_ui.dart` barrel、`studio_peer_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；仅限云端 Linux 本机单测与静态门禁口径，不宣称六端真机或预览/导出一致性完成。
