# 组 A 规划：面板预览 `set`/`setMany`/`setMixer` 写时复制修复 `panelLocalUndo` 与 `u3` 守卫归零校准（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：`/tmp/agent-repo` 检出 `3256e4ff9750b91415f0be0ab4d067d7ebf7fc9d`（`feat/studio-foundation-20261125` 顶端；产品代码与 `05c656996c8a96a19f8fde9f5775c77ab565ddf1` 一致，仅新增 R1 规划文档；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。下文行号均按该基线只读核对。
- **路径缩写**：`UI = packages/studio_editor_ui/lib`，`TEST = packages/studio_editor_ui/test`。
- **R1 → R2 修订摘要（闭合跨端 1 项必改 + 3 项非阻塞，以及字幕导出同期提醒）**：
  1. **必改（跨端；字幕导出同期提醒）**：§3.2 显式将 `_allowlist['workbench_session.dart|commitProfessionalPanelPreview']` 从 `2` 校准为 `3`（因 `_writeRx` 纳入 `commitProfessionalPanelPreview\s*\(` 后会与既有 `commitProfessional` 一样计入 `workbench_session.dart:715` 声明行），扫描总数更正为 `89`（下限保持 `greaterThan(80)`）。
  2. **非阻塞对齐（跨端）**：§3.2 准确表述为 `set` 与 `setMixer` 由 `1` 校准为 `2`，`setMany` 为**新增登记为 `2`**（连同其余 6 处新增登记）；明确 `scanBypassWrites` 须同时识别顶层函数签名以保证 `professional_keymaps.dart:533` 准确归属 `_commit` 而非 `suppressed`；T4 去掉未做量化断言的「耗时基线」字样，§四写明新增测试覆验 T1–T5、T6 为回归与守卫。

---

## 一、现状核查（只读核对 `05c65699` / `3256e4ff`，并在独立副本运行验证，`/tmp/agent-repo` 干净）

### 1.1 `panelLocalUndo()` 真 bug（已复现）
- `UI/workbench_session.dart:672` `professionalPanelPreview` 直接返回活体 `_professional` 引用；`:715-727` `commitProfessionalPanelPreview(next)` 先调 `_pushUndo()` 快照当前 `_professional`，再赋值 `_professional = next`，设计目的是在面板会话内免除整份 JSON 深拷贝、保证拖动低耗时。
- 全仓 `rg` 确认 `commitProfessionalPanelPreview` 只有 3 处调用，全部在 `UI/professional_workbench_controller.dart`：
  1. `set`（`:2405-2423`）：`:2417` 原地修改 `live['clips'] = all;` 后再传给 `commitProfessionalPanelPreview(live, ...)`；
  2. `setMany`（`:2437-2452`）：`:2449` 原地修改 `live['clips'] = all;` 后再传给 `commitProfessionalPanelPreview(live, ...)`；
  3. `setMixer`（`:3865-3883`）：`:3877` 原地修改 `live['mixer'] = m;` 后再传给 `commitProfessionalPanelPreview(live, ...)`。
- **后果（已复现）**：`_pushUndo()` 拍到的已是修改后的 `_professional`。在面板会话内调用 `set` / `setMany` / `setMixer` 后再调 `session.panelLocalUndo()`（`:3650`），值仍停留在修改后的状态（例如 `mask` 仍为 `'circle'`），面板内局部撤销失效。全仓其余 `professionalPanelPreview` 调用点已逐一核对均为只读。

### 1.2 `u3` 守卫基线红灯（7 处未登记写入点已逐一审计）
- `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 当前运行 11/12，C3 白名单守卫报 7 处未登记写入点。逐一源码核查 + 独立副本运行 Undo/Redo 往返验证结果如下：**全部 7 处均走 `commitProfessional`，无正常 Undo/Redo 绕过**：
  1. `professional_keymaps.dart|return` → 实际位于顶层私有函数 `_commit`（`:526-534`，调用点 `:533`）；因 `:523` 为 `  return (` 被 `_memberRx` 误抓为成员名。
  2. `professional_workbench_controller.dart|setMany` → `:2456`（非面板分支 `commitProfessional`）。
  3. `professional_workbench_controller.dart|confirmBeatCandidates` → `:3482-3486`。
  4. `professional_workbench_controller.dart|setMixerTwoPassEnabled` → `:3501-3504`。
  5. `professional_workbench_controller.dart|setMixerTwoPassTarget` → `:3515-3519`。
  6. `professional_workbench_controller.dart|targetTimelineCaptionsForSelectedClip` → 实际位于 `syncDynamicCaptionToTimeline`（`:4197-4334`，调用点 `:4323-4330`）；`targetTimelineCaptionsForSelectedClip`（`:4016-4035`）本身只读，因中间方法使用 Dart record 返回签名未被 `_memberRx` 识别导致归属串名。
  7. `professional_workbench_controller.dart|confirmMulticamFlatten` → `:7683-7687`。
- 此外，`_writeRx`（`:60-62`）尚未包含 `commitProfessionalPanelPreview(`（全仓 `lib/` 共出现 4 次：上述 3 处调用 + `workbench_session.dart:715` 声明行），且 `:406` 的总写入点下限断言 `greaterThan(100)` 与当前实际扫描总数（85，加 4 处 `commitProfessionalPanelPreview(` 后为 **89**）脱节，登记 7 处后会立即触发 `:406` 假失败。

---

## 二、问题定义

1. 面板会话内 `set`、`setMany`、`setMixer` 在 `_pushUndo()` 前原地修改活体 `professionalPanelPreview` 顶层键，导致 `panelLocalUndo()` / `panelLocalRedo()` 无法恢复面板内每一步修改。
2. `u3` 绕过写入守卫因扫描器误把 `return (` 与 record 返回签名方法归错名、遗漏 `commitProfessionalPanelPreview(` 及 7 处已审计 `commitProfessional` 写入点、以及过时的 `> 100` 计数下限而长期红灯，削弱了自动防绕过守卫的信噪比。

---

## 三、设计

### 3.1 `UI/professional_workbench_controller.dart`：O(1) 顶层写时复制（零 JSON 往返）
- 在 `set`（`:2417-2421`）、`setMany`（`:2449-2450`）和 `setMixer`（`:3877-3881`）的 `session.hasActivePanelSession` 分支中：
  - `all` / `clipMap`（以及 `m` / `row`）已经是新分配的浅拷贝，唯一原地修改发生在 `live['clips'] = all` 与 `live['mixer'] = m`；
  - 改为新建顶层浅拷贝：
    ```dart
    final next = Map<String, dynamic>.from(live);
    next['clips'] = all; // setMixer 为 next['mixer'] = m;
    session.commitProfessionalPanelPreview(next, message: ...);
    ```
  - **正确性**：`_pushUndo()` 时活体 `_professional` 仍指向未修改的旧 `live` → 旧 `clipsSrc`/`mixerSrc` → 旧 `current`/`trackSrc`；`panelLocalUndo()` 恢复旧快照，`panelLocalRedo()` 重放新快照，Apply 仍合并为 1 步全局 Undo，Cancel 仍恢复面板打开前基线。
  - **耗时**：仅增加一次顶层 `Map.from` 浅拷贝（约 10–20 个顶层 key，O(1) 级别），完全保持 `commitProfessionalPanelPreview` 无 JSON 序列化往返的低耗时特性。
  - 零 `dart:io`，不改 `UI/workbench_session.dart` 或任何公开 API。

### 3.2 `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`：守卫归零校准（明确纳入本 4/4 规划边界）
- `_writeRx`（`:60-62`）补充 `|(?<![\w])commitProfessionalPanelPreview\s*\(`，把面板预览写入纳入守卫覆盖。
- 修正 `scanBypassWrites` 成员名识别：
  1. 跳过控制流关键字（`return`、`if`、`for`、`while`、`switch`、`catch`、`else`、`try`、`await`）作为成员名；
  2. 支持两格缩进的 Dart record 返回类型方法签名（如 `  ({ ... }) foo(` 或 `  (A, B) foo(`）以及**零缩进顶层函数签名**（确保 `professional_keymaps.dart:533` 准确归属 `_commit` 而非 `:513` 的 `suppressed`，且 `professional_workbench_controller.dart:4323` 准确归属 `syncDynamicCaptionToTimeline`）。
- `_allowlist` 精确校准：
  1. 新增登记 7 处已审计写入点：`professional_keymaps.dart|_commit`: `1`、`professional_workbench_controller.dart|setMany`: `2`（`commitProfessional` + `commitProfessionalPanelPreview` 各 1 处）、`confirmBeatCandidates`: `1`、`setMixerTwoPassEnabled`: `1`、`setMixerTwoPassTarget`: `1`、`syncDynamicCaptionToTimeline`: `1`、`confirmMulticamFlatten`: `1`；
  2. 将既有 `professional_workbench_controller.dart|set` 与 `professional_workbench_controller.dart|setMixer` 由 `1` 校准为 `2`（各自新增计入 1 处 `commitProfessionalPanelPreview`）；
  3. 将既有 `workbench_session.dart|commitProfessionalPanelPreview`（`:217`）由 `2` 校准为 `3`（与 `commitProfessional` 既有口径一致，计入 `:715` 声明行）。
- 将 `:406` 下限由 `greaterThan(100)` 校准为 `greaterThan(80)`（实测扫描总数 **89**，仍能有效防止扫描器失效归零），使 `u3` 守卫 **12/12 全绿**。

---

## 四、文件边界

| 文件 | 改动 |
| --- | --- |
| `UI/professional_workbench_controller.dart` | 仅 `set`（`:2417`）、`setMany`（`:2449`）、`setMixer`（`:3877`）3 处改为顶层浅拷贝 `next` 传入 `commitProfessionalPanelPreview` |
| `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` | 按 §3.2 纳入 `commitProfessionalPanelPreview(`、修复成员名与顶层函数归属、精准校准 `_allowlist` 与下限（获 4/4 批准后修改） |
| `TEST/group_a_panel_local_undo_preview_cow_20261230_test.dart`（新增） | T1–T5 专项用例（T6 为 §五回归与守卫执行清单） |

---

## 五、测试计划（T1–T6）

- **T1 `set` 面板局部 Undo/Redo**：开启面板会话 → `set('mask', 'circle')` → 断言变更生效且原 `live` map 引用未被原地改写 → `panelLocalUndo()` 恢复变更前值 → `panelLocalRedo()` 重新应用 `'circle'` → Apply 合并为 1 步全局 Undo，Cancel 恢复面板打开前状态。
- **T2 `setMany` 面板局部 Undo/Redo**：开启面板会话 → `setMany({'mask': 'rect', 'opacity': 0.5})` → `panelLocalUndo()` 一次恢复两键 → `panelLocalRedo()` 一次重放两键 → Apply / Cancel 校验。
- **T3 `setMixer` 面板局部 Undo/Redo**：开启面板会话 → `setMixer('a1', 'pan', 0.4)` → `panelLocalUndo()` 恢复 → `panelLocalRedo()` 重放 → Apply / Cancel 校验。
- **T4 混合连续编辑步进回退**：单次面板会话内依次执行 `set` → `setMany` → `setMixer` 共 3 步，连续 3 次 `panelLocalUndo()` 逐步回退、3 次 `panelLocalRedo()` 逐步重放，最后 Apply 合并为 1 步全局 Undo。
- **T5 7 处 `u3` 登记写入点 Undo/Redo 往返核验**：覆验 `professional_keymaps`（修改绑定）、`setMany`（非面板）、`confirmBeatCandidates`、`setMixerTwoPassEnabled`、`setMixerTwoPassTarget`、`syncDynamicCaptionToTimeline`、`confirmMulticamFlatten` 的 Undo/Redo 往返均保持 1 步撤销且数据精确还原。
- **T6 回归与守卫**：
  - `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（使用 `/tmp/sqlite-3541-step5`）**12/12 全通过**；
  - `TEST/group_a_panel_local_undo_preview_cow_20261230_test.dart` 全通过；
  - `TEST/group_a_step3_t22_t23_workbench_20261228_test.dart` 全通过；
  - `flutter analyze` 改动与新增 3 个文件 0 问题；`UI/professional_workbench_controller.dart` 零 `dart:io`。

---

## 六、非目标与已知边界

1. 仅修复 `set` / `setMany` / `setMixer` 面板预览的顶层写时复制；不改变 `commitProfessionalPanelPreview` 签名或引入 JSON 深拷贝。
2. 既有 UI 临时运行态字段（如 `beatCandidates`、`mixerTwoPassBuffer`、`multicamFlattenAwaitingConfirm`）不属于持久化时间线文档，Undo 不恢复这些临时提示态，与现有设计一致。
3. 不清理 `_allowlist` 中历史已重构删除的旧键（不影响防新增绕过能力，避免扩大无关 diff）。
