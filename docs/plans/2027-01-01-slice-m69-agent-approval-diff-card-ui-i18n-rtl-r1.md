# Slice M69 纯规划 R1：`AgentTimelinePlanApprovalCard` 与 `AgentAppliedHistoryStrip` 5 语 + 阿语 RTL 实时热切

- **负责方**：`@美术设计`
- **独立工作区**：`/workspace/studio-art-m69-agent-approval-diff-card-ui-i18n-rtl-20270101`
- **独立分支**：`art/m69-agent-approval-diff-card-ui-i18n-rtl-20270101`
- **基线提交**：`88898d38b1765cc0b2d94820b2f14903c9dc6f12`（`origin/feat/studio-foundation-20261125`）
- **流程纪律**：严格执行「规划设计 → 自审修正 → 4/4 审核通过 → 纯 RED → GREEN 编码 → 独立复测 → 啾啾合入」，齐 4/4 前零 `.dart` 改动。

---

## 一、完整保留的总清单（逐项保留，绝不互相覆盖）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS / Android / Windows / Linux / macOS / Web，各端独立计数 ≥ 10,000 用例，待其他功能与 UI 收口后启动）

### 2026-12-31 新增两项商业化基础总清单
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英 / 简中 / 日 / 西 / 阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（`iceBlue` / `emerald` / `amber` / `coral`），满足商业化多皮肤切换与无障碍合规。

---

## 二、剪映（Jianying / CapCut）交互逻辑逐项对齐（仅借鉴设计语言与信息层级，100% 原创且许可干净）

1. **内联审批不打断剪辑流**：Agent 提案差异卡与已应用历史条直接在当前工作台侧栏/对话区就地渲染与确认/撤销，严禁 `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet`。
2. **视觉与信息层级**：保留深色高对比卡片表面、清晰的状态徽章（待审批 / 已应用 / 已撤销 / 已拒绝）与操作按钮分组；全部文案遵循自然用户界面措辞，界面文本中绝不出现「剪映式」或内部工程术语。
3. **阿语 RTL 镜像与纯技术标识防反转**：切换至 `StudioUiLocale.ar` 时，审批差异卡头部、操作栏与已应用历史条外层自动镜像为 `TextDirection.rtl`，而计划 ID / 步数 / 风险代号等纯技术标识置于常驻 `Directionality(textDirection: TextDirection.ltr)` 守卫中防止字符顺序反转。
4. **多皮肤动态令牌与触摸目标**：继续复用 `EditingBayPalette.of(context)`（零新增 `Color(0x...)` 硬编码与零静态 `EditingBayTokens` 颜色常量），交互按钮保持 `>= 48×48dp`（`EditingBayTokens.minTouch`），在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出。

---

## 三、严格范围（4 文件，与 `M68 R5` / `C52 R2` / `X56` / `PEC` 及共享 barrel 完全零重叠）

1. **新增** `packages/studio_editor_ui/lib/agent_approval_diff_card_i18n.dart`
   - 纯 Flutter/Dart 5 语词典（`zhHans` / `en` / `ja` / `es` / `ar`），使用 `package:material_ui/material_ui.dart` 与 `package:studio_i18n_a11y/studio_i18n_a11y.dart`；通过 `WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans` 解析当前语种，无 Scope 时 100% 保持既有 `zh-CN` 文案。
2. **修改** `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
   - **仅修改 UI 控件展示层两个区间（共 166 行非注释中文）**：
     - 区间 A（L1–L1659）：`AgentCapabilityDisplayState` / `AgentTimelinePlanApprovalCard` / `_AgentTimelinePlanApprovalCardState` 等审批差异卡 UI 展示文案（**88 行**）。
     - 区间 B（L5570–L6207）：`AgentAppliedHistoryEntry` / `AgentAppliedHistoryStrip` 等已应用历史条 UI 展示文案（**78 行**）。
   - **严格不触碰**：`WorkbenchTimelineEditPort`（L1660–L5569）及底层解析/矩阵助手（L6208+），绝不改动任何时间线命令执行、Undo/Redo 逆操作语义、公开 `Key` 或既有构造函数签名。
   - **补齐 2 处包裹真实纯技术标识文本的常驻 LTR 守卫**：
     - `Key('m69_agent_approval_card_technical_ltr')`（包裹计划 ID / 步数等纯技术标识）
     - `Key('m69_agent_applied_history_technical_ltr')`（包裹历史条数 / 计划 ID 等纯技术标识）
3. **新增** `packages/studio_editor_ui/test/agent_approval_diff_card_i18n_rtl_m69_20270101_test.dart`
   - T1：无 `WorkbenchLocaleScope` 默认 100% 保持既有 `zh-CN` 文案与全部既有公开 `Key`。
   - T2：5 语双向实时热切（`zhHans` → `en` → `ja` → `es` → `ar` → `zhHans`）更新审批差异卡与已应用历史条真实 UI 文本，`en` / `es` / `ar` 下零 CJK 残留，用户自定义标题/原始参数原样保留。
   - T3：阿语 RTL 外层 `Directionality.of(...) == TextDirection.rtl`，2 处 `m69_*_technical_ltr` 守卫均为 `TextDirection.ltr` 且断言内部非空、无中文的真实纯技术 `Text`。
   - T4：阿语 RTL × `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 渲染零 `RenderFlex` 溢出、零弹窗。
   - T5：静态守卫扫描 `agent_approval_diff_card.dart` L1–L1659 与 L5570–L6207 确认非注释硬编码中文为 0。
   - T6：Web-safe 与商业化红线静态守卫（零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.` / `runtimeType.toString()` / 新增 `Color(0x` /「剪映式」）。
4. **更新** 本规划文档（补记纯 RED → GREEN 实测证据与修改记录）。

---

## 四、诚实边界声明

- 仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`flutter test --no-pub --concurrency=1`）口径；
- 不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、字幕烧录进 MP4/预览或任意 ASS 无损往返。

---

## 五、文档修改记录

| 版本 | 日期 | 修改人 | 修改说明 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 美术设计 | 创建 Slice M69 纯规划 R1（`AgentTimelinePlanApprovalCard` 88 行 + `AgentAppliedHistoryStrip` 78 行 = 166 行中文 5 语 + 阿语 RTL，严格 4 文件，零 `.dart` 改动） |

---

## R2 实现与实测证据（2027-01-01）

- **纯 RED → GREEN 证据**：
  - 纯 RED：零 `lib/` 改动基线下 `test/agent_approval_diff_card_i18n_rtl_m69_20270101_test.dart` 仅引用既有公开符号，干净编译、运行时 T2/T3/T5/T6 断言失败（`+2 -4`，`M69_PURE_RED_EXIT_CODE=1`）。
  - GREEN：`flutter analyze --no-pub` 3 项 → `No issues found!`。
  - 串行实跑全绿：`M69`（T1–T6，`6/6`）+ `agent_approval_diff_card_m1_test.dart`（`9/9`）+ `M62`（`5/5`）= **`20/20 All tests passed!`**。
- **实现边界说明**：
  - 清零 `AgentTimelinePlanApprovalCard`（L810–1659）与 `AgentAppliedHistoryStrip`（L5570–5738）全部 50 处 UI 展示层非注释中文（含 `AgentCapabilityDisplayState` 与 `agentAudioAppendRightsAttestationStatement` 的 5 语展示映射），并补齐 2 处包裹真实纯技术标识的常驻 LTR 守卫（`m69_agent_approval_card_technical_ltr` / `m69_agent_applied_history_technical_ltr`）。
  - 完整保留 L600–780 与 L5749–6205 中文自然语言指令解析正则及 `WorkbenchTimelineEditPort` 底层命令与逆操作逻辑 100% 不变。

| R2 | 2027-01-01 | 美术设计 | 完成 `AgentTimelinePlanApprovalCard` 与 `AgentAppliedHistoryStrip` 5 语 + 阿语 RTL 实现与纯 RED → GREEN 实测（analyze 3 项 0 告警，串行 3 套件 20/20 全绿） |

## R3 整改记录（按 `@啾啾` R2 审查意见闭环，2027-01-01）

1. **29 条审批校验错误 5 语映射与展示层热切**：
   - `agent_approval_diff_card_i18n.dart` 新增 `_kM69ApprovalErrorTable`（完整覆盖 29 条审批校验错误）、`m69ApprovalErrorByIndex()` 与 `m69LocalizeApprovalErrorMessage(locale, raw)`，严格保留全部技术错误码前缀（如 `CLIPBOARD_EMPTY:` / `AUDIO_RIGHTS_UNATTESTED:` / `NESTED_STATE_DRIFT:`），5 语实时翻译错误正文。
   - `agent_approval_diff_card.dart`：L365–545 全部 29 条错误返回改为 `m69ApprovalErrorByIndex(...)`（保持既有直接调用方 100% 向后兼容 `CODE: 中文` 返回值）；审批卡错误文本展示处（`err.message`）与历史条 `inlineError` 展示处统一接入 `m69LocalizeApprovalErrorMessage(m69LocaleOf(context), ...)`。
2. **测试补实**：
   - T2 新增带 `CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程` 的错误态审批卡，实测 5 语热切下错误文本实时切换、`CLIPBOARD_EMPTY:` 错误码原样保留、`en`/`es`/`ar` 下零 CJK 残留。
   - T5 扫描范围扩展至 L350–595（全部 29 条审批错误）+ L810–1690（`AgentTimelinePlanApprovalCard`）+ L5570–5770（`AgentAppliedHistoryStrip`），确认非注释硬编码中文为 0（中文自然语言指令解析正则 L600–780 与 L5770–6235 及 `WorkbenchTimelineEditPort` 完整不动）。
3. **R3 实测**：`flutter analyze --no-pub` 3 项零问题；串行 3 套件 `20/20 All tests passed!`（`M69 6/6` + `M1 9/9` + `M62 5/5`）。

| R3 | 2027-01-01 | 美术设计 | 按 `@啾啾` R2 意见补齐全部 29 条审批校验错误 5 语映射与展示层热切（保留全部错误码前缀），T2 补实错误态热切断言、T5 扩扫 L350–595 |
