# 候选规划：D6 专业字幕、动态花字与排版（P-021、P-022、P-023、P-024，R4）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R3 复审中字幕导出、跨端、美术设计不通过，现修订为 **R4（待 4/4 复审）**。R3 已被 R4 取代。
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-021、P-022、P-023、P-024
- **双总清单归属**：组 B 第 3 项字幕专项线收口；组 B 第 1 项 PEC（`captionBurnExecutionWired` 仍为 `false`，烧录未接通，本稿不算作字幕烧录收口，也不宣称预览与烧录一致）。

## 一、现状（对照 `6c25c604` 源码）

### P-021 字级时间戳动态高亮 — 部分

- 「动态字幕」页标题：「手工文字 / 均分字级时间戳；非 ASR、非自动翻译」。
- `caption()` 在该片段 `config['asrWords']` 非空时使用 ASR 词级时间，否则均分。
- `runLocalWhisperAsr`（`professional_workbench_controller.dart:2763` 起）调用注入的 `asrTranscriber`，**成功后直接覆盖 `primaryText` 和 `asrWords`，现有代码没有字级人工修订保护**。
- `apps/studio_demo/lib/main.dart` 注入 `LocalWhisperAsrTranscriber(defaultModelDir: '/workspace/models/whisper')`，但 `/workspace/models` 不存在；Web（`apps/studio_web/lib/main.dart:156`）注入 `UnavailableLocalAsrTranscriber`。
- 没有逐字编辑起止时间的入口。

### P-022 多语言 / 双语字幕 — 部分

- 动态字幕页有主、副字幕文本和语言代码输入，副字幕为手工输入。
- Phase 9「本地离线字幕翻译」`runLocalCaptionTranslate` 翻译写死的四句英文演示片段（`Welcome aboard.` 等），不写入当前片段的 `secondaryText`。Web（`apps/studio_web/lib/main.dart:163`）注入 `UnavailableLocalCaptionTranslator`。

### P-023 动态花字、模板与排版安全 — 部分

- 动态字幕页有 `CaptionStyleThumbnailGrid` 和「动态花字」karaoke / bounce / typewriter 三种。
- **烧录边界（源码核实）**：`workbench_session.dart:1611` 的 `captionBurnExecutionWired = false`，`export_rail_taskbar.dart:433` 按此标记拒绝烧录执行。字幕烧录尚未接通，动态字幕页预览与节目烧录的一致性未成立。

### P-024 SRT / VTT / ASS 互通 — 部分

- `CaptionFormat` 有 srt、vtt、ass；动态字幕页可预览三种格式；ASS 需要显式字体准入策略。支持子集与损失清单尚未在导出预览旁明确列出。

## 二、本规划范围

1. **P-021 逐字起止编辑与人工修订保护（在本稿明确定义）**：
   - **操作方式（已定）**：在动态字幕页内提供**逐字起止时间数值输入（毫秒或秒，精确到毫秒）作为必须提供的操作方式**；页内时间条拖动可作为可选补充，不作为唯一入口。每次提交或失焦合成一步撤销。
   - **字级起止校验规则（已定）**：
     - 必须满足 `start < end`（严格小于，禁止零长或倒置）；
     - 不允许超出所属字幕片段区间 `[clipStart, clipEnd]`（以片段相对时间计即 `[0, clipDuration]`）；
     - 相邻字不允许重叠（须满足 `word[i].end <= word[i+1].start`，即调整某字起止越过相邻字边界时视为非法）；
     - 任何非法输入（非数字、空值、`start >= end`、越出片段区间、与相邻字重叠）**一律拒绝并保留原值**，在页内显示具体拒绝原因，不静默夹取或覆盖相邻字。
   - **字级人工修订存储位置与重新识别跳过规则（在本稿定义）**：
     - 在片段配置 `professionalData['clips'][clipId]['asrWords']` 的每个词条对象上新增布尔字段 `manualEdited: bool`（缺省为 `false`，保持旧工程兼容）；当用户通过逐字编辑修改某字的 `start` 或 `end` 时，将该词条写入 `manualEdited: true` 并保留原文本与修订后的时间。
     - 再次执行 `runLocalWhisperAsr` 时，**不再无条件整数组覆盖 `asrWords`**：对新识别结果按词序/文本对齐检查；若旧词条标记了 `manualEdited == true` 且文本匹配，则**保留该词条的人工起止时间与 `manualEdited: true` 标记**（跳过 ASR 新时间覆盖）；若文本整体变更导致无法对齐，则在动态字幕页内显示「存在人工修订词条」，并提供页内按钮「覆盖」和「保留原词级时间」。这是页内操作，不新增弹窗。未选择前不覆盖。
   - **主字幕文字的人工修订保护（R3 补）**：
     - 在片段配置上新增布尔字段 `manualPrimaryEdited`（缺省为 `false`）。用户在动态字幕页改过 `primaryText` 时，写入 `manualPrimaryEdited: true`。
     - 再次执行 `runLocalWhisperAsr` 时：若 `manualPrimaryEdited == true`，保留原 `primaryText`，不写入新识别文本；若为 `false`，用新识别文本更新 `primaryText`。
     - 覆盖已标记 `primaryText` 的页内入口（R4 补）：当 `manualPrimaryEdited == true`，且本次重新识别得到了与当前 `primaryText` 不同的新文本时，在动态字幕页、主字幕文字输入框下方显示页内按钮「覆盖主字幕文字」。点击后，才把本次识别文本写入 `primaryText`，并把 `manualPrimaryEdited` 置回 `false`。未点击前，`primaryText` 保持人工改过的原文。这是页内按钮，不新增弹窗。
     - 该按钮与词级时间的页内按钮「覆盖」「保留原词级时间」分开。词级「覆盖」只决定无法对齐的人工词条是否改用新的词级时间，不改 `primaryText`，也不改 `manualPrimaryEdited`。「覆盖主字幕文字」只改主字幕文字，不改词级时间。两者可以同时出现，互不代替。
   - 模型缺失时显示模型不可用原因，保留均分时间并标明「均分」。
2. **P-022 真实字幕翻译与不可用降级**：
   - 翻译入口改为读取当前片段或字幕轨的真实主字幕文本；结果作为页内待确认候选显示，用户确认后写入 `secondaryText`，可撤销。演示句子只保留在测试 fixture。
   - **翻译器不可用时**（如 Web 端 `UnavailableLocalCaptionTranslator` 或本地无可用翻译进程），显示明确不可用原因，**保留已有手工副字幕 `secondaryText` 不被清空或覆盖**，手工副字幕输入框继续可用。
3. **P-023 样式来源与烧录诚实边界**：
   - 动态字幕页预览标明所用样式来源；若与节目字幕绘制不是同一套样式，显示差异提示。
   - 明确记录并保持 `captionBurnExecutionWired = false`：本规划**不接通**字幕烧录，**不把本稿算作字幕烧录或 PEC 收口**，也不宣称动态字幕预览与导出烧录一致。
4. **P-024 格式损失清单**：导出预览旁按所选格式（SRT / VTT / ASS）明确列出支持子集与损失项；ASS 无显式字体准入策略时保持既有拒绝。

## 三、平台差异（按端分别列明）

| 平台 | ASR / 翻译能力 | 逐字编辑与手工双语入口表现 |
| --- | --- | --- |
| 原生 demo（云端 Linux 实测；macOS / Windows 共用端口） | 注入 `LocalWhisperAsrTranscriber` 与 `LocalProcessCaptionTranslator`；当 `/workspace/models/whisper` 或翻译进程缺失时诚实提示不可用。 | 逐字数值输入编辑、人工修订保护、手工主/副字幕编辑与 SRT/VTT/ASS 预览均可用。仅云端 Linux 验证，不写成 macOS / Windows 真机通过。 |
| Web（`apps/studio_web`） | 注入 `UnavailableLocalAsrTranscriber` 与 `UnavailableLocalCaptionTranslator`，ASR 与离线翻译按钮禁用并显示平台不支持原因。 | **逐字起止数值编辑、手工主/副字幕输入、人工修订标记、格式预览与损失清单均完全可用**；点击翻译时提示不可用并保留手工副字幕。 |
| iOS / Android（移动端） | 未注入本地 Whisper / 翻译进程，同不可用提示。 | 紧凑布局下逐字数值输入框热区 ≥48×48dp、零溢出；Widget 尺寸测试不写成真机通过。 |

## 四、明确不做

- 不接通字幕烧录（`captionBurnExecutionWired` 保持 `false`），不宣称预览与烧录一致。
- 不下载 Whisper 或翻译模型，不调用付费翻译。
- 不宣称 ASR、翻译质量或任意 ASS 无损往返。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 9 翻译区域）
4. 新增定向测试；本规划文档。

**重叠文件先后顺序**：
- `professional_workbench_panels.dart`、`professional_workbench_controller.dart`：在 **色轮 R4 → D4-r2 → D2-r2 → D3-r2 → D5-r2** 之后修改（第 6 顺位）。
- `phase6_workbench_panels.dart`：在 **D2-r2 → D3-r2 → D5-r2** 之后、**D7-r2** 之前修改（第 4 顺位）。

## 六、测试矩阵

- **T1**：通过数值输入修改某字 `start`/`end` 后，高亮按新时间变化并写入 `manualEdited: true`，撤销恢复；`start >= end`、超出字幕区间、与相邻字重叠、非数字输入均拒绝并保留原值。
- **T2**：重新运行 `runLocalWhisperAsr` 时，已标记 `manualEdited: true` 且文本匹配的词条保留人工起止时间，不被覆盖；模型缺失时显示不可用原因并标明「均分」。
- **T6**：已标记 `manualPrimaryEdited == true` 时，重新运行 `runLocalWhisperAsr` 不改 `primaryText`。只有用户点击动态字幕页内单独的「覆盖主字幕文字」后，`primaryText` 才更新为本次识别文本。点击词级时间的「覆盖」不改 `primaryText`。
- **T3**：翻译入口读取当前字幕，不出现「Welcome aboard.」演示句；未确认前不写入 `secondaryText`，确认后写入且可撤销。
- **T4**：Web 端或翻译器不可用时，显示不可用原因，已有手工副字幕完整保留，逐字数值编辑仍可用。
- **T5**：导出预览旁列出格式损失项；ASS 无字体策略时保持既有拒绝；测试断言 `captionBurnExecutionWired` 仍为 `false`。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、字幕烧录一致、HDR 实屏、硬件编解码或六端验收通过。
