# Slice AG4 规划：Agent 画面基础属性（不透明度/缩放/旋转）与叠化转场自然语言路由

> **状态**：Plan R1（待 4/4 同行互审，通过后按 `test-driven-development` RED → GREEN 实施）
> **负责人**：啾啾
> **基线**：`dec0a528`（`feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-jiujiu-agent-ag4-visual-transition-20261225` / `jiujiu/ag4-agent-opacity-transform-dissolve-20261225`

---

## 1. 所属总清单位置（两组总清单并行保留，不互相顶替）

- **第一组（2026-12-18 五项总清单）**：第 2 项 **Agent 时间线路由**（紧接 AG1 播放头路由 `ef360c13`、AG2 裁剪/波纹删除/音量增益 `2532b619`、AG3 选中片段优先 `f1c46517`）；第 1 项 Undo/Redo、第 3 项跨端工程互通与归档、第 4 项后台任务中心、第 5 项全量测试保持并行保留。
- **第二组（既有剩余规划清单）**：时间线预览与导出一致（PEC）、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试（待功能与 UI 稳定后统一重启）全部并行保留。

---

## 2. 问题背景与剪映交互对齐

当前 `TimelineCapabilityRouter`（`packages/studio_agent/lib/timeline_a2_capabilities.dart`）已完整注册并具备校验/逆操作能力的 **画面基础属性** 与 **叠化转场** 算子：
- `timeline.clip.setOpacity`（`SetClipOpacity`，`0.0 ~ 1.0`）
- `timeline.clip.setTransform`（`SetClipTransform`，`translateX/Y`、`scaleX/Y`、`rotationDeg`、`anchorX/Y`，未传字段自动保留当前值或默认恒等变换）
- `timeline.transition.setDissolve`（`SetDissolve`，相邻两片段切点 `leftClipId`/`rightClipId`/`before`/`after`）
- `timeline.transition.removeDissolve`（`RemoveDissolve`，按 `transitionId` 移除）

但 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` 中的 `buildAgentTimelinePlanFromIntent` 目前仅覆盖 8 类意图（字幕、标记、波纹删除、裁剪、分割、删除、音频增益、工程重命名），创作者在 Agent 对话框输入剪映最高频的「调不透明度」「缩放/旋转画面」「加/删叠化转场」指令时均落入 `timeline.intent.unrecognized`。

### 剪映（CapCut）交互与行为对齐要点
1. **选中优先、无歧义才落刀**：
   - 不透明度 / 变换沿用 AG3 优先级：当前选中且有效的单条视频片段（`selectedClipIds`）> 播放头命中的视频片段 >（仅当 `playhead == null` 时）首条视频片段；**多选 > 1 条有效视频片段时 fail-closed 返回 `timeline.intent.unrecognized`**，绝不静默挑第一条。
2. **数值解析严格 fail-closed**：
   - 不透明度支持百分比（如 `50%`、`100%`）或小数（如 `0.5`、`0.8`）；缺少明确数值或超出 `[0%, 100%]` / `[0.0, 1.0]` 时 fail-closed，不静默猜测或钳位。
   - 缩放支持百分比（如 `150%`、`80%`）或倍率（如 `1.5倍`、`2x`），要求 `> 0.0` 且在安全范围 `[0.05, 10.0]` 内，否则 fail-closed；只传 `scaleX`/`scaleY`，保留当前位移与旋转（由 `timeline.clip.setTransform` 自动合并）。
   - 旋转支持显式角度（如 `旋转 90 度`、`旋转 -45°`、`rotate 180`），保留当前缩放与位移；支持「重置变换 / 恢复默认变换 / 还原画面 / reset transform」一键回正到 `identityTransform2d`（`translateX/Y=0, scaleX/Y=1, rotationDeg=0, anchorX/Y=0`）。
3. **叠化转场对齐剪映切点逻辑**：
   - **移除叠化优先于添加叠化匹配**（避免「删除叠化转场」误命中普通删除或添加叠化）：匹配（`移除`/`删除`/`去掉`/`取消`/`remove`/`delete`）+（`叠化`/`转场`/`dissolve`/`transition`）；从 `projectJson['transitions']` 解析目标 `transitionId`：优先匹配选中片段相邻切点的叠化，其次匹配距 `playhead` 最近的叠化（同视频轨），无选中且无 `playhead` 时仅当全局恰好存在 1 个叠化才命中，否则 fail-closed。
   - **添加/更新叠化**：匹配（`叠化`/`溶入`/`淡入淡出转场`/`dissolve`），可选解析总时长（如 `0.5秒`、`1秒`、`500ms`），缺省 `0.5s`（剪映默认转场时长），均分为 `before` 与 `after` 并**严格按工程 `frameRate` 帧网格量化**（`frames = max(1, (halfSec * fps.n / fps.d).round())`，`Q(frames * fps.d, fps.n)`，兼容 `29.97fps = 30000/1001`）。
   - **相邻切点解析优先级**：(a) 若 `selectedClipIds` 恰好命中同视频轨上首尾相连的 2 条片段 → 取该相邻对 `(leftClip, rightClip)`；(b) 若仅选中 1 条视频片段，取其所属视频轨上与该片段首尾相连且距 `playhead` 最近的切点（无 `playhead` 且仅有一个相邻切点时直接命中，两侧都有且无 `playhead` 则 fail-closed）；(c) 未选中片段时，按 `playhead` 定位同视频轨上距离播放头最近的相邻切点；(d) 无相邻视频片段对或存在多轨同距歧义时 fail-closed 返回 `timeline.intent.unrecognized`。
   - **文档层安全网不变**：手柄不足、变速曲线、轨道锁定或字段锁定继续由 `SetDissolve`/`RemoveDissolve`/`SetClipOpacity`/`SetClipTransform` 在 dryRun/apply 阶段 fail-closed 报错，UI 不绕过文档校验。
4. **1 步 Undo/Redo 与零弹窗**：所有 4 类意图均经现有 `TimelineCapabilityRouter` + `AgentApprovalDiffCard` 内联 Diff 卡片执行，零新增弹窗、零新依赖、100% Web-safe。

---

## 3. 严格变更范围（3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
   - 仅在 `buildAgentTimelinePlanFromIntent` 内扩展 4 类意图路由与纯 Dart 辅助解析函数（复用 AG3 `_resolveSelectedClips` / 帧量化工具，不改公共函数签名、不新增任何 import、不触碰已有 8 类意图优先级，注意将「移除叠化转场」排在普通 `clip.delete` 与 `clip.rippleDelete` 之前以免抢占）。
2. `packages/studio_editor_ui/test/agent_visual_and_transition_routing_ag4_20261225_test.dart`
   - 独立 Widget / 路由单元测试（覆盖 6 组核心场景，含经 `TimelineCapabilityRouter` 实跑 `dryRun` + `apply` + Undo/Redo）。
3. `docs/plans/2026-12-25-slice-ag4-agent-opacity-transform-dissolve-routing.md`
   - 本规划文档与后续实现核验记录。

---

## 4. 红线与诚实边界声明

- **不触碰红线**：不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL/`synchronous=FULL`、`u4_undo_redo_benchmark_20261224.dart`，不改 `studio_agent` / `studio_document` / 跨端 / 音频 / 字幕 / 美术文件。
- **诚实边界**：仅在云端 Linux 执行 `flutter analyze --no-pub` 与 `flutter test`（`studio_editor_ui` 串行回归），不宣称六端真机或全量 ≥10000 可视化交互用例通过，不改动任何永久诚实锁。

---

## 5. TDD 验收矩阵（RED → GREEN）

- **T1 不透明度路由（`timeline.clip.setOpacity`）**：选中优先 / 播放头命中 / `50%` 与 `0.75` 解析正确并经 `TimelineCapabilityRouter` 实跑生效且支持 1 步 Undo/Redo；缺少数值、越界（`120%`）或多选 2 条视频片段时 fail-closed 返回 `timeline.intent.unrecognized`。
- **T2 画面缩放与旋转路由（`timeline.clip.setTransform`）**：`放大到 150%`（仅写 `scaleX=1.5, scaleY=1.5`）、`旋转 -90 度`（保留既有缩放）、`重置变换`（回到恒等变换）经 `TimelineCapabilityRouter` 实跑通过且支持 1 步 Undo/Redo；非法倍率（`0%`）或多选 fail-closed。
- **T3 叠化转场添加（`timeline.transition.setDissolve`）**：支持选中相邻两片、单选 + 播放头、播放头就近切点；默认 `0.5s` 与显式 `1秒`/`500ms` 在 `30fps` 与 `29.97fps`（`30000/1001`）下均严格落帧网格并通过 `TimelineCapabilityRouter` 实跑；无相邻片段或歧义时 fail-closed。
- **T4 叠化转场移除（`timeline.transition.removeDissolve`）**：`删除叠化转场` / `移除转场` 正确命中 `timeline.transition.removeDissolve`（不被普通 `clip.delete` 抢占），经 `TimelineCapabilityRouter` 实跑移除且 1 步 Undo 恢复；无匹配或歧义时 fail-closed。
- **T5 既有 8 类意图零回退**：串行复跑 AG1（5/5）+ AG2（5/5）+ AG3（6/6）全部通过。
- **T6 静态检查与 Web-safe**：`flutter analyze --no-pub` 零问题，零新增 import，零 `dart:io` / `dart:ffi`。

---

## 6. 修订记录

- **R1（2026-12-25）**：初版规划，定义 AG4 画面不透明度/变换与叠化转场自然语言路由规格、剪映对齐细则与 TDD 验收矩阵，提交 `Studio开发` 4/4 互审。

### 编码与 TDD 验收记录（2026-12-25 Asia/Shanghai）
- **规划 4/4 通过**：跨端、字幕导出、美术设计、音频均已通过规划 R1（`fd7de1e3`）。
- **纯 RED 验证**：先落盘 `test/agent_visual_and_transition_routing_ag4_20261225_test.dart`（T1–T6）并在未改生产代码前运行，确认 `PURE_RED_EXIT_CODE=1`（`+1 -5`，T1–T5 均因尚未路由 AG4 新意图失败）。
- **GREEN 实跑（仅云端 Linux Flutter Widget 口径）**：
  - `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_visual_and_transition_routing_ag4_20261225_test.dart` → **`No issues found!`**；
  - 串行回归（`--concurrency=1`）：AG4（`6/6`）+ AG3（`6/6`）+ AG2（`5/5`）+ AG1（`5/5`）= **`22/22 All tests passed!`**。
