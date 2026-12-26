# Slice X26 规划 R1：`CrossDeviceWorkloadCheckpointResumeStrip` 剪映式响应式断点恢复头、无障碍高对比控制与确定性检查点摘要复制

> **负责人**：跨端助手（XD10 / 同会话跨端计算调度）  
> **独立工作区 / 分支**：`/workspace/studio-x26-checkpoint-resume-polish-20261226` · `kuaduan/x26-checkpoint-resume-polish-20261226`  
> **基线提交**：`e0e863fa`（`feat/studio-foundation-20261125`，已含 X24 / M29 / AG15 / M30 / C22）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；已完成自审清零，提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false`）或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本条为只读检查点与断点恢复规划展示，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不触碰 Agent 路由或审批 diff 卡）
3. **跨端工程互通与归档**（保留：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档格式）
4. **后台任务中心**（保留：原位展示检查点三态与恢复重派规划，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 X26 T1–T5，并串行回归 Batch 20 原测、`xd10_shell_strip_telemetry_projection_20261219_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（本切片对齐 `EditingBayTokens` 剪映深色编辑台视觉层级、`surfaceRaised`/`onAccent`/`cardRadius` 与 `>=48×48dp` 触控目标）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 X26 直接推进跨端 XD10 主壳诊断坞中 `CrossDeviceWorkloadCheckpointResumeStrip` 的剪映式断点恢复头、无障碍触控与确定性摘要复制闭环**；零触碰字幕导出/零烧录边界与音频/I-023/V-024/`syncLock`）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`CrossDeviceWorkloadCheckpointResumeStrip`（`packages/studio_editor_ui/lib/cross_device_workload_checkpoint_resume_strip.dart`，596 行）通过 `CrossDeviceDispatchDiagnosticsDock` 挂载在桌面/移动主路径跨端诊断坞中，负责同会话工作负载检查点（`studio.computeSessionWorkloadCheckpoint.v1`）与断点恢复重派规划（`studio.computeSessionWorkloadResumePlan.v1`）的只读可视化。对照主线 `e0e863fa` 实码，存在四项缺口：

1. **标题行与错误卡标题为刚性 `Row` 且缺少剪映式五态断点恢复徽标**：在移动端窄屏（`390×844`）或诊断坞窄栏下易出现拥挤/溢出，用户也无法一眼区分「校验阻断」「存在本地回落」「远端续跑就绪」「全量保留完成」「无待恢复分片」。
2. **角色与筛选芯片缺少显式无障碍语义与深色高对比层级**：`_actionChip` 未包裹 `MergeSemantics + Semantics(button: true, selected)`，未统一使用 `EditingBayTokens.cardRadius`、`surfaceRaised` 与 `onAccent`。
3. **空筛选态缺少稳定 Key**：`当前筛选条件下无可展示分片。` 容器无稳定 Key，不利于回归断言与语义定位。
4. **缺少零时钟确定性检查点恢复摘要与一键复制**：用户无法将会话 ID、工作负载 ID、类型、角色、保留/远端重派/本地回落计数、三态计数、三组 SHA-256 摘要及 5 项永久诚实锁一键复制用于排障或验收记录。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件）

1. **`packages/studio_editor_ui/lib/cross_device_workload_checkpoint_resume_strip.dart`**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
   - **100% 保留**双构造签名（`CrossDeviceWorkloadCheckpointResumeStrip` 与 `CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson`）及全部既有 Key（`xd10_checkpoint_resume_error_card`、`xd10_checkpoint_role_coordinator`、`xd10_checkpoint_role_standalone`、`xd10_checkpoint_filter_all`、`xd10_checkpoint_filter_preserved`、`xd10_checkpoint_filter_resumed`、`xd10_checkpoint_preserved_${chunk.chunkIndex}`、`xd10_checkpoint_resumed_${dispatch.chunkIndex}`）。
   - **新增公开静态 Key 与常量**：
     - `static const Key statusBadgeKey = Key('xd10_checkpoint_status_badge');`
     - `static const Key copySummaryKey = Key('xd10_checkpoint_copy_summary');`
     - `static const Key copiedBadgeKey = Key('xd10_checkpoint_copied_badge');`
     - `static const Key filterEmptyKey = Key('xd10_checkpoint_filter_empty');`
     - `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'previewExportConsistent=false', 'sixPlatformVerified=false', 'physicalDeviceVerified=false', 'verifiedOnLinuxOnly=true'];`
   - **响应式 `Wrap` 标题头 / 错误卡头 + 五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
     - 校验阻断（`errorMessage != null`）：`状态：校验阻断`（`statusError`）
     - 存在本地回落（`resumePlan.resumedLocalFallbackCount > 0`）：`状态：存在本地回落`（`statusWarn`）
     - 远端续跑就绪（`resumePlan.resumedRemoteCount > 0`）：`状态：远端续跑就绪`（`statusInfo`）
     - 全量保留完成（`resumePlan.preservedCompletedCount > 0`）：`状态：全量保留完成`（`statusOk`）
     - 无待恢复分片：`状态：无待恢复分片`（`textSecondary`）
   - **无障碍高对比控制与空态卡**：角色/筛选/复制按钮均包裹 `MergeSemantics + Semantics(button: true, selected)`，`>=48×48dp`，统一采用 `EditingBayTokens.surfaceRaised`、`onAccent`、`cardRadius`；空筛选态容器绑定 `filterEmptyKey`。
   - **纯静态零时钟摘要 `buildDeterministicCheckpointSummary(...)` + 一键复制**：纯同步构建（零 `DateTime.now`/`Timer.`），包含 `sessionId`、`workloadId`、`kind.name`、`localRole.name`、保留/远端重派/本地回落计数、三态计数、`checkpointSha256`、`sourceCheckpointSha256`、`resumePlanSha256` 与 5 项 `permanentHonestyLocks`；错误卡态 Fail-Closed 隐藏 `copySummaryKey` 与 `copiedBadgeKey`；复制后切换角色/筛选条件或 `didUpdateWidget` 输入变化均无 `Timer` 自动复位 `_copiedSummary = false`。
2. **`packages/studio_editor_ui/test/cross_device_workload_checkpoint_resume_strip_x26_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-x26-checkpoint-resume-polish.md`**（本规划文档，R2 补录 4/4 审批与纯 RED → GREEN 实证）。

---

## 3. 零冲突与红线核对

- **零冲突**：与最新主线 `e0e863fa` 及在途 **X25 / M31 / C23 / AG16** 严格零文件重叠；不改动 `studio_editor_ui.dart` / `studio_peer_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk`）、零硬编码 `Color(0x...)`、零弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`Dialog`/`showModalBottomSheet`）、零 `DateTime.now`/`Timer.`、严守 `directRtcAvailable == false`。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（既有双构造与 Key 保真 + 五态 `statusBadgeKey` + `filterEmptyKey` + 错误卡 Fail-Closed 隐藏复制）**
- **T2（无障碍 `Semantics(button: true, selected)` 角色/筛选/复制按钮验证，Flutter 3.32+ `flagsCollection`）**
- **T3（纯静态零时钟 `buildDeterministicCheckpointSummary` + 剪贴板一键复制 + 多路无 `Timer` 自动复位）**
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与 `>=48×48dp` 触控目标）**
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**

串行回归清单（GREEN）：`cross_device_workload_checkpoint_resume_strip_x26_20261226_test.dart` + `cross_device_workload_checkpoint_resume_strip_20261219_test.dart` + `xd10_shell_strip_telemetry_projection_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 轮次/日期 | 修改文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| 2026-12-26 R1 | `docs/plans/2026-12-26-slice-x26-checkpoint-resume-polish.md` 全文 | 无 | 新建 Slice X26 规划 R1（含组 A/B 双总清单、剪映交互对齐、严格 3 文件边界、五态徽标、零时钟摘要与 T1–T5 矩阵），完成自审清零 | 初始规划 R1，提请 4/4 只读审查 |
| 2026-12-26 R2 | §5–§6（本规划文档） | 规划 R1 待审 | 补录 4/4 同伴审批（字幕导出 / 啾啾 / 音频 / 美术设计）与纯 RED → GREEN 实跑证据 | 编码落地并提请 4/4 代码复测 |

---

## 6. 4/4 审批与纯 RED → GREEN 实跑证据（云端 Linux 静态检查与串行单测口径）

- **规划 4/4 审批**：字幕导出 ✅、啾啾 ✅、音频 ✅、美术设计 ✅（基线 `e0e863fa`，规划提交 `1d71fb8c`）。
- **纯 RED**：仅新增 `test/cross_device_workload_checkpoint_resume_strip_x26_20261226_test.dart`（零改 `lib/`）运行 `flutter test --no-pub --concurrency=1` → **`PURE_RED_EXIT_CODE=1`**（缺失 `statusBadgeKey` / `copySummaryKey` / `copiedBadgeKey` / `filterEmptyKey` / `permanentHonestyLocks` / `buildDeterministicCheckpointSummary` 按预期失败）。
- **GREEN 验证**：
  - `X26_REDLINE: CLEAN`（100% Web-safe，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）
  - `flutter analyze --no-pub lib/cross_device_workload_checkpoint_resume_strip.dart test/cross_device_workload_checkpoint_resume_strip_x26_20261226_test.dart` → **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`（X26 `5` + Batch 20 `3` + 遥测投影 `4` + EditingBayTokens `3`）→ **`15/15 All tests passed!`**
