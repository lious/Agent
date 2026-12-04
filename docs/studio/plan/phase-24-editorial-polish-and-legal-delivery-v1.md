# Phase 24 · 精修转场与合法交付套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `c24479b44b34269e14f2a8a5f57e91dee13e31f2`（Phase 23 / ADR 0486）

## 1. 为什么是现在

Phase 15–23 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位同步与自动切换。海外创作者在「镜头已经切开、准备导出」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的精修能力：

1. 按对白起始自动给出 J 切 / L 切句柄（已有 `SplitEditJLCutOp` 只负责应用，还缺规划器）
2. 面向镜头接缝的编辑向 FFmpeg `xfade` 转场包（不同于 Phase 15 的 3D 转场着色器统一变量）
3. 播出/平台合法范围（studio swing、超白超黑、越界饱和）合法化，而不是只做示波器分析
4. 在编辑切点做短时音频交叉淡化，消除咔嗒声，而不是用房间声去填空隙

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 四个增量与工作台总装

父助手保留 ADR 编号 **0487–0491**，实现克隆不得占用 ADR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 |
| --- | --- | --- | --- | --- |
| 24.01 | 对白驱动 J/L 切句柄规划器 | `packages/studio_nle_ops/lib/src/split_edit_handles/` | 0487 | 包测 + FFmpeg E2E |
| 24.02 | 编辑向转场包规划器 | `packages/studio_motion_fx/lib/src/edit_transitions/` | 0488 | 包测 + FFmpeg E2E |
| 24.03 | 播出合法范围合法化规划器 | `packages/studio_color_hdr/lib/src/broadcast_legalize/` | 0489 | 包测 + FFmpeg E2E |
| 24.04 | 编辑切点音频交叉淡化规划器 | `packages/studio_audio_dsp/lib/src/edit_join_smooth/` | 0490 | 包测 + FFmpeg E2E |
| 24.05 | Phase 24 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0491 | 导向套件 259+、Web 16/16、护栏 44/44、双端 debug 构建 |

### 24.01 对白驱动 J/L 切句柄（ADR 0487）

- 输入：已对齐的画面切点列表、可选对白能量/词级起始（没有词级时间戳时仍可按已提供的切点与预设句柄工作，**不得伪造 ASR**）、最大音频提前/延后、最短画面句柄。
- 行为：为每个切点规划 J 切（声音先入）或 L 切（声音后收）的音频句柄，输出确定性句柄计划；可生成能交给既有 `SplitEditJLCutOp` 的载荷，但**公开类型不得再声明** `SplitEditJLCutOp` / `NleOp` 子类，也不得修改 `ops.dart`、`editorial_apply.dart`、`silence_jump_cut/`、`filler_cut/`、`broll_insert/`、`multicam_auto_switch/` 源码。句柄超限或切点过近时给出明确警告码，而不是叠出负时长。
- 预设至少：`interview_natural`（约 8–12 帧音频提前）、`documentary_overlap`（更长重叠）、`podcast_tight_handles`（更短）、`trailer_punch`（切点前后非对称、偏短）。
- 非目标：不替代已有手动 J/L 切操作的应用路径；本路径只做句柄规划。
- E2E：合成两段色块画面与两段不同频率的音调，在切点做 J 切再做 L 切，抽帧/探针核对画面切点不变、音频句柄提前或延后的毫秒误差。
- 红线：`lib/` 零 `dart:io`，零 JS 不安全 int64 极大字面量。

### 24.02 编辑向转场包（ADR 0488）

- 输入：两段（或多段）镜头的入出点、转场时长、目标画幅与帧率、转场种类。
- 行为：输出确定性 FFmpeg `xfade`（画面）与配套 `acrossfade`（音频，可按预设关闭）滤镜图。转场名必须对照本机 FFmpeg 7.1.5 帮助核实，不得编造不存在的滤镜。
- 预设至少：`youtube_dissolve`（叠化）、`film_dip_black`（淡入淡出黑场）、`social_whip_cut`（极短擦除或滑动）、`podcast_soft_fade`（较短柔和淡化）。
- 非目标：**不要修改** `camera/`、`TransitionShaderSpec`、`titles/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`data_graphics/`、`thumbnail/`。本路径是镜头接缝上的编辑向 `xfade` 规划，不替代 Phase 15 的 3D 转场着色器统一变量。
- E2E：合成两段纯色镜头，在接缝抽帧核对转场窗口、中点混合、时长误差与输出画幅。
- 红线：同上。

### 24.03 播出合法范围合法化（ADR 0489）

- 输入：源画幅与像素范围（full / limited）、色彩空间（至少 Rec.709 SDR）、可选示波器摘要、目标交付范围。
- 行为：把超白、超黑与越界饱和压回目标合法范围，输出确定性 FFmpeg 滤镜链。滤镜必须对照本机 FFmpeg 7.1.5 帮助选择（例如已核实的 `colorlevels` / `eq` / `limiter` / `scale` 的 `in_range`/`out_range` 等），不得编造滤镜名。中性灰应尽量保持；无法安全压回时给出警告码而不是静默裁掉整个画面。可消费既有 scopes 报告，但**不要修改** `scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart` 源码。
- 预设至少：`broadcast_legal`（studio range / 合法广播）、`rec709_safe`（Rec.709 安全封顶）、`youtube_limited`（按 limited 交付）、`web_full_range_audit`（保留 full range，但报告非法样本，必要时只做软肩）。
- 非目标：不替代示波器分析、镜头 Look 迁移、LUT 或 HDR 色调映射。
- E2E：合成含超白/超黑/过饱和色条的测试图，合法化后测量合法范围内像素比例，并确认中灰附近不被明显抬升或压暗。
- 红线：同上。

### 24.04 编辑切点音频交叉淡化（ADR 0490）

- 输入：已对齐的编辑切点（或两段待拼接的 PCM 窗）、交叉时长、淡化曲线（至少 equal-power 与 linear）。
- 行为：在切点输出确定性短时 `afade`/`acrossfade`（或等价、且已用 FFmpeg 7.1.5 帮助核对的）拼接计划，消除硬切咔嗒，同时保持切点两侧内容可辨。交叉时长过长、切点距素材边界不足时给出警告并缩短，而不是叠出负时长或静默补房间声。
- 预设至少：`jump_cut_soft`（约 8–12 ms）、`interview_gap`（约 20–40 ms）、`music_edit`（约 50–80 ms）、`hard_cut_report`（0 ms，只报告接缝峰值，不做淡化）。
- 非目标：**不要修改** `room_tone/`、`ducking/`、`dialogue_cleanup/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`。本路径不填补静音空隙，只平滑编辑接缝。
- E2E：把两段不同频率（或同一床上的硬切）接到一起，确认时长误差、接缝处咔嗒/峰值下降，以及 `hard_cut_report` 不做淡化。
- 红线：同上。

### 24.05 默认工作台总装（ADR 0491）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 混音 → 24.04 编辑切点交叉淡化
- 动效 → 24.02 编辑向转场
- 时间线既有修剪区；若无独立修剪区则与动效分区并列并写入 ADR → 24.01 J/L 切句柄
- 渲染队列 / 导出交付 → 24.03 播出合法化

状态字段必须与 Phase 9–23 已有键隔离（含 `dubConform*`、`speakerEnergy*`、`chapterSuggest*`、`deliveryBumper*`、`roomTone*`、`fillerCut*`、`captionBurnin*`、`chromaKey*` 等）。导向工作台套件在 23.05 的 255 基础上至少 +4（期望 259+）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。

## 3. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。

## 4. 非本阶段目标

不在 Phase 24 重做已有能力：手动 `SplitEditJLCutOp` 应用路径、Phase 15 的 3D 转场着色器、示波器分析、Look 迁移、LUT、色调映射、房间声填补、侧链闪避、对白清理（含去爆破音/齿音）、响度合规、配音对齐、跳切、填充词切除、色键、花字烧录、片头/姓名条/片尾卡、章节建议或多机位同步/自动切换。
