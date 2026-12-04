# Phase 23 · 交付包装与现场切换套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `edb3de7870ba198a0d540329e79e8a8c37eb59ad`（Phase 22 / ADR 0481）

## 1. 为什么是现在

Phase 15–22 已补齐响度、跳切、填充词、房间声、花字烧录、色键、客户审片、章节点导出与多机位同步/手动切换。海外创作者在「对白成片之后、平台交付之前」仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 配音/旁白与画面（或字幕窗）时值对齐
2. 按发言能量自动切多机位，而不是只做同步与手动切换
3. 从结构线索自动建议章节，再交给已有 `ChapterTimestampBuilder` 导出
4. 与 Brand Kit 绑定的片头板、姓名条与片尾卡，而不是再做一套动能字幕模板

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 四个增量与工作台总装

父助手保留 ADR 编号 **0482–0486**，实现克隆不得占用 ADR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 |
| --- | --- | --- | --- | --- |
| 23.01 | 配音/旁白时值对齐规划器 | `packages/studio_audio_dsp/lib/src/dub_conform/` | 0482 | 包测 + FFmpeg E2E |
| 23.02 | 发言能量多机位自动切换规划器 | `packages/studio_nle_ops/lib/src/multicam_auto_switch/` | 0483 | 包测 + FFmpeg E2E |
| 23.03 | 章节自动建议规划器 | `packages/studio_document/lib/src/chapter_suggest/` | 0484 | 包测 + 可选 FFmpeg/ffmetadata E2E |
| 23.04 | 片头板/姓名条/片尾卡交付包装 | `packages/studio_motion_fx/lib/src/delivery_bumpers/` | 0485 | 包测 + FFmpeg E2E |
| 23.05 | Phase 23 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0486 | 导向套件 255+、Web 16/16、护栏 44/44、双端 debug 构建 |

### 23.01 配音/旁白时值对齐（ADR 0482）

- 输入：画面或字幕窗目标时长、已测配音/旁白时长（或分段 cue 窗）、可选最大/最小速率。无词级时间戳时仍可按整段或已提供的 cue 窗对齐，**不得伪造 ASR**。
- 行为：输出确定性分段 `atempo`（FFmpeg 7.1.5 单级 `atempo` 仅 0.5–2.0，超范围须串联）或等价滤镜链与对齐计划。优先保句末落点；超限时给出明确警告码而不是静默裁切对白。
- 预设至少：`interview_vo`、`documentary_narration`、`drama_lip_sync_safe`（更窄速率，约 0.92–1.08）、`podcast_insert`。
- 非目标：不改 `loudness_conform/`、`room_tone/`、`dialogue_cleanup/`、`caption_translator` 或 `localization/` 源码；不做响度合规。
- 红线：`lib/` 零 `dart:io`，零 JS 不安全 int64 极大字面量。

### 23.02 发言能量多机位自动切换（ADR 0483）

- 输入：已同步的多路角度（时间线已对齐，或接受同步偏移）、每路短时能量/RMS 包络或等价特征、最小镜头时长、切换迟滞。
- 行为：按发言能量选择当前机位，输出切换点清单与可扁平化的镜头计划。公开类型必须避开既有 `MulticamSwitchPoint` / `MulticamAngleSwitcher` / `MulticamSwitchSession` 等名称冲突；可消费同类数据，但**不要修改** `lib/src/multicam/**` 或 `multicam_sync` 源码。低置信度或能量接近时保持当前机位。
- 预设至少：`talk_show`、`podcast_two_shot`、`panel_fast`（更短最小镜头）、`interview_locked_master`（画面可切，音频锁定主机位）。
- 非目标：不替代 19.01 同步器或 0427 手动切换会话；本路径只做自动切点规划。
- E2E：合成两路（或三路）色块角度并在不同时段放置明显能量，抽帧确认切换时刻与最小镜头约束。
- 红线：同上。

### 23.03 章节自动建议（ADR 0484）

- 输入：可选词级/句级字幕、长停顿列表、可选 highlight/hook 段、节目总时长。无结构线索时返回明确错误码，**不得伪造 ASR 或臆造章节标题**。
- 行为：输出 `TimelineChapterMarker` 兼容列表（新 DTO 亦可，字段能交给已有 `ChapterTimestampBuilder`），满足已有出版规则：第一章 `startMs == 0`、至少 3 章、最短时长遵循 `publishMinChapterDurationMs` 的既有数值（只引用，不改 `publish_metadata/` 源码）。标题只来自提供的线索（heading cue、highlight 标签）或中性占位（`Chapter 2`），不调用在线模型。
- 预设至少：`youtube_generic`、`podcast_episode`、`tutorial_sections`、`highlight_derived`。
- 非目标：不替代 18.04 章节导出与平台文案；本路径只建议标记。
- E2E（可选但建议）：把建议章节写成 ffmetadata 或等价章节并用 FFprobe/FFmpeg 回读核对起点。
- 红线：同上。

### 23.04 片头板/姓名条/片尾卡（ADR 0485）

- 输入：节目标题/版本/日期、可选讲者姓名与出场窗、Brand Kit 颜色与字体族（以纯数据传入，规划器保持 Web 安全）、目标画幅与安全区。
- 行为：输出片头板、讲者姓名条、片尾卡的定时包装计划与确定性 FFmpeg 叠加/ASS（或等价）滤镜描述。
- 预设至少：`youtube_standard`（约 3s 片头、4s 片尾）、`tiktok_short`（更短）、`podcast_video`（姓名条跟随出场窗）、`broadcast_slate`（更正式的场记信息）。
- 非目标：不修改 `titles/`、`caption_burnin/`、`data_graphics/`、`thumbnail/`，也不改 `studio_prefab_assets` 的 `TitleCardTemplate`；本路径是交付包装规划，不取代动能字幕或数据信息图。
- E2E：合成底图，抽帧核对片头/姓名条/片尾出现时段、安全区与品牌色。
- 红线：同上。

### 23.05 默认工作台总装（ADR 0486）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 混音 → 23.01 配音时值对齐
- 动效或多机位既有区 → 23.02 自动切换
- 预制或发布/元数据既有区 → 23.03 章节建议
- 动态字幕或标题既有区 → 23.04 交付包装

状态字段必须与 Phase 9–22 已有键隔离。导向工作台套件在 22.05 的 251 基础上至少 +4（期望 255+）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。

## 3. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。

## 4. 非本阶段目标

不在 Phase 23 重做已有能力：多机位同步、手动角度切换会话、章节点导出、Brand Kit、动能字幕、标题卡模板、数据信息图、花字烧录、响度合规、房间声填补、填充词切除、色键或人像 matting。
