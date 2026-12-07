# Phase 36 · 成片精修烘焙套件规划 v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `c1adf0dc51803ce534d8fc1a39b6974cad8c3f22`（Phase 35 / ADR 0546）  
English theme: *Delivery finisher bake — compose already-landed Phase planners into export-bound filter graphs*

## 1. 为什么是现在

Phase 15–35 已在四个领域包落地大量**可 E2E 的单规划器**（社媒适配、降噪、IVTC、方向模糊、曝光、动态响度、保边柔化、交付黑帧垫长、选色保留、节目静音垫长……），并全部挂进默认工作台检查器。海外创作者现在能在动效 / 调色 / 混音 / 渲染队列里**分别规划**这些施加，但成片导出仍几乎只认 `ExportPreset` 的容器/编码指纹（`h264` / `prores` / `webm` / `audioOnly`）。现场复核：`RenderQueueManager.enqueue` 的 `pinnedParameters.fingerprint` 只来自 codec/container 字段；工作台 `professional.*Plan.filterGraph` **不会**进入排队任务。结果是：精修规划器再多，导出队列仍像「未施加的编码预设」。

上一轮（Phase 35 收口后）对 FFmpeg 7.1.5 剩余滤镜做了独立探测，**明确没有**达到 Phase 19–35 标准的四包滤镜套件（`edgedetect` / `loop` / `colorize` / `afftdn` 等是零散算子，不能拼成同一创作收尾故事）。本阶段**不再重开**那次滤镜结论，也不发明弱滤镜拼盘。

本阶段要补的是更高价值的产品缺口：**把已经诚实落地的精修规划器，按锁定顺序烘焙成可导出的 `filter_complex`，并钉进渲染队列指纹**。不新增 FFmpeg 滤镜能力，不改 `freeze_hold`，不动 `ai_pipeline_render_compiler`，不把 I-060 / V-024 标成通过。

现场已用 `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 与官方板验证了「分段重命名后再串」可行：

| 组合 | 锁定图（摘要） | raw / WAV SHA（本机） |
| --- | --- | --- |
| `smartblur_mild` | `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]` | `a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42` |
| `colorhold_red` | `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]` | `747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1` |
| `pad_black_1s` | `[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]` | `b5d59daf968efdaf03ee2842be9e3e942372ece15d7b3366fc988e63e07d1649`（72 帧） |
| mild→colorhold（中间 pad） | `[0:v]smartblur=…,format=yuv420p[v1];[v1]format=gbrp,colorhold=…,format=yuv420p[vout]` | `eea0305b90d76b1cd9a8bde21ac8facbf1c5c2b46d216cc745fbe83c54f5564e` |
| mild→black pad | `[0:v]smartblur=…[v1];[v1]tpad=…[vout]` | `630b000a0e83c01dcf5c41a0dfab3aaf8163b048b3921321cd55bd2ce3aced3c`（72 帧） |
| crop→black pad | `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=…[vout]` | `dc0a61eea5cdf867f55e21fae903b1bd0196071bcc13f08ac6fe9b561cd73227`（72×160×90） |
| `dynaudnorm_mild`→`apad_1s` | `[0:a]dynaudnorm=…[a1];[a1]apad=pad_dur=1[aout]` | `76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed`（4.000 s） |

并联两个带标签输出却不映射（例如同时留下 `ap_out` 与 `dn_out` 却要求 `[aout]`）会失败——烘焙器必须**重写中间 pad**，只留一个视频终点 `vout` 与一个音频终点 `aout`。

## 2. 明确不做（避免与已落地能力重叠）

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 新的 FFmpeg 滤镜增量（`edgedetect` / `colorize` / `negate` / `loop` / `tile` / `afftdn` / `atilt` / `tremolo` / `chromahold` / `huesaturation` / `gblur` 族等） | Phase 35 后现场探测已判定凑不成同标准四包滤镜套件；`chromahold` 与 35.03 `colorhold` 产品同构；`afftdn` 已嵌在对白清理复合图。本阶段**只烘焙已落地规划器** |
| 重做 `letterbox_crop` / `social_fit` / 改 `ai_pipeline_render_compiler` | 红线禁止当填料；烘焙器是新的导出侧组合层，不是再写一套社媒或 AI 管线编译器 |
| 改 `freeze_hold` 或交付 `tpad` `clone` | 35.02 只锁定 `stop_mode=add` + black；clone 仍归冻结 hold |
| 把 I-060 / V-024 / I-035 / I-055 / I-059 / I-061 标 complete，或改 `remainingAcceptance` | 本阶段可做协议层烘焙与合成 PCM/YUV 夹具；真机听感、付费 API、商店发行、读屏资格仍跳过，**不得**把官方门禁写成已通过 |
| 初级调色整族、`loudnorm` 默认导出（本机会 48→192 kHz）、裸 `apad` / 裸 `smartblur` / 裸 `tpad` | 既有拒绝维持；烘焙只串**已施加**的锁定短图，跳过 `report_only` / 空图段 |
| 新页签、改 `desktop_workbench_shell.dart`、预制 overflow | 同 25.05–35.05：只挂现有检查器（渲染队列为主） |
| 升 SQLite `user_version`、改 LICENSE.core、冻结测试、公开 87-task 计数 `0/62/12/13` | 硬红线 |

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0547–0551**（0542–0546 仍为 Phase 35）。实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友、不创建 `/workspace/studio-p36-*` 克隆。

实现克隆的**唯一父提交**是 dest 上的本规划提交（写入时 SHA 尚未产生，派发时以 dest 该提交为准）。包之间**保持零依赖**（与现状一致）：各领域烘焙器只调用**本包**已落地规划器；跨域串接与导出指纹钉扎在 36.05 工作台侧完成（`studio_editor_ui` 已依赖四包）。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 36.01 | 动效精修烘焙段 | `packages/studio_motion_fx/lib/src/finisher_bake/` | 0547 | 包测 + 可选 FFmpeg E2E | `/workspace/studio-p36-motion-bake` · `feat/studio-p36-motion-bake` |
| 36.02 | 交付几何精修烘焙段 | `packages/studio_interchange/lib/src/delivery_finisher_bake/` | 0548 | 包测 + FFmpeg E2E | `/workspace/studio-p36-delivery-bake` · `feat/studio-p36-delivery-bake` |
| 36.03 | 调色精修烘焙段 | `packages/studio_color_hdr/lib/src/finisher_bake/` | 0549 | 包测 + FFmpeg E2E | `/workspace/studio-p36-color-bake` · `feat/studio-p36-color-bake` |
| 36.04 | 混音精修烘焙段 | `packages/studio_audio_dsp/lib/src/finisher_bake/` | 0550 | 包测 + FFmpeg E2E | `/workspace/studio-p36-audio-bake` · `feat/studio-p36-audio-bake` |
| 36.05 | Phase 36 默认工作台总装 | `studio_editor_ui` 渲染队列区，不新增页签 | 0551 | 导向套件 303→307+、Web 16/16、护栏 44/44、双端 debug | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机在 `c1adf0dc` 上登记，**不要抄 Phase 35 规划稿对更早 tip 的旧数**；`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-07 Asia/Shanghai）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **628** |
| `studio_interchange` | **422** |
| `studio_color_hdr` | **486** |
| `studio_audio_dsp` | **498** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0546） | **303** |

导向工作台套件在 35.05 的 **303** 基础上至少 +4（期望 **307+**）。barrel 只在各包当前末项之后恰好 +1：

- `studio_motion_fx`：在 `smartblur` 之后追加 `export 'src/finisher_bake/finisher_bake.dart';`
- `studio_interchange`：在 `delivery_black_pad` 之后追加 `export 'src/delivery_finisher_bake/delivery_finisher_bake.dart';`
- `studio_color_hdr`：在 `colorhold` 之后追加 `export 'src/finisher_bake/finisher_bake.dart';`
- `studio_audio_dsp`：在 `apad` 之后追加 `export 'src/finisher_bake/finisher_bake.dart';`

### 共享烘焙合同（四增量必须遵守）

1. **只串已施加段。** 对每个候选规划结果：`report_only`、空 `filterGraph`、`ok=false` / 不足规格 → **跳过**（不占 pad）。全部跳过 → 空烘焙图 + 稳定码（建议 `insufficientBakeSpec`），不得假装已烘焙。  
2. **禁止把裸滤镜当段。** 段内容必须来自本包已落地规划器的**锁定短图**（与对应 ADR 一致）。不得在烘焙器里手写第二套 `smartblur=` / `tpad=` / `colorhold=` / `apad=` 语义。  
3. **Pad 重写。** 视频段内部中间标签用稳定前缀（建议 `mf0`/`mf1`/… 或 `df0`/`cf0`），最终视频终点统一 `[vout]`；音频最终终点统一 `[aout]`。不得留下并列的 `ap_out`+`dn_out` 却要求外层映射 `aout`（本机已失败）。  
4. **格式夹心策略。** 保持尺寸的段之间可省略中间重复的 `format=yuv420p`（本机 mild→colorhold 有无中间 format 同位级 `eea0305b…`），但 **colorhold 的 `format=gbrp,…,format=yuv420p` 夹心不得拆掉**；交付几何与黑帧垫长的段仍按各 ADR 写出自己的 `format=yuv420p`。  
5. **顺序锁定（域内）。** 域内默认顺序写死在预设里，调用方只能重排「是否纳入」，不能静默交换冲突几何（例如先垫黑再裁切成另一语义）。非法组合 → `invalidBakeSpec` + 空图，不夹紧。  
6. **不拉起 FFmpeg。** 规划器纯 Dart；E2E 脚本模式 `100755`；唯一工作目录环境变量；`trap` 清理。  
7. **Web-safe。** 新 lib/test 零 `dart:io`；零 `0x7fffffffffffffff` / `1 << 63`；上限用 `(1 << 53) - 1`。

### 36.01 动效精修烘焙段（ADR 0547）· motion_fx

- 克隆：`/workspace/studio-p36-motion-bake`，分支 `feat/studio-p36-motion-bake`（无 upstream；push URL `DISABLED`）。
- 输入：有序列表，元素为已落地动效预设 id（至少支持 `smartblur_mild` / `smartblur_strong` / `dblur_horizontal` / `dblur_vertical`；`report_only` 跳过）。缺任何可施加段 → `insufficientBakeSpec`。
- 行为：依次调用本包 `SmartblurPlanner` / `DblurPlanner`（及规划列明的保尺寸兄弟，**不含** `social_fit`），把各锁定 `coreFilter` 串成一段；重写 pad；终点 `[vout]`。保持 320×180 帧数（除非将来显式纳入改帧数算子——本阶段默认链**不得**纳入会改帧数的算子）。
- 锁定默认链（E2E / 工作台默认建议 `motion_bake_smartblur_mild`）：
  - 单段 mild：与 35.01 同位级 SHA `a2ff3942…`
  - 对照：不得用 `gblur` / `avgblur` / `boxblur` 交差
- E2E：`tools/local_render_ai/motion_finisher_bake_e2e.sh`（建议 `STUDIO_P36_MOTION_BAKE_E2E_DIR`）。
- 状态键建议留给 36.05：`finisherBake*`；本增量包内测试键不进工作台。

### 36.02 交付几何精修烘焙段（ADR 0548）· interchange

- 克隆：`/workspace/studio-p36-delivery-bake`，分支 `feat/studio-p36-delivery-bake`。
- 输入：有序交付预设 id（至少 `crop_160x90`、`pad_black_1s`、`pad_black_2s`；可选 `delivery_scale` 偶数缩放预设若纳入须保持 ADR 0533 锁定 flags/setsar）。`report_only` 跳过。
- **域内默认顺序：** 几何变换（scale/crop/fillborders 等）→ **最后** black pad（先垫黑再裁切视为 `invalidBakeSpec`，除非显式提供并文档化的合法理由——本阶段直接拒绝）。
- 锁定默认链 `delivery_bake_crop_then_black_1s`：
  - `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`
  - SHA `dc0a61eea5cdf867f55e21fae903b1bd0196071bcc13f08ac6fe9b561cd73227`；72 帧；160×90；尾段 Y≡16
- 不得发 `stop_mode=clone`，不得改 `freeze_hold`，不得用 `letterbox_crop` / `social_fit` 冒充。
- E2E：`tools/local_render_ai/delivery_finisher_bake_e2e.sh`（`STUDIO_P36_DELIVERY_BAKE_E2E_DIR`）。

### 36.03 调色精修烘焙段（ADR 0549）· color_hdr

- 克隆：`/workspace/studio-p36-color-bake`，分支 `feat/studio-p36-color-bake`。
- 输入：有序调色预设 id（至少 `exposure_plus_half` / `exposure_plus_1` / `colorhold_red` / `colorhold_blue`）。`report_only` 跳过。
- **域内默认顺序：** exposure（无尾 `format=yuv420p`，遵 ADR 0539）→ colorhold **完整 gbrp 夹心**（遵 ADR 0544）。禁止省略 `format=gbrp`；禁止用 `selectivecolor` / `eq` / `hue` / `vibrance` / `chromashift` 冒充 colorhold 段。
- 锁定默认链：
  - 单段 `colorhold_red`：SHA `747ab8af…`
  - 可选双段 exposure→colorhold：须在 ADR 中写本机测得 SHA（实现时现场复测钉死），并证明 ≠ 任一单段 SHA
- E2E：`tools/local_render_ai/color_finisher_bake_e2e.sh`（`STUDIO_P36_COLOR_BAKE_E2E_DIR`）。

### 36.04 混音精修烘焙段（ADR 0550）· audio_dsp

- 克隆：`/workspace/studio-p36-audio-bake`，分支 `feat/studio-p36-audio-bake`。
- 输入：有序音频预设 id（至少 `dynaudnorm_mild` / `dynaudnorm_strong` / `apad_1s` / `apad_whole_4s`）。`report_only` 跳过。
- **域内默认顺序：** dynaudnorm（短窗锁定图，pad 名原 `dn_out`）→ **重写** → apad（`pad_dur`/`whole_dur`，原 `ap_out`）→ 终点 `[aout]`。禁止裸 `apad`；禁止 `loudnorm`（升采样）；禁止改采样率/声道数。
- 锁定默认链 `audio_bake_dynaudnorm_mild_then_apad_1s`：
  - `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`
  - WAV SHA `76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed`；4.000000 s / 192000 samples / 48 kHz / 2 ch
- 本阶段**不**把 limiter/响度执行节点宣称满足 V-024；若链上预留 loudness_conform 段，只能作为可选、显式纳入，且不得改官方 remainingAcceptance。
- E2E：`tools/local_render_ai/audio_finisher_bake_e2e.sh`（`STUDIO_P36_AUDIO_BAKE_E2E_DIR`）。

### 36.05 默认工作台总装（ADR 0551）

父助手在 36.01–36.04 全部落地后，于 dest 按 Phase 35.05 / ADR 0546 模式总装（无队友克隆）。不新增页签；不改 `desktop_workbench_shell.dart`；不改预制 overflow。

- **渲染队列 / 导出交付**（在 Phase 35 交付黑帧垫长之后）：挂「成片精修烘焙」面板。前缀：`finisherBake*` / `p36-bake-*`。默认一键链建议：
  - 视频：`motion_bake_smartblur_mild`（可关）+ `colorhold_red` 段 + `delivery_bake_crop_then_black_1s`（可关 crop，只留 pad）
  - 音频：`audio_bake_dynaudnorm_mild_then_apad_1s`（可关）
- 行为：从四域烘焙器取段 → 工作台侧按 **motion → color → delivery** 串视频、`audio` 单独串音频 → 写入 `session` 载荷 `finisherBake` → **扩展**渲染队列 `fingerprint` / `pinnedParameters`，使「同编码预设但不同烘焙」不得命中旧缓存。
- 隔离：不得覆盖 `deliveryBlackPad*` / `p35-tpad-*`、`smartBlur*` / `p35-smartblur-*`、`colorHold*` / `p35-colorhold-*`、`audioPad*` / `p35-apad-*` 及 Phase 9–34 前缀；混音页仍须显示 `p20-cleanup-title`、`p29-rumble-title`、`p30-hiss-title`、`p31-hum-title`、Phase 32–35 标题。
- 验收：导向套件在 `packages/studio_editor_ui` 下跑（含 `test/phase10_workflow_workbench_test.dart`）**307+**；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44（`.pyguards`）；Web/Linux debug 构建 exit 0；analyze 0。规划器不得在工作台直接拉起 FFmpeg。

## 4. 红线与验收总则

- 不修改 frozen `remainingAcceptance`、frozen tests、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、公开 87-task 计数 `0/62/12/13`（XD `0/8/1/1`）、`pubspec.yaml` 版本策略。
- Web-safe Dart：`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 零新增 `dart:io`；规划器包零 `dart:io`；零 JS 不安全 int64 字面量。
- 规划器不拉起 FFmpeg；E2E 脚本模式 `100755`；唯一工作目录环境变量；`trap` 清理。
- 不把真机、付费 API、商店上架验收标成已通过；不把 I-060/V-024 标 complete。
- 本阶段不覆盖：新滤镜拼盘；`ai_pipeline_render_compiler` 重写；`freeze_hold` 变更；初级调色整族；独立 `vignette` / `lenscorrection` / FFmpeg `noise`；交付交织；负延迟；自动 EXIF。

**派发前风险提示（供父助手）：**

- **导出指纹必须变。** 若烘焙图变了而 fingerprint 仍只含 codec，智能预渲染/队列会错误命中——36.05 必测「同 H.264 预设、不同 bake → 不同 fingerprint」。
- **Pad 名冲突会直接失败。** 音频段必须重写到单一 `[aout]`；视频单一 `[vout]`。
- **colorhold 夹心不可拆。** 串在 exposure 之后时仍要完整 `format=gbrp,…,format=yuv420p`。
- **黑帧垫长只能在几何之后。** 先 pad 后 crop 当非法。
- **不要碰 `ai_pipeline_render_compiler`。** 烘焙是工作台/导出队列侧组合，不是再开一条 AI 管线编译器。
- 四包保持零交叉依赖；跨域串接只在 editor_ui。
