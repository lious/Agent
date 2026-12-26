# Slice M34 规划 R1：`Phase7ModelRuntimeSettingsCard` 剪映式深色模型算力设置卡片与无障碍触控升级

> **负责人**：美术设计助手  
> **独立工作区 / 分支**：`/workspace/studio-art-m34-model-runtime-settings-dark-touch-20261226` · `art/m34-model-runtime-settings-dark-touch-20261226`  
> **基线提交**：`f5bd075e`（`feat/studio-foundation-20261125`，已含 X26 / AG16 / M33 / M32 / C23）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；已完成自审清零，提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、CoreML/DirectML/NNAPI 真机实测、多设备网络传输实测、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；严守不下载大模型权重。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片仅升级本地模型与跨端算力设置卡片的视觉层级与触控，不触碰编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：AG1–AG16 已合入，AG17 在途；本切片不触碰 Agent 路由文件）
3. **跨端工程互通与归档**（保留：仅升级只读决策契约设置卡视觉呈现，不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或 XD10 跨端协议）
4. **后台任务中心**（保留：路由、LRU、下载规划与断点接力预览均内联刷新，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 M34 T1–T5 并串行回归既有模型设置与主题测试；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（**本切片 M34 直接推进工作台设置区 `Phase7ModelRuntimeSettingsCard` 的剪映式深色编辑台分区卡片、`>=48×48dp` 触控与不可关闭 `liveRegion` 诚实边界升级**）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore`/零烧录与 `packages/studio_model_runtime/` 或 XD10 协议层）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行）

---

## 1. 背景、问题诊断与剪映（CapCut / Jianying）交互对齐

`Phase7ModelRuntimeSettingsCard`（`packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`，344 行）展示六端模型路由（ASR / 视觉追踪）、磁盘预算 LRU 淘汰预览、断点校验下载规划、同会话卸载租约与跨端断点接力状态。对照最新主线 `f5bd075e` 实码，存在四项缺口：

1. **视觉层级扁平且未接入 `EditingBayTokens`**：外层使用默认 `Card`，内部以 `Divider()` 线性分割五段只读契约文本，缺少剪映式深色设置工作台 `EditingBayTokens.surface` / `surfaceRaised` / `hairline` / `cardRadius` 分区卡片层次与清晰标题/说明对比度。
2. **触控目标与窄屏排版未达标**：`p9-handoff-simulate-peer`（`FilterChip`）与 `p9-handoff-refresh`（`OutlinedButton`）沿用默认紧致高度（40dp < `48×48dp`），且外层 `Wrap` 缺少 `runSpacing`，在 `240dp` 窄检查器或 `390×844` 移动端易紧贴拥挤。
3. **诚实边界说明缺少 `liveRegion` 不可关闭徽标**：底部「不下载权重，不声称真机 CoreML/DirectML/NNAPI 或多设备网络传输已验证」仅以普通 12px `Text` 渲染，未包裹 `Semantics(liveRegion: true)` 且无稳定 Key。
4. **文件头注释含字面 `dart:io`**：易触发 Web-safe 静态红线守卫误报，需改写为清晰的无平台 I/O 依赖说明。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件，仅新增 1 条主题 import）

1. **`packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`**（仅新增 `package:studio_editor_ui/workbench_editing_bay_theme.dart`，100% Web-safe）：
   - **100% 保留** `studioPlatformForUx`、`buildDefaultDeviceProfile`、`Phase7ModelRuntimeSettingsCard({super.key, required this.profile})` 全部构造签名与计算逻辑，以及全部 12 类既有 Key：`p7-model-runtime-settings`、`p7-model-runtime-title`、`p7-model-runtime-platform`、`p7-model-runtime-simulate-peer`、`p7-model-runtime-asr`、`p7-model-runtime-vision`、`p7-model-runtime-lru`、`p8-model-download-plan`、`p8-model-offload-lease`、`p9-handoff-simulate-peer`、`p9-handoff-refresh`、`p9-handoff-status`。
   - **剪映式深色分区卡片升级**：
     - 外层容器采用 `Material(key: const Key('p7-model-runtime-settings'), color: const Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias, ...)` + `hairline` + `cardRadius`。
     - 顶部不可关闭诚实边界徽标（`Key('p7-model-runtime-honesty-badge')`，包裹 `Semantics(liveRegion: true)`，边框 `statusInfo`），显式保留「不下载权重，不声称真机 CoreML/DirectML/NNAPI 或多设备网络传输已验证」。
     - **平台与同伴模拟卡**（`Key('p7-model-runtime-platform-card')`，`surfaceRaised`）：承载 `p7-model-runtime-platform` 与 `p7-model-runtime-simulate-peer`（`>=48dp` 触控行）。
     - **ASR / 视觉追踪路由卡**（`Key('p7-model-runtime-routing-card')`，`surfaceRaised`）：承载 `p7-model-runtime-asr` 与 `p7-model-runtime-vision`。
     - **LRU 缓存与下载规划卡**（`Key('p7-model-runtime-cache-card')`，`surfaceRaised`）：承载 `p7-model-runtime-lru`、`p8-model-download-plan` 与 `p8-model-offload-lease`。
     - **断点接力状态卡**（`Key('p7-model-runtime-handoff-card')`，`surfaceRaised`）：`Wrap(spacing: 8, runSpacing: 8)` 承载 `p9-handoff-simulate-peer`（`FilterChip`，`materialTapTargetSize: MaterialTapTargetSize.padded`，`accent`/`onAccent` 选中态，`>=48×48dp`）与 `p9-handoff-refresh`（`OutlinedButton`，`>=48×48dp`）以及 `p9-handoff-status`。
   - 清理文件头注释字面 `dart:io` 为「Web-safe with no native platform I/O dependencies」。
2. **`packages/studio_editor_ui/test/phase7_model_runtime_settings_m34_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-m34-model-runtime-settings-dark-touch.md`**（本规划文档，R2 补录 4/4 审批与纯 RED → GREEN 实证）。

---

## 3. 零冲突与红线核对

- **零冲突**：与最新主线 `f5bd075e` 及在途 **A23 / C24 / X27 / AG17** 严格零文件重叠；不改动 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart` 或 `packages/studio_model_runtime/`。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `studio_sdk`）、零硬编码 `Color(0x...)`、零弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）、零 `DateTime.now`/`Timer.`、不下载大模型权重。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（深色 `EditingBayTokens` 表面/4 组分区卡 + 12 类既有 Key 保真 + 不可关闭 `liveRegion` 诚实边界徽标）**
- **T2（模拟在线同伴开关、断点接力切换与刷新内联交互闭环，零弹窗）**
- **T3（四视口 `240dp` 窄检查器 / `390×844` / `844×390` / `1280×800` 零 `RenderFlex` 溢出）**
- **T4（全量交互控件 `p7-model-runtime-simulate-peer` / `p9-handoff-simulate-peer` / `p9-handoff-refresh` 均满足 `>=48dp` 触控目标）**
- **T5（静态 Web-safe、零硬编码 `Color(0x...)`、零弹窗、零时钟红线守卫）**

---

## 5. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `f5bd075e` 撰写 Slice M34 规划初稿：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、严格 3 文件 Web-safe 边界与 T1–T5 矩阵，完成自审清零，提请 4/4 只读审查 |
| R2 | 2026-12-26 | 获 `@啾啾` `@音频` `@跨端` `@字幕导出` 4/4 审查通过后，严格按纯 RED（仅新增测试文件，`M34_PURE_RED_EXIT_CODE=1`，`+3 -2`）→ GREEN 完成编码与验证：`flutter analyze --no-pub` → `No issues found!`，串行回归（M34 `5` + EditingBayTokens `3`）→ `8/8 All tests passed!`，`M34_REDLINE: CLEAN`，严格 3 文件变更，提请 4/4 独立只读复测 |
