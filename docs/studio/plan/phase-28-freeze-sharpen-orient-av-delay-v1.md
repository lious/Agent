# Phase 28 · 定格锐化取向与音画延迟套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `842481ffc49d728c98d013c218c377280f9507f1`（Phase 27 / ADR 0506）

## 1. 为什么是现在

Phase 15–27 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip` 限幅修复、节目级书签淡化（`fade` / `afade`）、持久交付水印与开尔文白平衡。Phase 27 明确把 **独立冻结帧 hold（`tpad` clone）、画面锐化 `unsharp`、通用 `adelay` 音画偏移、单独低频 `highpass` 隆隆声** 列为残余候选；工作台上也还没有「对调用方给定的入/出点做定格 hold、对交付片施加锐化、按调用方声明的 90° 级取向校正、按毫秒级偏移对齐音画」的可 E2E 验收施加路径。海外创作者在「镜头已修好、母带书签/水印/色温已齐、还差最后一刀定格与同步抛光」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对单路时间线做调用方驱动的冻结帧 hold（`tpad` `stop_mode=clone` / `start_mode=clone`），而不是 `retime` 变速后补时长，也不是书签 `fade` 淡化
2. 按调用方声明的 90° 级取向做交付取向校正（`transpose`），而不是社媒画幅适配、已知黑边裁切，也不是发明自动横竖屏检测
3. 按调用方给定的矩阵/强度做画面锐化（`unsharp`），而不是降噪、Look/LUT/optical 胶片外观或 `eq` 冒充锐化
4. 按调用方给定的毫秒级通道延迟做通用音画偏移（`adelay`），而不是 `multicam_sync` / `dub_conform` / `retime` / `broll_insert` 内嵌延迟垫，也不是切点/`bookend_afade` 淡化

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–27 明确覆盖，**不得**再作为 Phase 28 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`、已知黑边 `letterbox_crop`、隐私模糊/马赛克、Master QC、Brand Kit 审计、交付矩阵/预检、持久水印 | 不做画幅适配、裁切、检测、合规报告、水印替代取向校正 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化、Look / LUT / tonemap / optical 胶片外观（含 `LensVignetteChromaticSpec` CPU 暗角配方）、白平衡 `colortemperature`、批匹配温度统计 | optical 暗角是 CPU 外观管线，**不是**本阶段 FFmpeg 锐化；不得用 `eq`/`curves`/`colorbalance`/`hue` 冒充 `unsharp` |
| 解交织、稳定器、`auto_reframe`、安全区几何、片首/片尾 `fade` 书签、编辑向 `xfade`、片头/姓名条/片尾卡 | 取向校正 ≠ 画幅适配 ≠ 书签淡化 ≠ bumper |
| 切点 `acrossfade` / 切点 `afade`、节目级 `bookend_afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理（内嵌 `highpass`）、房间声、侧链闪避、响度合规、配音对齐、`multicam_sync`/`dub_conform`/`retime`/`broll_insert` 内嵌的 `adelay`、stems / voice_enhance 内嵌 `highpass` | 通用 `adelay` 规划器 ≠ 内嵌延迟垫 ≠ 书签/切点淡化 ≠ 对白清理高通 |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/`retime` 内 `tpad` 变速补帧 | `retime` 内 `tpad` 是变速后补时长，**不是**独立「定格 N 秒」规划器；本阶段才做冻结帧 hold |
| 用书签 `tpad`/`fade` 冒充冻结 hold；用 `eq`/`unsharp` 冒充降噪或 Look；用切点/`bookend_afade` 冒充通用 `adelay`；用已有 dialogue/stems `highpass` 冒充新的隆隆声工具；用 optical CPU 暗角冒充交付取向 | 拒绝 |
| 在规划器内拉起自动横竖屏检测、锐化强度检测、音画偏移检测、或伪造定格入/出点 | 与隐私模糊/黑边/水印同一红线：只接受调用方已提供的 hold 时长/方向、取向枚举、锐化参数、延迟毫秒 |

**本阶段明确不取：** 单独低频 `highpass` 隆隆声（音频槽位留给通用 `adelay`；`highpass` 已嵌在对白清理 / stems / voice_enhance，单独路径仍是真实残余但会与本主题挤占包边界）。也不做独立 FFmpeg `vignette` 交付暗角（optical 已有 CPU 暗角配方字段，再开交付 vignette 易成弱替代）。

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。已核实：

- `tpad`：`start`/`stop` 帧数；`start_mode`/`stop_mode` `add`\|`clone`；`start_duration`/`stop_duration`；`color`（`add` 模式）
- `transpose`：`dir` `cclock_flip`\|`clock`\|`cclock`\|`clock_flip`（0–3）；`passthrough` `none`\|`portrait`\|`landscape`
- `unsharp`：`luma_msize_x`/`lx`、`luma_msize_y`/`ly`（3–23，默认 5）；`luma_amount`/`la`（-2–5，默认 1）；chroma / alpha 对应 `cx`/`cy`/`ca`、`ax`/`ay`/`aa`
- `adelay`：`delays` 字符串（每声道延迟，可用 `ms` 后缀）；`all` boolean

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0507–0511**，实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 28.01 | 冻结帧 hold 规划器 | `packages/studio_motion_fx/lib/src/freeze_hold/` | 0507 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p28-freeze-hold` · `feat/studio-p28-freeze-hold` |
| 28.02 | 交付取向校正规划器 | `packages/studio_interchange/lib/src/delivery_orientation/` | 0508 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p28-delivery-orientation` · `feat/studio-p28-delivery-orientation` |
| 28.03 | 画面锐化规划器 | `packages/studio_color_hdr/lib/src/sharpen/` | 0509 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p28-sharpen` · `feat/studio-p28-sharpen` |
| 28.04 | 通用音画延迟规划器 | `packages/studio_audio_dsp/lib/src/av_delay/` | 0510 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p28-av-delay` · `feat/studio-p28-av-delay` |
| 28.05 | Phase 28 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0511 | 导向套件 271→275+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `842481f`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **374** |
| `studio_interchange` | **249** |
| `studio_color_hdr` | **277** |
| `studio_audio_dsp` | **367** |
| `studio_nle_ops`（本阶段未用，供残余对照） | **255** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 27.05 的 **271** 基础上至少 +4（期望 **275+**）。

### 28.01 冻结帧 hold（ADR 0507）· 美术设计

- 克隆：`/workspace/studio-p28-freeze-hold`，分支 `feat/studio-p28-freeze-hold`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、源时长、hold 位置（片尾克隆末帧 / 片首克隆首帧 / 或调用方给定的入点后 hold 时长）、hold 时长（秒或帧）；**不得伪造定格检测入/出点**。时长越界时夹紧并警告；非法组合返回空图 + 明确错误码（例如 `insufficientFreezeRoom` / `invalidFreezeSpec`）。
- 行为：输出确定性单路 FFmpeg `tpad` 滤镜图，默认 `stop_mode=clone`（片尾定格）与/或 `start_mode=clone`（片首定格）。本机已核实参数见 §2。必须与 `retime` 内「变速后补时长」路径区分：本规划器**只**做调用方驱动的定格 hold，不改播放速率、不发 `setpts`/`atempo`。不得用书签 `fade`、`xfade`、或 `loop` 冒充冻结 hold。
- 预设至少：`tail_hold_1s`（片尾克隆约 1.0 s）、`head_hold_0_5s`（片首克隆约 0.5 s）、`tail_hold_2s`、`report_only`（空图，不改像素，只回显夹紧后的 hold 摘要）
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`bookend_fade/`、`studio_prefab_assets`，也不修改 `studio_nle_ops` 的 `retime`。barrel 保留既有顺序（含 `bookend_fade` 在末），仅追加 `export 'src/freeze_hold/freeze_hold.dart';`。
- E2E：合成短纯色/棋盘片，hold 后确认输出时长 = 源时长 + hold 时长；定格段相邻帧像素 SHA 相同（clone）；非 hold 段 MAD≈0 相对源；`report_only` 像素 SHA 与源相同。
- 红线：`lib/` 与新增测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。Dest 基线 `studio_motion_fx` **374**。

### 28.02 交付取向校正（ADR 0508）· 跨端

- 克隆：`/workspace/studio-p28-delivery-orientation`，分支 `feat/studio-p28-delivery-orientation`（push URL `DISABLED`）。
- 输入：源宽高、帧率、时长，以及调用方声明的取向枚举（`clock` / `cclock` / `clock_flip` / `cclock_flip`，可选 `passthrough`）；**不得发明自动横竖屏检测或 EXIF 读取**。缺少合法取向枚举时返回明确错误（例如 `insufficientOrientationSpec`），`filterGraph` 为空。
- 行为：输出确定性 FFmpeg `transpose` 滤镜图。本机已核实参数见 §2。旋转后宽高互换规则必须在计划/模型中写清（`clock`/`cclock` 交换宽高；带 flip 的变体同理）。不得改用 `social_fit` 缩放裁切、`letterbox_crop`、`rotate` 任意角度、或 bumper 取向枚举冒充本路径。`passthrough=portrait|landscape` 仅当调用方显式请求时发出。
- 预设至少：`rotate_clock_90`（`dir=clock`）、`rotate_cclock_90`（`dir=cclock`）、`rotate_180_via_clock_flip_pair` 或等价确定性 180° 组合（若单次 `transpose` 不够则文档约定两次链式，且 E2E 锁定）、`report_only`（空图，只回显夹紧后的取向摘要）
- 非目标：**不要修改** `letterbox_crop/`、`privacy_blur/`、`delivery_watermark/`、`master_qc/`、`deliverable_matrix/`、`export_budget/`、`render/`、`review/`、`roundtrip/`、`archive/`、`formats/`。也不修改 `studio_motion_fx` 的 `social_fit/` / `delivery_bumpers/`。barrel 仅追加 `export 'src/delivery_orientation/delivery_orientation.dart';`。
- E2E：合成非对称色条/L 形标记片，`clock` 后抽帧确认标记方位旋转 90°、输出宽高互换；`report_only` 与空规格错误路径不得渲染「已校正」成片。
- 红线：同上。Dest 基线 `studio_interchange` **249**。

### 28.03 画面锐化（ADR 0509）· 字幕导出

- 克隆：`/workspace/studio-p28-sharpen`，分支 `feat/studio-p28-sharpen`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、luma/chroma 矩阵尺寸与 `amount`（或预设）；**不得伪造锐化检测强度**。参数夹紧到 FFmpeg 合法范围（矩阵 3–23 奇数语义按本机行为文档化；`la`/`ca` ∈ [-2, 5]）。
- 行为：输出确定性 FFmpeg `unsharp` 滤镜图。本机已核实参数见 §2。不得用 `hqdn3d`/`nlmeans` 降噪、`eq`/`curves`/`colorbalance`、Look/LUT/tonemap、optical CPU 外观或白平衡冒充本锐化路径。负 `amount`（轻度柔化）可作为预设之一，但不得据此扩张成新的降噪规划器。
- 预设至少：`subtle_luma`（约 `lx=5:ly=5:la=0.5:ca=0`）、`standard_luma`（约 `la=1.0`）、`strong_luma`（约 `la=1.5`，仍在合法范围）、`report_only`（空图，不改像素）
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`、`white_balance/`。barrel 仅追加 `export 'src/sharpen/sharpen.dart';`。
- E2E：合成软边阶跃/模糊色块，施加后边缘对比度上升（可用局部梯度或已知 ROI MAD 相对源增大）；平坦区不过度振铃到预设文档阈值；`report_only` 像素 SHA 与源相同。
- 红线：同上。Dest 基线 `studio_color_hdr` **277**。

### 28.04 通用音画延迟（ADR 0510）· 音频

- 克隆：`/workspace/studio-p28-av-delay`，分支 `feat/studio-p28-av-delay`（push URL `DISABLED`）。
- 输入：采样率、声道布局、节目时长、每声道或统一延迟毫秒（可正延迟；`all=1` 语义按本机核实）；**不得伪造音画偏移检测**。延迟越界夹紧并警告；全零延迟走 `report_only` 或显式空图策略（文档锁定，不得静默发无操作 `adelay=0` 冒充「已对齐」成功路径 unless 测试明确允许）。
- 行为：输出确定性 FFmpeg `adelay` 滤镜图。本机已核实：`delays` 字符串、`all` boolean。延迟单位优先毫秒后缀（例如 `adelay=40|40:all=1` 形态以本机 `ffmpeg -h filter=adelay` 与 E2E 锁定为准）。**从不**输出 `acrossfade`、`afade`、`adeclick`、`adeclip`、`loudnorm`、`highpass`、房间声床、或调用 `multicam_sync`/`dub_conform` API 冒充本路径。可提供 `report_only`（空图，不改 PCM）。
- 预设至少：`audio_lag_40ms`（音晚于画约 40 ms，常见口播补偿方向由文档写清）、`audio_lag_80ms`、`stereo_uniform_20ms`、`report_only`
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`、`bookend_afade/`。barrel 保留既有顺序（含 `bookend_afade` 在末），仅追加 `export 'src/av_delay/av_delay.dart';`。
- E2E：合成短脉冲/点击音，延迟后确认首个过零/峰值时刻平移约等于请求毫秒（容差文档化）；声道数与采样率保持；`report_only` PCM 位级相同。
- 红线：同上。Dest 基线 `studio_audio_dsp` **367**。

### 28.05 默认工作台总装（ADR 0511）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 28.01 冻结帧 hold（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*`）
- 渲染队列 / 导出交付 → 28.02 交付取向校正（隔离于 `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）
- 调色 → 28.03 锐化（隔离于 `denoise*` / `deflicker*` / `whiteBalance*` / look-match / 合法化前缀）
- 混音 → 28.04 音画延迟（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*`）

状态字段必须与 Phase 9–27 已有键隔离（含上表及 `captionBurnin*` / `phase27*` 等）。导向工作台套件在 27.05 的 **271** 基础上至少 +4（期望 **275+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05 / 26.05 / 27.05）。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。队友不得占用 ADR 编号。
- 每个增量提供 `tools/local_render_ai/<name>_e2e.sh`，模式 `100755`。Author/Committer 仅用环境变量 `Grok Bot <grok-bot@example.invalid>`，不得修改 git config。克隆不得设置可推送的 upstream（push URL `DISABLED`）。
- barrel 只追加、不重排、不覆盖 dest 既有 export。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。

## 5. 残余范围风险与非本阶段目标

**残余候选（明确不进 Phase 28，供后续阶段评估）：**

- 单独低频 `highpass` 隆隆声路径——对白清理 / stems / voice_enhance 已嵌 `highpass`，独立「户外风噪/隆隆」规划器仍是真实缺口，但本阶段音频槽位留给通用 `adelay`
- 独立 FFmpeg `vignette` 交付暗角——optical 已有 CPU `LensVignetteChromaticSpec`；再开交付 vignette 易与胶片外观弱替代重叠
- `eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色施加（易与 Look / 白平衡主题混淆）
- `rotate` 任意角度（本阶段只用离散 `transpose` 90° 级）；自动 EXIF/重力取向检测
- 负延迟（音频超前）若本机 `adelay` 不直接支持，留给后续用 `atrim`+pad 或等价组合评估，本阶段不编造

**不在 Phase 28 重做已有能力：** 社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、白平衡、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版、人像 matting、切点交叉淡化、对白清理、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧、节目级书签 `fade`/`afade`、持久水印。也不把单独隆隆声 `highpass`、交付 `vignette`、或把内嵌 `adelay`/`tpad` 路径改名算进本阶段。

**派发前风险提示（供父助手）：**

- `adelay` 延迟字符串格式（`|` 分隔、是否强制 `ms` 后缀、`all=1`）必须以本机 7.1.5 E2E 锁定，避免队友按旧版文档编造
- `transpose` 180° 可能需要两次链式；预设命名与宽高互换断言要在 ADR 写死，避免与 `social_fit` 输出尺寸语义混淆
- `unsharp` 矩阵尺寸本机要求奇数行为需在单测夹紧策略中写明，防止偶数滑入
- `tpad` clone hold 与 `retime` 补帧同滤镜名——包边界与 must-not-touch `retime` 必须在克隆 brief 里加粗，防止误改 nle_ops
