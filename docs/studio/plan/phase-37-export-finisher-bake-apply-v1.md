# Phase 37 · 成片精修烘焙实装导出规划 v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `f3682ff6a33785432c12df4c4a34c672fee258c6`（Phase 36 / ADR 0551）  
English theme: *Export finisher-bake apply — bind Phase 36 baked `filter_complex` into real FFmpeg encode paths*

## 1. 为什么是现在

Phase 36 已把四域精修规划器烘焙成导出用 `filter_complex`，并钉进渲染队列 `fingerprint` / `pinnedParameters`（`finisherBakeVideo` / `finisherBakeAudio`）。工作台「成片精修烘焙」面板与锁定短图均已诚实落地。

现场复核（dest tip `f3682ff6`，2026-12-07 Asia/Shanghai）：

- `RenderExecutionRequest` **没有**视频/音频 filter 字段；只带 `preset` / `inputs` / `fingerprint` / `range`。
- `FfmpegRenderExecutor.execute`（`packages/studio_media_cache/lib/studio_media_cache_io.dart`）拼 argv 时只加 codec/progress/输出，**从不**插入 `-filter_complex`，也**从不**读取 `finisherBake*`。
- `TimelineFiltergraphCompiler` 覆盖 xfade / 变速 / LUT / 增益淡化等，**不含** Phase 36 成片烘焙段。
- 工作台 `_executeStarted` 把 bake 写进 fingerprint 与 pinned 参数后，调用 `renderExecutor.execute` 时仍丢弃 bake 图。

结果：同一 H.264 预设下，打开/关闭成片烘焙会改变缓存键（36.05 已测），但**真实编码像素仍可能与「未烘焙」相同**——产品上等于「规划了、记了指纹、没真正导出」。本阶段要补的是这条更高价值缺口：**把 Phase 36 已锁定的烘焙图接到真实 FFmpeg 导出路径**，而不是再开滤镜拼盘，也不是重做 36 的规划器。

现场已用 `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 与官方板证实「工作台默认链可一次施加」：

| 组合 | 锁定图（摘要） | 本机 raw / 容器对照 |
| --- | --- | --- |
| 默认视频链 motion mild → colorhold_red → crop→black 1s（pad 重写） | `[0:v]smartblur=…[fb0];[fb0]format=gbrp,colorhold=…[fb1];[fb1]crop=…[fb2];[fb2]tpad=…[vout]` | raw yuv420p **72** 帧 / 160×90 / 1555200 B；SHA `c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44` |
| 同板 H.264：无滤镜 vs 仅 mild | 无 `-filter_complex` vs mild `[vout]` | 两文件 SHA **不同**（`536fcdb4…` ≠ `a8f446f8…`）——证明 encode 路径必须挂图才有产品效果 |

音频侧沿用 Phase 36 锁定链（官方立体声板 SHA `e463e111…` → WAV `76e454f2…`，4.000 s / 192000 / 48 kHz / 2 ch）；本阶段实装时须在 **同一 encode 调用**里挂 `[aout]`，禁止只改指纹不改听感。

**明确不是** Phase 35 后已判定失败的四包滤镜拼盘（`edgedetect` / `loop` / `colorize` / `afftdn` 等），也不是重开 `letterbox_crop` / `social_fit` / 改 `ai_pipeline_render_compiler` / `freeze_hold`。

## 2. 明确不做（避免与已落地能力重叠）

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 新的 FFmpeg 滤镜增量或弱拼盘 | Phase 35 后探测已否决；本阶段只**施加** 36 已烘焙的锁定短图 |
| 重写 / 扩展 `ai_pipeline_render_compiler` | Phase 36 红线；AI 全链路编译器与成片烘焙导出是两条路径，禁止混写 |
| 改 `freeze_hold`、交付 `tpad` `clone`、裸 `apad` / `loudnorm` 默认 | 既有拒绝维持；实装层只转发已验证的 bake 图 |
| 重做 Phase 36 四域 `finisher_bake` 规划器或再钉指纹语义 | 36.01–36.05 已落地；本阶段消费其输出 |
| 真机听感、付费 API、商店发行、I-060 / V-024 / I-023 Pulse 标 complete；改 `remainingAcceptance` | 可做协议层 + Linux/Web 夹具与本地 FFmpeg E2E；官方门禁不得写成已通过 |
| 新页签、改 `desktop_workbench_shell.dart`、预制 overflow | 同 25.05–36.05：只挂现有渲染队列 / 导出交付 |
| 升 SQLite `user_version`、改 LICENSE.core、冻结测试、公开 87-task 计数 `0/62/12/13` | 硬红线 |
| 字幕导出 I-010 大范围格式互通、音频 T-1 I-023 | 不抢范围；本阶段不碰 |

## 3. 增量结构（非四滤镜形；按独立工作流拆）

本阶段**不是**「四包各一个滤镜」形状，而是「契约 → 简单 encode 实装 → 时间线 filtergraph 拼接 → 工作台接线」的导出闭环。四路队友增量零交叉依赖文件；跨包契约只在 `studio_interchange` 的 web-safe 请求面上扩展。父助手保留 ADR **0552–0556**（0551 为 Phase 36 总装）。实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 37.01 | 导出烘焙施加契约 | `packages/studio_interchange/lib/src/render/`（扩展 `RenderExecutionRequest` + 新增 `export_bake_apply/` 校验/拼装帮助器；**不**改 `ai_pipeline_render_compiler.dart`） | 0552 | 包测：合法/非法图、空图、pad 终点、`loudnorm`/裸 `apad`/`stop_mode=clone` 拒绝 | `/workspace/studio-p37-export-bake-contract` · `feat/studio-p37-export-bake-contract` |
| 37.02 | 简单队列 encode 实装 bake | `packages/studio_media_cache/lib/studio_media_cache_io.dart`（`FfmpegRenderExecutor.execute`）+ E2E | 0553 | FFmpeg E2E：同输入同 H.264，有/无 bake → 输出 SHA 不同；默认视频链几何/时长与 36 锁定一致 | `/workspace/studio-p37-ffmpeg-bake-apply` · `feat/studio-p37-ffmpeg-bake-apply` |
| 37.03 | 时间线 filtergraph 后挂 bake | `packages/studio_media_cache/lib/timeline_filtergraph.dart`（请求字段 + 编译期 pad 重写到单一 `[vout]`/`[aout]`）+ 单测/可选 E2E | 0554 | 编译产物含 bake；无 bake 时 argv/golden 与基线一致；冲突/非法图 → 稳定错误码，不半写 | `/workspace/studio-p37-timeline-bake-splice` · `feat/studio-p37-timeline-bake-splice` |
| 37.04 | 音视频双图施加与映射诚实性 | `export_bake_apply` 映射规则 + `FfmpegRenderExecutor` / `executePlan` 的 `-map` 行为（可与 37.02 同克隆接力，但须独立提交） | 0555 | 仅视频 / 仅音频 / 双图；禁止留下 `ap_out`+`dn_out`；audioOnly 预设忽略视频图并记录 coverage note | `/workspace/studio-p37-av-bake-map` · `feat/studio-p37-av-bake-map` |
| 37.05 | 默认工作台接线总装 | `studio_editor_ui`：`_executeStarted` / `enqueue` 把 session `finisherBake` / pinned 图写入 `RenderExecutionRequest`；定向套件断言「有 bake 的 job 请求带图」 | 0556 | 导向套件 307→311+；analyze 0；Web 16/16；护栏 44/44；双端 debug | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机在 `f3682ff6` 上登记，**不要抄 Phase 36 规划稿对更早 tip 的旧数**；`PATH=/workspace/toolchains/flutter/bin:$PATH`）：

| 包 / 套件 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **650** |
| `studio_interchange` | **443** |
| `studio_color_hdr` | **508** |
| `studio_audio_dsp` | **519** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0551） | **307** |

### 共享合同（所有增量必须遵守）

1. **只施加 Phase 36 已烘焙的图。** 输入来自 session `finisherBake.videoFilterGraph` / `audioFilterGraph` 或等价 pinned 参数；不得在实装层手写第二套 `smartblur=` / `colorhold=` / `tpad=` / `dynaudnorm=` / `apad=` 语义。  
2. **空图 = 不挂滤镜。** `report_only` / 全跳过 / 未规划 → 不传 `-filter_complex`，行为与 Phase 35 及更早 encode 位级兼容（同输入同预设同指纹无 bake 时）。  
3. **Pad 终点。** 视频最终 `[vout]`；音频最终 `[aout]`。多段拼接时重写中间 pad；禁止并列 `ap_out`+`dn_out` 却要求映射 `aout`。  
4. **非法图拒绝。** 含 `stop_mode=clone`、裸 `apad`、`loudnorm`（本机 48→192 kHz）、`enable=`、无法解析的 pad → 稳定错误码（建议 `invalidExportBakeSpec` / `insufficientExportBakeSpec`），清理半成品，不标成功。  
5. **不改 `ai_pipeline_render_compiler`。** 新帮助器可放在 `render/export_bake_apply/` 或并列文件。  
6. **Web-safe 契约 vs IO 实装。** `RenderExecutionRequest` 与校验器在无 `dart:io` 的 interchange / media_cache 主库面；`FfmpegRenderExecutor` 继续仅 `studio_media_cache_io.dart`。  
7. **规划器不拉起 FFmpeg**；E2E 脚本模式 `100755`；唯一工作目录环境变量（建议 `STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR`、`STUDIO_P37_TIMELINE_BAKE_E2E_DIR`）；`trap` 清理。  
8. **零不安全 int64 字面量**；上限 `(1 << 53) - 1`。

### 37.01 导出烘焙施加契约（ADR 0552）· interchange

- 扩展 `RenderExecutionRequest`：可选 `videoFilterComplex` / `audioFilterComplex`（或单一 `ExportBakeApplySpec` 嵌套字段），默认空。  
- 提供纯 Dart 校验：终点 pad、禁词、空图合法、与 `ExportPreset.isAudioOnly` 的忽略规则。  
- 可选：把已校验图拼进「待执行 argv 片段」列表（不含可执行 IO）。  
- 包测覆盖非法/合法/空图；`dart analyze` / `dart test packages/studio_interchange` 在 443 基线上只增、不减。

### 37.02 简单队列 encode 实装（ADR 0553）· media_cache IO

- `FfmpegRenderExecutor.execute`：当请求带非空 bake 图时，在输入之后插入 `-filter_complex` 与正确 `-map`；单输入路径为最低交付。  
- 多输入 concat 路径：若本增量无法诚实挂 bake，须显式失败码（禁止静默丢掉 bake 却成功）——完整多输入+bake 可落到 37.03/37.04。  
- E2E：官方 320×180 / 2.000 s 板；对比无 bake 与 mild-only / 默认视频链；记录 SHA 与帧几何。音频可用官方 3.000 s 立体声板验证 mild→apad 1s。

### 37.03 时间线 filtergraph 后挂 bake（ADR 0554）· media_cache

- `TimelineFiltergraphRequest` 增加可选 bake 字段。  
- 编译期：时间线主图产出后，将 bake 视频/音频段以新 pad 接到单一出口；fingerprintPayload 必须包含 bake 图（与 Phase 36 指纹意图一致）。  
- 无 bake：既有 compiler golden / 行为不变。

### 37.04 音视频双图映射（ADR 0555）

- 明确 `-map` 规则与 coverage notes（audioOnly、缺音频轨、仅视频 bake 等）。  
- 与 37.02/37.03 对齐错误码；可独立复跑 E2E。

### 37.05 默认工作台总装（ADR 0556）

- `_executeStarted` / 相关 enqueue 路径：把 `finisherBakeVideoFilterGraph` / `finisherBakeAudioFilterGraph`（或 pinned）写入 `RenderExecutionRequest`。  
- 定向测试：同 H.264，规划默认 bake 后启动的 job，其执行请求（可用 fake executor 捕获）必须携带非空视频图；关闭 bake 后请求图为空且 fingerprint 不同（承接 36.05）。  
- 隔离：不覆盖 `finisherBake*` 以外的 p35/p34 前缀；不改预制 overflow。

## 4. 红线与验收总则

- 不修改 frozen `remainingAcceptance`、frozen tests、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、公开 87-task 计数 `0/62/12/13`（XD `0/8/1/1`）、`pubspec.yaml` 版本策略。  
- Web-safe：`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 零新增 `dart:io`；契约包零 `dart:io`。  
- 不把 I-060 / V-024 / I-023 / I-010 标 complete。  
- 本阶段不覆盖：新滤镜；`ai_pipeline_render_compiler` 重写；`freeze_hold`；工程归档 zip 写盘大改；字幕格式大互通；真机 Filmstrip/PCM 桥。

**派发前风险提示（供父助手）：**

- **静默丢 bake 比不支持更糟。** 请求带了 bake 却 encode 成功且未挂图 → 必须当失败。  
- **Concat 多输入 + bake** 易踩 pad/映射坑；37.02 可先做单输入，多输入要么诚实失败要么留给 37.03。  
- **colorhold 夹心与几何→pad 顺序** 已由 Phase 36 锁定；实装层不得重排域图。  
- **Web** 仍走 `UnavailableRenderExecutor`；定向测试用捕获型 fake，不假装 Web 本地编码。

实现克隆的**唯一父提交**是 dest 上的本规划提交（写入时 SHA 尚未产生，派发时以 dest 该提交为准）。
