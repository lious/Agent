# Phase 25 · 社媒适配与素材修复套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `f8f43d68477ba964b1df9525446e68a0fb65feeb`（Phase 24 / ADR 0491）

## 1. 为什么是现在

Phase 15–24 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化与切点交叉淡化。工作台里已有社媒预设、安全区、自动 reframing 窗口与交付矩阵/预检，也有 Master QC 分析，但海外创作者在「把横屏成片交到 Shorts / 信息流，并把素材里的闪烁、咔嗒和需遮盖区域处理掉」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 把已有画幅/安全区/reframe 窗口真正渲染成 letterbox、pillarbox、居中裁切或模糊铺底的 FFmpeg 滤镜图（现有 `auto_reframe` / `social_delivery_preset` / `batch_delivery_matrix` / `delivery_preflight` 做规划与预检，不产出渲染图）
2. 按调用方提供的矩形与时间窗做隐私模糊/马赛克（合法交付的施加路径），而不是发明人脸或车牌检测，也不是只做 Master QC 报告
3. 消除访谈灯光或延时摄影中的帧间亮度闪烁（`deflicker`），而不是做合法范围或 Look 迁移
4. 去掉对白/现场声里的脉冲咔嗒与爆裂，而不是编辑切点交叉淡化或对白去齿音/去爆破音

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 四个增量与工作台总装

父助手保留 ADR 编号 **0492–0496**，实现克隆不得占用 ADR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 |
| --- | --- | --- | --- | --- |
| 25.01 | 社媒画幅适配渲染规划器 | `packages/studio_motion_fx/lib/src/social_fit/` | 0492 | 包测 + FFmpeg E2E |
| 25.02 | 隐私模糊/马赛克规划器 | `packages/studio_interchange/lib/src/privacy_blur/` | 0493 | 包测 + FFmpeg E2E |
| 25.03 | 帧间闪烁修复规划器 | `packages/studio_color_hdr/lib/src/deflicker/` | 0494 | 包测 + FFmpeg E2E |
| 25.04 | 脉冲去咔嗒规划器 | `packages/studio_audio_dsp/lib/src/declick/` | 0495 | 包测 + FFmpeg E2E |
| 25.05 | Phase 25 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0496 | 导向套件 263+、Web 16/16、护栏 44/44、双端 debug 构建 |

### 25.01 社媒画幅适配渲染（ADR 0492）

- 输入：源画幅与像素尺寸、目标画幅（至少 16:9 / 9:16 / 1:1 / 4:5）、适配模式、可选已有 reframe 窗（归一化矩形）。没有跟踪窗时按居中裁切或衬边工作，**不得伪造主体跟踪**。
- 行为：输出确定性 FFmpeg 滤镜图。滤镜必须对照本机 FFmpeg 7.1.5 帮助核实（例如已核实的 `scale` / `crop` / `pad` / `boxblur` 或 `avgblur`，模糊铺底常用 split + 放大模糊 + overlay）。不得编造滤镜名。目标尺寸必须精确；不得改变源时长。可消费既有 `AdmittedAspects` / 安全区类型，但**不要修改** `auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`edit_transitions/`、`chroma_key/`、`titles/`、`thumbnail/`、`stabilization/`、`studio_prefab_assets` 源码。barrel 保留既有顺序（含 `delivery_bumpers` 与 `edit_transitions`），仅追加 `export 'src/social_fit/social_fit.dart';`。
- 预设至少：`youtube_letterbox`（完整画面 + 衬边）、`shorts_blur_fill`（16:9→9:16 模糊铺底）、`feed_center_crop`（居中裁到 1:1 或 4:5）、`square_pad`（衬边到 1:1，不裁主体）。
- 非目标：不替代自动 reframing 窗口规划、交付矩阵笛卡尔展开或预检；本路径只生成适配渲染滤镜图。
- E2E：合成 16:9 色条（或左右不同纯色），分别输出 9:16 模糊铺底、16:9 衬边与 1:1 居中裁切，探针核对输出宽高、时长，以及衬边区/裁切区/模糊底的像素命中。
- 红线：`lib/` 零 `dart:io`，零 JS 不安全 int64 极大字面量。Dest 基线在 24.02 之后为 `studio_motion_fx` 303；以克隆上的现场计数为准。

### 25.02 隐私模糊/马赛克（ADR 0493）

- 输入：画幅、帧率、时长，以及调用方提供的隐私区列表（归一化或像素矩形 + 起止时间）。**不得发明人脸、车牌或其他检测结果**；没有区域时返回明确错误/警告（例如 `insufficientPrivacyRegions`），不得默默输出原片冒充已遮盖。
- 行为：为每个区域输出确定性 FFmpeg 图（例如已核实的 `crop` + `boxblur`/`avgblur` 或 `geq` 马赛克，再 `overlay`，并用 `enable` 限制时间窗）。区域越界时夹紧并警告，不得产生负尺寸。可与 Master QC 报告并列存在，但**不要修改** `master_qc/`、`deliverable_matrix/`、`export_budget/`、`render/`、`review/`、`roundtrip/`、`archive/`、`formats/` 源码。barrel 仅追加 `export 'src/privacy_blur/privacy_blur.dart';`。
- 预设至少：`boxblur_soft`、`boxblur_heavy`、`pixel_mosaic`、`solid_bar`（不透明色条，用于必须完全不可辨的区域）。
- 非目标：不替代 Master QC 分析、Brand Kit 合规审计或矢量蒙版跟踪；不声称自动识别人脸/车牌。
- E2E：合成含明显色块的测试片，对给定矩形施加模糊或色条，抽帧确认框内被遮盖、框外原像素保持，时窗外不受影响。
- 红线：同上。Dest 基线在本阶段开始时为 `studio_interchange` 193；以克隆上的现场计数为准。

### 25.03 帧间闪烁修复（ADR 0494）

- 输入：画幅、帧率、时长、可选逐帧亮度摘要；预设决定窗口与平滑模式。
- 行为：输出确定性 FFmpeg `deflicker`（或等价、且已用本机 7.1.5 帮助核对的）滤镜图。本机已核实 `deflicker` 支持 `size`/`s`（2–129，默认 5）与 `mode`/`m`（`am`/`gm`/`hm`/`qm`/`cm`/`pm`/`median`）。不要用合法化或 LUT 冒充去闪。闪烁过弱时可以 `report_only` 只报告、不滤镜。可消费既有 scopes 摘要，但**不要修改** `scopes/`、`broadcast_legalize/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/` 源码。barrel 仅追加 `export 'src/deflicker/deflicker.dart';`。
- 预设至少：`interview_lights`（较短窗口，算术或中值）、`timelapse_smooth`（更长窗口）、`archival_gentle`（更保守）、`report_only`（只度量闪烁，不改变像素）。
- 非目标：不替代播出合法化、Look 迁移、胶片光学外观或降噪（`hqdn3d`/`nlmeans` 不是本片）。
- E2E：合成亮度按帧明显交替（或按正弦调制）的色块，修复后测量帧间亮度方差下降，画面内容位置不变；`report_only` 不改变像素。
- 红线：同上。Dest 基线在 24.03 之后为 `studio_color_hdr` 204；以克隆上的现场计数为准。

### 25.04 脉冲去咔嗒（ADR 0495）

- 输入：采样率、声道、时长，以及可选已定位的脉冲点；没有脉冲点时仍可按预设窗口做全段去咔嗒，**不得伪造脉冲检测时间戳**。
- 行为：输出确定性 FFmpeg `adeclick`（本机 7.1.5 已核实：去脉冲噪声，`window`/`w` 等参数）滤镜图。不要把本路径做成编辑切点 `acrossfade`，也不要去齿音/去爆破音或做响度合规。可提供 `report_only`（只报告接缝/脉冲峰值，不滤）。**不要修改** `edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/` 源码。barrel 保留既有顺序，仅追加 `export 'src/declick/declick.dart';`。
- 预设至少：`dialogue_pops`（对白口声脉冲）、`jump_edit_ticks`（短窗，处理镜头内部嘀声，不是切点交叉淡化）、`vinyl_crackle`（更密的细碎脉冲）、`report_only`。
- 非目标：不替代 24.04 切点交叉淡化，不对白清理链，不填房间声，不做 `adeclip` 限幅修复（那是限制器/响度路径的邻接项）。
- E2E：在稳定正弦上叠加已知短脉冲，去咔嗒后脉冲峰值明显下降、音调频率保持；`report_only` 不改变 PCM。
- 红线：同上。Dest 基线在 24.04 之后为 `studio_audio_dsp` 334；以克隆上的现场计数为准。

### 25.05 默认工作台总装（ADR 0496）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效或导出交付既有区 → 25.01 社媒画幅适配
- 渲染队列 / 导出交付 → 25.02 隐私模糊（合法交付施加，不要挤占预制区）
- 调色既有区；若无独立调色区则与渲染队列分区并列并写入 ADR → 25.03 去闪烁
- 混音 → 25.04 去咔嗒

状态字段必须与 Phase 9–24 已有键隔离（含 `editJoinSmooth*`、`editTransition*`、`splitEditHandle*`、`broadcastLegalize*`、`dubConform*`、`speakerEnergy*`、`chapterSuggest*`、`deliveryBumper*`、`roomTone*`、`fillerCut*`、`captionBurnin*`、`chromaKey*` 等）。导向工作台套件在 24.05 的 259 基础上至少 +4（期望 263+），且必须在 `packages/studio_editor_ui` 目录下跑（仓库根目录会碰到既有 shader/预制资源解析失败）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。

## 3. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。
- 每个增量提供 `tools/local_render_ai/<name>_e2e.sh`，模式 `100755`。Author/Committer 仅用环境变量 `Grok Bot <grok-bot@example.invalid>`，不得修改 git config。克隆不得设置可推送的 upstream（push URL `DISABLED`）。

## 4. 非本阶段目标

不在 Phase 25 重做已有能力：自动 reframe 窗口规划、社媒预设/安全区几何、交付矩阵展开与预检、Master QC 分析、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、稳定器轨迹、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版跟踪、人像 matting、编辑切点交叉淡化、对白清理（去齿音/去爆破音/噪声门）、房间声填补、侧链闪避、响度合规、配音对齐、跳切、填充词切除、J/L 句柄、章节建议或多机位同步/自动切换。也不把 `hqdn3d`/`nlmeans` 视频降噪或 `adeclip` 限幅修复算进本阶段。
