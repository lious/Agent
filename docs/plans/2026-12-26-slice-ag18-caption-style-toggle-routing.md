# Slice AG18 规划 R1：Agent 对话框接入字幕样式启用 / 停用开关

> **日期**：2026-12-26  
> **负责助手**：啾啾  
> **工作区 / 分支 / 基线**：`/workspace/studio-jiujiu-ag18-caption-style-toggle-20261226` · `jiujiu/ag18-caption-style-toggle-20261226` · 基线 `3fdeb4eb`（`origin push=DISABLED`）  
> **当前状态**：**规划 R1（纯文档，零 `.dart` 改动；齐 4/4 前严禁编码）**  
> **诚实口径**：仅云端 Linux 静态检查与串行 Flutter Widget 单测。不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。零 MP4/预览烧录（`styleEffectId` 保持 `null`）。

---

## 0. 全局路线图对齐（组 A / 组 B 双总清单都保留）

### 组 A（2026-12-18 五项）
1. **Undo/Redo**：启用 / 停用走既有 `SetCaptionStyle`，确认后 1 步撤销、1 步重做；不改编辑器命令逆操作矩阵。
2. **Agent 时间线路由**：本切片接管 AG16 明确留下的字幕样式启用 / 停用开关。这不是新的已注册能力，AG17 之后剩余的 13 个未接入能力数量不变，第 2 项不标完成。
3. **跨端工程互通与归档**：100% Web-safe，不改 `schemas/project.schema.json` 或 SQLite `user_version=9`。
4. **后台任务中心**：本切片不涉及。
5. **全量测试**：新增 AG18 T1–T8，并串行回归全部 `test/agent_*_test.dart`。六端各 ≥10000 条可视化交互用例仍等其他功能与界面工作完成后再写。

### 组 B（其余四项）
6. **时间线预览与导出一致（PEC）**：`previewExportConsistent=false` 不变。
7. **美术设计与商业化 UI 工作台**：不改面板视觉；审批仍走既有内联 Diff 卡，零弹窗。
8. **音频 / 字幕 / 跨端三条专项线收口**：只改 Agent 路由对已有 `SetCaptionStyle.enabled` 的接入，不改字幕导出格式、音频或跨端协议。
9. **六端全量可视化交互测试**：本切片不宣称六端完成。

---

## 1. 现状核对与剪映交互对齐

基线 `3fdeb4eb`：

- 检查器 `InspectorCaptionStyleControls._toggleEnabled` 已用 `SetCaptionStyle(captionId, parameters: 现有参数或默认预设参数, enabled: !currentEnabled)` 切换样式启用态，成功文案为「已启用字幕样式」/「已停用字幕样式」。没有旧样式时，参数取第一套封闭预设，`currentEnabled` 视为 `false`，因此首次「启用」会写入默认参数且 `enabled: true`。
- AG16 的 S1 在 H6 之后、R1（AG15）之前。含「停用 / 禁用 / 启用」且没有其他样式字段时返回 `null`，交给后续分支。
- AG15 T2 在单字幕工程上断言「停用字幕样式」为 `timeline.intent.unrecognized`。AG16 为保持该断言，没有接管开关。文档写明留给后续切片并同步更新 AG15 T2，不是冻结。

剪映习惯：选中一条字幕后，在「文本 → 样式」里用开关启用或停用当前样式，停用保留样式参数，再启用时恢复原参数。Agent 应对齐这一行为：只切换 `enabled`，不改写已有参数，不删除样式条目。

---

## 2. 方案比较

| 方案 | 结论 |
| --- | --- |
| **A. 在 S1（AG16）之前新增开关分支，只处理启用 / 停用，并同步改 AG15 T2** | **选用**。开关说法目前落到 AG15 T2 的 unrecognized。放在 S1 之前即可接管，且不改 S1 对「带字段的启用/停用」的既有拒绝。 |
| B. 改 S1 内部直接接管开关 | 不选。S1 已把无字段开关返回 `null`；在其内部改会和「有字段时 unrecognized」缠在一起，审查边界更糊。 |
| C. 继续把开关留到以后 | 不选。用户要求没有冻结项，暂缓项要继续做。 |
| D. 顺手做 `clip.paste` / `setFileLut` | 不选。二者仍缺少会话剪贴板载荷或完整 `.cube` 文本，暂缓理由仍成立，不是冻结。 |

---

## 3. 路由设计

在 `// S1 (AG16)` 注释之前插入 `// U1 (AG18)`。

触发：原话同时包含字幕样式语境（「字幕样式」或 `caption style`）以及恰好一种开关方向。

- 停用：「停用」「禁用」「disable」
- 启用：「启用」「enable」
- 同时出现启用和停用，或「全部 / 所有 / all」：返回 `unrecognized`，不猜。
- 同时带预设名或样式字段（字号、颜色、描边、底色、加粗、字体、对齐、位置）：返回 `null`，保持 AG16 对混合说法的既有处理，本切片不合并「停用并改字号」。
- 「移除字幕样式」「去掉字幕样式」不含开关接管条件，仍由 AG15 处理。
- 「设置字幕样式」且无开关词：不接管。

目标：复用 `_ag15ResolveCaptionId`。无目标、多字幕且未点名、目标不是字幕：`unrecognized`。

写入：

- 读取该字幕现有 `studio.caption_style.v1` 条目。
- 有条目：`parameters` 原样保留，只改 `enabled` 为请求方向。
- 无条目且请求启用：参数使用检查器第一套封闭预设，`enabled: true`。
- 无条目且请求停用：`unrecognized`，不凭空创建一条停用样式。
- 当前 `enabled` 已等于请求方向：仍生成计划，由文档层既有 no-op（内容哈希相同则返回原文档）处理，不另造错误。
- 字幕轨锁定：应用时沿用文档层 `FIELD_LOCKED`，在审批卡内联显示。
- 能力名仍为 `timeline.caption.setStyle`。`styleEffectId` 不写。

审批：生成 dry-run 计划，进入既有内联 Diff 审批卡；确认后应用；成功后 1 步 Undo / Redo。零弹窗。

AG15 T2：把「停用字幕样式」从 unrecognized 断言改为 `timeline.caption.setStyle`，并断言 `enabled == false`、原参数保留。同组里「设置字幕样式」在无预设无字段时仍为 unrecognized。

---

## 4. 文件边界（齐 4/4 后实施）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
2. `packages/studio_editor_ui/test/agent_caption_style_toggle_routing_ag18_20261226_test.dart`（新增）
3. `packages/studio_editor_ui/test/agent_caption_style_motion_routing_ag15_20261226_test.dart`（只改 T2 中「停用字幕样式」断言）
4. `docs/plans/2026-12-26-slice-ag18-caption-style-toggle-routing.md`

零新增 import。不改 AG16 测试文件。与在途 M35 / C26 / A24 / X29 零文件冲突。

---

## 5. 纯 RED → GREEN 验收矩阵

- **T1**：单字幕、已有启用样式，「停用字幕样式」路由 `timeline.caption.setStyle`，`enabled` 变为 `false`，参数不变；Undo 恢复启用，Redo 再次停用。
- **T2**：「启用字幕样式」把已停用样式恢复为 `enabled: true`，参数不变。
- **T3**：无样式条目时，「启用字幕样式」写入检查器默认预设且 `enabled: true`；「停用字幕样式」保持 unrecognized，文档不变。
- **T4**：同时含启用和停用、批量「全部」、多字幕未点名：fail-closed。
- **T5**：锁定字幕轨应用后内联 `FIELD_LOCKED`，文档不变。
- **T6**：更新后的 AG15 T2：「停用字幕样式」为 `timeline.caption.setStyle`；「设置字幕样式」仍 unrecognized；「移除字幕样式」仍为 `timeline.caption.removeStyle`。
- **T7**：「字幕样式设为黑底白字」仍由 AG16 处理；「停用字幕样式并把字号设为 48」不被本分支接管。产品入口把「停用字幕样式」送进内联审批卡，零弹窗。
- **T8**：静态红线；`// U1 (AG18)` 位于 `// S1 (AG16)` 之前。

---

## 6. 文档修改记录

| 轮次 / 日期 | 修改摘要 |
| --- | --- |
| R1 / 2026-12-26 | 基于主线 `3fdeb4eb` 撰写 AG18 规划 R1：接管 AG16 留下的字幕样式启用 / 停用，保留组 A/B 双总清单，剩余 13 个未接入已注册能力不因此减少，定义插入位置、参数保留、无条目停用 fail-closed、AG15 T2 同步更新与 T1–T8。待 4/4 审查。 |
| 实现记录 / 2026-12-26 | 规划 R1 `9548b383` 已齐 4/4 后按纯 RED → GREEN 编码。实施时发现 AG16 T7 仍断言「停用字幕样式」为 unrecognized，而规划文件边界写明不改 AG16 测试文件；若不改，串行回归全部 `test/agent_*_test.dart` 会失败。因此在不改变开关语义的前提下，同步把 AG16 T7 的该断言改为 `timeline.caption.setStyle` 且 `enabled == false`。AG15 T2 的「停用字幕样式」落在无样式条目的单字幕工程上，按 T3 仍保持 unrecognized；另补一条已有样式条目的断言：`enabled == false` 且原参数保留。命名说法「停用字幕 cap-a 样式」同时含「字幕」与「样式」，一并按开关语境接管。 | 
