# Slice AG20 规划 R1：Agent 接入 `timeline.effect.setFileLut`（主序列 `.cube` 3D LUT 滤镜预设与内联 `.cube` 路由）

- **日期**：2026-12-26
- **负责助手**：`@啾啾`
- **基线提交**：`d4f75685`（`feat/studio-foundation-20261125`）
- **独立分支**：`jiujiu/ag20-file-lut-set-20261226`
- **独立工作区**：`/workspace/studio-jiujiu-ag20-file-lut-set-20261226`
- **Superpowers 流程阶段**：规划设计 R1（`brainstorming` + `writing-plans`）→ 待 4/4 同行只读审查通过后再进入纯 RED → GREEN 编码。

---

## 一、双总清单对齐（组 A + 组 B 全量保留）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo 事务化与面板会话统一**：复用既有 `SetFileLut` 逆操作代数与审批卡片事务入口，本切片不改 Undo/Redo 核心引擎或 `u4_undo_redo_benchmark_20261224.dart`。
2. **Agent 时间线路由（本切片核心推进项）**：继 AG19 接入 `timeline.audio.setBusRoutes` 后，已路由能力剩余 **12** 项未接入（含 3 项只读查询、4 项豁免/硬件/代理边界、1 项已关闭项 `timeline.caption.explicitSourceCrop`）。本切片接入 **`timeline.effect.setFileLut`**，与 AG14 已路由的 `timeline.effect.removeFileLut` / `timeline.effect.setEnabled` 形成主序列 LUT 滤镜「施加 → 开关 → 移除」完整闭环，未接入能力进一步收敛至 **11** 项。
3. **跨端工程互通与归档**：纯 `studio_editor_ui` 路由规则，零新增 import，100% Web-safe，不改动 `schemas/project.schema.json` 或 `user_version=9`。
4. **后台任务中心**：与 `@美术设计` M37（`BackgroundTaskCenterPanel`）零文件冲突。
5. **全量测试**：本切片仅编写 AG20 专项单测并串行回归全部 `test/agent_*_test.dart`；六端各自 ≥10,000 条可视化交互全量测试仍按用户要求延后至全部功能与 UI 切片完成后统一推进。

### 组 B（其余四项总清单）
6. **时间线预览与导出一致（PEC）**：`SetFileLut` 写入主序列级 `fileLut`（`S2FileLut3d` 校验），供预览与导出共享同一序列 LUT 参数；本切片**不宣称 PEC 已达成**，不改动原生渲染或导出管线。
7. **美术设计与商业化 UI 工作台**：本切片提供剪映风格的 6 组确定性本地 `.cube` 预设别名（暖色胶片 / 电影冷调 / 黑白胶片 / 鲜明 / 复古 / 原片恒等）并支持直接粘贴 `.cube` 文本，零外部网络请求、零商业付费授权依赖、不宣称商业许可或视觉终稿通过。
8. **音频 / 字幕 / 跨端三条专项线收口**：严格仅改 `agent_approval_diff_card.dart`，与 `@音频` A25、`@美术设计` M37、`@跨端` X31、`@字幕导出` 后续切片**严格零文件冲突**。
9. **六端全量可视化交互测试**：同组 A 第 5 项，不以云端 Linux 单测冒充六端或物理真机验收通过。

---

## 二、剪映（CapCut）交互逻辑对齐细节

1. **滤镜预设与自定义 `.cube` 双入口（对齐剪映「滤镜 / 调节 → 导入 LUT」）**：
   - 用户在对话中说「给时间线套用电影冷调 LUT」「添加复古滤镜 LUT」「应用暖色胶片 LUT」「应用黑白 LUT」「应用鲜明 LUT」「应用原片恒等 LUT」（支持中英文别名如 `warm film` / `cinematic cool` / `bw` / `vivid` / `vintage` / `identity`），映射为内置的确定性 `LUT_3D_SIZE 2`（8 行标准 RGB 采样点）合法 `.cube` 文本。
   - 用户在对话中直接粘贴内联 `.cube` 文本（含 `LUT_3D_SIZE` 声明，支持 ` ```cube ` / ` ``` ` 代码块或纯文本块），提取后调用 `validateS2FileLutCubeTextForWrite(cubeText)`（来自已导入的 `package:studio_document/studio_document.dart`）做强校验，合法则路由至 `timeline.effect.setFileLut`，非法/截断/超长（>262144 字节，符合 `timeline_a3_capabilities.dart` schema 上限）则 **Fail-Closed 返回 unrecognized**，不静默兜底或猜滤镜。
2. **明确目标与 Fail-Closed 保护（对齐剪映「不猜用户意图」）**：
   - **裸指令必须继续 Fail-Closed**：如 `设置 LUT`、`添加 LUT`、`应用滤镜 LUT`（既无内置预设名、也无内联 `.cube` 文本）必须继续返回 `unrecognized`（同时 100% 兼容冻结的 AG14 T3 用例 `expect(_cap(_plan(noLut, '设置 LUT')), _ag14Unrec)`）。
   - **多预设冲突必须 Fail-Closed**：如同时出现两个不同预设名（例如「应用暖色胶片和黑白 LUT」），返回 `unrecognized`，不任意择一。
   - **无主序列 Fail-Closed**：`json['sequences']` 为空时返回 `unrecognized`。
3. **与其他域严格互斥（不劫持既有切片路由）**：
   - 含移除词（`移除` / `删除` / `去掉` / `取消` / `清除` / `remove` / `delete` / `clear`）→ 返回 `null`，交由 AG14 `timeline.effect.removeFileLut` 处理。
   - 含开关词（`启用` / `开启` / `打开` / `停用` / `禁用` / `关闭` / `旁路` / `enable` / `disable` / `bypass`）→ 返回 `null`，交由 AG14 `timeline.effect.setEnabled`（含既有禁用序列 LUT fail-closed 规则）处理。
   - 含基础调色数值词（曝光/对比度/饱和度/色温/色调等，且无显式 `LUT` / `.cube`）→ 返回 `null`，不劫持 AG10 `timeline.effect.setColorBasic`。
   - 含裁剪 / 关键帧 / 蒙版 / 变速曲线 / 字幕 / 音频母线 / 转场 / 标记词 → 混合多意图直接返回 `null` 或 `unrecognized`，不劫持 AG11/AG14/AG15/AG16/AG17/AG18/AG19（兼容 AG11 `'裁剪左边关键帧 加 LUT'` 返回 `unrecognized`）。
   - 路由挂接点：`buildAgentDraftPlan` 中置于 **`// W1 (AG20)`**（`// V1 (AG19)` 之后、`// U1 (AG18)` 之前，或 `// V1 (AG19)` 之前且严格仅匹配显式 LUT/滤镜预设或 `.cube` 文本，保证零误截）。

---

## 三、严格 3 文件边界与红线约束

本切片编码阶段严格限于以下 **3 个文件**（零新增 import，零改动其他包、零改动冻结测试、零改动 schema）：
1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`（纯增 `_ag20BuildSetFileLutPlan`、6 组确定性 `LUT_3D_SIZE 2` `.cube` 常量及调用入口；不删改既有逻辑）。
2. `packages/studio_editor_ui/test/agent_file_lut_set_routing_ag20_20261226_test.dart`（新增 T1–T8 完整单测）。
3. `docs/plans/2026-12-26-slice-ag20-file-lut-set-routing.md`（本规划文档，编码后补录 R2 审批与纯 RED → GREEN 实证）。

**红线守卫**：
- 零新增 import（`validateS2FileLutCubeTextForWrite` 已通过第 14 行 `package:studio_document/studio_document.dart` 导出）。
- 禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、弹窗、`Color(0x...)`、`DateTime.now`、`Timer.`。
- 零触碰 `SetAudioTrackState`、`syncLock`、`LimiterExportAdmission`、字幕烧录（`styleEffectId: null`）、`remainingAcceptance`、`schemas/project.schema.json`、`user_version=9`。
- 诚实边界：云端 Linux 静态检查与串行 Flutter Widget 单测通过，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 四、纯 RED → GREEN 测试计划（T1–T8）

1. **T1 剪映内置 6 组 LUT 预设路由与真实执行闭环**：覆盖暖色胶片 / 电影冷调 / 黑白胶片 / 鲜明 / 复古 / 原片恒等 6 组中英文别名，验证均路由至 `timeline.effect.setFileLut`、`cubeText` 通过 `validateS2FileLutCubeTextForWrite` 校验，并完成 apply → undo → redo 往返一致。
2. **T2 内联 `.cube` 文本（代码块与纯文本）路由与替换既有 LUT**：验证提取有效 `.cube` 文本路由至 `timeline.effect.setFileLut`，并验证在主序列已有 LUT 时再次施加可覆盖更新且支持 undo 恢复旧 LUT 与 redo 复现新 LUT。
3. **T3 裸指令与歧义 Fail-Closed**：验证 `设置 LUT`、`添加 LUT`、`应用滤镜 LUT`、多预设冲突（`应用暖色胶片和黑白 LUT`）、未知预设名（`应用赛博霓虹 LUT`）均返回 `unrecognized`。
4. **T4 非法 / 截断 / 超长 `.cube` 文本 Fail-Closed**：验证缺失数据行、非法 `LUT_3D_SIZE`、超过 262144 字节上限、以及空序列（无主序列）均返回 `unrecognized`。
5. **T5 既有 LUT 移除 / 开关零回归**：验证 `移除 LUT` 仍路由至 AG14 `timeline.effect.removeFileLut`，`停用 LUT` / `禁用滤镜 LUT` 仍保持 AG14 Fail-Closed，`启用 LUT` 仍路由至 AG14 `timeline.effect.setEnabled`。
6. **T6 跨域混句互斥保护**：验证 `裁剪左边关键帧 加 LUT`、基础调色无 LUT 词、变速曲线/蒙版/字幕/音频母线混句均不被 AG20 劫持。
7. **T7 静态红线守卫**：验证 `agent_approval_diff_card.dart` 零新增 import、AG20 新增代码零禁用 API/零 `syncLock`/零 `SetAudioTrackState`/零 `DateTime.now`/零 `Timer.`。
8. **T8 全量 `test/agent_*_test.dart` 串行零回归**：`flutter analyze --no-pub` 0 issues + 串行运行 AG20 及全部既有 `test/agent_*_test.dart` 全绿。

---

## 五、修订记录

| 版本 | 日期 | 变更摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 初版规划：基于 `d4f75685` 提交 `timeline.effect.setFileLut`（Slice AG20）纯规划文档，待 4/4 同行只读审查。 |

- **R2（2026-12-26，4/4 过审 + 纯 RED → GREEN 实现）**：
  - 规划 R1（`8677c9f9`）获 `@音频` `@字幕导出` `@跨端` `@美术设计` 4/4 只读审查通过。
  - 纯 RED（零 `lib/` 改动）：实跑 `flutter test --concurrency=1 test/agent_file_lut_set_routing_ag20_20261226_test.dart` 编译通过并按行为断言失败（`AG20_PURE_RED_EXIT_CODE=1`，T1/T2/T7 失败）。
  - GREEN 实现：在 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart` 仅做纯增量追加 `W1 (AG20)`（`_ag20BuildSetFileLutPlan` + 6 组剪映风确定性 `LUT_3D_SIZE 2` `.cube` 预设 + fenced/unfenced 内联 `.cube` 提取 + `262144B` 上限与 `validateS2FileLutCubeTextForWrite` 强校验 + 跨域 Fail-Closed 互斥），零新增 import，100% Web-safe。
  - 实跑验收：`flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_file_lut_set_routing_ag20_20261226_test.dart` → **`No issues found!`**；AG20 单测 **`19/19 All tests passed!`**；全量 22 份 `test/agent_*_test.dart` 串行回归 → **`210/210 All tests passed!`**。
