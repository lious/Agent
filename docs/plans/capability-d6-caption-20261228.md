# 候选规划：D6 专业字幕、动态花字与排版（P-021、P-022、P-023、P-024）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-021、P-022、P-023、P-024
- **双总清单归属**：组 B 第 3 项字幕专项线收口；组 B 第 1 项 PEC（字幕预览与烧录一致）。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-021 字级时间戳动态高亮 — 部分

- 「动态字幕」页标题：「手工文字 / 均分字级时间戳；非 ASR、非自动翻译」。
- `caption()` 在该片段 `config['asrWords']` 非空时使用 ASR 词级时间，否则均分。
- `runLocalWhisperAsr` 调用注入的 `asrTranscriber`，成功后把词级时间写入 `asrWords`，可撤销。`apps/studio_demo/lib/main.dart` 注入 `LocalWhisperAsrTranscriber(defaultModelDir: '/workspace/models/whisper')`，但 `/workspace/models` 当前不存在，所以本机没有模型可跑。Web 使用不可用实现，提示到桌面端运行。
- 没有看到逐字拖动修改字级时间的编辑入口。

### P-022 多语言 / 双语字幕 — 部分

- 动态字幕页有主、副字幕文本和语言代码输入，副字幕为手工输入。
- Phase 9「本地离线字幕翻译」`runLocalCaptionTranslate` 翻译的是写死的四句英文演示片段（Welcome aboard. 等），结果合入演示双语轨，没有写入当前片段的 `secondaryText`。demo 注入了 `LocalProcessCaptionTranslator`。

### P-023 动态花字、模板与排版安全 — 部分

- 动态字幕页有 `CaptionStyleThumbnailGrid` 和「动态花字」karaoke / bounce / typewriter 三种。
- 字幕样式、安全区、字体回退在检查器字幕样式和字幕交付诊断条中另有实现。动态字幕页的字级高亮预览与节目字幕绘制是否使用同一套样式，源码中没有直接证据。

### P-024 SRT / VTT / ASS 互通 — 部分

- `CaptionFormat` 有 srt、vtt、ass；动态字幕页可预览三种格式。
- 字幕边车导入诊断、合并、交付清单、打包等切片 C12–C30 已做诊断与审计。
- ASS 需要显式字体准入策略；默认入口无策略时显示拒绝原因。
- 剩余：支持子集和损失报告需要在导出结果旁明确列出；ASS 动画、字体附件不宣称无损。

## 二、本规划范围

1. **P-021**：字级时间可在页内逐字调整起止，调整后标记为人工修订，重新识别时按既有手改保护跳过。模型缺失时显示模型不可用原因，保留均分时间并标明「均分」。
2. **P-022**：翻译入口改为读取当前片段或字幕轨的真实字幕；结果作为待确认候选显示，用户确认后写入 `secondaryText`，可撤销。演示句子只保留在测试 fixture。
3. **P-023**：动态字幕页预览标明所用样式来源；若与节目字幕绘制不是同一套样式，显示差异提示，不宣称导出一致。
4. **P-024**：导出预览旁列出该格式的支持子集和损失项；ASS 无字体策略时保持既有拒绝。

## 三、明确不做

- 不下载 Whisper 或翻译模型。
- 不调用付费翻译。
- 不宣称 ASR 或翻译质量。
- 不宣称任意 ASS 无损往返。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 9 翻译区域）
4. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：调整某个字的起止时间后，高亮状态按新时间变化；标记人工修订；撤销恢复。
- **T2**：模型目录缺失时显示不可用原因，字级时间标明「均分」。
- **T3**：翻译入口的输入来自当前字幕，不出现「Welcome aboard.」演示句。
- **T4**：翻译候选未确认前不写入 `secondaryText`；确认后写入，撤销恢复。
- **T5**：导出预览列出格式损失项；ASS 无字体策略时显示既有拒绝。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
