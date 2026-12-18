# P0-B UI Batch 25 纯文档规划：全部 `*_strip.dart` 统一收敛至 `EditingBayTokens`（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入编码）。
> **依据**：全局美术设计与 UI 缺口审计纯文档（`docs/studio/plan/global-art-ui-gap-audit-20261219.md`，已合入 `22042f0f`）确立的 P0 转向——自 Batch 25 起暂停继续新增孤立未挂载 `*_strip.dart`，先执行 **P0-B（令牌收敛）→ P0-A（主壳真实入口与数据绑定）→ P0-C（后端已有能力真 UI）**。
> **基线**：`origin/feat/studio-foundation-20261125` = **`5a2fad90`**（已合入全局审计 `22042f0f` 与 P0 UI Batch 24 `5a2fad90`）。规划工作区 `/workspace/studio-art-ui-batch25-tokens-plan-20261219`，分支 `art/ui-batch25-editing-bay-tokens-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送。
> **诚实口径**：本批次仅完成 `*_strip.dart` 色彩令牌统一与自动化守卫测试，**不宣称**这些 strip 已挂载进主壳导航（挂载与真实数据绑定在紧随其后的 Batch 26 / P0-A 完成），**不宣称**六端真机验收或商店发行就绪；仅在云端 Linux 本机执行 Widget 与静态守卫测试。

---

## 1. 基线硬事实盘点（`5a2fad90`）

在 `packages/studio_editor_ui/lib/*_strip.dart` 共 28 个文件中：
- **26 个文件**存在硬编码 `Color(0x...)`（总计 **242 处**，其中 **241 处**为 UI 壳体/状态色，**1 处**为 `sequence_background_rgba_strip.dart:202` 的默认黑底画布业务数据色块 `const Color(0xFF000000)`）：
  - **跨端 XD10（11 个）**：`cross_device_audit_handoff_comparator_strip.dart`（9）、`cross_device_chunk_assembly_strip.dart`（12）、`cross_device_chunk_retry_orchestrator_strip.dart`（11）、`cross_device_execution_finalizer_strip.dart`（8）、`cross_device_lease_watchdog_strip.dart`（9）、`cross_device_multi_workload_scheduler_strip.dart`（9）、`cross_device_peer_drain_strip.dart`（9）、`cross_device_peer_quarantine_strip.dart`（9）、`cross_device_session_audit_bundle_strip.dart`（9）、`cross_device_workload_checkpoint_resume_strip.dart`（9）、`cross_device_workload_partition_strip.dart`（9）——小计 103 处；
  - **字幕交付（8 个）**：`caption_asr_field_merge_strip.dart`（8）、`caption_bilingual_sidecar_audit_strip.dart`（9）、`caption_export_readiness_gate_strip.dart`（10）、`caption_sidecar_bundle_export_strip.dart`（13）、`caption_sidecar_delivery_manifest_strip.dart`（10）、`caption_sidecar_delivery_package_strip.dart`（10）、`caption_sidecar_import_merge_strip.dart`（8）、`caption_sidecar_roundtrip_audit_strip.dart`（8）——小计 76 处；
  - **音频诊断（6 个）**：`audio_i023_closure_evidence_gate_strip.dart`（11）、`audio_i023_multi_run_soak_strip.dart`（8）、`audio_i023_soak_trend_strip.dart`（11）、`audio_i023_underrun_phase_strip.dart`（9）、`audio_v024_parity_diagnostics_strip.dart`（8）、`audio_v024_qualification_bundle_strip.dart`（8）——小计 55 处；
  - **序列背景（1 个）**：`sequence_background_rgba_strip.dart`（8 处：7 处 UI 壳体色 + 1 处 `:202` 默认黑底业务数据色块）；
- **2 个零 `Color(0x...)` 文件**（本批次不改动）：`caption_sidecar_import_diagnostics_strip.dart`（已走 `Theme.of(context)`）、`playback_perf_hud_strip.dart`（主壳现有性能 HUD，不在本批硬编码清理清单）。
- 既有 `packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart:93` 的 `EditingBayTokens` 已定义全部 14 个深色工作台语义令牌，且所有文字/状态/背景组合均经 `EditingBayTokens.auditContrast()` 校验满足 WCAG AA `>= 4.5:1`。**本批次不修改 `workbench_editing_bay_theme.dart` 既有令牌色值与对比度矩阵**。

---

## 2. 精确映射方案（241 处 UI 色值 → `EditingBayTokens`）

| 现有硬编码 UI 色值 | 语义角色 | 目标 `EditingBayTokens` 表达式 |
| --- | --- | --- |
| `0xFF12151C` | 工作台外层画布底色 | `Color(EditingBayTokens.canvas)` (`0xFF12141A`) |
| `0xFF1B202B` | 卡片/面板表层底色 | `Color(EditingBayTokens.surface)` (`0xFF1B1E28`) |
| `0xFF263248` / `0xFF25324A` / `0xFF1E3A5F` | 抬升表面 / 选中芯片底色 | `Color(EditingBayTokens.surfaceRaised)` (`0xFF242833`) |
| `0xFF2A161A` | 错误/阻断提示卡片浅底 | `Color(EditingBayTokens.statusError).withValues(alpha: 0.12)` |
| `0xFF241E14` | 警告/诚实锁提示卡片浅底 | `Color(EditingBayTokens.statusWarn).withValues(alpha: 0.12)` |
| `0xFF2B3344` | 边框与分割线 | `Color(EditingBayTokens.hairline)` (`0xFF4A5163`) |
| `0xFFF3F4F6` / `0xFFF1F5F9` / `0xFFF3F6FC` | 主文字 | `Color(EditingBayTokens.textPrimary)` (`0xFFF4F6FA`) |
| `0xFF9CA3AF` / `0xFF94A3B8` / `0xFFA7B3C8` | 次文字 / 说明标签 | `Color(EditingBayTokens.textSecondary)` (`0xFFC8CEDA`) |
| `0xFF38BDF8` / `0xFF60A5FA` / `0xFF2563EB` / `0xFFC084FC` | 强调 / 信息 / 标签 | `Color(EditingBayTokens.accent)` / `Color(EditingBayTokens.statusInfo)` (`0xFF8EC0FF`) |
| `0xFF0B1117` / `0xFF0B1018` | 强调底上的反色文字 | `Color(EditingBayTokens.onAccent)` (`0xFF0B1220`) |
| `0xFF22C55E` / `0xFF25C2A0` / `0xFF39D98A` | 通过 / 正常状态 | `Color(EditingBayTokens.statusOk)` (`0xFF8ED9A4`) |
| `0xFFF59E0B` / `0xFFF5B74C` | 警告 / 待验证状态 | `Color(EditingBayTokens.statusWarn)` (`0xFFE8C15A`) |
| `0xFFEF4444` / `0xFFFF6B6B` | 错误 / 阻断 / 拒绝状态 | `Color(EditingBayTokens.statusError)` (`0xFFFF9A94`) |

唯一豁免项：`sequence_background_rgba_strip.dart:202` 的 `const Color(0xFF000000)` 表示未解析输入时序列画布默认的**不透明黑色业务数据预览色块**（非 UI 壳体皮肤），显式保留并在行内注释标明 `// data-swatch: default opaque black sequence canvas`。

---

## 3. 严格边界与不变项

1. **零业务行为改动**：26 个 strip 的构造函数签名、回调函数、状态计算、Fail-Closed 逻辑、Widget `Key`、文案、三项诚实锁徽章、I-023 / V-024 / 外挂字幕零烧录红线均保持逐字不变；
2. **零包级/平台越界**：不改 `studio_editor_ui.dart` barrel，不改 `workbench_editing_bay_theme.dart`，不改 `studio_document`/`studio_sdk`/`studio_peer_ui`/`studio_peer_io`/`native/`/schema v9/`CaptionStore`；继续使用 `package:material_ui/material_ui.dart`，零 `dart:io`、零 `dart:ffi`、零 `package:flutter/material.dart`、零弹窗；
3. **无既有测试断言冲突**：已扫描 `packages/studio_editor_ui/test/*_strip*_test.dart`，均未对 strip 内部硬编码 `Color(0x...)` 做字面断言（测试文件中的 `Color(0x...)` 仅用于外层测试 `Scaffold` 背景）。

---

## 4. TDD 与验收矩阵（仅云端 Linux 本机验证）

- 新增测试文件：`packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`（全程零 `dart:io`、零 `dart:ffi`，保持纯 Flutter Widget 测试口径）：
  - **T1（运行时色板收敛守卫，RED → GREEN）**：在 `EditingBayTokens.themeData()` 下泵渲染四域代表性 strip（`CrossDevicePeerQuarantineStrip`、`CaptionSidecarDeliveryPackageStrip`、`AudioI023ClosureEvidenceGateStrip`、`SequenceBackgroundRgbaStrip`），遍历 Widget 树中的 `DecoratedBox`/`Container` 背景与边框色，断言外层画布与卡片色均严格等于 `Color(EditingBayTokens.canvas)` / `Color(EditingBayTokens.surface)` / `Color(EditingBayTokens.hairline)`（而非旧硬编码 `0xFF12151C` / `0xFF1B202B` / `0xFF2B3344`）。
    - *RED 预期*：编码前运行 T1 必红（外层画布实测为 `0xFF12151C` 而非 `EditingBayTokens.canvas` `0xFF12141A`）；完成 26 文件替换后转绿。
  - **T2（WCAG AA 对比度无回归）**：调用 `EditingBayTokens.auditContrast()` 正常通过。
  - **T3（四域关键交互与诚实锁可见性冒烟）**：确认四域代表性 strip 在 `EditingBayTokens.themeData()` 下渲染零异常，三项诚实锁徽章、I-023/V-024 诚实锁、外挂字幕零烧录标识与序列背景不透明约束均保持可见。
- **全量回归与静态硬门禁（编码交付必检）**：
  - `rg -n "Color\(0x" packages/studio_editor_ui/lib/*_strip.dart`：仅允许命中 `sequence_background_rgba_strip.dart` 带 `data-swatch` 注释的 1 处 `Color(0xFF000000)`，其余 **241 处 UI 硬编码全部清零**；
  - `dart analyze`（26 个修改文件 + 新增守卫测试，期望 `No issues found!`）；
  - `flutter test --no-pub test/*_strip*_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart test/workbench_editing_bay_theme_test.dart` 全量通过；
  - 边界 `rg` 扫描（`dart:io|dart:ffi|package:studio_sdk|package:flutter/material\.dart|showDialog|AlertDialog|\bDialog\b`）在 26 个修改文件与新增测试上 **0 命中**。

---

## 5. 为 Batch 26（P0-A 主壳真实入口）预对齐清单（请四位同步确认）

Batch 25 完成视觉令牌统一后，紧接启动 **Batch 26（P0-A 主壳挂载与真实数据绑定）**。为避免下批返工，请四位在审阅本规划时一并确认：
- **@跨端**：请提供纯 Dart Web-safe 的同会话状态聚合视图模型（或只读适配器），在无真实远程节点/会话数据时诚实返回空态/未采集，且严守 `directRtcAvailable == false` 与三项诚实锁；
- **@字幕导出**：请确认「动态字幕」主壳页签挂接字幕交付诊断/往返/打包链路时，直接复用现有工程文档字幕数据与 `CaptionSidecar*` 规划器，严守零烧录与不动 `CaptionStore`/schema v9；
- **@音频**：请确认主壳音频诊断入口在无本机真实采集样本时展示诚实空态/未采集，严守 I-023 与 V-024/I-060 全部诚实锁；
- **@啾啾**：请确认主壳新增「诊断 / 交付 / 跨端调度」入口优先落在 `StudioDesktopShellApp` 右侧检查器/底部折叠抽屉（不新开弹窗、不破坏现有四区布局与已过测试）。

---

## 6. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `ui-batch25-editing-bay-tokens-plan-20261219.md` | 全文新增（R1） | `5a2fad90` 上 26 个 `*_strip.dart` 共含 241 处 UI 硬编码 `Color(0x...)`，0 个引用 `EditingBayTokens` | 起草 P0-B Batch 25 纯文档规划：明确 26 文件精确映射表、保留 1 处画布业务数据色块、制定零 `dart:io` 的 Widget 运行时色板守卫测试（T1–T3）+ `rg` 硬门禁，并同步列出 Batch 26（P0-A）四方对齐清单 | 按审计 `31ddd925` 落地 P0-B 令牌统一 |
| 2026-12-19 | `ui-batch25-editing-bay-tokens-plan-20261219.md` | 编码交付（R2） | 纯文档规划（`2193d192`，已齐 4/4） | 完成 26 个 `*_strip.dart` 共 241 处 UI 硬编码收敛至 `EditingBayTokens`；保留 `sequence_background_rgba_strip.dart:204` 业务默认黑底色块（`data-swatch`）及 `cinema-gray` `#12151C` 预设画布样本（T1 显式放行该预设样本，严守零业务逻辑改动）；新增 `strip_editing_bay_tokens_conformance_20261219_test.dart` 先红后绿（T1–T3 3/3），`dart analyze` 29 文件零告警，全量 strip + 主题回归 **93/93 通过**（仅云端 Linux 本机验证口径） | P0-B Batch 25 编码交付送四方复测 |
