# UI Batch 34（P2-3 / #10）：统一加载 / 空态 / 错误态规范 纯文档规划

- **路线图来源**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` P2 `#10`（P2 路线图收官项）
- **基线提交**：`234899c8`（`origin/feat/studio-foundation-20261125`）
- **范围与性质**：纯文档规划（R1），零业务代码改动，未推送
- **验收口径**：仅限云端 Linux 本机 Flutter Widget/单测口径；不宣称六端真机验收或预览导出整体一致

## 1. 背景与现状审计

基于 `234899c8` 全仓核查 `packages/studio_editor_ui/lib/`：
- 尚无统一的加载 / 空态 / 错误态公共视图组件；
- `CircularProgressIndicator` 全包仅 1 处（`studio_desktop_shell_app.dart` 启动 `_loading` 分支的裸 `Center(child: CircularProgressIndicator())`），缺少说明文案与骨架占位规范；
- 各面板（预设缩略图网格、素材箱、搜索过滤）在空态与错误态下缺少统一的 `EditingBayTokens` 视觉层级、双通道语义标识（图标 + 文本标签，不仅靠颜色）与 `>= 48×48dp` 页内操作/重试按钮。

## 2. 方案对比

### 方案 A（推荐）：新增纯 Flutter `WorkbenchStateView` 规范组件 + 2 处最小无破坏接入
1. **新增 `packages/studio_editor_ui/lib/workbench_state_view.dart`**：
   - 纯 Flutter（`package:material_ui/material_ui.dart` + `EditingBayTokens`），零 `dart:io` / `dart:ffi` / `Color(0x...)` / 弹窗 / `Timer.`；
   - 定义 `WorkbenchStateKind { loading, empty, error }` 与 `WorkbenchStateView`（提供 `.loading` / `.empty` / `.error` 命名构造）；
   - 加载态内置 `CircularProgressIndicator` 与静态确定性骨架条（`WorkbenchSkeletonBar`，基于 `EditingBayTokens.surfaceRaised` + `hairline`，无无限动画/计时器，确保 `pumpAndSettle` 稳定收敛）；
   - 空态与错误态均提供双通道状态标识（图标 + `EditingBayStatus` 文案标签）、标题、可选详情说明、可选错误码胶囊（错误态如实透出错误码，不粉饰成功）及可选页内主操作/重试按钮（`ConstrainedBox(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)` 确保 `>= 48×48dp`）；
   - 支持 `compact` 紧凑模式，适配 `390×844` / `800×600` / `1280×800` 视口零溢出。
2. **2 处最小无破坏接入**：
   - `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：将 `_loading` 分支的裸 `Center(child: CircularProgressIndicator())` 替换为 `const WorkbenchStateView.loading(title: '正在加载工作台与草稿…', showSkeleton: true)`（内部仍保留 `CircularProgressIndicator`，不破坏既有查找断言）；
   - `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`：当 `items.isEmpty` 时渲染 `WorkbenchStateView.empty(...)`（不影响任何非空网格测试）。

### 方案 B（否决）：一次性重写全仓 6 处 `LinearProgressIndicator` 与全部 Phase 6–35 面板
- 改动面过大，极易干扰既有商业化与阶段装配测试断言，不符合小步可验收切片原则。

## 3. 预计改动文件清单（编码阶段）

1. `packages/studio_editor_ui/lib/workbench_state_view.dart`（新增）
2. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（仅替换 `_loading` 分支 1 处）
3. `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`（仅补充 `items.isEmpty` 空态回退）
4. `packages/studio_editor_ui/test/workbench_state_view_20261219_test.dart`（新增 T1–T3）
5. `docs/studio/plan/ui-batch34-p2-state-views-plan-20261219.md`（编码阶段补记 R2 实证）

## 4. 先红后绿 TDD 测试计划（T1–T4）

- **T1（加载态 + 确定性骨架）**：`WorkbenchStateView.loading(showSkeleton: true)` 渲染 `CircularProgressIndicator`、骨架条与标题文案，`pumpAndSettle()` 正常收敛，在 `390×844` 与 `1280×800` 下零溢出；
- **T2（空态 + 页内 CTA + 网格空态接入）**：`WorkbenchStateView.empty` 渲染图标、文案及 `>= 48×48dp` 操作按钮并触发 `onAction`；`PresetThumbnailPreviewGrid` 传入空列表时挂载 `WorkbenchStateView.empty`；
- **T3（错误态 + 诚实错误码 + 重试 CTA）**：`WorkbenchStateView.error` 渲染错误状态双通道标识、错误码胶囊与 `>= 48×48dp` 页内重试按钮，触发 `onAction` 且零弹窗；
- **T4（静态门禁与回归）**：新增文件对 `dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`/`package:flutter/material.dart`/`Timer.` 为 `STATIC_GATE_0_HITS`；`dart analyze` 0 issues；回归 `preset_thumbnail_preview_grid_20261219_test.dart`、`compact_responsive_drawer_20261219_test.dart`、`windows_web_platform_ux_20261219_test.dart` 全绿。

## 5. 红线与边界

- 零触碰 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`EditingBayTokens` 数值与对比度矩阵；
- 零触碰 `studio_document/`、`studio_sdk/`、`studio_peer_*`、`native/`、音频域、字幕导出域（外挂零烧录/`CaptionStore`）、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- 待 UI Batch 33（`d7a9e76b`）合入主线且本规划齐 4/4 后，再基于最新主线开编码分支执行 TDD。

## 6. 自审清单 & R1 修改记录

- **自审项**：已核对仅依赖 `package:material_ui/material_ui.dart` 与 `EditingBayTokens`；骨架条采用静态确定性渲染避免 `pumpAndSettle` 永不收敛；`_loading` 保留 `CircularProgressIndicator` 子节点防回归；全路径无弹窗、按钮 `>= 48×48dp`；诚实限定云端 Linux 本机口径。
- **R1 修改记录（2026-12-19）**：初稿起草完成，明确方案 A 与方案 B 边界、补全 `PresetThumbnailPreviewGrid` 空态接入与 `CircularProgressIndicator` 兼容约束，待四方审阅。
- **R2（2026-12-19 编码验收）**：按齐 4/4 通过的规划（`81564742`）并采纳啾啾关于 `WorkbenchStateView.loading` 可选 `double? progress` 的非阻塞提醒，基于最新主线 `9015f784` 完成严格先红后绿 TDD（`RED_EXIT=1` → GREEN + 回归套件 7 文件全绿）；`STATIC_GATE_0_HITS`、`dart analyze` 0 issues，零触碰 `studio_editor_ui.dart` barrel 与任何跨领域/冻结范围。
