# 专业剪辑能力对齐规划 v1

Increment 5.00 / ADR 0383 · 2026-12-03（Asia/Shanghai）

> **规划，不是功能交付或产品资格证书。** 审阅基线为
> `8915f73bad9fd930b811251de4ca42c158e7521f`（4.99）。
> 本次只新增本文、ADR 与 Python 护栏，不执行后续功能开发、不更改冻结台账。
> 目标是“有真实媒体的专业剪辑闭环”，不是用漂亮 UI、模型 DTO 或合成测试冒充成品。

## 1. 四份既有规划的审阅口径与事实来源

需求没有逐一指定“四份”的文件名；仓库并无名为“四份规划”的唯一清单。
本次将以下四份可追溯本地归档作为主审阅口径，而不声称另行核验了四个外部 Page。
原文、历史状态和导出校验值全部不改；来源链接只作追溯，不是本次外网/真机验证。

| 来源 | 既有覆盖 | 本次补齐而非替换 |
| --- | --- | --- |
| [工程总规格](../spec/FULL-SPEC.md)，并查阅 §1/3/4/5/6/12D 对应拆分文件 | FFmpeg + 共享 NLE/事务/资源核心、独立 Web MediaPort、可移植工程、OTIO 损失报告、P1/P2 边界 | 把专业媒体/剪辑/调色/混音闭环拆成可验证的新增缺口；原规格写明“设计，不是已运行 App” |
| [87 项原任务合同](../tasks/work-items.md)，结合只读 [当前台账](../../implementation/task-status.json) | V-001–026 与 I-001–061 的 scope、依赖、remainingAcceptance | 原任务文件是历史 planned/unvalidated 导出；当前台账才是执行状态，不能用前者覆盖后者 |
| [多端增量](../../addenda/multidevice-v1.md)，结合只读 [XD 台账](../../implementation/multidevice-status.json) | 共享核心、各端适配、明确配对/授权、单 writer/CAS、跨设备验收分层 | 专业媒体缓存与 UI 路线复用边界，不把同机 loopback 等同物理多端 |
| [12D 工作台视觉交互补充](../../addenda/workbench-visual-language-12d.md) | 四区信息层级、AA 对比、48px 触控、200% 字号、减少动效、焦点和替代操作 | 专业工具模式、布局/快捷键持久化与真实媒体反馈；继续保留高对比和非拖拽替代 |

### 1.1 四类状态（可叠加，绝不互相冒充）

- **A＝已有核心实现**：本地可定位的算法/事务/数值路径；不是整个专业能力域完成。
- **B＝已有代码层契约或 UI 雏形但缺真实媒体管线**：包括已有受限媒体路径，尚未贯通默认创作壳、设备时钟或导出。
- **C＝既有规划未覆盖的新缺口**：本次主审阅资料未见独立验收合同的新产品要求。映射到旧任务只是邻接关系，不能假装旧验收已承诺此完整范围；“未覆盖”不是对整个仓库所有文字的绝对不存在声明。
- **D＝受限于真机/付费/商业许可的诚实边界**：可先写契约/单测，真实证据缺失仍 unverified/blocked，不靠云端模拟转为通过。

当前只读计数：原 87 项 **0/62/12/13**（complete/partial/planned/blocked）；XD **0/8/1/1**。
新增 P 编号是独立规划索引，不加入、拆分、重命名或标记完成任何 I/V/XD 条目。
P 的状态是本次差距分类，不是旧台账任务状态；例如 I-059/I-060 仍 planned。

## 2. 最近实现基线：证据、能做什么、不能声称什么

以下为源码/规格审阅，**本次未重跑 Flutter/native/真机资格测试**；历史通过数不作为本次运行数据。

| 增量 / 源码证据 | 已有落点 | 尚缺的专业闭环 |
| --- | --- | --- |
| 4.78 / [硬编端口规格](../spec/s10-ffmpeg-lgpl-hw-codec-ports-v1.md)、`packages/studio_hw_codec_ports/lib/src/{policy,port,linux_host_probe}.dart` | LGPL 构建策略、codec/硬件能力解析、资源账本、四端薄桥、Linux host probe | 探测到名称不是硬编资格；I-016–019 仍 planned，真实纹理/驱动/中断/取消泄漏需各端验证 |
| 4.79–4.82 / ADR 0362–0365、`packages/studio_editor_ui/lib/{collab_edit_panel,subscription_paywall,cloud_jobs_quota_panel,release_compliance_panel}.dart` | 冲突提案、权益/额度、成本防护、发行/崩溃端口及相应面板 | 不等于真实多人同写、已接支付、付费云渲染或签名发行；本规划不打开任何服务 |
| 4.83 / [DSP 规格](../spec/s10-audio-limiter-loudness-dsp-v1.md)、`packages/studio_audio_dsp/lib/src/{loudness_meter,true_peak,limiter,normalizer}.dart` | BS.1770 K-weighting、LUFS/true-peak、limiter、两遍标准化数值核心 | limiter 尚非默认导出路径；I-060/V-024 仍 planned，面板数值不是可听全轨后期 |
| 4.84 / `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`；同机 Linux/Web/Android harness | 本地化/RTL/无障碍配置和同机协议探针 | 不是物理三端或真实读屏/触控验收；XD-010 仍 blocked |
| 4.85–4.87 / [HDR 规格](../spec/s10-i059-hdr-color-capability-wiring-v1.md)、`packages/studio_color_hdr/lib/src/{pq,hlg,tonemap,pipeline}.dart`；3D 与硬编诊断面板 | PQ/HLG/BT.2390 数值、色域诊断、显式 tone-map 确认与未验证显示器标识；glTF 受限预览 | 不是专业调色台/实时视频示波器；未验证 HDR 显示/交付、硬件编解码；3D 不等于视频合成能力 |
| 4.88 / [NLE 规格](../spec/s10-i005-nle-edit-algebra-ops-v1.md)、`packages/studio_nle_ops/lib/src/{ops,engine}.dart` | Q 有理时间 Insert/Overwrite/ThreePoint/Lift/Extract/RateStretch/Batch、精确 inverse、锁与越界拒绝 | `preservePitch` 仍拒绝；不是所有工具已接默认壳；不能把独立 session 微秒快照当作已打通正式 ProjectDocument/journal |
| 更早已有核心（不得误报从零） / `packages/studio_document/lib/{edit_algebra,ripple_trim,audio_bus,audio_mix_recipe,caption}.dart`；`packages/studio_sdk/test/{proxy_repair,frame_proxy,caption_roll_cut}_test.dart` | Ripple/Roll/Slip/Slide、链接/字幕联动、音频 bus/automation 混音语义、字幕 sidecar、代理/修复的受限路径和测试 | 需复用旧语义而非再造；既有 Foundation/SDK 路径不代表新默认壳已接同一媒体/持久化真值 |
| 媒体基础 / `packages/studio_media/lib/audio_pipeline.dart`、`packages/studio_store/lib/proxy_resources.dart`、`packages/studio_sdk/lib/frame_proxy.dart` | 受限媒体音频路径、代理 blob/PTS map/逐帧 hash 验证；已有 native FFmpeg 基础 | 不能写成“全仓库没有抽帧/PCM/Proxy”；缺的是默认壳端到端接线、分级缓存和跨平台资格 |
| 4.89 / `packages/studio_editor_ui/lib/qa_erase_workbench_panel.dart` | QA/擦除候选检查与可撤销接受面板 | 不等于真实模型质量或所有视频 mask 跟踪已通过 |
| 4.90–4.96 / `packages/studio_editor_ui/lib/{creation_hub,desktop_workbench_shell,prefab_shell_wiring}.dart`、`packages/studio_prefab_assets/assets/prefab/manifest.json` | 深色主题、响应式首页/四区壳、339 条原创 CC0 注册资产、角色/场景/道具车道 | 原创 2D 预制和参考图不是用户视频的解码缩略图或 I-061 资格 |
| 4.97–4.99 / [4.99 规格](../spec/s1-live-preview-and-pro-timeline-v1.md)、`packages/studio_editor_ui/lib/{workbench_session,pro_timeline_editor,default_workbench_live_preview}.dart` | session 可逆编辑/JSON 草稿、轨道 M/S/L/Eye、trim/move、磁吸/markers/快捷键、LUT/转场/字幕/关键帧预览；桌面文件/Web localStorage 草稿 | Filmstrip 明确是非解码参考瓦片；PCM 峰值支持注入，无数据明确“未生成 PCM 波形”；未桥接导入抽取。当前特效参考画布不是任意真实视频逐帧合成，JSON 草稿不等于媒体闭包工程恢复 |

### 2.1 优先级原则

先接通 **真实导入 → 原件/代理/缓存 → 默认壳预览 → 正式编辑命令 → 保存重开/导出**。
继续保留已有算法及拒绝语义；默认壳到正式文档的适配必须有 revision/CAS、Q 时间与精确 inverse 证明，
不得用测试 fixture、随机峰值、参考瓦片或“预览成功”代替原素材结果。离线工作不是默认上传许可。

## 3. 八大专业剪辑能力域对齐矩阵

每行是唯一 P 定义；目标增量均为**拟议交付窗口**，不是本次已完成承诺。
现有映射仅交叉索引；C 行若无对应旧验收，将明确标“邻接”。完整媒体、性能和设备门禁独立保留。

### D1 · 媒体导入、真实缩略图抽帧、PCM 波形缓存与代理剪辑

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-001 | 用户视频真实抽帧 Filmstrip | B：4.99 FilmstripPainter 为参考瓦片；复用 SDK frame_proxy/native 媒体路径 | I-004, I-021, V-003, V-007 | 5.01：源 hash+PTS+旋转/色彩参数键控抽帧；固定原创视频帧 golden、变焦密度/取消/过期回调 widget，失败不得显示旧源帧 |
| P-002 | 真实 PCM 提取、峰值金字塔与缓存 | A+B：AudioWaveformPeaks.fromPcm 有实测峰值算法；默认壳无导入到 PCM 桥 | I-009, I-021, I-023, V-004 | 5.01：样本率/声道/PTS 明确；多分辨率峰值与 sourceIn/rate 对齐；trim/zoom 后波形来自正确区间，无 PCM 禁用假波形 |
| P-003 | Proxy 创建/切换与离线 Relink | A+B：proxy_resources 逐 hash/PTS map 校验和 SDK proxy repair 已有 | I-004, I-021, I-014, XD-004 | 5.02：代理可丢弃重建；离线原件显示清单，用户重选文件后内容/版本校验，代理切换不改正式源引用 |
| P-004 | Media Cache 生命周期/配额/失效 | B：已有 CAS/代理资源校验，缺默认壳统一缓存管理 | I-013, I-021, I-042, V-023 | 5.02：cache key 含源内容及解码版本，LRU/配额/清理/重开；有任务 pin 不误删，损坏和逐出可重建 |

### D2 · 专业时间线修剪与结构编辑

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-005 | Ripple / Roll / Slip / Slide 工具闭环 | A+B：document edit_algebra/ripple_trim 已有核心；默认 session 编辑是独立状态 | I-005, I-006, I-025 | 5.03：统一正式命令适配器，锁/同步锁/源 bounds/字幕跟随；每工具精确 Q 与 undo/redo canonical hash 往返，失败零半写 |
| P-006 | J/L-cut、音画分离和重连 | A+B：已有 audio_bus/链接编辑语义与字幕联动测试；默认壳缺完整模式 UI | I-006, I-009, I-023 | 5.03：分离不复制原件，重连校验源与偏移，J/L 边界/链接组/轨道锁同一事务；前后快照严格恢复 |
| P-007 | Compound / Nest 可编辑序列 | A+B：I-007 为 partial，有既有嵌套/变速合同；不能宣称默认壳全接 | I-007, I-002, I-014 | 5.04：嵌套引用防环/版本 pin/时间映射、进入退出焦点、归档重开，禁止重复烘焙丢失可编辑性 |
| P-008 | 多机位同步、角度切换和多类标记 | C：多机位无独立旧验收；4.99 已有零点/片边/播放头吸附与单类 marker | 邻接 I-005, I-021, I-023, I-025 | 5.04：先显式时间码/手动偏移同步及可逆切角，波形自动同步需置信度/人工确认；命名/颜色/区间标记、帧精度与多轨边缘吸附测试 |

### D3 · 关键帧曲线、变速曲线、蒙版与运动跟踪

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-009 | Bezier Ease 曲线编辑器 | C：4.98 motion_language 仅准入 hold/linear；未见 Bezier 独立验收合同 | 邻接 I-008, I-025 | 5.05：控制点/单调时间/过冲策略与数值 golden；拖动一次一条命令，手动数值和键盘替代，旧 linear/hold 不变 |
| P-010 | 全可动画属性的统一关键帧模型 | B：已有 opacity/transform2d/gain 准入，禁止把“全属性”视为任意 schema 路径 | I-008, I-026, I-022 | 5.05：逐属性 capability/schema 注册、单位/范围/插值/undo/版本迁移；先逐项开放，不支持属性显式拒绝，预览/导出同值采样 |
| P-011 | Speed Ramp 曲线与音频处理 | B+D：RateStretch 恒定 Q 比率有实现，preservePitch 仍拒绝；原规格将高阶变速列后期 | I-007, I-023, V-004 | 5.06：分段时间映射连续/反求/PTS 单调与曲线编辑；保调/反向/光流另测质量和算力，不能静默退回常速 |
| P-012 | 形状/羽化/AI 蒙版与画面跟踪 | B+D：I-043/044/045 已有候选/传播规划与受限代码；不等于通用实时时序 mask | I-008, I-043, I-044, I-045, V-011, V-012 | 5.06：形状/羽化 CPU golden、track keyframe/人工纠正/丢失目标提示；AI mask 需权重许可、模型质量和取消/内存证据，无授权不下载 |

### D4 · 专业调色与视频示波器

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-013 | Input / Creative / Output 三段 LUT 管线 | B：CubeLut 真实采样和参考分屏已有，缺真实视频三段受控图 | I-008, I-022, I-059, V-006 | 5.07：明确输入/工作/输出色域及顺序，节点旁路/强度/越界处理，参考图误差和相同参数预览导出一致 |
| P-014 | Lift/Gamma/Gain 色轮、HSL/RGB 曲线 | C：既有 HDR/色彩合同不等于专业调色台独立验收 | 邻接 I-059, I-008, I-025 | 5.07：线性域/显示域数学定义、曲线 LUT 生成、neutral identity/端点/NaN 防护；色轮键盘数值和 undo |
| P-015 | Waveform / Parade / Vectorscope / Histogram 实时示波器 | C：未见四示波器独立旧验收；HDR 数值面板不是视频示波器 | 邻接 I-059, I-022, V-003, V-006 | 5.07：已知色条/范围/色域图表 golden；实际帧输入与采样降频/取消背压，统计与播放头一致；性能基准标明硬件 |
| P-016 | HDR 色彩空间管理与显示/交付资格 | A+B+D：PQ/HLG/tone-map 数值已有，DisplayColorCapability 默认未验证 SDR | I-059, V-006, V-003, I-024 | 5.08：Rec709/P3/2020/PQ/HLG 元数据贯通；tone-map 明示、禁止 silent 8-bit；HDR 实屏/硬编/外观资格另验，不以数值测试代替 |

### D5 · 专业音频混音与后期

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-017 | 多轨 Mixer、总线、声像/音量自动化 | A+B：audio_bus/audio_mix_recipe 已有路由与 GainEnvelope；缺默认壳调音台和设备播放闭环 | I-009, I-023, V-004 | 5.09：轨/总线 meter、pre/post-fader、solo/mute 和声像包络；路由无环、采样级 automation、seek/取消/重开与可听导出对齐 |
| P-018 | EQ / 压缩 / 降噪通道条 | B+D：DSP Biquad/KWeighting 是数值部件，不是完整可用 EQ/压缩器；I-047 有分离/降噪候选 | I-009, I-047, I-060, V-010 | 5.09：EQ 频响/压缩包络/旁路/延迟补偿；降噪插件版本和模型许可、噪声/人声质量另验；未就绪不显示已处理 |
| P-019 | Auto-Ducking 与 Beat Markers | A+B：audio bus/automation 有底座，I-041 节拍剪辑已有规划；不声称已在默认壳自动听音剪辑 | I-009, I-041, I-023 | 5.09：先 proposal 再确认，不覆盖手工包络；拍点时间误差/置信度、手调/删除和 undo，节拍分析真实 PCM 无输入不造节拍 |
| P-020 | LUFS 标准化/true-peak 与导出一致 | A+B+D：4.83 LoudnessMeter/TruePeakLimiter/Normalizer 已有，默认导出未接 | I-060, V-024, I-023, I-024 | 5.09：两遍分析计划、延迟补偿、手工增益保留、输出重新测量；沿用既有 DSP 容差，不擅自宣称标准认证或全平台听感资格 |

### D6 · 专业字幕、动态花字与排版

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-021 | 字级时间戳动态高亮 | B+D：Whisper forced-alignment 规格与 cue/锁已有；4.98 花字参考画布不是真实字级输出 | I-010, I-046, V-009 | 5.10：词/字到 Q 时间、分词/零时长/跨 clip/人工修订；真实 ASR/alignment 质量单独门禁，不用合成词时间当质量证据 |
| P-022 | 多语言/双语字幕工作流 | B+D：locale/RTL 与 cue 底座已有；完整双语配对排版并非已交付 | I-010, I-046, I-055 | 5.10：原/译文 cue 关联与独立锁/修订、RTL 混排；不暗调付费翻译，翻译是待确认候选，人工校对另验 |
| P-023 | 动态花字、模板复用与排版安全 | A+B：24 套原创 caption styles、对比/安全区参考渲染已有 | I-010, I-026, I-008, I-055 | 5.10：样式与内容分离、fallback 字体声明/字形缺失、模板版本/动画采样、200% 字号/安全区/导出一致与屏幕阅读替代 |
| P-024 | SRT / VTT / ASS 完整互通 | A+B：caption 编辑与 sidecar/ASS 路径已有受限实现和测试 | I-010, I-013, I-024 | 5.10：明确支持子集和损失报告、时轴/转义/换行/样式 fixture 往返；ASS 动画/字体附件等未实现项保留/拒绝，不称全格式无损 |

### D7 · 工程互通、渲染队列与预渲染缓存

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-025 | Render Queue 批量导出与预设 | A+B：I-024 导出计划、scheduler/outbox 有底座；缺专业批量队列 UI 和稳定发布闭环 | I-024, I-032, I-052, XD-006 | 5.11：固定 revision/参数 pin、排队/暂停/取消/重试幂等/磁盘满与原子发布；云 worker 另需授权，不能默认上传或付费 |
| P-026 | Smart Render Cache | C：已有帧/代理缓存与 I-024 smart-render 受限合同，不等于按效果图依赖的专业预渲染缓存产品 | 邻接 I-021, I-022, I-024, I-042 | 5.11：源+效果图+色彩+字体+版本 key，区间失效/依赖 pin、预览复用/损坏重建；不得用旧缓存冒充新效果 |
| P-027 | OTIO / FCPXML / EDL 工程交换 | B+C：原规格明确 OTIO 和损失报告；FCPXML/EDL 专用适配器/验收需新增，不能由 OTIO 支持推断 | I-013, I-014；邻接 I-005, I-007 | 5.11：各格式支持矩阵/时间码/转场/嵌套 fixture、未知效果 sidecar 与显式烘焙选择；拒绝“全软件无损互通” |
| P-028 | 硬件编解码与队列崩溃恢复 | A+B+D：hw ports 薄桥、journal/checkpoint 已有；驱动、设备和生产资格未齐 | I-011, I-012, I-015, I-016, I-017, I-018, I-019, V-002, V-005, XD-009 | 5.12：CPU 参考与硬件逐帧/音画时钟比较，kill/restart 不重复发布、不复用失效纹理；各 OS/驱动物理资格缺证仍未验证 |

### D8 · 多端专业交互与工作区管理

| 缺口 | 能力/目标 | 当前状态与代码证据 | 既有映射 | 目标 Increment 与可判定验收 |
| --- | --- | --- | --- | --- |
| P-029 | 自定义快捷键方案与冲突管理 | C：4.91/4.99 StudioShortcutMap/键路由有固定映射，不是用户可编辑预设系统 | 邻接 I-025, I-055, XD-001 | 5.12：Default / Jianying-like / Premiere-like / Resolve-like 仅行为映射名称；用户导入导出/冲突提示/保留键/输入框保护、Cmd/Ctrl/键盘布局测试，不使用第三方图标或素材 |
| P-030 | 自定义工作区布局保存 | B：现有 splitters/折叠/响应式和草稿存储，不等于命名工作区管理 | I-025, I-012, I-055 | 5.12：命名布局/恢复默认、跨屏尺寸约束、schema 版本/损坏回退与重开，焦点和高对比状态不丢失 |
| P-031 | 触控板手势与移动端精简映射 | B+D：desktop scroll/scrub/鼠标 trim 和窄屏导航已有；真实手势/移动性能未验 | I-025, I-055, I-058, XD-009 | 5.12：缩放锚点/水平平移/手势竞争、48px 触控与非拖拽替代，macOS 触控板/iOS/Android 真机需单列证据 |
| P-032 | 工作区跨端能力协商/可访问性资格 | B+D：平台 profile、capability gates、12D 与 XD 协议已有 | I-025, I-055, I-058, XD-001, XD-009, XD-010 | 5.12：浏览器 codec/存储/权限不足明确降级、布局迁移不过载；读屏/键盘/触控分别验收，同机多窗口不算跨物理设备通过 |

## 4. Phase 5A–5F 云端可落地路线

所有阶段先做无需新设备/付费服务的代码、原创 fixture、确定性单测和 Linux/Web 端口接线。
“云端可开发”指当前开发机可构建/测试，**不是默认把用户素材上传云端处理**。
表中所有测试均是未来门禁，除第 6 节本次 Python 文档检查外没有被本次执行。

| 阶段 | Increment 分配与目标 | 包/端及依赖 | 自动化单元 / widget / 护栏门禁 | 真机/付费/许可边界 |
| --- | --- | --- | --- | --- |
| Phase 5A | **5.01**：真实抽帧胶片条 + PCM 提取峰值；**5.02**：Proxy / 离线 Relink / Cache | 复用 studio_media、studio_sdk/frame_proxy、studio_store/proxy_resources、studio_document；editor 只接异步纯 Dart port；Linux IO 委托在 apps/studio_demo/native，Web Worker/WebCodecs/浏览器存储适配在 apps/studio_web | 原创小视频/PCM 的 PTS/hash/golden；不同 zoom/sourceIn/rate/声道采样率；hash 缓存命中/失效/配额/pin/取消/坏文件/逐出/重开；首页导入→真实预览→代理切换→保存恢复 widget；护栏禁止假峰值及 native import 进入 Web | 浏览器 codec 不支持直接不可用；有 reference mode 必须明确标注；Linux FFmpeg 构建许可实查，禁止静默换 GPL 编码器、自动下载/上传或读用户旧工程 |
| Phase 5B | **5.03**：专业修剪/J-L/音画链接；**5.04**：嵌套、多机位、命名/区间 marker | studio_document、studio_nle_ops、studio_sdk、studio_editor_ui；依赖 5A 有真实媒体/Q/PTS 映射 | 每工具多轨/字幕/同步锁/负时间/源边界测试；正式 ProjectDocument canonical hash inverse、revision/CAS 冲突；一次拖动一条命令；真实播放头/预览一致 widget；护栏保留旧冻结用例 | 手动/时间码同步先落地；自动波形同步低置信度需人确认，不宣称声学同步质量已验证 |
| Phase 5C | **5.05**：Bezier/逐属性关键帧；**5.06**：Speed Ramp、形状羽化与跟踪/AI mask 候选 | studio_document/effect registry、studio_nle_ops、studio_editor_ui、studio_media；复用模型 candidate/lease；依赖5A，5B序列映射稳定 | 曲线 golden/连续性/反求/范围；hold/linear 回归；真实帧效果采样；mask 形状 CPU fixture、取消/资源释放、迟到结果拒绝；widget 数值/键盘/undo；护栏未准入技巧拒绝不变 | AI 模型需要已授权权重和质量门禁；光流、保调、GPU 跟踪只在资格通过后开放，不以 mock 推理冒充真实效果 |
| Phase 5D | **5.07**：三段 LUT/色轮曲线/四示波器；**5.08**：HDR 管线与显示/导出 capability | studio_color_hdr、studio_prefab_assets/CubeLut、studio_media/render graph、studio_editor_ui；依赖5A/5C统一帧/效果参数 | 色条/gray ramp/色域与范围 golden、PQ/HLG 数学、示波统计参考、预览导出同参数；widget 旁路/确认/高对比；护栏禁止 silent tone-map/metadata drop；声明机器的吞吐基准 | V-006/I-059 保持原验收；真实 HDR monitor/硬编/外观/字体/驱动资格不能由 CPU 数值单测替代 |
| Phase 5E | **5.09**：Mixer/EQ/压缩/降噪候选/包络/Ducking/节拍/LUFS；**5.10**：字幕字级/双语/模板/格式 | studio_audio_dsp、studio_document/audio_mix_recipe、studio_media/audio_pipeline、studio_audio_tools、studio_editor_ui；依赖5A真实PCM和5C属性采样 | 路由环/solo/mute/延迟补偿/采样包络/PCM golden/既有LUFS容差；字级时间/手工锁/RTL/格式往返与损失报告；widget 候选确认/undo；护栏不覆盖手工增益、不伪造 ASR/拍点 | AI/ASR/翻译质量和授权单独登记；不默认付费翻译，不克隆声线；设备音频时钟/听感/多语言字体实测另列 |
| Phase 5F | **5.11**：批量队列/Smart Cache/OTIO-FCPXML-EDL；**5.12**：硬编恢复/快捷键预设/布局/多端专业交互 | studio_export、studio_store、studio_sdk、studio_hw_codec_ports、studio_editor_ui、apps/studio_demo、apps/studio_web；整合前5阶段 | revision pin/幂等队列/磁盘满/kill-reopen/失效纹理；交换 fixture+损失报告；快捷键冲突/输入框保护/布局损坏回退/200%字号/减少动效；Linux/Web构建和native-import护栏 | 各OS真机codec、读屏/触控、物理多端、商店签名及商业交换兼容性有证据才开放；队列不擅自转付费云渲染 |

阶段出口：未通过的能力保持 unavailable/experimental，并列出失败码与证据缺口；
后续增量可以收窄可启用子集，但不得删减本表验收或把未交付项标完成。
不承诺 12 个增量内自动解决全部真机/商业依赖，也不预估未经测量的开发工期或吞吐。

## 5. Phase 5A 首批实施合同（下一步，不在 5.00 执行）

1. **统一媒体真值适配器**：当前 session draft 到正式 asset/clip/source/ProjectDocument 的显式映射；
   revision pin、Q↔PTS 精确换算、sourceIn、rate、方向/尺寸、色彩和 stream index 不丢失。
   先定位并复用现有 frame/proxy/audio 路径，避免第二套媒体库存或独立时间真值。
2. **异步提取协议**：requestId+generation+source hash+参数版本，返回真实 frame/PCM provenance；
   CPU/内存/并发上限、背压与取消，旧 generation/已删除 asset 的回调不得覆盖当前工程。
   无源/损坏/未授权/codec 不支持分别返回码，参考帧与真实帧不同状态标识。
3. **缓存合同**：原件只读，帧与峰值为可重建派生物；key 包含源hash/stream/PTS/变换/decoder版本；
   bucket 含样本率、声道、startSample、样本数，不以片段名称生成波形。峰值金字塔覆盖 zoom/rate/trim；
   本地 cache pin、校验、配额/LRU、回收、重开与迁移失败安全重建；不为本规划升 SQLite schema。
4. **Proxy/Relink**：清楚展示 source/proxy/offline；用户显式选取重连对象，校验内容/版本及媒体兼容性，
   不靠同名路径替代身份。内容改变走用户确认的新版本/重映射，不静默匹配旧 hash；
   原件未就绪时默认不发布所谓原画导出，代理交付须另行明确选择并保留质量标识。
5. **默认产品闭环验收**：原创、无商业权利疑问的小型媒体 fixture → 首页导入 → Clip 真帧/波形 →
   trim/move/zoom/rate 后区间正确 → undo/redo → 保存重开 → 缓存命中/清理/离线重连 →
   已支持格式受限导出。Linux 与 Web 分别记录真实适配器成功和拒绝情况；没有浏览器解码资格只算合同测试。

## 6. 不变项、验收口径与本次交付

- 不改 `task-status.json` / `multidevice-status.json`、remainingAcceptance、冻结测试、LICENSE.core、
  SQLite `userVersion = 9`、生产代码、模型权重或 build 输出。本次只交付三份新文件。
- Linux IO/FFmpeg/FFI 在 app/platform/native adapter 隔离；Web 核心/适配库不 import `dart:io`。
  当前 editor 历史 native barrel/面板仍有旧 IO import，不能宣称整个历史包 IO-free；
  Web 入口依赖闭包与新专业路径应有自动护栏，不能导出 native barrel 来绕过边界。
- 不采购 SDK、不接受商业条款、不注册服务、不下载模型、不发起素材上传或付费 API。
  商业许可信息、模型门禁和地区发行规则沿用既有规范；技术规划不是获得授权的证明。
- 自定义预设中的第三方产品名仅说明操作习惯目标，不表示复刻 UI/素材/图标或官方兼容/认可。
- 本次运行 Python 文档/冻结边界护栏；不把旧 4.99 的 262 个 Flutter 测试记录写成 5.00 新运行结果。
  新护栏验证八域、32 个唯一 P 定义、合法旧映射/目标增量、六阶段完整性、ADR 和冻结 hash/计数。
  历史 4.91–4.99 Python 护栏一并复跑；4.95/4.98 无独立同名 Python 文件，不编造测试模块。
