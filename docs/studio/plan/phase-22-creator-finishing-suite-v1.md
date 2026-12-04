# Phase 22 · 创作者成片收口套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `f828363c80f7b7429ef9bea4d91c789093b03758`（Phase 21 / ADR 0476）

## 1. 为什么是现在

Phase 15–21 已补齐侧链闪避、品牌套件、章节点、响度合规、静音跳切、人声修复、B 卷插镜、客户审片与工作台总装。海外创作者在「粗剪之后、导出之前」仍缺四块高频收口能力，且互不重叠、均可在云端 Linux 用单元测试加真实 FFmpeg 验收：

1. 跳切后的房间声/环境声空洞
2. 口播里的口头禅与填充词
3. 社交平台需要的字级高亮花字烧录（开字幕，不是只导出 SRT）
4. 绿幕/蓝幕色键与溢色处理（有别于已有人像 matting）

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 四个增量与工作台总装

父助手保留 ADR 编号 **0477–0481**，实现克隆不得占用 ADR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 |
| --- | --- | --- | --- | --- |
| 22.01 | 房间声/环境声填补规划器 | `packages/studio_audio_dsp/lib/src/room_tone/` | 0477 | 包测 + FFmpeg E2E |
| 22.02 | 口头禅/填充词切除规划器 | `packages/studio_nle_ops/lib/src/filler_cut/` | 0478 | 包测 + FFmpeg E2E |
| 22.03 | 字级高亮社交花字烧录规划器 | `packages/studio_motion_fx/lib/src/caption_burnin/` | 0479 | 包测 + FFmpeg E2E |
| 22.04 | 色键抠像与溢色抑制规划器 | `packages/studio_motion_fx/lib/src/chroma_key/` | 0480 | 包测 + FFmpeg E2E |
| 22.05 | Phase 22 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0481 | 导向套件 251+、Web 16/16、护栏 44/44、双端 debug 构建 |

### 22.01 房间声填补（ADR 0477）

- 输入：时间线缺口或将要 ripple 删除的区间、可选房间声采样窗、交叉淡化时长。
- 行为：从邻近低能量、非对白、非音乐床的取样窗提取房间声；长度不足时做循环并在拼接处 crossfade；规划器输出确定性 FFmpeg `afade`/`acrossfade`/`aloop`（或等价）滤镜描述与取样区间。
- 预设至少：`dialogue_edit`（短缺口、短交叉淡化）、`interview_room`、`podcast_booth`、`outdoor_ambience`（只填环境，不把风噪当房间声）。
- 非目标：不改 `dialogue_cleanup/`、`loudness_conform/`、`silence_detect`、`ducking/`、`stems/` 源码；不在此做响度合规。
- 红线：`lib/` 零 `dart:io`，零 JS 不安全 int64 极大字面量。

### 22.02 口头禅/填充词切除（ADR 0478）

- 输入：已有字级字幕/词级时间戳列表（`WordLevelCaptionBinding` 同类数据即可，不要改 `text_based_edit.dart`）。无词级时间戳时必须返回明确错误码，**不得伪造 ASR**。
- 行为：按词表检测填充词并输出可 ripple 删除的区间清单（含前后 pad、最短保留、句首保护）；默认词表至少覆盖英语 `um`/`uh`/`er`/`ah`/`like`/`you know`/`sort of`/`kind of`/`i mean` 与中文「嗯」「啊」「那个」「就是说」。用户可追加词表。不得覆盖 `userEdited` / locked 字幕词。
- 预设至少：`podcast_tight`、`interview_safe`（更保守）、`presentation_clear`。
- 非目标：不替代 6.02 通用删字引擎，不修改 `silence_jump_cut/`；切除后的房间声填补由 22.01 负责，本增量只输出切点。
- 红线：同上；公开类型名避开已有 `RippleDeleteInterval` / `TextBasedEditEngine` 冲突。

### 22.03 字级高亮社交花字烧录（ADR 0479）

- 输入：词级 cue、目标画幅、安全区、样式预设。输出确定性 ASS（或等价滤镜描述）与烧录计划，供桌面 FFmpeg 烧进画面。
- 行为：当前词高亮、已读词与未读词分色；尊重 `platform_safe_zone` 已有约定（不要改其源码，引用或复述数值即可）。Web 安全规划器只产计划，不碰 `dart:io`。
- 预设至少：`tiktok_center`、`reels_bottom`、`youtube_open_caption`、`podcast_audiogram_lower`。
- 非目标：不替代 I-010 的 SRT/VTT/ASS 文件导出与样式引擎，不改 Phase 14 `src/review/`，不改 `titles/` 动能字幕源码。本路径是开字幕烧录，不是字幕文件导出。
- E2E：合成底图 + 词级 cue，抽帧核对高亮词位置与安全区，清理临时媒体。

### 22.04 色键抠像与溢色抑制（ADR 0480）

- 输入：幕布色（绿/蓝，允许自定义 RGB）、similarity/blend、边缘收缩、溢色抑制强度、替换背景（纯色或第二输入）。
- 行为：输出确定性 FFmpeg `chromakey`/`colorkey` + 溢色抑制链（如 `hue`/`colorchannelmixer`/`despill` 等价组合）与预览/导出计划。
- 预设至少：`studio_green`、`studio_blue`、`uneven_green`（更宽 similarity，更强边缘与 despill）、`hair_edge_safe`（更保守 blend，减少发丝切口）。
- 非目标：不修改 `lib/src/matting/**`、不假装替代 SAM/BiRefNet 人像蒙版；本路径只做色键。
- E2E：合成绿幕色块+前景，替换为纯色或第二画面，抽帧核对键控区域与溢色。

### 22.05 默认工作台总装（ADR 0481）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 混音 → 22.01 房间声填补
- 动效或时间线 → 22.02 填充词切除
- 字幕/标题既有区，若无则预制区 → 22.03 花字烧录
- 渲染队列或合成/遮罩既有区 → 22.04 色键

状态字段必须与 Phase 9–21 已有键隔离。导向工作台套件在 21.05 的 247 基础上至少 +4（期望 251+）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。

## 3. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。

## 4. 非本阶段目标

不在 Phase 22 重做已有能力：侧链闪避、Brand Kit、章节点导出、通用删字引擎、人像 matting、动能字幕、响度合规、静音跳切、人声修复链、客户审片批注。
