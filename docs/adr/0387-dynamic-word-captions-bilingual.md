# ADR 0387 — 字级动态字幕与双语排版引擎

- 状态：Accepted（Increment 5.04，Phase 5E 引擎切片）
- 来源：`18b3466d224730077ecbfec7ab28c97a00abea2f`；唯一父提交 `82a9994f94091748ac29e522fb623f150224a454`。
- 集成位置：Increment 5.03 / ADR 0386 之后；冻结源克隆仅只读核验，不作任何修改。

## 决策

隔离重放 3 个纯 Dart 字幕库、公开导出及新增测试，保留原 CaptionFormats 子集契约和冻结测试不变。

1. `dynamic_captions.dart`：TimedWord / WordTimedCaption 与播放头求值器，活动词的缩放、描边、背景板样式及 sRGB WCAG 对比度校验（4.5:1）。这是给定色对的数值检查，不是任意视频背景都达标的保证。
2. `bilingual_subtitles.dart`：双语 cue/track、安全区内上下堆叠布局计算，显式/自动 LTR/RTL 与 Unicode bidi isolates。计算结果仍需前端文本渲染器和字体排版接线，不宣称完整 Unicode shaping 实现。
3. `dynamic_caption_formats.dart`：SRT/VTT/ASS 双语扩展互通，ASS `\k` / `\kf` 字级时间信息及无词级数据时的 `CAPTION_KARAOKE_FALLBACK`。SRT/VTT 通常退回句级文本，不虚构其原生支持完整逐字样式；未承诺任意 ASS 脚本的无损互通。

## 与规划及产品边界的关系

本次是 Phase 5E 的提前字幕引擎切片，不代表原规划 Phase 5B 结构编辑或完整 Phase 5E UI/导出体验已完成。实际增量使用 5.04，ADR 保留此顺序说明，冻结路线与 I/V/XD 台账均不改写。没有添加 ASR/翻译模型、字体授权资产、真实媒体烧录或默认工作台逐字渲染接线；真机字体/平台渲染和商业授权边界继续保留。

## 父级联合验证

在目标仓库合并后执行（Flutter 工具链 `/workspace/toolchains/flutter/bin`）：

| 验证 | 实际结果 |
| --- | --- |
| `dart analyze packages/studio_audio_dsp packages/studio_document` | 0 issues |
| `flutter analyze packages/studio_media_cache packages/studio_editor_ui apps/studio_demo apps/studio_web` | 0 issues |
| `dart test packages/studio_audio_dsp` | 54/54 通过；5.03 单独验证也为 54/54 |
| `dart test packages/studio_document` | 577/577 通过 |
| 历史 Python 护栏，10 个模块 | 43/43 通过 |
| studio_web: `flutter build web --debug --output /tmp/studio-web-build-5.04` | exit 0（包含 Wasm dry run；不等于 Wasm 运行时验收） |
| studio_demo: `flutter build linux --debug` | exit 0；产物不入库 |

Python 模块为：test_pro_nle_5a_proxy_relink、test_pro_nle_5a_media_cache、test_pro_nle_capability_alignment、test_s1_live_preview_and_pro_timeline、test_s10_cast_scenes_nle_persistence、test_prefab_character_scenes、test_s10_prefab_library_shell_wiring、test_prefab_asset_expansion、test_packable_prefab_asset_library、test_s10_creation_hub_desktop_interaction（均位于 tools.tests）。

## 红线与来源完整性

- 两个源分支干净、HEAD/唯一父提交/作者均与指定值一致；重放不改源克隆。
- 音频整个包及字幕新库均无 `dart:io` 导入；无 build/模型权重/既有冻结测试变更。
- LICENSE.core SHA-256：`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`。
- studio_store.dart SHA-256：`ef14a0b4b2310d7f04ffaa17e384a73696cb1d769d717f51c3ba66b8ed912367`；SQLite 最大 userVersion 保持 9。
- task-status.json SHA-256：`5a3caccd508f1784e097fe20744fcfc28e5cd01a7d5a20294a3433bfb93ae545`；87 项 0/62/12/13。
- multidevice-status.json SHA-256：`7245d9b5431cd5041369bd91df581cae11235bead8f4639df9b5ff85dd75dd13`；XD 0/8/1/1。
- 作者/提交者统一为 `Grok Bot <grok-bot@example.invalid>`；不 amend、不 force-push、不合 main。
