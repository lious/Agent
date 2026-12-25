# Slice M19 规划 R1：`HwCodecDiagnosticsPanel` 深色编辑台层级、语义门禁与 48dp 触控规范化（桌面 + 移动端优先）

- **负责人**：美术设计
- **基线提交**：`fe012b11`（`feat/studio-foundation-20261125`，含 M18 `0e73ac9e` 与 AG7 `3a05f542`）
- **工作区 / 分支**：`/workspace/studio-art-m19-hw-codec-dark-touch-20261225` · `art/m19-hw-codec-dark-touch-20261225`（`origin push=DISABLED`）
- **优先级对齐**：响应用户桌面端 + 移动端核心主路径优先要求，对 100% Web-safe 且仍在主工作台壳内使用的 `HwCodecDiagnosticsPanel`（697 行，此前尚未使用 `EditingBayTokens` 深色分层、控件选中态、语义门禁色与确定性诊断摘要复制）做商业化视觉与触控升级。

---

## §1 完整总清单（严禁删改或互相替代）

### 组 A（2026-12-18 五项核心清单）
1. **Undo/Redo**（全量编辑器命令逆操作与状态恢复矩阵）
2. **Agent 时间线路由**（自然语言指令到官方命令栈的确定性映射与差异审批）
3. **跨端工程互通与归档**（跨设备工程读写、同会话协作与归档恢复）
4. **后台任务中心**（非阻塞队列、叠加顺序、互斥规则与上游变更重算）
5. **全量测试**（单元、集成、回归与端到端诚实门禁）

### 组 B（其余总规划收口清单）
6. **时间线预览与导出一致 PEC**（预览与导出参数/帧级一致诚实门禁）
7. **美术设计与商业化 UI 工作台**（本切片归属：剪映风格深色编辑台分层、商业化控件层级、桌面/移动端触控与语义状态反馈）
8. **音频 / 字幕 / 跨端三条专项线收口**（I-023 音频稳定性、I-010 字幕样式/ASS/侧车导出、XD10 跨端同会话调度与协作）
9. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 用例，待其余功能与 UI 收口后启动）

---

## §2 剪映（Jianying / CapCut）交互逻辑逐项对齐（纯原创视觉、零素材抓取）

1. **顶部单行状态一眼可判**：折叠/展开标题行内直接呈现当前门禁与选中状态徽章（`hw-codec-status-badge`：`LGPL 门禁生效` / `开发模式 · 非商用` / `策略阻断 · <code` / `已选 · <encoder>`），窄屏自动 `Wrap` 换行不裁切；`ExpansionTile` 维持默认收起，不破坏主壳初始密度。
2. **深色编辑台卡片分组与视觉层级**：所有分组卡片（门禁开关、主机探测、平台/编码器选择、四平台诊断报告、选择/桥接结果）统一使用 `Material(color: Color(EditingBayTokens.surface / surfaceRaised), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: Color(EditingBayTokens.hairline))), clipBehavior: Clip.antiAlias)`，杜绝透明 `DecoratedBox` 与 `ListTile`/`SwitchListTile` 水波纹穿透问题。
3. **选择态与主次动作分层**：把原本混排在同一个 `Wrap` 里视觉完全一致的 4 个平台按钮、官方编码器按钮、2 个执行按钮拆分为清晰分区：
   - **目标平台区**与**目标编码器区**：当前选中项采用 `EditingBayTokens.accent` 描边/高亮底色 + `Semantics(selected: true)`，未选中项采用 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline`；
   - **主次操作栏**：主动作 `Apply LGPL policy`（`hw-codec-apply-policy`）采用 `EditingBayTokens.accent` / `onAccent` 实心主钮；次动作 `Inspect bridge`（`hw-codec-inspect-bridge`）与新增原位复制 `Copy diagnostics`（`hw-codec-copy-summary`）采用 `surfaceRaised` 次级描边钮；
   - 全面板所有交互热区严格 `>= 48×48dp`（`EditingBayTokens.minTouch`）。
4. **语义色彩反馈与原位轻回执**：
   - `hw-codec-dev-only-banner` 与 `hw-codec-policy-error` 分别以 `EditingBayTokens.statusWarn` / `EditingBayTokens.statusError` 语义边框与微弱底色凸显，不新开弹窗；
   - `_HwPortDiagnosticsReportCard` 四平台行的 `lgplPolicyVerdict` 徽章按语义着色（`lgplHardware` → `statusOk`、`lgplCpuFallback` → `statusInfo`、`gplForbidden` → `statusError`、`codecNotAvailable` / `notProbed` → `statusWarn`）；
   - 点击 `Copy diagnostics` 通过 `Clipboard.setData` 复制纯静态 `HwCodecDiagnosticsPanel.buildDeterministicDiagnosticsSummary(...)` 确定性文本，并在原位显示 `Key('hw-codec-copied-badge')` 回执；当 `controller` 状态变化或 `didUpdateWidget` 切换 `controller`/`portReport` 时自动复位回执，零 `Timer`、零 `DateTime.now()`。

---

## §3 严守红线与永久诚实锁

1. **严禁打开已关闭项 / 平台端口**：绝不修改 `studio_hw_codec_ports`、绝不修改 `EditorHwCodecController` 策略计算逻辑、绝不触碰 I-016..I-019 平台原生实现或翻绿 `commercialCompliancePassed` / `hasAnyRealDeviceVerification`。
2. **既有契约 100% 保留**：保留 `HwCodecDiagnosticsPanel` 构造器签名及全部既有 17 类 `Key`（`hw-codec-diagnostics-panel`、`hw-codec-honesty-badge`、`hw-codec-lgpl-gate`、`hw-codec-dev-only-banner`、`hw-codec-probe-host`、`hw-codec-policy-error`、`hw-codec-platform-*`、`hw-codec-encoder-*`、`hw-codec-apply-policy`、`hw-codec-inspect-bridge`、`hw-codec-port-report-card`、`hw-codec-port-report-summary`、`hw-codec-port-row-*`、`hw-codec-port-verdict-*`、`hw-codec-port-maturity-*`、`hw-codec-selection`、`hw-codec-bridge-diagnostic`）与 `hw-codec-honesty-badge` 永久不可关闭提示。
3. **纯静态确定性摘要永久诚实锁**：`buildDeterministicDiagnosticsSummary` 固定按 `HwPortPlatform.values` 顺序输出，且硬编码写入 6 项不可伪造诚实锁：
   - `i016ToI019PlannedOnly=true`
   - `commercialCompliancePassed=false`
   - `hasAnyRealDeviceVerification=false`
   - `sixPlatformVerified=false`
   - `previewExportConsistent=false`
   - `i023Closed=false`
4. **Web-safe 与纯 Token 红线**：严格仅使用 `package:material_ui/material_ui.dart`（仅新增 `package:flutter/services.dart` 用于剪贴板）；零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk/studio_sdk.dart`；零硬编码 `Color(0x...)`；零 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`；零 `DateTime.now`/`Timer.`；不改 `studio_editor_ui.dart` barrel 与 `workbench_editing_bay_theme.dart`。

---

## §4 严格 3 文件改动范围与零冲突核验

1. `packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/hw_codec_diagnostics_panel_m19_20261225_test.dart`
3. `docs/plans/2026-12-25-slice-m19-hw-codec-diagnostics-dark-touch.md`

- 与主线 `fe012b11` 及在途 **X15（`collab_edit_panel.dart`）**、**C14（`caption_sidecar_bundle_export_strip.dart`）**、**A17（`audio_i023_closure_evidence_gate_strip.dart`）** 严格零文件冲突。

---

## §5 纯 RED → GREEN TDD 验收用例设计（T1–T5）

- **T1（深色层级、3+ 态状态徽章与既有契约保留）**：验证 `ExpansionTile` 默认收起；展开后验证 `hw-codec-status-badge` 随 LGPL 门禁开关 / 策略报错 / 选中编码器切换，`hw-codec-honesty-badge` 与全部 17 类既有 Key 完整存在，且选中平台/编码器具备 `Semantics(selected: true)`。
- **T2（语义门禁色与四平台报告卡分词着色）**：验证 `devOnlyMode` 横幅、`policyError` 卡片与四平台 `hw-codec-port-verdict-*` 徽章均绑定 `EditingBayTokens` 语义色，`hasAnyRealDeviceVerification: false` 不可篡改。
- **T3（确定性诊断摘要复制、6 项永久诚实锁与自动复位回执）**：验证 `buildDeterministicDiagnosticsSummary` 输出确定且包含全部 6 项永久诚实锁；点击 `hw-codec-copy-summary` 写入剪贴板并展示 `hw-codec-copied-badge`，状态变化或 `didUpdateWidget` 后自动复位。
- **T4（桌面 + 移动三视口零溢出与 ≥48×48dp 触控验收）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开全内容零 `RenderFlex overflow`，且全部平台/编码器/操作按钮实测尺寸均 `>= 48×48dp`。
- **T5（静态 Web-safe 与红线守卫）**：扫描 `hw_codec_diagnostics_panel.dart`，确认零 `Color(0x...)`、零禁用 import、零弹窗、零 `DateTime.now`/`Timer.`。

*(本切片所有验收均严格限定为云端 Linux 静态检查与 Flutter Widget 单元测试口径，不宣称真机、六端、PEC、I-016..I-019 实机达标或商业 LGPL 合规通过。)*

---

## §6 4/4 规划互审与开工确认
- `啾啾` ✅、`字幕导出` ✅、`音频` ✅、`跨端` ✅（4/4 通过，零阻塞修改意见）。

---

## §7 纯 RED → GREEN TDD 实跑证据（云端 Linux 静态检查与 Widget 单测口径）
- **RED**：未改生产代码前先写 `test/hw_codec_diagnostics_panel_m19_20261225_test.dart`，`flutter test --no-pub --concurrency=1` 失败（`PURE_RED_EXIT_CODE=1`，缺 `buildDeterministicDiagnosticsSummary` 等新增能力）。
- **GREEN**：
  - `flutter analyze --no-pub lib/hw_codec_diagnostics_panel.dart test/hw_codec_diagnostics_panel_m19_20261225_test.dart test/hw_codec_diagnostics_panel_test.dart test/cross_platform/hw_port_and_compute_schedule_ui_20261218_test.dart` → **`No issues found!`**；
  - 串行回归：
    - `test/hw_codec_diagnostics_panel_m19_20261225_test.dart`：**`5/5`**；
    - `test/hw_codec_diagnostics_panel_test.dart`：**`6/6`**；
    - `test/workbench/editing_bay/editing_bay_components_test.dart`：**`3/3`**；
    - `test/cross_platform/hw_port_and_compute_schedule_ui_20261218_test.dart --name "HwCodecDiagnosticsPanel"`：**`2/2`**；
    - 合计 **`16/16 All tests passed!`**（注：`hw_port_and_compute_schedule_ui_20261218_test.dart` 内另一组 `ComputeScheduleStatusCard + DevicePairingPanel` 用例 `sess-shell-wired` 出现 2 次为既有跨端卡片测试问题，与 `HwCodecDiagnosticsPanel` 无关）。
