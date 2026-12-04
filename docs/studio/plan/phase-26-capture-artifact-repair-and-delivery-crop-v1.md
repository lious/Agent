# Phase 26 · 捕捉瑕疵修复与边框交付套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `6450b61d75ebadda0808bf33424eaa9f7e99ba3d`（Phase 25 / ADR 0496）

## 1. 为什么是现在

Phase 15–25 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配渲染、隐私模糊/马赛克、帧间去闪与脉冲去咔嗒。Phase 25 明确把 **视频降噪（`hqdn3d`/`nlmeans`）** 与 **`adeclip` 限幅修复** 排除在外；工作台上也还没有「把隔行素材解交织、把已知黑边裁掉交成片」的可 E2E 验收施加路径。海外创作者在「素材已修好闪烁/咔嗒、准备交付」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对隔行/场序素材做确定性解交织（`bwdif` / `yadif`），而不是做稳定器轨迹或社媒 reframing
2. 按调用方提供的已知黑边/衬边几何做交付裁切（去掉 letterbox / pillarbox），而不是再做一套社媒画幅适配渲染，也不是发明 `cropdetect` 检测结果
3. 对访谈/跑动/档案素材做视频降噪（优先已核实的 `hqdn3d`，可选更重的 `nlmeans`），而不是用合法化、Look 迁移或 `deflicker` 冒充去噪
4. 对已削波的对白/现场声做 `adeclip` 限幅修复，而不是响度合规、限制器封顶、对白清理链或脉冲去咔嗒

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 23–25 明确覆盖，**不得**再作为 Phase 26 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`（加衬边/模糊铺底/居中裁） | 本阶段裁切是「去掉已知黑边交母带」，互补而非重做 |
| 隐私模糊/马赛克、Master QC、Brand Kit 审计 | 不做检测、不做合规报告替代施加 |
| `deflicker`、播出合法化、Look / LUT / tonemap / optical 胶片外观 | 不去闪、不合法化、不迁 Look；optical 是 CPU 外观管线，不发 FFmpeg 降噪图 |
| 稳定器轨迹、`auto_reframe`、安全区几何、交付矩阵/预检 | 不跟踪、不展开矩阵 |
| 编辑向 `xfade`、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版、matting | 不转场、不包装、不键抠 |
| 切点 `acrossfade`、脉冲 `adeclick`、对白清理（去齿音/去爆破音/`afftdn`+`agate`/EQ/限制器）、房间声、侧链闪避、响度合规、配音对齐 | `adeclip` 是限幅波形修复，不是咔嗒、也不是响度封顶 |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换 | 不改时间线结构规划 |
| 单独再做一套 `highpass` 低频隆隆声路径 | 对白清理去爆破音已用 `highpass`；本阶段音频增量只做 `adeclip` |
| 用 `limiter` / `loudnorm` / true-peak 限制器冒充 `adeclip` | 拒绝 |
| 用 `eq`/`hqdn3d` 冒充解交织，或用 `avgblur`/`boxblur` 冒充降噪 | 拒绝 |
| 在规划器内拉起 `cropdetect` 并伪造检测框 | 与隐私模糊同一红线：只接受调用方已提供的几何；E2E 可用已知黑边合成片验证裁切 |

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0497–0501**，实现克隆不得占用 ADR、不得推送、不得开 PR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 26.01 | 解交织规划器 | `packages/studio_motion_fx/lib/src/deinterlace/` | 0497 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p26-deinterlace` · `feat/studio-p26-deinterlace` |
| 26.02 | 已知黑边交付裁切规划器 | `packages/studio_interchange/lib/src/letterbox_crop/` | 0498 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p26-letterbox-crop` · `feat/studio-p26-letterbox-crop` |
| 26.03 | 视频降噪规划器 | `packages/studio_color_hdr/lib/src/denoise/` | 0499 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p26-denoise` · `feat/studio-p26-denoise` |
| 26.04 | 限幅修复（adeclip）规划器 | `packages/studio_audio_dsp/lib/src/adeclip/` | 0500 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p26-adeclip` · `feat/studio-p26-adeclip` |
| 26.05 | Phase 26 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0501 | 导向套件 267+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `6450b61`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **327** |
| `studio_interchange` | **213** |
| `studio_color_hdr` | **229** |
| `studio_audio_dsp` | **345** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。

### 26.01 解交织（ADR 0497）· 美术设计

- 克隆：`/workspace/studio-p26-deinterlace`，分支 `feat/studio-p26-deinterlace`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长、场序提示（`tff` / `bff` / `auto`）、是否仅处理标记为隔行的帧；**不得伪造场序检测时间戳**。调用方未声明隔行且选择 `report_only` 时输出空滤镜图。
- 行为：输出确定性 FFmpeg 解交织滤镜图。本机已核实：
  - `bwdif`：`mode` `send_frame`\|`send_field`（默认 `send_field`），`parity` `tff`\|`bff`\|`auto`（默认 `auto`），`deint` `all`\|`interlaced`（默认 `all`）
  - `yadif`：`mode` `send_frame`\|`send_field`\|`send_frame_nospatial`\|`send_field_nospatial`（默认 `send_frame`），`parity` / `deint` 同上
  - 默认优先 `bwdif`（更现代）；`archival_yadif` 预设允许 `yadif`。不得用模糊/降噪冒充解交织。
- 预设至少：`broadcast_tff`（`bwdif=mode=send_frame:parity=tff:deint=all`）、`broadcast_bff`、`archival_yadif`（`yadif=mode=send_frame:parity=auto:deint=all`）、`report_only`（空图，不改像素）。
- 非目标：**不要修改** `social_fit/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`studio_prefab_assets`。barrel 保留既有顺序（含 `social_fit`），仅追加 `export 'src/deinterlace/deinterlace.dart';`。
- E2E：合成隔行梳状伪影色条（或场序可辨的棋盘），解交织后抽帧确认梳状消失/场合并，时长与画幅保持；`report_only` 像素 SHA 与源相同。
- 红线：`lib/` 与新增测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。Dest 基线 `studio_motion_fx` **327**。

### 26.02 已知黑边交付裁切（ADR 0498）· 跨端

- 克隆：`/workspace/studio-p26-letterbox-crop`，分支 `feat/studio-p26-letterbox-crop`（push URL `DISABLED`）。
- 输入：源宽高、帧率、时长，以及调用方提供的裁切几何（像素矩形，或上下左右 inset）。**不得发明 `cropdetect` 结果或黑边检测框**；没有可用几何时返回明确错误（例如 `insufficientCropGeometry`），`filterGraph` 为空，绝不输出原片冒充已裁切。
- 行为：输出确定性 `crop`（必要时后接 `scale` 到偶数目标边，或 `setsar=1`）滤镜图。越界 inset 夹紧到画幅并警告；裁切后宽高必须为正偶数；不得产生负尺寸。可与 Master QC / 交付矩阵并列，但**不要修改** `master_qc/`、`deliverable_matrix/`、`export_budget/`、`privacy_blur/`、`render/`、`review/`、`roundtrip/`、`archive/`、`formats/`。barrel 仅追加 `export 'src/letterbox_crop/letterbox_crop.dart';`。
- 预设至少：`cinema_letterbox_unwrap`（按调用方提供的上下 inset 去掉影院宽画幅黑边）、`pillarbox_unwrap`（左右 inset）、`square_matte_unwrap`（四边 inset 到近似方形内容）、`report_only`（只回显夹紧后的几何与警告，空滤镜图）。预设可带默认 inset 比例，但最终几何仍须由请求显式给出或由预设比例×画幅算出后写入计划；E2E 不得依赖本机跑 `cropdetect` 的非确定性日志作为规划器输入。
- 非目标：不替代 `social_fit`（加衬边/模糊铺底）、不替代安全区几何或自动 reframe 窗口；本路径只裁掉**已知**黑边以交母带/平台成片。
- E2E：合成 640×360、内容区居中纯色、上下（或左右）黑边已知的片子，按已知几何裁切后核对输出宽高、时长，内容区相对源内容 MAD≈0，黑边不再出现。
- 红线：同上。Dest 基线 `studio_interchange` **213**。

### 26.03 视频降噪（ADR 0499）· 字幕导出

- 克隆：`/workspace/studio-p26-denoise`，分支 `feat/studio-p26-denoise`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、可选噪声强度提示；预设决定滤镜与强度。
- 行为：输出确定性 FFmpeg 降噪滤镜图。本机已核实：
  - `hqdn3d`：`luma_spatial` / `chroma_spatial` / `luma_tmp` / `chroma_tmp`（均为 `double`，`from 0 to DBL_MAX`，默认 0）
  - `nlmeans`：`s` 1–30（默认 1），`p`/`pc` 0–99（默认 7/0），`r`/`rc` 0–99（默认 15/0）
  - 默认主路径用 `hqdn3d`（Phase 25 明确推迟的互补项）；`archival_nlmeans` 允许更重的 `nlmeans`。不得用 `deflicker`、合法化、LUT、`avgblur`/`boxblur` 冒充降噪。
- 预设至少：`interview_light`（轻 `hqdn3d`，偏空间）、`run_and_gun`（更强 `hqdn3d`，含时间域）、`archival_nlmeans`（`nlmeans` 中等 `s`）、`report_only`（空图，不改像素）。
- 非目标：**不要修改** `deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/`。barrel 仅追加 `export 'src/denoise/denoise.dart';`。
- E2E：合成加性噪点灰底 + 固定色标，降噪后噪声方差下降、色标位置不变；`report_only` 像素 SHA 与源相同。
- 红线：同上。Dest 基线 `studio_color_hdr` **229**。

### 26.04 限幅修复 adeclip（ADR 0500）· 音频

- 克隆：`/workspace/studio-p26-adeclip`，分支 `feat/studio-p26-adeclip`（push URL `DISABLED`）。
- 输入：采样率、声道、时长、可选已测真实峰值 / 削波标志；**不得伪造削波检测时间戳**。无峰值时仍可按预设做全段 `adeclip`，并警告 `clip_peak_unmeasured`（或等价稳定码）。
- 行为：输出确定性 FFmpeg `adeclip` 滤镜图。本机已核实：`window`/`w` 10–100（默认 55），`overlap`/`o` 50–95（默认 75），`arorder`/`a` 0–25（默认 8），`threshold`/`t` 1–100（默认 10），`hsize`/`n` 100–9999（默认 1000），`method`/`m` `add`\|`save`（默认 `add`）。**从不**输出 `adeclick`、`acrossfade`、`afade`、`loudnorm`、`limiter` 冒充本路径。可提供 `report_only`（空图，不改 PCM）。
- 预设至少：`dialogue_soft`（较低 threshold、中等 window，对白削波）、`live_peak`（更高 threshold / 更积极修复）、`music_transient_safe`（更高 threshold、偏大 arorder，尽量保瞬态）、`report_only`。
- 非目标：**不要修改** `declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`。barrel 保留既有顺序（含 `declick`），仅追加 `export 'src/adeclip/adeclip.dart';`。
- E2E：在稳定正弦上制造已知削波（硬限幅），`adeclip` 后削波样本占比或峰值失真下降、基频保持；`report_only` PCM 位级相同。
- 红线：同上。Dest 基线 `studio_audio_dsp` **345**。

### 26.05 默认工作台总装（ADR 0501）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 26.01 解交织（隔离于 `socialFit*` / `editTransition*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*` / `chromaKey*` / `deliveryBumper*`）
- 渲染队列 / 导出交付 → 26.02 已知黑边裁切（隔离于 `privacyBlur*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）
- 调色 → 26.03 视频降噪（隔离于 `deflicker*` / 合法化 / look-match 前缀）
- 混音 → 26.04 adeclip（隔离于 `declick*` / `editJoinSmooth*` / `dubConform*` / `roomTone*`）

状态字段必须与 Phase 9–25 已有键隔离（含上表及 `captionBurnin*` 等）。导向工作台套件在 25.05 的 **263** 基础上至少 +4（期望 **267+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 24.05 / 25.05）。

## 4. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。队友不得占用 ADR 编号。
- 每个增量提供 `tools/local_render_ai/<name>_e2e.sh`，模式 `100755`。Author/Committer 仅用环境变量 `Grok Bot <grok-bot@example.invalid>`，不得修改 git config。克隆不得设置可推送的 upstream（push URL `DISABLED`）。
- barrel 只追加、不重排、不覆盖 dest 既有 export。

## 5. 非本阶段目标

不在 Phase 26 重做已有能力：社媒画幅适配渲染、隐私模糊/马赛克、帧间去闪、脉冲去咔嗒、自动 reframe 窗口规划、社媒预设/安全区几何、交付矩阵展开与预检、Master QC 分析、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、稳定器轨迹、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版跟踪、人像 matting、编辑切点交叉淡化、对白清理（去齿音/去爆破音/噪声门/`afftdn`）、房间声填补、侧链闪避、响度合规、配音对齐、跳切、填充词切除、J/L 句柄、章节建议或多机位同步/自动切换。也不把时间线书签淡入淡出、冻结帧 `tpad`、logo/水印 `drawtext`、白平衡 `colortemperature` 或单独的低频 `highpass` 隆隆声路径算进本阶段（它们或是弱替代，或与已有对白清理/optical/社媒路径重叠）。
