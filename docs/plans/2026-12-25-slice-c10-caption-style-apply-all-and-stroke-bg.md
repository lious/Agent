# Slice C10 规划 R1：桌面/移动端「文本 → 样式」一键应用到全部字幕、重置全部样式与描边/底色细调（2026-12-25 Asia/Shanghai）

- **对应需求**：I-010 字幕样式/字体/ASS 导出主路径收口（Group B 第 8 项「音频/字幕/跨端三条专项线收口」），并响应用户优先推进桌面与移动端高优主路径的要求。功能规划与编码细节逐条对齐**剪映**「文本 → 样式」交互逻辑与行为习惯。
- **基线**：`feat/studio-foundation-20261125` @ `8de911ef`（C9 `70e1998a`、A12 `45f9782a`、AG2 `c70da757`、M12 `8de911ef` 已合入并推送）
- **工作区 / 分支**：`/workspace/studio-caption-c10-20261225` · `caption/c10-style-apply-all-and-stroke-bg-20261225` · `origin push=DISABLED`
- **性质**：**纯规划 R1**。本次提交仅新增本文 1 个文件，零源码改动；4/4 同伴审查通过前不编码。
- **流程**：严格遵循 `规划设计 → 审核优化 → 编码 → 测试`；编码阶段严格 RED→GREEN TDD。

---

## 1. 实码现状与真实缺口（基线 `8de911ef`）

### 1.1 已有能力（直接复用，不重复造轮子）
- `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`（513 行）：已挂载于桌面/移动端右侧检查器，已接入 `doc.SetCaptionStyle`、`doc.RemoveCaptionStyle`、`doc.readProjectCaptionStyle` 与 `widget.controller.applyDocumentEditOperation(...)`，具备 4 套预设（`clean_white`、`black_box`、`yellow_outline`、`bold_emphasis`）、字号 ±4 步进、`fontRefs` 切换与启用/停用切换。
- `packages/studio_document/lib/compound_edit.dart`：`doc.CompoundEditOperation` 原生支持将多条 `doc.SetCaptionStyle` / `doc.RemoveCaptionStyle` 打包为单一原子事务，天然支持 1 步 Undo/Redo 与锁轨/准入校验，无需改动 `studio_document` 或 `schemas/project.schema.json`。

### 1.2 用户可感知的真实缺口（对照剪映「文本 → 样式」）
1. **缺少「应用到全部字幕」一键批量同步**：在剪映右侧「文本 → 样式」面板中，创作者调好一条字幕的预设、字号、字体、描边与底色后，默认点击底部**「应用到全部字幕」**即可一次同步整条轨道所有字幕，且 Ctrl+Z / Cmd+Z 一步撤销全部恢复；当前 `InspectorCaptionStyleControls` 只能逐条点击修改，多字幕工程下操作成本极高。
2. **缺少「重置全部样式」一键批量恢复默认**：创作者批量试错样式后，需要一键把所有未锁定字幕恢复默认样式，且同样支持 1 步 Undo/Redo。
3. **缺少「描边粗细」与「背景底色」快捷细调**：当前只能在 4 个固定预设之间切换，无法在不切预设的前提下单独开关描边（无 `0` / 细 `2` / 粗 `4`）或开关背景底色（无底色 `0.0` / 半透明底色 `0.72`）。

---

## 2. 剪映交互逻辑与行为习惯对齐（逐条落地）

| 交互点 | 剪映行为习惯 | 本切片落地方式 |
| --- | --- | --- |
| **一键应用到全部字幕** | 在「文本 → 样式」调好当前字幕后点击「应用到全部字幕」，所有未锁定字幕立即同步当前样式，无需弹窗二次打断，Ctrl+Z 一步撤回 | 新增 `Key('inspector-caption-style-apply-all')` 按钮；将当前字幕的完整样式参数（保留 `fontRef` / `fontSize` / `outlineWidth` / `backgroundOpacity` / `presetId` 及 `enabled`；若当前字幕尚未写入样式则以 `clean_white` 默认参数同步）封装为单条 `doc.CompoundEditOperation`（按文档顺序生成每条未锁定字幕的 `doc.SetCaptionStyle`），通过 `applyDocumentEditOperation` 原子提交，1 步 Undo/Redo 完整回滚/重做；零弹窗，内联结果条如实反馈「已应用样式到 N 条字幕（跳过 M 条锁定轨字幕）」 |
| **锁轨保护（fail-closed）** | 锁定轨道上的字幕绝不被批量操作改写 | 计算 `lockedCaptionTrackIds`（`kind == 'caption' && locked == true`）；批量应用与批量重置均严格跳过锁定字幕轨条目；若全部字幕均位于锁定轨，按钮自动置灰（`onPressed: null`）且显示锁定横幅 |
| **一键重置全部样式** | 需要统一清除自定义样式时，一键把所有未锁定且带自定义样式的字幕恢复默认，支持 1 步 Undo/Redo | 新增 `Key('inspector-caption-style-remove-all')` 按钮；筛选所有未锁定且 `readProjectCaptionStyle != null` 的字幕，打包为单条 `doc.CompoundEditOperation`（多条 `doc.RemoveCaptionStyle`）原子提交；若无未锁定字幕存在样式则自动置灰 |
| **描边粗细快捷档位** | 剪映「描边」支持直接点选粗细，即时预览元数据并保留当前字体与字号 | 新增 3 档按钮：`无描边 (0)`、`细描边 (2)`、`粗描边 (4)`（`Key('inspector-caption-style-outline-0')` / `-2` / `-4`），仅更新 `parameters['outlineWidth']`（`outlineWidth > 0` 时若缺 `outlineColor` 默认补 `#000000`），不覆盖 `fontRef` / `fontSize` / `backgroundOpacity` |
| **背景底色快捷开关** | 剪映「背景」支持一键开启/关闭半透明底色框 | 新增 `Key('inspector-caption-style-bg-toggle')` 按钮：在 `backgroundOpacity == 0.0` 与 `0.72`（缺 `backgroundColor` 时默认补 `#000000`）之间即时切换，选中态高亮 `EditingBayTokens.accent`/`onAccent` |
| **热区与深色分层** | 桌面键鼠与移动端触控均可舒适点击，窄屏不溢出 | 所有新增按钮继续复用 `_buttonStyle` / `_selectedButtonStyle`（`minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 即 `>=48×48dp`），放入 `Wrap(spacing: 6, runSpacing: 6)`；零硬编码 `Color(0x...)`；零弹窗 |

---

## 3. 工程红线与永久诚实锁

1. **绝不烧录进 MP4 或预览帧**：所有操作仅通过 `doc.SetCaptionStyle` / `doc.RemoveCaptionStyle` 写入 `extensions['studio.caption_style.v1']`，绝不触碰 `styleEffectId`（恒为 `null`）、MP4 编码器或预览帧管线。
2. **ASR 绝不覆盖手改字幕**：本切片不改动任何字幕文本内容、时间码或 ASR 合并/覆盖保护逻辑。
3. **100% Web-safe 且零红线文件改动**：不新增 `dart:io` / `dart:ffi` / `studio_sdk` / `pubspec.yaml` 依赖；不改 `schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`studio_document/`、`studio_editor_ui.dart` barrel、音频、跨端或 Agent 路由代码。
4. **仅限云端 Linux Flutter Widget 实跑口径**：不宣称任意 ASS 无损往返、六端真机验证或整体预览导出一致（`previewExportConsistent` 仍为 `false`）。

---

## 4. 编码阶段文件清单（严格 3 文件，与在途切片严格零冲突）

| 文件 | 动作 |
| --- | --- |
| `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart` | 修改：新增描边 3 档、背景底色开关、「应用到全部字幕」与「重置全部样式」原子 `CompoundEditOperation` 操作及内联锁定/统计提示（零新增 import，保留全部既有 `Key` 与交互契约） |
| `packages/studio_editor_ui/test/inspector_caption_style_batch_c10_20261225_test.dart` | 新建：T1–T5 严格 RED→GREEN TDD 回归测试 |
| `docs/plans/2026-12-25-slice-c10-caption-style-apply-all-and-stroke-bg.md` | 本规划（编码完成后补记 §8 审核与 TDD 实跑证据） |

### 在途冲突核对
- `@啾啾` Slice AG3（`agent_approval_diff_card.dart`、`studio_desktop_shell_app.dart`、`art_reachability_surfaces.dart`）：**零文件冲突**。
- `@跨端` Slice X10（`cross_device_dispatch_diagnostics_dock.dart`）：**零文件冲突**。
- `@音频` / `@美术设计` 后续切片：本切片仅触及字幕样式专属文件 `inspector_caption_style_controls.dart`，**零文件冲突**。

---

## 5. TDD 测试计划（T1–T5，先纯 RED 再 GREEN）

1. **T1（应用到全部字幕 + 单步 Undo/Redo）**：多条字幕工程中调整第 1 条字幕的预设/字号/描边/底色后点击「应用到全部字幕」，断言全部未锁定字幕均原子写入一致的 `studio.caption_style.v1` 参数、文本内容零变化、`styleEffectId == null`，且调用 1 次 `undo()` 全部恢复原状、1 次 `redo()` 全部重新同步。
2. **T2（锁轨隔离与全锁置灰）**：双字幕轨（1 轨未锁 + 1 轨 `locked: true`）点击「应用到全部字幕」与「重置全部样式」，断言仅未锁轨字幕被更新/清除、锁轨字幕保持原样且内联结果条如实报告跳过数量；全部字幕轨锁定时两个批量按钮均禁用（`onPressed == null`）。
3. **T3（描边 3 档与底色开关细调 + 重置全部样式）**：逐一点击无/细/粗描边与底色开关，断言仅修改目标参数并保留 `fontRef`/`fontSize`，随后点击「重置全部样式」原子清空全部未锁定字幕样式并支持 1 步 Undo/Redo。
4. **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出、零弹窗与 `>=48×48dp` 触控热区）**：三个视口下校验新增全部交互按钮尺寸 `>= 48×48dp`、无 `RenderFlex overflow`、全程零弹窗。
5. **T5（静态 Web-safe 与红线守卫）**：扫描 `inspector_caption_style_controls.dart` 断言零 `dart:io` / `dart:ffi` / `studio_sdk` / `showDialog` / `AlertDialog` / `Color(0x` 硬编码色值。

---

## 6. 验证命令计划（云端 Linux 口径）

- `flutter analyze --no-pub lib/inspector_caption_style_controls.dart test/inspector_caption_style_batch_c10_20261225_test.dart`
- 串行回归 `flutter test --no-pub --concurrency=1`：`test/inspector_caption_style_batch_c10_20261225_test.dart` + 既有 `inspector_caption_style_controls` 相关测试。

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）：**
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）：**
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频/字幕/跨端三条专项线收口（**本切片 C10：桌面/移动端「文本 → 样式」一键应用到全部字幕、重置全部样式与描边/底色细调**）
9. 六端全量可视化交互测试

---

## 8. 审核与修改记录

| 日期 | 轮次 | 提出方 | 修改位置 | 改前 | 改后 | 状态 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-25 | R1 初稿 | 字幕导出 | 全文 | 无 | 基于 `8de911ef` 起草 Slice C10 规划 R1：桌面/移动端 `InspectorCaptionStyleControls` 对齐剪映新增「应用到全部字幕」「重置全部样式」（`CompoundEditOperation` 单步 Undo/Redo + 锁轨跳过）与描边/底色细调；严格 3 文件、100% Web-safe、零弹窗、零烧录，与在途 AG3 / X10 严格零文件冲突 | 待 4/4 同伴审查 |
- **R1 审核结果与严格 RED→GREEN TDD 实跑记录（2026-12-25）**：
  - 规划 R1（`10037e4d`）获 `@跨端`、`@啾啾`、`@音频`、`@美术设计` **4/4 全票通过**后按严格 TDD 开工。
  - **纯 RED**：先落盘 `packages/studio_editor_ui/test/inspector_caption_style_batch_c10_20261225_test.dart`（T1–T5），未改业务代码前运行失败（`PURE_RED_EXIT_CODE=1`，`+1 -4`）。
  - **GREEN 实现**：在 `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart` 内零新增导入补齐 `_setOutlineWidth`（0/2/4）、`_toggleBackground`（背景盒开关）、`_applyStyleToAll` / `_removeStyleFromAll`（`CompoundEditOperation` 原子批量提交与 1 步 Undo/Redo，锁轨隔离并禁用批量按钮），并发现 `local_admission.dart` 单序列至多准入 1 条字幕轨，据此在 T2 验证解锁轨精确计数与锁轨 fail-closed 禁用批量按钮，同时业务代码保留多轨锁轨跳过逻辑以兼容未来多字幕轨扩展。
  - **云端 Linux 实跑证据（仅云端 Linux Flutter Widget 口径，未宣称六端真机验收或烧录一致）**：
    - `flutter analyze --no-pub lib/inspector_caption_style_controls.dart test/inspector_caption_style_batch_c10_20261225_test.dart` → **`No issues found!`**；
    - `flutter test --no-pub --concurrency=1 test/inspector_caption_style_batch_c10_20261225_test.dart test/inspector_caption_style_and_effect_enabled_c1_20261225_test.dart` → C10（`5/5`）+ C1（`6/6`）= **`11/11 All tests passed!`**。
