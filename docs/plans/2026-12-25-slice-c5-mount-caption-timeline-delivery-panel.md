# Slice C5 规划 R1：`ProfessionalInspector`「动态字幕」页内联默认折叠挂载 `CaptionTimelineDeliveryPanel`（C4 闭环接入）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：字幕导出
- **基线**：`feat/studio-foundation-20261125` = `a9ccc416`（已合入 M1–M6、C1–C4、X3–X4、U8a、U8b-wire 1–4）
- **独立工作区**：`/workspace/studio-caption-c5-20261225` · 分支 `caption/c5-mount-timeline-delivery-panel-20261225`（`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R1，零源码改动**。齐 4/4 且 `@啾啾` 审查通过前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice C1–C3**：`InspectorCaptionStyleControls`、`CaptionBatchDiagnosticsPanel`、`CaptionMotionImportPanel` 均已合入主线并挂载到 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 的 `'动态字幕'` 页签。
- **Slice C4（`a3a6501d` → 已入主线 `2e7203ba`）**：`CaptionTimelineDeliveryPanel`（字幕时间线增删拆合/`±100ms` 微调 + ASS 字体回退三档策略 + Sidecar 交付包 SHA-256 门禁）已合入主线并通过 26/26 云端 Linux 回归。

## 2. 仍未完成的真实缺口（字幕 I-010 专项工作台闭环最后一公里）

经实读 `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（L343–373）核实：

- `'动态字幕'` 页签已依次挂载 C1 `InspectorCaptionStyleControls`、C2 `_CollapsibleMountedPanelSection(toggleKey: 'm4-mount-c2-toggle')`、C3 `_CollapsibleMountedPanelSection(toggleKey: 'm5-mount-c3-toggle')` 与只读 `CaptionDeliveryDiagnosticsDock`；
- 唯独 C4 `CaptionTimelineDeliveryPanel` 尚未在 `'动态字幕'` 页签中挂载，导致用户在工作台右侧检视器内尚无法一键展开进行字幕增删拆合、`±100ms` 微调、三档 ASS 字体回退实测及 Sidecar 交付包 SHA-256 门禁核验。

## 3. 本切片范围（严格 3 文件，100% Web-safe，与 M7 / A7 / U8c / 跨端线零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/professional_workbench_panels.dart`**：
   - 导入 `package:studio_editor_ui/caption_timeline_delivery_panel.dart`；
   - 在 `'动态字幕'` 页签中紧接 C3 `_CollapsibleMountedPanelSection` 之后，复用既有深色折叠容器 `_CollapsibleMountedPanelSection` 默认折叠挂载 `CaptionTimelineDeliveryPanel(controller: c)`：
     - `toggleKey: const Key('c5-mount-c4-toggle')`
     - `bodyKey: const Key('c5-mount-c4-body')`
     - `title: '字幕时间线编辑与 ASS 字体回退/交付包（C4）'`
     - `subtitle: '增删拆合 · ±100ms 微调 · 字体回退 · SHA-256 交付门禁'`
   - 保持默认折叠、零弹窗、100% 向后兼容、`EditingBayTokens` 语义色与 `>=48×48dp` 触控热区，不改动任何既有 C1/C2/C3 键名或布局。
2. **Create `packages/studio_editor_ui/test/caption_timeline_delivery_mount_c5_20261225_test.dart`**：T1–T5 完整覆盖默认折叠、展开后真实增删拆合 Undo/Redo、ASS 字体回退三档与 SHA-256 门禁、三视口响应式零溢出与静态红线守卫。
3. **Create `docs/plans/2026-12-25-slice-c5-mount-caption-timeline-delivery-panel.md`**：本规划文档。

## 4. 剪映交互对齐表

| 交互场景 | 剪映习惯 | 本切片 C5 实现 |
|---|---|---|
| 检视器空间占用 | 右侧属性栏默认收起高密度高级区块，不遮挡视频预览 | 默认折叠 `_CollapsibleMountedPanelSection`，不抢占主预览与既有 C1/C2/C3 视图 |
| 单击展开/收起 | 原地展开，零二级模态弹窗 | 点击 `c5-mount-c4-toggle`（`>=48×48dp`）原地显示 `c5-mount-c4-body`，零 `showDialog` |
| 字幕增删拆合与微调 | 立即生效、一步 Undo/Redo、保护手改字段 | 展开后直连 `CaptionTimelineDeliveryPanel`，所有写入走官方 `DesktopWorkbenchSession` |
| 窄屏/移动横竖屏适配 | 折叠栏与内部操作条自适应换行不爆框 | `1280×800`、`390×844`、`844×390` 三视口零溢出且触控热区 `>=48×48dp` |
| 诚实出口边界 | 导出外挂与烧录分离，不隐藏回退告警 | 完整保留 C4 三条永久诚实锁（`previewExportConsistent=false`、零 MP4/预览烧录、仅云端 Linux 验证） |

## 5. TDD 与验证计划

- **先写失败测试（RED）再实现（GREEN）**：
  - **T1（默认折叠与既有挂载兼容）**：`ProfessionalInspector` 切到 `'动态字幕'` 时，`c5-mount-c4-toggle` 可见、`c5-mount-c4-body` 默认隐藏；既有 C1 / `m4-mount-c2-toggle` / `m5-mount-c3-toggle` 完好无损。
  - **T2（展开交互与单步 Undo/Redo）**：点击 `c5-mount-c4-toggle` 原地展开 `CaptionTimelineDeliveryPanel`，在真实检视器内执行新增/微调字幕并通过单步 Undo/Redo 恢复，确认零烧录（`styleEffectId == null`）。
  - **T3（ASS 字体回退与 SHA-256 交付包门禁）**：展开后切换三档字体回退并核验 `ASS_FONT_SUBSTITUTED` / `ASS_FONT_UNAVAILABLE`、SHA-256 摘要及 3 条不可关闭诚实锁。
  - **T4（三视口响应式与 `>=48×48dp` 热区）**：`1280×800`、`390×844`、`844×390` 展开 C4 后零溢出、`c5-mount-c4-toggle` 尺寸 `>=48×48dp`。
  - **T5（静态红线守卫）**：确认 `professional_workbench_panels.dart` 新增区块零 `dart:io` / `dart:ffi` / `showDialog` / `Color(0x` / `syncLock`。
- **云端 Linux 实跑命令**（仅云端 Linux Flutter Widget 真实路径，不宣称全平台/真机验证、任意 ASS 无损往返或预览导出完全一致）：
  - `flutter analyze --no-pub lib/professional_workbench_panels.dart test/caption_timeline_delivery_mount_c5_20261225_test.dart`
  - `flutter test --no-pub --concurrency=1`（C5 + C4 + C3 + C2 + C1 + M4 + M5 串行回归）

## 6. 绝对红线

- 零触碰 `studio_desktop_shell_app.dart`（避开 M7）、`audio_diagnostics_dock.dart` / `studio_sdk`（避开 A7）、`studio_document` / `studio_store`（避开 U8c）、`apps/`、`schemas/project.schema.json`、`user_version=9`、`native/`、`syncLock`；
- 绝不向 MP4 或预览帧烧录字幕或标记；绝不宣称任意 ASS 无损往返或六端硬件验收。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 C5 完成字幕 C1–C4 检视器全链路闭环挂载）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

- **R1 4/4 审查通过与修订 1（`@啾啾` / `@跨端` 非阻塞意见）**
  - 文档与章节：`docs/plans/2026-12-25-slice-c5-mount-caption-timeline-delivery-panel.md` §5 T5（静态红线守卫）
  - 改前：T5 仅泛称拦截 `Color(0x`，未明确说明放行 `_CollapsibleMountedPanelSection` 既有的 `Color(EditingBayTokens...)`。
  - 改后：明确 T5 静态守卫仅拦截新增硬编码十六进制颜色字面量（`Color(0x...`），不误伤既有的 `Color(EditingBayTokens...)` 语义色；同步记录 R1 已获 `@啾啾` / `@跨端` / `@音频` / `@美术设计` 4/4 审查通过。
